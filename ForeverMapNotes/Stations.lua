-- ForeverMapNotes - Stations.lua
-- Crafting stations: anvils, forges, moonwells, cooking fires and the stations WoW
-- Forever added (Data/Stations.lua). Their pins are ordinary node pins of the "craft"
-- category (Core.lua: filters, world map, minimap). This file adds their tooltip,
-- the waypoint to the nearest one (any zone of your continent) and the /fmn craft
-- and /fmn nearest commands.

local _, ns = ...
local L = ns.L
local S = {}
ns.Stations = S

-- The name for the addon's language from a { enUS, ptBR, esES } list.
local function pick(list)
	return list and (list[ns.NameIndex()] or list[1])
end

function S:ProfessionName(line)
	return pick(ns.CraftProfessions and ns.CraftProfessions[line]) or tostring(line)
end

-- "Blacksmithing, Engineering" for a station type.
function S:ProfessionList(key)
	local t = ns.NodeTypes[key]
	local list = {}
	for _, line in ipairs(t and t.skills or {}) do
		list[#list + 1] = self:ProfessionName(line)
	end
	return table.concat(list, ", ")
end

-- Station types that have pins, in menu order.
function S:Types()
	return ns.TypeOrder.craft or {}
end

function S:TypeList()
	local list = {}
	for _, key in ipairs(self:Types()) do
		list[#list + 1] = ns.Core:NodeName(key)
	end
	return table.concat(list, ", ")
end

---------------------------------------------------------------- tooltip
function S:FillTooltip(tt, pin)
	local core = ns.Core
	local t = ns.NodeTypes[pin.type]
	tt:AddLine("|T" .. core:NodeIcon(pin.type) .. ":16:16|t " .. core:NodeName(pin.type), 1, 0.82, 0)
	tt:AddLine(L["Crafting station"], 0.8, 0.8, 0.8)
	local mine = core:SkillLines()
	for _, line in ipairs(t.skills or {}) do
		local rank = mine and mine[line]
		if rank then
			tt:AddLine(string.format(L["Used for %s (your skill: %d)"], self:ProfessionName(line), rank), 0.2, 1, 0.35)
		else
			tt:AddLine(string.format(L["Used for %s"], self:ProfessionName(line)), 1, 1, 1)
		end
	end
	local note = pick(t.note)
	if note then
		tt:AddLine(t.noteFormat and string.format(L[t.noteFormat], note) or note, 0.6, 0.6, 0.6)
	end
end

---------------------------------------------------------------- nearest
local function worldPos(mapID, x, y)
	if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then
		return nil
	end
	local continent, pos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
	if continent and pos then
		return continent, pos.x, pos.y
	end
end

-- Every spot of a station type with its world position, built once per type.
local spots = {}

local function spotsOf(key)
	local list = spots[key]
	if not list then
		list = {}
		for mapID, byType in pairs(ns.CraftData or {}) do
			if byType[key] then
				ns.Decode(byType[key], function(x, y)
					local c, wx, wy = worldPos(mapID, x, y)
					list[#list + 1] = { map = mapID, x = x, y = y, c = c, wx = wx, wy = wy }
				end)
			end
		end
		spots[key] = list
	end
	return list
end

-- The closest station of a type: a pin for Waypoint.lua and the distance in yards.
-- Every zone of your continent counts; only your zone when the game has no world positions.
function S:Nearest(key)
	local mapID, px, py = ns.Core:PlayerPosition()
	if not px then
		return nil
	end
	local pc, pwx, pwy = worldPos(mapID, px, py)
	local size = ns.MapSizeYards(mapID)
	local best, bestD
	for _, s in ipairs(spotsOf(key)) do
		local d
		if pc and s.c == pc then
			d = math.sqrt((s.wx - pwx) ^ 2 + (s.wy - pwy) ^ 2)
		elseif not pc and s.map == mapID and size then
			d = math.sqrt(((s.x - px) * size[1]) ^ 2 + ((s.y - py) * size[2]) ^ 2)
		end
		if d and (not bestD or d < bestD) then
			best, bestD = s, d
		end
	end
	if best then
		return { map = best.map, x = best.x, y = best.y, cat = "craft", type = key }, bestD
	end
end

-- Says where the nearest one is and puts a waypoint on it (keeps it when it is already set).
function S:GoToNearest(key)
	local name = ns.Core:NodeName(key)
	local _, px = ns.Core:PlayerPosition()
	if not px then -- most instances
		ns.Print(L["No map position here."])
		return nil
	end
	local pin, yards = self:Nearest(key)
	if not pin then
		ns.Print(string.format(L["No %s on this continent."], name))
		return nil
	end
	ns.Print(string.format(L["Nearest %s: %d yards (%s)"], name, math.floor(yards + 0.5), ns.Core:MapName(pin.map)))
	local cur = ns.Waypoint:Current()
	if not (cur and cur.map == pin.map and math.abs(cur.x - pin.x) < 0.0005 and math.abs(cur.y - pin.y) < 0.0005) then
		ns.Waypoint:Toggle(pin)
	end
	return pin
end

---------------------------------------------------------------- commands
-- Station type from what you typed: its key or name, whole, its start, or a part of it.
function S:FindType(text)
	text = (text or ""):lower():match("^%s*(.-)%s*$")
	if text == "" then
		return nil
	end
	local exact, start, part
	for _, key in ipairs(self:Types()) do
		local words = { key }
		for _, name in ipairs(ns.NodeTypes[key].names or {}) do
			words[#words + 1] = name:lower()
		end
		for _, w in ipairs(words) do
			if w == text then
				exact = exact or key
			elseif w:sub(1, #text) == text then
				start = start or key
			elseif w:find(text, 1, true) then
				part = part or key
			end
		end
	end
	return exact or start or part
end

-- /fmn craft [on|off]   /fmn nearest <station>
function S:Command(cmd, arg)
	local db = ns.Core.db
	if cmd == "craft" then
		if arg == "on" then
			db.cats.craft = true
		elseif arg == "off" then
			db.cats.craft = false
		else
			db.cats.craft = not db.cats.craft
		end
		ns.Core:Refresh()
		ns.Print(db.cats.craft and L["Crafting stations: shown"] or L["Crafting stations: hidden"])
		return
	end
	local key = self:FindType(arg)
	if not key then
		ns.Print(string.format(L["Which station? %s"], self:TypeList()))
		return
	end
	self:GoToNearest(key)
end
