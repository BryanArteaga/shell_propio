import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import "../../services" as Services

WlSessionLock {
    id: sessionLock

    locked: false

    onLockStateChanged: {
        console.log("LockScreen: locked =", sessionLock.locked);
    }

    onSecureStateChanged: {
        console.log("LockScreen: secure =", sessionLock.secure);
    }

    WlSessionLockSurface {
        id: lockSurface
        color: Services.ShellConfig.bgPrimary

        readonly property int wallpaperFillMode: {
            switch (Services.ShellConfig.wallpaperFitMode) {
            case "fit": return Image.PreserveAspectFit;
            case "stretch": return Image.Stretch;
            case "center": return Image.Pad;
            case "tile": return Image.Tile;
            default: return Image.PreserveAspectCrop;
            }
        }

        FileView {
            id: wallpaperState
            property string wallpaperPath: ""
            path: Quickshell.env("HOME") + "/.cache/current_wallpaper"
            watchChanges: true
            preload: true
            printErrors: false
            onLoaded: wallpaperPath = text().trim()
            onFileChanged: reload()
        }

        PamContext {
            id: pam
            config: "system-auth"
            property string pendingPassword: ""

            function submitPassword(input) {
                if (pam.active)
                    return;

                if (input.text.length === 0) {
                    errorMessage.text = "Introduce tu contraseña";
                    input.forceActiveFocus();
                    return;
                }

                pam.pendingPassword = input.text;
                input.clear();
                if (!pam.start()) {
                    pam.config = "login";
                    if (!pam.start()) {
                        pam.pendingPassword = "";
                        pam.config = "system-auth";
                        errorMessage.text = "No se pudo iniciar la autenticación PAM";
                        console.warn("LockScreen: PAM could not start with system-auth or login");
                        Qt.callLater(() => input.forceActiveFocus());
                        return;
                    }
                }

                console.log("LockScreen: PAM authentication started");
            }

            onPamMessage: {
                console.log("LockScreen: PAM message; response required =", pam.responseRequired);
                if (pam.responseRequired)
                    pam.respond(pam.pendingPassword);
            }

            onCompleted: result => {
                pam.pendingPassword = "";
                pam.config = "system-auth";
                if (result === PamResult.Success) {
                    console.log("LockScreen: PAM authentication succeeded");
                    sessionLock.locked = false;
                    return;
                }

                const detail = pam.message.trim();
                const message = result === PamResult.Failed
                    ? "Contraseña incorrecta" : "Error de autenticación";
                errorMessage.text = detail.length > 0
                    ? message + ": " + detail : message;
                passwordInput.clear();
                failureAnimation.restart();
                Qt.callLater(() => passwordInput.forceActiveFocus());
                console.warn("LockScreen: PAM authentication failed:",
                    PamResult.toString(result), detail);
            }

            onError: error => {
                console.warn("LockScreen: PAM error:", PamError.toString(error));
            }
        }

        FocusScope {
            id: lockFocusScope
            anchors.fill: parent
            focus: true

            function focusPasswordInput() {
                if (sessionLock.locked && sessionLock.secure)
                    passwordInput.forceActiveFocus();
            }

            Component.onCompleted: Qt.callLater(focusPasswordInput)

            Connections {
                target: sessionLock
                function onLockStateChanged() {
                    if (sessionLock.locked)
                        lockFocusScope.focusPasswordInput();
                }
                function onSecureStateChanged() {
                    if (sessionLock.secure)
                        lockFocusScope.focusPasswordInput();
                }
            }

            Timer {
                interval: 100
                repeat: true
                running: sessionLock.locked && sessionLock.secure
                    && !passwordInput.activeFocus
                onTriggered: passwordInput.forceActiveFocus()
            }

            Rectangle {
                anchors.fill: parent
                color: Services.ShellConfig.bgPrimary

                Image {
                    id: wallpaperImage
                    anchors.fill: parent
                    source: {
                        const path = wallpaperState.wallpaperPath;
                        if (!path)
                            return "";
                        return "file://" + path.split("/")
                            .map(segment => encodeURIComponent(segment)).join("/");
                    }
                    sourceSize: Qt.size(
                        Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                        Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
                    fillMode: lockSurface.wallpaperFillMode
                    asynchronous: true
                    cache: true
                    smooth: true
                    mipmap: true
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: wallpaperImage
                    blurEnabled: true
                    blur: 0.65
                    blurMax: 64
                }

                Rectangle {
                    anchors.fill: parent
                    color: Services.ShellConfig.themePolarity === "light"
                        ? "#88f4f5f8" : "#88000000"
                }

                SystemClock {
                    id: clock
                    precision: SystemClock.Seconds
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: 420
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 72
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Qt.formatDateTime(clock.date, Qt.locale("es_ES"),
                            "dddd, d 'de' MMMM")
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 16
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Item { Layout.preferredHeight: 18 }

                    Rectangle {
                        id: passwordPill
                        Layout.alignment: Qt.AlignHCenter
                        width: 280
                        height: 48
                        radius: 24
                        color: Services.ShellConfig.bgPrimary
                        border.width: 1
                        border.color: Services.ShellConfig.borderSubtle
                        transform: Translate { id: shakeTranslate }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 15
                            anchors.rightMargin: 8
                            spacing: 10

                            Text {
                                text: String.fromCodePoint(0xf033e)
                                color: Services.ShellConfig.accentColor
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 17
                            }

                            TextInput {
                                id: passwordInput
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                color: Services.ShellConfig.textPrimary
                                selectionColor: Services.ShellConfig.accentColor
                                selectedTextColor: Services.ShellConfig.textOnPrimary
                                font.family: "Red Hat Text"
                                font.pixelSize: 14
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                enabled: !pam.active
                                focus: true
                                activeFocusOnTab: true
                                Keys.onReturnPressed: pam.submitPassword(passwordInput)
                                Keys.onEnterPressed: pam.submitPassword(passwordInput)
                                onActiveFocusChanged: console.log(
                                    "LockScreen: password input active focus =", activeFocus)
                            }

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 16
                                color: Services.ShellConfig.bgHover

                                Text {
                                    anchors.centerIn: parent
                                    text: String.fromCodePoint(0xf0141)
                                    color: Services.ShellConfig.accentColor
                                    font.family: "Symbols Nerd Font"
                                    font.pixelSize: 16
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !pam.active
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: pam.submitPassword(passwordInput)
                                }
                            }
                        }
                    }

                    Text {
                        id: errorMessage
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        text: ""
                        color: "#f38ba8"
                        font.family: "Red Hat Text"
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        visible: text.length > 0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: pam.active ? "Verificando…" : ""
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                SequentialAnimation {
                    id: failureAnimation
                    NumberAnimation {
                        target: shakeTranslate
                        property: "x"
                        to: -8
                        duration: 35
                    }
                    NumberAnimation {
                        target: shakeTranslate
                        property: "x"
                        to: 8
                        duration: 55
                    }
                    NumberAnimation {
                        target: shakeTranslate
                        property: "x"
                        to: -5
                        duration: 45
                    }
                    NumberAnimation {
                        target: shakeTranslate
                        property: "x"
                        to: 0
                        duration: 35
                    }
                }
            }
        }
    }
}
