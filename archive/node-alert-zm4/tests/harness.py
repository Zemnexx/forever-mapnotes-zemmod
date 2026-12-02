"""Loads ForeverMapNotes into Lua 5.1 (lupa) on top of tests/wow_mock.lua."""
import math
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
ADDON = ROOT / "ForeverMapNotes"
MOCK = Path(__file__).resolve().parent / "wow_mock.lua"
MAP = 1432  # Loch Modan: copper, tin, mithril and herbs

# Item names the client would send (herbs are recognized by their item name too).
ITEM_NAMES = {2447: "Peacebloom", 765: "Silverleaf", 2449: "Earthroot", 785: "Mageroyal"}


def toc_files():
    files = []
    for line in (ADDON / "ForeverMapNotes.toc").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and line.endswith(".lua"):
            files.append(line.replace("\\", "/"))
    return files


def toc_version():
    for line in (ADDON / "ForeverMapNotes.toc").read_text(encoding="utf-8").splitlines():
        if line.startswith("## Version:"):
            return line.split(":", 1)[1].strip()


class Addon:
    """One fresh client with the addon loaded; `setup` runs before the files load."""

    def __init__(self, setup=None, login=True):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(MOCK.read_text(encoding="utf-8"))
        self.mock = self.lua.globals().MOCK
        self.mock.version = toc_version()
        for item_id, name in ITEM_NAMES.items():
            self.mock.itemNames[item_id] = name
        if setup:
            setup(self)
        self.lua.execute("ns = {}")
        loader = self.lua.eval(
            "function(path) local chunk = assert(loadfile(path)); chunk('ForeverMapNotes', ns) end")
        for rel in toc_files():
            loader(str(ADDON / rel))
        self.ns = self.lua.globals().ns
        self.fire("ADDON_LOADED", "ForeverMapNotes")
        if login:
            self.fire("PLAYER_LOGIN")
            self.mock.RunTimers()

    # client --------------------------------------------------------------------
    def fire(self, event, *args):
        self.mock.Fire(event, *args)

    def frames(self, n, dt=1 / 60):
        self.mock.Frames(n, dt)

    def wait(self, seconds, dt=1 / 30):
        self.frames(int(round(seconds / dt)), dt)

    def run(self, code, *args):
        return self.lua.eval(code)(*args)

    def table(self, values):
        return self.lua.table_from(values)

    @property
    def db(self):
        return self.ns.Core.db

    @property
    def alert(self):
        return self.ns.Alert

    def size(self, map_id=MAP):
        s = self.mock.mapSizes[map_id]
        return s[1], s[2]

    # world ---------------------------------------------------------------------
    def pins(self, node_type, map_id=MAP):
        pins = self.ns.Core.GetPins(self.ns.Core, map_id)
        return [pins[i] for i in range(1, len(pins) + 1) if pins[i].type == node_type]

    def lonely_pin(self, node_type, gap=80):
        """A spawn pin of the type with no other pin of that type within `gap` yards."""
        w, h = self.size()
        pins = self.pins(node_type)
        for p in pins:
            if 0.15 < p.x < 0.85 and 0.15 < p.y < 0.85:
                near = [q for q in pins if q is not p
                        and math.hypot((q.x - p.x) * w, (q.y - p.y) * h) < gap]
                if not near:
                    return p
        raise AssertionError("no lonely %s pin" % node_type)

    def put_player(self, x, y, facing=None):
        self.mock.player.x = x
        self.mock.player.y = y
        if facing is not None:
            self.mock.player.facing = facing

    def player_near(self, pin, east_yards=0.0, north_yards=0.0):
        """Puts the player so the pin is east_yards east / north_yards north of you."""
        w, h = self.size()
        self.put_player(pin.x - east_yards / w, pin.y + north_yards / h)

    def add_dot(self, name, x, y, map_id=MAP, gray=False):
        dot = self.table({"name": name, "x": x, "y": y, "map": map_id, "gray": gray})
        self.mock.dots[len(self.mock.dots) + 1] = dot
        return dot

    def clear_dots(self):
        self.run("function() MOCK.dots = {}; MOCK.minimapDots = {} end")

    def minimap_dot(self, name, ux, uy):
        """A dot fixed on the minimap, ux/uy minimap units from its center (no position needed)."""
        dot = self.table({"name": name, "ux": ux, "uy": uy})
        self.mock.minimapDots[len(self.mock.minimapDots) + 1] = dot
        return dot

    def cursor_at(self, ux, uy):
        """Puts the real cursor ux/uy minimap units from the minimap's center."""
        x, y = self.mock.ScreenPoint(ux, uy)
        self.mock.cursor = self.table({1: x, 2: y})

    def report(self):
        self.slash("alert debug")
        return str(self.alert.reportText)

    def track(self, **active):
        """track(ore=True, herb=False): turns the finders on/off."""
        ids = {"ore": 2580, "herb": 2383, "treasure": 2481}
        t = self.mock.tracking
        for i in range(1, len(t) + 1):
            for cat, spell in ids.items():
                if t[i].spellID == spell and cat in active:
                    t[i].active = active[cat]

    # alert ---------------------------------------------------------------------
    def scan(self, limit=600):
        """Runs frames until a scan finishes (or `limit` frames pass); returns the scan or None."""
        before = self.alert.last
        before_t = before.t if before is not None else None
        for _ in range(limit):
            self.frames(1)
            last = self.alert.last
            if last is not None and last.t != before_t:
                return last
        return None

    def sounds(self):
        s = self.mock.sounds
        return [(s[i].id, s[i].channel) for i in range(1, len(s) + 1)]

    def chat(self):
        c = self.mock.chat
        return [c[i] for i in range(1, len(c) + 1)]

    def errors(self):
        e = self.mock.errors
        return [e[i] for i in range(1, len(e) + 1)]

    def dots(self, scan):
        d = scan.dots
        return [(d[i].name, d[i].key) for i in range(1, len(d) + 1)]

    def unknown(self, scan):
        return sorted(k for k in scan.unknown.keys())

    def slash(self, msg):
        self.lua.globals().SlashCmdList.FOREVERMAPNOTES(msg)

    # menu ----------------------------------------------------------------------
    def open_menu(self):
        self.ns.Menu.Open(self.ns.Menu)
        return self.mock.menu

    @staticmethod
    def child(desc, text):
        for i in range(1, len(desc.children) + 1):
            c = desc.children[i]
            if c.text == text:
                return c
        names = [desc.children[i].text for i in range(1, len(desc.children) + 1)]
        raise AssertionError("no menu entry %r in %r" % (text, names))

    def click(self, desc):
        """Clicks a menu entry: a checkbox/radio calls its setter, a button its callback."""
        if desc.kind in ("checkbox", "radio"):
            return desc.b()
        return desc.a()
