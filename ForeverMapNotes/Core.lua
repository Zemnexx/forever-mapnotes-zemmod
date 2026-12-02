-- ForeverMapNotes - Core.lua
-- Saved settings, filters, the pin list per map, tooltips and the
-- "learn while playing" logic (gather nodes, chests, rares, rare drops,
-- discovered flight paths).

local ADDON, ns = ...
local L = ns.L
local Core = {}
ns.Core = Core

local SKILL_MINING, SKILL_HERBALISM, SKILL_FISHING = 186, 182, 356

---------------------------------------------------------------- static definitions
-- item = what the node gives (used for the icon, the localized name and to
-- recognize the node when you loot it). skill = profession level required.
ns.NodeTypes = {
	-- ores
	copper = { cat = "ore", item = 2770, skill = 1 },
	tin = { cat = "ore", item = 2771, skill = 65 },
	incendicite = { cat = "ore", item = 3340, skill = 65 },
	silver = { cat = "ore", item = 2775, skill = 75 },
	bloodstone = { cat = "ore", item = 4278, skill = 75 },
	iron = { cat = "ore", item = 2772, skill = 125 },
	indurium = { cat = "ore", item = 5833, skill = 150 },
	gold = { cat = "ore", item = 2776, skill = 155 },
	mithril = { cat = "ore", item = 3858, skill = 175 },
	truesilver = { cat = "ore", item = 7911, skill = 230 },
	darkiron = { cat = "ore", item = 11370, skill = 230 },
	thorium = { cat = "ore", item = 10620, skill = 245, suffix = 1 },
	richthorium = { cat = "ore", item = 10620, skill = 275, suffix = 2 },
	-- herbs
	peacebloom = { cat = "herb", item = 2447, skill = 1 },
	silverleaf = { cat = "herb", item = 765, skill = 1 },
	earthroot = { cat = "herb", item = 2449, skill = 15 },
	mageroyal = { cat = "herb", item = 785, skill = 50 },
	briarthorn = { cat = "herb", item = 2450, skill = 70 },
	stranglekelp = { cat = "herb", item = 3820, skill = 85 },
	bruiseweed = { cat = "herb", item = 2453, skill = 100 },
	steelbloom = { cat = "herb", item = 3355, skill = 115 },
	gravemoss = { cat = "herb", item = 3369, skill = 120 },
	kingsblood = { cat = "herb", item = 3356, skill = 125 },
	liferoot = { cat = "herb", item = 3357, skill = 150 },
	fadeleaf = { cat = "herb", item = 3818, skill = 160 },
	goldthorn = { cat = "herb", item = 3821, skill = 170 },
	khadgar = { cat = "herb", item = 3358, skill = 185 },
	wintersbite = { cat = "herb", item = 3819, skill = 195 },
	firebloom = { cat = "herb", item = 4625, skill = 205 },
	purplelotus = { cat = "herb", item = 8831, skill = 210 },
	arthastears = { cat = "herb", item = 8836, skill = 220 },
	sungrass = { cat = "herb", item = 8838, skill = 230 },
	blindweed = { cat = "herb", item = 8839, skill = 235 },
	ghostmushroom = { cat = "herb", item = 8845, skill = 245 },
	gromsblood = { cat = "herb", item = 8846, skill = 250 },
	goldensansam = { cat = "herb", item = 13464, skill = 260 },
	dreamfoil = { cat = "herb", item = 13463, skill = 270 },
	silversage = { cat = "herb", item = 13465, skill = 280 },
	plaguebloom = { cat = "herb", item = 13466, skill = 285 },
	icecap = { cat = "herb", item = 13467, skill = 290 },
	blacklotus = { cat = "herb", item = 13468, skill = 300 },
	-- treasures
	chest = { cat = "treasure", icon = "Interface\\Icons\\INV_Box_02" },
	strongbox = { cat = "treasure", icon = "Interface\\Icons\\INV_Box_04" },
	-- fishing pools (label = localized name; item only gives the icon)
	fishschool = { cat = "fish", label = "School of Fish", icon = "Interface\\Icons\\Trade_Fishing" },
	tastyfish = { cat = "fish", label = "School of Tastyfish", item = 19807 },
	blackmouth = { cat = "fish", label = "Oily Blackmouth School", item = 6358 },
	firefin = { cat = "fish", label = "Firefin Snapper School", item = 6359 },
	deviate = { cat = "fish", label = "School of Deviate Fish", item = 6522 },
	sagefish = { cat = "fish", label = "Sagefish School", item = 21071 },
	greatersagefish = { cat = "fish", label = "Greater Sagefish School", item = 21153 },
	eel = { cat = "fish", label = "Stonescale Eel Swarm", item = 13422 },
	elementalwater = { cat = "fish", label = "Patch of Elemental Water", item = 7080 },
	oilspill = { cat = "fish", label = "Oil Spill", icon = "Interface\\Icons\\Trade_Fishing" },
	wreckage = { cat = "fish", label = "Floating Wreckage", icon = "Interface\\Icons\\INV_Box_01" },
}

-- Crafting stations (Data/Stations.lua, Stations.lua): anvils, forges, ... are node
-- types of their own category. They have names = { enUS, ptBR, esES } instead of an item.
for key, t in pairs(ns.CraftTypes or {}) do
	t.cat = "craft"
	ns.NodeTypes[key] = t
end

-- Sorted type lists per category (by required skill, stations by their order) for the menus.
ns.TypeOrder = { ore = {}, herb = {}, treasure = {}, fish = {} }
if ns.CraftTypes then
	ns.TypeOrder.craft = {}
end
for key, t in pairs(ns.NodeTypes) do
	if ns.TypeOrder[t.cat] then
		table.insert(ns.TypeOrder[t.cat], key)
	end
end
for _, list in pairs(ns.TypeOrder) do
	table.sort(list, function(a, b)
		local ta, tb = ns.NodeTypes[a], ns.NodeTypes[b]
		local sa, sb = ta.skill or ta.order or 0, tb.skill or tb.order or 0
		if sa ~= sb then
			return sa < sb
		end
		return a < b
	end)
end

-- Loot item -> node type (to recognize what you just gathered).
-- Thorium ore comes from both thorium veins; the smaller one is assumed.
-- Fish are left out: they also come from open water (see OnLoot).
local itemToType = {}
for key, t in pairs(ns.NodeTypes) do
	if t.item and t.cat ~= "fish" and not itemToType[t.item] then
		itemToType[t.item] = key
	end
end
itemToType[10620] = "thorium"

ns.ICON_RARE = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
ns.ICON_FISH = "Interface\\Icons\\Trade_Fishing"
ns.ICON_BOOK = "Interface\\Icons\\INV_Misc_Book_09"
ns.ICON_LIBRARIAN = "Interface\\GossipFrame\\ActiveQuestIcon"

-- First icon file the client has (the clients don't ship the same icons).
local function firstIcon(...)
	local n = select("#", ...)
	for i = 1, n do
		local path = select(i, ...)
		if not GetFileIDFromPath or GetFileIDFromPath(path) then
			return path
		end
	end
	return (select(n, ...))
end
ns.ICON_BOAT = firstIcon("Interface\\Icons\\INV_Misc_Anchor", "Interface\\Icons\\Ability_Druid_AquaticForm")
ns.ICON_ZEPPELIN = firstIcon("Interface\\Icons\\INV_Misc_Gear_01", "Interface\\Icons\\Trade_Engineering")

ns.Categories = {
	{ key = "ore", label = "Ore Veins", item = 2770 },
	{ key = "herb", label = "Herbs", item = 2447 },
	{ key = "fish", label = "Fishing Pools", icon = ns.ICON_FISH },
	{ key = "flight", label = "Flight Paths", icon = ns.ICON_FLIGHT_A },
	{ key = "transport", label = "Boats & Zeppelins", icon = ns.ICON_BOAT },
	{ key = "treasure", label = "Treasures", icon = "Interface\\Icons\\INV_Box_02" },
	{ key = "rare", label = "Rare Mobs", icon = ns.ICON_RARE },
}
-- Library books only exist on WoW Forever (Data/Books.lua is not in the Hardcore build)
if ns.BookData then
	table.insert(ns.Categories, { key = "book", label = "Library Books", icon = ns.ICON_BOOK })
end
-- Crafting stations go before the rare mobs.
if ns.CraftData then
	for i, c in ipairs(ns.Categories) do
		if c.key == "rare" then
			table.insert(ns.Categories, i, { key = "craft", label = "Crafting Stations", icon = "Interface\\Icons\\Trade_BlackSmithing" })
			break
		end
	end
end

-- ns.ICON_FLIGHT_A / ns.ICON_FLIGHT_H come from Edition.lua

---------------------------------------------------------------- saved variables
local DEFAULTS = {
	cats = { ore = true, herb = true, fish = true, flight = true, transport = true, treasure = true, rare = true, book = true, craft = true },
	types = {}, -- [typeKey] = false hides that ore/herb type (true shows a type that is hidden by default)
	worldmap = true,
	minimap = true,
	-- ore/herb/chest spawn points on the minimap: "rings" (the game's tracking dot
	-- shows inside), "faded" icons or "icons" (Minimap.lua)
	spawnStyle = "rings",
	zoneLevels = true, -- a zone's levels when hovering it on the world map (Levels.lua)
	onlyMySkill = false,
	craftMine = false, -- crafting stations: only the ones your professions use
	showKnownFlights = false,
	bothFactions = false,
	learn = true,
	learnChat = true,
	liveStatus = true, -- green/red rings on the minimap (Live.lua)
	-- Hardcore build only (Hardcore.lua)
	hcAlert = true, -- warning + sound when a dangerous rare shows up nearby
	hcAlertAll = false, -- warn for every rare, not only dangerous ones
	hcHideDeadly = false, -- hide rares far above your level
	hcDeadlyDiff = 5, -- "deadly" = this many levels above you
	iconScale = 1,
	lang = "auto",
	button = { angle = 200, hide = false },
	learned = { nodes = {}, rares = {}, books = {} }, -- books: [bookKey][mapID][packed] = true
	hiddenRares = {}, -- [npcID] = true hides that rare
	rareTimers = {}, -- [realm][npcID] = { dead = time(), respawn = seconds } (Live.lua)
	panel = { collapsed = false, expanded = {} }, -- world map filter panel
	-- library books (WoW Forever)
	showDoneBooks = false,
	bookItems = {}, -- [itemID] = bookKey, learned when you pick a book up
	bookQuests = {}, -- [questID] = bookKey, learned when you turn one in
	-- gathering route (Routes.lua)
	-- farm = route starts where you are and skips the spots you just gathered or found empty
	route = { on = false, farm = false, worldmap = true, minimap = true, color = "yellow", cats = { ore = true, herb = true, fish = false, treasure = false } },
}
local CHAR_DEFAULTS = {
	knownFlights = {}, -- [npcID] = true
	booksDone = {}, -- [bookKey] = true: turned in to the librarian
}

local function applyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then
				dst[k] = {}
				applyDefaults(dst[k], v)
			else
				dst[k] = v
			end
		elseif type(v) == "table" and type(dst[k]) == "table" then
			applyDefaults(dst[k], v)
		end
	end
end

function Core:GetDB()
	return self.db
end

---------------------------------------------------------------- helpers
local function isSecret(v)
	return issecretvalue and issecretvalue(v)
end

function ns.Print(msg)
	print(ns.TITLE .. ": " .. msg)
end

-- Packed coordinates: groups of 6 digits XXXYYY, tenths of a percent.
function ns.Decode(str, fn)
	for i = 1, #str, 6 do
		local x = tonumber(str:sub(i, i + 2))
		local y = tonumber(str:sub(i + 3, i + 5))
		if x and y then
			fn(x / 1000, y / 1000)
		end
	end
end

function ns.Pack(x, y)
	local px, py = math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
	if px < 0 or py < 0 or px > 999 or py > 999 then
		return nil
	end
	return string.format("%03d%03d", px, py)
end

local function npcIDFromGUID(guid)
	if type(guid) ~= "string" or isSecret(guid) then
		return nil
	end
	local unitType, _, _, _, _, id = strsplit("-", guid)
	if unitType == "Creature" or unitType == "Vignette" then
		return tonumber(id)
	end
end

local function guidType(guid)
	if type(guid) ~= "string" or isSecret(guid) then
		return nil
	end
	return (strsplit("-", guid))
end

function Core:PlayerPosition()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID then
		return nil
	end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then
		return mapID
	end
	local x, y = pos:GetXY()
	if isSecret(x) or not x or (x == 0 and y == 0) then
		return mapID
	end
	return mapID, x, y
end

function Core:MapName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	return info and info.name or tostring(mapID)
end

function Core:NodeName(typeKey)
	local t = ns.NodeTypes[typeKey]
	if not t then
		return typeKey
	end
	if t.label then
		return L[t.label]
	end
	if t.names then -- crafting stations (Data/Stations.lua)
		return t.names[ns.NameIndex()] or t.names[1]
	end
	if t.cat == "treasure" then
		return typeKey == "strongbox" and L["Strongbox"] or L["Treasure chest"]
	end
	local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(t.item)
	if not name then
		C_Item.RequestLoadItemDataByID(t.item)
		name = typeKey
	end
	if t.suffix == 2 then
		name = name .. " (+)"
	end
	return name
end

function Core:NodeIcon(typeKey)
	local t = ns.NodeTypes[typeKey]
	-- iconItem: an item that only gives the icon (stations); item also identifies the loot
	local item = t and (t.item or t.iconItem)
	if item then
		return (C_Item.GetItemIconByID or GetItemIcon)(item) or t.icon or ns.ICON_FISH
	end
	return t and t.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Core:CategoryIcon(cat)
	for _, c in ipairs(ns.Categories) do
		if c.key == cat then
			if c.item then
				return C_Item.GetItemIconByID(c.item)
			end
			if cat == "flight" and UnitFactionGroup("player") == "Horde" then
				return ns.ICON_FLIGHT_H
			end
			return c.icon
		end
	end
end

---------------------------------------------------------------- professions
local skillCache

-- Profession names as the Classic skill list shows them, per client language.
local SKILL_NAMES = {
	[SKILL_MINING] = { "Mining", "Mineração", "Minería", "Bergbau", "Minage", "Estrazione", "Горное дело", "채광", "采矿", "採礦" },
	[SKILL_HERBALISM] = { "Herbalism", "Herborismo", "Herboristería", "Kräuterkunde", "Herboristerie", "Erbalismo", "Травничество", "약초채집", "草药学", "草藥學" },
	[SKILL_FISHING] = { "Fishing", "Pesca", "Angeln", "Pêche", "Рыбная ловля", "낚시", "钓鱼", "釣魚" },
}
local SKILL_BY_CAT = { ore = SKILL_MINING, herb = SKILL_HERBALISM, fish = SKILL_FISHING }
local skillByName = {}
for line, names in pairs(SKILL_NAMES) do
	for _, n in ipairs(names) do
		skillByName[n] = line
	end
end
-- the professions crafting stations are for (enUS, ptBR, esES names from Data/Stations.lua)
for line, names in pairs(ns.CraftProfessions or {}) do
	for _, n in ipairs(names) do
		skillByName[n] = skillByName[n] or line
	end
end

local function readSkills()
	local s = {}
	local found = false
	-- Retail-style professions (WoW Forever)
	if GetProfessions and GetProfessionInfo then
		-- prof1, prof2, archaeology, fishing, cooking: any of them can be nil,
		-- so walk every position instead of ipairs
		local profs = { GetProfessions() }
		for i = 1, 5 do
			local idx = profs[i]
			if idx then
				local _, _, rank, _, _, _, line = GetProfessionInfo(idx)
				if line then
					s[line] = rank or 0
					found = true
				end
			end
		end
	end
	-- Classic-style skill list (Classic Era / Hardcore)
	if not found and GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, isHeader, _, rank = GetSkillLineInfo(i)
			local line = not isHeader and name and skillByName[name]
			if line then
				s[line] = rank or 0
			end
			if not isHeader then
				found = true
			end
		end
	end
	return found and s or nil
end

-- Returns the skill level, 0 when you don't have it, or nil when unknown.
function Core:GetSkill(cat)
	if skillCache == nil then
		skillCache = readSkills() or false
	end
	if not skillCache then
		return nil
	end
	return skillCache[SKILL_BY_CAT[cat] or SKILL_HERBALISM] or 0
end

-- Your professions: [SkillLine ID] = rank (missing = you don't have it), or nil when unknown.
function Core:SkillLines()
	if skillCache == nil then
		skillCache = readSkills() or false
	end
	return skillCache or nil
end

---------------------------------------------------------------- class filter
-- Weapon subclasses: 0 1H axe, 1 2H axe, 2 bow, 3 gun, 4 1H mace, 5 2H mace, 6 polearm,
-- 7 1H sword, 8 2H sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand.
-- Armor subclasses: 0 misc, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem.
-- "armor" lists the main armor types each class looks for.
local function set(...)
	local t = {}
	for _, v in ipairs({ ... }) do
		t[v] = true
	end
	return t
end
local CLASS_GEAR = {
	WARRIOR = { weapon = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18), armor = set(3, 4, 6) },
	PALADIN = { weapon = set(0, 1, 4, 5, 6, 7, 8), armor = set(3, 4, 6, 7) },
	HUNTER = { weapon = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18), armor = set(2, 3) },
	ROGUE = { weapon = set(2, 3, 4, 7, 13, 15, 16, 18), armor = set(2) },
	PRIEST = { weapon = set(4, 10, 15, 19), armor = set(1) },
	SHAMAN = { weapon = set(0, 1, 4, 5, 10, 13, 15), armor = set(2, 3, 6, 9) },
	MAGE = { weapon = set(7, 10, 15, 19), armor = set(1) },
	WARLOCK = { weapon = set(7, 10, 15, 19), armor = set(1) },
	DRUID = { weapon = set(4, 5, 10, 13, 15), armor = set(2, 8) },
}
local INV_CLOAK, INV_HOLDABLE = 16, 23
local EQUIP_ALWAYS = { INVTYPE_CLOAK = true, INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_HOLDABLE = true, INVTYPE_BODY = true, INVTYPE_TABARD = true }

-- Returns true (fits your class), false (doesn't) or nil (not gear: recipes etc.).
function ns.ItemFitsClass(itemID)
	local _, classFile, classID = UnitClass("player")
	local gear = CLASS_GEAR[classFile]
	local d = ns.ItemData[itemID]
	local class, sub, inv, allow, equipLoc
	if d then
		class, sub, inv, allow = d[1], d[2], d[3], d[4]
	else
		local _, _, _, loc, _, c, s = C_Item.GetItemInfoInstant(itemID)
		class, sub, equipLoc = c, s, loc
	end
	if class ~= 2 and class ~= 4 then
		return nil
	end
	if allow and allow > 0 and classID and bit.band(allow, bit.lshift(1, classID - 1)) == 0 then
		return false
	end
	if not gear then
		return true -- unknown (new) class: show everything
	end
	if class == 2 then
		return gear.weapon[sub] == true
	end
	if inv == INV_CLOAK or inv == INV_HOLDABLE or (equipLoc and EQUIP_ALWAYS[equipLoc]) or sub == 0 then
		return true
	end
	return gear.armor[sub] == true
end

---------------------------------------------------------------- pins per map
local cache = {}

function Core:Invalidate()
	wipe(cache)
	if ns.Routes then
		ns.Routes:Invalidate()
	end
end

function Core:Refresh()
	self:Invalidate()
	if ns.WorldMap then
		ns.WorldMap:Refresh()
	end
	if ns.MinimapPins then
		ns.MinimapPins:Refresh()
	end
	if ns.FilterPanel then
		ns.FilterPanel:Update()
	end
end

-- The type's own checkbox: db.types[key] false = hidden, true = shown, nil = its
-- default (shown, except types with defaultOff such as cooking fires).
local function typeShown(db, key)
	local v = db.types[key]
	if v == nil then
		local t = ns.NodeTypes[key]
		return not (t and t.defaultOff)
	end
	return v ~= false
end

function Core:TypeShown(key)
	return typeShown(self.db, key)
end

function Core:SetTypeShown(key, on)
	local t = ns.NodeTypes[key]
	local default = not (t and t.defaultOff)
	if on == default then
		self.db.types[key] = nil
	else
		self.db.types[key] = on
	end
end

-- skills = { ore = rank, herb = rank, lines = Core:SkillLines() }
local function typeVisible(db, key, skills)
	local t = ns.NodeTypes[key]
	if not t or not db.cats[t.cat] or not typeShown(db, key) then
		return false
	end
	if db.onlyMySkill and t.skill then
		local s = skills[t.cat]
		if s ~= nil and s < t.skill then
			return false
		end
	end
	-- crafting stations: only the ones your professions use (when the game says what you have)
	if db.craftMine and t.cat == "craft" and t.skills and skills.lines then
		local mine = false
		for _, line in ipairs(t.skills) do
			if skills.lines[line] then
				mine = true
			end
		end
		if not mine then
			return false
		end
	end
	return true
end

-- Boats/zeppelins of your faction (or all with "Show both factions").
function Core:TransportVisible(t)
	if self.db.bothFactions then
		return true
	end
	local faction = UnitFactionGroup("player")
	local f = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
	return not f or t[2]:find(f, 1, true) ~= nil
end

function Core:IsFlightKnown(npcID)
	return self.char.knownFlights[npcID] == true
end

function Core:GetPins(mapID)
	if not mapID or not self.db then
		return {}
	end
	if cache[mapID] then
		return cache[mapID]
	end
	local db = self.db
	local pins = {}
	local skills = { ore = self:GetSkill("ore"), herb = self:GetSkill("herb"), lines = self:SkillLines() }

	-- gather nodes and chests (built-in + learned)
	local seen = {}
	local function addNodes(byType, learned)
		for key, str in pairs(byType) do
			if typeVisible(db, key, skills) then
				local function add(x, y)
					local k = key .. math.floor(x * 1000 + 0.5) .. ":" .. math.floor(y * 1000 + 0.5)
					if not seen[k] then
						seen[k] = true
						pins[#pins + 1] = { x = x, y = y, cat = ns.NodeTypes[key].cat, type = key, learned = learned }
					end
				end
				if type(str) == "string" then
					ns.Decode(str, add)
				else
					for packed in pairs(str) do
						ns.Decode(packed, add)
					end
				end
			end
		end
	end
	if ns.NodeData[mapID] then
		addNodes(ns.NodeData[mapID], false)
	end
	if ns.FishData and ns.FishData[mapID] then
		addNodes(ns.FishData[mapID], false)
	end
	if db.learned.nodes[mapID] then
		addNodes(db.learned.nodes[mapID], true)
	end
	-- crafting stations (Data/Stations.lua)
	if ns.CraftData and ns.CraftData[mapID] then
		addNodes(ns.CraftData[mapID], false)
	end

	-- library books (WoW Forever) and the librarian of your faction
	if db.cats.book and ns.BookData then
		local faction = UnitFactionGroup("player")
		local f = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
		for _, b in ipairs(ns.BookData.books) do
			local done = self.char.booksDone[b.key]
			if (not b.faction or not f or b.faction == f or db.bothFactions) and (not done or db.showDoneBooks) then
				for _, spot in ipairs(b.spots) do
					if spot[1] == mapID then
						ns.Decode(spot[2], function(x, y)
							pins[#pins + 1] = { x = x, y = y, cat = "book", book = b, done = done }
						end)
					end
				end
				local learned = db.learned.books[b.key] and db.learned.books[b.key][mapID]
				for packed in pairs(learned or {}) do
					ns.Decode(packed, function(x, y)
						pins[#pins + 1] = { x = x, y = y, cat = "book", book = b, done = done, learned = true }
					end)
				end
			end
		end
		for _, lib in ipairs(ns.BookData.librarians) do
			if lib.map == mapID and (db.bothFactions or not f or lib.faction == f) then
				ns.Decode(lib.p, function(x, y)
					pins[#pins + 1] = { x = x, y = y, cat = "book", librarian = lib }
				end)
			end
		end
	end

	-- flight masters
	if db.cats.flight then
		local faction = UnitFactionGroup("player")
		local f = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
		for _, e in ipairs(ns.FlightData) do
			if e[2] == mapID and (db.bothFactions or not f or e[4]:find(f, 1, true)) then
				local known = self:IsFlightKnown(e[1])
				if db.showKnownFlights or not known then
					ns.Decode(e[3], function(x, y)
						pins[#pins + 1] = { x = x, y = y, cat = "flight", flight = e, known = known }
					end)
				end
			end
		end
	end

	-- boats and zeppelins: docks on their zone, and on the continent/world maps
	if db.cats.transport and ns.TransportData then
		local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
		local overview = info and info.mapType and info.mapType <= 2 -- cosmic, world, continent
		for _, t in ipairs(ns.TransportData) do
			if self:TransportVisible(t) then
				for i = 4, 5 do
					local dock, other = t[i], t[9 - i]
					ns.Decode(dock[2], function(x, y)
						if dock[1] ~= mapID then
							if not overview then
								return
							end
							x, y = self:ToMap(dock[1], x, y, mapID)
						end
						if x then
							pins[#pins + 1] = { x = x, y = y, cat = "transport", transport = t, from = dock, to = other }
						end
					end)
				end
			end
		end
	end

	-- rares (built-in + learned spawns)
	local function rareHidden(npcID)
		return db.hiddenRares[npcID] or (ns.Hardcore and ns.Hardcore:ShouldHide(npcID))
	end
	if db.cats.rare then
		for npcID, r in pairs(ns.RareData) do
			local str = r.spawns[mapID]
			if str and not rareHidden(npcID) then
				local count = #str / 6
				ns.Decode(str, function(x, y)
					pins[#pins + 1] = { x = x, y = y, cat = "rare", npc = npcID, spawnCount = count }
				end)
			end
		end
		for npcID, r in pairs(db.learned.rares) do
			local spots = r.spawns and r.spawns[mapID]
			if spots and not rareHidden(npcID) then
				for packed in pairs(spots) do
					ns.Decode(packed, function(x, y)
						pins[#pins + 1] = { x = x, y = y, cat = "rare", npc = npcID, learned = true }
					end)
				end
			end
		end
	end

	for _, pin in ipairs(pins) do
		pin.map = mapID
	end
	cache[mapID] = pins
	return pins
end

---------------------------------------------------------------- tooltips
local function itemLine(itemID, chance)
	local d = ns.ItemData[itemID]
	-- Classic Era lacks some C_Item functions: fall back to the old globals.
	local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if not name then
		if C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(itemID)
		end
		name = d and d[7] or ("item:" .. itemID)
	end
	local quality = d and d[5] or C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID) or 1
	local qualityColor = C_Item.GetItemQualityColor or GetItemQualityColor
	local hex = qualityColor and select(4, qualityColor(quality or 1))
	local icon = (C_Item.GetItemIconByID or GetItemIcon)(itemID)
	local left = (icon and ("|T" .. icon .. ":14:14:0:0|t ") or "") .. "|c" .. (hex or "ffffffff") .. name .. "|r"
	local right = chance and string.format("%.1f%%", chance) or ""
	return left, right
end

function Core:RareName(npcID)
	local r = ns.RareData[npcID]
	if r then
		return r.names[ns.NameIndex()] or r.names[1]
	end
	local lr = self.db.learned.rares[npcID]
	return lr and lr.name or ("NPC " .. npcID)
end

-- Highest known level of a rare and whether it is elite.
function Core:RareInfo(npcID)
	local r = ns.RareData[npcID]
	if r then
		return r.lvl[2], r.elite
	end
	local lr = self.db.learned.rares[npcID]
	return lr and lr.level, lr and lr.elite
end

function Core:ShowRareTooltip(pin)
	local tt = GameTooltip
	local npcID = pin.npc
	local r = ns.RareData[npcID]
	local lr = self.db.learned.rares[npcID]
	tt:AddLine("|T" .. ns.ICON_RARE .. ":16:16|t " .. self:RareName(npcID), 1, 0.5, 0.25)
	local elite = (r and r.elite) or (lr and lr.elite)
	local lvl
	if r then
		lvl = r.lvl[1] == r.lvl[2] and tostring(r.lvl[1]) or (r.lvl[1] .. "-" .. r.lvl[2])
	elseif lr and lr.level then
		lvl = tostring(lr.level)
	end
	tt:AddLine((elite and L["Rare Elite"] or L["Rare"]) .. (lvl and ("  -  " .. string.format(L["Level %s"], lvl)) or ""), 0.8, 0.8, 0.8)
	if ns.Hardcore then
		ns.Hardcore:AddDangerLines(tt, npcID)
	end
	if pin.spawnCount and pin.spawnCount > 1 then
		tt:AddLine(string.format(L["%d possible spawn points"], pin.spawnCount), 0.6, 0.6, 0.6)
	end

	-- drops: built-in loot table + drops you saw yourself
	local drops, seen = {}, {}
	for _, d in ipairs(r and r.drops or {}) do
		drops[#drops + 1] = { id = d[1], chance = d[2] }
		seen[d[1]] = true
	end
	for itemID in pairs(lr and lr.drops or {}) do
		if not seen[itemID] then
			drops[#drops + 1] = { id = itemID }
		end
	end

	tt:AddLine(" ")
	if #drops == 0 then
		tt:AddLine(L["Only random world drops."], 0.7, 0.7, 0.7)
		return
	end
	local showAll = IsShiftKeyDown()
	local localizedClass = UnitClass("player")
	local _, classFile = UnitClass("player")
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	local classText = color and color:WrapTextInColorCode(localizedClass) or localizedClass
	if showAll then
		tt:AddLine(L["All drops:"], 1, 0.82, 0)
		for _, d in ipairs(drops) do
			local left, right = itemLine(d.id, d.chance)
			tt:AddDoubleLine(left, right, 1, 1, 1, 0.7, 0.7, 0.7)
		end
		return
	end
	tt:AddLine(string.format(L["Drops for your class (%s):"], classText), 1, 0.82, 0)
	local shown = 0
	for _, d in ipairs(drops) do
		if ns.ItemFitsClass(d.id) then
			local left, right = itemLine(d.id, d.chance)
			tt:AddDoubleLine(left, right, 1, 1, 1, 0.7, 0.7, 0.7)
			shown = shown + 1
		end
	end
	if shown == 0 then
		tt:AddLine(L["No specific drops for your class."], 0.7, 0.7, 0.7)
	end
	if shown < #drops then
		tt:AddLine(string.format(L["Hold Shift to see all %d drops."], #drops), 0.5, 0.5, 0.5)
	end
end

function Core:ShowPinTooltip(owner, pin, anchor)
	local tt = GameTooltip
	tt:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	tt:ClearLines()
	self.tooltipPin, self.tooltipOwner, self.tooltipAnchor = pin, owner, anchor
	-- a failing line must not leave the icon without a tooltip
	local ok, err = pcall(self.FillPinTooltip, self, tt, pin)
	tt:Show()
	if not ok then
		geterrorhandler()(err)
	end
end

function Core:FillPinTooltip(tt, pin)
	if pin.cat == "ore" or pin.cat == "herb" then
		local t = ns.NodeTypes[pin.type]
		tt:AddLine("|T" .. self:NodeIcon(pin.type) .. ":16:16|t " .. self:NodeName(pin.type), 1, 1, 1)
		tt:AddLine(pin.cat == "ore" and L["Ore vein"] or L["Herb"], 0.8, 0.8, 0.8)
		local profName = pin.cat == "ore" and L["Mining"] or L["Herbalism"]
		local skill = self:GetSkill(pin.cat)
		local r, g, b = 1, 1, 1
		if skill ~= nil then
			r, g, b = skill >= t.skill and 0.2 or 1, skill >= t.skill and 1 or 0.3, 0.2
		end
		tt:AddLine(string.format(L["Requires %s %d"], profName, t.skill), r, g, b)
		if skill == 0 then
			tt:AddLine(L["You don't have this profession"], 0.6, 0.6, 0.6)
		elseif skill then
			tt:AddLine(string.format(L["Your skill: %d"], skill), 0.6, 0.6, 0.6)
		end
		tt:AddLine(L["Possible spawn point"], 0.6, 0.6, 0.6)
	elseif pin.cat == "treasure" then
		tt:AddLine("|T" .. self:NodeIcon(pin.type) .. ":16:16|t " .. L["Treasure chest"], 1, 0.82, 0)
		tt:AddLine(L["Possible spawn point"], 0.6, 0.6, 0.6)
	elseif pin.cat == "fish" then
		tt:AddLine("|T" .. self:NodeIcon(pin.type) .. ":16:16|t " .. self:NodeName(pin.type), 0.4, 0.8, 1)
		tt:AddLine(L["Fishing pool"], 0.8, 0.8, 0.8)
		local skill = self:GetSkill("fish")
		if skill == 0 then
			tt:AddLine(L["You don't have this profession"], 0.6, 0.6, 0.6)
		elseif skill then
			tt:AddLine(L["Fishing"] .. ": " .. skill, 0.6, 0.6, 0.6)
		end
		tt:AddLine(L["Fish from it with Fishing; the pool moves after a few casts."], 0.6, 0.6, 0.6, true)
		tt:AddLine(L["Possible spawn point"], 0.6, 0.6, 0.6)
	elseif pin.cat == "book" then
		self:FillBookTooltip(tt, pin)
	elseif pin.cat == "craft" then
		ns.Stations:FillTooltip(tt, pin)
	elseif pin.cat == "flight" then
		local e = pin.flight
		local names = e[5]
		tt:AddLine(names[ns.NameIndex()] or names[1], 1, 1, 1)
		tt:AddLine(L["Flight master"], 0.8, 0.8, 0.8)
		local fac = e[4] == "A" and L["Alliance"] or e[4] == "H" and L["Horde"] or L["Both factions"]
		tt:AddLine(fac, 0.6, 0.6, 0.6)
		if pin.known then
			tt:AddLine(L["Discovered"], 0.2, 1, 0.2)
		else
			tt:AddLine(L["Not discovered yet"], 1, 0.5, 0.1)
		end
	elseif pin.cat == "rare" then
		self:ShowRareTooltip(pin)
		ns.Live:FillTimer(tt, pin.npc)
	elseif pin.cat == "transport" then
		local t, to = pin.transport, pin.to
		local boat = t[1] == "boat"
		tt:AddLine("|T" .. (boat and ns.ICON_BOAT or ns.ICON_ZEPPELIN) .. ":16:16|t " .. (boat and L["Boat"] or L["Zeppelin"]) .. ": " .. L[pin.from[3]], 1, 1, 1)
		tt:AddLine(string.format(L["Goes to %s (%s)"], L[to[3]], self:MapName(to[1])), 0.4, 0.8, 1)
		local m, s = math.floor(t[3] / 60), t[3] % 60
		tt:AddLine(string.format(L["Trip: about %d min %02d s"], m, s), 0.8, 0.8, 0.8)
		local fac = t[2] == "A" and L["Alliance"] or t[2] == "H" and L["Horde"] or L["Both factions"]
		tt:AddLine(fac, 0.6, 0.6, 0.6)
	end
	local state = self.db.liveStatus and ns.Live:State(pin)
	if state == "up" then
		tt:AddLine(pin.cat == "rare" and L["Alive nearby!"] or L["Spawned: seen just now"], 0.2, 1, 0.35)
	elseif state == "down" then
		tt:AddLine(pin.cat == "rare" and L["Dead or not here"] or L["Not here or already gathered"], 1, 0.15, 0.2)
	end
	if pin.learned then
		tt:AddLine(L["Learned by you"], 0.4, 0.8, 1)
	end
	tt:AddLine(string.format("%.1f, %.1f", pin.x * 100, pin.y * 100), 0.5, 0.5, 0.5)
	if ns.Waypoint then
		local cur = ns.Waypoint:Current()
		local here = cur and cur.map == pin.map and math.abs(cur.x - pin.x) < 0.0005 and math.abs(cur.y - pin.y) < 0.0005
		tt:AddLine(here and L["Click: remove the waypoint"] or L["Click: set a waypoint"], 0.5, 0.5, 0.5)
	end
end

function Core:HideTooltip()
	self.tooltipPin = nil
	GameTooltip:Hide()
end

-- Re-draw an open tooltip (item names arrive later; Shift toggles drops).
function Core:RefreshTooltip()
	local pin, owner = self.tooltipPin, self.tooltipOwner
	if pin and owner and GameTooltip:IsShown() and GameTooltip:GetOwner() == owner then
		self:ShowPinTooltip(owner, pin, self.tooltipAnchor)
	end
end

---------------------------------------------------------------- library books (WoW Forever)
-- Book names are compared without case, spaces, punctuation and "'s", so
-- "Theocritus' Journal" and "Theocritus's Journal" match.
local function normalize(s)
	return (s:lower():gsub("'s", ""):gsub("[%s%p]", ""))
end

local bookByKey, bookByName, bookByQuest = {}, {}, {}
if ns.BookData then
	for _, b in ipairs(ns.BookData.books) do
		bookByKey[b.key] = b
		bookByName[normalize(b.name)] = b.key
		if b.quest then
			bookByQuest[b.quest] = b.key
		end
	end
end

local function playerFactionCode()
	local faction = UnitFactionGroup("player")
	return faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
end

-- Books your faction can take, and how many of them you turned in.
function Core:BookProgress()
	local f = playerFactionCode()
	local total, done = 0, 0
	for _, b in ipairs(ns.BookData.books) do
		if not b.faction or not f or b.faction == f then
			total = total + 1
			if self.char.booksDone[b.key] then
				done = done + 1
			end
		end
	end
	return done, total
end

function Core:BookInBags(key)
	local count = C_Item.GetItemCount or GetItemCount
	for itemID, k in pairs(self.db.bookItems) do
		if k == key and count(itemID) > 0 then
			return true
		end
	end
	return false
end

function Core:FillBookTooltip(tt, pin)
	local f = playerFactionCode()
	if pin.librarian then
		tt:AddLine("|T" .. ns.ICON_LIBRARIAN .. ":16:16|t " .. pin.librarian.name, 1, 0.82, 0)
		tt:AddLine(L["Librarian"] .. " - " .. self:MapName(pin.librarian.map), 0.8, 0.8, 0.8)
	else
		local b = pin.book
		tt:AddLine("|T" .. ns.ICON_BOOK .. ":16:16|t " .. b.name, 1, 0.82, 0)
		tt:AddLine(L["Library book"], 0.8, 0.8, 0.8)
		if b.note then
			tt:AddLine(b.note[ns.NameIndex()] or b.note[1], 1, 1, 1, true)
		end
		if b.faction == "H" then
			tt:AddLine(L["Horde only"], 1, 0.3, 0.2)
		end
		if b.approx then
			tt:AddLine(L["Approximate position"], 1, 0.5, 0.1)
		end
		if self.char.booksDone[b.key] then
			tt:AddLine(L["Turned in"], 0.2, 1, 0.2)
		elseif self:BookInBags(b.key) then
			tt:AddLine(L["In your bags: take it to the librarian"], 0.4, 0.8, 1)
		else
			tt:AddLine(L["Not turned in yet"], 1, 0.5, 0.1)
		end
		for _, lib in ipairs(ns.BookData.librarians) do
			if not f or lib.faction == f then
				tt:AddLine(string.format(L["Turn in to: %s (%s)"], lib.name, self:MapName(lib.map)), 0.6, 0.6, 0.6)
			end
		end
	end
	local done, total = self:BookProgress()
	tt:AddLine(string.format(L["Library books turned in: %d/%d"], done, total), 0.4, 0.8, 1)
	tt:AddLine(L["Rewards at 10, 20 and 25 books."], 0.5, 0.5, 0.5)
end

function Core:MarkBookDone(key, questID)
	if not bookByKey[key] then
		return
	end
	if questID then
		self.db.bookQuests[questID] = key
	end
	if self.char.booksDone[key] then
		return
	end
	self.char.booksDone[key] = true
	local done, total = self:BookProgress()
	ns.Print(string.format(L["Library book turned in: %s (%d/%d)"], bookByKey[key].name, done, total))
	self:Refresh()
end

-- Books already turned in on this character (quest IDs known or learned).
function Core:SyncBookQuests()
	local isDone = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
	if not ns.BookData or not isDone then
		return
	end
	local changed = false
	local function check(questID, key)
		if not self.char.booksDone[key] and isDone(questID) then
			self.char.booksDone[key] = true
			changed = true
		end
	end
	for questID, key in pairs(bookByQuest) do
		check(questID, key)
	end
	for questID, key in pairs(self.db.bookQuests) do
		check(questID, key)
	end
	if changed then
		self:Refresh()
	end
end

-- Turn-in window open: which book is this quest about? By its title, or by
-- the book item it asks for (learned when you picked the book up).
local pendingBook

function Core:OnQuestWindow()
	if not ns.BookData then
		return
	end
	local title = GetTitleText and GetTitleText()
	local key = title and bookByName[normalize(title)]
	if not key and GetNumQuestItems then
		for i = 1, GetNumQuestItems() do
			local link = GetQuestItemLink("required", i)
			local itemID = link and C_Item.GetItemInfoInstant(link)
			local name = GetQuestItemInfo("required", i)
			key = (itemID and self.db.bookItems[itemID]) or (name and bookByName[normalize(name)])
			if key then
				break
			end
		end
	end
	if key then
		pendingBook = { key = key, title = title, t = GetTime() }
	end
end

function Core:OnQuestTurnedIn(questID)
	if not ns.BookData then
		return
	end
	local key = bookByQuest[questID] or self.db.bookQuests[questID]
	local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
	if not key and title then
		key = bookByName[normalize(title)]
	end
	if not key and pendingBook and GetTime() - pendingBook.t < 120 and (not title or not pendingBook.title or title == pendingBook.title) then
		key = pendingBook.key
	end
	pendingBook = nil
	if key then
		self:MarkBookDone(key, questID)
	end
end

-- Yards between the player and the closest listed spot of a book on this map.
local function bookDistance(b, mapID, x, y)
	local size = ns.MapSizeYards and ns.MapSizeYards(mapID)
	if not size then
		return nil
	end
	local best
	for _, spot in ipairs(b.spots) do
		if spot[1] == mapID then
			ns.Decode(spot[2], function(bx, by)
				local d = math.sqrt(((bx - x) * size[1]) ^ 2 + ((by - y) * size[2]) ^ 2)
				if not best or d < best then
					best = d
				end
			end)
		end
	end
	return best
end

-- Looted an object: is it a library book? Matches the item name, or a book
-- spot right next to you. Remembers the item (for turn-ins in any language)
-- and, when the listed position is off, the real spot.
function Core:CheckBookLoot(items)
	if not ns.BookData then
		return false
	end
	local mapID, x, y = self:PlayerPosition()
	for _, it in ipairs(items) do
		local key = it.name and bookByName[normalize(it.name)]
		if not key and x then
			for _, b in ipairs(ns.BookData.books) do
				local d = bookDistance(b, mapID, x, y)
				if d and d < 25 then
					key = b.key
					break
				end
			end
		end
		if key then
			local first = not self.db.bookItems[it.id]
			self.db.bookItems[it.id] = key
			local b = bookByKey[key]
			local d = x and bookDistance(b, mapID, x, y)
			if x and (not d or d > 40) then
				local packed = ns.Pack(x, y)
				local lb = self.db.learned.books
				lb[key] = lb[key] or {}
				lb[key][mapID] = lb[key][mapID] or {}
				if packed then
					lb[key][mapID][packed] = true
				end
			end
			if first or not self.char.booksDone[key] then
				ns.Print(string.format(L["Library book found: %s. Take it to the librarian."], b.name))
			end
			self:Refresh()
			return true
		end
	end
	return false
end

---------------------------------------------------------------- learning
local function near(str, x, y, maxDist)
	local found = false
	ns.Decode(str, function(nx, ny)
		if not found and math.abs(nx - x) < maxDist and math.abs(ny - y) < maxDist then
			found = true
		end
	end)
	return found
end

function Core:KnownNodeNear(mapID, typeKey, x, y)
	-- fishing pool positions are estimates, so they get a wider margin
	local isFish = ns.NodeTypes[typeKey] and ns.NodeTypes[typeKey].cat == "fish"
	local maxDist = isFish and 0.012 or 0.006
	local data = isFish and ns.FishData or ns.NodeData
	local builtin = data and data[mapID] and data[mapID][typeKey]
	if builtin and near(builtin, x, y, maxDist) then
		return true
	end
	local learned = self.db.learned.nodes[mapID] and self.db.learned.nodes[mapID][typeKey]
	if learned then
		for packed in pairs(learned) do
			if near(packed, x, y, maxDist) then
				return true
			end
		end
	end
	return false
end

-- Where the bobber lands: about 15 yards in front of you.
local BOBBER_YARDS = 15
function Core:FishingSpot()
	local mapID, x, y = self:PlayerPosition()
	if not x then
		return mapID
	end
	local size = ns.MapSizeYards and ns.MapSizeYards(mapID)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if size and facing and not isSecret(facing) then
		-- facing 0 = north, counter-clockwise; map x grows east, y grows south
		x = x - math.sin(facing) * BOBBER_YARDS / size[1]
		y = y - math.cos(facing) * BOBBER_YARDS / size[2]
	end
	return mapID, x, y
end

-- Learns a node at your position (or at the given one).
function Core:LearnNode(typeKey, mapID, x, y)
	if not self.db.learn then
		return
	end
	if not x then
		mapID, x, y = self:PlayerPosition()
	end
	if not x or self:KnownNodeNear(mapID, typeKey, x, y) then
		return
	end
	local packed = ns.Pack(x, y)
	if not packed then
		return
	end
	local nodes = self.db.learned.nodes
	nodes[mapID] = nodes[mapID] or {}
	nodes[mapID][typeKey] = nodes[mapID][typeKey] or {}
	nodes[mapID][typeKey][packed] = true
	if self.db.learnChat then
		ns.Print(string.format(L["Learned new %s at %s (%.1f, %.1f)."], self:NodeName(typeKey), self:MapName(mapID), x * 100, y * 100))
	end
	self:Refresh()
end

function Core:LearnRareSighting(unit)
	if not self.db.learn or not UnitExists(unit) or UnitIsDead(unit) then
		return
	end
	local class = UnitClassification(unit)
	if isSecret(class) or (class ~= "rare" and class ~= "rareelite") then
		return
	end
	local npcID = npcIDFromGUID(UnitGUID(unit))
	if not npcID then
		return
	end
	local mapID, x, y = self:PlayerPosition()
	if not x then
		return
	end
	local r = ns.RareData[npcID]
	if r and r.spawns[mapID] and near(r.spawns[mapID], x, y, 0.04) then
		return
	end
	local lr = self.db.learned.rares[npcID]
	if lr and lr.spawns and lr.spawns[mapID] then
		for packed in pairs(lr.spawns[mapID]) do
			if near(packed, x, y, 0.04) then
				return
			end
		end
	end
	local packed = ns.Pack(x, y)
	if not packed then
		return
	end
	if not lr then
		local name = UnitName(unit)
		local level = UnitLevel(unit)
		lr = {
			name = (not isSecret(name)) and name or nil,
			level = (not isSecret(level) and level and level > 0) and level or nil,
			elite = class == "rareelite",
			spawns = {},
			drops = {},
		}
		self.db.learned.rares[npcID] = lr
	end
	lr.spawns[mapID] = lr.spawns[mapID] or {}
	lr.spawns[mapID][packed] = true
	if self.db.learnChat then
		ns.Print(string.format(L["Learned new %s at %s (%.1f, %.1f)."], self:RareName(npcID), self:MapName(mapID), x * 100, y * 100))
	end
	self:Refresh()
end

function Core:LearnRareDrop(npcID, itemID)
	if not self.db.learn then
		return
	end
	local r = ns.RareData[npcID]
	if r then
		for _, d in ipairs(r.drops) do
			if d[1] == itemID then
				return
			end
		end
	end
	local lr = self.db.learned.rares[npcID]
	if not lr then
		lr = { spawns = {}, drops = {} }
		self.db.learned.rares[npcID] = lr
	end
	lr.drops = lr.drops or {}
	if lr.drops[itemID] then
		return
	end
	lr.drops[itemID] = true
	if self.db.learnChat then
		local _, link = C_Item.GetItemInfo(itemID)
		ns.Print(string.format(L["Learned drop from %s: %s"], self:RareName(npcID), link or ("item:" .. itemID)))
	end
end

local lootHandled = false
local FISHING_BOBBER = 35591 -- game object of open-water fishing

function Core:OnLoot()
	if lootHandled then
		return
	end
	lootHandled = true
	local num = GetNumLootItems()
	if not num or num == 0 then
		return
	end
	local objectLoot, rareNpc = false, nil
	local nodeType, objectID
	local nonQuestItem = false
	local rareItems, items = {}, {}
	for slot = 1, num do
		local guid = GetLootSourceInfo(slot)
		local gt = guidType(guid)
		if gt == "GameObject" then
			objectLoot = true
			objectID = objectID or select(6, strsplit("-", guid))
		elseif gt == "Creature" then
			local npcID = npcIDFromGUID(guid)
			if npcID and (ns.RareData[npcID] or self.db.learned.rares[npcID]) then
				rareNpc = npcID
			end
		end
		local link = GetLootSlotLink(slot)
		if link then
			local itemID, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
			if itemID then
				items[#items + 1] = { id = itemID, name = select(2, GetLootSlotInfo(slot)) }
				if itemToType[itemID] then
					nodeType = nodeType or itemToType[itemID]
				end
				if classID ~= 12 then
					nonQuestItem = true
				end
				if rareNpc and gt == "Creature" then
					local _, _, _, _, quality = GetLootSlotInfo(slot)
					if (classID == 2 or classID == 4) and (quality or 0) >= 1 or (quality or 0) >= 2 then
						rareItems[#rareItems + 1] = itemID
					end
				end
			end
		elseif GetLootSlotType and GetLootSlotType(slot) == 2 then -- money
			nonQuestItem = true
		end
	end
	if IsFishingLoot() then
		-- fishing: a known pool object = that pool; any other object except
		-- the bobber of open-water fishing = some pool the addon doesn't know
		objectID = tonumber(objectID)
		local fishType = objectID and ns.FishObjects and ns.FishObjects[objectID]
		if not fishType and objectID and objectID ~= FISHING_BOBBER then
			fishType = "fishschool"
		end
		if fishType and not IsInInstance() then
			local mapID, x, y = self:FishingSpot()
			ns.Live:NodeSeen(fishType, mapID, x, y)
			self:LearnNode(fishType, mapID, x, y)
		end
		return
	end
	if objectLoot and not IsInInstance() and self:CheckBookLoot(items) then
		return
	end
	if objectLoot and not IsInInstance() then
		if nodeType then
			ns.Live:NodeGathered(nodeType)
			self:LearnNode(nodeType)
		elseif nonQuestItem and not IsFishingLoot() then
			ns.Live:NodeGathered("chest")
			ns.Live:NodeGathered("strongbox")
			self:LearnNode("chest")
		end
	end
	if rareNpc then
		ns.Live:RareDown(rareNpc)
		for _, itemID in ipairs(rareItems) do
			self:LearnRareDrop(rareNpc, itemID)
		end
	end
end

---------------------------------------------------------------- flight paths
local rectCache = {}

-- Converts zone coordinates to the coordinates of another (parent) map.
function Core:ToMap(fromMap, x, y, toMap)
	local key = fromMap .. ">" .. toMap
	local r = rectCache[key]
	if r == nil then
		local minX, maxX, minY, maxY = C_Map.GetMapRectOnMap(fromMap, toMap)
		r = (minX and maxX ~= minX) and { minX, maxX, minY, maxY } or false
		rectCache[key] = r
	end
	if not r then
		return nil
	end
	return r[1] + x * (r[2] - r[1]), r[3] + y * (r[4] - r[3])
end

function Core:MarkFlightKnown(npcID, announce)
	if not npcID or self.char.knownFlights[npcID] then
		return
	end
	for _, e in ipairs(ns.FlightData) do
		if e[1] == npcID then
			self.char.knownFlights[npcID] = true
			if announce then
				ns.Print(string.format(L["New flight path discovered: %s"], e[5][ns.NameIndex()] or e[5][1]))
			end
			self:Refresh()
			return
		end
	end
end

function Core:SyncTaxiNodes()
	local npcID = npcIDFromGUID(UnitGUID("npc"))
	if npcID then
		self:MarkFlightKnown(npcID)
	end
	if not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID) then
		return
	end
	local taxiMap = GetTaxiMapID()
	local nodes = taxiMap and C_TaxiMap.GetAllTaxiNodes(taxiMap)
	if not nodes then
		return
	end
	local changed = false
	for _, e in ipairs(ns.FlightData) do
		if not self.char.knownFlights[e[1]] then
			ns.Decode(e[3], function(x, y)
				local cx, cy = self:ToMap(e[2], x, y, taxiMap)
				if cx then
					for _, node in ipairs(nodes) do
						local p = node.position
						if p and math.abs(p.x - cx) < 0.012 and math.abs(p.y - cy) < 0.012 then
							self.char.knownFlights[e[1]] = true
							changed = true
							break
						end
					end
				end
			end)
		end
	end
	if changed then
		self:Refresh()
	end
end

-- "New flight path discovered!": mark the closest flight master in this zone.
function Core:OnNewTaxiPath()
	local mapID, x, y = self:PlayerPosition()
	if not x then
		return
	end
	local best, bestDist
	for _, e in ipairs(ns.FlightData) do
		if e[2] == mapID then
			ns.Decode(e[3], function(fx, fy)
				local d = (fx - x) ^ 2 + (fy - y) ^ 2
				if d < 0.0025 and (not bestDist or d < bestDist) then
					best, bestDist = e[1], d
				end
			end)
		end
	end
	if best then
		self:MarkFlightKnown(best, true)
	end
end

---------------------------------------------------------------- slash commands
local function printHelp()
	ns.Print(L["Commands:"])
	print("  |cffffd100/fmn|r - " .. L["open the filter menu"])
	print("  |cffffd100/fmn lang auto||en||pt||es|r - " .. L["choose the language"])
	print("  |cffffd100/fmn button|r - " .. L["show/hide the minimap button"])
	print("  |cffffd100/fmn pos|r - " .. L["show your map ID and coordinates"])
	if ns.CraftData then
		print("  |cffffd100/fmn craft [on||off]|r - " .. L["show/hide crafting stations"])
		print("  |cffffd100/fmn nearest <station>|r - " .. L["waypoint to the nearest anvil, forge, ..."])
	end
	print("  |cffffd100/fmn reset learned|r - " .. L["erase everything learned while playing"])
end

function Core:SetLanguage(code)
	self.db.lang = code
	ns.SetLanguage(code)
	self:Refresh()
end

SLASH_FOREVERMAPNOTES1 = "/fmn"
SLASH_FOREVERMAPNOTES2 = ns.HARDCORE and "/hcmn" or "/forevermapnotes"
SlashCmdList.FOREVERMAPNOTES = function(msg)
	local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if cmd == "" or cmd == "menu" then
		ns.Menu:Open()
	elseif cmd == "lang" and (arg == "auto" or arg == "en" or arg == "pt" or arg == "es") then
		Core:SetLanguage(arg)
		ns.Print(string.format(L["Language set to: %s"], arg))
	elseif cmd == "button" then
		Core.db.button.hide = not Core.db.button.hide
		ns.MinimapButton:Update()
	elseif cmd == "pos" then
		local mapID, x, y = Core:PlayerPosition()
		if x then
			ns.Print(string.format(L["Map %s (ID %d) at %.1f, %.1f"], Core:MapName(mapID), mapID, x * 100, y * 100))
		else
			ns.Print(L["No map position here."])
		end
	elseif (cmd == "craft" or cmd == "nearest") and ns.CraftData then
		ns.Stations:Command(cmd, arg)
	elseif cmd == "reset" and arg == "learned" then
		Core.db.learned = { nodes = {}, rares = {}, books = {} }
		Core.db.rareTimers = {}
		Core:Refresh()
		ns.Print(L["Learned data cleared."])
	else
		printHelp()
	end
end

---------------------------------------------------------------- addon compartment
function ForeverMapNotes_OnAddonCompartmentClick()
	ns.Menu:Open()
end

function ForeverMapNotes_OnAddonCompartmentEnter(_, button)
	ns.MinimapButton:ShowTooltip(button)
end

function ForeverMapNotes_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end

---------------------------------------------------------------- events
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		local name = ...
		if name == ADDON then
			-- SavedVariables names follow the build (see the .toc)
			local dbName = ns.HARDCORE and "HardcoreMapNotesDB" or "ForeverMapNotesDB"
			local charName = ns.HARDCORE and "HardcoreMapNotesCharDB" or "ForeverMapNotesCharDB"
			_G[dbName] = _G[dbName] or {}
			_G[charName] = _G[charName] or {}
			applyDefaults(_G[dbName], DEFAULTS)
			applyDefaults(_G[charName], CHAR_DEFAULTS)
			_G[dbName].alert = nil -- the ZemMod node alert's settings (removed in zm5)
			Core.db = _G[dbName]
			Core.char = _G[charName]
			ns.SetLanguage(Core.db.lang)
		elseif name == "Blizzard_WorldMap" and ns.WorldMap then
			ns.WorldMap:Init()
		end
	elseif event == "PLAYER_LOGIN" then
		if ns.WorldMap then
			ns.WorldMap:Init()
		end
		ns.MinimapPins:Init()
		ns.Routes:Init()
		ns.Live:Init()
		if ns.Hardcore then
			ns.Hardcore:Init()
		end
		ns.MinimapButton:Init()
		ns.Menu:Init()
		f:RegisterEvent("LOOT_READY")
		f:RegisterEvent("LOOT_OPENED")
		f:RegisterEvent("LOOT_CLOSED")
		f:RegisterEvent("PLAYER_TARGET_CHANGED")
		f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
		f:RegisterEvent("NAME_PLATE_UNIT_ADDED")
		f:RegisterEvent("TAXIMAP_OPENED")
		f:RegisterEvent("UI_INFO_MESSAGE")
		f:RegisterEvent("SKILL_LINES_CHANGED")
		f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
		f:RegisterEvent("MODIFIER_STATE_CHANGED")
		if ns.BookData then
			f:RegisterEvent("QUEST_PROGRESS")
			f:RegisterEvent("QUEST_COMPLETE")
			f:RegisterEvent("QUEST_TURNED_IN")
			-- completed quests are only known a moment after login
			C_Timer.After(5, function()
				Core:SyncBookQuests()
			end)
		end
	elseif event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
		Core:OnQuestWindow()
	elseif event == "QUEST_TURNED_IN" then
		Core:OnQuestTurnedIn((...))
	elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
		Core:OnLoot()
	elseif event == "LOOT_CLOSED" then
		lootHandled = false
	elseif event == "PLAYER_TARGET_CHANGED" then
		Core:LearnRareSighting("target")
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		Core:LearnRareSighting("mouseover")
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		Core:LearnRareSighting((...))
	elseif event == "TAXIMAP_OPENED" then
		Core:SyncTaxiNodes()
	elseif event == "UI_INFO_MESSAGE" then
		local _, msg = ...
		if msg and ERR_NEWTAXIPATH and msg == ERR_NEWTAXIPATH then
			Core:OnNewTaxiPath()
		end
	elseif event == "SKILL_LINES_CHANGED" then
		skillCache = nil
		if Core.db and (Core.db.onlyMySkill or Core.db.craftMine) then
			Core:Refresh()
		end
	elseif event == "GET_ITEM_INFO_RECEIVED" or event == "MODIFIER_STATE_CHANGED" then
		Core:RefreshTooltip()
	end
end)
