"""Spawn points on the minimap (Minimap.lua styleSpawnPin): rings or faded icons let the game's tracking dot show."""
import unittest

from harness import Addon

LOCH, IRONFORGE = 1432, 1455


class SpawnStyleCase(unittest.TestCase):
    setup = None

    def setUp(self):
        self.a = Addon(type(self).setup)

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])

    def go_to(self, map_id, node_type=None):
        """Stands on the first spawn point of node_type (or the map's middle) and lets the minimap draw."""
        self.a.mock.player.map = map_id
        x, y = 0.5, 0.5
        if node_type:
            core = self.a.ns.Core
            core.Invalidate(core)
            pins = core.GetPins(core, map_id)
            pin = [pins[i] for i in range(1, len(pins) + 1) if pins[i].type == node_type][0]
            x, y = pin.x, pin.y
        self.a.put_player(x, y)
        self.a.ns.MinimapPins.Refresh(self.a.ns.MinimapPins)

    def buttons(self, cats):
        f = self.a.mock.frames
        return [f[i] for i in range(1, len(f) + 1)
                if f[i].data is not None and f[i]._shown and f[i]._parent is not None
                and f[i]._parent._name == "Minimap" and f[i].data.cat in cats]

    def set_style(self, style):
        self.a.db.spawnStyle = style
        self.a.ns.MinimapPins.Refresh(self.a.ns.MinimapPins)


class Styles(SpawnStyleCase):
    def test_rings_by_default(self):
        self.assertEqual(self.a.db.spawnStyle, "rings")
        self.go_to(LOCH, "copper")
        pins = self.buttons(("ore", "herb"))
        self.assertGreater(len(pins), 2)
        for b in pins:
            self.assertFalse(b.Icon._shown, "the icon would cover the game's dot")
            self.assertTrue(b.spawnRing is not None and b.spawnRing._shown)
            self.assertGreater(b.spawnRing._w, b._w)  # the ring sits just outside the pin's own size

    def test_faded_icons(self):
        self.go_to(LOCH, "copper")
        self.set_style("faded")
        for b in self.buttons(("ore", "herb")):
            self.assertTrue(b.Icon._shown)
            self.assertEqual(b.Icon._alpha, 0.4)
            self.assertFalse(b.spawnRing is not None and b.spawnRing._shown)

    def test_original_icons(self):
        self.go_to(LOCH, "copper")
        self.set_style("icons")
        for b in self.buttons(("ore", "herb")):
            self.assertTrue(b.Icon._shown)
            self.assertEqual(b.Icon._alpha, 1)
            self.assertFalse(b.spawnRing is not None and b.spawnRing._shown)

    def test_other_pins_keep_their_icons(self):
        self.go_to(IRONFORGE)
        stations = self.buttons(("craft",))
        self.assertGreater(len(stations), 0)
        for b in stations:
            self.assertTrue(b.Icon._shown)
            self.assertEqual(b.Icon._alpha, 1)

    def test_reused_buttons_get_their_icon_back(self):
        self.go_to(LOCH, "copper")
        self.assertGreater(len(self.buttons(("ore", "herb"))), 0)
        self.go_to(IRONFORGE)  # the same pooled buttons now draw stations
        for b in self.buttons(("craft",)):
            self.assertTrue(b.Icon._shown)
            self.assertFalse(b.spawnRing is not None and b.spawnRing._shown)


class OldSave(SpawnStyleCase):
    @staticmethod
    def setup(a):
        a.lua.execute("ForeverMapNotesDB = {minimap = true, iconScale = 1.25}")

    def test_old_save_gets_rings(self):
        self.assertEqual(self.a.db.spawnStyle, "rings")
        self.assertEqual(self.a.db.iconScale, 1.25)


class Menu(SpawnStyleCase):
    def test_menu_radios(self):
        opt = self.a.child(self.a.open_menu(), "Options")
        sub = self.a.child(opt, "Spawn points on the minimap")
        labels = [str(sub.children[i].text) for i in range(1, len(sub.children) + 1)]
        self.assertEqual(labels, ["Rings: the game's node dot shows inside", "Faded icons", "Icons"])
        self.assertTrue(sub.children[1].a())
        self.a.click(self.a.child(sub, "Faded icons"))
        self.assertEqual(self.a.db.spawnStyle, "faded")
        self.a.click(self.a.child(sub, "Icons"))
        self.assertEqual(self.a.db.spawnStyle, "icons")


if __name__ == "__main__":
    unittest.main()
