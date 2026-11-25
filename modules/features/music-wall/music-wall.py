"""Cover wall widget: Super+A (river's init) opens a grid of albums over the desktop. Covers are
Everforest duotone; the selected one (pointer, or h/j/k/l and arrows) shows its real colours. Enter, o or a
click plays the album in Feishin (Settings > Remote control on, port 4333, no credentials: the
firewall keeps the port local). r draws another wall; Esc or q closes.

`music-wall --daemon` (session start) stays resident and mirrors albums.json and the covers from
wall.int (homelab-cluster apps/music/wall.yaml) into ~/.cache/music-wall every 10 minutes, so the
widget opens at once and works offline with the last copy. `music-wall` toggles it."""

import json, os, random, re, subprocess, sys, threading, time, urllib.request
from pathlib import Path

import gi

gi.require_version("Gdk", "4.0")
gi.require_version("Graphene", "1.0")
gi.require_version("Gsk", "4.0")
gi.require_version("Gtk", "4.0")
gi.require_version("Gtk4LayerShell", "1.0")
from gi.repository import Gdk, GdkPixbuf, Gio, GLib, Graphene, Gsk, Gtk, Gtk4LayerShell as Layer, Pango
import websocket

BASE = os.environ.get("MUSIC_WALL_URL", "https://wall.int.abe.lc/wall/")
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "music-wall"
FEISHIN = "ws://127.0.0.1:4333"
COLS, ROWS, TILE, GAP = 10, 6, 120, 4
BIG, RECENT = 4, 16   # 2x2 tiles for the most played; then the latest additions; the rest at random

# Everforest dark (river, fuzzel, waybar)
BG, FG, GREEN, RED, GREY = "#2d353b", "#d3c6aa", "#a7c080", "#e67e80", "#859289"
CSS = f"""
window.music-wall {{ background: {BG}; border: 2px solid {GREEN}; }}
.music-wall label {{ font-family: "IosevkaTerm Nerd Font"; font-size: 16px; color: {FG}; }}
.music-wall label.dim {{ color: {GREY}; }}
.music-wall label.error {{ color: {RED}; }}
"""


ACCENT = Gdk.RGBA()
ACCENT.parse(GREEN)


def duotone():
    """Colour matrix mapping luminance to the BG..FG ramp (graphene is column-major here)."""
    a = [int(BG[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    b = [int(FG[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    m = [0.0] * 16
    for c in range(3):
        for i, w in enumerate((0.2126, 0.7152, 0.0722)):
            m[i * 4 + c] = (b[c] - a[c]) * w
    m[15] = 1.0
    return Graphene.Matrix().init_from_float(m), Graphene.Vec4().init(*a, 0)


def layout(albums, rng):
    """[(album, col, row, span)] filling COLS x ROWS: BIG most played as 2x2, then recent, then random."""
    free = [[True] * COLS for _ in range(ROWS)]
    by_plays = sorted((a for a in albums if a["plays"] > 0), key=lambda a: -a["plays"])
    big, placed = by_plays[:BIG], []
    for album in big:
        spots = [(c, r) for r in range(ROWS - 1) for c in range(COLS - 1)
                 if free[r][c] and free[r][c + 1] and free[r + 1][c] and free[r + 1][c + 1]]
        if not spots:
            break
        c, r = rng.choice(spots)
        for dr in (0, 1):
            for dc in (0, 1):
                free[r + dr][c + dc] = False
        placed.append((album, c, r, 2))
    used = {a["id"] for a, *_ in placed}
    recent = [a for a in sorted(albums, key=lambda a: a["created"] or "", reverse=True) if a["id"] not in used][:RECENT]
    used |= {a["id"] for a in recent}
    rest = [a for a in albums if a["id"] not in used]
    rng.shuffle(rest)
    cells = [(c, r) for r in range(ROWS) for c in range(COLS) if free[r][c]]
    rng.shuffle(cells)
    placed += [(a, c, r, 1) for a, (c, r) in zip(recent + rest, cells)]
    return placed


def _check():
    albums = [{"id": str(i), "plays": i % 7, "created": f"2026-{i % 12 + 1:02}"} for i in range(200)]
    tiles = layout(albums, random.Random(1))
    cover = [[0] * COLS for _ in range(ROWS)]
    for _, c, r, s in tiles:
        for dr in range(s):
            for dc in range(s):
                cover[r + dr][c + dc] += 1
    assert all(v == 1 for row in cover for v in row), "every cell exactly once"
    assert len({a["id"] for a, *_ in tiles}) == len(tiles), "no album twice"
    assert sum(s == 2 for *_, s in tiles) == BIG


_check()


def fetch(url):
    with urllib.request.urlopen(url, timeout=30) as r:
        return r.read()


def sync():
    """Mirror albums.json and new covers. True if the list changed; a failure keeps the last copy."""
    try:
        raw = fetch(BASE + "albums.json")
        albums = json.loads(raw)
        (CACHE / "c").mkdir(parents=True, exist_ok=True)
        for a in albums:
            name = a.get("cover") or ""
            if not re.fullmatch(r"[A-Za-z0-9_-]+", name):
                continue
            path = CACHE / "c" / f"{name}.jpg"
            if not path.exists():
                path.with_suffix(".tmp").write_bytes(fetch(f"{BASE}c/{name}.jpg"))
                path.with_suffix(".tmp").replace(path)
    except (OSError, ValueError) as e:
        print(f"sync: {e}", flush=True)
        return False
    index = CACHE / "albums.json"
    if index.exists() and index.read_bytes() == raw:
        return False
    (CACHE / "albums.tmp").write_bytes(raw)
    (CACHE / "albums.tmp").replace(index)
    return True


def load():
    try:
        albums = json.loads((CACHE / "albums.json").read_text())
    except (OSError, ValueError):
        return []
    return [a for a in albums if isinstance(a, dict) and isinstance(a.get("id"), str)]


class Cover(Gtk.Widget):
    """A cover, duotone unless selected. One selection for pointer and keys: no GTK focus or hover
    state, which showed two highlighted covers at once."""

    MATRIX = None

    def __init__(self, texture, album, at):
        super().__init__()
        self.texture, self.album, self.at = texture, album, at   # at: (col, row, span)
        self.selected = False

    def do_snapshot(self, snapshot):
        rect = Graphene.Rect().init(0, 0, self.get_width(), self.get_height())
        if self.texture is not None:
            if not self.selected:
                snapshot.push_color_matrix(*Cover.MATRIX)
            snapshot.append_texture(self.texture, rect)
            if not self.selected:
                snapshot.pop()
        if self.selected:
            snapshot.append_border(Gsk.RoundedRect().init_from_rect(rect, 0), [4] * 4, [ACCENT] * 4)


def step(at, key):
    """The cell next to a tile at (col, row, span) in a direction: leaves a 2x2 from its far edge."""
    col, row, span = at
    return {"l": (col + span, row), "h": (col - 1, row), "j": (col, row + span), "k": (col, row - 1)}[key]


assert step((2, 3, 2), "l") == (4, 3) and step((2, 3, 2), "j") == (2, 5) and step((2, 3, 1), "h") == (1, 3)

KEYS = {Gdk.KEY_h: "h", Gdk.KEY_Left: "h", Gdk.KEY_j: "j", Gdk.KEY_Down: "j",
        Gdk.KEY_k: "k", Gdk.KEY_Up: "k", Gdk.KEY_l: "l", Gdk.KEY_Right: "l"}


class Wall(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="lc.abe.MusicWall", flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
        self.window, self.started = None, False
        self.textures = {}
        self.cells, self.selected = {}, None
        self.albums = load()

    def do_command_line(self, command_line):
        if not self.started:
            self.setup()
        if "--daemon" in command_line.get_arguments()[1:]:
            return 0
        if self.window is not None:
            self.close()
        else:
            self.open()
        return 0

    def setup(self):
        self.hold()   # resident: syncing, and instant to open
        self.started = True
        Cover.MATRIX = duotone()
        css = Gtk.CssProvider()
        css.load_from_string(CSS)
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        def loop():
            while True:
                if sync():
                    GLib.idle_add(self.reload)
                time.sleep(600)

        threading.Thread(target=loop, daemon=True).start()

    def make_window(self):
        """A new window per opening: a layer-shell window hidden then shown again came back empty."""
        win = Gtk.Window(application=self)
        win.add_css_class("music-wall")
        Layer.init_for_window(win)
        Layer.set_namespace(win, "music-wall")
        Layer.set_layer(win, Layer.Layer.OVERLAY)
        Layer.set_keyboard_mode(win, Layer.KeyboardMode.EXCLUSIVE)   # vim keys, arrows, Enter, Esc
        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", self.on_key)
        win.add_controller(keys)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_top(16)
        box.set_margin_bottom(12)
        box.set_margin_start(16)
        box.set_margin_end(16)
        self.grid = Gtk.Grid(row_spacing=GAP, column_spacing=GAP, row_homogeneous=True, column_homogeneous=True)
        self.caption = Gtk.Label(xalign=0, ellipsize=Pango.EllipsizeMode.END)
        box.append(self.grid)
        box.append(self.caption)
        win.set_child(box)
        return win

    def reload(self):
        self.albums = load()
        return False

    def texture(self, name, px):
        key = (name, px)
        if key not in self.textures:
            try:
                pixbuf = GdkPixbuf.Pixbuf.new_from_file_at_scale(str(CACHE / "c" / f"{name}.jpg"), px, px, False)
                self.textures[key] = Gdk.Texture.new_for_pixbuf(pixbuf)
            except GLib.Error:
                self.textures[key] = None
        return self.textures[key]

    def say(self, text, kind=None):
        self.caption.set_text(text)
        self.caption.set_css_classes([kind] if kind else [])

    def open(self):
        self.window = self.make_window()
        self.window.present()
        self.fill()   # after present: tiles added before the first frame stayed blank until the pointer moved

    def close(self):
        if self.window is not None:
            self.window.destroy()
            self.window = None

    def fill(self):
        while child := self.grid.get_first_child():
            self.grid.remove(child)
        self.cells, self.selected = {}, None
        scale = self.window.get_scale_factor()
        for album, col, row, span in layout(self.albums, random.Random()):
            size = span * TILE + (span - 1) * GAP
            name = album.get("cover")
            tile = Cover(self.texture(name, size * scale) if name else None, album, (col, row, span))
            tile.set_size_request(size, size)
            motion = Gtk.EventControllerMotion()
            motion.connect("enter", lambda *_, t=tile: self.select(t))
            tile.add_controller(motion)
            click = Gtk.GestureClick()
            click.connect("released", lambda *_, t=tile: self.play(t.album))
            tile.add_controller(click)
            self.grid.attach(tile, col, row, span, span)
            for dr in range(span):
                for dc in range(span):
                    self.cells[(col + dc, row + dr)] = tile
        if not self.albums:
            self.say("Aucun album en cache : wall.int pas encore joint.", "error")
        elif self.selected is None:
            self.select(self.cells[(0, 0)])

    def select(self, tile):
        if tile is self.selected:
            return
        for t in (self.selected, tile):
            if t is not None:
                t.selected = t is tile
                t.queue_draw()
        self.selected = tile
        a = tile.album
        year = f" · {a['year']}" if a.get("year") else ""
        plays = a.get("plays") or 0
        self.say(f"{a.get('artist', '')} — {a.get('name', '')}{year} · {plays} écoute{'s' if plays > 1 else ''}")

    def on_key(self, _controller, key, _code, mods):
        if mods & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK | Gdk.ModifierType.SUPER_MASK):
            return False
        if key in (Gdk.KEY_Escape, Gdk.KEY_q):
            self.close()
        elif key == Gdk.KEY_r:
            self.fill()
        elif self.selected is None:
            return False
        elif key in (Gdk.KEY_Return, Gdk.KEY_KP_Enter, Gdk.KEY_o, Gdk.KEY_space):
            self.play(self.selected.album)
        elif key in KEYS:
            tile = self.cells.get(step(self.selected.at, KEYS[key]))
            if tile is not None:
                self.select(tile)
        else:
            return False
        return True

    def play(self, album):
        self.say(f"▶ {album.get('artist', '')} — {album.get('name', '')}")

        def run():
            env = {k: v for k, v in os.environ.items() if k not in ("LD_PRELOAD", "GSK_RENDERER")}   # ours only
            subprocess.Popen(["feishin"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            for _ in range(20):   # a cold start takes a few seconds before the remote listens
                try:
                    ws = websocket.create_connection(FEISHIN, timeout=3)
                    ws.send(json.dumps({"event": "play-album", "id": album["id"]}))
                    ws.close()
                    GLib.idle_add(lambda: self.close() or False)
                    return
                except (OSError, websocket.WebSocketException):
                    time.sleep(1)
            GLib.idle_add(lambda: self.window and self.say("Feishin ne répond pas : Paramètres › Remote control, port 4333, sans mot de passe.", "error") or False)

        threading.Thread(target=run, daemon=True).start()


sys.exit(Wall().run(sys.argv))
