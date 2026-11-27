.pragma library
// The player the shell follows: the one playing, else platine-player (mpv, through mpv-mpris),
// else Feishin until it goes. Used by the fil, the feuille, the lock and the music mode.

function ours(p) {
    return p.dbusName.startsWith("org.mpris.MediaPlayer2.mpv") || p.dbusName === "org.mpris.MediaPlayer2.Feishin";
}

function pick(players) {
    const known = players.filter(ours);
    return known.find(p => p.isPlaying)
        ?? known.find(p => p.dbusName.startsWith("org.mpris.MediaPlayer2.mpv"))
        ?? known[0]
        ?? null;
}
