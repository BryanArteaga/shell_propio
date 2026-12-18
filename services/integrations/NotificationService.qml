import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Item {
    id: root

    property bool serverReady: false
    property bool conflictDetected: false
    property string conflictInfo: ""

    property bool dnd: false
    property bool centerOpen: false
    property int unreadCount: 0
    property int maxHistory: 50
    property int maxPopups: 4
    property int defaultTimeoutMs: 5000
    property string popupPosition: "top-right"

    property var activePopups: []
    property var history: []

    property int _seq: 0
    property var _closeTimers: ({})

    onCenterOpenChanged: {
        if (centerOpen)
            markAllRead();
    }

    function checkServerAvailability() {
        root.conflictDetected = false;
        root.conflictInfo = "";
        dbusCheckProc.running = true;
    }

    IpcHandler {
        target: "notifications"
        function toggleDnd(): void {
            root.dnd = !root.dnd;
        }
    }

    function markAllRead() {
        root.unreadCount = 0;
    }

    function resolveIconSource(imageUrl, appIconName) {
        if (imageUrl && imageUrl.length > 0) {
            if (imageUrl.startsWith("image://") || imageUrl.startsWith("file://") || imageUrl.startsWith("qrc:/"))
                return imageUrl;
            if (imageUrl.startsWith("/"))
                return "file://" + imageUrl;
            if (Quickshell.hasThemeIcon(imageUrl))
                return Quickshell.iconPath(imageUrl);
        }
        if (appIconName && appIconName.length > 0) {
            if (appIconName.startsWith("image://") || appIconName.startsWith("file://"))
                return appIconName;
            if (appIconName.startsWith("/"))
                return "file://" + appIconName;
            if (Quickshell.hasThemeIcon(appIconName))
                return Quickshell.iconPath(appIconName);
        }
        return "";
    }

    function _removePopupNow(uid) {
        if (_closeTimers[uid]) {
            _closeTimers[uid].destroy();
            delete _closeTimers[uid];
        }
        root.activePopups = root.activePopups.filter(p => p.uid !== uid);
    }

    function _closePopupAnimated(uid) {
        let found = false;
        const next = root.activePopups.map(p => {
            if (p.uid !== uid)
                return p;
            found = true;
            if (p.closing)
                return p;
            const copy = Object.assign({}, p);
            copy.closing = true;
            return copy;
        });
        if (!found)
            return;
        root.activePopups = next;

        if (!_closeTimers[uid]) {
            const t = Qt.createQmlObject(
                'import QtQuick; Timer { interval: 220; repeat: false }',
                root
            );
            t.triggered.connect(() => root._removePopupNow(uid));
            _closeTimers[uid] = t;
            t.start();
        }
    }

    function dismissPopup(uid) {
        const target = root.activePopups.find(p => p.uid === uid);
        if (target && target.notification && !target.notification.lastGeneration) {
            target.notification.dismiss();
        }
        _closePopupAnimated(uid);
    }

    function expirePopup(uid) {
        const target = root.activePopups.find(p => p.uid === uid);
        if (target && target.notification && !target.notification.lastGeneration) {
            target.notification.expire();
        }
        _closePopupAnimated(uid);
    }

    function invokeAction(uid, action) {
        if (action) {
            action.invoke();
        }
        dismissPopup(uid);
    }

    function removeHistoryItem(uid) {
        root.history = root.history.filter(h => h.uid !== uid);
        _closePopupAnimated(uid);
    }

    function clearHistory() {
        const current = root.activePopups.slice();
        for (let i = 0; i < current.length; i++) {
            if (current[i].notification && !current[i].notification.lastGeneration) {
                current[i].notification.dismiss();
            }
        }
        root.activePopups = [];
        root.history = [];
        root.unreadCount = 0;
    }

    Process {
        id: dbusCheckProc
        command: [
            "gdbus", "call", "--session",
            "--dest", "org.freedesktop.DBus",
            "--object-path", "/org/freedesktop/DBus",
            "--method", "org.freedesktop.DBus.GetConnectionUnixProcessID",
            "org.freedesktop.Notifications"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/uint32\s+(\d+)/);
                if (m) {
                    const ownerPid = parseInt(m[1], 10);
                    if (!isNaN(ownerPid) && ownerPid !== Quickshell.processId) {
                        root.conflictDetected = true;
                        root.conflictInfo = "PID " + ownerPid;
                        root.serverReady = false;
                        return;
                    }
                }
                root.conflictDetected = false;
                root.serverReady = true;
            }
        }
        onExited: (code, status) => {
            if (code !== 0) {
                // NameHasNoOwner -> free to claim org.freedesktop.Notifications
                root.conflictDetected = false;
                root.serverReady = true;
            }
        }
    }

    Loader {
        id: serverLoader
        active: root.serverReady && !root.conflictDetected

        sourceComponent: NotificationServer {
            keepOnReload: true
            persistenceSupported: true
            bodySupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: false
            bodyImagesSupported: true
            actionsSupported: true
            actionIconsSupported: true
            imageSupported: true

            onNotification: notification => {
                notification.tracked = true;
                const notificationText = [
                    notification.appName || "",
                    notification.summary || "",
                    notification.body || ""
                ].join(" ");
                if (/\b(camera|webcam|c[aá]mara)\b/i.test(notificationText)) {
                    notification.dismiss();
                    return;
                }

                root._seq += 1;

                const uid = notification.id + "_" + Date.now() + "_" + root._seq;
                const nowStr = Qt.formatDateTime(new Date(), "HH:mm");
                const iconUrl = root.resolveIconSource(notification.image, notification.appIcon);

                const allActions = notification.actions || [];
                const visibleActions = [];
                for (let i = 0; i < allActions.length; i++) {
                    const act = allActions[i];
                    if (act && act.text && act.text.trim().length > 0) {
                        visibleActions.push(act);
                    }
                }

                const entry = {
                    uid: uid,
                    id: notification.id,
                    notification: notification,
                    appName: notification.appName || "Sistema",
                    appIcon: notification.appIcon || "",
                    image: notification.image || "",
                    iconSource: iconUrl,
                    summary: notification.summary || notification.appName || "Notificación",
                    body: notification.body || "",
                    urgency: notification.urgency,
                    actions: visibleActions,
                    timeStr: nowStr,
                    closing: false
                };

                // Record in persistent history (replace existing if same id)
                const filteredHistory = root.history.filter(h => h.id !== notification.id);
                root.history = [entry].concat(filteredHistory).slice(0, root.maxHistory);

                if (!root.centerOpen) {
                    root.unreadCount += 1;
                }

                // Close popup automatically if sender closes it via D-Bus
                notification.closed.connect(reason => {
                    root._closePopupAnimated(uid);
                });

                // Only show floating popup when Do Not Disturb is off
                if (!root.dnd) {
                    const filteredPopups = root.activePopups.filter(p => p.id !== notification.id);
                    root.activePopups = [entry].concat(filteredPopups).slice(0, root.maxPopups);
                }
            }
        }
    }
}
