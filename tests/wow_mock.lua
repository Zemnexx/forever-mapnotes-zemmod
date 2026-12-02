-- Minimal WoW Forever client mock for loading ForeverMapNotes under plain Lua 5.1.
-- Only what the addon touches; unknown frame methods are no-ops.
-- (The node alert's simulated minimap dots and pretend mouse are in
-- archive/node-alert-zm4/tests/wow_mock.lua.)
MOCK = {
    time = 1000, locale = "enUS",
    player = {map = 1432, x = 0.5, y = 0.5, facing = 0, level = 15},
    -- world map (MOCK.AddWorldMap): the map it shows (nil = the player's), the
    -- cursor on its canvas, the child map under the cursor ({mapID =, name =}),
    -- a pin's label while the cursor is on a pin, and C_Map.GetMapLevels data
    -- ([uiMapID] = {min, max}; WoW Forever has none)
    worldMap = nil, cursor = {focus = false, x = 0.5, y = 0.5}, hover = nil, pinLabel = nil, mapLevels = {},
    mapSizes = {[1432] = {2758.33, 1839.58}},
    -- real zone rectangles of the Forever client (UiMapAssignment): continent, world minX, minY, maxX, maxY
    mapRects = {
        [1453] = {0, -9154.1699, -14.5840, -7995.8301, 1722.9200}, -- Stormwind City
        [1429] = {0, -10254.1660, -1935.4166, -7939.5830, 1535.4166}, -- Elwynn Forest
        [1432] = {0, -6327.0830, -4752.0830, -4487.5000, -1993.7499}, -- Loch Modan
        [1426] = {0, -7160.4165, -3122.9165, -3877.0833, 1802.0833}, -- Dun Morogh
        [1455] = {0, -5096.8457, -1504.2164, -4569.2412, -713.5914}, -- Ironforge
        [1437] = {0, -4904.1665, -4525.0000, -2147.9165, -389.5833}, -- Wetlands
        [1458] = {0, 1237.8412, -86.1824, 1877.9453, 873.1926}, -- Undercity
        [1420] = {0, 824.9999, -1485.4166, 3837.4998, 3033.3333}, -- Tirisfal Glades
        [1411] = {1, -1716.6666, -7249.9995, 1808.3333, -1962.4999}, -- Durotar
        [1454] = {1, 1338.4606, -5083.2056, 2273.8772, -3680.6011}, -- Orgrimmar
    },
    mapNames = {[1453] = "Stormwind City", [1429] = "Elwynn Forest", [1432] = "Loch Modan", [1426] = "Dun Morogh",
        [1455] = "Ironforge", [1437] = "Wetlands", [1458] = "Undercity", [1420] = "Tirisfal Glades",
        [1411] = "Durotar", [1454] = "Orgrimmar"},
    tooltip = {}, -- lines of GameTooltip
    rotate = false, radius = 233.33, square = false,
    minimap = {left = 1700, bottom = 800, width = 200, height = 200, scale = 1, visible = true},
    version = "?",
    itemNames = {}, -- [itemID] = name (C_Item.GetItemNameByID)
    professions = nil, -- {{skillLine, rank}, ...} (GetProfessions)
    chat = {}, frames = {}, timers = {},
    errors = {},
}
local M = MOCK

-- Frames ------------------------------------------------------------------------
local Frame = {}
-- Unknown methods (capitalised names) are no-ops; unknown fields are nil, as on a real frame.
local FrameMeta = {__index = function(self, key)
    local method = Frame[key]
    if method ~= nil then return method end
    if type(key) == "string" and key:match("^%u") then return function() end end
    return nil
end}

function CreateFrame(kind, name, parent, template)
    local f = setmetatable({_kind = kind, _name = name, _scripts = {}, _shown = true,
        _events = {}, _parent = parent, _template = template, _w = 0, _h = 0}, FrameMeta)
    if name then _G[name] = f end
    M.frames[#M.frames + 1] = f
    return f
end
function Frame:SetScript(n, fn) self._scripts[n] = fn end
function Frame:GetScript(n) return self._scripts[n] end
function Frame:HookScript(n, fn) self._scripts[n] = fn end
function Frame:Show() self._shown = true end
function Frame:Hide() self._shown = false end
function Frame:IsShown() return self._shown end
function Frame:IsVisible() return self._shown end
function Frame:RegisterEvent(e) self._events[e] = true end
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:GetName() return self._name end
function Frame:GetParent() return self._parent end
function Frame:GetFrameLevel() return 1 end
function Frame:GetFrameStrata() return "MEDIUM" end
function Frame:GetEffectiveScale() return 1 end
function Frame:SetSize(w, h) self._w, self._h = w, h end
function Frame:SetWidth(w) self._w = w end
function Frame:SetHeight(h) self._h = h end
function Frame:GetWidth() return self._w end
function Frame:GetHeight() return self._h end
function Frame:SetText(t) self._text = t end
function Frame:GetText() return self._text end
function Frame:SetTexture(t) self._texture = t end
function Frame:CreateTexture() return CreateFrame("Texture") end
function Frame:CreateMaskTexture() return CreateFrame("MaskTexture") end
function Frame:CreateFontString(_, _, template)
    local fs = CreateFrame("FontString")
    fs._template, fs._owner = template, self
    return fs
end
function Frame:SetPoint(point, relativeTo, relativePoint, x, y) self._point = {point, relativeTo, relativePoint, x, y} end
function Frame:SetTextColor(r, g, b) self._color = {r, g, b} end
function Frame:CreateLine() return CreateFrame("Line") end
function Frame:GetChildren() return end
function Frame:IsMouseOver() return false end
function Frame:GetVerticalScroll() return 0 end
function Frame:SetFontObject(font) self._font = font end
function Frame:SetAlpha(a) self._alpha = a end
function Frame:GetAlpha() return self._alpha or 1 end
-- rough text width: 6.5 px per character, color codes left out
function Frame:GetStringWidth()
    local text = (self._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #text * 6.5
end

function MOCK.Fire(event, ...)
    for _, f in ipairs(M.frames) do
        if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
    end
end
-- shown, and every parent too (as in the game, only those run OnUpdate)
local function visible(f)
    while f do
        if not f._shown then return false end
        f = f._parent
    end
    return true
end
-- One rendered frame: the OnUpdate script of every visible frame runs with dt.
function MOCK.Frame(dt)
    dt = dt or 1 / 60
    M.time = M.time + dt
    local frames = {}
    for i, f in ipairs(M.frames) do frames[i] = f end
    for _, f in ipairs(frames) do
        local fn = f._scripts.OnUpdate
        if fn and visible(f) then fn(f, dt) end
    end
end
function MOCK.Frames(n, dt)
    for _ = 1, n do MOCK.Frame(dt) end
end
function MOCK.RunTimers()
    local timers = M.timers
    M.timers = {}
    for _, t in ipairs(timers) do t() end
end

-- Minimap -----------------------------------------------------------------------
Minimap = CreateFrame("Frame", "Minimap")
local mm = M.minimap
function Minimap:GetLeft() return mm.visible and mm.left or nil end
function Minimap:GetBottom() return mm.visible and mm.bottom or nil end
function Minimap:GetWidth() return mm.width end
function Minimap:GetHeight() return mm.height end
function Minimap:GetEffectiveScale() return mm.scale end
function Minimap:IsVisible() return mm.visible end
function Minimap:IsShown() return mm.visible end
function Minimap:GetZoom() return 0 end
function GetCursorPosition() return 0, 0 end
C_Minimap = {}
function C_Minimap.GetViewRadius() return M.radius end
function GetMinimapShape() return M.square and "SQUARE" or "ROUND" end

-- Map ----------------------------------------------------------------------------
local function vec(x, y)
    return {x = x, y = y, GetXY = function(self) return self.x, self.y end}
end
function CreateVector2D(x, y) return vec(x, y) end
C_Map = {}
function C_Map.GetBestMapForUnit() return M.player.map end
function C_Map.GetPlayerMapPosition(mapID)
    if mapID ~= M.player.map or M.player.x == nil then return nil end
    return vec(M.player.x, M.player.y)
end
-- world x grows north, y grows west (as in the client), so zone size = (|dy|, |dx|)
function C_Map.GetWorldPosFromMapPos(mapID, pos)
    local r = M.mapRects[mapID]
    if r then
        return r[1], vec(r[4] - pos.y * (r[4] - r[2]), r[5] - pos.x * (r[5] - r[3]))
    end
    local s = M.mapSizes[mapID]
    if not s then return nil end
    return 0, vec(-pos.y * s[2], -pos.x * s[1])
end
function C_Map.GetMapInfo(mapID) return {name = M.mapNames[mapID] or ("Map " .. mapID), mapType = 3} end
function C_Map.GetMapInfoAtPosition() return M.hover end
function C_Map.GetMapLevels(mapID)
    local l = M.mapLevels[mapID]
    if l then return l[1], l[2], 0, 0 end
end
function GetPlayerFacing() return M.player.facing end
C_AddOns = {GetAddOnMetadata = function(_, field) if field == "Version" then return M.version end end}
function GetCVar(name)
    if name == "rotateMinimap" then return M.rotate and "1" or "0" end
    return "0"
end
function IsIndoors() return false end

-- Player, items, misc ---------------------------------------------------------------
function GetTime() return M.time end
function time() return math.floor(M.time) end
function UnitIsDead() return false end
function UnitExists() return false end
function UnitGUID() return nil end
function UnitClass() return "Paladin", "PALADIN", 2 end
function UnitLevel(unit) return unit == "player" and M.player.level or 0 end
-- quest difficulty colors (Constants.lua, DifficultyUtil.lua of the Forever client)
QuestDifficultyColors = {
    impossible = {r = 1.00, g = 0.10, b = 0.10}, verydifficult = {r = 1.00, g = 0.50, b = 0.25},
    difficult = {r = 1.00, g = 0.82, b = 0.00}, standard = {r = 0.25, g = 0.75, b = 0.25},
    trivial = {r = 0.50, g = 0.50, b = 0.50},
}
function GetQuestDifficultyColor(level)
    local diff = level - M.player.level
    local c = QuestDifficultyColors
    if diff >= 5 then return c.impossible
    elseif diff >= 3 then return c.verydifficult
    elseif diff >= -4 then return c.difficult
    elseif -diff <= 8 then return c.standard -- UnitQuestTrivialLevelRange: 8 here
    end
    return c.trivial
end
function UnitFactionGroup() return "Alliance" end
function GetRealmName() return "Realm" end
function GetLocale() return M.locale end
function IsInInstance() return false end
function IsShiftKeyDown() return false end
function GetProfessions()
    if not M.professions then return end
    local idx = {}
    for i in ipairs(M.professions) do idx[i] = i end
    return unpack(idx)
end
function GetProfessionInfo(i)
    local p = M.professions[i]
    return "Prof", 0, p[2], 300, 0, 0, p[1]
end
C_Item = {}
function C_Item.GetItemNameByID(id) return M.itemNames[id] end
function C_Item.RequestLoadItemDataByID() end
function C_Item.GetItemIconByID() return 134400 end
function C_Item.GetItemInfoInstant() return nil end
function C_Item.GetItemCount() return 0 end
C_QuestLog = {IsQuestFlaggedCompleted = function() return false end}
C_Timer = {After = function(_, fn) M.timers[#M.timers + 1] = fn end}
function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    M.chat[#M.chat + 1] = table.concat(parts, " ")
end
function geterrorhandler() return function(err) M.errors[#M.errors + 1] = tostring(err) end end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
function CreateFromMixins(...)
    local t = {}
    for i = 1, select("#", ...) do for k, v in pairs((select(i, ...)) or {}) do t[k] = v end end
    return t
end
MapCanvasPinMixin, MapCanvasDataProviderMixin = {}, {}
AreaLabelDataProviderMixin = {OnSetAreaLabel = function() end}
-- A closed world map, so WorldMap.lua and FilterPanel.lua set up at login.
function MOCK.AddWorldMap()
    WorldMapFrame = CreateFrame("Frame", "WorldMapFrame")
    WorldMapFrame._shown = false
    local canvas = CreateFrame("Frame", nil, WorldMapFrame)
    canvas._w, canvas._h = 1000, 700
    function WorldMapFrame:GetCanvasContainer() return canvas end
    function WorldMapFrame:AddDataProvider() end
    function WorldMapFrame:GetMapID() return M.worldMap or M.player.map end
    function WorldMapFrame:IsCanvasMouseFocus() return M.cursor.focus end
    function WorldMapFrame:GetNormalizedCursorPosition() return M.cursor.x, M.cursor.y end
    -- The game's area label (AreaLabelDataProvider.lua): the name of the child
    -- map under the cursor, with " (min-max)" when the client has its levels,
    -- or a pin's label while the cursor is on a pin.
    local label = CreateFrame("Frame", nil, canvas)
    label.Name = label:CreateFontString(nil, "OVERLAY", "WorldMapTextFont")
    label.Name._name = "AreaLabelName"
    label:SetScript("OnUpdate", function(self)
        local name = M.pinLabel
        if WorldMapFrame:IsCanvasMouseFocus() then
            name = nil
            local mapID = WorldMapFrame:GetMapID()
            local info = C_Map.GetMapInfoAtPosition(mapID, WorldMapFrame:GetNormalizedCursorPosition())
            if info and info.mapID ~= mapID then
                name = info.name
                local lo, hi = C_Map.GetMapLevels(info.mapID)
                if name and lo and hi and lo > 0 and hi > 0 then
                    name = name .. "|cffffd100 (" .. lo .. "-" .. hi .. ")|r"
                end
            end
        end
        self.Name:SetText(name or "")
    end)
    local provider = CreateFromMixins(MapCanvasDataProviderMixin, AreaLabelDataProviderMixin)
    provider.Label = label
    WorldMapFrame.dataProviders = {[CreateFromMixins(MapCanvasDataProviderMixin)] = true, [provider] = true}
end
UIParent = CreateFrame("Frame", "UIParent")
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
function GameTooltip:SetOwner(owner) self._owner = owner; M.tooltip = {} end
function GameTooltip:GetOwner() return self._owner end
function GameTooltip:ClearLines() M.tooltip = {} end
function GameTooltip:AddLine(text) M.tooltip[#M.tooltip + 1] = tostring(text) end
function GameTooltip:AddDoubleLine(left, right) M.tooltip[#M.tooltip + 1] = tostring(left) .. " | " .. tostring(right) end
SlashCmdList = {}
bit = {band = function() return 0 end, lshift = function() return 0 end}

-- Menu (MenuUtil): records the menu tree so tests can open and click it.
local Desc = {}
Desc.__index = Desc
local function desc(kind, text, a, b)
    return setmetatable({kind = kind, text = text, a = a, b = b, children = {}}, Desc)
end
function Desc:add(d) self.children[#self.children + 1] = d return d end
function Desc:CreateTitle(text) return self:add(desc("title", text)) end
function Desc:CreateDivider() return self:add(desc("divider")) end
function Desc:CreateButton(text, cb) return self:add(desc("button", text, cb)) end
function Desc:CreateCheckbox(text, get, set) return self:add(desc("checkbox", text, get, set)) end
function Desc:CreateRadio(text, get, set) return self:add(desc("radio", text, get, set)) end
function Desc:AddInitializer() end
function Desc:SetTooltip(fn) self.tooltip = fn end
MenuResponse = {Refresh = 1, Close = 2}
MenuUtil = {CreateContextMenu = function(_, fn)
    local root = desc("root")
    fn(nil, root)
    M.menu = root
end}
Menu = {ModifyMenu = function() end}
