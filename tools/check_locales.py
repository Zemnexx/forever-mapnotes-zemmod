"""Duplicate keys in ForeverMapNotes' locale tables, and keys used in code but missing from a table.

Run from the project folder:  python tools/check_locales.py
"""
import pathlib
import re
import sys

addon = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent / "ForeverMapNotes"
text = (addon / "Locales.lua").read_text(encoding="utf-8")
KEY = re.compile(r'^\t\["((?:[^"\\]|\\.)*)"\]\s*=', re.M)
tables = {}
for name in ("ptBR", "esES"):
    s = text.index("ns.Locales.%s = {" % name)
    e = text.index("\n}\n", s)
    keys = KEY.findall(text[s:e])
    tables[name] = set(keys)
    dupes = sorted(k for k in set(keys) if keys.count(k) > 1)
    print(name, len(keys), "keys; duplicates:", dupes)


def read(rel):
    return (addon / rel).read_text(encoding="utf-8")


# L["..."] in the code, plus the strings it looks up through a table field
used = set()
for f in ("Stations.lua", "Menu.lua", "FilterPanel.lua", "Core.lua", "Live.lua", "Routes.lua", "Waypoint.lua", "Minimap.lua", "Levels.lua"):
    used |= set(re.findall(r'L\["((?:[^"\\]|\\.)*)"\]', read(f)))
used |= set(re.findall(r'\{ key = "\w+", label = "([^"]+)"', read("Core.lua")))  # categories
used |= set(re.findall(r'noteFormat = "([^"]+)"', read("Data/Stations.lua")))  # station notes
for name, keys in tables.items():
    print(name, "missing:", sorted(used - keys))
