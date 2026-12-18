import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool powered: false
    property bool scanning: false
    property var devices: []
    property var connectedDevices: []
    readonly property string connectedName: connectedDevices.length > 0
        ? connectedDevices[0].name : ""

    function parseDevices(output) {
        const devices = [];
        const lines = output.trim().split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const match = lines[i].match(/^Device\s+([0-9A-F:]{17})\s+(.+)$/i);
            if (match)
                devices.push({ address: match[1], name: match[2] });
        }
        return devices;
    }

    function refresh() {
        if (!stateQuery.running)
            stateQuery.running = true;
    }

    function toggle() {
        powerAction.exec(["bluetoothctl", "power", root.powered ? "off" : "on"]);
    }

    function setPowered(powered) {
        powerAction.exec(["bluetoothctl", "power", powered ? "on" : "off"]);
    }

    function scan() {
        if (root.scanning)
            return;
        root.scanning = true;
        scanQuery.running = true;
    }

    function toggleDevice(address) {
        const connected = root.connectedDevices.some(device => device.address === address);
        deviceAction.exec([
            "bluetoothctl",
            connected ? "disconnect" : "connect",
            address
        ]);
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void {
            root.toggle();
        }
    }

    Process {
        id: stateQuery
        command: ["bluetoothctl", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/Powered:\s+(yes|no)/i);
                root.powered = match !== null && match[1].toLowerCase() === "yes";
                if (root.powered) {
                    if (!devicesQuery.running)
                        devicesQuery.running = true;
                    if (!connectedQuery.running)
                        connectedQuery.running = true;
                } else {
                    root.connectedDevices = [];
                }
            }
        }
    }

    Process {
        id: devicesQuery
        command: ["bluetoothctl", "devices"]
        stdout: StdioCollector {
            onStreamFinished: root.devices = root.parseDevices(text)
        }
    }

    Process {
        id: connectedQuery
        command: ["bluetoothctl", "devices", "Connected"]
        stdout: StdioCollector {
            onStreamFinished: root.connectedDevices = root.parseDevices(text)
        }
    }

    Process {
        id: powerAction
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("BluetoothService: could not change adapter power state");
            root.refresh();
        }
    }

    Process {
        id: deviceAction
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("BluetoothService: device action failed with exit code", code);
            root.refresh();
        }
    }

    Process {
        id: scanQuery
        command: ["bluetoothctl", "--timeout", "6", "scan", "on"]
        onExited: (code, status) => {
            root.scanning = false;
            if (code !== 0)
                console.warn("BluetoothService: device scan failed with exit code", code);
            root.refresh();
        }
    }

    Timer {
        interval: 8000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
