-- Minimal WoW Forever client mock for loading ForeverMapNotes under plain Lua 5.1.
-- Only what the addon touches; unknown frame methods are no-ops.
--
-- The minimap is simulated: MOCK.dots are tracking dots in the world (zone
-- coordinates). The mock draws them on the minimap the way the client does
-- (relative to the player, rotated with the minimap) and answers the soft
-- cursor probes (Minimap:UpdateMouseoverAtPoint + C_TooltipInfo.GetMinimapMouseover).
MOCK = {
    time = 1000, inCombat = false, onTaxi = false, dead = false, locale = "enUS",
    player = {map = 1432, x = 0.5, y = 0.5, facing = 0},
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
    dotRadius = 15, -- minimap units: a dot answers the mouse over this circle (NodeSight's measure)
    dots = {}, -- {name = ..., map = ..., x = ..., y = ..., gray = bool}
    minimapDots = {}, -- dots fixed on the minimap (no position needed): {name = ..., ux = ..., uy = ...}
    cursor = nil, -- the real cursor, in screen coordinates {x, y} (nil = far from the minimap)
    -- What the real client may do: after a pretend-mouse probe the minimap keeps saying the
    -- mouse is over it. On by default, so the addon must not rely on Minimap:IsMouseOver().
    stickySoftHover = true, softWasOver = false,
    spellNames = {[2580] = "Find Minerals", [2383] = "Find Herbs", [2481] = "Find Treasure"},
    version = "?",
    tracking = { -- C_Minimap tracking list
        {name = "Find Minerals", spellID = 2580, active = true, type = "spell"},
        {name = "Find Herbs", spellID = 2383, active = false, type = "spell"},
        {name = "Track Flight Masters", spellID = nil, active = true, type = "townfolk"},
    },
    itemNames = {}, -- [itemID] = name (C_Item.GetItemNameByID)
    professions = nil, -- {{skillLine, rank}, ...} (GetProfessions)
    sounds = {}, chat = {}, frames = {}, timers = {},
    soft = false, softPoint = nil, softCalls = 0, probes = 0,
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
function Frame:CreateFontString() return CreateFrame("FontString") end
function Frame:CreateLine() return CreateFrame("Line") end
function Frame:GetChildren() return end
function Frame:IsMouseOver() return false end
function Frame:GetVerticalScroll() return 0 end
function Frame:SetFontObject(font) self._font = font end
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
-- One rendered frame: every OnUpdate script runs with dt.
function MOCK.Frame(dt)
    dt = dt or 1 / 60
    M.time = M.time + dt
    local frames = {}
    for i, f in ipairs(M.frames) do frames[i] = f end
    for _, f in ipairs(frames) do
        local fn = f._scripts.OnUpdate
        if fn then fn(f, dt) end
    end
    if M.soft then M.errors[#M.errors + 1] = "soft cursor left on after a frame" end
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
local function overMinimap(point)
    if not point then return false end
    local x, y = point[1] / mm.scale, point[2] / mm.scale
    return x >= mm.left and x <= mm.left + mm.width and y >= mm.bottom and y <= mm.bottom + mm.height
end
function Minimap:IsMouseOver() return overMinimap(M.cursor) or (M.stickySoftHover and M.softWasOver) end
function Minimap:GetZoom() return 0 end
function Minimap:SetUsingSoftCursor(on)
    M.soft = on and true or false
    M.softCalls = M.softCalls + 1
end
function Minimap:UpdateMouseoverAtPoint(x, y)
    if M.soft then
        M.softPoint = {x, y}
        if overMinimap(M.softPoint) then M.softWasOver = true end
    end
end
function GetCursorPosition()
    if M.cursor then return M.cursor[1], M.cursor[2] end
    return 0, 0
end
-- Screen point of a minimap offset (minimap units from its center).
function MOCK.ScreenPoint(ux, uy)
    return (mm.left + mm.width / 2 + ux) * mm.scale, (mm.bottom + mm.height / 2 + uy) * mm.scale
end

-- Where a world dot is drawn, in minimap units from the minimap center (nil = not shown).
function MOCK.DotOffset(d)
    local p = M.player
    if d.map ~= p.map then return nil end
    local size = M.mapSizes[d.map]
    local east, north = (d.x - p.x) * size[1], -(d.y - p.y) * size[2]
    if M.rotate then
        local c, s = math.cos(-p.facing), math.sin(-p.facing)
        east, north = east * c - north * s, east * s + north * c
    end
    local r = M.radius
    if M.square then
        if math.abs(east) > r or math.abs(north) > r then return nil end
    elseif east * east + north * north > r * r then
        return nil
    end
    local scale = (mm.width / 2) / r
    return east * scale, north * scale * (mm.height / mm.width)
end

local function namesUnder(px, py)
    local found = {}
    local ux = px / mm.scale - (mm.left + mm.width / 2)
    local uy = py / mm.scale - (mm.bottom + mm.height / 2)
    local r2 = M.dotRadius * M.dotRadius
    local function test(name, ox, oy, gray)
        if ox and (ux - ox) ^ 2 + (uy - oy) ^ 2 <= r2 then
            found[#found + 1] = gray and ("|cff808080" .. name .. "|r") or name
        end
    end
    for _, d in ipairs(M.dots) do
        local ox, oy = MOCK.DotOffset(d)
        test(d.name, ox, oy, d.gray)
    end
    for _, d in ipairs(M.minimapDots) do
        test(d.name, d.ux, d.uy, d.gray)
    end
    return found
end

C_TooltipInfo = {}
function C_TooltipInfo.GetMinimapMouseover()
    M.probes = M.probes + 1
    local point = M.soft and M.softPoint or M.cursor
    if not point then return nil end
    local found = namesUnder(point[1], point[2])
    if not found[1] then return nil end
    -- the client lists several dots in one line, one per row
    return {type = 21, lines = {{leftText = table.concat(found, "\n")}}}
end

C_Minimap = {}
function C_Minimap.GetViewRadius() return M.radius end
function C_Minimap.GetNumTrackingTypes() return #M.tracking end
function C_Minimap.GetTrackingInfo(i)
    local t = M.tracking[i]
    if not t then return nil end
    return {name = t.name, texture = 136025, active = t.active, type = t.type, subType = 0, spellID = t.spellID}
end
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
-- hideFacing: the game keeps your facing from addons (nil), the minimap still turns with it
function GetPlayerFacing() if M.hideFacing then return nil end return M.player.facing end
C_Spell = {GetSpellName = function(id) return M.spellNames[id] end}
function GetBuildInfo() return "1.60.1", "70862", "Nov 1 2026", 16001 end
C_AddOns = {GetAddOnMetadata = function(_, field) if field == "Version" then return M.version end end}
function GetScreenHeight() return 1080 end
-- Blizzard's minimap OnUpdate (Blizzard_Minimap/Mainline/Minimap.lua) while your mouse is on it.
function Minimap_OnUpdate() GameTooltip:SetOwner(UIParent) end
function hooksecurefunc(a, b, c)
    if type(a) == "table" then
        local orig = a[b]
        a[b] = function(...) local r = {orig(...)}; c(...); return unpack(r) end
    else
        local orig = _G[a]
        _G[a] = function(...) local r = {orig(...)}; b(...); return unpack(r) end
    end
end
tinsert = table.insert
UISpecialFrames = {}
function GetCVar(name)
    if name == "rotateMinimap" then return M.rotate and "1" or "0" end
    return "0"
end
function IsIndoors() return false end

-- Player, items, misc ---------------------------------------------------------------
function GetTime() return M.time end
function time() return math.floor(M.time) end
function InCombatLockdown() return M.inCombat end
function UnitOnTaxi() return M.onTaxi end
function UnitIsDeadOrGhost() return M.dead end
function UnitIsDead() return false end
function UnitExists() return false end
function UnitGUID() return nil end
function UnitClass() return "Paladin", "PALADIN", 2 end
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
SOUNDKIT = {MAP_PING = 3175, TELL_MESSAGE = 3081, IG_PLAYER_INVITE = 880, LOOT_WINDOW_COIN_SOUND = 120,
    READY_CHECK = 8960, RAID_WARNING = 8959}
function PlaySound(id, channel) M.sounds[#M.sounds + 1] = {id = id, channel = channel, t = M.time} end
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
-- A closed world map, so WorldMap.lua and FilterPanel.lua set up at login.
function MOCK.AddWorldMap()
    WorldMapFrame = CreateFrame("Frame", "WorldMapFrame")
    WorldMapFrame._shown = false
    local canvas = CreateFrame("Frame")
    canvas._w, canvas._h = 1000, 700
    function WorldMapFrame:GetCanvasContainer() return canvas end
    function WorldMapFrame:AddDataProvider() end
    function WorldMapFrame:GetMapID() return M.player.map end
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
