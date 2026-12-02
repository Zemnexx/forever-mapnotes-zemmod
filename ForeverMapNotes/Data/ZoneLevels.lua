-- ForeverMapNotes - Data/ZoneLevels.lua (ZemMod, hand-made)
-- Recommended levels per zone map, for the world map hover (Levels.lua). The
-- WoW Forever client has none: UiMap.ContentTuningID is 0 for every zone, so
-- C_Map.GetMapLevels returns nothing and the game's own label shows no levels.
--  * Classic zones: the original game's ranges, checked against the levels of
--    the hostile creatures spawned in each zone (QuestieDB Forever data,
--    tools/check_zone_levels.py): their 10th-90th percentile sits within a
--    level of every range, except Alterac Mountains (25-37, kept at 30-40).
--  * WoW Forever's new zones (no creature data yet; researched 2026-11-07):
--    - Zephras Isle 1-12: the Skyborne starting zone (Wowhead's zone overview)
--    - Riverglades 36-44: Wowhead's zone overview; Blizzard says "mid-30s to mid-40s"
--    - Mount Hyjal 60: the endgame zone
--    - Shen'dralas: no official range. Guides give 38-43, 40-45, 45-53 or
--      45-55; beta mobs were level 43 and its quests lead to Razorfen Downs and
--      Maraudon. Shown as an estimate (approx).
-- Cities have none. [uiMapID] = { min, max, approx = true when it is an estimate }

local _, ns = ...

ns.ZoneLevels = {
	-- Eastern Kingdoms
	[1429] = { 1, 10 }, -- Elwynn Forest
	[1426] = { 1, 10 }, -- Dun Morogh
	[1420] = { 1, 10 }, -- Tirisfal Glades
	[1436] = { 10, 20 }, -- Westfall
	[1432] = { 10, 20 }, -- Loch Modan
	[1421] = { 10, 20 }, -- Silverpine Forest
	[1433] = { 15, 25 }, -- Redridge Mountains
	[1431] = { 18, 30 }, -- Duskwood
	[1437] = { 20, 30 }, -- Wetlands
	[1424] = { 20, 30 }, -- Hillsbrad Foothills
	[1416] = { 30, 40 }, -- Alterac Mountains
	[1417] = { 30, 40 }, -- Arathi Highlands
	[1434] = { 30, 45 }, -- Stranglethorn Vale
	[1418] = { 35, 45 }, -- Badlands
	[1435] = { 35, 45 }, -- Swamp of Sorrows
	[1425] = { 40, 50 }, -- The Hinterlands
	[1427] = { 43, 50 }, -- Searing Gorge
	[1419] = { 45, 55 }, -- Blasted Lands
	[1428] = { 50, 58 }, -- Burning Steppes
	[1422] = { 51, 58 }, -- Western Plaguelands
	[1423] = { 53, 60 }, -- Eastern Plaguelands
	[1430] = { 55, 60 }, -- Deadwind Pass
	[2548] = { 36, 44 }, -- Riverglades (WoW Forever)

	-- Kalimdor
	[1411] = { 1, 10 }, -- Durotar
	[1412] = { 1, 10 }, -- Mulgore
	[1438] = { 1, 10 }, -- Teldrassil
	[1439] = { 10, 20 }, -- Darkshore
	[1413] = { 10, 25 }, -- The Barrens
	[1442] = { 15, 27 }, -- Stonetalon Mountains
	[1440] = { 18, 30 }, -- Ashenvale
	[1441] = { 25, 35 }, -- Thousand Needles
	[1443] = { 30, 40 }, -- Desolace
	[1445] = { 35, 45 }, -- Dustwallow Marsh
	[1444] = { 40, 50 }, -- Feralas
	[1446] = { 40, 50 }, -- Tanaris
	[1447] = { 45, 55 }, -- Azshara
	[1448] = { 48, 55 }, -- Felwood
	[1449] = { 48, 55 }, -- Un'Goro Crater
	[1450] = { 55, 60 }, -- Moonglade
	[1451] = { 55, 60 }, -- Silithus
	[1452] = { 55, 60 }, -- Winterspring
	[2652] = { 40, 50, approx = true }, -- Shen'dralas (WoW Forever)
	[2482] = { 60, 60 }, -- Mount Hyjal (WoW Forever)

	-- on the Azeroth map (WoW Forever)
	[2521] = { 1, 12 }, -- Zephras Isle
}
