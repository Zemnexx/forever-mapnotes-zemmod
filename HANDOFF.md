# Handoff: ForeverMapNotes (ZemMod)

_Last updated 2026-11-07. Current build: **1.7.0-zm8** (`ForeverMapNotes-1.7.0-zm8.zip`); zm6 was reverted, so zm7 and zm8 build on zm5._

A personal modification of the WoW Forever addon **ForeverMapNotes 1.7.0**
(Siberiano12, GPL-3.0), shown in game as **"ForeverMapNotes (ZemMod)"**.

- It adds **crafting stations**: anvils, forges, moonwells and cooking fires as
  a map category, with a waypoint to the nearest one.
- It draws **ore, herb and chest spawn points on the minimap as rings** by default
  (zm7), so the game's own tracking dot shows inside (§5a).
- It shows **zone levels on the world map** (zm8): hovering a zone on a continent
  map adds its recommended levels after the zone's name, e.g. "Westfall (10-20)"
  (§5b).
- **No node alert.** Both versions are archived (§4):
  - the minimap one (zm1–zm4) was broken by Blizzard's 2026-11-07 patch
  - the interact-targeting one (zm6) reached only about 15 yards in game

**Status:** built, and 54 tests pass against a mock client. **In game (user,
2026-11-07):** the crafting stations work. zm7's spawn rings and zm8's zone
levels aren't tested in game yet.

| Build | Change |
|---|---|
| zm1 | Node alert (`Alert.lua`, `Data/NodeNames.lua`), menu, `/fmn alert`, green ring from minimap dots |
| zm2 | Relabelled "ForeverMapNotes (ZemMod)"; the filter panel header shrinks its font when the title doesn't fit |
| zm3 | Crafting stations (`Stations.lua`, `Data/Stations.lua`, `tools/gen_stations.py`), `/fmn craft`, `/fmn nearest` |
| zm4 | Node alert fixes and a `/fmn alert debug` report; the report showed Blizzard's patch (§4) |
| zm5 | **Node alert removed** at the user's request (archived in `archive/node-alert-zm4/`) |
| zm6 | Node alert through interact targeting (30 yards set, about **15 in game**): reverted to zm5 at the user's request (archived in `archive/node-alert-zm6-interact/`) |
| zm7 | zm5 + spawn point styles on the minimap: rings (default), faded icons or icons, so the game's tracking dot isn't covered |
| zm8 | Zone levels when hovering a zone on the world map (`Levels.lua`, `Data/ZoneLevels.lua`, `tools/check_zone_levels.py`) |

## 1. The user and their decisions

- Same user as One Button (see `../WoW Forever - One Button/HANDOFF.md`). They
  play on another machine; this machine has no WoW install. Deliver builds as
  zips (SendUserFile).
- **Crafting stations** (zm3): "sometimes I struggle to find things like
  forges, anvils", tracked on the minimap from their world coordinates, with
  an on/off toggle. Choices I made:
  - The category is on by default. **Cooking fires are off by default**: there
    are 1,275 of them, mostly camp fires, and anyone with Cooking can light a
    Basic Campfire.
  - "Only for my professions" is off by default.
- **Node alert**:
  - zm1–zm4: a sound when a tracked node appeared on the minimap. Blizzard
    broke it on 2026-11-07 (§4), and it was removed in zm5.
  - zm6: the user asked for the **30-yard interact-targeting version**. In game
    it reached only **about 15 yards**, "so its usefulness is basically
    none", and **the user asked to revert to zm5.** Don't re-propose an
    interact-targeting alert.
    - Bigger minimap dots (`Minimap:SetIconScale`) were offered too; not asked
      for.
  - **Interact settings after zm6:** zm6 set `SoftTargetInteract` 3,
    `SoftTargetInteractArc` 2 and `SoftTargetInteractRange` 30. zm5 doesn't put
    them back, and the user asked for instructions, not a new build:
    - `/fmn alert off` while zm6 is still installed restores their own values
    - otherwise `/console SoftTargetInteract 1`, `/console
      SoftTargetInteractArc 0`, `/console SoftTargetInteractRange 10` (the
      game's defaults; use 3 for the first one if they'd used the addon's
      "Detect nodes when close (soft target)" option)
- **Zone levels** (zm8): "zone based leveling ranges on the main map, so you
  can easily spot what next area you should head to when leveling ... a hover
  option on the main map". Choices I made:
  - The range goes right after the zone name the game already shows when you
    hover a zone, as Blizzard's clients with level data do ("Westfall
    (10-20)"), in the game's own colors.
  - On by default, with a toggle in Options and in the world map filter panel.
  - New zones' ranges come from guides (§5b). Shen'dralas has no official range,
    so it shows as an estimate, "(~40-50)". Tell the user if better numbers
    turn up.
- Name: the user asked for **"ForeverMapNotes (ZemMod)"** (zm2). It is a
  relabel only, as with One Button:
  - `## Title` in the TOC and `ns.TITLE` in `Edition.lua` (the original's
    blue "Forever" color is kept)
  - the folder, SavedVariables (`ForeverMapNotesDB`, `ForeverMapNotesCharDB`),
    `/fmn` and the frame names are unchanged
  - **no folder rename, by the user's decision** (2026-11-06): they install
    and update addons manually, never through CurseForge, so don't offer it.

## 2. Project layout

| Path | What |
|---|---|
| `ForeverMapNotes/` | Working copy (the folder that gets installed) |
| `ForeverMapNotes-1.7.0.zip` | **Original** download, untouched: the baseline for diffs (its paths use backslashes) |
| `ForeverMapNotes-1.7.0-zm8.zip` | Current build for the user |
| `tests/wow_mock.lua` | Client mock: real zone rectangles for ten maps (world positions line up across zones), a recording GameTooltip, menus, an optional closed world map (`MOCK.AddWorldMap`) with the game's area label, cursor and hovered zone, quest difficulty colors |
| `tests/harness.py` | Loads the addon in TOC order into Lua 5.1 via `lupa` |
| `tests/test_stations.py` | 23 tests of the crafting stations |
| `tests/test_title.py` | 6 tests: the (ZemMod) label, old saves loading (the alert's settings are dropped), no alert left, the filter panel |
| `tests/test_spawn_style.py` | 7 tests: rings by default, faded and original icons, other pins untouched, reused buttons, old saves, the menu |
| `tests/test_zone_levels.py` | 18 tests: the hover text and its place, colors by level, new zones, when it hides (off the canvas, pins, the zone's own map, the game's own levels, secret names, map closed), the option, old saves, the data covering every zone map |
| `tools/gen_stations.py` | Regenerates `Data/Stations.lua` (§6) |
| `tools/check_locales.py` | Duplicate / missing translation keys |
| `tools/mutate.py` | The mutation checks (§8): each break run in a throwaway copy, 2-minute timeout per test run; filters by label prefix or `file=` |
| `tools/check_zone_levels.py` | Compares `Data/ZoneLevels.lua` with the creature levels of each zone (§5b) |
| `tools/research/forever_stations_2026-11-07.json` | Research notes on WoW Forever's own stations and camps, with sources |
| `tools/.cache`, `tools/.questiedb` | Downloaded inputs (CMaNGOS dump 13 MB, wago.tools CSVs, QuestieDB); delete to refresh |
| `archive/node-alert-zm4/` | The minimap node alert: the zm4 zip, its 84-test suite with the simulated minimap, `gen_node_names.py`, and a README on why it was removed |
| `archive/node-alert-zm6-interact/` | The interact-targeting node alert: the zm6 zip, `Alert.lua`, its 56-test suite, and a README |

Diff against the original:
```bash
mkdir -p "$TEMP/fmn-orig" && unzip -q ForeverMapNotes-1.7.0.zip -d "$TEMP/fmn-orig"
diff -ru "$TEMP/fmn-orig/ForeverMapNotes" ForeverMapNotes
```
`Live.lua` is identical to the original. `Minimap.lua` differs only by the spawn point styles (§5a).

## 3. Build, test, install

- **Tests:** `python -m unittest discover -s tests` from this folder (`lupa`
  is installed `--user`).
- **Zip:** `Compress-Archive -Path .\ForeverMapNotes -DestinationPath .\ForeverMapNotes-1.7.0-zmN.zip`.
  Bump `## Version` in the TOC each build and delete the previous build zip.
- **Install (user):** with WoW closed, extract into
  `World of Warcraft\_forever_\Interface\AddOns\`, replacing `ForeverMapNotes`.
  The user installs and updates everything by hand.
  - Overwriting in place is fine (choose "Replace", not "Skip"). Files a build
    removes may stay behind, but WoW only loads the files the TOC lists.
  - Watch for nesting: the TOC must end up at `AddOns\ForeverMapNotes\ForeverMapNotes.toc`.
  - A `/reload` is enough only when existing files change. The client reads
    the TOC's file list at startup, so builds that add or remove files need a
    full restart.
  - Saved settings live in `WTF\...\SavedVariables` and survive either way.

## 4. Removed: the node alert (two attempts)

1. **Minimap version (zm1–zm4)**, archived in `archive/node-alert-zm4/`.
   - It read the minimap's tracking dots through the Forever minimap's
     pretend mouse (`Minimap:SetUsingSoftCursor`, `UpdateMouseoverAtPoint`,
     `C_TooltipInfo.GetMinimapMouseover`).
   - Blizzard's update of **2026-11-07** stopped that answering for addons.
     The user's zm4 self-test got 0 of 489 points while their own hover read
     "Copper Vein". NodeSight's author confirmed it (commit f922db7).
   - No other API lists minimap blips.
2. **Interact-targeting version (zm6)**, archived in
   `archive/node-alert-zm6-interact/`.
   - It used `PLAYER_SOFT_INTERACT_CHANGED` / `UnitGUID("softinteract")`, with
     `SoftTargetInteract` 3, `SoftTargetInteractArc` 2 and
     `SoftTargetInteractRange` 30.
   - In game it reached only **about 15 yards**, matching Blizzard's note
     ("limited to tab targeting and individual interact ranges") and players'
     reports. Too short to be useful, so reverted to zm5.
3. **Lessons:**
   - Prove an undocumented in-game capability with a copyable self-test
     report before building on it. It found the zm4 cause in one round trip.
   - For range-dependent ideas, have the user measure the real range in game
     first.
4. **Leftovers:** `Core.lua` drops an old save's `alert` table when it loads
   (zm5). zm6's interact settings are not put back by zm5; the user has the
   instructions (§1).

## 5a. Spawn points on the minimap (zm7)

- **The problem** (reported in game, from the original addon):
  - The addon's minimap pins sit exactly on each spawn point, as Buttons
    above the Minimap frame.
  - The game draws its tracking dots (Find Minerals / Herbs / Treasure) as
    part of the minimap, under every frame on top of it.
  - So a pin covered the dot of an active node, and you couldn't tell an
    active node from an empty spot. No addon can draw under those dots.
- **The fix** (`Minimap.lua`, `styleSpawnPin` after `ns.StylePin` for each
  pin): ore, herb and treasure pins follow `db.spawnStyle`:
  - `"rings"` (default): the icon is hidden and a thin ring is drawn (16
    rotated segments, radius = pin size / 2 + 1). Ring colors: ore orange,
    herb cyan, treasure purple, clear of the dots' yellow and of the live
    status rings' green and red. A ring is redrawn only when its size or
    color changes.
  - `"faded"`: the icon at 40% opacity.
  - `"icons"`: the original look.
  - Other categories (stations, rares, flights, books, fish) always keep
    their icon, and a reused pool button gets its icon back.
- **Menu:** Options > "Spawn points on the minimap" (three radios). The world
  map is unchanged, since it shows no tracking dots.

## 5b. Zone levels on the world map (zm8)

- **Why it's needed:** WoW Forever's maps have no level data. Every zone's
  `UiMap.ContentTuningID` is 0, so `C_Map.GetMapLevels` returns nothing, and the
  game's area label (`AreaLabelDataProvider.lua`, which appends a colored
  "(min-max)" in clients that have the data) shows the bare name.
- **How (`Levels.lua`):**
  - A driver frame on the world map's canvas container runs only while the
    map is open.
  - It finds the game's label frame among `WorldMapFrame.dataProviders` (the
    provider whose `OnSetAreaLabel` is `AreaLabelDataProviderMixin`'s), and
    puts a `WorldMapTextFont` text in a child frame of the label, anchored
    LEFT to the label's `Name` RIGHT (+8). So it has the label's scale (0.695)
    and strata.
  - Each frame:
    - The canvas must have the mouse (`IsCanvasMouseFocus`).
    - `C_Map.GetMapInfoAtPosition` gives the zone under the cursor.
    - Its name must equal the label's current text. That excludes pins'
      labels, subzone names on a zone's own map, and labels that already carry
      the game's own levels.
    - Then it shows `(min-max)`, `(60)` for a single level, or `(~min-max)` for
      an estimate.
  - Color: the game's rule. Below the range, `GetQuestDifficultyColor(min)`;
    above it, `GetQuestDifficultyColor(max - 2)`; inside it, yellow
    (`QuestDifficultyColors.difficult`). It updates when the zone or your
    level changes.
  - Read-only: nothing of Blizzard's is changed or hooked. Secret values are
    never compared.
- **Data (`Data/ZoneLevels.lua`, hand-made):** `[uiMapID] = { min, max, approx = true }`
  for all 44 zone maps under Azeroth (947), Kalimdor (1414) and the Eastern
  Kingdoms (1415). Cities (1453–1458) have none.
  - Classic zones: the original game's ranges. `python tools/check_zone_levels.py`
    compares them with the 10th–90th percentile of the hostile normal creature
    levels per zone (QuestieDB Forever NPCs). Every zone is within a level,
    except Alterac Mountains (creatures 25–37, kept at the classic 30–40).
  - WoW Forever's new zones (no creature data yet), researched 2026-11-07:
    - **Zephras Isle 1–12** (2521, on the Azeroth map): Wowhead's zone overview;
      Wowhead's map says 3–12.
    - **Riverglades 36–44** (2548): Wowhead's zone overview; Blizzard says
      "mid-30s to mid-40s".
    - **Mount Hyjal 60** (2482): the endgame zone. Some guides say 55–60.
    - **Shen'dralas ~40–50** (2652, an estimate): no official range. Guides say
      38–43, 40–45, 45–53 or 45–55, and beta mobs were level 43. It lies
      between Desolace and Feralas, and its quests lead to Razorfen Downs and
      Maraudon.
  - Map 2665 (another "Zephras Isle", UiMap system 1, no parent) is a flight
    map and isn't in the table.
- **Options:** `db.zoneLevels` (default on). Options > "Zone levels on the
  World Map" (with a tooltip), and a "Zone levels on hover" row in the world
  map filter panel.

## 5. How the crafting stations work (`Stations.lua`, `Core.lua`)

- **Pins:** station types are ordinary node types of category `craft`. Core
  merges `ns.CraftTypes` into `ns.NodeTypes`, and `GetPins` adds
  `ns.CraftData[mapID]`, so filters, world map, minimap, waypoint clicks and
  the filter panel all work as for ore and herbs. They have no live ring and
  aren't in gathering routes.
- **Types:** anvil (Blacksmithing, Engineering), forge (Mining: smelting),
  moonwell (Tailoring: Mooncloth), cooking fire (Cooking, off by default).
  Station types carry `names = { enUS, ptBR, esES }` (picked with
  `ns.NameIndex()`), `skills` (SkillLine IDs), `iconItem` or `icon`, `order`,
  `note`, `noteFormat` and `defaultOff`.
- **Icons:** `iconItem` only gives the icon. It is deliberately not `item`,
  which Core uses to recognize what you looted. A test guards this.
- **Type defaults:** `db.types[key]` false = hidden, true = shown, nil = the
  type's default. Always use `Core:TypeShown` / `Core:SetTypeShown`; Menu and
  FilterPanel do. For old types this behaves exactly as before.
- **Only for my professions:** `db.craftMine` hides stations none of your
  professions use. The professions come from `Core:SkillLines()`
  (`GetProfessions`, Classic fallback by name). Nothing is hidden while the
  game doesn't say what you have.
- **Tooltip:** the station's name, "Crafting station", "Used for X" (green with
  your skill if you have it), and the note (Smelting, Mooncloth, "Or light your
  own: Basic Campfire").
- **Nearest:** `Stations:Nearest(key)` uses `C_Map.GetWorldPosFromMapPos` for
  every spot of the type (cached per type), so it finds the closest one in
  any zone of your continent. It then sets a waypoint with `Waypoint:Toggle`,
  but doesn't toggle an existing identical one off. Without a map position
  (instances) it says "No map position here."
- **Commands:** `/fmn craft [on|off]` toggles the category. `/fmn nearest
  <station>` matches the key or a name in any of the three languages: a whole
  name first, then the start, then any part, so "forge" stays Forge once
  "Master Forge" exists.
- **Settings:** `cats.craft = true`, `craftMine = false` (in `DEFAULTS`).

## 6. Station data (`tools/gen_stations.py`)

- **Which objects are stations:** CMaNGOS classic-db (GPL-3.0)
  `gameobject_template` rows with type 8 (spell focus) and `data0` = the focus.
  Anvil = 1, Forge = 3, Cooking Fire = 4, Moonwell = 883 (the Mooncloth
  focus). The quest moonwells (11–14, 21, 703), the decorative "Anvil"/"Forge"
  objects (focus 0 or type 5, such as Ironforge's "The Great Forge") and
  battleground dummies are excluded by this.
- **Positions:** QuestieDB Forever spawns (zone percent per AreaTable zone ID).
  Zone IDs become zone maps through the Forever client's `UiMapAssignment`
  (wago.tools build 1.60.1.70862, product `wowf`).
  - The mapping matches the original addon's own node data for all **6,234**
    Questie ore/herb spots.
  - **Cross-check:** 2,173 of 2,183 CMaNGOS world spawns, converted with the
    Forever map rectangles, land within 5 yards of a Questie spot. The 10
    misses are one Blackrock Mountain bonfire cluster.
  - **Undercity fix (`UNDERGROUND`):** Questie files Undercity's three anvils
    under Tirisfal Glades. Spawns inside Undercity's rectangle and below
    height 0 move to the Undercity map.
- **Merging:** same-type spots closer than 12 yards (cooking fires 20) become
  one pin. Totals: anvil 203 spots → 109 pins, forge 79 → 73, moonwell 43 → 33,
  cooking fire 1,848 → 1,275.
- **Names:** SpellFocusObject, SkillLine and SpellName (for notes) in enUS,
  ptBR and esES from wago.tools.
- **WoW Forever's own stations are camp-only** (research 2026-11-07):
  - The stations: Master Forge, Spinning Wheel, Loom, Sewing Machine, Tanning
    Rack, Iron Oven, Anarchist's Workbench, Arcane Forge, Fermenter, Molten
    Foundry and others.
  - They are features players place at a campfire. 39 placement spells in the
    client need the "Camping Fire" focus, including a camp Anvil.
  - No fixed copy is known. Wowhead Forever says "location unknown" or has no
    page; foreverchanges.pro, wow-professions, forum and Reddit threads agree.
  - The Scarlet stations (Crusader's Loom, Crusader's Tanning Rack, Radiant
    Forge) are Season of Discovery objects in New Avalon, which Forever doesn't
    let you enter.
  - Their types stay in `TYPES` so fixed ones can be added through
    `tools/forever_stations.json` (format in the generator's docstring).
- **Map frames:** Forever changed the map frames of Stormwind City, Mulgore,
  Redridge Mountains and Eastern Plaguelands versus Classic Era 1.15.9. Classic
  percentages are wrong there. QuestieDB Forever data and this addon's data
  are in Forever's frames (the cross-check above), so don't mix in Classic
  Era coordinates.

## 7. Open items

**In-game checklist:**
1. **Zone levels:** open the world map on Eastern Kingdoms or Kalimdor and
   hover zones.
   - "(10-20)" appears right after the zone name at the top, in the same font
     and size, with a small gap.
   - The color fits your level: red/orange above you, yellow inside, green or
     grey below.
   - Cities show none. Pins show none. Zephras Isle on the Azeroth map shows
     "(1-12)".
   - The Options and filter panel toggles hide it.
   - If nothing appears at all, the label wasn't found. Run
     `/dump WorldMapFrame.dataProviders` and check `Levels.lua` `findLabel`.
2. **Spawn rings:** with Find Minerals or Find Herbs on, an active node's dot
   shows inside its ring.
   - Check that the ring colors are easy to tell apart.
   - If the dot is bigger than the ring, raise the ring radius.
   - Options > "Spawn points on the minimap" switches styles.
3. Station pins sit on the real anvils and forges, e.g. Stormwind Dwarven
   District (63.7, 36.7), Ironforge Great Forge, Undercity War Quarter.
   (The user reported on zm3 that the stations work.)
4. `/fmn nearest anvil` from another zone points the arrow (or the game's
   waypoint) at the right one.
5. The station icons show: Blacksmith Hammer, Copper Bar, Mooncloth and
   Spell_Fire_Fire.
6. The world map filter panel header fits beside its +/- arrow. The mock only
   estimates text width.

**Known limitations / ideas:**
- **No stations in Forever's new zones** (Mount Hyjal 2482, Riverglades 2548,
  Shen'dralas 2652): no database has them yet. If the user reports spots
  (`/fmn pos` at the station), add them to `tools/forever_stations.json` and
  regenerate.
- Instance-only stations (Alchemy Lab for flasks in Scholomance and BWL; Black
  Anvil and Black Forge in BRD) aren't shown: instances have no map
  coordinates.
- Player camps (Forever's special stations) are temporary and placed by
  players, so the addon can't show them.
- **Zone levels:** the new zones' ranges come from guides, and Shen'dralas's is
  an estimate. Update `Data/ZoneLevels.lua` if the user reports the real
  levels. With the gamepad cursor the label follows another cursor, so ours
  stays hidden. Only zones hovered on a parent map get levels, not a zone's
  own map.

## 8. Gotchas

- New settings go in `DEFAULTS` (`Core.lua`). New UI strings go in **both**
  locale tables; `python tools/check_locales.py` reports duplicate and
  missing keys, including category labels and station `noteFormat` keys.
- `python tools/gen_stations.py` is deterministic, and prints its
  cross-check. Check that the "cross-check" and "moved to underground cities"
  lines still look like §6 after any change.
- **Mock rules** (as in One Button): unknown capitalised names are no-op
  methods. `MOCK.Frame(dt)` runs the OnUpdate of every frame that is shown
  with all its parents (as in the game; since zm8). The tests' `tearDown`
  fails on any recorded error.
  - `MOCK.AddWorldMap()` gives a closed world map. Its area label copies the
    game's: the hovered child map's name (`MOCK.hover`) while
    `MOCK.cursor.focus`, with " (min-max)" when `MOCK.mapLevels` has the map,
    or `MOCK.pinLabel` while the cursor is on a pin. Show `WorldMapFrame` to
    run it.
  - Through lupa, compare Lua frames by a field (`_name`), not with Python's
    `is`.
  - Python evaluates every part of an expression before calling anything, so
    open a menu before reading `MOCK.menu`.
  - The addon's arrow clears a waypoint within 8 yards ("Arrived"), so
    nearest-station tests stand farther away.
- **Mutation checks** (`python tools/mutate.py`, 15 breaks; the archived node
  alerts' checks aren't kept): nine breaks of the station code each fail at least one
  test: type defaults, `SetTypeShown`, `craftMine`, station pins, continent
  check, waypoint toggling, exact-name-first matching, the skill line in the
  tooltip, and "Select all" writing the old way.
  - zm7 spawn styles: six breaks each fail at least one test: the style
    never applied, a reused icon left hidden, faded not faded, the ring
    inside the pin, stations getting rings, and the default.
  - zm8 zone levels: twenty breaks each fail at least one test:
    - the name match, the secret guard and the focus check
    - each color branch (top minus 2, below by the bottom), and recoloring
      when you level
    - the option, the default, the "~", single levels, and hiding again
    - running while the map is closed, the anchor and the parent frame
    - starting it with the world map, the menu checkbox and the panel row
      (missing or inert)
    - a city with a range, and Mount Hyjal's range
  - Both alert versions' checks are in their archives.
