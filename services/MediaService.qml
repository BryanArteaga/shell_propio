import QtQuick
import Quickshell.Services.Mpris

Item {
    id: root

    readonly property var players: Mpris.players.values || []

    function isBrowserPlayer(player) {
        const appName = [
            player.identity || "",
            player.desktopEntry || "",
            player.dbusName || ""
        ].join(" ").toLowerCase();
        return /(firefox|chromium|chrome|brave|vivaldi|opera|microsoft edge|msedge|floorp|librewolf|waterfox|zen browser|qutebrowser|epiphany)/.test(appName);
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
