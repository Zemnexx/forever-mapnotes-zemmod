"""Checks ForeverMapNotes/Data/ZoneLevels.lua against the levels of the creatures in each zone.

For every zone map: its range in ZoneLevels.lua next to the 10th-90th percentile of the
levels of its hostile, normal (not elite or rare) creature spawns, from QuestieDB's
Forever NPCs (github.com/Questie/QuestieDB, GPLv3; downloaded into tools/.questiedb).
"!" marks a zone whose band reaches more than 2 levels outside its range. Zones with
fewer than 20 spawn levels (cities, WoW Forever's new zones so far) show "few".

Run from the project folder:  python tools/check_zone_levels.py
"""
import collections
import pathlib
import sys

from lupa import lua51

TOOLS = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import gen_stations as g  # noqa: E402  (the client's zone maps, downloads)

NPCDB = "https://raw.githubusercontent.com/Questie/QuestieDB/HEAD/data/Forever/foreverNpcDB.lua"
MARGIN = 2


def zone_levels(lua):
    """ns.ZoneLevels as {uiMapID: (min, max, approx)}."""
    lua.execute("ns = {}")
    load = lua.eval("function(path) assert(loadfile(path))('ForeverMapNotes', ns) return ns.ZoneLevels end")
    table = load(str(g.ADDON / "Data" / "ZoneLevels.lua"))
    return {int(k): (int(v[1]), int(v[2]), bool(v.approx)) for k, v in table.items()}


def creature_levels(lua, maps):
    """{uiMapID: [level, ...]}, one entry per level per spawn point."""
    path = g.fetch(NPCDB, TOOLS / ".questiedb" / "data/Forever/foreverNpcDB.lua")
    text = path.read_text(encoding="utf-8")
    start = text.index("QuestieDB.npcData = [[") + len("QuestieDB.npcData = [[")
    npcs = lua.execute(text[start:text.rindex("]]")])
    levels = collections.defaultdict(list)
    for n in npcs.values():
        lo, hi, rank, spawns, friendly = n[4], n[5], n[6], n[7], n[13]
        if friendly is not None or rank not in (0, None) or spawns is None or not lo or not hi:
            continue
        if lo <= 0 or hi > 63:
            continue
        for zone, points in spawns.items():
            ui = maps.by_area.get(zone)
            if ui is not None:
                levels[ui].extend(list(range(int(lo), int(hi) + 1)) * len(list(points.values())))
    return levels


def percentile(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(p * len(xs)))]


def main():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    maps = g.Maps()
    ranges = zone_levels(lua)
    levels = creature_levels(lua, maps)
    print("%-6s %-22s %-8s %-9s %s" % ("map", "zone", "range", "mobs", "spawn levels"))
    flagged = []
    for ui in sorted(set(maps.rect) | set(ranges), key=lambda u: (ranges.get(u, (99, 99, 0))[:2], u)):
        xs = levels.get(ui, [])
        r = ranges.get(ui)
        rng = ("%s%d-%d" % ("~" if r[2] else "", r[0], r[1])) if r else "-"
        band, mark = "few", ""
        if len(xs) >= 20:
            lo, hi = percentile(xs, 0.1), percentile(xs, 0.9)
            band = "%d-%d" % (lo, hi)
            if r and (lo < r[0] - MARGIN or hi > r[1] + MARGIN):
                mark = " !"
                flagged.append(maps.name.get(ui, ui))
        print("%-6d %-22s %-8s %-9s %d%s" % (ui, maps.name.get(ui, "?"), rng, band, len(xs), mark))
    print("outside by more than %d levels: %s" % (MARGIN, ", ".join(flagged) or "none"))


if __name__ == "__main__":
    main()
