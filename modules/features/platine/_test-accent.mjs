// Build-time test of _shell/Accent.js (the same file the shell loads).
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const A = new Function(src + "; return { analyse, contrast, hexToRgb, rgbToOklch };")();
const palette = { bg0: "191724", accent: "c4a7e7" };
const solid = (rgb, n = 4096) => { const d = []; for (let i = 0; i < n; i++) d.push(...rgb, 255); return d; };

// Achromatic covers fall back to the palette accent.
for (const grey of [[128, 128, 128], [255, 255, 255], [0, 0, 0]]) {
  const r = A.analyse(solid(grey), palette);
  assert.equal(r.fallback, true);
  assert.equal(r.accent, "#c4a7e7");
}
// A saturated cover keeps its hue, with locked lightness and enough contrast on bg0.
for (const [rgb, hue] of [[[255, 0, 0], 29], [[0, 80, 255], 262], [[255, 210, 0], 92]]) {
  const r = A.analyse(solid(rgb), palette);
  assert.equal(r.fallback, false);
  const o = A.rgbToOklch(A.hexToRgb(r.accent));
  assert.ok(Math.abs(((o[2] - hue + 540) % 360) - 180) < 12, `hue ${o[2]} vs ${hue}`);
  assert.ok(o[0] > 0.76 && o[0] < 0.9, `L ${o[0]}`);
  assert.ok(r.contrastBg0 >= 3, `contrast ${r.contrastBg0}`);
}
// A black and white cover with a 3 % red logo keeps the logo.
const logo = solid([20, 20, 20], 3970).concat(solid([220, 30, 40], 126));
assert.equal(A.analyse(logo, palette).fallback, false);
// Ceiling: a white cover is pulled down, a dark one is left alone.
assert.ok(A.analyse(solid([255, 255, 255]), palette).ceiling < 0.4);
assert.equal(A.analyse(solid([30, 30, 30]), palette).ceiling, 1);
console.log("accent tests passed");
