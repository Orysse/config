.pragma library
// Band heights of the equaliser reveal (lock, feuille), shared with the node test.
// t goes 0 -> 1: the bands rise smoothly to a spectrum shape, then fill.
// Returns n heights in 0..1; all 0 at t = 0, all 1 at t = 1.

function bands(t, n, seed) {
    const out = [];
    for (let i = 0; i < n; i++) {
        if (t <= 0) {
            out.push(0);
            continue;
        }
        if (t >= 1) {
            out.push(1);
            continue;
        }
        // A spectrum: louder in the lows, uneven, fixed for one reveal.
        const shape = 0.3 + 0.7 * Math.abs(Math.sin(i * 0.83 + seed)) * (1 - 0.45 * i / n);
        // Starts left of centre and spreads out, like a kick hitting the low-mids first.
        const delay = Math.abs(i - n * 0.3) / n * 0.3;
        const k = Math.max(0, Math.min(1, (t - delay) / 0.7));
        const rise = 1 - Math.pow(1 - Math.min(1, k / 0.55), 3);
        const f = k > 0.55 ? (k - 0.55) / 0.45 : 0;
        const fill = f * f * (3 - 2 * f);
        out.push(Math.max(0, Math.min(1, shape * rise + (1 - shape) * fill)));
    }
    return out;
}

// Unlock: the bands fall under gravity, a little staggered (s goes 0 -> 1, all 1 at 0, all 0 at 1).
function fall(s, n, seed) {
    const out = [];
    for (let i = 0; i < n; i++) {
        const d = 0.25 * Math.abs(Math.sin(i * 1.3 + seed));
        const k = Math.max(0, Math.min(1, (s - d) / (1 - d)));
        out.push(s >= 1 ? 0 : 1 - k * k);
    }
    return out;
}
