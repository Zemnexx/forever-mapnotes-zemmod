"""The "ForeverMapNotes (ZemMod)" label, and the world map filter panel that shows it."""
import unittest

from harness import ADDON, Addon

TITLE = "|cff33ccffForever|rMapNotes (ZemMod)"


def toc():
    return (ADDON / "ForeverMapNotes.toc").read_text(encoding="utf-8").splitlines()


class Title(unittest.TestCase):
    def test_toc_title_and_unchanged_names(self):
        lines = toc()
        self.assertIn("## Title: " + TITLE, lines)
        # relabel only: the folder's saved variables and the addon ID stay the same
        self.assertIn("## SavedVariables: ForeverMapNotesDB", lines)
        self.assertIn("## SavedVariablesPerCharacter: ForeverMapNotesCharDB", lines)
        self.assertTrue(ADDON.name == "ForeverMapNotes")

    def test_title_in_game(self):
        a = Addon()
        self.assertEqual(a.ns.TITLE, TITLE)
        a.slash("craft off")
        self.assertEqual(a.chat()[-1], TITLE + ": Crafting stations: hidden")
        menu = a.open_menu()
        self.assertEqual((menu.children[1].kind, menu.children[1].text), ("title", TITLE))

    def test_saved_settings_still_load(self):
        # an older save: the settings it has are kept, new ones are added
        def setup(a):
            a.lua.execute("ForeverMapNotesDB = {minimap = false, alert = {on = false, sound = 'coins'}}")
        a = Addon(setup)
        self.assertFalse(a.db.minimap)
        self.assertEqual((a.db.alert.on, a.db.alert.sound, a.db.alert.chat), (False, "coins", False))
        self.assertTrue(a.db.cats.craft)

    def test_minimap_scan_is_gone(self):
        # the zm1-zm4 alert read the minimap (archive/node-alert-zm4); zm6's uses interact targeting
        a = Addon()
        self.assertIsNone(a.ns.NodeNames)
        self.assertIsNone(a.ns.Alert.SelfTest)
        menu = a.open_menu()
        names = [menu.children[i].text for i in range(1, len(menu.children) + 1)]
        self.assertIn("Crafting Stations", names)
        self.assertIn("Node alert sound", names)


class FilterPanel(unittest.TestCase):
    def setUp(self):
        self.a = Addon(lambda a: a.mock.AddWorldMap())

    def tearDown(self):
        self.assertEqual(self.a.errors(), [])

    def frames_with(self, test):
        f = self.a.mock.frames
        return [f[i] for i in range(1, len(f) + 1) if test(f[i])]

    def test_header_fits_the_longer_title(self):
        header = self.frames_with(lambda f: f._text and str(f._text).startswith(TITLE))
        self.assertEqual(len(header), 1)
        self.assertEqual(header[0]._font, "GameFontNormalSmall")

    def test_option_rows(self):
        rows = self.frames_with(lambda f: f.entry is not None and f._shown)
        labels = [str(r.entry.label) for r in rows]
        self.assertIn("Farm mode", labels)
        self.assertIn("Node alert sound", labels)


if __name__ == "__main__":
    unittest.main()
