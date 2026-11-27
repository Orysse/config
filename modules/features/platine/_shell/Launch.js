.pragma library
// Launcher ranking, shared by Launcher.qml and the node test. Entries are plain objects
// { name, genericName, keywords }; lower rank is better, -1 drops the entry.

function rankOf(e, q) {
    const n = (e.name || "").toLowerCase();
    if (q === "")
        return 0;
    if (n.startsWith(q))
        return 0;
    if (n.split(/[\s\-_.]+/).some(function (w) { return w.startsWith(q); }))
        return 1;
    if (n.includes(q))
        return 2;
    const extra = ((e.genericName || "") + " " + (e.keywords || []).join(" ")).toLowerCase();
    if (extra.includes(q))
        return 3;
    // Letters in order: "ffx" finds Firefox.
    let i = 0;
    for (let k = 0; k < n.length && i < q.length; k++)
        if (n[k] === q[i])
            i++;
    return i === q.length ? 4 : -1;
}

function rank(entries, query, limit) {
    const q = query.trim().toLowerCase();
    return entries
        .map(function (e) { return { e: e, r: rankOf(e, q) }; })
        .filter(function (x) { return x.r >= 0; })
        .sort(function (a, b) { return a.r - b.r || a.e.name.localeCompare(b.e.name); })
        .slice(0, limit)
        .map(function (x) { return x.e; });
}

// Substring filter that keeps the given order (clipboard history: newest first).
function filter(items, query, limit) {
    const q = query.trim().toLowerCase();
    return items.filter(function (x) { return x.name.toLowerCase().includes(q); }).slice(0, limit);
}

// Calculator for "=" queries: + - * / % ^, parentheses, decimals with "." or ",".
// A small parser rather than eval: the query is typed text and never runs as code.
function calc(text) {
    const src = text.replace(/,/g, ".").replace(/\s+/g, "");
    let i = 0;
    function peek() { return src[i]; }
    function num() {
        const m = /^\d*\.?\d+(e[+-]?\d+)?/i.exec(src.slice(i));
        if (!m) throw "number";
        i += m[0].length;
        return parseFloat(m[0]);
    }
    function atom() {
        if (peek() === "-") { i++; return -atom(); }
        if (peek() === "+") { i++; return atom(); }
        if (peek() === "(") {
            i++;
            const v = sum();
            if (peek() !== ")") throw "paren";
            i++;
            return v;
        }
        return num();
    }
    function power() {
        const b = atom();
        if (peek() === "^") { i++; return Math.pow(b, power()); }
        return b;
    }
    function product() {
        let v = power();
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            const op = src[i++];
            const r = power();
            v = op === "*" ? v * r : op === "/" ? v / r : v % r;
        }
        return v;
    }
    function sum() {
        let v = product();
        while (peek() === "+" || peek() === "-") {
            const op = src[i++];
            const r = product();
            v = op === "+" ? v + r : v - r;
        }
        return v;
    }
    try {
        if (src === "") return null;
        const v = sum();
        return i === src.length && isFinite(v) ? v : null;
    } catch (e) {
        return null;
    }
}

// Session actions, shared by the launcher (ranked with the apps) and the session screen.
var sessionActions = [
    { name: "Verrouiller", genericName: "session", keywords: ["lock"], argv: ["quickshell", "ipc", "call", "lock", "lock"] },
    { name: "Veille", genericName: "session", keywords: ["suspend", "sleep"], argv: ["systemctl", "suspend"] },
    { name: "Redémarrer", genericName: "session", keywords: ["reboot", "restart"], argv: ["systemctl", "reboot"] },
    { name: "Éteindre", genericName: "session", keywords: ["poweroff", "shutdown"], argv: ["systemctl", "poweroff"] },
    // niri still asks: a stray Enter in the launcher must not end the session.
    { name: "Se déconnecter", genericName: "session · niri demande confirmation", keywords: ["logout", "quit"], argv: ["niri", "msg", "action", "quit"] }
];

// How well an entry matches, 0..1, for the launcher's level meter: by kind of match, then by how
// much of the name the query covers.
function score(e, query) {
    const q = query.trim().toLowerCase();
    if (q === "")
        return 0;
    const r = rankOf(e, q);
    if (r < 0)
        return 0;
    const base = [1, 0.8, 0.62, 0.45, 0.3][r];
    const cover = Math.min(1, q.length / Math.max(1, (e.name || "").length));
    return Math.min(1, base * (0.75 + 0.25 * cover));
}
