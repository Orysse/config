// Launcher ranking: prefix beats word beats substring beats keywords beats subsequence.
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const L = new Function(src + "; return { rank, filter, calc, score };")();
const apps = [
  { name: "Firefox", genericName: "Web Browser", keywords: ["internet"] },
  { name: "Btop++", genericName: "System Monitor" },
  { name: "Feishin" },
  { name: "Zathura", genericName: "Document Viewer", keywords: ["pdf"] },
  { name: "Moonlight Game Streaming" },
  { name: "kitty", genericName: "Terminal emulator" },
];
const names = (q) => L.rank(apps, q, 10).map((e) => e.name);
assert.deepEqual(names("fe"), ["Feishin", "Firefox"]);
assert.deepEqual(names("f").slice(0, 2), ["Feishin", "Firefox"]);
assert.deepEqual(names("game"), ["Moonlight Game Streaming"]);
assert.deepEqual(names("pdf"), ["Zathura"]);
assert.deepEqual(names("ffx"), ["Firefox"]);
assert.deepEqual(names("  KIT "), ["kitty"]);
assert.deepEqual(names("qqq"), []);
assert.equal(L.rank(apps, "", 3).length, 3);
const clip = [{ name: "b ssh key" }, { name: "a SSH host" }, { name: "c other" }];
assert.deepEqual(L.filter(clip, "ssh", 5).map((x) => x.name), ["b ssh key", "a SSH host"]);
assert.equal(L.calc("1+2*3"), 7);
assert.equal(L.calc("(1+2)*3"), 9);
assert.equal(L.calc("2^3^2"), 512);
assert.equal(L.calc("-4 + 1,5"), -2.5);
assert.equal(L.calc("10 % 3"), 1);
assert.equal(L.calc("1/0"), null);
assert.equal(L.calc("1+"), null);
assert.equal(L.calc("alert(1)"), null);
assert.equal(L.calc("2)"), null);
assert.ok(L.score(apps[0], "firefox") > L.score(apps[0], "fi"), "a fuller query scores higher");
assert.ok(L.score(apps[0], "fi") > L.score(apps[0], "ffx"), "a prefix beats letters in order");
assert.equal(L.score(apps[0], "qqq"), 0);
assert.equal(L.score(apps[0], ""), 0);
console.log("launch ranking passed");
