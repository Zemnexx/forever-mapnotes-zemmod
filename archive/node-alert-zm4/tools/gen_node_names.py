"""Generate ForeverMapNotes/Data/NodeNames.lua: minimap tooltip name -> node type, per client locale.

Object IDs come from OBJECT_TYPES in Live.lua; names from QuestieDB's Forever data
(enUS from data/Forever/foreverObjectDB.lua, others from l10n/Forever/lookupObjects).
The QuestieDB files are downloaded into tools/.questiedb (delete it to refresh).

Run from the project folder:  python tools/gen_node_names.py
"""
import pathlib
import re
import urllib.request

PROJECT = pathlib.Path(__file__).resolve().parent.parent
ADDON = PROJECT / "ForeverMapNotes"
CACHE = pathlib.Path(__file__).resolve().parent / ".questiedb"
BASE = "https://raw.githubusercontent.com/Questie/QuestieDB/HEAD/"
LOCALES = ["ptBR", "esES", "esMX"]
OUT = ADDON / "Data" / "NodeNames.lua"


def fetch(rel):
    dst = CACHE / rel
    if not dst.exists():
        dst.parent.mkdir(parents=True, exist_ok=True)
        req = urllib.request.Request(BASE + rel, headers={"User-Agent": "fmn-gen"})
        dst.write_bytes(urllib.request.urlopen(req, timeout=120).read())
    return dst.read_text(encoding="utf-8")


def unescape(s):
    return s.replace('\\"', '"').replace("\\'", "'").replace("\\\\", "\\")


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


live = (ADDON / "Live.lua").read_text(encoding="utf-8")
block = live[live.index("local OBJECT_TYPES = {"):]
block = block[: block.index("\n}\n")]
types = {key: [int(i) for i in re.findall(r"\d+", ids)]
         for key, ids in re.findall(r"^\s*(\w+) = \{([^}]*)\}", block, re.M)}
id_to_type = {i: k for k, ids in types.items() for i in ids}

names = {"enUS": {}}
db = fetch("data/Forever/foreverObjectDB.lua")
for oid, name in re.findall(r'^\[(\d+)\] = \{"((?:[^"\\]|\\.)*)"', db, re.M):
    if int(oid) in id_to_type:
        names["enUS"][int(oid)] = unescape(name)
for loc in LOCALES:
    txt = fetch(f"l10n/Forever/lookupObjects/{loc}.lua")
    names[loc] = {int(oid): unescape(name)
                  for oid, name in re.findall(r'^\[(\d+)\] = "((?:[^"\\]|\\.)*)"', txt, re.M)
                  if int(oid) in id_to_type}

tables, problems = {}, []
for loc, m in names.items():
    by_name = {}
    for oid, name in m.items():
        t = id_to_type[oid]
        if name in by_name and by_name[name] != t:
            problems.append(f"{loc}: '{name}' is both {by_name[name]} and {t}")
        by_name.setdefault(name, t)
    tables[loc] = by_name

out = [
    "-- ForeverMapNotes - Data/NodeNames.lua",
    "-- Generated (not in game): what the minimap tooltip calls each node, per client",
    "-- language -> node type key (ns.NodeTypes). Object IDs are Live.lua's OBJECT_TYPES;",
    "-- names are from QuestieDB's Forever data (github.com/Questie/QuestieDB, GPL-3.0).",
    "-- Herbs also match their item's name (Core.lua), so herbs work in every language.",
    "",
    "local _, ns = ...",
    "",
    "ns.NodeNames = {",
]
for loc in ["enUS"] + LOCALES:
    out.append(f"\t{loc} = {{")
    for name, t in sorted(tables[loc].items(), key=lambda kv: (kv[1], kv[0])):
        out.append(f"\t\t[{lua_str(name)}] = {lua_str(t)},")
    out.append("\t},")
out += ["}", ""]
OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")

print("types", len(types), "ids", len(id_to_type))
for loc in ["enUS"] + LOCALES:
    print(loc, "names", len(tables[loc]), "ids without a name", sorted(set(id_to_type) - set(names[loc])))
for p in problems:
    print("COLLISION", p)
print("wrote", OUT)
