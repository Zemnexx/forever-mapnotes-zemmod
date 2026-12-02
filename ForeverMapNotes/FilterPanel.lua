-- ForeverMapNotes - FilterPanel.lua
-- Collapsible filter panel pinned to the top-left corner of the world map.
-- Each category can be turned on/off and expanded to pick single ore/herb
-- types, chest types or individual rare mobs of the zone being viewed.

local _, ns = ...
local L = ns.L
local FP = {}
ns.FilterPanel = FP

local WIDTH, ROW_H, HEADER_H, BUTTONS_H = 215, 18, 24, 24
local PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS = "Interface\\Buttons\\UI-MinusButton-Up"

local panel, header, headerArrow, body, scroll, content
local rows = {}

local function db()
	return ns.Core.db
end

local function refresh()
	ns.Core:Refresh()
end

---------------------------------------------------------------- entries
local function rareEntries(list, mapID)
	local d = db()
	local found = {}
	for npcID, r in pairs(ns.RareData) do
		if r.spawns[mapID] then
			found[#found + 1] = { id = npcID, lvl = r.lvl[2], elite = r.elite }
		end
	end
	for npcID, r in pairs(d.learned.rares) do
		if r.spawns and r.spawns[mapID] and not ns.RareData[npcID] then
			found[#found + 1] = { id = npcID, lvl = r.level, elite = r.elite }
		end
	end
	for _, f in ipairs(found) do
		f.name = ns.Core:RareName(f.id)
	end
	table.sort(found, function(a, b)
		return a.name < b.name
	end)
	if #found == 0 then
		list[#list + 1] = { kind = "info", indent = 14, label = L["No rare mobs in this zone."] }
		return
	end
	for _, f in ipairs(found) do
		local lvl = f.lvl and ("  |cff888888" .. f.lvl .. (f.elite and "+" or "") .. "|r") or ""
		local name = f.name
		if ns.Hardcore then
			local r, g, b = ns.Hardcore:DangerColor(f.id)
			name = string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, name)
		end
		list[#list + 1] = {
			kind = "rare",
			indent = 14,
			label = name .. lvl,
			icon = ns.ICON_RARE,
			dim = not d.cats.rare,
			get = function()
				return not d.hiddenRares[f.id]
			end,
			toggle = function()
				d.hiddenRares[f.id] = (not d.hiddenRares[f.id]) or nil
			end,
		}
	end
end

-- Library books of the zone: the checkbox marks a book as turned in (for when
-- the automatic detection missed it).
local function bookEntries(list, mapID)
	local d = db()
	local char = ns.Core.char
	local found, seen = {}, {}
	for _, b in ipairs(ns.BookData.books) do
		for _, spot in ipairs(b.spots) do
			if spot[1] == mapID and not seen[b.key] then
				seen[b.key] = true
				found[#found + 1] = b
			end
		end
	end
	if #found == 0 then
		list[#list + 1] = { kind = "info", indent = 14, label = L["No library books in this zone."] }
		return
	end
	list[#list + 1] = { kind = "info", indent = 14, label = L["Check the books you already turned in:"] }
	for _, b in ipairs(found) do
		list[#list + 1] = {
			kind = "book",
			indent = 14,
			label = b.name,
			icon = ns.ICON_BOOK,
			dim = not d.cats.book,
			get = function()
				return char.booksDone[b.key]
			end,
			toggle = function()
				char.booksDone[b.key] = (not char.booksDone[b.key]) or nil
			end,
		}
	end
	list[#list + 1] = {
		kind = "opt",
		indent = 14,
		label = L["Show turned-in books"],
		dim = not d.cats.book,
		get = function()
			return d.showDoneBooks
		end,
		toggle = function()
			d.showDoneBooks = not d.showDoneBooks
		end,
	}
end

local function buildEntries()
	local d = db()
	local list = {}
	local mapID = WorldMapFrame and WorldMapFrame:GetMapID()
	for _, c in ipairs(ns.Categories) do
		local key = c.key
		local expandable = ns.TypeOrder[key] ~= nil or key == "rare" or key == "book"
		list[#list + 1] = {
			kind = "cat",
			key = key,
			label = L[c.label],
			icon = ns.Core:CategoryIcon(key),
			expandable = expandable,
			expanded = d.panel.expanded[key],
			get = function()
				return d.cats[key]
			end,
			toggle = function()
				d.cats[key] = not d.cats[key]
			end,
		}
		if expandable and d.panel.expanded[key] then
			if key == "rare" then
				rareEntries(list, mapID)
			elseif key == "book" then
				bookEntries(list, mapID)
			else
				for _, t in ipairs(ns.TypeOrder[key]) do
					local skill = ns.NodeTypes[t].skill
					list[#list + 1] = {
						kind = "type",
						indent = 14,
						label = ns.Core:NodeName(t) .. (skill and ("  |cff888888" .. skill .. "|r") or ""),
						icon = ns.Core:NodeIcon(t),
						dim = not d.cats[key],
						get = function()
							return ns.Core:TypeShown(t)
						end,
						toggle = function()
							ns.Core:SetTypeShown(t, not ns.Core:TypeShown(t))
						end,
					}
				end
			end
		elseif key == "flight" then
			list[#list + 1] = {
				kind = "opt",
				indent = 14,
				label = L["Show discovered flight paths"],
				dim = not d.cats.flight,
				get = function()
					return d.showKnownFlights
				end,
				toggle = function()
					d.showKnownFlights = not d.showKnownFlights
				end,
			}
		end
	end
	list[#list + 1] = {
		kind = "opt",
		label = L["Only nodes I can gather"],
		get = function()
			return d.onlyMySkill
		end,
		toggle = function()
			d.onlyMySkill = not d.onlyMySkill
		end,
	}
	list[#list + 1] = {
		kind = "opt",
		label = L["Show gathering route"],
		get = function()
			return d.route.on
		end,
		toggle = function()
			d.route.on = not d.route.on
		end,
	}
	list[#list + 1] = {
		kind = "opt",
		indent = 14,
		label = L["Farm mode"],
		dim = not d.route.on,
		get = function()
			return d.route.farm
		end,
		toggle = function()
			d.route.farm = not d.route.farm
			if d.route.farm then
				d.route.on = true
			end
		end,
	}
	-- a zone's recommended levels when hovering it on a continent map (Levels.lua)
	list[#list + 1] = {
		kind = "opt",
		label = L["Zone levels on hover"],
		get = function()
			return d.zoneLevels
		end,
		toggle = function()
			d.zoneLevels = not d.zoneLevels
		end,
	}
	if ns.Hardcore then
		list[#list + 1] = {
			kind = "opt",
			label = "|cffff3333" .. L["Hide deadly rares"] .. "|r  |cff888888+" .. d.hcDeadlyDiff .. "|r",
			get = function()
				return d.hcHideDeadly
			end,
			toggle = function()
				d.hcHideDeadly = not d.hcHideDeadly
			end,
		}
	end
	return list
end

---------------------------------------------------------------- rows
local function onRowClick(row)
	local e = row.entry
	if not e then
		return
	end
	if e.expandable then
		local exp = db().panel.expanded
		exp[e.key] = not exp[e.key] or nil
		FP:Update()
	elseif e.toggle then
		e.toggle()
		refresh()
	end
end

local function onCheckClick(check)
	local e = check:GetParent().entry
	if e and e.toggle then
		e.toggle()
		refresh()
	end
end

local function createRow()
	local row = CreateFrame("Button", nil, content)
	row:SetHeight(ROW_H)
	row:SetScript("OnClick", onRowClick)

	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)

	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(20, 20)
	row.check:SetScript("OnClick", onCheckClick)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(14, 14)

	row.arrow = row:CreateTexture(nil, "ARTWORK")
	row.arrow:SetSize(14, 14)
	row.arrow:SetPoint("RIGHT", -2, 0)

	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	return row
end

local function layoutRow(row, e, y)
	row.entry = e
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	local x = e.indent or 0

	if e.kind == "info" then
		row.check:Hide()
	else
		row.check:Show()
		row.check:ClearAllPoints()
		row.check:SetPoint("LEFT", x, 0)
		row.check:SetChecked(e.get() and true or false)
		x = x + 20
	end

	if e.icon then
		row.icon:Show()
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", x + 1, 0)
		row.icon:SetTexture(e.icon)
		x = x + 18
	else
		row.icon:Hide()
	end

	if e.expandable then
		row.arrow:Show()
		row.arrow:SetTexture(e.expanded and MINUS or PLUS)
	else
		row.arrow:Hide()
	end

	row.text:ClearAllPoints()
	row.text:SetPoint("LEFT", x + 2, 0)
	row.text:SetPoint("RIGHT", e.expandable and -18 or -2, 0)
	row.text:SetText(e.label)
	if e.kind == "cat" then
		row.text:SetFontObject("GameFontNormal")
	elseif e.kind == "info" then
		row.text:SetFontObject("GameFontDisableSmall")
	else
		row.text:SetFontObject("GameFontHighlightSmall")
	end
	row:SetAlpha(e.dim and 0.45 or 1)
	row:Show()
end

---------------------------------------------------------------- panel
-- Position is saved as an offset from the map's top-left corner and kept
-- inside the map (it changes size between windowed and maximized).
local function placePanel()
	local p = db().panel
	local container = WorldMapFrame:GetCanvasContainer()
	local x, y = p.x or 6, p.y or -6
	local maxX = math.max(0, (container:GetWidth() or WIDTH) - WIDTH)
	local minY = -math.max(0, (container:GetHeight() or HEADER_H) - HEADER_H)
	x = math.max(0, math.min(maxX, x))
	y = math.min(0, math.max(minY, y))
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", container, "TOPLEFT", x, y)
end

local function savePanelPosition()
	local container = WorldMapFrame:GetCanvasContainer()
	local p = db().panel
	p.x = panel:GetLeft() - container:GetLeft()
	p.y = panel:GetTop() - container:GetTop()
	placePanel()
end

function FP:Update()
	if not panel then
		return
	end
	placePanel()
	local d = db()
	headerArrow:SetTexture(d.panel.collapsed and PLUS or MINUS)
	if d.panel.collapsed then
		body:Hide()
		panel:SetHeight(HEADER_H)
		return
	end
	body:Show()

	local list = buildEntries()
	for i, e in ipairs(list) do
		rows[i] = rows[i] or createRow()
		layoutRow(rows[i], e, (i - 1) * ROW_H)
	end
	for i = #list + 1, #rows do
		rows[i]:Hide()
		rows[i].entry = nil
	end

	local contentH = #list * ROW_H
	content:SetHeight(math.max(contentH, 1))
	local container = WorldMapFrame:GetCanvasContainer()
	local maxBody = math.max(120, math.min(420, (container:GetHeight() or 400) - HEADER_H - BUTTONS_H - 24))
	local bodyH = math.min(contentH, maxBody)
	scroll:SetHeight(bodyH)
	panel:SetHeight(HEADER_H + BUTTONS_H + bodyH + 10)

	-- keep the scroll position valid after the list shrinks
	local maxScroll = math.max(0, contentH - bodyH)
	if scroll:GetVerticalScroll() > maxScroll then
		scroll:SetVerticalScroll(maxScroll)
	end
end

local function setAll(value)
	local d = db()
	for _, c in ipairs(ns.Categories) do
		d.cats[c.key] = value
	end
	refresh()
end

function FP:Init()
	if panel or not WorldMapFrame or not WorldMapFrame.GetCanvasContainer then
		return
	end
	local container = WorldMapFrame:GetCanvasContainer()

	panel = CreateFrame("Frame", "ForeverMapNotesFilterPanel", container, "BackdropTemplate")
	panel:SetWidth(WIDTH)
	panel:SetPoint("TOPLEFT", container, "TOPLEFT", 6, -6)
	panel:SetFrameLevel(container:GetFrameLevel() + 200)
	panel:EnableMouse(true)
	panel:SetMovable(true)
	panel:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	panel:SetBackdropColor(0.05, 0.05, 0.05, 0.88)
	panel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

	-- header: click to collapse/expand
	header = CreateFrame("Button", nil, panel)
	header:SetPoint("TOPLEFT", 4, -3)
	header:SetPoint("TOPRIGHT", -4, -3)
	header:SetHeight(HEADER_H - 4)
	local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("LEFT", 4, 0)
	title:SetText(ns.TITLE .. "  |cffffffff" .. L["Filters"] .. "|r")
	-- the longer "(ZemMod)" title: smaller text when it would run under the arrow
	local textWidth = title:GetStringWidth()
	if textWidth and textWidth > WIDTH - 36 then
		title:SetFontObject("GameFontNormalSmall")
	end
	headerArrow = header:CreateTexture(nil, "ARTWORK")
	headerArrow:SetSize(16, 16)
	headerArrow:SetPoint("RIGHT", -2, 0)
	local hl = header:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	-- header: click collapses, drag moves the panel, right-click puts it back
	header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnClick", function(self, button)
		if self.justDragged then
			return
		end
		local p = db().panel
		if button == "RightButton" then
			p.x, p.y = nil, nil
		else
			p.collapsed = not p.collapsed
		end
		FP:Update()
	end)
	header:SetScript("OnDragStart", function()
		panel:StartMoving()
	end)
	header:SetScript("OnDragStop", function(self)
		panel:StopMovingOrSizing()
		panel:SetUserPlaced(false)
		savePanelPosition()
		-- the mouse-up after a drag must not also collapse the panel
		self.justDragged = true
		C_Timer.After(0, function()
			self.justDragged = nil
		end)
	end)
	header:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(ns.TITLE)
		GameTooltip:AddLine(L["Click: collapse / expand"], 1, 1, 1)
		GameTooltip:AddLine(L["Drag: move the panel"], 1, 1, 1)
		GameTooltip:AddLine(L["Right-click: back to the corner"], 1, 1, 1)
		GameTooltip:Show()
	end)
	header:SetScript("OnLeave", GameTooltip_Hide)

	body = CreateFrame("Frame", nil, panel)
	body:SetPoint("TOPLEFT", 0, -HEADER_H)
	body:SetPoint("BOTTOMRIGHT", 0, 0)

	local on = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
	on:SetSize((WIDTH - 20) / 2, 20)
	on:SetPoint("TOPLEFT", 8, -1)
	on:SetText(L["Check All"])
	on:SetScript("OnClick", function()
		setAll(true)
	end)
	local off = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
	off:SetSize((WIDTH - 20) / 2, 20)
	off:SetPoint("TOPRIGHT", -8, -1)
	off:SetText(L["Uncheck All"])
	off:SetScript("OnClick", function()
		setAll(false)
	end)

	scroll = CreateFrame("ScrollFrame", nil, body)
	scroll:SetPoint("TOPLEFT", 8, -BUTTONS_H)
	scroll:SetPoint("RIGHT", -8, 0)
	content = CreateFrame("Frame", nil, scroll)
	content:SetWidth(WIDTH - 16)
	scroll:SetScrollChild(content)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
		local v = self:GetVerticalScroll() - delta * ROW_H * 2
		self:SetVerticalScroll(math.max(0, math.min(maxScroll, v)))
	end)

	self:Update()
end
