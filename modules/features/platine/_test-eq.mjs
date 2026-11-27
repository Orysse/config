// Equaliser reveal: empty at 0, full at 1, bounded and moving in between.
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const E = new Function(src + "; return { bands, fall };")();
const n = 48;
assert.ok(E.bands(0, n, 1.3).every((v) => v === 0), "nothing shows at t = 0");
assert.ok(E.bands(1, n, 1.3).every((v) => v === 1), "everything shows at t = 1");
for (let t = 0.05; t < 1; t += 0.05) {
  const h = E.bands(t, n, 1.3);
  assert.equal(h.length, n);
  assert.ok(h.every((v) => v >= 0 && v <= 1), "heights stay in 0..1 at t=" + t);
}
const mid = E.bands(0.4, n, 1.3);
assert.ok(Math.max(...mid) - Math.min(...mid) > 0.2, "a spectrum, not a flat wipe");
assert.ok(E.bands(0.97, n, 1.3).every((v) => v > 0.9), "almost full just before the end");
assert.ok(E.fall(0, n, 2).every((v) => v === 1) && E.fall(1, n, 2).every((v) => v === 0), "the fall starts full and ends empty");
console.log("eq bands passed");
