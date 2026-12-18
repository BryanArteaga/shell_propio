import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris

Item {
    id: root

    readonly property var players: Mpris.players.values || []
    property var artworkCache: ({})
    property var artworkQueue: []
    property var currentArtworkRequest: null

    function isBrowserPlayer(player) {
        const appName = [
            player.identity || "",
            player.desktopEntry || "",
            player.dbusName || ""
        ].join(" ").toLowerCase();
        return /(firefox|chromium|chrome|brave|vivaldi|opera|microsoft edge|msedge|floorp|librewolf|waterfox|zen browser|qutebrowser|epiphany)/.test(appName);
    }

    function artworkHash(url) {
        let first = 2166136261;
        let second = 0x9e3779b9;
        for (let i = 0; i < url.length; i++) {
            const code = url.charCodeAt(i);
            first = Math.imul(first ^ code, 16777619);
            second = Math.imul(second ^ code, 2246822519);
        }
        return (first >>> 0).toString(16).padStart(8, "0")
            + (second >>> 0).toString(16).padStart(8, "0");
    }

    function artworkUrl(player) {
        if (!player || !player.trackArtUrl)
            return "";

        const source = String(player.trackArtUrl);
        if (!/^https?:\/\//i.test(source))
            return source;

        const cached = root.artworkCache[source];
        return cached && cached !== "pending" && cached !== "failed" ? cached : "";
    }

    function requestArtwork(player) {
        if (!player || !player.trackArtUrl)
            return;

        const source = String(player.trackArtUrl);
        if (!/^https?:\/\//i.test(source)
                || Object.prototype.hasOwnProperty.call(root.artworkCache, source)) {
            return;
        }

        const path = "/tmp/qs_cover_" + root.artworkHash(source) + ".jpg";
        const nextCache = Object.assign({}, root.artworkCache);
        nextCache[source] = "pending";
        root.artworkCache = nextCache;
        root.artworkQueue = root.artworkQueue.concat([{ source: source, path: path }]);
        root.startNextArtworkDownload();
    }

    function startNextArtworkDownload() {
        if (root.currentArtworkRequest || root.artworkQueue.length === 0)
            return;

        const request = root.artworkQueue[0];
        root.currentArtworkRequest = request;
        coverDownloader.exec([
            "curl", "--silent", "--show-error", "--location", "--fail",
            "--max-time", "30", "--output", request.path, request.source
        ]);
    }

    function finishArtworkDownload(exitCode) {
        const request = root.currentArtworkRequest;
        if (!request)
            return;

        const nextCache = Object.assign({}, root.artworkCache);
        if (exitCode === 0) {
            nextCache[request.source] = "file://" + request.path;
        } else {
            nextCache[request.source] = "failed";
            console.warn("MediaService: cover download failed with exit code", exitCode);
        }
        root.artworkCache = nextCache;
        root.artworkQueue = root.artworkQueue.slice(1);
        root.currentArtworkRequest = null;
        Qt.callLater(() => root.startNextArtworkDownload());
    }

    Process {
        id: coverDownloader
        onExited: (exitCode, exitStatus) => root.finishArtworkDownload(exitCode)
    }

    readonly property var activePlayer: {
        const players = root.players;
        if (!players || players.length === 0)
            return null;

        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying)
                return players[i];
        }

        for (let i = 0; i < players.length; i++) {
            const player = players[i];
            const title = player.trackTitle ? player.trackTitle.trim() : "";
            if (!root.isBrowserPlayer(player)
                && player.playbackState === MprisPlaybackState.Paused
                && title.length > 0) {
                return player;
            }
        }

        return null;
    }
}
