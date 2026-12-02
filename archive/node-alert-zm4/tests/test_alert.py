"""Node alert (Alert.lua): minimap scan, sound, filters, conditions, menu and commands."""
import math
import unittest

from harness import Addon, toc_version

PING, COINS = 3175, 120


class AlertCase(unittest.TestCase):
    def setUp(self):
        self.a = Addon()
        self.copper = self.a.lonely_pin("copper")
        # the copper spawn is 100 yards east of you, with its dot on the minimap
        self.a.player_near(self.copper, east_yards=100)
        self.dot = self.a.add_dot("Copper Vein", self.copper.x, self.copper.y)

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])
        self.assertFalse(self.a.mock.soft, "soft cursor left on")


class Basics(AlertCase):
    def test_loads_with_defaults(self):
        alert = self.a.db.alert
        self.assertEqual((alert.on, alert.sound, alert.combat, alert.chat), (True, "ping", False, False))
        self.assertEqual(toc_version(), "1.7.0-zm4")

    def test_new_node_plays_sound_once(self):
        scan = self.a.scan()
        self.assertIsNotNone(scan)
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(self.a.sounds(), [(PING, "Master")])
        for _ in range(3):
            self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1)

    def test_spawn_pin_turns_green(self):
        self.assertIsNone(self.a.ns.Live.State(self.a.ns.Live, self.copper))
        self.a.scan()
        self.assertEqual(self.a.ns.Live.State(self.a.ns.Live, self.copper), "up")

    def test_moving_keeps_the_same_node(self):
        self.a.scan()
        for east in (80, 60, 140):
            self.a.player_near(self.copper, east_yards=east, north_yards=25)
            scan = self.a.scan()
            self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)

    def test_another_node_plays_again(self):
        self.a.scan()
        self.a.wait(3)
        w, h = self.a.size()
        self.a.add_dot("Tin Vein", self.copper.x - 60 / w, self.copper.y + 70 / h)
        scan = self.a.scan()
        self.assertEqual(sorted(self.a.dots(scan)), [("Copper Vein", "copper"), ("Tin Vein", "tin")])
        self.assertEqual(len(self.a.sounds()), 2)

    def test_sounds_at_least_two_seconds_apart(self):
        self.a.scan()
        w, h = self.a.size()
        self.a.add_dot("Tin Vein", self.copper.x - 60 / w, self.copper.y + 70 / h)
        scan = self.a.scan()  # about a second later
        self.assertEqual(scan.fresh, 1)
        self.assertEqual(len(self.a.sounds()), 1)
        self.a.add_dot("Tin Vein", self.copper.x - 30 / w, self.copper.y - 90 / h)
        self.a.wait(2)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 2)

    def test_two_new_nodes_one_sound(self):
        w, h = self.a.size()
        self.a.add_dot("Tin Vein", self.copper.x - 60 / w, self.copper.y + 70 / h)
        self.a.db.alert.chat = True
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1)
        lines = [c for c in self.a.chat() if "on the minimap" in c]
        self.assertEqual(len(lines), 2)

    def test_chat_message_with_distance_and_direction(self):
        self.a.db.alert.chat = True
        self.a.scan()
        line = [c for c in self.a.chat() if "on the minimap" in c][0]
        self.assertIn("Copper Vein on the minimap:", line)
        yards = int(line.split(": ")[2].split(" ")[0])
        self.assertLess(abs(yards - 100), 15)
        self.assertTrue(line.endswith("yards east"), line)

    def test_forgotten_after_three_minutes_out_of_view(self):
        self.a.scan()
        w, _ = self.a.size()
        self.a.put_player(self.copper.x - 600 / w, self.copper.y)  # far away: no dot on the minimap
        self.a.wait(120)
        self.a.player_near(self.copper, east_yards=100)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1, "back within 3 minutes: same node")
        self.a.put_player(self.copper.x - 600 / w, self.copper.y)
        self.a.wait(200)
        self.a.player_near(self.copper, east_yards=100)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 2, "back after 3 minutes: new again")

    def test_reset_makes_visible_nodes_new(self):
        self.a.scan()
        self.a.wait(3)
        self.a.alert.Reset(self.a.alert)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 2)


class Filters(AlertCase):
    def test_hidden_type_is_silent(self):
        self.a.db.types.copper = False
        self.a.ns.Core.Invalidate(self.a.ns.Core)
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(self.a.sounds(), [])

    def test_hidden_category_is_silent(self):
        self.a.db.cats.ore = False
        self.a.ns.Core.Invalidate(self.a.ns.Core)
        self.a.scan()
        self.assertEqual(self.a.sounds(), [])

    def test_off_does_not_scan(self):
        self.a.db.alert.on = False
        before = self.a.mock.probes
        self.a.wait(5)
        self.assertEqual(self.a.mock.probes, before)
        self.assertEqual(self.a.sounds(), [])
        self.assertEqual(self.a.alert.reason, "off")


class OnlyMySkill(unittest.TestCase):
    def test_skill_too_low_is_silent(self):
        def setup(a):
            a.mock.professions = a.table({1: a.table({1: 186, 2: 50})})  # Mining 50
        a = Addon(setup)
        a.db.onlyMySkill = True
        a.ns.Core.Invalidate(a.ns.Core)
        copper = a.lonely_pin("copper")
        a.player_near(copper, east_yards=100)
        w, h = a.size()
        a.add_dot("Mithril Deposit", copper.x + 40 / w, copper.y - 60 / h)
        scan = a.scan()
        self.assertEqual(len(a.dots(scan)), 1)
        self.assertEqual(a.sounds(), [])  # mithril needs 175
        a.add_dot("Copper Vein", copper.x, copper.y)
        a.scan()
        self.assertEqual(len(a.sounds()), 1)
        self.assertEqual(a.errors(), [])


class Conditions(AlertCase):
    def assertNoScan(self, reason):
        before = self.a.mock.probes
        self.a.wait(5)
        self.assertEqual(self.a.mock.probes, before)
        self.assertEqual(self.a.sounds(), [])
        self.assertTrue(self.a.alert.reason.startswith(reason), self.a.alert.reason)

    def test_no_finder(self):
        self.a.track(ore=False)
        self.assertNoScan("no finder")

    def test_herbs_with_find_herbs(self):
        self.a.track(ore=False, herb=True)
        pb = self.a.lonely_pin("peacebloom")
        self.a.clear_dots()
        self.a.player_near(pb, east_yards=-90)
        self.a.add_dot("Peacebloom", pb.x, pb.y)
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Peacebloom", "peacebloom")])
        self.assertEqual(len(self.a.sounds()), 1)

    def test_combat(self):
        self.a.mock.inCombat = True
        self.assertNoScan("in combat")
        self.a.db.alert.combat = True
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1)

    def test_flight(self):
        self.a.mock.onTaxi = True
        self.assertNoScan("on a flight")

    def test_dead(self):
        self.a.mock.dead = True
        self.assertNoScan("dead")

    def test_cursor_on_minimap(self):
        self.a.cursor_at(10, -20)
        self.assertNoScan("your cursor is on the minimap")

    def test_minimap_mouse_over_state_does_not_stop_scans(self):
        # the pretend mouse may leave the minimap saying the mouse is over it
        scan = self.a.scan()
        self.assertTrue(self.a.run("function() return Minimap:IsMouseOver() end"))
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)

    def test_no_map_position_counts_dots(self):
        # most instances: no zone position, so a type with more dots than before is new
        self.a.mock.player.x = None
        self.a.clear_dots()
        self.a.minimap_dot("Copper Vein", 40, 30)
        scan = self.a.scan()
        self.assertFalse(scan.positioned)
        self.assertEqual(len(self.a.sounds()), 1)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1, "same dot: no new sound")
        self.a.minimap_dot("Copper Vein", -50, -40)
        self.a.wait(3)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 2)
        self.a.run("function() table.remove(MOCK.minimapDots, 1) end")
        self.a.wait(3)
        self.a.scan()
        self.assertEqual(len(self.a.sounds()), 2, "one gone: no sound")

    def test_turning_minimap_without_facing_counts_dots(self):
        self.a.mock.rotate = True
        self.a.mock.player.facing = 1.2
        self.a.mock.hideFacing = True  # the game won't say which way you face
        scan = self.a.scan()
        self.assertFalse(scan.positioned)
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)

    def test_minimap_hidden(self):
        self.a.mock.minimap.visible = False
        self.assertNoScan("minimap hidden")

    def test_client_without_pretend_mouse(self):
        self.a.run("function() Minimap.UpdateMouseoverAtPoint = false end")
        self.assertNoScan("no pretend mouse")

    def test_cursor_moving_onto_minimap_stops_the_scan(self):
        self.a.frames(3)  # a scan is running
        self.a.cursor_at(0, 0)
        self.a.frames(20)
        self.assertIsNone(self.a.alert.last)
        self.assertEqual(self.a.sounds(), [])

    def test_finders_without_spell_ids(self):
        # recognized by the spell's name
        self.a.run("function() for _, t in ipairs(MOCK.tracking) do t.spellID = nil end end")
        self.assertEqual(len(self.a.dots(self.a.scan())), 1)
        self.assertIn("finders on: ore", self.a.report())
        self.a.track(ore=False)
        self.a.run("function() for _, t in ipairs(MOCK.tracking) do if t.name == 'Find Minerals' then t.active = false end end end")
        self.a.wait(6)
        self.assertTrue(self.a.alert.reason.startswith("no finder"))

    def test_no_finder_in_the_list_scans_anyway(self):
        self.a.run("function() MOCK.tracking = { {name = 'Track Flight Masters', active = true, type = 'townfolk'} } end")
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)


class Geometry(AlertCase):
    def assertFoundAndGreen(self):
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)
        self.assertEqual(self.a.ns.Live.State(self.a.ns.Live, self.copper), "up")
        return scan

    def test_rotating_minimap(self):
        self.a.mock.rotate = True
        self.a.mock.player.facing = 1.2
        self.a.player_near(self.copper, east_yards=70, north_yards=-90)
        self.assertFoundAndGreen()
        for facing in (2.5, 4.0, 5.9):
            self.a.mock.player.facing = facing
            self.a.scan()
        self.assertEqual(len(self.a.sounds()), 1, "turning around: same node")

    def test_scaled_and_moved_minimap(self):
        mm = self.a.mock.minimap
        mm.scale, mm.left, mm.bottom, mm.width, mm.height = 0.8, 1200, 500, 140, 140
        self.assertFoundAndGreen()

    def test_minimap_not_square(self):
        mm = self.a.mock.minimap
        mm.width, mm.height = 200, 150
        self.a.player_near(self.copper, east_yards=40, north_yards=-120)
        self.assertFoundAndGreen()
        d = self.a.alert.last.dots[1]
        w, h = self.a.size()
        self.assertLess(math.hypot((d.x - self.copper.x) * w, (d.y - self.copper.y) * h), 12)

    def test_zoomed_in(self):
        self.a.mock.radius = 120
        self.assertFoundAndGreen()

    def test_small_dots(self):
        self.a.mock.dotRadius = 6  # the grid (every 8 units) still lands inside
        self.assertFoundAndGreen()

    def test_one_dot_per_node(self):
        # a dot answers over a circle about 30 units across: many grid points, one node
        scan = self.assertFoundAndGreen()
        self.assertGreater(scan.dots[1].n, 6)

    def test_two_nodes_apart(self):
        w, h = self.a.size()
        self.a.add_dot("Copper Vein", self.copper.x, self.copper.y - 150 / h)  # 150 yards north
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper"), ("Copper Vein", "copper")])

    def test_two_nodes_close_together_are_one_dot(self):
        # known limit: dots whose circles touch read as one (one sound for both)
        w, h = self.a.size()
        self.a.add_dot("Copper Vein", self.copper.x + 20 / w, self.copper.y)
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [("Copper Vein", "copper")])
        self.assertEqual(len(self.a.sounds()), 1)

    def test_square_minimap_corner(self):
        self.a.mock.square = True
        r = self.a.mock.radius
        self.a.player_near(self.copper, east_yards=0.85 * r, north_yards=0.85 * r)  # outside the circle
        self.assertFoundAndGreen()

    def test_dot_position_is_close(self):
        scan = self.a.scan()
        d = scan.dots[1]
        w, h = self.a.size()
        off = math.hypot((d.x - self.copper.x) * w, (d.y - self.copper.y) * h)
        self.assertLess(off, 12)


class Names(unittest.TestCase):
    def found(self, a, name, node_type, gray=False):
        pin = a.lonely_pin(node_type)
        a.player_near(pin, east_yards=100)
        a.add_dot(name, pin.x, pin.y, gray=gray)
        return a.scan()

    def test_overlapping_dots_share_a_line(self):
        a = Addon()
        copper = a.lonely_pin("copper")
        a.player_near(copper, east_yards=100)
        a.add_dot("Copper Vein", copper.x, copper.y)
        a.add_dot("Tin Vein", copper.x, copper.y)
        scan = a.scan()
        self.assertEqual(sorted(a.dots(scan)), [("Copper Vein", "copper"), ("Tin Vein", "tin")])
        self.assertEqual(a.errors(), [])

    def test_cave_node_in_gray(self):
        a = Addon()
        scan = self.found(a, "Copper Vein", "copper", gray=True)
        self.assertEqual(a.dots(scan), [("Copper Vein", "copper")])

    def test_other_minimap_names_are_ignored(self):
        a = Addon()
        scan = self.found(a, "Mountaineer Kadrell", "copper")
        self.assertEqual(a.dots(scan), [])
        self.assertEqual(a.unknown(scan), ["Mountaineer Kadrell"])
        self.assertEqual(a.sounds(), [])

    def test_portuguese_client(self):
        def setup(a):
            a.mock.locale = "ptBR"
        a = Addon(setup)
        scan = self.found(a, "Veio de Cobre", "copper")
        self.assertEqual(a.dots(scan), [("Veio de Cobre", "copper")])
        self.assertEqual(len(a.sounds()), 1)

    def test_spanish_client(self):
        def setup(a):
            a.mock.locale = "esMX"
        a = Addon(setup)
        scan = self.found(a, "Filón de cobre", "copper")
        self.assertEqual(a.dots(scan), [("Filón de cobre", "copper")])

    def test_herb_by_item_name_in_any_language(self):
        def setup(a):
            a.mock.locale = "deDE"
            a.mock.itemNames[2447] = "Friedensblume"
        a = Addon(setup)
        a.track(ore=False, herb=True)
        scan = self.found(a, "Friedensblume", "peacebloom")
        self.assertEqual(a.dots(scan), [("Friedensblume", "peacebloom")])

    def test_herb_name_arriving_late(self):
        def setup(a):
            a.mock.locale = "deDE"
            a.mock.itemNames[2447] = None
        a = Addon(setup)
        a.track(ore=False, herb=True)
        scan = self.found(a, "Friedensblume", "peacebloom")
        self.assertEqual(a.dots(scan), [])
        a.mock.itemNames[2447] = "Friedensblume"
        a.fire("GET_ITEM_INFO_RECEIVED", 2447, True)
        scan = a.scan()
        self.assertEqual(a.dots(scan), [("Friedensblume", "peacebloom")])
        self.assertEqual(len(a.sounds()), 1)


class Failures(AlertCase):
    def test_error_lets_go_of_the_soft_cursor(self):
        self.a.run("function() C_TooltipInfo.GetMinimapMouseover = function() error('boom') end end")
        self.a.frames(5)
        errors = self.a.errors()
        self.assertEqual(len(errors), 1)
        self.assertIn("boom", errors[0])
        before = self.a.mock.probes
        self.a.wait(30)
        self.assertEqual(self.a.mock.probes, before, "paused after an error")
        self.assertIn("boom", str(self.a.alert.lastError))
        self.assertTrue(self.a.chat()[-1].endswith("The node alert hit an error; /fmn alert debug shows it."))
        self.a.mock.errors = self.a.table({})  # checked in tearDown

    def test_error_before_the_scan_is_caught_too(self):
        self.a.run("function() C_Minimap.GetNumTrackingTypes = function() error('tracking broke') end end")
        self.a.frames(5)  # the frame's OnUpdate must not throw
        self.assertIn("tracking broke", str(self.a.alert.lastError))
        self.assertEqual(len(self.a.errors()), 1)
        self.a.mock.errors = self.a.table({})

    def test_secret_tooltip_values_are_skipped(self):
        self.a.run("""function()
            issecretvalue = function(v) return type(v) == 'string' and v:find('Copper') ~= nil end
        end""")
        scan = self.a.scan()
        self.assertEqual(self.a.dots(scan), [])
        self.assertEqual(self.a.sounds(), [])


class MenuAndCommands(AlertCase):
    def alert_menu(self):
        return self.a.child(self.a.open_menu(), "Node alert sound")

    def test_menu_toggles_and_sounds(self):
        sub = self.alert_menu()
        self.assertTrue(sub.a())
        sounds = self.a.child(sub, "Sound")
        self.assertEqual(len(sounds.children), len(self.a.alert.SOUNDS))
        self.a.click(self.a.child(sounds, "Coins"))
        self.assertEqual(self.a.db.alert.sound, "coins")
        self.assertEqual(self.a.sounds(), [(COINS, "Master")])  # preview
        self.a.click(self.a.child(sub, "Test sound"))
        self.assertEqual(self.a.sounds()[-1], (COINS, "Master"))
        self.a.click(self.a.child(sub, "Also in combat"))
        self.a.click(self.a.child(sub, "Chat message"))
        self.assertTrue(self.a.db.alert.combat and self.a.db.alert.chat)
        self.a.click(sub)
        self.assertFalse(self.a.db.alert.on)

    def test_chosen_sound_plays_for_nodes(self):
        self.a.db.alert.sound = "ready"
        self.a.scan()
        self.assertEqual(self.a.sounds(), [(8960, "Master")])

    def test_unknown_sound_key_falls_back_to_ping(self):
        self.a.db.alert.sound = "gone"
        self.a.scan()
        self.assertEqual(self.a.sounds(), [(PING, "Master")])

    def test_slash_commands(self):
        self.a.slash("alert off")
        self.assertFalse(self.a.db.alert.on)
        self.a.slash("alert")
        self.assertTrue(self.a.db.alert.on)
        self.a.slash("alert test")
        self.assertEqual(self.a.sounds(), [(PING, "Master")])
        self.a.scan()
        self.a.mock.chat = self.a.table({})
        report = self.a.report()
        text = "\n".join(self.a.chat())
        self.assertIn("Node alert: on, sound ping", text)
        self.assertIn("1 nodes, 1 new", text)
        self.assertIn("Copper Vein (copper)", text)
        self.assertIn("finders on: ore", report)

    def test_report(self):
        self.a.mock.minimap.scale = 0.8  # (at scale 1 screen and frame units are the same)
        self.a.scan()
        report = self.a.report()
        for want in ("ForeverMapNotes 1.7.0-zm4 node alert report", "client 1.60.1 (70862), interface 16001, locale enUS",
                     "tracking list:", "1. Find Minerals | spellID 2580 | active true | type spell", "finders on: ore",
                     "usable for the scan: true", "last error: none", "Copper Vein (copper)",
                     "your last minimap hover: nothing yet"):
            self.assertIn(want, report)
        lines = report.splitlines()
        scan_way = [l for l in lines if l.startswith("self-test screen (the scan's way)")][0]
        self.assertRegex(scan_way, r"answered: Copper Vein x\d+")
        frame_way = [l for l in lines if l.startswith("self-test frame units")][0]
        self.assertNotIn("Copper", frame_way)  # the mock answers only the scan's way
        # the window with the text to copy
        self.assertEqual(str(self.a.lua.globals().ForeverMapNotesReport.edit._text), report)

    def test_report_shows_your_own_hover(self):
        self.a.scan()
        ux, uy = self.a.mock.DotOffset(self.dot)
        self.a.cursor_at(ux, uy)
        self.a.lua.globals().Minimap_OnUpdate(self.a.lua.globals().Minimap)  # the game, while you hover
        self.assertIn("your last minimap hover: 0 s ago: Copper Vein", self.a.report())
        self.assertIn("pretend mouse at your cursor", self.a.report())

    def test_help_mentions_alert(self):
        self.a.slash("help")
        self.assertTrue(any("/fmn alert" in c for c in self.a.chat()))


class Cost(AlertCase):
    def test_probes_per_frame_and_scan_rate(self):
        scan = self.a.scan()
        self.assertGreater(scan.probes, 300)
        self.assertLess(scan.probes, 700)
        start = self.a.mock.probes
        self.a.wait(10)  # standing still: a scan every 3 s
        per_second = (self.a.mock.probes - start) / 10
        self.assertLess(per_second, scan.probes / 2)


if __name__ == "__main__":
    unittest.main()
