-- ForeverMapNotes - Live.lua
-- Live status for minimap pins: green = spawned / alive, red = gone / dead.
--
-- What the game lets an addon see:
--  * Rares: nameplates, target and mouseover (about nameplate range). Alive =
--    green; dead, or you are next to its spot and it isn't there = red.
--  * Ore/herbs/chests: there is no API listing world objects. The "soft
--    interact" target (the interact icon you get a few yards from an object)
--    names the object in front of you, so a node right next to you = green.
--    Gathered, or you stand on the spot and nothing is there = red for a while.
-- Unknown = no ring.

local _, ns = ...
local Live = {}
ns.Live = Live

local SCAN_INTERVAL = 0.5
local RARE_UP_TIME = 30 -- green while seen alive in the last N seconds
local RARE_DOWN_TIME = 600 -- red after death
local RARE_ABSENT_RANGE = 30 -- yards: next to a spawn point, rare not in sight
local RARE_LINK_RANGE = 150 -- yards: a sighting colors spawn points this close
local NODE_UP_TIME = 300 -- green after the node was confirmed
local NODE_DOWN_TIME = 600 -- red after you gathered it
local NODE_ABSENT_RANGE = 5 -- yards: standing on the spot, nothing detected
local NODE_MATCH_RANGE = 25 -- yards: detected object -> closest pin
local ABSENT_DELAY = 2 -- seconds near the spot before calling it absent
local ABSENT_TIME = 180 -- red after an absent check

-- Game object IDs of each node type (from the QuestieDB Forever object data).
local OBJECT_TYPES = {
	arthastears = { 142141, 176642 },
	blacklotus = { 176589 },
	blindweed = { 142143, 183046 },
	bloodstone = { 2653 },
	briarthorn = { 1621, 3729 },
	bruiseweed = { 1622, 3730 },
	chest = { 2843, 2844, 2849, 2850, 2852, 2855, 2857, 4149, 74447, 74448, 75293, 75295, 75296, 75297, 75298, 75299, 75300, 106318, 106319, 131978, 153451, 153453, 153454, 153462, 153463, 153464, 153468, 153469, 178144 },
	copper = { 1731, 2055, 3763, 103713, 181248 },
	darkiron = { 165658 },
	dreamfoil = { 176584, 176639, 180168 },
	earthroot = { 1619, 3726 },
	fadeleaf = { 2042 },
	firebloom = { 2866 },
	ghostmushroom = { 142144 },
	gold = { 1734, 73941, 150080, 181109 },
	goldensansam = { 176583, 176638, 180167 },
	goldthorn = { 2046 },
	gravemoss = { 1628 },
	gromsblood = { 142145, 176637 },
	icecap = { 176588 },
	incendicite = { 1610, 1667 },
	indurium = { 19903 },
	iron = { 1735 },
	khadgar = { 2043 },
	kingsblood = { 1624 },
	liferoot = { 2041 },
	mageroyal = { 1620, 3727 },
	mithril = { 2040, 123310, 150079, 176645 },
	peacebloom = { 1618, 3724 },
	plaguebloom = { 176587, 176641 },
	purplelotus = { 142140, 180165 },
	richthorium = { 175404, 177388 },
	silver = { 1733, 73940, 105569 },
	silverleaf = { 1617, 3725 },
	silversage = { 176586, 176640, 180166 },
	steelbloom = { 1623 },
	stranglekelp = { 2045 },
	strongbox = { 2039, 123330, 123331, 123332, 123333 },
	sungrass = { 142142, 176636, 180164 },
	thorium = { 324, 123848, 150082, 176643 },
	tin = { 1732, 2054, 3764, 103711, 181249 },
	truesilver = { 2047, 123309, 150081, 181108 },
	wintersbite = { 2044 },
}
local objectToType = {}
for key, ids in pairs(OBJECT_TYPES) do
	for _, id in ipairs(ids) do
		objectToType[id] = key
	end
end
for id, key in pairs(ns.FishObjects or {}) do
	objectToType[id] = key
end
local FISH_MATCH_RANGE = 40 -- yards: pool positions are estimates
-- Only these are checked for "standing on the spot and nothing is there".
local ABSENT_CATS = { ore = true, herb = true, treasure = true }

local pinState = {} -- [pinKey] = { state = "up"|"down", untilT = time }
local nearSince = {} -- [pinKey] = time the absent check started
local rareSeen = {} -- [npcID] = { t, dead, map, x, y }
local lastSoft = {} -- [nodeType] = time it was last seen through soft interact
local softWorks = false

local function isSecret(v)
	return issecretvalue and issecretvalue(v)
end

local function idsFromGUID(guid)
	if type(guid) ~= "string" or isSecret(guid) then
		return nil
	end
	local unitType, _, _, _, _, id = strsplit("-", guid)
	return unitType, tonumber(id)
end

function Live:Key(pin)
	if not pin.key then
		pin.key = (pin.map or 0) .. ":" .. (pin.type or ("npc" .. tostring(pin.npc))) .. ":" .. math.floor(pin.x * 1000 + 0.5) .. ":" .. math.floor(pin.y * 1000 + 0.5)
	end
	return pin.key
end

-- Distance in yards between two points of the same zone map.
local function yards(mapID, x1, y1, x2, y2)
	local size = ns.MapSizeYards(mapID)
	if not size then
		return nil
	end
	local dx, dy = (x1 - x2) * size[1], (y1 - y2) * size[2]
	return math.sqrt(dx * dx + dy * dy)
end

local function isRare(npcID)
	return npcID and (ns.RareData[npcID] or ns.Core.db.learned.rares[npcID]) and true or false
end

---------------------------------------------------------------- state query
-- Returns "up", "down" or nil (unknown) for a pin.
function Live:State(pin)
	local now = GetTime()
	if pin.cat == "rare" then
		local s = rareSeen[pin.npc]
		if s and s.map == pin.map then
			local d = yards(pin.map, pin.x, pin.y, s.x, s.y)
			if d and d < RARE_LINK_RANGE then
				if s.dead and now - s.t < RARE_DOWN_TIME then
					return "down"
				elseif not s.dead and now - s.t < RARE_UP_TIME then
					return "up"
				end
			end
		end
	end
	local ps = pinState[self:Key(pin)]
	if ps and ps.untilT > now then
		return ps.state
	end
	return nil
end

-- Bumped on every node state change, so the farm route knows when to rebuild.
Live.version = 0

local function setPin(pin, state, duration)
	pinState[Live:Key(pin)] = { state = state, untilT = GetTime() + duration }
	Live.version = Live.version + 1
end

-- When a gathered / empty spot stops counting as gone, or nil if it isn't gone.
function Live:DownUntilKey(key)
	local ps = pinState[key]
	if ps and ps.state == "down" and ps.untilT > GetTime() then
		return ps.untilT
	end
end

function Live:DownUntil(pin)
	return self:DownUntilKey(self:Key(pin))
end

-- Closest pin of a node type to the player (or to the given point), within range.
local function closestPin(nodeType, maxYards, mapID, px, py)
	if not px then
		mapID, px, py = ns.Core:PlayerPosition()
	end
	if not px then
		return nil
	end
	local best, bestD
	for _, pin in ipairs(ns.Core:GetPins(mapID)) do
		if pin.type == nodeType then
			local d = yards(mapID, pin.x, pin.y, px, py)
			if d and d < maxYards and (not bestD or d < bestD) then
				best, bestD = pin, d
			end
		end
	end
	return best
end

---------------------------------------------------------------- respawn timers
-- Saved per realm: [npcID] = { dead = time() of the kill, respawn = seconds }.
-- The respawn time is learned: the shortest gap seen between a kill and the
-- next time the rare shows up alive.
local RESPAWN_MIN = 120 -- shorter gaps are another copy of the rare, not a respawn
local CORPSE_TIME = 900 -- the same corpse seen again does not restart the timer
local KILL_SHOWN = 48 * 3600 -- older kills are not shown

local function timers()
	local all = ns.Core.db.rareTimers
	local realm = GetRealmName() or "?"
	all[realm] = all[realm] or {}
	return all[realm]
end

function Live:RecordDeath(npcID)
	local t = timers()
	local e = t[npcID] or {}
	local now = time()
	if e.dead and now - e.dead < CORPSE_TIME then
		return
	end
	e.dead = now
	t[npcID] = e
end

function Live:RecordAlive(npcID)
	local e = timers()[npcID]
	if not (e and e.dead) then
		return
	end
	local gap = time() - e.dead
	if gap >= RESPAWN_MIN and (not e.respawn or gap < e.respawn) then
		e.respawn = gap
	end
	e.dead = nil
end

local function duration(sec)
	local m = math.floor(sec / 60 + 0.5)
	if m < 60 then
		return string.format("%d min", math.max(m, 1))
	end
	return string.format("%dh %02dmin", math.floor(m / 60), m % 60)
end

-- Kill time and learned respawn lines for a rare's tooltip.
function Live:FillTimer(tt, npcID)
	local e = timers()[npcID]
	if not e then
		return
	end
	local L = ns.L
	local ago = e.dead and time() - e.dead
	if ago and ago < KILL_SHOWN then
		tt:AddLine(string.format(L["Killed %s ago"], duration(ago)), 1, 0.5, 0.3)
		if e.respawn then
			local left = e.respawn - ago
			if left > 0 then
				tt:AddLine(string.format(L["May respawn in ~%s"], duration(left)), 1, 0.82, 0)
			else
				tt:AddLine(string.format(L["May be up again (respawn ~%s)"], duration(e.respawn)), 0.2, 1, 0.35)
			end
		end
	elseif e.respawn then
		tt:AddLine(string.format(L["Respawn time: ~%s (learned)"], duration(e.respawn)), 0.6, 0.6, 0.6)
	end
end

---------------------------------------------------------------- events in
function Live:SeeUnit(unit)
	if not unit or not UnitExists(unit) then
		return
	end
	local unitType, npcID = idsFromGUID(UnitGUID(unit))
	if unitType ~= "Creature" or not isRare(npcID) then
		return
	end
	local mapID, x, y = ns.Core:PlayerPosition()
	if not x then
		return
	end
	local dead = UnitIsDead(unit)
	if isSecret(dead) then
		dead = false
	end
	if ns.Hardcore and not dead then
		ns.Hardcore:OnRareSeen(npcID, unit)
	end
	if dead then
		self:RecordDeath(npcID)
	else
		self:RecordAlive(npcID)
	end
	local prev = rareSeen[npcID]
	rareSeen[npcID] = { t = GetTime(), dead = dead and true or false, map = mapID, x = x, y = y }
	if not prev or prev.dead ~= rareSeen[npcID].dead then
		self:Changed()
	end
end

function Live:RareDown(npcID)
	self:RecordDeath(npcID)
	local mapID, x, y = ns.Core:PlayerPosition()
	if x then
		rareSeen[npcID] = { t = GetTime(), dead = true, map = mapID, x = x, y = y }
		self:Changed()
	end
end

function Live:NodeGathered(nodeType)
	local pin = closestPin(nodeType, NODE_MATCH_RANGE)
	if pin then
		setPin(pin, "down", NODE_DOWN_TIME)
		self:Changed()
	end
end

-- You fished from a pool: it is there right now.
function Live:NodeSeen(nodeType, mapID, x, y)
	local pin = closestPin(nodeType, FISH_MATCH_RANGE, mapID, x, y)
	if pin then
		setPin(pin, "up", NODE_UP_TIME)
		self:Changed()
	end
end

function Live:OnSoftInteract()
	local unitType, objectID = idsFromGUID(UnitGUID("softinteract"))
	if unitType ~= "GameObject" then
		return
	end
	softWorks = true
	local nodeType = objectToType[objectID]
	if not nodeType then
		return
	end
	lastSoft[nodeType] = GetTime()
	local pin = closestPin(nodeType, NODE_MATCH_RANGE)
	if pin then
		setPin(pin, "up", NODE_UP_TIME)
		nearSince[self:Key(pin)] = nil
		self:Changed()
	end
end

---------------------------------------------------------------- periodic scan
local function scanNameplates()
	if not C_NamePlate or not C_NamePlate.GetNamePlates then
		return
	end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit then
			Live:SeeUnit(unit)
		end
	end
end

-- Next to a spawn point and nothing there -> red for a while.
local function checkAbsent()
	local core = ns.Core
	local mapID, px, py = core:PlayerPosition()
	if not px then
		return
	end
	local now = GetTime()
	local nameplatesOn = GetCVar("nameplateShowEnemies") == "1"
	for _, pin in ipairs(core:GetPins(mapID)) do
		local range
		if pin.cat == "rare" then
			range = nameplatesOn and RARE_ABSENT_RANGE or nil
		elseif ABSENT_CATS[pin.cat] then
			range = softWorks and NODE_ABSENT_RANGE or nil
		end
		if range then
			local key = Live:Key(pin)
			local d = yards(mapID, pin.x, pin.y, px, py)
			if d and d < range and not Live:State(pin) then
				local seenRecently
				if pin.cat == "rare" then
					local s = rareSeen[pin.npc]
					seenRecently = s and now - s.t < 3
				else
					seenRecently = lastSoft[pin.type] and now - lastSoft[pin.type] < 3
				end
				if seenRecently then
					nearSince[key] = nil
				elseif not nearSince[key] then
					nearSince[key] = now
				elseif now - nearSince[key] >= ABSENT_DELAY then
					nearSince[key] = nil
					setPin(pin, "down", ABSENT_TIME)
				end
			else
				nearSince[key] = nil
			end
		end
	end
end

function Live:Changed()
	if ns.MinimapPins then
		ns.MinimapPins:Refresh()
	end
end

function Live:Init()
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_SOFT_INTERACT_CHANGED")
	f:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	f:RegisterEvent("PLAYER_TARGET_CHANGED")
	f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
	-- rare sightings also feed the respawn timers and the Hardcore alerts,
	-- so the scan runs even with the rings off
	f:SetScript("OnEvent", function(_, event, unit)
		if event == "PLAYER_SOFT_INTERACT_CHANGED" then
			Live:OnSoftInteract()
		elseif event == "NAME_PLATE_UNIT_ADDED" then
			Live:SeeUnit(unit)
		elseif event == "PLAYER_TARGET_CHANGED" then
			Live:SeeUnit("target")
		else
			Live:SeeUnit("mouseover")
		end
	end)
	local elapsed = 0
	f:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < SCAN_INTERVAL then
			return
		end
		elapsed = 0
		scanNameplates()
		if not ns.Core.db.liveStatus then
			return
		end
		checkAbsent()
		-- states expire with time, so redraw the rings regularly
		Live:Changed()
	end)
end

-- Soft interact must be on for node detection (Options checkbox).
function Live:SoftTargetAvailable()
	return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("SoftTargetInteract") ~= nil
end

function Live:SoftTargetEnabled()
	return self:SoftTargetAvailable() and C_CVar.GetCVar("SoftTargetInteract") ~= "0"
end

function Live:SetSoftTarget(on)
	if self:SoftTargetAvailable() then
		C_CVar.SetCVar("SoftTargetInteract", on and "3" or "0")
	end
end
