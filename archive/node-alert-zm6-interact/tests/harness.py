"""Loads ForeverMapNotes into Lua 5.1 (lupa) on top of tests/wow_mock.lua."""
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
ADDON = ROOT / "ForeverMapNotes"
MOCK = Path(__file__).resolve().parent / "wow_mock.lua"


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

    def run(self, code, *args):
        return self.lua.eval(code)(*args)

    def table(self, values):
        return self.lua.table_from(values)

    @property
    def db(self):
        return self.ns.Core.db

    def put_player(self, x, y, facing=None):
        self.mock.player.x = x
        self.mock.player.y = y
        if facing is not None:
            self.mock.player.facing = facing

    def size(self, map_id=1432):
        s = self.mock.mapSizes[map_id]
        return s[1], s[2]

    def pins(self, node_type, map_id=1432):
        self.ns.Core.Invalidate(self.ns.Core)
        pins = self.ns.Core.GetPins(self.ns.Core, map_id)
        return [pins[i] for i in range(1, len(pins) + 1) if pins[i].type == node_type]

    # node alert ----------------------------------------------------------------
    def soft_target(self, object_id=None, spawn=1, name=None, unit_type="GameObject"):
        """The game's interact target becomes a game object (object_id) or nothing (None)."""
        if object_id is None:
            self.run("function() MOCK.units.softinteract = nil end")
        else:
            guid = "%s-0-4170-0-12-%d-%010X" % (unit_type, object_id, spawn)
            self.mock.units.softinteract = self.table({"guid": guid, "name": name})
        self.fire("PLAYER_SOFT_INTERACT_CHANGED")

    def sounds(self):
        s = self.mock.sounds
        return [(s[i].id, s[i].channel) for i in range(1, len(s) + 1)]

    def cvars(self):
        c = self.mock.cvars
        return {k: c[k] for k in ("SoftTargetInteract", "SoftTargetInteractArc", "SoftTargetInteractRange")}

    def chat(self):
        c = self.mock.chat
        return [c[i] for i in range(1, len(c) + 1)]

    def errors(self):
        e = self.mock.errors
        return [e[i] for i in range(1, len(e) + 1)]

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
