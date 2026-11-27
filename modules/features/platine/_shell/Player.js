.pragma library
// The player the shell follows: platine-player (mpv, through mpv-mpris), never another MPRIS
// player (a browser tab). Used by the fil, the feuille, the lock and the music mode.

function pick(players) {
    return players.find(p => p.dbusName.startsWith("org.mpris.MediaPlayer2.mpv")) ?? null;
}
