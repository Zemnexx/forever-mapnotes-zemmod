-- ForeverMapNotes - Routes.lua
-- Gathering / farming route: a closed loop through every visible spot of the
-- chosen categories (ore, herbs, fishing pools, chests) in a zone, drawn as a
-- line on the world map and the minimap. It follows the filters: hide a type
-- or turn on "Only nodes I can gather" and the route skips those spots.
--
-- The loop is built with nearest neighbour and then shortened with 2-opt,
-- in yards, and cached per zone until the filters or the data change.

local _, ns = ...
local L = ns.L
local R = {}
ns.Routes = R

R.COLORS = {
	{ key = "yellow", label = "Yellow", rgb = { 1, 0.85, 0.1 } },
	{ key = "cyan", label = "Cyan", rgb = { 0.2, 0.9, 1 } },
	{ key = "green", label = "Green", rgb = { 0.3, 1, 0.3 } },
	{ key = "red", label = "Red", rgb = { 1, 0.25, 0.25 } },
	{ key = "purple", label = "Purple", rgb = { 0.8, 0.4, 1 } },
	{ key = "white", label = "White", rgb = { 1, 1, 1 } },
}
R.CATS = { "ore", "herb", "fish", "treasure" }

local TWO_OPT_BUDGET = 600000 -- inner steps, keeps big zones from freezing the game
local routes = {} -- [mapID] = { points = {{x, y}, ...}, yards = n, open = bool } or false

-- Farm mode: the route is an open path that starts where you are and skips
-- the spots you just gathered or found empty (Live.lua), plus the spots you
-- walked past (VISIT_YARDS) for a while.
local VISIT_YARDS = 20
local VISIT_TIME = 300
local REBUILD_GAP = 60 -- seconds between full rebuilds of a farm route
local visited = {} -- [pin key] = time it counts again

local function db()
	return ns.Core.db.route
end

local function color()
	local key = db().color
	for _, c in ipairs(R.COLORS) do
		if c.key == key then
			return c.rgb
		end
	end
	return R.COLORS[1].rgb
end

function R:Invalidate()
	wipe(routes)
end

---------------------------------------------------------------- route building
local function build(mapID)
	local cats = db().cats
	local size = ns.MapSizeYards(mapID)
	local sx, sy = size and size[1] or 1000, size and size[2] or 1000
	local now = GetTime()
	-- farm mode only works in the zone you are in
	local playerMap, px, py = ns.Core:PlayerPosition()
	local open = db().farm and playerMap == mapID and px ~= nil
	local pts, expires = {}, math.huge
	if open then
		pts[1] = { px, py, px * sx, py * sy, player = true }
	end
	for _, pin in ipairs(ns.Core:GetPins(mapID)) do
		if cats[pin.cat] then
			local skipUntil
			if open then
				local key = ns.Live:Key(pin)
				skipUntil = ns.Live:DownUntil(pin)
				if visited[key] and visited[key] > now then
					skipUntil = math.max(skipUntil or 0, visited[key])
				end
			end
			if skipUntil then
				expires = math.min(expires, skipUntil)
			else
				pts[#pts + 1] = { pin.x, pin.y, pin.x * sx, pin.y * sy, key = ns.Live:Key(pin) }
			end
		end
	end
	if expires < now + REBUILD_GAP then
		expires = now + REBUILD_GAP
	end
	local n = #pts
	if n < 2 then
		return open and { points = pts, yards = 0, open = true, version = ns.Live.version, expires = expires } or false
	end
	local function dist(a, b)
		local dx, dy = a[3] - b[3], a[4] - b[4]
		return math.sqrt(dx * dx + dy * dy)
	end

	-- nearest neighbour, from you (farm mode) or from the westernmost spot
	local start = 1
	if not open then
		for i = 2, n do
			if pts[i][1] < pts[start][1] then
				start = i
			end
		end
	end
	local used, tour = { [start] = true }, { pts[start] }
	local cur = pts[start]
	for _ = 2, n do
		local best, bestD
		local cx, cy = cur[3], cur[4]
		for i = 1, n do
			if not used[i] then
				local p = pts[i]
				local dx, dy = p[3] - cx, p[4] - cy
				local d = dx * dx + dy * dy -- squared: no sqrt in the hot loop
				if not bestD or d < bestD then
					best, bestD = i, d
				end
			end
		end
		used[best] = true
		cur = pts[best]
		tour[#tour + 1] = cur
	end

	-- 2-opt: reverse a stretch when that makes two crossing legs shorter.
	-- An open path (farm mode) keeps you -> nearest spot as its first leg
	-- and has no leg back to the start.
	local budget = TWO_OPT_BUDGET
	local improved = true
	while improved and budget > 0 do
		improved = false
		for i = open and 2 or 1, n - 2 do
			local a, b = tour[i], tour[i + 1]
			local dab = dist(a, b)
			for j = i + 2, n do
				local c, d = tour[j], tour[j % n + 1]
				if open and j == n then
					d = nil
				end
				if d ~= a then
					local delta = dist(a, c) - dab
					if d then
						delta = delta + dist(b, d) - dist(c, d)
					end
					if delta < -0.01 then
						local lo, hi = i + 1, j
						while lo < hi do
							tour[lo], tour[hi] = tour[hi], tour[lo]
							lo, hi = lo + 1, hi - 1
						end
						improved = true
						b = tour[i + 1]
						dab = dist(a, b)
					end
				end
			end
			budget = budget - (n - i)
			if budget <= 0 then
				break
			end
		end
	end

	local yards = 0
	for i = 1, open and n - 1 or n do
		yards = yards + dist(tour[i], tour[i % n + 1])
	end
	return { points = tour, yards = yards, open = open, version = ns.Live.version, expires = expires }
end

-- Keeps a farm route current. Gathered / empty / reached spots just leave the
-- path (cheap); the whole path is rebuilt only when skipped spots come back,
-- at most once a minute (REBUILD_GAP), since a big zone takes a moment to rebuild.

local function farmUpdate(r, mapID)
	local now = GetTime()
	if now >= r.expires then
		return true -- rebuild
	end
	local pts = r.points
	if r.version ~= ns.Live.version then
		for i = #pts, 2, -1 do
			local untilT = ns.Live:DownUntilKey(pts[i].key)
			if untilT then
				table.remove(pts, i)
				r.expires = math.min(r.expires, math.max(untilT, now + REBUILD_GAP))
			end
		end
		r.version = ns.Live.version
	end
	local nextStop = pts[2]
	if nextStop then
		local playerMap, px, py = ns.Core:PlayerPosition()
		local size = playerMap == mapID and px and ns.MapSizeYards(mapID)
		if size then
			local dx, dy = (nextStop[1] - px) * size[1], (nextStop[2] - py) * size[2]
			if dx * dx + dy * dy < VISIT_YARDS * VISIT_YARDS then
				visited[nextStop.key] = now + VISIT_TIME
				table.remove(pts, 2)
				r.expires = math.min(r.expires, now + VISIT_TIME)
			end
			pts[1] = { px, py, px * size[1], py * size[2], player = true }
		end
	end
	return false
end

-- Returns the route of a zone, or nil when it is off or has < 2 stops.
function R:Get(mapID)
	if not mapID or not ns.Core.db or not db().on then
		return nil
	end
	local r = routes[mapID]
	if r == nil or (r and r.open and farmUpdate(r, mapID)) then
		r = build(mapID)
		routes[mapID] = r
	end
	if r and #r.points < 2 then
		return nil
	end
	return r or nil
end

---------------------------------------------------------------- world map
local wmFrame
local wmLines, wmUsed = {}, 0

function R:ClearWorldMap()
	for i = 1, wmUsed do
		wmLines[i]:Hide()
	end
	wmUsed = 0
end

function R:DrawWorldMap(map, mapID)
	self:ClearWorldMap()
	local route = db().worldmap and self:Get(mapID)
	if not route then
		return
	end
	local canvas = map:GetCanvas()
	if not wmFrame then
		wmFrame = CreateFrame("Frame", nil, canvas)
		wmFrame:SetAllPoints(canvas)
	end
	-- just above the map art, under the pins
	wmFrame:SetFrameLevel(canvas:GetFrameLevel() + 1)
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	local c = color()
	local thick = math.max(1.5, w / 450)
	local pts = route.points
	local playerMap, px, py = ns.Core:PlayerPosition()
	for i = 1, route.open and #pts - 1 or #pts do
		local a, b = pts[i], pts[i % #pts + 1]
		if route.open and i == 1 and playerMap == mapID and px then
			a = { px, py } -- farm mode: the first leg starts where you are now
		end
		wmUsed = wmUsed + 1
		local line = wmLines[wmUsed]
		if not line then
			line = wmFrame:CreateLine(nil, "ARTWORK")
			wmLines[wmUsed] = line
		end
		line:SetColorTexture(c[1], c[2], c[3], 0.85)
		line:SetThickness(thick)
		line:SetStartPoint("TOPLEFT", wmFrame, a[1] * w, -a[2] * h)
		line:SetEndPoint("TOPLEFT", wmFrame, b[1] * w, -b[2] * h)
		line:Show()
	end
end

-- Redraw after a filter/option change while the map is open.
function R:Refresh()
	if ns.WorldMap then
		ns.WorldMap:Refresh()
	end
	if ns.MinimapPins then
		ns.MinimapPins:Refresh()
	end
end

---------------------------------------------------------------- minimap
local mmFrame
local mmLines, mmUsed = {}, 0

function R:ClearMinimap()
	for i = 1, mmUsed do
		mmLines[i]:Hide()
	end
	mmUsed = 0
end

-- Clips the segment p1->p2 (minimap yards, centered on you) to the visible
-- area. Returns the clipped ends or nil when nothing is visible.
local function clip(x1, y1, x2, y2, lim, square)
	local dx, dy = x2 - x1, y2 - y1
	local t0, t1 = 0, 1
	if square then
		-- Liang-Barsky against the square [-lim, lim]
		local p = { -dx, dx, -dy, dy }
		local q = { x1 + lim, lim - x1, y1 + lim, lim - y1 }
		for k = 1, 4 do
			if p[k] == 0 then
				if q[k] < 0 then
					return nil
				end
			else
				local t = q[k] / p[k]
				if p[k] < 0 then
					t0 = math.max(t0, t)
				else
					t1 = math.min(t1, t)
				end
			end
		end
	else
		-- circle of radius lim: solve |p1 + t*d| = lim
		local a = dx * dx + dy * dy
		if a == 0 then
			return nil
		end
		local b = 2 * (x1 * dx + y1 * dy)
		local c = x1 * x1 + y1 * y1 - lim * lim
		local disc = b * b - 4 * a * c
		if disc <= 0 then
			return nil
		end
		local s = math.sqrt(disc)
		t0 = math.max(t0, (-b - s) / (2 * a))
		t1 = math.min(t1, (-b + s) / (2 * a))
	end
	if t0 >= t1 then
		return nil
	end
	return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

-- view = { mapID, px, py, w, h (zone yards), radius, scale, rotate, cosF, sinF, square, mw, mh }
function R:DrawMinimap(v)
	self:ClearMinimap()
	local route = db().minimap and self:Get(v.mapID)
	if not route then
		return
	end
	if not mmFrame then
		mmFrame = CreateFrame("Frame", nil, Minimap)
		mmFrame:SetAllPoints(Minimap)
	end
	mmFrame:SetFrameLevel(Minimap:GetFrameLevel() + 2) -- under the pins (+5)
	local c = color()
	local lim = v.square and v.radius or v.radius * math.sqrt(0.92)
	local aspect = v.mh / v.mw
	local function toView(p)
		local east = (p[1] - v.px) * v.w
		local north = -(p[2] - v.py) * v.h
		if v.rotate then
			east, north = east * v.cosF - north * v.sinF, east * v.sinF + north * v.cosF
		end
		return east, north
	end
	local pts = route.points
	-- a loop starts with its closing leg; a farm path starts from you (the minimap center)
	local prevE, prevN, first = 0, 0, 2
	if not route.open then
		prevE, prevN = toView(pts[#pts])
		first = 1
	end
	for i = first, #pts do
		local e, n = toView(pts[i])
		-- cheap reject: both ends far on the same side
		if not ((prevE > lim and e > lim) or (prevE < -lim and e < -lim) or (prevN > lim and n > lim) or (prevN < -lim and n < -lim)) then
			local x1, y1, x2, y2 = clip(prevE, prevN, e, n, lim, v.square)
			if x1 then
				mmUsed = mmUsed + 1
				local line = mmLines[mmUsed]
				if not line then
					line = mmFrame:CreateLine(nil, "ARTWORK")
					mmLines[mmUsed] = line
				end
				line:SetColorTexture(c[1], c[2], c[3], 0.9)
				line:SetThickness(2)
				line:SetStartPoint("CENTER", Minimap, x1 * v.scale, y1 * v.scale * aspect)
				line:SetEndPoint("CENTER", Minimap, x2 * v.scale, y2 * v.scale * aspect)
				line:Show()
			end
		end
		prevE, prevN = e, n
	end
end

function R:Init()
	-- nothing to set up yet: frames are created on the first draw
end

-- Text for the menus: "Route: N stops, M yards" for the zone you are in.
function R:Summary()
	local mapID = ns.Core:PlayerPosition()
	local route = self:Get(mapID)
	if route and route.open then
		local _, px, py = ns.Core:PlayerPosition()
		local size = ns.MapSizeYards(mapID)
		local nextStop = route.points[2]
		local yards = 0
		if size and px then
			local dx, dy = (nextStop[1] - px) * size[1], (nextStop[2] - py) * size[2]
			yards = math.sqrt(dx * dx + dy * dy)
		end
		return string.format(L["Farm: %d stops left, next in %d yards"], #route.points - 1, math.floor(yards + 0.5))
	elseif route then
		return string.format(L["Route: %d stops, %d yards"], #route.points, math.floor(route.yards + 0.5))
	end
end
