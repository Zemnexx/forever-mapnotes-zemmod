-- ForeverMapNotes - Minimap.lua
-- Pins drawn on the minimap (relative to the player, rotation aware) and the
-- draggable minimap button.

local ADDON, ns = ...
local L = ns.L

---------------------------------------------------------------- minimap pins
local MP = {}
ns.MinimapPins = MP

local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local pool, used = {}, 0
local mapSizes = {}
local dirty = true
local last = {}

-- Zone size in yards, from the native map rectangle.
local function mapSize(mapID)
	local s = mapSizes[mapID]
	if s == nil then
		s = false
		local _, a = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
		local _, b = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 1))
		if a and b then
			local w, h = math.abs(a.y - b.y), math.abs(a.x - b.x)
			if w > 0 and h > 0 then
				s = { w, h }
			end
		end
		mapSizes[mapID] = s
	end
	return s
end
ns.MapSizeYards = mapSize

-- Neon dashed ring around a pin: green = spawned/alive, red = gone/dead.
local DASHES = 12
local RING_COLORS = { up = { 0.2, 1, 0.35 }, down = { 1, 0.1, 0.15 } }

local function createRing(b)
	local ring = CreateFrame("Frame", nil, b)
	ring:SetPoint("CENTER")
	ring.glow, ring.dash = {}, {}
	for i = 1, DASHES do
		local g = ring:CreateTexture(nil, "BACKGROUND")
		g:SetBlendMode("ADD")
		ring.glow[i] = g
		local d = ring:CreateTexture(nil, "OVERLAY")
		d:SetBlendMode("ADD")
		ring.dash[i] = d
	end
	return ring
end

local function showRing(b, state, pinSize)
	local ring = b.ring or createRing(b)
	b.ring = ring
	local c = RING_COLORS[state]
	local r = pinSize / 2 + 4
	local dashLen = (2 * math.pi * r / DASHES) * 0.55
	ring:SetSize(r * 2, r * 2)
	for i = 1, DASHES do
		local a = (i - 1) * 2 * math.pi / DASHES
		local x, y = math.cos(a) * r, math.sin(a) * r
		local g, d = ring.glow[i], ring.dash[i]
		g:SetColorTexture(c[1], c[2], c[3], 0.35)
		g:SetSize(dashLen + 2, 4)
		g:ClearAllPoints()
		g:SetPoint("CENTER", ring, "CENTER", x, y)
		g:SetRotation(a + math.pi / 2)
		d:SetColorTexture(c[1], c[2], c[3], 1)
		d:SetSize(dashLen, 1.5)
		d:ClearAllPoints()
		d:SetPoint("CENTER", ring, "CENTER", x, y)
		d:SetRotation(a + math.pi / 2)
	end
	ring:Show()
end

-- Ore, herb and chest spawn points as rings or faded icons (db.spawnStyle), so
-- the game's own tracking dot (Find Minerals / Herbs / Treasure) shows through:
-- the minimap draws its dots under every frame on top of it. Ring colors stay
-- clear of the dots' yellow and of the live status rings' green and red.
local SPAWN_COLORS = { ore = { 1, 0.55, 0.15 }, herb = { 0.3, 0.85, 1 }, treasure = { 0.8, 0.5, 1 } }
local FADED_ALPHA = 0.4
local SEGMENTS = 16

local function showSpawnRing(b, cat, pinSize)
	local ring = b.spawnRing
	if not ring then
		ring = CreateFrame("Frame", nil, b)
		ring:SetPoint("CENTER")
		ring.seg = {}
		for i = 1, SEGMENTS do
			ring.seg[i] = ring:CreateTexture(nil, "ARTWORK")
		end
		b.spawnRing = ring
	end
	local key = cat .. pinSize
	if ring.key ~= key then -- only redrawn when the size or the color changes
		ring.key = key
		local c = SPAWN_COLORS[cat]
		local r = pinSize / 2 + 1
		local len = (2 * math.pi * r / SEGMENTS) * 1.15
		ring:SetSize(r * 2, r * 2)
		for i = 1, SEGMENTS do
			local a = (i - 1) * 2 * math.pi / SEGMENTS
			local s = ring.seg[i]
			s:SetColorTexture(c[1], c[2], c[3], 0.95)
			s:SetSize(len, 1.5)
			s:ClearAllPoints()
			s:SetPoint("CENTER", ring, "CENTER", math.cos(a) * r, math.sin(a) * r)
			s:SetRotation(a + math.pi / 2)
		end
	end
	ring:Show()
end

local function styleSpawnPin(b, pin, style)
	if not SPAWN_COLORS[pin.cat] or style == "icons" then
		b.Icon:SetAlpha(1)
		b.Icon:Show()
		if b.spawnRing then
			b.spawnRing:Hide()
		end
	elseif style == "faded" then
		b.Icon:SetAlpha(FADED_ALPHA)
		b.Icon:Show()
		if b.spawnRing then
			b.spawnRing:Hide()
		end
	else -- rings
		b.Icon:Hide()
		showSpawnRing(b, pin.cat, b:GetWidth())
	end
end

local function viewRadius()
	if C_Minimap and C_Minimap.GetViewRadius then
		local r = C_Minimap.GetViewRadius()
		if r and r > 0 then
			return r
		end
	end
	local zoom = Minimap:GetZoom() or 0
	return ((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[zoom] or 300
end

local function acquire()
	used = used + 1
	local b = pool[used]
	if not b then
		b = CreateFrame("Button", nil, Minimap)
		b:SetFrameStrata(Minimap:GetFrameStrata())
		b:SetFrameLevel(Minimap:GetFrameLevel() + 5)
		b.Icon = b:CreateTexture(nil, "ARTWORK")
		b.Icon:SetAllPoints()
		b.mask = b:CreateMaskTexture()
		b.mask:SetTexture(MASK, "CLAMPTOEDGE", "CLAMPTOEDGE")
		b.mask:SetAllPoints(b.Icon)
		b:SetScript("OnEnter", function(self)
			ns.Core:ShowPinTooltip(self, self.data, "ANCHOR_LEFT")
		end)
		b:SetScript("OnLeave", function()
			ns.Core:HideTooltip()
		end)
		-- left-click: waypoint (Waypoint.lua); right-click goes through to the minimap
		b:RegisterForClicks("LeftButtonUp")
		b:SetScript("OnClick", function(self)
			if self.data then
				ns.Waypoint:Toggle(self.data)
			end
		end)
		if b.SetPassThroughButtons then
			pcall(b.SetPassThroughButtons, b, "RightButton")
		end
		pool[used] = b
	end
	return b
end

local function releaseAll()
	for i = 1, used do
		pool[i]:Hide()
		pool[i].data = nil
	end
	used = 0
end

function MP:Update()
	local core = ns.Core
	local db = core.db
	if not db or not db.minimap then
		releaseAll()
		ns.Routes:ClearMinimap()
		return
	end
	local mapID, px, py = core:PlayerPosition()
	local size = mapID and mapSize(mapID)
	if not px or not size then
		releaseAll()
		ns.Routes:ClearMinimap()
		return
	end
	local rotate = GetCVar("rotateMinimap") == "1"
	local facing = rotate and GetPlayerFacing() or 0
	if facing == nil or (issecretvalue and issecretvalue(facing)) then
		facing = 0
	end
	local radius = viewRadius()
	local mw, mh = Minimap:GetWidth(), Minimap:GetHeight()

	-- skip the work when nothing moved
	if not dirty and last.map == mapID and last.x == px and last.y == py and last.f == facing and last.r == radius and last.w == mw then
		return
	end
	dirty = false
	last.map, last.x, last.y, last.f, last.r, last.w = mapID, px, py, facing, radius, mw

	releaseAll()
	local scale = (mw / 2) / radius
	local cosF, sinF = math.cos(-facing), math.sin(-facing)
	local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
	local w, h = size[1], size[2]
	for _, pin in ipairs(core:GetPins(mapID)) do
		local east = (pin.x - px) * w
		local north = -(pin.y - py) * h
		if math.abs(east) < radius and math.abs(north) < radius then
			if rotate then
				east, north = east * cosF - north * sinF, east * sinF + north * cosF
			end
			local inside
			if square then
				inside = math.abs(east) < radius and math.abs(north) < radius
			else
				inside = east * east + north * north < radius * radius * 0.92
			end
			if inside then
				local b = acquire()
				b.data = pin
				ns.StylePin(b, pin, ns.MINIMAP_SIZE)
				styleSpawnPin(b, pin, db.spawnStyle)
				local state = db.liveStatus and ns.Live:State(pin)
				if state then
					showRing(b, state, b:GetWidth())
				elseif b.ring then
					b.ring:Hide()
				end
				b:ClearAllPoints()
				b:SetPoint("CENTER", Minimap, "CENTER", east * scale, north * scale * (mh / mw))
				b:Show()
			end
		end
	end
	ns.Routes:DrawMinimap({
		mapID = mapID, px = px, py = py, w = w, h = h, radius = radius, scale = scale,
		rotate = rotate, cosF = cosF, sinF = sinF, square = square, mw = mw, mh = mh,
	})
end

function MP:Refresh()
	dirty = true
	self:Update()
end

function MP:Init()
	local elapsed = 0
	local f = CreateFrame("Frame")
	f:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed > 0.05 then
			elapsed = 0
			MP:Update()
			-- neon pulse on the status rings
			local alpha = 0.7 + 0.3 * math.sin(GetTime() * 5)
			for i = 1, used do
				local ring = pool[i].ring
				if ring and ring:IsShown() then
					ring:SetAlpha(alpha)
				end
			end
		end
	end)
	f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	f:RegisterEvent("MINIMAP_UPDATE_ZOOM")
	f:SetScript("OnEvent", function()
		MP:Refresh()
	end)
end

---------------------------------------------------------------- minimap button
local MB = {}
ns.MinimapButton = MB

local button

local function updatePosition()
	local angle = math.rad(ns.Core.db.button.angle or 200)
	local radius = (Minimap:GetWidth() / 2) + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function MB:ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local version = getMeta and getMeta(ADDON, "Version")
	GameTooltip:AddDoubleLine(ns.TITLE .. (version and ("  |cffffffffv" .. version .. "|r") or ""), "|cff888888by Siberiano12|r")
	local mapID = ns.Core:PlayerPosition()
	if mapID then
		GameTooltip:AddLine(ns.Core:MapName(mapID), 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L["Notes in this zone: %d"], #ns.Core:GetPins(mapID)), 1, 1, 1)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L["Click: filter menu  -  Drag: move"], 0.5, 0.5, 0.5)
	GameTooltip:AddLine(L["Right-click: open world map"], 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

function MB:Init()
	button = CreateFrame("Button", "ForeverMapNotesMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local overlay = button:CreateTexture(nil, "OVERLAY")
	overlay:SetSize(53, 53)
	overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	overlay:SetPoint("TOPLEFT")
	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetPoint("TOPLEFT", 7, -5)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)

	button:SetScript("OnClick", function(self, btn)
		if btn == "RightButton" then
			ToggleWorldMap()
		else
			GameTooltip:Hide()
			ns.Menu:Open(self)
		end
	end)
	button:SetScript("OnEnter", function(self)
		MB:ShowTooltip(self)
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local px, py = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			px, py = px / scale, py / scale
			ns.Core.db.button.angle = math.deg(math.atan2(py - my, px - mx))
			updatePosition()
		end)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	self:Update()
end

function MB:Update()
	if not button then
		return
	end
	if ns.Core.db.button.hide then
		button:Hide()
	else
		updatePosition()
		button:Show()
	end
end
