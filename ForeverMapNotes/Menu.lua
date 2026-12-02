-- ForeverMapNotes - Menu.lua
-- Filter menu in the style of the minimap tracking menu: one checkbox per
-- benefit, with its icon on the right. It is added to the minimap tracking
-- menu and also opens from the minimap button, the addon compartment and /fmn.

local _, ns = ...
local L = ns.L
local M = {}
ns.Menu = M

local function refresh()
	ns.Core:Refresh()
	return MenuResponse and MenuResponse.Refresh
end

local function addIcon(desc, icon, hasSubmenu)
	if not icon then
		return
	end
	desc:AddInitializer(function(button)
		if not button.AttachTexture then
			return
		end
		local tex = button:AttachTexture()
		tex:SetSize(16, 16)
		tex:SetPoint("RIGHT", hasSubmenu and -14 or 0, 0)
		tex:SetTexture(icon)
	end)
end

local function checkbox(parent, text, get, set)
	return parent:CreateCheckbox(text, get, function()
		set()
		return refresh()
	end)
end

local function option(parent, text, key)
	local db = ns.Core.db
	return checkbox(parent, text, function()
		return db[key]
	end, function()
		db[key] = not db[key]
	end)
end

local function addTypeSubmenu(parent, cat)
	local core = ns.Core
	parent:CreateButton(L["Select all types"], function()
		for _, key in ipairs(ns.TypeOrder[cat]) do
			core:SetTypeShown(key, true)
		end
		return refresh()
	end)
	parent:CreateButton(L["Clear all types"], function()
		for _, key in ipairs(ns.TypeOrder[cat]) do
			core:SetTypeShown(key, false)
		end
		return refresh()
	end)
	parent:CreateDivider()
	for _, key in ipairs(ns.TypeOrder[cat]) do
		local t = ns.NodeTypes[key]
		local text = core:NodeName(key) .. (t.skill and ("  |cff888888" .. t.skill .. "|r") or "")
		if t.skills then -- crafting stations: who uses it
			text = text .. "  |cff888888" .. ns.Stations:ProfessionList(key) .. "|r"
		end
		local cb = checkbox(parent, text, function()
			return core:TypeShown(key)
		end, function()
			core:SetTypeShown(key, not core:TypeShown(key))
		end)
		addIcon(cb, core:NodeIcon(key))
	end
end

-- Crafting stations: the types, "Only for my professions" and a waypoint to the nearest of each.
local function addStationSubmenu(parent)
	addTypeSubmenu(parent, "craft")
	parent:CreateDivider()
	option(parent, L["Only for my professions"], "craftMine")
	local near = parent:CreateButton(L["Waypoint to the nearest"])
	for _, key in ipairs(ns.Stations:Types()) do
		local b = near:CreateButton(ns.Core:NodeName(key), function()
			ns.Stations:GoToNearest(key)
			return MenuResponse and MenuResponse.Close
		end)
		addIcon(b, ns.Core:NodeIcon(key))
	end
end

-- "Gathering route" submenu (Routes.lua)
function M:PopulateRoute(root)
	local route = ns.Core.db.route
	local function toggle(get, set)
		return function()
			return get()
		end, function()
			set()
			ns.Routes:Invalidate()
			return refresh()
		end
	end
	local sub = root:CreateCheckbox(L["Gathering route"], toggle(function()
		return route.on
	end, function()
		route.on = not route.on
	end))
	addIcon(sub, "Interface\\Icons\\INV_Misc_Map_01", true)
	local summary = ns.Routes:Summary()
	if summary then
		sub:CreateTitle(summary)
	end
	local farm = sub:CreateCheckbox(L["Farm mode"], toggle(function()
		return route.farm
	end, function()
		route.farm = not route.farm
		if route.farm then
			route.on = true
		end
	end))
	if farm.SetTooltip then
		farm:SetTooltip(function(tooltip)
			tooltip:SetText(L["Farm mode"])
			tooltip:AddLine(L["Starts where you are and skips the spots you just gathered or found empty"], 1, 1, 1, true)
		end)
	end
	sub:CreateTitle(L["Route through"])
	for _, cat in ipairs(ns.Routes.CATS) do
		for _, c in ipairs(ns.Categories) do
			if c.key == cat then
				local cb = sub:CreateCheckbox(L[c.label], toggle(function()
					return route.cats[cat]
				end, function()
					route.cats[cat] = not route.cats[cat]
				end))
				addIcon(cb, ns.Core:CategoryIcon(cat))
			end
		end
	end
	sub:CreateDivider()
	sub:CreateCheckbox(L["Route on World Map"], toggle(function()
		return route.worldmap
	end, function()
		route.worldmap = not route.worldmap
	end))
	sub:CreateCheckbox(L["Route on Minimap"], toggle(function()
		return route.minimap
	end, function()
		route.minimap = not route.minimap
	end))
	local colors = sub:CreateButton(L["Route color"])
	for _, c in ipairs(ns.Routes.COLORS) do
		local rgb = string.format("|cff%02x%02x%02x", c.rgb[1] * 255, c.rgb[2] * 255, c.rgb[3] * 255)
		colors:CreateRadio(rgb .. L[c.label] .. "|r", function()
			return route.color == c.key
		end, function()
			route.color = c.key
			ns.Routes:Invalidate()
			return refresh()
		end)
	end
end

function M:Populate(root)
	local db = ns.Core.db
	local allOn = true
	for _, c in ipairs(ns.Categories) do
		if not db.cats[c.key] then
			allOn = false
		end
	end
	root:CreateButton(allOn and L["Uncheck All"] or L["Check All"], function()
		for _, c in ipairs(ns.Categories) do
			db.cats[c.key] = not allOn
		end
		return refresh()
	end)

	for _, c in ipairs(ns.Categories) do
		local cb = checkbox(root, L[c.label], function()
			return db.cats[c.key]
		end, function()
			db.cats[c.key] = not db.cats[c.key]
		end)
		local hasSub = c.key == "ore" or c.key == "herb" or c.key == "fish" or c.key == "flight" or c.key == "transport" or c.key == "book" or c.key == "craft"
		addIcon(cb, ns.Core:CategoryIcon(c.key), hasSub)
		if c.key == "ore" or c.key == "herb" or c.key == "fish" then
			addTypeSubmenu(cb, c.key)
		elseif c.key == "craft" then
			addStationSubmenu(cb)
		elseif c.key == "flight" then
			option(cb, L["Show discovered flight paths"], "showKnownFlights")
			option(cb, L["Show both factions"], "bothFactions")
		elseif c.key == "transport" then
			cb:CreateTitle(L["Lines join the docks on the continent map"])
			option(cb, L["Show both factions"], "bothFactions")
		elseif c.key == "book" then
			local done, total = ns.Core:BookProgress()
			cb:CreateTitle(string.format(L["Library books turned in: %d/%d"], done, total))
			option(cb, L["Show turned-in books"], "showDoneBooks")
		end
	end

	M:PopulateRoute(root)

	root:CreateDivider()
	if ns.Hardcore then
		ns.Hardcore:PopulateMenu(root, checkbox)
	end
	local opt = root:CreateButton(L["Options"])
	option(opt, L["Show on World Map"], "worldmap")
	-- a zone's recommended levels when hovering it on a continent map (Levels.lua)
	local levels = option(opt, L["Zone levels on the World Map"], "zoneLevels")
	if levels.SetTooltip then
		levels:SetTooltip(function(tooltip)
			tooltip:SetText(L["Zone levels on the World Map"])
			tooltip:AddLine(L["Hover a zone on a continent map to see its recommended levels."], 1, 1, 1, true)
			tooltip:AddLine(L["~ marks an estimate (no official range yet)."], 1, 1, 1, true)
		end)
	end
	option(opt, L["Show on Minimap"], "minimap")
	-- ore/herb/chest spawn points drawn so the game's tracking dot shows through (Minimap.lua)
	local spawns = opt:CreateButton(L["Spawn points on the minimap"])
	for _, s in ipairs({ { "rings", L["Rings: the game's node dot shows inside"] }, { "faded", L["Faded icons"] }, { "icons", L["Icons"] } }) do
		spawns:CreateRadio(s[2], function()
			return db.spawnStyle == s[1]
		end, function()
			db.spawnStyle = s[1]
			return refresh()
		end)
	end
	option(opt, L["Live status on minimap (green/red)"], "liveStatus")
	if ns.Live:SoftTargetAvailable() then
		checkbox(opt, L["Detect nodes when close (soft target)"], function()
			return ns.Live:SoftTargetEnabled()
		end, function()
			ns.Live:SetSoftTarget(not ns.Live:SoftTargetEnabled())
		end)
	end
	option(opt, L["Only nodes I can gather"], "onlyMySkill")
	option(opt, L["Learn new spots while playing"], "learn")
	option(opt, L["Chat message when learning"], "learnChat")

	local size = opt:CreateButton(L["Icon size"])
	for _, s in ipairs({ { 0.75, "Small" }, { 1, "Normal" }, { 1.25, "Large" }, { 1.5, "Huge" } }) do
		size:CreateRadio(L[s[2]], function()
			return db.iconScale == s[1]
		end, function()
			db.iconScale = s[1]
			return refresh()
		end)
	end

	local lang = opt:CreateButton(L["Language"])
	for _, s in ipairs({ { "auto", L["Auto (game client)"] }, { "en", "English" }, { "pt", "Português" }, { "es", "Español" } }) do
		lang:CreateRadio(s[2], function()
			return db.lang == s[1]
		end, function()
			ns.Core:SetLanguage(s[1])
			return MenuResponse and MenuResponse.Close
		end)
	end

	checkbox(opt, L["Hide minimap button"], function()
		return db.button.hide
	end, function()
		db.button.hide = not db.button.hide
		ns.MinimapButton:Update()
	end)
end

function M:Open(anchor)
	if not MenuUtil then
		return
	end
	MenuUtil.CreateContextMenu(anchor or UIParent, function(_, root)
		root:CreateTitle(ns.TITLE)
		M:Populate(root)
	end)
end

function M:Init()
	-- Add our section to the bottom of the minimap tracking menu.
	if Menu and Menu.ModifyMenu then
		Menu.ModifyMenu("MENU_MINIMAP_TRACKING", function(_, root)
			root:CreateDivider()
			root:CreateTitle(ns.TITLE)
			M:Populate(root)
		end)
	end
end
