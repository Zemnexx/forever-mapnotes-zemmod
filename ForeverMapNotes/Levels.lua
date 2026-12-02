-- ForeverMapNotes - Levels.lua (ZemMod)
-- Zone levels on the world map: hovering a zone on a continent map (or Zephras
-- Isle on the Azeroth map) adds its recommended levels after the name the game
-- shows at the top of the map, the way clients with level data do it:
-- "Westfall (10-20)". The color compares the range with your level, as the
-- game does: red/orange too high, yellow right for you, green/grey easy.
-- WoW Forever's maps have no level data (C_Map.GetMapLevels gives none), so
-- the ranges come from Data/ZoneLevels.lua.
--
-- Read-only: the levels are a text of our own placed after the game's area
-- label (AreaLabelDataProvider); nothing of Blizzard's is changed or hooked.
-- If the client ever gets its own levels, the label reads "Westfall (10-20)",
-- no longer matches the zone's name, and ours stays hidden.

local _, ns = ...
local Levels = {}
ns.Levels = Levels

local driver, label, text
local nextTry = 0
local shownMap, shownLevel -- what the text shows now (nil = hidden)

-- min, max, approx of a zone map, or nil
function Levels:Get(mapID)
	local r = ns.ZoneLevels[mapID]
	if r then
		return r[1], r[2], r.approx
	end
end

-- "(10-20)", "(60)", "(~40-50)" for an estimate
function Levels:Format(minL, maxL, approx)
	local range = minL == maxL and tostring(maxL) or (minL .. "-" .. maxL)
	return "(" .. (approx and "~" or "") .. range .. ")"
end

-- The game's colors for a zone's levels (AreaLabelDataProvider.lua): below the
-- range, by its bottom; above it, by its top minus 2 (so zones entirely below
-- you aren't yellow); inside it, yellow.
function Levels:Color(minL, maxL, level)
	local c
	if level and GetQuestDifficultyColor then
		if level < minL then
			c = GetQuestDifficultyColor(minL)
		elseif level > maxL then
			c = GetQuestDifficultyColor(maxL - 2)
		end
	end
	c = c or (QuestDifficultyColors and QuestDifficultyColors.difficult)
	if c then
		return c.r, c.g, c.b
	end
	return 1, 0.82, 0
end

-- The world map's area label: the frame of the map's AreaLabelDataProvider.
local function findLabel()
	local mixin = AreaLabelDataProviderMixin
	for provider in pairs(WorldMapFrame.dataProviders or {}) do
		local l = type(provider) == "table" and provider.Label
		if l and l.Name and l.Name.GetText and (not mixin or provider.OnSetAreaLabel == mixin.OnSetAreaLabel) then
			return l
		end
	end
end

-- Our text, after the label's name, in its font and scale (a child of the label).
local function attach()
	if GetTime() < nextTry then
		return false
	end
	nextTry = GetTime() + 1
	label = findLabel()
	if not label then
		return false
	end
	local holder = CreateFrame("Frame", nil, label)
	holder:SetAllPoints(label)
	text = holder:CreateFontString(nil, "OVERLAY", "WorldMapTextFont")
	text:SetPoint("LEFT", label.Name, "RIGHT", 8, 0)
	text:Hide()
	return true
end

local function hide()
	if shownMap then
		text:Hide()
		shownMap, shownLevel = nil, nil
	end
end

local function isSecret(v)
	return issecretvalue and issecretvalue(v)
end

local function playerLevel()
	local level = UnitLevel("player")
	if isSecret(level) then
		return nil
	end
	return level
end

local function update()
	if not text and not attach() then
		return
	end
	local db = ns.Core.db
	local map = WorldMapFrame
	if not (db and db.zoneLevels) or not map:IsCanvasMouseFocus() then
		return hide()
	end
	-- the zone under the cursor, as the game's label finds it. The label shows its
	-- name only on a parent map (on the zone's own map it shows subzone names).
	local mapID = map:GetMapID()
	local x, y = map:GetNormalizedCursorPosition()
	local info = mapID and x and y and C_Map.GetMapInfoAtPosition(mapID, x, y)
	-- (a pin's label could be a secret value, which can't be compared)
	local shownName = label.Name:GetText()
	if not info or not info.name or isSecret(shownName) or isSecret(info.name) or info.name ~= shownName then
		return hide()
	end
	local minL, maxL, approx = Levels:Get(info.mapID)
	if not minL then
		return hide()
	end
	local level = playerLevel()
	if shownMap ~= info.mapID or shownLevel ~= level then
		shownMap, shownLevel = info.mapID, level
		text:SetText(Levels:Format(minL, maxL, approx))
		text:SetTextColor(Levels:Color(minL, maxL, level))
		text:Show()
	end
end

-- Runs only while the world map is open (a child of its canvas).
function Levels:Init()
	if driver or not WorldMapFrame or not WorldMapFrame.GetCanvasContainer then
		return
	end
	driver = CreateFrame("Frame", nil, WorldMapFrame:GetCanvasContainer())
	driver:SetScript("OnUpdate", update)
	driver:SetScript("OnHide", hide)
end
