// The motion curve: a critically damped spring, 0 -> 1, monotonic, durations from stiffness.
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const C = new Function(src + "; return { spring, springMs };")();
assert.equal(C.spring(0), 0);
assert.equal(C.spring(1), 1);
let prev = 0;
for (let t = 0.02; t < 1; t += 0.02) {
  const v = C.spring(t);
  assert.ok(v >= prev && v <= 1, "critically damped: never goes back, never passes the mark (t=" + t.toFixed(2) + ")");
  prev = v;
}
assert.ok(C.springMs(1000) < C.springMs(400), "stiffer settles sooner");
assert.equal(C.springMs(400), 462);
console.log("curves passed");
