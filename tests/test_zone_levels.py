"""Zone levels on the world map (Levels.lua, Data/ZoneLevels.lua): hovering a zone adds its range after the game's area label."""
import unittest

from harness import Addon

AZEROTH, KALIMDOR, EK = 947, 1414, 1415
WESTFALL, STORMWIND, SHENDRALAS, HYJAL, ZEPHRAS = 1436, 1453, 2652, 2482, 2521

YELLOW, RED, GREEN, GREY = (1.0, 0.82, 0.0), (1.0, 0.1, 0.1), (0.25, 0.75, 0.25), (0.5, 0.5, 0.5)

# Every zone map of the WoW Forever client (UiMap type 3 under Azeroth, Kalimdor and the
# Eastern Kingdoms, tools/.cache/wago/UiMap.enUS.csv), and the cities, which have none.
ZONES = [1411, 1412, 1413, 1416, 1417, 1418, 1419, 1420, 1421, 1422, 1423, 1424, 1425, 1426, 1427,
         1428, 1429, 1430, 1431, 1432, 1433, 1434, 1435, 1436, 1437, 1438, 1439, 1440, 1441, 1442,
         1443, 1444, 1445, 1446, 1447, 1448, 1449, 1450, 1451, 1452, 2482, 2521, 2548, 2652]
CITIES = [1453, 1454, 1455, 1456, 1457, 1458]


class LevelsCase(unittest.TestCase):
    setup = None

    def setUp(self):
        def setup(a):
            a.mock.AddWorldMap()
            if type(self).setup:
                type(self).setup(a)
        self.a = Addon(setup)
        self.same = self.a.lua.eval("function(a, b) return rawequal(a, b) end")

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])

    def open_map(self, map_id):
        self.a.mock.worldMap = map_id
        self.a.lua.globals().WorldMapFrame.Show(self.a.lua.globals().WorldMapFrame)

    def hover(self, map_id, name, frames=2):
        """The cursor on the canvas, over the child map map_id; a few frames drawn."""
        self.a.mock.cursor.focus = True
        self.a.mock.hover = self.a.table({"mapID": map_id, "name": name, "mapType": 3})
        self.a.frames(frames)

    def level_texts(self):
        f = self.a.mock.frames
        return [f[i] for i in range(1, len(f) + 1)
                if f[i]._template == "WorldMapTextFont" and f[i]._name != "AreaLabelName"]

    def shown(self):
        """(text, color) of our levels, or None while hidden."""
        texts = self.level_texts()
        self.assertEqual(len(texts), 1)
        t = texts[0]
        if not t._shown:
            return None
        c = t._color
        return str(t._text), tuple(round(c[i], 2) for i in (1, 2, 3))

    def label(self):
        """The game's area label (the mock's AreaLabelDataProvider frame)."""
        for provider in self.a.lua.globals().WorldMapFrame.dataProviders.keys():
            if provider.Label is not None:
                return provider.Label

    def label_name(self):
        return str(self.label().Name._text)


class Hover(LevelsCase):
    def test_zone_on_a_continent(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.assertEqual(self.label_name(), "Westfall")
        self.assertEqual(self.shown(), ("(10-20)", YELLOW))

    def test_placed_after_the_game_label(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        text = self.level_texts()[0]
        point = text._point
        self.assertEqual((point[1], point[3]), ("LEFT", "RIGHT"))
        self.assertTrue(self.same(point[2], self.label().Name), "anchored to the label's name")
        self.assertTrue(self.same(text._owner._parent, self.label()), "a child of the label: its scale and strata")

    def test_color_against_your_level(self):
        self.open_map(EK)
        for level, color in ((3, RED), (9, YELLOW), (15, YELLOW), (20, YELLOW), (24, GREEN), (40, GREY)):
            self.a.mock.player.level = level
            self.hover(WESTFALL, "Westfall")
            self.assertEqual(self.shown(), ("(10-20)", color), "level %d" % level)

    def test_new_zones(self):
        self.open_map(KALIMDOR)
        self.hover(SHENDRALAS, "Shen'dralas")
        self.assertEqual(self.shown()[0], "(~40-50)", "an estimate")
        self.hover(HYJAL, "Mount Hyjal")
        self.assertEqual(self.shown()[0], "(60)")
        self.open_map(AZEROTH)  # Zephras Isle sits on the Azeroth map
        self.hover(ZEPHRAS, "Zephras Isle")
        self.assertEqual(self.shown()[0], "(1-12)")

    def test_moving_between_zones(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.hover(1431, "Duskwood")
        self.assertEqual(self.shown()[0], "(18-30)")
        self.hover(STORMWIND, "Stormwind City")
        self.assertIsNone(self.shown(), "cities have no range")
        self.hover(1429, "Elwynn Forest")
        self.assertEqual(self.shown()[0], "(1-10)")


class Hidden(LevelsCase):
    def test_cursor_off_the_canvas(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.a.mock.cursor.focus = False
        self.a.frames(2)
        self.assertIsNone(self.shown())

    def test_cursor_on_a_pin(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.a.mock.cursor.focus = False
        for pin in ("Sentinel Hill", "Westfall"):  # the label is the pin's, even with the zone's name
            self.a.mock.pinLabel = pin
            self.a.frames(2)
            self.assertEqual(self.label_name(), pin)
            self.assertIsNone(self.shown(), pin)

    def test_zone_map_itself(self):
        self.open_map(WESTFALL)  # hovering inside the zone's own map: subzone names, no levels
        self.hover(WESTFALL, "Westfall")
        self.assertIsNone(self.shown())

    def test_game_levels_win(self):
        # if the client ever gets its own levels, its label shows them and ours stays hidden
        self.a.mock.mapLevels[WESTFALL] = self.a.table([10, 20])
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.assertTrue(self.label_name().startswith("Westfall|cffffd100 (10-20)"))
        self.assertIsNone(self.shown())

    def test_unknown_zone(self):
        self.open_map(EK)
        self.hover(9999, "Some New Zone")
        self.assertIsNone(self.shown())

    def test_nothing_runs_while_the_map_is_closed(self):
        self.a.mock.cursor.focus = True
        self.a.mock.hover = self.a.table({"mapID": WESTFALL, "name": "Westfall"})
        self.a.frames(5)
        self.assertEqual(self.level_texts(), [], "the label is looked up only once the map is open")
        self.open_map(EK)
        self.a.frames(2)
        self.assertEqual(self.shown()[0], "(10-20)")


class SecretNames(LevelsCase):
    @staticmethod
    def setup(a):
        # the modern client's secret values can't be compared by addon code
        a.lua.execute("function issecretvalue(v) return v == 'Westfall' end")

    def test_secret_name_skipped(self):
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.assertIsNone(self.shown())
        self.hover(1431, "Duskwood")
        self.assertEqual(self.shown()[0], "(18-30)")


class Option(LevelsCase):
    def test_on_by_default_and_off(self):
        self.assertTrue(self.a.db.zoneLevels)
        self.open_map(EK)
        self.hover(WESTFALL, "Westfall")
        self.a.db.zoneLevels = False
        self.a.frames(2)
        self.assertIsNone(self.shown())
        self.a.db.zoneLevels = True
        self.a.frames(2)
        self.assertEqual(self.shown()[0], "(10-20)")

    def test_menu_checkbox(self):
        opt = self.a.child(self.a.open_menu(), "Options")
        names = [str(opt.children[i].text) for i in range(1, len(opt.children) + 1)]
        self.assertEqual(names[:3], ["Show on World Map", "Zone levels on the World Map", "Show on Minimap"])
        cb = self.a.child(opt, "Zone levels on the World Map")
        self.assertTrue(cb.a())
        self.a.click(cb)
        self.assertFalse(self.a.db.zoneLevels)
        self.assertFalse(cb.a())
        self.assertIsNotNone(cb.tooltip)

    def test_filter_panel_row(self):
        f = self.a.mock.frames
        rows = [f[i] for i in range(1, len(f) + 1)
                if f[i].entry is not None and f[i]._shown and str(f[i].entry.label) == "Zone levels on hover"]
        self.assertEqual(len(rows), 1)
        self.assertTrue(rows[0].entry.get())
        rows[0]._scripts.OnClick(rows[0])
        self.assertFalse(self.a.db.zoneLevels)


class OldSave(LevelsCase):
    @staticmethod
    def setup(a):
        a.lua.execute("ForeverMapNotesDB = {minimap = true, spawnStyle = 'faded'}")

    def test_old_save_gets_zone_levels(self):
        self.assertTrue(self.a.db.zoneLevels)
        self.assertEqual(self.a.db.spawnStyle, "faded")


class Data(unittest.TestCase):
    def setUp(self):
        self.a = Addon()

    def test_every_zone_has_a_range(self):
        levels = self.a.ns.ZoneLevels
        for z in ZONES:
            r = levels[z]
            self.assertIsNotNone(r, z)
            self.assertTrue(1 <= r[1] <= r[2] <= 60, (z, r[1], r[2]))
        for c in CITIES:
            self.assertIsNone(levels[c], c)
        self.assertEqual(sorted(levels.keys()), sorted(ZONES))

    def test_only_shendralas_is_an_estimate(self):
        levels = self.a.ns.ZoneLevels
        self.assertEqual([z for z in ZONES if levels[z].approx], [SHENDRALAS])


if __name__ == "__main__":
    unittest.main()
