-- ForeverMapNotes - Alert.lua
-- A sound when a node you track comes within about 30 yards of you.
--
-- The game's interact targeting (the "soft target") picks the interactable
-- object near you; PLAYER_SOFT_INTERACT_CHANGED fires when it changes and
-- UnitGUID("softinteract") names it (Live.lua turns the object ID into a node
-- type and calls Alert:NodeNearby). While the alert is on, interact targeting
-- is turned on all around you at 30 yards (CVars below); the values you had
-- come back when you turn it off. The game may stop short of 30 yards: its own
-- note says the range is limited by each object's interact range.
--  * Follows the filters: category, type and "Only nodes I can gather".
--  * One sound per node (each spawn has its own GUID), at most every 2 s.
--  * Not in combat unless "Also in combat" is on.
--
-- (Until Blizzard's update of 2026-11-07 the alert read the minimap's
-- tracking dots instead; that version is in archive/node-alert-zm4.)

local _, ns = ...
local L = ns.L
local Alert = {}
ns.Alert = Alert

local FORGET = 600 -- seconds without seeing a node before it counts as new again
local SOUND_GAP = 2 -- seconds between two sounds

-- The interact targeting the alert needs: always on, all around you, 30 yards.
local WANTED = {
	{ name = "SoftTargetInteract", value = "3" }, -- 0 off, 1 gamepad, 2 keyboard and mouse, 3 always
	{ name = "SoftTargetInteractArc", value = "2" }, -- 0 straight ahead, 1 in front, 2 anywhere around you
	{ name = "SoftTargetInteractRange", value = "30" }, -- yards (the game's default is 10)
}
Alert.WANTED = WANTED

-- Sound choices: SOUNDKIT name, with its ID for clients without the constant.
Alert.SOUNDS = {
	{ key = "ping", label = "Map ping", kit = "MAP_PING", id = 3175 },
	{ key = "whisper", label = "Whisper", kit = "TELL_MESSAGE", id = 3081 },
	{ key = "invite", label = "Group invite", kit = "IG_PLAYER_INVITE", id = 880 },
	{ key = "coins", label = "Coins", kit = "LOOT_WINDOW_COIN_SOUND", id = 120 },
	{ key = "ready", label = "Ready check", kit = "READY_CHECK", id = 8960 },
	{ key = "warning", label = "Raid warning (loud)", kit = "RAID_WARNING", id = 8959 },
}

local function db()
	return ns.Core.db.alert
end

local function isSecret(v)
	return issecretvalue and issecretvalue(v)
end

---------------------------------------------------------------- interact settings
local function getCVar(name)
	if C_CVar and C_CVar.GetCVar then
		return C_CVar.GetCVar(name)
	end
	return GetCVar and GetCVar(name)
end

local function setCVar(name, value)
	if C_CVar and C_CVar.SetCVar then
		return C_CVar.SetCVar(name, value)
	end
	return SetCVar and SetCVar(name, value)
end

-- "30" and "30.000000" are the same setting.
local function same(a, b)
	if a == b then
		return true
	end
	local na, nb = tonumber(a), tonumber(b)
	return na ~= nil and na == nb
end

-- Whether the interact settings are what the alert needs.
function Alert:SettingsReady()
	for _, w in ipairs(WANTED) do
		if not same(getCVar(w.name), w.value) then
			return false
		end
	end
	return true
end

-- On: sets the interact CVars, remembering the values you had (once).
-- Off: puts back each one you had, unless you changed it since.
-- CVar changes wait until the end of combat.
function Alert:ApplySettings()
	if InCombatLockdown and InCombatLockdown() then
		self.pending = true
		return
	end
	self.pending = false
	local a = db()
	a.saved = a.saved or {}
	if a.on then
		for _, w in ipairs(WANTED) do
			local current = getCVar(w.name)
			if current ~= nil and not same(current, w.value) then
				if a.saved[w.name] == nil then
					a.saved[w.name] = current
				end
				setCVar(w.name, w.value)
			end
		end
	else
		for _, w in ipairs(WANTED) do
			local old = a.saved[w.name]
			if old ~= nil and same(getCVar(w.name), w.value) then
				setCVar(w.name, old)
			end
			a.saved[w.name] = nil
		end
	end
end

function Alert:SetOn(on)
	db().on = on and true or false
	self:ApplySettings()
end

---------------------------------------------------------------- nodes
local heard = {} -- [GUID] = when the node was last seen
local heardCount = 0
local lastSound = -math.huge
Alert.last = nil -- the last node announced: { t, key, name }

-- Whether a node type is one you track: its category and type are shown, and
-- "Only nodes I can gather" agrees.
local function tracked(key)
	return ns.Core:TypeVisible(key)
end

local function compass(mapID, px, py, x, y)
	local size = ns.MapSizeYards(mapID)
	if not size then
		return nil
	end
	local east, north = (x - px) * size[1], -(y - py) * size[2]
	local dirs = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
	local a = math.atan2(east, north) -- 0 = north, clockwise
	local i = math.floor(a / (math.pi / 4) + 0.5) % 8 + 1
	return math.floor(math.sqrt(east * east + north * north) + 0.5), L[dirs[i]]
end

-- The object's name as the game shows it, else the node type's name.
local function nameOf(key)
	local name = UnitName and UnitName("softinteract")
	if type(name) == "string" and not isSecret(name) and name ~= "" then
		return name
	end
	return ns.Core:NodeName(key)
end

-- Interact targeting picked a node object (Live.lua). guid is that spawn's GUID;
-- pin is the spawn pin it matched, if any (for the chat line's distance).
function Alert:NodeNearby(key, guid, pin)
	local a = db()
	if not a.on or (InCombatLockdown() and not a.combat) or not tracked(key) then
		return
	end
	local now = GetTime()
	local seen = heard[guid]
	heard[guid] = now
	if seen and now - seen < FORGET then
		return
	end
	if not seen then
		heardCount = heardCount + 1
	end
	if heardCount > 500 then -- forget the old ones now and then
		for g, t in pairs(heard) do
			if now - t >= FORGET then
				heard[g] = nil
				heardCount = heardCount - 1
			end
		end
	end
	local name = nameOf(key)
	self.last = { t = now, key = key, name = name }
	if now - lastSound >= SOUND_GAP then
		lastSound = now
		self:Play()
	end
	if a.chat then
		local mapID, px, py = ns.Core:PlayerPosition()
		local yards, dir
		if pin and px and pin.map == mapID then
			yards, dir = compass(mapID, px, py, pin.x, pin.y)
		end
		if yards then
			ns.Print(string.format(L["%s nearby: %d yards %s"], name, yards, dir))
		else
			ns.Print(string.format(L["%s nearby"], name))
		end
	end
end

---------------------------------------------------------------- public
function Alert:Play(key)
	key = key or db().sound
	local sound = self.SOUNDS[1]
	for _, s in ipairs(self.SOUNDS) do
		if s.key == key then
			sound = s
		end
	end
	PlaySound((SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id, "Master")
end

-- Forget the nodes heard: the next ones in reach count as new.
function Alert:Reset()
	wipe(heard)
	heardCount = 0
end

function Alert:Init()
	if self.frame then
		return
	end
	local f = CreateFrame("Frame")
	self.frame = f
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", function()
		if Alert.pending then
			Alert:ApplySettings()
		end
	end)
	self:ApplySettings()
end

function Alert:PrintStatus()
	local a = db()
	ns.Print(string.format("Node alert: %s, sound %s, in combat %s, chat %s", a.on and "on" or "off", a.sound,
		a.combat and "on" or "off", a.chat and "on" or "off"))
	local parts = {}
	for _, w in ipairs(WANTED) do
		parts[#parts + 1] = string.format("%s %s (needs %s)", w.name, tostring(getCVar(w.name)), w.value)
	end
	print("  interact targeting: " .. table.concat(parts, ", ") .. (self.pending and " - waiting for the end of combat" or ""))
	local guid = UnitGUID and UnitGUID("softinteract")
	if guid == nil then
		print("  interact target now: none")
	elseif isSecret(guid) then
		print("  interact target now: hidden by the game")
	else
		local unitType, _, _, _, _, id = strsplit("-", guid)
		local key = ns.Live:NodeTypeOf(tonumber(id))
		print(string.format("  interact target now: %s %s%s", tostring(unitType), tostring(id), key and (" = " .. key) or " (not a node)"))
	end
	local last = self.last
	if last then
		print(string.format("  last alert: %s (%s), %.0f s ago", last.name, last.key, GetTime() - last.t))
	else
		print("  no node heard yet")
	end
	print(string.format("  nodes heard this session: %d", heardCount))
end

-- /fmn alert [on|off|test|debug]
function Alert:Command(arg)
	if arg == "test" then
		self:Play()
	elseif arg == "debug" then
		self:PrintStatus()
	else
		local on
		if arg == "on" then
			on = true
		elseif arg == "off" then
			on = false
		else
			on = not db().on
		end
		self:SetOn(on)
		ns.Print(on and L["Node alert sound: on"] or L["Node alert sound: off"])
	end
end
