.pragma library
// Accent and wallpaper ceiling from a 64x64 cover sample. Shared by the shell and the node test.

function hexToRgb(hex) {
    const n = parseInt(hex.replace("#", ""), 16);
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

function rgbToHex(rgb) {
    return "#" + rgb.map(function (v) {
        const c = Math.max(0, Math.min(255, Math.round(v)));
        return (c < 16 ? "0" : "") + c.toString(16);
    }).join("");
}

function toLinear(c) {
    c /= 255;
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function fromLinear(c) {
    const v = c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
    return v * 255;
}

function luminance(rgb) {
    return 0.2126 * toLinear(rgb[0]) + 0.7152 * toLinear(rgb[1]) + 0.0722 * toLinear(rgb[2]);
}

function contrast(a, b) {
    const la = luminance(a), lb = luminance(b);
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

// sRGB (0-255) to OKLCH [L, C, h in degrees] (Björn Ottosson's matrices).
function rgbToOklch(rgb) {
    const r = toLinear(rgb[0]), g = toLinear(rgb[1]), b = toLinear(rgb[2]);
    const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    const L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
    const A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
    const B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
    const h = (Math.atan2(B, A) * 180 / Math.PI + 360) % 360;
    return [L, Math.sqrt(A * A + B * B), h];
}

// OKLCH to linear sRGB, unclamped (out of gamut when a channel leaves [0, 1]).
function oklchToLinear(L, C, h) {
    const a = C * Math.cos(h * Math.PI / 180), b = C * Math.sin(h * Math.PI / 180);
    const l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
    const m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
    const s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3);
    return [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    ];
}

function inGamut(lin) {
    return lin.every(function (c) { return c >= -1e-4 && c <= 1 + 1e-4; });
}

// Lower chroma at fixed L and h until the colour fits sRGB (12-step bisection).
function gamutMap(L, C, h) {
    if (inGamut(oklchToLinear(L, C, h)))
        return rgbFromLinear(oklchToLinear(L, C, h));
    let lo = 0, hi = C;
    for (let i = 0; i < 12; i++) {
        const mid = (lo + hi) / 2;
        if (inGamut(oklchToLinear(L, mid, h))) lo = mid; else hi = mid;
    }
    return rgbFromLinear(oklchToLinear(L, lo, h));
}

function rgbFromLinear(lin) {
    return lin.map(function (c) { return fromLinear(Math.max(0, Math.min(1, c))); });
}

// pixels: RGBA bytes (Canvas getImageData). palette: hex strings without '#'.
function analyse(pixels, palette) {
    const bins = [];
    for (let i = 0; i < 24; i++) bins.push({ n: 0, c: 0, x: 0, y: 0 });
    let total = 0;
    for (let i = 0; i + 3 < pixels.length; i += 4) {
        if (pixels[i + 3] < 128) continue;
        const rgb = [pixels[i], pixels[i + 1], pixels[i + 2]];
        total++;
        const o = rgbToOklch(rgb);
        if (o[1] < 0.035) continue;
        const bin = bins[Math.floor(o[2] / 15) % 24];
        bin.n++;
        bin.c += o[1];
        bin.x += Math.cos(o[2] * Math.PI / 180);
        bin.y += Math.sin(o[2] * Math.PI / 180);
    }
    const bg0 = hexToRgb(palette.bg0);

    // Pick the hue bin that maximises proportion x mean chroma; at least 1 % of pixels.
    let best = null, score = 0;
    for (let i = 0; i < 24; i++) {
        const b = bins[i];
        if (total === 0 || b.n / total < 0.01) continue;
        const s = (b.n / total) * (b.c / b.n);
        if (s > score) { score = s; best = b; }
    }
    const hue = best ? (Math.atan2(best.y, best.x) * 180 / Math.PI + 360) % 360 : null;
    // Veil: bg0's lightness and chroma turned to the album's hue (bg0 itself when achromatic),
    // so a yellow album darkens into a deep brown, not into Rosé Pine's blue.
    const b0 = rgbToOklch(bg0);
    const veil = hue === null ? bg0 : gamutMap(b0[0], b0[1], hue);

    // Ceiling: the veil (opacity 1 - ceiling) over the wallpaper as Wall.qml draws it
    // (saturation 0.1) brings its 99th percentile luminance down to Y 0.06, found by bisection
    // on the actual blend so the target holds (keeps body text at 4.5:1 or better).
    const p99At = function (k) {
        const l = [];
        for (let i = 0; i + 3 < pixels.length; i += 4) {
            if (pixels[i + 3] < 128) continue;
            const g = 0.2126 * pixels[i] + 0.7152 * pixels[i + 1] + 0.0722 * pixels[i + 2];
            l.push(luminance([0, 1, 2].map(function (j) {
                return (g + (pixels[i + j] - g) * 0.1) * k + veil[j] * (1 - k);
            })));
        }
        l.sort(function (a, b) { return a - b; });
        return l.length ? l[Math.min(l.length - 1, Math.floor(l.length * 0.99))] : 0;
    };
    let ceiling = 1;
    if (p99At(1) > 0.06) {
        let lo = 0, hi = 1;
        for (let i = 0; i < 16; i++) {
            const mid = (lo + hi) / 2;
            if (p99At(mid) > 0.06) hi = mid; else lo = mid;
        }
        ceiling = lo;
    }

    let accent = hexToRgb(palette.accent), fallback = true;
    if (best) {
        const C = Math.max(0.06, Math.min(0.13, best.c / best.n));
        let L = 0.78;
        let rgb = gamutMap(L, C, hue);
        while (contrast(rgb, bg0) < 3 && L < 0.88) { L += 0.02; rgb = gamutMap(L, C, hue); }
        accent = rgb;
        fallback = false;
    }
    return {
        accent: rgbToHex(accent),
        veil: rgbToHex(veil),
        fallback: fallback,
        ceiling: ceiling,
        contrastBg0: contrast(accent, bg0)
    };
}
