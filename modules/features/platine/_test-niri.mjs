// Replays a recorded niri event stream through _shell/NiriState.js.
import fs from "node:fs";
import assert from "node:assert/strict";
const src = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\n/, "");
const N = new Function(src + "; return { empty, apply, columns, casting };")();
let s = N.empty();
for (const line of fs.readFileSync(process.argv[3], "utf8").split("\n").filter(Boolean)) s = N.apply(s, JSON.parse(line));
const cols = N.columns(s, "eDP-1");
assert.ok(cols.length >= 1, "active workspace has columns");
assert.equal(cols.filter((c) => c.focused).length, 1, "exactly one focused column");
// A new window in a second column, then focus moves there and back.
s = N.apply(s, { WindowOpenedOrChanged: { window: { id: 999, workspace_id: Object.values(s.workspaces).find((w) => w.is_active).id,
  is_floating: false, layout: { pos_in_scrolling_layout: [cols.length + 1, 1], tile_size: [500, 1000] } } } });
assert.equal(N.columns(s, "eDP-1").length, cols.length + 1);
s = N.apply(s, { WindowClosed: { id: 999 } });
assert.equal(N.columns(s, "eDP-1").length, cols.length);
// Casts: a screencast starts, pauses, stops.
assert.equal(N.casting(s), false);
s = N.apply(s, { CastStartedOrChanged: { cast: { stream_id: 7, is_active: true } } });
assert.equal(N.casting(s), true);
s = N.apply(s, { CastStartedOrChanged: { cast: { stream_id: 7, is_active: false } } });
assert.equal(N.casting(s), false);
s = N.apply(s, { CastsChanged: { casts: [{ stream_id: 8, is_active: true }] } });
assert.equal(N.casting(s), true);
s = N.apply(s, { CastStopped: { stream_id: 8 } });
assert.equal(N.casting(s), false);
console.log("niri replay passed");
