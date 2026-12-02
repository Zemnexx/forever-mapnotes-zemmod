-- ForeverMapNotes - WorldMap.lua
-- World map pins through a map canvas data provider (retail-style map API,
-- which the WoW Forever client uses).

local _, ns = ...
local WM = {}
ns.WorldMap = WM

local TEMPLATE = "ForeverMapNotesPinTemplate"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Base sizes in pixels, before the icon size option. Gathering nodes are
-- dense, so they stay small; flight paths and rares stand out.
local SIZE = { ore = 9, herb = 9, treasure = 12, fish = 11, flight = 20, transport = 20, rare = 20, book = 18, craft = 14 }
ns.MINIMAP_SIZE = { ore = 12, herb = 12, treasure = 13, fish = 13, flight = 17, transport = 17, rare = 17, book = 16, craft = 14 }

---------------------------------------------------------------- pin
ForeverMapNotesPinMixin = CreateFromMixins(MapCanvasPinMixin)

function ForeverMapNotesPinMixin:OnLoad()
	self:SetScalingLimits(1, 1.0, 1.25)
	self.mask = self:CreateMaskTexture()
	self.mask:SetTexture(MASK, "CLAMPTOEDGE", "CLAMPTOEDGE")
	self.mask:SetAllPoints(self.Icon)
	-- The map canvas only wires OnMouseEnter/OnMouseLeave to pins that take
	-- mouse motion (Classic Era checks this), so ask for it before acquisition.
	if self.EnableMouseMotion then
		self:EnableMouseMotion(true)
		-- clicks too, so the canvas wires OnMouseUp -> OnMouseClickAction (waypoints)
		if self.EnableMouseClicks then
			self:EnableMouseClicks(true)
		end
	else
		self:EnableMouse(true)
	end
	-- left-click sets a waypoint (Waypoint.lua); right-click still reaches the map (zoom out)
	if self.SetPassThroughButtons then
		pcall(self.SetPassThroughButtons, self, "RightButton")
	end
end

function ForeverMapNotesPinMixin:OnMouseClickAction(button)
	if button == "LeftButton" and self.data then
		ns.Waypoint:Toggle(self.data)
	end
end

-- Shared by world map and minimap pins: frame needs .Icon and .mask.
function ns.StylePin(self, data, sizes)
	local core = ns.Core
	local size = ((sizes or SIZE)[data.cat] or 16) * (core.db.iconScale or 1)
	self:SetSize(size, size)
	local icon = self.Icon
	icon:SetDesaturated(false)
	icon:SetVertexColor(1, 1, 1)
	if self.masked then
		icon:RemoveMaskTexture(self.mask)
		self.masked = false
	end
	icon:SetTexCoord(0, 1, 0, 1)
	if data.cat == "rare" then
		icon:SetTexture(ns.ICON_RARE)
		local _, elite = core:RareInfo(data.npc)
		if ns.Hardcore then
			-- Hardcore: skull colored by danger (level vs. yours), elites bigger
			local r, g, b = ns.Hardcore:DangerColor(data.npc)
			icon:SetVertexColor(r, g, b)
			if elite then
				self:SetSize(size * 1.2, size * 1.2)
			end
		elseif elite then
			icon:SetVertexColor(1, 0.82, 0.2)
		end
	elseif data.librarian then
		-- the yellow "?" of a quest you can turn in
		icon:SetTexture(ns.ICON_LIBRARIAN)
	else
		if data.cat == "flight" then
			icon:SetTexture(data.flight[4] == "H" and ns.ICON_FLIGHT_H or ns.ICON_FLIGHT_A)
			icon:SetDesaturated(data.known)
		elseif data.cat == "book" then
			icon:SetTexture(ns.ICON_BOOK)
			icon:SetDesaturated(data.done)
		elseif data.cat == "transport" then
			icon:SetTexture(data.transport[1] == "boat" and ns.ICON_BOAT or ns.ICON_ZEPPELIN)
		else
			icon:SetTexture(core:NodeIcon(data.type))
		end
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:AddMaskTexture(self.mask)
		self.masked = true
	end
end

function ForeverMapNotesPinMixin:OnAcquired(data)
	self.data = data
	-- fallback for map canvases that never installed the hover scripts
	if not self:GetScript("OnEnter") then
		self:SetScript("OnEnter", self.OnMouseEnter)
		self:SetScript("OnLeave", self.OnMouseLeave)
	end
	if not self:GetScript("OnMouseUp") then
		self:SetScript("OnMouseUp", function(pin, button)
			pin:OnMouseClickAction(button)
		end)
	end
	local onTop = data.cat == "rare" or data.cat == "flight" or data.cat == "book" or data.cat == "transport"
	self:UseFrameLevelType(onTop and "PIN_FRAME_LEVEL_VIGNETTE" or "PIN_FRAME_LEVEL_AREA_POI")
	ns.StylePin(self, data)
	self:SetPosition(data.x, data.y)
end

function ForeverMapNotesPinMixin:OnMouseEnter()
	ns.Core:ShowPinTooltip(self, self.data, "ANCHOR_RIGHT")
end

function ForeverMapNotesPinMixin:OnMouseLeave()
	ns.Core:HideTooltip()
end

---------------------------------------------------------------- transport lines
-- On continent/world maps a line joins the two docks of each boat/zeppelin.
local tFrame
local tLines, tUsed = {}, 0
local LINE_COLOR = { boat = { 0.35, 0.75, 1 }, zeppelin = { 1, 0.45, 0.25 } }

local function clearTransportLines()
	for i = 1, tUsed do
		tLines[i]:Hide()
	end
	tUsed = 0
end

local function drawTransportLines(map, pins)
	clearTransportLines()
	local ends = {}
	for _, p in ipairs(pins) do
		if p.cat == "transport" then
			ends[p.transport] = ends[p.transport] or {}
			table.insert(ends[p.transport], p)
		end
	end
	local canvas = map:GetCanvas()
	if not tFrame then
		tFrame = CreateFrame("Frame", nil, canvas)
		tFrame:SetAllPoints(canvas)
	end
	tFrame:SetFrameLevel(canvas:GetFrameLevel() + 1)
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	for t, list in pairs(ends) do
		local a, b = list[1], list[2]
		-- both docks on this map and not on the same zone map (the docks' own zone shows no line)
		if a and b and a.from[1] ~= map:GetMapID() then
			tUsed = tUsed + 1
			local line = tLines[tUsed]
			if not line then
				line = tFrame:CreateLine(nil, "ARTWORK")
				tLines[tUsed] = line
			end
			local c = LINE_COLOR[t[1]] or LINE_COLOR.boat
			line:SetColorTexture(c[1], c[2], c[3], 0.7)
			line:SetThickness(math.max(1.5, w / 600))
			line:SetStartPoint("TOPLEFT", tFrame, a.x * w, -a.y * h)
			line:SetEndPoint("TOPLEFT", tFrame, b.x * w, -b.y * h)
			line:Show()
		end
	end
end

---------------------------------------------------------------- data provider
local Provider = CreateFromMixins(MapCanvasDataProviderMixin)

function Provider:RemoveAllData()
	self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
	ns.Routes:ClearWorldMap()
	clearTransportLines()
end

function Provider:RefreshAllData()
	self:RemoveAllData()
	local db = ns.Core.db
	if not db or not db.worldmap then
		return
	end
	local map = self:GetMap()
	local mapID = map:GetMapID()
	local pins = ns.Core:GetPins(mapID)
	for _, pin in ipairs(pins) do
		map:AcquirePin(TEMPLATE, pin)
	end
	ns.Routes:DrawWorldMap(map, mapID)
	drawTransportLines(map, pins)
end

function Provider:OnCanvasSizeChanged()
	local map = self:GetMap()
	ns.Routes:DrawWorldMap(map, map:GetMapID())
	if ns.Core.db and ns.Core.db.worldmap then
		drawTransportLines(map, ns.Core:GetPins(map:GetMapID()))
	end
end

function Provider:OnMapChanged()
	self:RefreshAllData()
	-- the rare list in the filter panel follows the zone being viewed
	ns.FilterPanel:Update()
end

function WM:Init()
	if self.added or not WorldMapFrame or not WorldMapFrame.AddDataProvider then
		return
	end
	WorldMapFrame:AddDataProvider(Provider)
	self.added = true
	ns.FilterPanel:Init()
	ns.Levels:Init()
end

function WM:Refresh()
	if self.added and WorldMapFrame:IsShown() then
		Provider:RefreshAllData()
	end
end
