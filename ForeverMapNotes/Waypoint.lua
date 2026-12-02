-- ForeverMapNotes - Waypoint.lua
-- Click a pin (world map or minimap) to get a waypoint with an arrow to it.
-- Click the same pin again to remove it.
--  * TomTom installed: the waypoint goes to TomTom.
--  * Client with user waypoints + super tracking (WoW Forever): the game's own
--    map pin and arrow.
--  * Otherwise (Classic Era): our own arrow, a small movable frame that points
--    to the spot and shows the distance. Right-click it to remove.

local _, ns = ...
local L = ns.L
local WP = {}
ns.Waypoint = WP

local ARRIVE_YARDS = 8
local ARROW = "Interface\\Minimap\\MinimapArrow"

local target -- { map, x, y, title, key, kind = "tomtom"|"native"|"arrow", world = { continent, wx, wy } }
local frame

---------------------------------------------------------------- helpers
local function worldPos(mapID, x, y)
	if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then
		return nil
	end
	local continent, pos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
	if continent and pos then
		return continent, pos.x, pos.y
	end
end

-- Name shown on the arrow / in chat.
function WP:Title(pin)
	local core = ns.Core
	if pin.cat == "rare" then
		return core:RareName(pin.npc)
	elseif pin.cat == "flight" then
		local names = pin.flight[5]
		return names[ns.NameIndex()] or names[1]
	elseif pin.cat == "transport" then
		return (pin.transport[1] == "boat" and L["Boat"] or L["Zeppelin"]) .. ": " .. L[pin.from[3]]
	elseif pin.cat == "book" then
		if pin.librarian then
			return L["Librarian"]
		end
		return pin.book and (L[pin.book.name] or pin.book.name) or L["Library Books"]
	elseif pin.type then
		return core:NodeName(pin.type)
	end
	return ns.TITLE
end

-- Where the pin really is: dock pins drawn on a continent map point back to
-- their zone.
local function spotOf(pin)
	if pin.cat == "transport" and pin.from[1] ~= pin.map then
		local map, x, y = pin.from[1]
		ns.Decode(pin.from[2], function(dx, dy)
			x, y = dx, dy
		end)
		return map, x, y
	end
	return pin.map, pin.x, pin.y
end

local function spotKey(map, x, y)
	return map .. ":" .. math.floor(x * 1000 + 0.5) .. ":" .. math.floor(y * 1000 + 0.5)
end

---------------------------------------------------------------- own arrow
local function savePosition()
	local point, _, relPoint, x, y = frame:GetPoint()
	ns.Core.db.arrow = { point = point, relPoint = relPoint, x = x, y = y }
end

local function createFrame()
	frame = CreateFrame("Frame", "ForeverMapNotesArrow", UIParent)
	frame:SetSize(64, 84)
	local p = ns.Core.db.arrow or {}
	frame:SetPoint(p.point or "TOP", UIParent, p.relPoint or "TOP", p.x or 0, p.y or -140)
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePosition()
	end)
	frame:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			WP:Clear(true)
		end
	end)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(target and target.title or ns.TITLE, 1, 1, 1)
		GameTooltip:AddLine(L["Right-click: remove  -  Drag: move"], 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", GameTooltip_Hide)

	frame.arrow = frame:CreateTexture(nil, "ARTWORK")
	frame.arrow:SetSize(44, 44)
	frame.arrow:SetPoint("TOP", 0, -2)
	frame.arrow:SetTexture(ARROW)

	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.title:SetPoint("TOP", frame.arrow, "BOTTOM", 0, -2)
	frame.title:SetWidth(180)
	frame.title:SetWordWrap(false)

	frame.dist = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.dist:SetPoint("TOP", frame.title, "BOTTOM", 0, -1)

	local elapsed = 0
	frame:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed >= 0.05 then
			elapsed = 0
			WP:UpdateArrow()
		end
	end)
	frame:Hide()
end

function WP:UpdateArrow()
	if not target or target.kind ~= "arrow" or not target.world then
		return
	end
	local mapID, px, py = ns.Core:PlayerPosition()
	local pc, pwx, pwy
	if px then
		pc, pwx, pwy = worldPos(mapID, px, py)
	end
	local tc, twx, twy = target.world[1], target.world[2], target.world[3]
	if not pc or pc ~= tc then
		frame.arrow:SetVertexColor(0.5, 0.5, 0.5)
		frame.arrow:SetRotation(0)
		frame.dist:SetText(pc and L["Other continent"] or "")
		return
	end
	-- world X points north, world Y points west; facing is 0 at north, counter-clockwise
	local dNorth, dWest = twx - pwx, twy - pwy
	local yards = math.sqrt(dNorth * dNorth + dWest * dWest)
	if yards < ARRIVE_YARDS then
		ns.Print(string.format(L["Arrived: %s"], target.title))
		self:Clear(false)
		return
	end
	frame.dist:SetText(string.format(L["%d yards"], math.floor(yards + 0.5)))
	local facing = GetPlayerFacing and GetPlayerFacing()
	if not facing or (issecretvalue and issecretvalue(facing)) then
		frame.arrow:SetVertexColor(0.5, 0.5, 0.5)
		frame.arrow:SetRotation(0)
		return
	end
	local rel = math.atan2(dWest, dNorth) - facing
	frame.arrow:SetRotation(rel)
	-- green when you face it, yellow to the side, red behind you
	local off = math.abs(((rel + math.pi) % (2 * math.pi)) - math.pi) / math.pi
	frame.arrow:SetVertexColor(math.min(1, off * 2), math.min(1, 2 - off * 2), 0.1)
end

---------------------------------------------------------------- set / clear
local function nativeAvailable(mapID)
	return C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates and C_SuperTrack
		and C_SuperTrack.SetSuperTrackedUserWaypoint
		and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(mapID))
end

function WP:Clear(announce)
	if not target then
		return
	end
	if target.kind == "tomtom" and target.uid and TomTom and TomTom.RemoveWaypoint then
		pcall(TomTom.RemoveWaypoint, TomTom, target.uid)
	elseif target.kind == "native" and C_Map.ClearUserWaypoint then
		C_Map.ClearUserWaypoint()
	end
	if frame then
		frame:Hide()
	end
	if announce then
		ns.Print(L["Waypoint removed"])
	end
	target = nil
end

-- Click on a pin: set a waypoint to it, or remove it when it is the current one.
function WP:Toggle(pin)
	local map, x, y = spotOf(pin)
	if not (map and x) then
		return
	end
	local key = spotKey(map, x, y)
	if target and target.key == key then
		self:Clear(true)
		return
	end
	self:Clear(false)
	local title = self:Title(pin)
	target = { map = map, x = x, y = y, title = title, key = key }
	if TomTom and TomTom.AddWaypoint then
		local ok, uid = pcall(TomTom.AddWaypoint, TomTom, map, x, y, { title = title, from = ns.TITLE })
		if ok then
			target.kind, target.uid = "tomtom", uid
		end
	end
	if not target.kind and nativeAvailable(map) then
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
		C_SuperTrack.SetSuperTrackedUserWaypoint(true)
		target.kind = "native"
	end
	if not target.kind then
		target.kind = "arrow"
		local c, wx, wy = worldPos(map, x, y)
		target.world = c and { c, wx, wy }
		if not frame then
			createFrame()
		end
		frame.title:SetText(title)
		frame.dist:SetText("")
		frame:Show()
		self:UpdateArrow()
	end
	ns.Print(string.format(L["Waypoint set: %s"], title))
end

function WP:Current()
	return target
end
