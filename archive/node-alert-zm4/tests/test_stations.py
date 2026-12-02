"""Crafting stations (Data/Stations.lua, Stations.lua): data, filters, pins, tooltip, nearest, menu, commands."""
import math
import unittest

from harness import Addon

SW, IF, LOCH, DUROTAR = 1453, 1455, 1432, 1411  # Stormwind City, Ironforge, Loch Modan, Durotar
BLACKSMITHING, MINING = 164, 186


def decode(packed):
    return [(int(packed[i:i + 3]) / 1000, int(packed[i + 3:i + 6]) / 1000) for i in range(0, len(packed), 6)]


class StationCase(unittest.TestCase):
    setup = None

    def setUp(self):
        self.a = Addon(type(self).setup)

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])

    # helpers -------------------------------------------------------------------
    @property
    def core(self):
        return self.a.ns.Core

    @property
    def st(self):
        return self.a.ns.Stations

    def craft_pins(self, map_id):
        self.core.Invalidate(self.core)
        pins = self.core.GetPins(self.core, map_id)
        out = {}
        for i in range(1, len(pins) + 1):
            p = pins[i]
            if p.cat == "craft":
                out.setdefault(p.type, []).append(p)
        return out

    def data(self, map_id, key):
        return decode(self.a.ns.CraftData[map_id][key])

    def tooltip_for(self, pin):
        self.core.ShowPinTooltip(self.core, self.a.lua.globals().UIParent, pin)
        t = self.a.mock.tooltip
        return [t[i] for i in range(1, len(t) + 1)]

    def waypoint(self):
        return self.a.ns.Waypoint.Current(self.a.ns.Waypoint)

    def professions(self, *pairs):
        self.a.mock.professions = self.a.table({i + 1: self.a.table({1: line, 2: rank}) for i, (line, rank) in enumerate(pairs)})
        self.a.fire("SKILL_LINES_CHANGED")


class Data(StationCase):
    def test_data_is_sane(self):
        ns = self.a.ns
        counts = {}
        for map_id, by_type in ns.CraftData.items():
            for key, packed in by_type.items():
                self.assertIsNotNone(ns.CraftTypes[key], key)
                self.assertEqual(len(packed) % 6, 0)
                for x, y in decode(packed):
                    self.assertTrue(0 <= x <= 0.999 and 0 <= y <= 0.999)
                counts[key] = counts.get(key, 0) + len(packed) // 6
        self.assertGreater(counts["anvil"], 100)
        self.assertGreater(counts["forge"], 60)
        self.assertGreater(counts["moonwell"], 25)
        self.assertGreater(counts["cookingfire"], 1000)
        for key, t in ns.CraftTypes.items():
            self.assertIn(key, counts, "a type without pins: %s" % key)
            self.assertEqual(len(t.names), 3)
            for i in range(1, len(t.skills) + 1):
                self.assertIsNotNone(ns.CraftProfessions[t.skills[i]])

    def test_underground_city_keeps_its_anvils(self):
        # QuestieDB files Undercity's anvils under Tirisfal Glades; the generator moves them
        # (UNDERGROUND), so Tirisfal keeps only Brill's, next to Brill's forge
        self.assertEqual(len(self.data(1458, "anvil")), 3)
        tirisfal = self.data(1420, "anvil")
        self.assertEqual(len(tirisfal), 2)
        for x, y in tirisfal:
            self.assertTrue(0.55 < x < 0.70 and 0.50 < y < 0.65, (x, y))

    def test_stations_are_not_loot(self):
        # their icon items (Copper Bar, Mooncloth...) must not make looting count as a station
        for key in ("anvil", "forge", "moonwell", "cookingfire"):
            self.assertIsNone(self.a.ns.NodeTypes[key].item)


class Filters(StationCase):
    def test_category_before_rares_and_on(self):
        cats = self.a.ns.Categories
        keys = [cats[i].key for i in range(1, len(cats) + 1)]
        self.assertEqual(keys.index("craft") + 1, keys.index("rare"))
        self.assertTrue(self.a.db.cats.craft)
        order = self.a.ns.TypeOrder.craft
        self.assertEqual([order[i] for i in range(1, len(order) + 1)], ["anvil", "forge", "moonwell", "cookingfire"])

    def test_city_pins_and_cooking_fires_off_by_default(self):
        pins = self.craft_pins(SW)
        self.assertEqual(sorted(pins), ["anvil", "forge", "moonwell"])
        self.assertEqual(len(pins["anvil"]), len(self.data(SW, "anvil")))
        self.assertFalse(self.core.TypeShown(self.core, "cookingfire"))
        self.core.SetTypeShown(self.core, "cookingfire", True)
        self.assertTrue(self.a.db.types.cookingfire)
        self.assertEqual(len(self.craft_pins(SW)["cookingfire"]), len(self.data(SW, "cookingfire")))
        self.core.SetTypeShown(self.core, "cookingfire", False)
        self.assertIsNone(self.a.db.types.cookingfire)  # back to its default

    def test_craft_command_toggles(self):
        self.a.slash("craft")
        self.assertFalse(self.a.db.cats.craft)
        self.assertEqual(self.craft_pins(SW), {})
        self.assertTrue(self.a.chat()[-1].endswith("Crafting stations: hidden"))
        self.a.slash("craft on")
        self.assertTrue(self.a.db.cats.craft)
        self.assertIn("anvil", self.craft_pins(SW))

    def test_select_and_clear_all_types(self):
        sub = self.a.child(self.a.open_menu(), "Crafting Stations")
        self.a.click(self.a.child(sub, "Select all types"))
        self.assertTrue(self.core.TypeShown(self.core, "cookingfire"))
        self.assertTrue(self.a.db.types.cookingfire)
        self.assertIsNone(self.a.db.types.anvil)
        self.a.click(self.a.child(sub, "Clear all types"))
        self.assertEqual(self.craft_pins(SW), {})
        self.assertFalse(self.a.db.types.anvil)
        self.assertIsNone(self.a.db.types.cookingfire)

    def test_ore_types_keep_their_old_settings(self):
        ore = self.a.child(self.a.open_menu(), "Ore Veins")
        # (the mock has no item name for Copper Ore, so the menu shows the type key)
        copper = [ore.children[i] for i in range(1, len(ore.children) + 1) if str(ore.children[i].text).startswith("copper")]
        self.a.click(copper[0])
        self.assertFalse(self.a.db.types.copper)
        self.a.click(self.a.child(ore, "Select all types"))
        self.assertIsNone(self.a.db.types.copper)

    def test_only_for_my_professions(self):
        self.a.db.craftMine = True
        self.assertEqual(sorted(self.craft_pins(SW)), ["anvil", "forge", "moonwell"], "professions unknown: no filter")
        self.professions((MINING, 120))
        self.assertEqual(sorted(self.craft_pins(SW)), ["forge"])
        self.professions((MINING, 120), (BLACKSMITHING, 90))
        self.assertEqual(sorted(self.craft_pins(SW)), ["anvil", "forge"])
        self.a.db.craftMine = False
        self.assertEqual(sorted(self.craft_pins(SW)), ["anvil", "forge", "moonwell"])


class Tooltip(StationCase):
    def test_anvil(self):
        lines = self.tooltip_for(self.craft_pins(SW)["anvil"][0])
        self.assertTrue(lines[0].endswith(" Anvil"), lines[0])
        for want in ("Crafting station", "Used for Blacksmithing", "Used for Engineering", "Click: set a waypoint"):
            self.assertIn(want, lines)
        self.assertNotIn("Possible spawn point", lines)

    def test_your_skill_and_notes(self):
        self.professions((BLACKSMITHING, 150))
        lines = self.tooltip_for(self.craft_pins(SW)["anvil"][0])
        self.assertIn("Used for Blacksmithing (your skill: 150)", lines)
        self.assertIn("Smelting", self.tooltip_for(self.craft_pins(SW)["forge"][0]))
        self.assertIn("Mooncloth", self.tooltip_for(self.craft_pins(SW)["moonwell"][0]))
        self.core.SetTypeShown(self.core, "cookingfire", True)
        self.assertIn("Or light your own: Basic Campfire", self.tooltip_for(self.craft_pins(SW)["cookingfire"][0]))

    def test_portuguese(self):
        self.core.SetLanguage(self.core, "pt")
        self.assertEqual(self.core.NodeName(self.core, "anvil"), "Bigorna")
        lines = self.tooltip_for(self.craft_pins(SW)["anvil"][0])
        self.assertIn("Estação de criação", lines)
        self.assertIn("Usada em Ferraria", lines)


class Nearest(StationCase):
    def world(self, map_id, x, y):
        r = self.a.mock.mapRects[map_id]
        return r[1], r[4] - y * (r[4] - r[2]), r[5] - x * (r[5] - r[3])

    def test_same_zone(self):
        ax, ay = self.data(SW, "anvil")[0]
        self.a.mock.player.map = SW
        self.a.put_player(ax + 0.01, ay + 0.01)  # about 21 yards away (8 counts as arrived)
        self.a.slash("nearest anvil")
        wp = self.waypoint()
        self.assertEqual((wp.map, round(wp.x, 3), round(wp.y, 3)), (SW, ax, ay))
        line = [c for c in self.a.chat() if "Nearest Anvil" in c][0]
        self.assertIn("(Stormwind City)", line)
        self.assertEqual(int(line.split(": ")[2].split(" ")[0]), round(math.hypot(0.01 * 1737.504, 0.01 * 1158.3398)))

    def test_other_zone_on_the_continent(self):
        # no moonwell in Loch Modan: the nearest one is Stormwind's, through the world positions
        self.assertIsNone(self.a.ns.CraftData[LOCH].moonwell)
        self.a.mock.player.map = LOCH
        self.a.put_player(0.5, 0.5)
        self.a.slash("nearest moonwell")
        wp = self.waypoint()
        mx, my = self.data(SW, "moonwell")[0]
        self.assertEqual((wp.map, round(wp.x, 3), round(wp.y, 3)), (SW, mx, my))
        _, px, py = self.world(LOCH, 0.5, 0.5)
        _, sx, sy = self.world(SW, mx, my)
        yards = int([c for c in self.a.chat() if "Nearest Moonwell" in c][0].split(": ")[2].split(" ")[0])
        self.assertLess(abs(yards - math.hypot(px - sx, py - sy)), 2)

    def test_other_continent_does_not_count(self):
        self.a.mock.player.map = DUROTAR  # Kalimdor: Stormwind's moonwell is on the other continent
        self.a.put_player(0.5, 0.5)
        self.a.slash("nearest moonwell")
        self.assertIsNone(self.waypoint())
        self.assertTrue(self.a.chat()[-1].endswith("No Moonwell on this continent."))

    def test_no_map_position(self):
        self.a.mock.player.x = None  # most instances
        self.a.slash("nearest anvil")
        self.assertIsNone(self.waypoint())
        self.assertTrue(self.a.chat()[-1].endswith("No map position here."))

    def test_asking_again_keeps_the_waypoint(self):
        self.a.mock.player.map = SW
        self.a.put_player(0.5, 0.5)
        self.a.slash("nearest forge")
        first = self.waypoint()
        self.a.slash("nearest forge")
        self.assertIsNotNone(self.waypoint())
        self.assertEqual(self.waypoint().key, first.key)

    def test_find_type(self):
        find = lambda text: self.st.FindType(self.st, text)  # noqa: E731
        self.assertEqual(find("anvil"), "anvil")
        self.assertEqual(find("ANV"), "anvil")
        self.assertEqual(find("forge"), "forge")
        self.assertEqual(find("cook"), "cookingfire")
        self.assertEqual(find("well"), "moonwell")
        self.assertEqual(find("bigorna"), "anvil")
        self.assertIsNone(find("xyz"))
        self.a.slash("nearest xyz")
        self.assertTrue(self.a.chat()[-1].endswith("Which station? Anvil, Forge, Moonwell, Cooking Fire"))

    def test_find_type_prefers_the_whole_name(self):
        # with WoW Forever's stations, "forge" is also part of "Master Forge"
        self.a.run("""function()
            ns.NodeTypes.masterforge = { cat = "craft", names = { "Master Forge", "Forja Mestre", "Forja de maestro" }, skills = { 164 }, order = 4 }
            table.insert(ns.TypeOrder.craft, 4, "masterforge")
        end""")
        find = lambda text: self.st.FindType(self.st, text)  # noqa: E731
        self.assertEqual(find("forge"), "forge")
        self.assertEqual(find("master"), "masterforge")
        self.assertEqual(find("master forge"), "masterforge")
        self.assertEqual(find("forja"), "forge")

    def test_menu_buttons(self):
        self.a.mock.player.map = SW
        self.a.put_player(0.5, 0.5)
        sub = self.a.child(self.a.open_menu(), "Crafting Stations")
        near = self.a.child(sub, "Waypoint to the nearest")
        self.assertEqual(len(near.children), 4)
        self.a.click(self.a.child(near, "Forge"))
        self.assertEqual(self.waypoint().map, SW)

    def test_arrow_arrives(self):
        ax, ay = self.data(SW, "anvil")[0]
        self.a.mock.player.map = SW
        self.a.put_player(ax + 0.02, ay)
        self.a.slash("nearest anvil")
        self.a.put_player(ax, ay)  # walk to it: the addon's arrow says you arrived and lets go
        self.a.frames(5)
        self.assertIsNone(self.waypoint())
        self.assertTrue(any(c.endswith("Arrived: Anvil") for c in self.a.chat()))


class Minimap(StationCase):
    def test_station_pins_on_the_minimap(self):
        ax, ay = self.data(IF, "anvil")[0]
        self.a.mock.player.map = IF
        self.a.put_player(ax, ay + 0.01)
        self.a.frames(5)
        f = self.a.mock.frames
        shown = [f[i].data.type for i in range(1, len(f) + 1)
                 if f[i].data is not None and f[i]._shown and f[i]._parent is not None
                 and f[i]._parent._name == "Minimap" and f[i].data.cat == "craft"]
        self.assertIn("anvil", shown)
        self.assertIn("forge", shown)


class Panel(StationCase):
    setup = staticmethod(lambda a: a.mock.AddWorldMap())

    def test_filter_panel_rows(self):
        self.a.db.panel.expanded.craft = True
        self.a.mock.player.map = SW
        self.core.Refresh(self.core)

        def row(label):
            f = self.a.mock.frames
            rows = [f[i] for i in range(1, len(f) + 1)
                    if f[i].entry is not None and f[i]._shown and f[i].entry.label == label]
            self.assertEqual(len(rows), 1, label)
            return rows[0]
        self.assertFalse(row("Cooking Fire").entry.get())
        self.assertTrue(row("Anvil").entry.get())
        r = row("Cooking Fire")
        r._scripts.OnClick(r)
        self.assertTrue(self.core.TypeShown(self.core, "cookingfire"))


if __name__ == "__main__":
    unittest.main()
