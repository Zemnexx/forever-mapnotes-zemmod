"""Node alert (Alert.lua): a sound when the game's interact targeting picks a node you track (about 30 yards)."""
import math
import unittest

from harness import Addon, toc_version

COPPER, TIN, MITHRIL, MAILBOX = 1731, 1732, 2040, 142075  # game object IDs (Live.lua OBJECT_TYPES; a mailbox isn't a node)
PING, COINS, READY = 3175, 120, 8960
GAME_DEFAULTS = {"SoftTargetInteract": "1", "SoftTargetInteractArc": "0", "SoftTargetInteractRange": "10.000000"}
ALERT_ON = {"SoftTargetInteract": "3", "SoftTargetInteractArc": "2", "SoftTargetInteractRange": "30"}


class AlertCase(unittest.TestCase):
    setup = None

    def setUp(self):
        self.a = Addon(type(self).setup)

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])

    def later(self, seconds):
        self.a.mock.time = self.a.mock.time + seconds

    def lonely_pin(self, node_type, gap=80):
        w, h = self.a.size()
        pins = self.a.pins(node_type)
        for p in pins:
            if 0.15 < p.x < 0.85 and 0.15 < p.y < 0.85:
                if not [q for q in pins if q is not p and math.hypot((q.x - p.x) * w, (q.y - p.y) * h) < gap]:
                    return p
        raise AssertionError("no lonely %s pin" % node_type)

    def menu(self):
        return self.a.child(self.a.open_menu(), "Node alert sound")


class Settings(AlertCase):
    def test_defaults(self):
        alert = self.a.db.alert
        self.assertEqual((alert.on, alert.sound, alert.combat, alert.chat), (True, "ping", False, False))
        self.assertEqual(toc_version(), "1.7.0-zm6")

    def test_interact_targeting_on_at_login(self):
        self.assertEqual(self.a.cvars(), ALERT_ON)
        saved = self.a.db.alert.saved
        self.assertEqual({k: saved[k] for k in GAME_DEFAULTS}, GAME_DEFAULTS)

    def test_off_puts_your_settings_back(self):
        self.a.slash("alert off")
        self.assertEqual(self.a.cvars(), GAME_DEFAULTS)
        self.assertEqual(list(self.a.db.alert.saved.keys()), [])
        self.assertTrue(self.a.chat()[-1].endswith("Node alert sound: off"))
        self.a.slash("alert on")
        self.assertEqual(self.a.cvars(), ALERT_ON)
        self.a.slash("alert on")  # twice: the saved values stay yours, not the alert's
        self.assertEqual(self.a.db.alert.saved.SoftTargetInteract, "1")
        self.a.slash("alert")  # toggles
        self.assertEqual(self.a.cvars(), GAME_DEFAULTS)

    def test_your_later_change_is_kept(self):
        self.a.mock.cvars.SoftTargetInteract = "2"  # changed in the game's settings while the alert was on
        self.a.slash("alert off")
        cv = self.a.cvars()
        self.assertEqual(cv["SoftTargetInteract"], "2")
        self.assertEqual((cv["SoftTargetInteractArc"], cv["SoftTargetInteractRange"]), ("0", "10.000000"))

    def test_changes_wait_for_the_end_of_combat(self):
        def setup(a):
            a.mock.inCombat = True
        a = Addon(setup)
        self.assertEqual(a.cvars(), GAME_DEFAULTS)
        self.assertTrue(a.ns.Alert.pending)
        self.assertIn("Interact targeting turns on when the fight ends", self.texts(a))
        a.mock.inCombat = False
        a.fire("PLAYER_REGEN_ENABLED")
        self.assertEqual(a.cvars(), ALERT_ON)
        self.assertEqual(a.errors(), [])

    def texts(self, a):
        sub = a.child(a.open_menu(), "Node alert sound")
        return [str(sub.children[i].text) for i in range(1, len(sub.children) + 1)]

    def test_numbers_written_differently_are_the_same_setting(self):
        self.a.mock.cvars.SoftTargetInteractRange = "30.000000"  # how the game may store it
        self.assertTrue(self.a.ns.Alert.SettingsReady(self.a.ns.Alert))
        self.assertEqual([t for t in self.texts(self.a) if "Interact targeting" in t], [])
        self.a.slash("alert off")
        self.assertEqual(self.a.cvars()["SoftTargetInteractRange"], "10.000000")

    def test_menu_warns_when_interact_targeting_was_turned_off(self):
        self.a.mock.cvars.SoftTargetInteract = "0"
        self.assertIn("Interact targeting isn't set: turn the alert off and on", self.texts(self.a))


class AlreadySet(AlertCase):
    @staticmethod
    def setup(a):
        for k, v in ALERT_ON.items():
            a.mock.cvars[k] = v

    def test_settings_you_had_are_not_saved_or_undone(self):
        self.assertEqual(list(self.a.db.alert.saved.keys()), [])
        self.a.slash("alert off")
        self.assertEqual(self.a.cvars(), ALERT_ON)


class OldSave(AlertCase):
    @staticmethod
    def setup(a):
        a.lua.execute("ForeverMapNotesDB = {alert = {on = false, sound = 'coins', combat = true}}")

    def test_zm4_alert_settings_load(self):
        alert = self.a.db.alert
        self.assertEqual((alert.on, alert.sound, alert.combat), (False, "coins", True))
        self.assertEqual(self.a.cvars(), GAME_DEFAULTS, "off: the interact settings stay yours")


class Detection(AlertCase):
    def test_a_node_plays_once(self):
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.sounds(), [(PING, "Master")])
        self.a.soft_target(None)
        self.later(5)
        self.a.soft_target(COPPER, 1, "Copper Vein")  # the same vein again
        self.assertEqual(len(self.a.sounds()), 1)

    def test_another_node_plays_again(self):
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.later(3)
        self.a.soft_target(TIN, 2, "Tin Vein")
        self.assertEqual(len(self.a.sounds()), 2)

    def test_sounds_at_least_two_seconds_apart(self):
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.later(1)
        self.a.soft_target(COPPER, 2, "Copper Vein")
        self.assertEqual(len(self.a.sounds()), 1)

    def test_new_again_after_ten_minutes_away(self):
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.later(300)
        self.a.soft_target(COPPER, 1, "Copper Vein")  # still around: no sound, and it counts as seen
        self.later(400)
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(len(self.a.sounds()), 1)
        self.later(601)
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(len(self.a.sounds()), 2)

    def test_hidden_type_or_category_is_silent(self):
        self.a.db.types.copper = False
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.a.db.types.copper = None
        self.a.db.cats.ore = False
        self.a.soft_target(COPPER, 2, "Copper Vein")
        self.assertEqual(self.a.sounds(), [])

    def test_not_a_node_is_silent(self):
        self.a.soft_target(MAILBOX, 1, "Mailbox")
        self.a.soft_target(COPPER, 1, "Copper Vein", unit_type="Creature")
        self.a.soft_target(None)
        self.assertEqual(self.a.sounds(), [])

    def test_secret_target_is_silent(self):
        self.a.run("function() issecretvalue = function(v) return type(v) == 'string' and v:find('GameObject') ~= nil end end")
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.sounds(), [])

    def test_off_is_silent(self):
        self.a.slash("alert off")
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.sounds(), [])

    def test_combat(self):
        self.a.mock.inCombat = True
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.sounds(), [])
        self.a.db.alert.combat = True
        self.a.soft_target(COPPER, 2, "Copper Vein")
        self.assertEqual(len(self.a.sounds()), 1)

    def test_chosen_sound(self):
        self.a.db.alert.sound = "ready"
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.sounds(), [(READY, "Master")])

    def test_chat_message_with_distance_and_direction(self):
        self.a.db.alert.chat = True
        pin = self.lonely_pin("copper")
        w, _ = self.a.size()
        self.a.put_player(pin.x - 20 / w, pin.y)  # the vein is 20 yards east
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertTrue(self.a.chat()[-1].endswith("Copper Vein nearby: 20 yards east"), self.a.chat()[-1])

    def test_chat_message_without_a_spawn_pin(self):
        self.a.db.alert.chat = True
        self.a.put_player(0.01, 0.01)  # no copper spawn known around here
        self.a.soft_target(COPPER, 1, None)  # and the game gives no name: the type's name
        self.assertTrue(self.a.chat()[-1].endswith("copper nearby"), self.a.chat()[-1])

    def test_spawn_pin_turns_green_from_thirty_yards(self):
        pin = self.lonely_pin("copper")
        w, _ = self.a.size()
        self.a.put_player(pin.x - 30 / w, pin.y)
        self.assertIsNone(self.a.ns.Live.State(self.a.ns.Live, pin))
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.assertEqual(self.a.ns.Live.State(self.a.ns.Live, pin), "up")


class OnlyMySkill(AlertCase):
    @staticmethod
    def setup(a):
        a.mock.professions = a.table({1: a.table({1: 186, 2: 50})})  # Mining 50

    def test_skill_too_low_is_silent(self):
        self.a.db.onlyMySkill = True
        self.a.soft_target(MITHRIL, 1, "Mithril Deposit")  # needs 175
        self.assertEqual(self.a.sounds(), [])
        self.a.soft_target(COPPER, 2, "Copper Vein")
        self.assertEqual(len(self.a.sounds()), 1)


class MenuAndCommands(AlertCase):
    def test_menu(self):
        sub = self.menu()
        self.assertTrue(sub.a())
        sounds = self.a.child(sub, "Sound")
        self.assertEqual(len(sounds.children), 6)
        self.a.click(self.a.child(sounds, "Coins"))
        self.assertEqual((self.a.db.alert.sound, self.a.sounds()), ("coins", [(COINS, "Master")]))  # a preview
        self.a.click(self.a.child(sub, "Test sound"))
        self.assertEqual(self.a.sounds()[-1], (COINS, "Master"))
        self.a.click(self.a.child(sub, "Also in combat"))
        self.a.click(self.a.child(sub, "Chat message"))
        self.assertTrue(self.a.db.alert.combat and self.a.db.alert.chat)
        self.a.click(sub)
        self.assertFalse(self.a.db.alert.on)
        self.assertEqual(self.a.cvars(), GAME_DEFAULTS)

    def test_debug(self):
        self.a.slash("alert debug")
        text = "\n".join(self.a.chat())
        self.assertIn("Node alert: on, sound ping, in combat off, chat off", text)
        self.assertIn("SoftTargetInteract 3 (needs 3), SoftTargetInteractArc 2 (needs 2), SoftTargetInteractRange 30 (needs 30)", text)
        self.assertIn("interact target now: none", text)
        self.assertIn("no node heard yet", text)
        self.a.soft_target(COPPER, 1, "Copper Vein")
        self.a.slash("alert debug")
        text = "\n".join(self.a.chat())
        self.assertIn("interact target now: GameObject 1731 = copper", text)
        self.assertIn("last alert: Copper Vein (copper), 0 s ago", text)
        self.assertIn("nodes heard this session: 1", text)

    def test_test_sound_and_help(self):
        self.a.slash("alert test")
        self.assertEqual(self.a.sounds(), [(PING, "Master")])
        self.a.slash("help")
        self.assertTrue(any("/fmn alert" in c for c in self.a.chat()))


class Panel(AlertCase):
    setup = staticmethod(lambda a: a.mock.AddWorldMap())

    def test_filter_panel_row(self):
        f = self.a.mock.frames
        rows = [f[i] for i in range(1, len(f) + 1)
                if f[i].entry is not None and f[i]._shown and f[i].entry.label == "Node alert sound"]
        self.assertEqual(len(rows), 1)
        rows[0]._scripts.OnClick(rows[0])
        self.assertFalse(self.a.db.alert.on)
        self.assertEqual(self.a.cvars(), GAME_DEFAULTS)


if __name__ == "__main__":
    unittest.main()
