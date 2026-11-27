// Picker matching: whole words beat subsequences, every word must match, kind prefixes filter.
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const F = new Function(src + "; return { fold, rank };")();
const mk = (kind, name, artist = "", album = "") => ({ kind, name, hay: [name, artist, album].map(F.fold) });
const items = [
  mk("artist", "Daft Punk"),
  mk("album", "Discovery", "Daft Punk"),
  mk("song", "One More Time", "Daft Punk", "Discovery"),
  mk("album", "Isles", "Bicep"),
  mk("song", "Apricots", "Bicep", "Isles"),
  mk("artist", "Björk"),
  mk("album", "Vulgar Display of Power", "Pantera"),
  mk("album", "Homework", "Daft Punk"),
  mk("playlist", "nuit"),
];
const names = (q, n = 10) => F.rank(items, q, n).map((x) => x.name);
assert.equal(names("daft")[0], "Daft Punk");
assert.deepEqual(names("dfpk").slice(0, 3).sort(), ["Daft Punk", "Discovery", "Homework"]);
assert.deepEqual(names("isle bic"), ["Isles", "Apricots"]);
assert.deepEqual(names("bjork"), ["Björk"]);
assert.deepEqual(names("t:daft"), ["One More Time"]);
assert.deepEqual(names("l:"), ["Discovery", "Isles", "Vulgar Display of Power", "Homework"]);
assert.deepEqual(names("p:nu"), ["nuit"]);
assert.deepEqual(names("zzz"), []);
assert.equal(names("", 3).length, 3);
console.log("fuzzy ok");
