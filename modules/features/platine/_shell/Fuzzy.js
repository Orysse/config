.pragma library
// The picker's matching, fzf-like: every word of the query must be found in the entry, whole
// (best at a word start) or as a subsequence (closer letters score more). "a:", "l:", "t:", "p:"
// as the first word keep artists, albums (l for LP), titles or playlists only.

const kinds = { a: "artist", l: "album", t: "song", p: "playlist" };

// Lower case without accents: what entries and queries are compared as.
function fold(s) {
    return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
}

// One word against one folded field: a score, or -1 when absent.
function field(hay, w) {
    const at = hay.indexOf(w);
    if (at >= 0)
        return 100 + w.length * 4 + (at === 0 || hay[at - 1] === " " ? 40 : 0) - Math.min(at, 50) * 0.2;
    let s = 0, from = 0, prev = -2, first = -1;
    for (let i = 0; i < w.length; i++) {
        const j = hay.indexOf(w[i], from);
        if (j < 0)
            return -1;
        if (first < 0)
            first = j;
        s += (j === prev + 1 ? 8 : 1) + (j === 0 || hay[j - 1] === " " ? 6 : 0);
        prev = j;
        from = j + 1;
    }
    return s - (prev - first) * 0.3;
}

// Fields apart (name, artist, album): a subsequence never strays from one into the next.
function word(fields, w) {
    let best = -1;
    for (const f of fields)
        best = Math.max(best, field(f, w));
    return best;
}

// items: [{kind, hay: [folded fields], …}]; best first, at most limit.
function rank(items, query, limit) {
    let words = fold(query).trim().split(/\s+/).filter(w => w);
    let only = "";
    const m = words.length ? /^([altp]):(.*)$/.exec(words[0]) : null;
    if (m) {
        only = kinds[m[1]];
        words = m[2] ? [m[2]].concat(words.slice(1)) : words.slice(1);
    }
    const pool = only ? items.filter(x => x.kind === only) : items;
    if (!words.length)
        return pool.slice(0, limit);
    const bonus = { artist: 30, album: 20, playlist: 20, song: 0 };
    const out = [];
    for (const it of pool) {
        let total = 0;
        for (const w of words) {
            const s = word(it.hay, w);
            if (s < 0) {
                total = -1;
                break;
            }
            total += s;
        }
        if (total >= 0)
            out.push({ it, s: total + (bonus[it.kind] || 0) });
    }
    out.sort((a, b) => b.s - a.s);
    return out.slice(0, limit).map(x => x.it);
}
