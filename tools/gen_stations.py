"""Generate ForeverMapNotes/Data/Stations.lua: crafting stations (anvils, forges, ...) per zone map.

Sources (downloaded into tools/.cache, delete it to refresh):
  * CMaNGOS classic-db (github.com/cmangos/classic-db, GPL-3.0): which game objects are
    crafting stations: gameobject_template type 8 (spell focus), data0 = the focus.
    Its world positions (table gameobject) are only used to cross-check.
  * QuestieDB Forever objects (github.com/Questie/QuestieDB, GPLv3 per its LICENSE.md):
    where they are, in zone map percent, per AreaTable zone ID.
  * WoW Forever client tables via wago.tools (build below): UiMapAssignment (zone ID ->
    zone map, zone size in yards), SpellFocusObject and SkillLine (names in enUS/ptBR/esES).
  * tools/forever_stations.json (optional): hand-checked fixed locations, as a list of
    {"type": "anvil", "zone": "Mount Hyjal", "x": 51.2, "y": 42.7, "source": "..."}
    (zone = the in-game map name, x/y = map percent). For stations in WoW Forever's new
    zones, which none of the databases above has yet.

WoW Forever's own stations (Master Forge, Spinning Wheel, Loom, Sewing Machine, Tanning
Rack, Iron Oven, ...) are camp features that players place at a campfire (39 placement
spells need the "Camping Fire" focus), not fixed objects: research on 2026-11-07 found no
fixed copy anywhere (tools/research/forever_stations_2026-11-07.json). Their types below
stay so that fixed ones can be added through tools/forever_stations.json if any appear.

Run from the project folder:  python tools/gen_stations.py
"""
import collections
import csv
import gzip
import io
import json
import math
import pathlib
import re
import urllib.request

TOOLS = pathlib.Path(__file__).resolve().parent
PROJECT = TOOLS.parent
ADDON = PROJECT / "ForeverMapNotes"
CACHE = TOOLS / ".cache"
OUT = ADDON / "Data" / "Stations.lua"
RESEARCH = TOOLS / "forever_stations.json"

WAGO_BUILD = "1.60.1.70862"  # WoW Forever (wago.tools product "wowf")
QUESTIEDB = "https://raw.githubusercontent.com/Questie/QuestieDB/HEAD/data/Forever/foreverObjectDB.lua"
CMANGOS = "https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz"
LOCALES = ["enUS", "ptBR", "esES"]  # the addon's name lists: 1 = enUS, 2 = ptBR, 3 = esES

# Station types: spell focus IDs (SpellFocusObject), the professions that use them
# (SkillLine IDs), the icon, the order in the menus and how close two of them must be
# to show as one pin (yards). noteSpell: a spell whose name the tooltip adds (with
# noteFormat, a key of Locales.lua, when given).
#   164 Blacksmithing, 165 Leatherworking, 171 Alchemy, 185 Cooking, 186 Mining,
#   197 Tailoring, 202 Engineering, 333 Enchanting
TYPES = {
    "anvil": {"focus": [1], "skills": [164, 202], "iconItem": 5956, "order": 1, "merge": 12},
    "forge": {"focus": [3], "skills": [186], "iconItem": 2840, "order": 2, "merge": 12, "noteSpell": 2656},
    "moonwell": {"focus": [883], "skills": [197], "iconItem": 14342, "order": 3, "merge": 12, "noteSpell": 18560},
    "cookingfire": {"focus": [4], "skills": [185], "icon": "Interface\\Icons\\Spell_Fire_Fire", "order": 20,
                    "merge": 20, "defaultOff": True, "noteSpell": 818, "noteFormat": "Or light your own: %s"},
    # WoW Forever's stations: camp features so far, no fixed locations (see the docstring)
    "masterforge": {"focus": [2261], "skills": [164], "icon": "Interface\\Icons\\Trade_BlackSmithing", "order": 4, "merge": 12},
    "spinningwheel": {"focus": [2250], "skills": [197], "icon": "Interface\\Icons\\Trade_Tailoring", "order": 5, "merge": 12},
    "loom": {"focus": [2265], "skills": [197], "icon": "Interface\\Icons\\INV_Fabric_Linen_01", "order": 6, "merge": 12},
    "sewingmachine": {"focus": [2264], "skills": [165], "icon": "Interface\\Icons\\Trade_LeatherWorking", "order": 7, "merge": 12},
    "tanningrack": {"focus": [2249], "skills": [165], "icon": "Interface\\Icons\\INV_Misc_LeatherScrap_03", "order": 8, "merge": 12},
    "ironoven": {"focus": [2257], "skills": [185], "icon": "Interface\\Icons\\INV_Misc_Food_15", "order": 9, "merge": 12},
    "workbench": {"focus": [2267], "skills": [202], "icon": "Interface\\Icons\\Trade_Engineering", "order": 10, "merge": 12},
    "arcaneforge": {"focus": [2266], "skills": [333], "icon": "Interface\\Icons\\Trade_Engraving", "order": 11, "merge": 12},
    "fermenter": {"focus": [2248], "skills": [171], "icon": "Interface\\Icons\\Trade_Alchemy", "order": 12, "merge": 12},
    "moltenfoundry": {"focus": [2259], "skills": [186], "icon": "Interface\\Icons\\Trade_Mining", "order": 13, "merge": 12},
    "crusadersloom": {"focus": [2230], "skills": [197], "icon": "Interface\\Icons\\INV_Fabric_Linen_01", "order": 14, "merge": 12},
    "crusaderstanningrack": {"focus": [2231], "skills": [165], "icon": "Interface\\Icons\\INV_Misc_LeatherScrap_03", "order": 15, "merge": 12},
    "radiantforge": {"focus": [2232], "skills": [164], "icon": "Interface\\Icons\\Trade_BlackSmithing", "order": 16, "merge": 12},
}
FOCUS_TO_TYPE = {f: key for key, t in TYPES.items() for f in t["focus"]}
CONTINENTS = {0, 1}  # Eastern Kingdoms, Kalimdor (instances have no map coordinates)

# Cities under another zone's ground: QuestieDB files Undercity's anvils under Tirisfal
# Glades, but standing at them the game shows the Undercity map. A spawn inside the
# city's rectangle and below this height moves from the zone's map to the city's.
UNDERGROUND = {1458: {"zone": 1420, "belowZ": 0}}  # Undercity, under Tirisfal Glades


# --------------------------------------------------------------------------- inputs
def fetch(url, dst):
    if not dst.exists():
        dst.parent.mkdir(parents=True, exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        dst.write_bytes(urllib.request.urlopen(req, timeout=300).read())
    return dst


def wago(table, locale="enUS"):
    url = "https://wago.tools/db2/%s/csv?build=%s" % (table, WAGO_BUILD)
    if locale != "enUS":
        url += "&locale=" + locale
    path = fetch(url, CACHE / "wago" / ("%s.%s.csv" % (table, locale)))
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


# --------------------------------------------------------------------------- CMaNGOS dump
def sql_rows(path, table):
    """Rows of `table` in a mysqldump (INSERT INTO `t` VALUES (...),(...);) as lists of strings."""
    prefix = "INSERT INTO `%s` VALUES " % table
    with gzip.open(path, "rt", encoding="utf-8", errors="replace") as f:
        for line in f:
            if not line.startswith(prefix):
                continue
            i, n = len(prefix), len(line)
            while i < n:
                while i < n and line[i] in " ,\n\r\t;":
                    i += 1
                if i >= n or line[i] != "(":
                    break
                i += 1
                row, cur, in_str = [], [], False
                while i < n:
                    c = line[i]
                    if in_str:
                        if c == "\\":
                            cur.append(line[i + 1])
                            i += 2
                            continue
                        if c == "'":
                            in_str = False
                        else:
                            cur.append(c)
                        i += 1
                        continue
                    if c == "'":
                        in_str = True
                    elif c == ",":
                        row.append("".join(cur))
                        cur = []
                    elif c == ")":
                        row.append("".join(cur))
                        i += 1
                        break
                    else:
                        cur.append(c)
                    i += 1
                yield row


# --------------------------------------------------------------------------- QuestieDB
def questie_spawns(text, wanted):
    """{objectID: {zoneID: [(x%, y%), ...]}} for the wanted object IDs."""
    out = {}
    for oid, body in re.findall(r"^\[(\d+)\] = \{(.*)\},?$", text, re.M):
        oid = int(oid)
        if oid not in wanted:
            continue
        zones = {}
        for zone, coords in re.findall(r"\[(\d+)\]=\{((?:\{[-\d.]+,[-\d.]+\},?)*)\}", body):
            pts = [(float(a), float(b)) for a, b in re.findall(r"\{([-\d.]+),([-\d.]+)\}", coords)]
            pts = [p for p in pts if p[0] >= 0 and p[1] >= 0]
            if pts:
                zones[int(zone)] = pts
        out[oid] = zones
    return out


# --------------------------------------------------------------------------- maps
class Maps:
    """Zone maps of the Forever client: AreaTable zone -> UiMap, world rectangles, names."""

    def __init__(self):
        uimap = {int(r["ID"]): r for r in wago("UiMap")}
        self.name = {i: r["Name_lang"] for i, r in uimap.items()}
        self.by_area, self.rect = {}, {}
        for a in wago("UiMapAssignment"):
            ui, area, cont = int(a["UiMapID"]), int(a["AreaID"]), int(a["MapID"])
            if uimap.get(ui, {}).get("Type") != "3" or cont not in CONTINENTS:
                continue
            if (float(a["UiMin_0"]), float(a["UiMin_1"]), float(a["UiMax_0"]), float(a["UiMax_1"])) != (0, 0, 1, 1):
                continue
            r = [float(a["Region_%d" % k]) for k in range(6)]
            self.rect[ui] = {"map": cont, "minX": r[0], "minY": r[1], "maxX": r[3], "maxY": r[4]}
            if area:
                self.by_area.setdefault(area, ui)
        self.by_name = {}
        for ui in self.rect:
            self.by_name.setdefault(self.name[ui].lower(), ui)

    def size(self, ui):
        r = self.rect[ui]
        return r["maxY"] - r["minY"], r["maxX"] - r["minX"]  # yards west-east, north-south

    def to_zone(self, ui, wx, wy):
        """World position -> (x, y) in 0..1 of the zone map (x grows east, y grows south)."""
        r = self.rect[ui]
        return (r["maxY"] - wy) / (r["maxY"] - r["minY"]), (r["maxX"] - wx) / (r["maxX"] - r["minX"])

    def yards(self, ui, a, b):
        w, h = self.size(ui)
        return math.hypot((a[0] - b[0]) * w, (a[1] - b[1]) * h)


def merge(points, maps, ui, reach):
    """Points closer than `reach` yards become one (their middle). Keeps the order stable."""
    groups = []
    for p in sorted(points):
        for g in groups:
            if maps.yards(ui, g["c"], p) < reach:
                g["pts"].append(p)
                n = len(g["pts"])
                g["c"] = (sum(q[0] for q in g["pts"]) / n, sum(q[1] for q in g["pts"]) / n)
                break
        else:
            groups.append({"c": p, "pts": [p]})
    return [g["c"] for g in groups]


def pack(x, y):
    px, py = int(math.floor(x * 1000 + 0.5)), int(math.floor(y * 1000 + 0.5))
    if not (0 <= px <= 999 and 0 <= py <= 999):
        return None
    return "%03d%03d" % (px, py)


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


# --------------------------------------------------------------------------- main
def main():
    maps = Maps()
    report = []

    # which objects are stations (CMaNGOS templates)
    dump = fetch(CMANGOS, CACHE / "classicdb.sql.gz")
    station_type, names_of = {}, {}
    for r in sql_rows(dump, "gameobject_template"):
        if r[1] == "8" and int(r[8]) in FOCUS_TO_TYPE:
            station_type[int(r[0])] = FOCUS_TO_TYPE[int(r[8])]
            names_of[int(r[0])] = r[3]
    world = collections.defaultdict(list)
    for r in sql_rows(dump, "gameobject"):
        oid = int(r[1])
        if oid in station_type and int(r[2]) in CONTINENTS:
            world[oid].append((int(r[2]), float(r[4]), float(r[5]), float(r[6])))

    # where they are (QuestieDB)
    qtext = fetch(QUESTIEDB, TOOLS / ".questiedb" / "data/Forever/foreverObjectDB.lua").read_text(encoding="utf-8")
    spawns = questie_spawns(qtext, set(station_type))
    points = collections.defaultdict(list)  # (uiMap, type) -> [(x, y)]
    unmapped = collections.Counter()
    for oid, zones in spawns.items():
        for zone, pts in zones.items():
            ui = maps.by_area.get(zone)
            if ui is None:
                unmapped[zone] += len(pts)
                continue
            points[(ui, station_type[oid])] += [(x / 100, y / 100) for x, y in pts]

    # underground cities: move their spawns from the zone above to the city
    moved = 0
    for oid, ws in world.items():
        key = station_type[oid]
        for cont, wx, wy, wz in ws:
            for city, rule in UNDERGROUND.items():
                rect = maps.rect[city]
                if not (rect["map"] == cont and wz < rule["belowZ"]
                        and rect["minX"] <= wx <= rect["maxX"] and rect["minY"] <= wy <= rect["maxY"]):
                    continue
                zone = rule["zone"]
                above = maps.to_zone(zone, wx, wy)
                pts = points.get((zone, key), [])
                hits = [p for p in pts if maps.yards(zone, p, above) < 5]
                for p in hits:
                    pts.remove(p)
                if hits:
                    points[(city, key)].append(maps.to_zone(city, wx, wy))
                    moved += 1
    report.append("moved to underground cities: %d spawns" % moved)

    # cross-check: every CMaNGOS world spawn should sit on a QuestieDB spot of that object
    checked, close, far = 0, 0, []
    for oid, ws in world.items():
        for cont, wx, wy, _ in ws:
            best = None
            for zone, pts in spawns.get(oid, {}).items():
                ui = maps.by_area.get(zone)
                if ui is None or maps.rect[ui]["map"] != cont:
                    continue
                zx, zy = maps.to_zone(ui, wx, wy)
                for x, y in pts:
                    d = maps.yards(ui, (zx, zy), (x / 100, y / 100))
                    best = d if best is None else min(best, d)
            checked += 1
            if best is not None and best < 5:
                close += 1
            else:
                far.append((oid, names_of[oid], cont, round(wx), round(wy), None if best is None else round(best)))
    report.append("cross-check: %d of %d CMaNGOS world spawns are within 5 yards of a QuestieDB spot" % (close, checked))
    for f in far[:12]:
        report.append("  not matched: object %d %s map %d (%d, %d), nearest %s yd" % f)

    # hand-checked WoW Forever stations
    research = json.loads(RESEARCH.read_text(encoding="utf-8")) if RESEARCH.exists() else []
    used = 0
    for e in research:
        key = e["type"]
        ui = maps.by_name.get(e["zone"].lower())
        if key not in TYPES or ui is None or e.get("x") is None:
            report.append("  research entry skipped: %s" % json.dumps(e)[:160])
            continue
        points[(ui, key)].append((e["x"] / 100, e["y"] / 100))
        used += 1
    report.append("research entries used: %d of %d" % (used, len(research)))

    # merge close spots and pack
    data = collections.defaultdict(dict)
    counts = collections.Counter()
    for (ui, key), pts in sorted(points.items()):
        merged = merge(pts, maps, ui, TYPES[key]["merge"])
        packed = [p for p in (pack(x, y) for x, y in merged) if p]
        if packed:
            data[ui][key] = "".join(sorted(set(packed)))
            counts[key] += len(set(packed))
    empty = []
    for key in sorted(TYPES, key=lambda k: TYPES[k]["order"]):
        raw = sum(len(v) for (ui, k), v in points.items() if k == key)
        if raw:
            report.append("%-22s %4d spots -> %4d pins" % (key, raw, counts[key]))
        else:
            empty.append(key)
    if empty:
        report.append("no fixed spots (left out): %s" % ", ".join(empty))
    if unmapped:
        report.append("zone IDs without a zone map (skipped): %s" % dict(unmapped.most_common(10)))

    # names (station: SpellFocusObject, professions: SkillLine)
    focus_names = {loc: {int(r["ID"]): r["Name_lang"] for r in wago("SpellFocusObject", loc)} for loc in LOCALES}
    skill_names = {loc: {int(r["ID"]): r["DisplayName_lang"] for r in wago("SkillLine", loc)} for loc in LOCALES}
    note_ids = {t["noteSpell"] for t in TYPES.values() if "noteSpell" in t}
    spell_names = {loc: {int(r["ID"]): r["Name_lang"] for r in wago("SpellName", loc) if int(r["ID"]) in note_ids}
                   for loc in LOCALES}
    present = {k for v in data.values() for k in v}

    out = [
        "-- AUTO-GENERATED by tools/gen_stations.py - do not edit by hand.",
        "-- Crafting stations: which game objects are stations (spell focus) from CMaNGOS classic-db",
        "-- (github.com/cmangos/classic-db, GPL-3.0); positions from QuestieDB Forever data",
        "-- (github.com/Questie/QuestieDB); WoW Forever's own stations from tools/forever_stations.json;",
        "-- names and zone maps from the WoW Forever client tables (wago.tools, build %s)." % WAGO_BUILD,
        "-- Coordinates are packed as XXXYYY (tenths of a percent of the zone map).",
        "",
        "local _, ns = ...",
        "",
        "-- [key] = names (1 enUS, 2 ptBR, 3 esES), professions (SkillLine IDs), icon, menu order;",
        "-- defaultOff: hidden until you tick it; note: a line for the tooltip (noteFormat: Locales.lua key)",
        "ns.CraftTypes = {",
    ]
    for key in sorted(present, key=lambda k: TYPES[k]["order"]):
        t = TYPES[key]
        names = ", ".join(lua_str(focus_names[loc][t["focus"][0]]) for loc in LOCALES)
        fields = ["names = { %s }" % names, "skills = { %s }" % ", ".join(map(str, t["skills"])), "order = %d" % t["order"]]
        if "iconItem" in t:
            fields.append("iconItem = %d" % t["iconItem"])
        else:
            fields.append("icon = %s" % lua_str(t["icon"]))
        if t.get("defaultOff"):
            fields.append("defaultOff = true")
        if "noteSpell" in t:
            fields.append("note = { %s }" % ", ".join(lua_str(spell_names[loc][t["noteSpell"]]) for loc in LOCALES))
        if "noteFormat" in t:
            fields.append("noteFormat = %s" % lua_str(t["noteFormat"]))
        out.append("\t%s = { %s }," % (key, ", ".join(fields)))
    out += ["}", "", "-- [SkillLine ID] = names (1 enUS, 2 ptBR, 3 esES)", "ns.CraftProfessions = {"]
    for line in sorted({s for k in present for s in TYPES[k]["skills"]}):
        out.append("\t[%d] = { %s }," % (line, ", ".join(lua_str(skill_names[loc][line]) for loc in LOCALES)))
    out += ["}", "", "ns.CraftData = {"]
    for ui in sorted(data):
        out.append("\t[%d] = { -- %s" % (ui, maps.name[ui]))
        for key in sorted(data[ui], key=lambda k: TYPES[k]["order"]):
            out.append("\t\t%s = %s," % (key, lua_str(data[ui][key])))
        out.append("\t},")
    out += ["}", ""]
    OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")
    report.append("wrote %s (%d zone maps)" % (OUT, len(data)))
    print("\n".join(report))


if __name__ == "__main__":
    main()
