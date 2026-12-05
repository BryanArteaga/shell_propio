import QtQuick
import Quickshell.Io

Item {
    id: root

    property var entries: []
    property bool loading: false
    property bool refreshPending: false
    property string errorMessage: ""
    property int maxEntries: 50
    property bool imageLabels: true

    function parseEntries(output) {
        const rows = [];
        const lines = output.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const separator = lines[i].indexOf("\t");
            if (separator <= 0)
                continue;

            const id = lines[i].slice(0, separator).trim();
            const value = lines[i].slice(separator + 1).replace(/\0/g, "").trim();
            if (!/^\d+$/.test(id))
                continue;

            const isImage = /\b(image|binary|png|jpe?g|gif|webp)\b/i.test(value);
            rows.push({
                id: id,
                isImage: isImage,
                text: value,
                preview: isImage ? "[Imagen]" : value.split(/\r?\n/)
                    .map(line => line.replace(/\s+/g, " ").trim())
                    .filter(line => line.length > 0)
                    .slice(0, 2)
                    .join("  ")
            });
        }
        root.entries = rows.slice(0, Math.max(1, root.maxEntries));
    }

    function refresh() {
        if (listProcess.running) {
            root.refreshPending = true;
            return;
        }
        root.loading = true;
        root.errorMessage = "";
        listProcess.running = true;
    }

    function copyEntry(id) {
        if (!/^\d+$/.test(String(id))) {
            console.warn("ClipboardService: invalid cliphist entry id");
            return;
        }
        decodeProcess.exec(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "launcher", String(id)]);
    }

    function deleteEntry(id) {
        if (!/^\d+$/.test(String(id))) {
            console.warn("ClipboardService: invalid cliphist entry id");
            return;
        }
        deleteProcess.exec(["cliphist", "delete", String(id)]);
    }

    function wipe() {
        wipeProcess.exec(["cliphist", "wipe"]);
    }

    Process {
        id: listProcess
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parseEntries(text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0) {
                    root.errorMessage = text.trim();
                    console.warn("ClipboardService:", text.trim());
                }
            }
        }
        onExited: (code, status) => {
            root.loading = false;
            if (code !== 0) {
                root.entries = [];
                root.errorMessage = "No se pudo leer cliphist.";
                console.warn("ClipboardService: cliphist list failed with exit code", code);
            }
            if (root.refreshPending) {
                root.refreshPending = false;
                root.refresh();
            }
        }
    }

    Process {
        id: decodeProcess
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("ClipboardService:", text.trim());
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("ClipboardService: copy failed with exit code", code);
        }
    }

    Process {
        id: deleteProcess
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("ClipboardService: delete failed with exit code", code);
            root.refresh();
        }
    }

    Process {
        id: wipeProcess
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("ClipboardService: wipe failed with exit code", code);
            root.refresh();
        }
    }
}
