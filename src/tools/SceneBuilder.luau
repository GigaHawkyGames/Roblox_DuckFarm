-- Duck Evolution - scene builder v3 (classic Roblox look: Plastic + studs)
-- Edit-time only: builds the map, never runs during gameplay.
--
-- Golden rules used everywhere:
--  * pieces may TOUCH, but never interpenetrate (except inside small decorative "units"
--    such as a tree, a bush or a duck, whose pieces are glued together on purpose);
--  * no two faces facing the same way may share a plane where they overlap (z-fighting);
--  * flat shapes (islands, lake, rims, paths) are tiled with rectangles and right-triangle
--    wedges that meet edge to edge, so there are no gaps and no overlaps.

local B = {}
B.GROUND = 1 -- top of the grass

local C = {
	Grass = Color3.fromRGB(75, 151, 75),
	GrassDark = Color3.fromRGB(58, 128, 62),
	GrassLight = Color3.fromRGB(104, 172, 86),
	Stone = Color3.fromRGB(163, 162, 165),
	StoneDark = Color3.fromRGB(99, 95, 98),
	TileA = Color3.fromRGB(196, 194, 198),
	TileB = Color3.fromRGB(168, 167, 174),
	Curb = Color3.fromRGB(112, 110, 118),
	Dirt = Color3.fromRGB(124, 92, 70),
	PathA = Color3.fromRGB(156, 112, 74),
	PathB = Color3.fromRGB(168, 124, 84),
	Yard = Color3.fromRGB(176, 136, 96),
	Sand = Color3.fromRGB(215, 197, 154),
	Wood = Color3.fromRGB(160, 110, 70),
	WoodLight = Color3.fromRGB(204, 142, 105),
	WoodDark = Color3.fromRGB(105, 64, 40),
	Leaf1 = Color3.fromRGB(40, 127, 71),
	Leaf2 = Color3.fromRGB(75, 151, 75),
	Leaf3 = Color3.fromRGB(120, 190, 80),
	Pine = Color3.fromRGB(33, 104, 64),
	LilyPad = Color3.fromRGB(52, 142, 64),
	Water = Color3.fromRGB(64, 156, 230),
	Roof = Color3.fromRGB(70, 70, 78),
	Black = Color3.fromRGB(27, 42, 53),
	Yellow = Color3.fromRGB(245, 205, 48),
	Cream = Color3.fromRGB(250, 240, 215),
	Rock = Color3.fromRGB(128, 126, 132),
	RockDark = Color3.fromRGB(100, 98, 106),
}
B.C = C

local Y = Vector3.yAxis
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
B.flat = flat

------------------------------------------------------------
-- Basic parts
------------------------------------------------------------
function B.part(parent, name, size, cf, color, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	if extra then for k, v in pairs(extra) do p[k] = v end end
	p.Parent = parent
	return p
end

function B.model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local SMOOTH = { TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
B.SMOOTH = SMOOTH

-- Horizontal box: centre (xz), X axis along dirX, sizes along X/Z, from yBot to yTop
function B.flatRect(parent, name, center, dirX, sx, sz, yBot, yTop, color, extra)
	local pos = Vector3.new(center.X, (yBot + yTop) / 2, center.Z)
	local dx = flat(dirX).Unit
	return B.part(parent, name, Vector3.new(sx, yTop - yBot, sz), CFrame.fromMatrix(pos, dx, Y), color, extra)
end

-- Horizontal right triangle prism. M = right-angle corner, P and Q = ends of the two legs.
-- studs = true puts studs on the top face.
function B.rightTri(parent, name, M, P, Q, yBot, yTop, color, studs, extra)
	local l1, l2 = flat(P - M), flat(Q - M)
	local a, b = l1.Magnitude, l2.Magnitude
	if a < 0.02 or b < 0.02 then return nil end
	local u, w, sy, sz = l1 / a, -l2 / b, a, b
	if u:Cross(w).Y < 0 then
		u, w, sy, sz = l2 / b, -l1 / a, b, a
	end
	local c = Vector3.new(M.X, (yBot + yTop) / 2, M.Z) + u * (sy / 2) - w * (sz / 2)
	local wp = Instance.new("WedgePart")
	wp.Name = name
	wp.Anchored = true
	wp.Material = Enum.Material.Plastic
	wp.Color = color
	wp.Size = Vector3.new(yTop - yBot, sy, sz)
	wp.CFrame = CFrame.fromMatrix(c, Y, u, w) -- local X = up, so the "Right" face is the top
	wp.TopSurface = Enum.SurfaceType.Smooth
	wp.BottomSurface = Enum.SurfaceType.Smooth
	wp.FrontSurface = Enum.SurfaceType.Smooth
	wp.BackSurface = Enum.SurfaceType.Smooth
	wp.RightSurface = studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth
	wp.LeftSurface = studs and Enum.SurfaceType.Inlet or Enum.SurfaceType.Smooth
	if extra then for k, v in pairs(extra) do wp[k] = v end end
	wp.Parent = parent
	return wp
end

-- Any triangle: split by the altitude onto its longest side (that foot always lies on the side)
function B.triangle(parent, name, A, Bv, Cv, yBot, yTop, color, studs, extra)
	local pts = { flat(A), flat(Bv), flat(Cv) }
	local best, bi = -1, 1
	for i = 1, 3 do
		local L = (pts[i % 3 + 1] - pts[i]).Magnitude
		if L > best then best, bi = L, i end
	end
	local E1, E2 = pts[bi], pts[bi % 3 + 1]
	local V = pts[(bi + 1) % 3 + 1]
	local d = (E2 - E1).Unit
	local F = E1 + d * (V - E1):Dot(d)
	B.rightTri(parent, name, F, V, E1, yBot, yTop, color, studs, extra)
	B.rightTri(parent, name, F, V, E2, yBot, yTop, color, studs, extra)
end

-- Convex polygon as a fan of triangles around `center`
function B.convexFan(parent, name, center, verts, yBot, yTop, color, studs, extra)
	for k = 1, #verts do
		B.triangle(parent, name, center, verts[k], verts[k % #verts + 1], yBot, yTop, color, studs, extra)
	end
end

-- Regular polygon fan: each slice is split at the edge midpoint (two mirror wedges)
function B.regularFan(parent, name, center, verts, yBot, yTop, color, studs, extra)
	for k = 1, #verts do
		local v1, v2 = verts[k], verts[k % #verts + 1]
		local M = (v1 + v2) / 2
		B.rightTri(parent, name, M, center, v1, yBot, yTop, color, studs, extra)
		B.rightTri(parent, name, M, center, v2, yBot, yTop, color, studs, extra)
	end
end

-- YARD: a paved LEGO plaza instead of one flat plate: a dark border all around and a checker of two tan tiles
-- inside (all flush, yBot..yTop, studs on top), plus a small post with a gold cap on each free corner.
B.YARD_COLORS = { border = Color3.fromRGB(122, 88, 60), a = Color3.fromRGB(168, 126, 86), b = Color3.fromRGB(204, 164, 118),
	post = Color3.fromRGB(99, 95, 98), cap = Color3.fromRGB(245, 205, 48) }
function B.yard(parent, name, center, dirX, sx, sz, yBot, yTop, opts)
	opts = opts or {}
	local col = B.YARD_COLORS
	local m = B.model(parent, name)
	local ex = flat(dirX).Unit
	local ez = Vector3.new(-ex.Z, 0, ex.X)
	local c = flat(center)
	local function W(u, v) return c + ex * u + ez * v end
	local E = opts.border or 1
	-- border: two long strips (full length along ex) + two short strips between them
	B.flatRect(m, "YardBorder", W(0, sz / 2 - E / 2), ex, sx, E, yBot, yTop, col.border)
	B.flatRect(m, "YardBorder", W(0, -sz / 2 + E / 2), ex, sx, E, yBot, yTop, col.border)
	B.flatRect(m, "YardBorder", W(sx / 2 - E / 2, 0), ex, E, sz - 2 * E, yBot, yTop, col.border)
	B.flatRect(m, "YardBorder", W(-sx / 2 + E / 2, 0), ex, E, sz - 2 * E, yBot, yTop, col.border)
	-- checker tiles
	local iw, id = sx - 2 * E, sz - 2 * E
	local T = opts.tile or 4
	local nu, nv = math.max(1, math.floor(iw / T + 0.5)), math.max(1, math.floor(id / T + 0.5))
	local tu, tv = iw / nu, id / nv
	for a = 0, nu - 1 do
		for b = 0, nv - 1 do
			local u = -iw / 2 + tu * (a + 0.5)
			local v = -id / 2 + tv * (b + 0.5)
			B.flatRect(m, "YardTile", W(u, v), ex, tu, tv, yBot, yTop, (a + b) % 2 == 0 and col.a or col.b)
		end
	end
	-- corner posts (skipped where something else already stands)
	if opts.posts ~= false then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { m, opts.ignore }
		for _, q in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
			local p = W(q[1] * (sx / 2 - E / 2), q[2] * (sz / 2 - E / 2))
			local base = CFrame.fromMatrix(Vector3.new(p.X, yTop + 0.6, p.Z), ex, Vector3.yAxis)
			local hits = workspace:GetPartBoundsInBox(base, Vector3.new(1.2, 1.1, 1.2), params)
			local blocked = false
			for _, h in ipairs(hits) do if h.Name ~= "Grass" and h.Name ~= "GrassEdge" then blocked = true break end end
			if not blocked then
				B.part(m, "YardPost", Vector3.new(0.8, 1.0, 0.8), base * CFrame.new(0, -0.1, 0), col.post)
				B.part(m, "YardPostCap", Vector3.new(1.0, 0.2, 1.0), base * CFrame.new(0, 0.5, 0), col.cap)
			end
		end
	end
	return m
end

-- Convex polygon tiled with pieces that all follow ONE direction (dirX and its perpendicular): horizontal slabs between
-- the vertex levels, each slab = a rectangle + right triangles whose legs follow the same axes. So the studs of the whole
-- surface run the same way (a fan of triangles would turn the studs of every slice).
function B.alignedPolygon(parent, name, verts, dirX, yBot, yTop, color, studs)
	local ex = flat(dirX).Unit
	local ez = Vector3.new(-ex.Z, 0, ex.X)
	local o = Vector3.zero
	for _, p in ipairs(verts) do o += flat(p) end
	o /= #verts
	local P = {}
	for _, p in ipairs(verts) do local d = flat(p) - o; table.insert(P, { d:Dot(ex), d:Dot(ez) }) end
	table.sort(P, function(a, b) return math.atan2(a[2], a[1]) < math.atan2(b[2], b[1]) end)
	local function W(u, v) return o + ex * u + ez * v end
	local levels = {}
	for _, p in ipairs(P) do
		local dup = false
		for _, l in ipairs(levels) do if math.abs(l - p[2]) < 1e-3 then dup = true end end
		if not dup then table.insert(levels, p[2]) end
	end
	table.sort(levels)
	local function span(v) -- the polygon's u range on the line v (convex: one segment)
		local lo, hi = math.huge, -math.huge
		for k = 1, #P do
			local a, b = P[k], P[k % #P + 1]
			if v >= math.min(a[2], b[2]) - 1e-4 and v <= math.max(a[2], b[2]) + 1e-4 then
				if math.abs(b[2] - a[2]) < 1e-6 then
					lo = math.min(lo, a[1], b[1]); hi = math.max(hi, a[1], b[1])
				else
					local u = a[1] + (b[1] - a[1]) * (v - a[2]) / (b[2] - a[2])
					lo = math.min(lo, u); hi = math.max(hi, u)
				end
			end
		end
		return lo, hi
	end
	local extra = { TopSurface = studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth }
	for k = 1, #levels - 1 do
		local v0, v1 = levels[k], levels[k + 1]
		local l0, h0 = span(v0)
		local l1, h1 = span(v1)
		local li, hi = math.max(l0, l1), math.min(h0, h1)
		if hi - li > 0.02 then
			B.flatRect(parent, name, W((li + hi) / 2, (v0 + v1) / 2), ex, hi - li, v1 - v0, yBot, yTop, color, extra)
		end
		if math.abs(l0 - l1) > 0.02 then
			if l0 < l1 then B.rightTri(parent, name, W(li, v0), W(l0, v0), W(li, v1), yBot, yTop, color, studs)
			else B.rightTri(parent, name, W(li, v1), W(l1, v1), W(li, v0), yBot, yTop, color, studs) end
		end
		if math.abs(h0 - h1) > 0.02 then
			if h0 > h1 then B.rightTri(parent, name, W(hi, v0), W(h0, v0), W(hi, v1), yBot, yTop, color, studs)
			else B.rightTri(parent, name, W(hi, v1), W(h1, v1), W(hi, v0), yBot, yTop, color, studs) end
		end
	end
end

-- Band between two polygons with parallel edges (outer = inner offset outwards).
-- Each edge becomes a rectangle + two corner wedges; edges are tiled exactly.
function B.ring(parent, name, inner, outer, yBot, yTop, color, studs, extra)
	for k = 1, #inner do
		local I1, I2 = flat(inner[k]), flat(inner[k % #inner + 1])
		local O1, O2 = flat(outer[k]), flat(outer[k % #outer + 1])
		local e = (I2 - I1).Unit
		local n = Vector3.new(e.Z, 0, -e.X)
		if n:Dot(O1 - I1) < 0 then n = -n end
		local dist = (O1 - I1):Dot(n)
		local A, Bp = I1 + n * dist, I2 + n * dist
		local len = (I2 - I1).Magnitude
		if len > 0.02 then
			B.flatRect(parent, name, (I1 + I2 + A + Bp) / 4, e, len, dist, yBot, yTop, color, extra)
		end
		B.rightTri(parent, name, A, I1, O1, yBot, yTop, color, studs, extra)
		B.rightTri(parent, name, Bp, I2, O2, yBot, yTop, color, studs, extra)
	end
end

------------------------------------------------------------
-- Polygons
------------------------------------------------------------
-- Regular n-gon with one flat edge facing `normal0`; returns vertices and edge normals
function B.regularPolygon(center, apothem, n, normal0)
	local a0 = math.atan2(normal0.Z, normal0.X)
	local R = apothem / math.cos(math.pi / n)
	local verts, normals = {}, {}
	for k = 0, n - 1 do
		local an = a0 + k * 2 * math.pi / n
		normals[k + 1] = Vector3.new(math.cos(an), 0, math.sin(an))
		local av = an + math.pi / n
		verts[k + 1] = flat(center) + Vector3.new(math.cos(av) * R, 0, math.sin(av) * R)
	end
	return verts, normals
end

-- Rounded rectangle in a local frame (origin, xDir, zDir): half sizes hw/hd, corner radius rc
function B.roundedRect(origin, xDir, zDir, hw, hd, rc, steps)
	local verts = {}
	local corners = { { 1, 1, 0 }, { -1, 1, 90 }, { -1, -1, 180 }, { 1, -1, 270 } }
	for _, c in ipairs(corners) do
		local cx, cz = c[1] * (hw - rc), c[2] * (hd - rc)
		for s = 0, steps do
			local a = math.rad(c[3] + 90 * s / steps)
			local x, z = cx + math.cos(a) * rc, cz + math.sin(a) * rc
			table.insert(verts, flat(origin) + xDir * x + zDir * z)
		end
	end
	return verts
end

-- Is p inside a convex polygon given by centre/normals/apothem, with a margin?
function B.insideRegular(p, center, normals, apothem, margin)
	local v = flat(p - center)
	for _, n in ipairs(normals) do
		if v:Dot(n) > apothem - margin then return false end
	end
	return true
end

------------------------------------------------------------
-- Sloped box: bottom-centre line from s to e
------------------------------------------------------------
function B.slopedBox(parent, name, s, e, width, thickness, color, extra)
	local dir = (e - s).Unit
	local mid = (s + e) / 2
	local cf = CFrame.lookAt(mid, mid + dir) * CFrame.new(0, thickness / 2, 0)
	return B.part(parent, name, Vector3.new(width, thickness, (e - s).Magnitude), cf, color, extra)
end

-- U-shaped chute: floor + 2 walls (+ optional end caps). s/e = bottom-centre of the floor.
function B.chute(parent, name, s, e, interior, floorT, wallH, wallT, capStart, capEnd, colors)
	local m = B.model(parent, name)
	local floorPart = B.slopedBox(m, "Floor", s, e, interior + 2 * wallT, floorT, colors.floor, SMOOTH)
	local L = (e - s).Magnitude
	local off = interior / 2 + wallT / 2
	for _, sx in ipairs({ -1, 1 }) do
		B.part(m, "Wall", Vector3.new(wallT, wallH, L), floorPart.CFrame * CFrame.new(sx * off, floorT / 2 + wallH / 2, 0), colors.wall)
	end
	if capStart then
		B.part(m, "Cap", Vector3.new(interior, wallH, wallT), floorPart.CFrame * CFrame.new(0, floorT / 2 + wallH / 2, L / 2 - wallT / 2), colors.wall)
	end
	if capEnd then
		B.part(m, "Cap", Vector3.new(interior, wallH, wallT), floorPart.CFrame * CFrame.new(0, floorT / 2 + wallH / 2, -L / 2 + wallT / 2), colors.wall)
	end
	return m, floorPart
end

-- Chute with gaps in its side walls (where other chutes join it).
-- s/e = bottom-centre of the floor at both ends. sideGaps[side] = { {a, b}, ... } distances from s
-- where the wall on that side is left open; side = "back" or "front" relative to `backDir`.
function B.chuteRun(parent, name, s, e, interior, floorT, wallH, wallT, backDir, gaps, capStart, colors)
	local m = B.model(parent, name)
	local floorPart = B.slopedBox(m, "Floor", s, e, interior + 2 * wallT, floorT, colors.floor, SMOOTH)
	local L = (e - s).Magnitude
	local off = interior / 2 + wallT / 2
	local backSign = (floorPart.CFrame.RightVector:Dot(backDir) > 0) and 1 or -1
	for _, sx in ipairs({ -1, 1 }) do
		local sideGaps = (sx == backSign) and (gaps.back or {}) or (gaps.front or {})
		table.sort(sideGaps, function(x, y) return x[1] < y[1] end)
		local pieces, cur = {}, 0
		for _, g in ipairs(sideGaps) do
			if g[1] > cur then table.insert(pieces, { cur, g[1] }) end
			cur = math.max(cur, g[2])
		end
		if cur < L then table.insert(pieces, { cur, L }) end
		for _, pc in ipairs(pieces) do
			local a, b = pc[1], pc[2]
			if b - a > 0.02 then
				B.part(m, "Wall", Vector3.new(wallT, wallH, b - a),
					floorPart.CFrame * CFrame.new(sx * off, floorT / 2 + wallH / 2, L / 2 - (a + b) / 2), colors.wall)
			end
		end
	end
	if capStart then
		B.part(m, "Cap", Vector3.new(interior, wallH, wallT), floorPart.CFrame * CFrame.new(0, floorT / 2 + wallH / 2, L / 2 - wallT / 2), colors.wall)
	end
	return m, floorPart
end

------------------------------------------------------------
-- Block letters (3x5 pixel font) built from small parts, like a Lego sign.
-- cf: centre of the text; the letters stand on the local XY plane and stick out towards -Z.
------------------------------------------------------------
local FONT = {
	S = { "111", "100", "111", "001", "111" },
	H = { "101", "101", "111", "101", "101" },
	O = { "111", "101", "101", "101", "111" },
	P = { "111", "101", "111", "100", "100" },
}
function B.blockText(parent, text, cf, px, depth, color)
	local m = B.model(parent, "Letters")
	local n = #text
	local totalW = (n * 3 + (n - 1)) * px
	for i = 1, n do
		local glyph = FONT[text:sub(i, i)]
		local x0 = -totalW / 2 + (i - 1) * 4 * px
		for row = 1, 5 do
			local line = glyph[row]
			local y = (3 - row) * px
			local c = 1
			while c <= 3 do
				if line:sub(c, c) == "1" then
					local c2 = c
					while c2 < 3 and line:sub(c2 + 1, c2 + 1) == "1" do c2 += 1 end
					local w = (c2 - c + 1) * px
					local x = x0 + (c - 1) * px + w / 2
					-- seen from the front (-Z side) local +X is on the viewer's left, so the text runs towards -X
					B.part(m, "Pixel", Vector3.new(w, px, depth), cf * CFrame.new(-x, y, -depth / 2), color, SMOOTH)
					c = c2 + 1
				else
					c += 1
				end
			end
		end
	end
	return m
end

------------------------------------------------------------
-- Leaderboard structure (visual only). cf = centre of its base on the ground, front = -Z.
------------------------------------------------------------
function B.leaderboard(parent, name, cf, title)
	local m = B.model(parent, name)
	m:SetAttribute("Board", name)
	local function P(n, size, pos, color, extra) return B.part(m, n, size, cf * CFrame.new(pos), color, extra) end
	for _, x in ipairs({ -8, 8 }) do
		P("Footing", Vector3.new(2.2, 0.6, 2.2), Vector3.new(x, 0.3, 0), C.StoneDark)
		P("Post", Vector3.new(1.2, 12, 1.2), Vector3.new(x, 6.6, 0), C.WoodDark)
	end
	P("Panel", Vector3.new(14.8, 10, 0.5), Vector3.new(0, 7.6, 0), C.WoodDark)
	local header = P("Header", Vector3.new(17.6, 2.8, 0.8), Vector3.new(0, 14, 0), C.Wood)
	P("Cap", Vector3.new(18.4, 0.5, 1.4), Vector3.new(0, 15.65, 0), C.WoodDark)
	for _, x in ipairs({ -8.6, 8.6 }) do
		B.egg(m, cf * CFrame.new(x, 16.4, 0), C.Cream, 1.2)
	end
	B.miniDuck(m, cf * CFrame.new(0, 15.9, 0), 10, 0.55)
	-- frame around the rows
	P("Frame", Vector3.new(0.4, 9.8, 0.35), Vector3.new(-7.05, 7.6, -0.425), C.Wood)
	P("Frame", Vector3.new(0.4, 9.8, 0.35), Vector3.new(7.05, 7.6, -0.425), C.Wood)
	P("Frame", Vector3.new(13.7, 0.3, 0.35), Vector3.new(0, 12.4, -0.425), C.Wood)
	P("Frame", Vector3.new(13.7, 0.3, 0.35), Vector3.new(0, 2.85, -0.425), C.Wood)
	-- 10 empty rows for future names / scores (Row1 = top)
	local rows = B.model(m, "Rows")
	local medals = { Color3.fromRGB(255, 200, 40), Color3.fromRGB(200, 205, 215), Color3.fromRGB(205, 127, 50) }
	for r = 1, 10 do
		local y = 12.18 - (r - 1) * 0.92 - 0.4
		local row = B.part(rows, "Row" .. r, Vector3.new(13.4, 0.8, 0.2), cf * CFrame.new(0, y, -0.35), r % 2 == 1 and C.WoodLight or C.Wood, SMOOTH)
		row:SetAttribute("Rank", r)
		if medals[r] then
			B.part(m, "Medal", Vector3.new(0.55, 0.55, 0.15), cf * CFrame.new(-6.1, y, -0.525), medals[r], SMOOTH)
		end
	end
	-- title (front face of the header)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Title"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0.2
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = title
	t.TextColor3 = C.Yellow
	local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(60, 35, 20); st.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.14, 0); pad.PaddingBottom = UDim.new(0.14, 0)
	pad.PaddingLeft = UDim.new(0.04, 0); pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = t
	t.Parent = sg
	sg.Parent = header
	return m
end

------------------------------------------------------------
-- Mitred path along a polyline (rectangles + 2 wedges at each bend)
------------------------------------------------------------
function B.path(parent, name, pts, width, yBot, yTop, colors, studs)
	local m = B.model(parent, name)
	local n = #pts
	local P = {}
	for i = 1, n do P[i] = flat(pts[i]) end
	local d = {}
	for i = 1, n - 1 do d[i] = (P[i + 1] - P[i]).Unit end
	local trim = { [1] = 0, [n] = 0 }
	local hw = width / 2
	local function cross2(x, y) return x.X * y.Z - x.Z * y.X end
	for i = 2, n - 1 do
		local a, b = d[i - 1], d[i]
		local cosT = math.clamp(a:Dot(b), -1, 1)
		local th = math.acos(cosT)
		trim[i] = 0
		if th > 0.002 then
			trim[i] = hw * math.tan(th / 2)
			-- normals pointing to the inside of the bend
			local nA = (b - a * a:Dot(b)).Unit
			local nB = (b * a:Dot(b) - a).Unit
			local Ea = P[i] - a * trim[i]
			local Eb = P[i] + b * trim[i]
			local I = Ea + nA * hw           -- shared inner corner
			local Oa = Ea - nA * hw          -- outer corner of the incoming piece
			local Ob = Eb - nB * hw          -- outer corner of the outgoing piece
			-- outer miter point = intersection of the two outer edges
			local s = cross2(Ob - Oa, -b) / cross2(a, -b)
			local Q = Oa + a * s
			local col = colors[(i % #colors) + 1]
			B.rightTri(m, name .. "Joint", Oa, I, Q, yBot, yTop, col, studs)
			B.rightTri(m, name .. "Joint", Ob, I, Q, yBot, yTop, col, studs)
		end
	end
	for i = 1, n - 1 do
		local a = P[i] + d[i] * trim[i]
		local b = P[i + 1] - d[i] * trim[i + 1]
		local len = (b - a).Magnitude
		if len > 0.02 then
			B.flatRect(m, name, (a + b) / 2, Vector3.new(d[i].Z, 0, -d[i].X), width, len, yBot, yTop,
				colors[(i % #colors) + 1], (not studs) and SMOOTH or nil)
		end
	end
	return m
end

-- Samples a cubic Bezier (2D points as Vector3 with y = 0)
function B.bezier(p0, p1, p2, p3, steps)
	local out = {}
	for i = 0, steps do
		local t = i / steps
		local u = 1 - t
		table.insert(out, p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t))
	end
	return out
end

-- Distance from point to a polyline (xz)
function B.distToPolyline(p, pts)
	local best = math.huge
	p = flat(p)
	for i = 1, #pts - 1 do
		local a, b = flat(pts[i]), flat(pts[i + 1])
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

------------------------------------------------------------
-- Fence along a closed polygon, with openings at given edge indices
-- (openings are centred on the edge midpoint). baseAt(pos) returns the ground height.
------------------------------------------------------------
local function railClearance(railDir, postLook)
	local cosA = math.abs(flat(railDir).Unit:Dot(flat(postLook).Unit))
	local phi = math.acos(math.clamp(cosA, 0, 1))
	if phi > math.pi / 4 then phi = math.pi / 2 - phi end
	return 0.5 / math.cos(phi) + 0.3 * math.tan(phi) + 0.03
end

function B.fencePolygon(parent, verts, openings, halfGap, baseAt, top)
	local m = B.model(parent, "Fence")
	top = top or (B.GROUND + 3.4)
	local nV = #verts
	local posts = {} -- cyclic list of { pos, look, gapAfter }
	for k = 1, nV do
		local v1, v2 = flat(verts[k]), flat(verts[k % nV + 1])
		local e = (v2 - v1).Unit
		local prevE = (v1 - flat(verts[(k - 2) % nV + 1])).Unit
		table.insert(posts, { pos = v1, look = (prevE + e).Unit }) -- corner post faces the bisector
		local L = (v2 - v1).Magnitude
		local function fill(a, b)
			local cnt = math.max(1, math.ceil((b - a) / 6))
			for j = 1, cnt - 1 do table.insert(posts, { pos = v1 + e * (a + (b - a) * j / cnt), look = e }) end
		end
		if openings[k] then
			local g0, g1 = L / 2 - halfGap, L / 2 + halfGap
			fill(0, g0)
			table.insert(posts, { pos = v1 + e * g0, look = e, gapAfter = true })
			table.insert(posts, { pos = v1 + e * g1, look = e })
			fill(g1, L)
		else
			fill(0, L)
		end
	end
	for i, p in ipairs(posts) do
		local base = baseAt(p.pos)
		local h = top - base
		local pc = Vector3.new(p.pos.X, base + h / 2, p.pos.Z)
		B.part(m, "Post", Vector3.new(1, h, 1), CFrame.lookAt(pc, pc + p.look), C.WoodDark)
		local q = posts[i % #posts + 1]
		if not p.gapAfter then
			local dir = (q.pos - p.pos).Unit
			local a0 = p.pos + dir * railClearance(dir, p.look)
			local a1 = q.pos - dir * railClearance(dir, q.look)
			local len = (a1 - a0).Magnitude
			if len > 0.05 then
				for _, hh in ipairs({ 1.2, 2.5 }) do
					local c = (a0 + a1) / 2 + Vector3.new(0, B.GROUND + hh, 0)
					B.part(m, "Rail", Vector3.new(0.6, 0.6, len), CFrame.lookAt(c, c + dir), C.Wood)
				end
			end
		end
	end
	return m
end

------------------------------------------------------------
-- Bridge that fits exactly between two straight island edges
-- dir: unit direction (central -> island), r0/r1: distances of the two edges from the origin.
-- Deck top = GROUND + 0.2 (same height as the paths it lands on).
-- railFrom/railTo: handrail extent (it rests on the fence end posts of both islands).
------------------------------------------------------------
function B.bridge(parent, name, dir, r0, r1, width, railFrom, railTo)
	local m = B.model(parent, name)
	local G = B.GROUND
	local right = dir:Cross(Y)
	local L = r1 - r0
	local n = math.max(1, math.floor(L / 2))
	local pitch = L / n
	for i = 0, n - 1 do
		local c = dir * (r0 + pitch * (i + 0.5))
		B.flatRect(m, "Plank", c, right, width, pitch, G - 0.4, G + 0.2, i % 2 == 0 and C.Wood or C.WoodLight)
	end
	local np = math.max(2, math.floor(L / 6) + 1)
	for _, s in ipairs({ -1, 1 }) do
		-- beam under the deck edge (touches both cliffs)
		B.flatRect(m, "Beam", dir * ((r0 + r1) / 2) + right * s * (width / 2 - 0.2), right, 2.4, L, G - 1.4, G - 0.4, C.WoodDark)
		-- posts stand on the beam next to the deck
		local posts = {}
		for k = 0, np - 1 do
			local d = r0 + 0.5 + k * (L - 1) / (np - 1)
			posts[k + 1] = d
			B.flatRect(m, "Post", dir * d + right * s * (width / 2 + 0.5), right, 1, 1, G - 0.4, G + 3.4, C.WoodDark)
		end
		-- middle rail between bridge posts (touches the post faces)
		for k = 1, #posts - 1 do
			local a, b = posts[k] + 0.5, posts[k + 1] - 0.5
			B.flatRect(m, "MidRail", dir * ((a + b) / 2) + right * s * (width / 2 + 0.5), right, 0.6, b - a, G + 1.5, G + 2.1, C.Wood)
		end
		-- handrail from fence end post to fence end post
		B.flatRect(m, "Handrail", dir * ((railFrom + railTo) / 2) + right * s * (width / 2 + 0.5), right, 1.2, railTo - railFrom, G + 3.4, G + 4.0, C.Wood)
	end
	return m
end

------------------------------------------------------------
-- Placement registry (keeps decoration from overlapping anything)
------------------------------------------------------------
function B.newRegistry(check)
	return { items = {}, check = check }
end

function B.tryPlace(reg, pos, radius)
	pos = flat(pos)
	if reg.check and not reg.check(pos, radius) then return false end
	for _, it in ipairs(reg.items) do
		if (it.pos - pos).Magnitude < it.r + radius + 0.3 then return false end
	end
	table.insert(reg.items, { pos = pos, r = radius })
	return true
end

function B.reserve(reg, pos, radius)
	table.insert(reg.items, { pos = flat(pos), r = radius })
end

------------------------------------------------------------
-- Decoration units (pieces inside one unit may be glued together)
------------------------------------------------------------
local function yaw() return CFrame.Angles(0, math.rad(math.random(0, 11) * 15), 0) end
local function onGround(pos, h) return CFrame.new(pos.X, B.GROUND + h, pos.Z) end

function B.tree(parent, pos, s)
	s = s or 1
	local m = B.model(parent, "Tree")
	local r = yaw()
	local function at(h) return onGround(pos, h * s) * r end
	B.part(m, "Trunk", Vector3.new(2, 6, 2) * s, at(3), C.WoodDark)
	B.part(m, "Leaves", Vector3.new(8, 3, 8) * s, at(7.5), C.Leaf1)
	B.part(m, "Leaves", Vector3.new(6, 3, 6) * s, at(10.5), C.Leaf2)
	B.part(m, "Leaves", Vector3.new(3, 2, 3) * s, at(13), C.Leaf3)
	return m
end

function B.pine(parent, pos, s)
	s = s or 1
	local m = B.model(parent, "PineTree")
	local r = yaw()
	local function at(h) return onGround(pos, h * s) * r end
	B.part(m, "Trunk", Vector3.new(1.2, 3, 1.2) * s, at(1.5), C.WoodDark)
	B.part(m, "Needles", Vector3.new(6, 2, 6) * s, at(4), C.Pine)
	B.part(m, "Needles", Vector3.new(4.6, 2, 4.6) * s, at(6), C.Pine)
	B.part(m, "Needles", Vector3.new(3.2, 2, 3.2) * s, at(8), C.Leaf1)
	B.part(m, "Needles", Vector3.new(1.8, 1.6, 1.8) * s, at(9.8), C.Leaf1)
	return m
end

function B.bush(parent, pos, s)
	s = s or 1
	local m = B.model(parent, "Bush")
	local r = yaw()
	B.part(m, "Leaves", Vector3.new(2.6, 1.8, 2.6) * s, onGround(pos, 0.9 * s) * r, C.Leaf2)
	B.part(m, "Leaves", Vector3.new(1.8, 1.4, 1.8) * s, onGround(pos, 0.75 * s) * r * CFrame.new(1.2 * s, 0, 0.6 * s), C.Leaf1)
	B.part(m, "Leaves", Vector3.new(1.6, 1.0, 1.6) * s, onGround(pos, 2.2 * s) * r, C.Leaf3)
	if math.random() < 0.5 then
		for _, o in ipairs({ Vector3.new(0.9, 1.5, -1.0), Vector3.new(-1.0, 1.2, 0.8) }) do
			B.part(m, "Berry", Vector3.new(0.4, 0.4, 0.4) * s, onGround(pos, 0) * r * CFrame.new(o * s), Color3.fromRGB(220, 50, 60))
		end
	end
	return m
end

function B.rocks(parent, pos, s)
	s = s or 1
	local m = B.model(parent, "Rocks")
	local r = yaw()
	B.part(m, "Rock", Vector3.new(1.8, 1.1, 1.5) * s, onGround(pos, 0.55 * s) * r, C.Rock)
	B.part(m, "Rock", Vector3.new(1.0, 0.7, 1.0) * s, onGround(pos, 0.35 * s) * r * CFrame.new(1.3 * s, 0, 0.5 * s) * CFrame.Angles(0, 0.5, 0), C.RockDark)
	B.part(m, "Rock", Vector3.new(0.7, 0.5, 0.7) * s, onGround(pos, 0.25 * s) * r * CFrame.new(-1.1 * s, 0, -0.6 * s) * CFrame.Angles(0, 0.9, 0), C.Rock)
	return m
end

function B.pebble(parent, pos, baseY)
	local sz = 0.5 + math.random() * 0.4
	return B.part(parent, "Pebble", Vector3.new(sz, 0.3, sz * 0.8),
		CFrame.new(pos.X, baseY + 0.15, pos.Z) * yaw(), math.random() < 0.5 and C.Rock or C.Stone, SMOOTH)
end

function B.mushroom(parent, pos)
	local m = B.model(parent, "Mushroom")
	B.part(m, "Stem", Vector3.new(0.4, 0.6, 0.4), onGround(pos, 0.3), C.Cream)
	B.part(m, "Cap", Vector3.new(1.0, 0.4, 1.0), onGround(pos, 0.8), Color3.fromRGB(220, 50, 50))
	B.part(m, "Spot", Vector3.new(0.2, 0.06, 0.2), onGround(pos, 1.03) * CFrame.new(0.2, 0, 0.15), Color3.new(1, 1, 1), SMOOTH)
	return m
end

function B.grassTuft(parent, pos)
	local m = B.model(parent, "GrassTuft")
	local r = yaw()
	for i, o in ipairs({ Vector3.new(0, 0, 0), Vector3.new(0.45, 0, 0.2), Vector3.new(-0.35, 0, 0.35) }) do
		local h = 0.6 + i * 0.15
		B.part(m, "Blade", Vector3.new(0.25, h, 0.25), onGround(pos, h / 2) * r * CFrame.new(o), i == 2 and C.Leaf3 or C.Leaf2, { CanCollide = false })
	end
	return m
end

local FLOWER_COLORS = {
	Color3.fromRGB(230, 60, 60), Color3.fromRGB(255, 220, 60), Color3.fromRGB(255, 140, 200),
	Color3.fromRGB(250, 250, 250), Color3.fromRGB(160, 100, 230), Color3.fromRGB(255, 150, 40),
}
function B.flowers(parent, pos, n)
	local m = B.model(parent, "Flowers")
	local used, placed, tries = {}, 0, 0
	while placed < (n or 5) and tries < 60 do
		tries += 1
		local gx, gz = math.random(-1, 1), math.random(-1, 1)
		local key = gx .. ":" .. gz
		if not used[key] then
			used[key] = true
			placed += 1
			local p = pos + Vector3.new(gx * 1.5, 0, gz * 1.5)
			B.part(m, "Stem", Vector3.new(0.4, 1, 0.4), onGround(p, 0.5), C.Leaf1, { CanCollide = false })
			B.part(m, "Petal", Vector3.new(1, 0.6, 1), onGround(p, 1.3), FLOWER_COLORS[math.random(#FLOWER_COLORS)], { CanCollide = false })
		end
	end
	return m
end

function B.lamp(parent, pos, baseY)
	local m = B.model(parent, "Lamp")
	local y = baseY or B.GROUND
	B.part(m, "Base", Vector3.new(1.6, 0.6, 1.6), CFrame.new(pos.X, y + 0.3, pos.Z), C.Black)
	-- tall lamp post: longer column (10 instead of 7), same head and bulb on top
	B.part(m, "Pole", Vector3.new(0.6, 10, 0.6), CFrame.new(pos.X, y + 5.6, pos.Z), C.Black)
	local head = B.part(m, "Light", Vector3.new(1.6, 1.6, 1.6), CFrame.new(pos.X, y + 11.4, pos.Z), Color3.fromRGB(255, 165, 80), { Material = Enum.Material.Neon })
	B.part(m, "Cap", Vector3.new(2, 0.4, 2), CFrame.new(pos.X, y + 12.4, pos.Z), C.Black)
	-- warm, soft light (DayNight switches it off and turns the neon into plain glass during the day)
	local l = Instance.new("PointLight"); l.Range = 20; l.Brightness = 1; l.Color = Color3.fromRGB(255, 185, 115); l.Parent = head
	return m
end

-- small lantern; baseY = height of the surface it stands on (default: the grass)
function B.lantern(parent, pos, baseY)
	local m = B.model(parent, "Lantern")
	local y0 = baseY or B.GROUND
	local function at(h) return CFrame.new(pos.X, y0 + h, pos.Z) end
	B.part(m, "Pole", Vector3.new(0.4, 2, 0.4), at(1), C.Black)
	local head = B.part(m, "Light", Vector3.new(0.8, 0.8, 0.8), at(2.4), Color3.fromRGB(255, 160, 75), { Material = Enum.Material.Neon })
	B.part(m, "Cap", Vector3.new(1, 0.25, 1), at(2.925), C.Black)
	local l = Instance.new("PointLight"); l.Range = 10; l.Brightness = 0.7; l.Color = Color3.fromRGB(255, 180, 110); l.Parent = head
	return m
end

-- shared modules (ReplicatedStorage.Shared or the fresh copy set by BuildMap)
function B.shared(name)
	local folder = (B.SharedFolder and B.SharedFolder.Parent) and B.SharedFolder or game.ReplicatedStorage.Shared
	return require(folder[name])
end

-- one of the real game eggs (EggModels style of a duck level)
function B.levelEgg(parent, cf, level, scale)
	local Config = B.shared("DuckConfig")
	local e = B.shared("EggModels").build(Config.Levels[level].egg, cf, scale or 1)
	e.Parent = parent
	return e
end

------------------------------------------------------------
-- Machines (player islands). Local frame: origin on the ground at the machine centre, front = -Z.
------------------------------------------------------------
local function surfaceText(part, face, text, color, ppS, stroke)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppS or 50
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	if stroke then local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = stroke; st.Parent = t end
	local pd = Instance.new("UIPadding"); pd.PaddingTop = UDim.new(0.12, 0); pd.PaddingBottom = UDim.new(0.12, 0); pd.PaddingLeft = UDim.new(0.06, 0); pd.PaddingRight = UDim.new(0.06, 0); pd.Parent = t
	t.Parent = sg
	sg.Parent = part
	return sg
end

local function cylY(parent, name, height, dia, cf, color, extra)
	-- vertical cylinder (Roblox cylinders run along X, so turn it upright)
	extra = extra or {}
	extra.Shape = Enum.PartType.Cylinder
	return B.part(parent, name, Vector3.new(height, dia, dia), cf * CFrame.Angles(0, 0, math.rad(90)), color, extra)
end

-- floor button (step on it or click it). The text on the top reads for a player standing in front
-- of the button looking at the machine (towards local +Z of cf).
function B.machineButton(parent, name, cf, text, color)
	local m = B.model(parent, name)
	-- low button (stepped on only: no ClickDetector)
	B.part(m, "Base", Vector3.new(3.6, 0.15, 3.6), cf * CFrame.new(0, 0.075, 0), C.StoneDark)
	local pad = B.part(m, "Pad", Vector3.new(2.8, 0.2, 2.8), cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, math.rad(90), 0), color, SMOOTH)
	pad.TopSurface = Enum.SurfaceType.Studs -- LEGO studs like the paths and yards
	surfaceText(pad, Enum.NormalId.Top, text, Color3.new(1, 1, 1), 50, color:Lerp(Color3.new(0, 0, 0), 0.55))
	-- the same letter size on every button (the size "COLLECT" had)
	local label = pad:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
	label.TextScaled = false
	label.TextWrapped = false
	label.TextSize = 26 -- px on the button canvas (the size COLLECT gets when it fills the width)
	return m, pad
end

-- FUSION MACHINE: purple body, 3 pedestals (one per duck) with glowing pads, energy beams that meet
-- in a floating core. ~9 x 6 studs, 6 tall.
function B.fusionMachine(parent, cf)
	local m = B.model(parent, "FusionMachine")
	local PURPLE = Color3.fromRGB(120, 70, 200)
	local DARK = Color3.fromRGB(55, 45, 80)
	local CYAN = Color3.fromRGB(90, 230, 255)
	local function P(name, size, pos, color, extra) return B.part(m, name, size, cf * CFrame.new(pos), color, extra) end
	P("Base", Vector3.new(9.2, 0.5, 6.4), Vector3.new(0, 0.25, 0), C.StoneDark)
	P("Body", Vector3.new(8.6, 5, 2.2), Vector3.new(0, 3.0, 1.9), PURPLE)
	P("BodyTop", Vector3.new(9.0, 0.4, 2.6), Vector3.new(0, 5.7, 1.9), DARK)
	local LILAC = Color3.fromRGB(165, 115, 240)
	for _, sx in ipairs({ -1, 1 }) do
		cylY(m, "Pipe", 5, 0.5, cf * CFrame.new(sx * 4.55, 3.0, 1.9), Color3.fromRGB(190, 190, 205))
		P("Vent", Vector3.new(1.2, 0.8, 0.1), Vector3.new(sx * 2.9, 2.4, 0.75), DARK)
		-- light purple pillars on the wall edges, with 3 yellow bolts each
		P("Pillar", Vector3.new(0.6, 5.0, 0.2), Vector3.new(sx * 3.85, 3.0, 0.7), LILAC)
		for _, by in ipairs({ 1.2, 3.0, 4.8 }) do
			P("Bolt", Vector3.new(0.25, 0.25, 0.1), Vector3.new(sx * 3.85, by, 0.55), C.Yellow, SMOOTH)
		end
		-- small status lights under the roof
		P("WallLight", Vector3.new(0.5, 0.3, 0.1), Vector3.new(sx * 2.9, 4.9, 0.75), (sx < 0) and Color3.fromRGB(90, 255, 120) or Color3.fromRGB(255, 190, 60), { Material = Enum.Material.Neon })
	end
	-- dark panel behind the core with a glowing ring around it
	P("CorePanel", Vector3.new(3.6, 3.0, 0.1), Vector3.new(0, 3.6, 0.75), DARK)
	local ringCf = cf * CFrame.new(0, 3.9, 0.65) * CFrame.Angles(0, math.rad(90), 0)
	B.part(m, "CoreRing", Vector3.new(0.1, 2.7, 2.7), ringCf, CYAN, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon })
	B.part(m, "CoreRingInner", Vector3.new(0.1, 2.1, 2.1), cf * CFrame.new(0, 3.9, 0.55) * CFrame.Angles(0, math.rad(90), 0), DARK,
		{ Shape = Enum.PartType.Cylinder, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	-- lilac band along the bottom of the wall, between the pillars
	P("WallBand", Vector3.new(7.1, 0.4, 0.1), Vector3.new(0, 1.2, 0.75), LILAC)
	local core = B.part(m, "Core", Vector3.new(1.4, 1.4, 1.4), cf * CFrame.new(0, 3.9, -1.2), Color3.fromRGB(200, 130, 255),
		{ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CanCollide = false })
	local coreAtt = Instance.new("Attachment"); coreAtt.Parent = core
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "CoreSparkles"
	sp.Rate = 6
	sp.Lifetime = NumberRange.new(0.6, 1.0)
	sp.Speed = NumberRange.new(0.5, 1.5)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	sp.Color = ColorSequence.new(Color3.fromRGB(220, 170, 255), CYAN)
	sp.LightEmission = 0.6
	sp.Parent = core
	local cl = Instance.new("PointLight"); cl.Color = Color3.fromRGB(190, 130, 255); cl.Brightness = 0.6; cl.Range = 8; cl.Shadows = false; cl.Parent = core
	for k, x in ipairs({ -3, 0, 3 }) do
		P("Pedestal", Vector3.new(1.9, 0.9, 1.9), Vector3.new(x, 0.95, -1.2), Color3.fromRGB(150, 150, 165))
		local pad = P("PedestalGlow", Vector3.new(1.6, 0.1, 1.6), Vector3.new(x, 1.45, -1.2), CYAN, { Material = Enum.Material.Neon })
		local p0 = cf * Vector3.new(x, 1.5, -1.2)
		B.miniDuck(m, CFrame.lookAt(p0 - Vector3.new(0, 0.1, 0), p0 - Vector3.new(0, 0.1, 0) + cf.LookVector), 1, 0.5)
		-- energy beam from each pad up to the core
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.05, 0); a0.Parent = pad
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = coreAtt
		beam.Color = ColorSequence.new(CYAN, Color3.fromRGB(200, 140, 255))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.75) })
		beam.Width0 = 0.25
		beam.Width1 = 0.12
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.CurveSize0 = 0 -- straight beams
		beam.CurveSize1 = 0
		beam.Parent = pad
	end
	-- details: hazard stripes along the front edge and an antenna with a glowing tip on the roof
	for k = 0, 7 do
		P("Stripe", Vector3.new(1.1, 0.06, 0.3), Vector3.new(-3.85 + k * 1.1, 0.53, -2.9), (k % 2 == 0) and C.Yellow or C.Black, SMOOTH)
	end
	P("Mast", Vector3.new(0.3, 1.6, 0.3), Vector3.new(0, 6.7, 1.9), DARK)
	local tip = B.part(m, "MastTip", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(0, 7.8, 1.9), CYAN, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	for _, sx in ipairs({ -1, 1 }) do
		P("RoofLight", Vector3.new(0.5, 0.25, 0.5), Vector3.new(sx * 3.6, 6.025, 1.9), CYAN, { Material = Enum.Material.Neon })
	end
	return m
end

-- MACHINE SIGN (same design for every machine): two wooden posts behind the machine and a framed
-- board ABOVE everything (y0 = board bottom, higher than the machine's top) so nothing hides it.
-- `cf` = ground point in the middle between the posts, looking at the viewer.
function B.machineSign(parent, name, cf, halfW, y0, boardH, text, frameColor, boardColor, textColor, strokeColor)
	local m = B.model(parent, name)
	local top = y0 + 0.4 + boardH + 0.4
	local BW = halfW * 2 - 0.7 -- exactly between the posts
	for _, x in ipairs({ -halfW, halfW }) do
		B.part(m, "SignPost", Vector3.new(0.7, top, 0.7), cf * CFrame.new(x, top / 2, 0), C.WoodDark)
	end
	B.part(m, "SignFrame", Vector3.new(BW, 0.4, 0.6), cf * CFrame.new(0, y0 + 0.2, 0), frameColor)
	B.part(m, "SignFrame", Vector3.new(BW, 0.4, 0.6), cf * CFrame.new(0, top - 0.2, 0), frameColor)
	local board = B.part(m, "SignBoard", Vector3.new(BW, boardH, 0.4), cf * CFrame.new(0, y0 + 0.4 + boardH / 2, 0), boardColor, SMOOTH)
	surfaceText(board, Enum.NormalId.Front, text, textColor, 40, strokeColor)
	return m
end

-- EGG PROCESSOR: turns the player's eggs into coins. `cf` = ground point at the centre of its yard,
-- looking at the path (local -Z = front, +X = along the conveyor towards the processing house).
-- Hopper (eggs go in) -> conveyor belt -> processing house -> coin tray. A status screen in front of
-- the belt (queue, progress bar, time left, coins ready) and a big sign behind. DEPOSIT and COLLECT
-- floor buttons at the front. Belt points are stored as attributes for the client animation.
B.BUTTON_SCALE = 1.75 -- every floor button in the game has this size (base 6.3 studs)

function B.eggProcessor(parent, cf)
	-- BIG PROCESSING TOWER (red / white LEGO tower with the status board) -> long conveyor belt -> CASH MACHINE.
	-- Local frame: -Z = front (towards the machine path), +X = from the tower to the cash machine.
	-- Floor buttons: SPEED UP under the tower, COLLECT CASH under the cash machine. Eggs are deposited at
	-- the shop (B.shopDeposit); the client animates them leaving the tower on the belt.
	local m = B.model(parent, "Processor")
	local RED = Color3.fromRGB(215, 55, 65)
	local WHITE = Color3.fromRGB(245, 245, 245)
	local DARK = Color3.fromRGB(55, 58, 66)
	local STEEL = Color3.fromRGB(150, 155, 165)
	local GREEN = Color3.fromRGB(60, 175, 90)
	local GOLD = Color3.fromRGB(255, 200, 40)
	local function P(name, size, pos, color, extra) return B.part(m, name, size, cf * CFrame.new(pos), color, extra) end
	local function at(x, y, z) return cf * CFrame.new(x, y, z) end
	local function studsAll(p)
		for _, f in ipairs({ "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }) do p[f] = Enum.SurfaceType.Studs end
		return p
	end
	-- tower (x -15.5 .. -7, z -4.25 .. 4.25, ~22 tall)
	local TX, TW = -11.25, 8.5
	local BANDW = TW + 1.5 -- white ledges stick out
	P("TowerBase", Vector3.new(TW + 0.8, 0.6, TW + 0.8), Vector3.new(TX, 0.3, 0), DARK)
	-- red segments (with white corner pillars) between white bands, stacked face to face
	local y = 0.6
	for _, h in ipairs({ 2.8, 3.6, 3.6, 3.6, 3.6 }) do
		studsAll(P("Tower", Vector3.new(TW, h, TW), Vector3.new(TX, y + h / 2, 0), RED))
		for _, c in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do
			studsAll(P("TowerCorner", Vector3.new(0.7, h, 0.7), Vector3.new(TX + c[1] * (TW / 2 + 0.35), y + h / 2, c[2] * (TW / 2 + 0.35)), WHITE))
		end
		y += h
		studsAll(P("TowerBand", Vector3.new(BANDW, 0.8, BANDW), Vector3.new(TX, y + 0.4, 0), WHITE))
		y += 0.8
	end
	-- flat white top (no battlements)
	studsAll(P("TowerTop", Vector3.new(BANDW + 0.4, 0.6, BANDW + 0.4), Vector3.new(TX, y + 0.3, 0), WHITE))
	P("TowerDoor", Vector3.new(0.1, 1.8, 3.0), Vector3.new(TX + TW / 2 + 0.05, 2.0, 0), DARK, SMOOTH)
	-- big status board on the tower front (wooden board like a simulator scoreboard), in front of the ledges
	local FZ = -BANDW / 2
	P("BoardFrame", Vector3.new(9.2, 6.4, 0.25), Vector3.new(TX, 10.6, FZ - 0.125), Color3.fromRGB(95, 60, 35))
	local board = P("Board", Vector3.new(8.6, 5.8, 0.2), Vector3.new(TX, 10.6, FZ - 0.35), Color3.fromRGB(175, 118, 70), SMOOTH)
	do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Status"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient gives the wood colours
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(190, 130, 78), Color3.fromRGB(150, 98, 58))
		grad.Parent = bg
		local function label(name, y0, h, text, color, strokeT)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.Position = UDim2.fromScale(0.04, y0)
			t.Size = UDim2.fromScale(0.92, h)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.Text = text
			t.TextColor3 = color
			t.ZIndex = 2
			local st = Instance.new("UIStroke")
			st.Thickness = strokeT or 4
			st.Color = Color3.fromRGB(60, 35, 20)
			st.Parent = t
			t.Parent = sg
			return t
		end
		label("Title", 0.06, 0.18, "No eggs...", Color3.fromRGB(255, 255, 255))
		local sub = label("Sub", 0.26, 0.1, "(No Boost)", Color3.fromRGB(120, 230, 255), 3)
		local sg2 = Instance.new("UIGradient")
		sg2.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(130, 220, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 150, 255)) })
		sg2.Parent = sub
		label("Amount", 0.39, 0.36, "0", Color3.fromRGB(255, 255, 255), 6)
		label("Rate", 0.77, 0.16, "0 per second", Color3.fromRGB(255, 255, 255))
		sg.Parent = board
	end
	-- long conveyor belt from the tower door to the cash machine (x -6.9 .. 2.9)
	local BX, BL, BZ = -2.0, 9.8, 0
	P("BeltFrame", Vector3.new(BL, 0.5, 3.4), Vector3.new(BX, 1.45, BZ), STEEL)
	P("BeltSurface", Vector3.new(BL, 0.1, 3.0), Vector3.new(BX, 1.75, BZ), C.Black, SMOOTH)
	for _, z in ipairs({ BZ - 1.6, BZ + 1.6 }) do
		P("BeltRail", Vector3.new(BL, 0.3, 0.2), Vector3.new(BX, 1.85, z), C.Yellow)
	end
	for _, x in ipairs({ -6.4, -2.0, 2.4 }) do
		for _, z in ipairs({ BZ - 1.4, BZ + 1.4 }) do
			P("BeltLeg", Vector3.new(0.3, 1.2, 0.3), Vector3.new(x, 0.6, z), DARK)
		end
	end
	-- CASH MACHINE (x 3 .. 10, z -3.5 .. 3.5): two-storey green money printer with white corner pillars,
	-- gold bands, a hazard-striped intake for the belt, a "CASH" screen, a "$" plate, a bill slot, a crank,
	-- exhaust pipes and a big gold "$" coin on the roof; cash and coins pile up on the tray in front.
	local MX, MW = 6.5, 7
	local GREEN_D = Color3.fromRGB(40, 140, 70)
	local BILL = Color3.fromRGB(120, 205, 110)
	studsAll(P("CashBase", Vector3.new(MW + 0.6, 0.5, MW + 0.6), Vector3.new(MX, 0.25, 0), DARK))
	studsAll(P("CashMachine", Vector3.new(MW, 4.5, MW), Vector3.new(MX, 2.75, 0), GREEN))
	for _, c in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do
		studsAll(P("CashPillar", Vector3.new(0.7, 4.5, 0.7), Vector3.new(MX + c[1] * (MW / 2 + 0.35), 2.75, c[2] * (MW / 2 + 0.35)), WHITE))
	end
	studsAll(P("CashBand", Vector3.new(MW + 1.4, 0.6, MW + 1.4), Vector3.new(MX, 5.3, 0), GOLD))
	studsAll(P("CashUpper", Vector3.new(MW - 1, 2.6, MW - 1), Vector3.new(MX, 6.9, 0), GREEN_D))
	studsAll(P("CashTop", Vector3.new(MW - 0.4, 0.6, MW - 0.4), Vector3.new(MX, 8.5, 0), GOLD))
	-- roof: gold "$" coin on a stand, two exhaust pipes behind it, two green lamps at the front corners
	P("CoinStand", Vector3.new(1.4, 0.6, 0.8), Vector3.new(MX, 9.1, 0), DARK)
	local coin = B.part(m, "CashCoin", Vector3.new(0.6, 3.6, 3.6), at(MX, 11.2, 0) * CFrame.Angles(0, math.rad(90), 0), GOLD,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic })
	surfaceText(coin, Enum.NormalId.Right, "$", Color3.fromRGB(255, 250, 220), 25, Color3.fromRGB(150, 100, 10))
	surfaceText(coin, Enum.NormalId.Left, "$", Color3.fromRGB(255, 250, 220), 25, Color3.fromRGB(150, 100, 10))
	for _, x in ipairs({ MX - 1.9, MX + 1.9 }) do
		cylY(m, "CashPipe", 1.6, 0.8, at(x, 9.6, 2.0), STEEL, { Material = Enum.Material.SmoothPlastic })
		cylY(m, "CashPipeCap", 0.3, 1.0, at(x, 10.55, 2.0), DARK, { Material = Enum.Material.SmoothPlastic })
	end
	for _, x in ipairs({ MX - 2.55, MX + 2.55 }) do
		B.part(m, "CashLight", Vector3.new(0.7, 0.7, 0.7), at(x, 9.15, -2.55), Color3.fromRGB(120, 255, 120), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	end
	-- front: screen on the upper storey, "$" plate and bill slot on the lower one
	local screen = P("CashScreen", Vector3.new(4.4, 1.7, 0.15), Vector3.new(MX, 6.9, -(MW - 1) / 2 - 0.075), Color3.fromRGB(20, 30, 25), SMOOTH)
	surfaceText(screen, Enum.NormalId.Front, "CASH", Color3.fromRGB(120, 255, 140), 40, Color3.fromRGB(10, 60, 20))
	local sign = P("CashSign", Vector3.new(3.6, 2.0, 0.15), Vector3.new(MX, 3.55, -MW / 2 - 0.075), Color3.fromRGB(30, 110, 55), SMOOTH)
	surfaceText(sign, Enum.NormalId.Front, "$", GOLD, 60, Color3.fromRGB(20, 60, 30))
	P("BillSlot", Vector3.new(3.6, 0.5, 0.1), Vector3.new(MX, 1.6, -MW / 2 - 0.05), DARK, SMOOTH)
	-- side intake for the belt (hazard frame around the slot)
	P("CashSlot", Vector3.new(0.1, 1.6, 3.0), Vector3.new(MX - MW / 2 - 0.05, 2.4, 0), DARK, SMOOTH)
	P("IntakeTop", Vector3.new(0.2, 0.3, 4.1), Vector3.new(MX - MW / 2 - 0.1, 3.35, 0), C.Yellow)
	for _, z in ipairs({ -1.95, 1.95 }) do
		P("IntakeSide", Vector3.new(0.2, 1.5, 0.2), Vector3.new(MX - MW / 2 - 0.1, 2.45, z), C.Yellow)
	end
	-- crank on the far side
	B.part(m, "CrankAxle", Vector3.new(0.6, 0.5, 0.5), at(MX + MW / 2 + 0.3, 3.0, 0), DARK, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic })
	B.part(m, "CrankArm", Vector3.new(0.3, 1.6, 0.4), at(MX + MW / 2 + 0.75, 3.55, 0), STEEL, SMOOTH)
	B.part(m, "CrankKnob", Vector3.new(0.7, 0.7, 0.7), at(MX + MW / 2 + 0.75, 4.7, 0), Color3.fromRGB(220, 50, 50), { Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic })
	-- tray in front: bundles of bills and coin stacks
	studsAll(P("CoinTray", Vector3.new(5.0, 0.5, 1.5), Vector3.new(MX, 0.25, -MW / 2 - 0.4 - 0.75), DARK))
	local TZ = -MW / 2 - 0.4 - 0.75
	for k = 1, 3 do
		P("Bill", Vector3.new(1.2, 0.25, 0.7), Vector3.new(MX - 1.4, 0.5 + (k - 0.5) * 0.25, TZ), BILL, SMOOTH)
	end
	for k, x in ipairs({ MX + 0.2, MX + 1.4 }) do
		cylY(m, "CoinStack", 0.45 + k * 0.2, 0.7, at(x, 0.5 + (0.45 + k * 0.2) / 2, TZ), GOLD, { Material = Enum.Material.SmoothPlastic })
	end
	-- floor buttons
	B.scaleMachine(B.machineButton(m, "SpeedButton", at(TX, 0, -9.7), "SPEED UP", Color3.fromRGB(140, 80, 230)), at(TX, 0, -9.7), B.BUTTON_SCALE)
	B.scaleMachine(B.machineButton(m, "CollectButton", at(MX, 0, -9.7), "COLLECT", Color3.fromRGB(60, 175, 90)), at(MX, 0, -9.7), B.BUTTON_SCALE)
	B.smallButton(m, "FinishButton", at(TX - 7.4625, 0, -9.7), "FINISH NOW", B.FINISH_YELLOW) -- right of SPEED UP (seen from the path)
	-- points for the client animation (egg leaves the tower door and rides into the cash machine)
	m:SetAttribute("HopperTop", at(-6.8, 2.4, BZ).Position)
	m:SetAttribute("BeltStart", at(-6.4, 2.35, BZ).Position)
	m:SetAttribute("BeltEnd", at(2.7, 2.35, BZ).Position)
	m:SetAttribute("BeltTop", at(BX, 1.8, BZ).Position)
	m:SetAttribute("BeltLength", BL)
	m:SetAttribute("BeltWidth", 2.8)
	-- v2 (2026-11-30): bigger tower (x1.12) + GLASS COIN MACHINE (dark lego base, glass box full of coins,
	-- green button, coin conveyor + bin) + yard decor. Stored in ServerStorage.Tools.ProcessorUpgrade
	-- in yard-local space; replaces the old green cash machine built above.
	do
		local up = game:GetService("ServerStorage"):FindFirstChild("Tools") and game:GetService("ServerStorage").Tools:FindFirstChild("ProcessorUpgrade")
		if up then
			local OLDN = { CashBase = 1, CashMachine = 1, CashPillar = 1, CashBand = 1, CashUpper = 1, CashTop = 1, CoinStand = 1, CashCoin = 1, CashPipe = 1, CashPipeCap = 1, CashLight = 1, CashSign = 1, BillSlot = 1, CashSlot = 1, IntakeTop = 1, IntakeSide = 1, CrankAxle = 1, CrankArm = 1, CrankKnob = 1, CoinTray = 1, Bill = 1, CoinStack = 1, CashScreen = 1 }
			for _, p in ipairs(m:GetChildren()) do if OLDN[p.Name] then p:Destroy() end end
			local towers = {}
			for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") and (p.Name:sub(1, 5) == "Tower" or p.Name == "Board" or p.Name == "BoardFrame") then table.insert(towers, p) end end
			local refs = up.Tower:GetChildren()
			-- match each tower part to its scaled reference by name + unscaled size order
			local used = {}
			for _, p in ipairs(towers) do
				local rel = cf:ToObjectSpace(p.CFrame).Position
				local want = Vector3.new(-11.8 + (rel.X + 11.25) * 1.12, rel.Y * 1.12, rel.Z * 1.12)
				for _, r in ipairs(refs) do
					if not used[r] and r.Name == p.Name and (r.Value.Position - want).Magnitude < 0.05 then
						used[r] = true; p.Size = r:GetAttribute("Size"); p.CFrame = cf * r.Value; break
					end
				end
			end
			for _, c in ipairs(up:GetChildren()) do
				if c.Name ~= "Tower" then
					local k = c:Clone()
					for _, p in ipairs(k:IsA("BasePart") and { k } or k:GetDescendants()) do if p:IsA("BasePart") then p.CFrame = cf * p.CFrame end end
					k.Parent = m
				end
			end
		end
	end
	m:SetAttribute("Scale", 1)
	return m
end

-- SHOP DEPOSIT: flat floor mats (stepped on like the other buttons, but they look like a painted area):
-- one colour with highlighted edges (dark outline, light inner rim) and the title floating above.
-- DEPOSIT EGGS in the middle of the shop front, x2 EGGS (small) on the left of the shop in the same row.
local function flatMat(parent, name, cf, w, d, fill, title, titleSize)
	local m = B.model(parent, name)
	local edge = fill:Lerp(Color3.fromRGB(60, 40, 15), 0.5)
	local rim = fill:Lerp(Color3.new(1, 1, 1), 0.4)
	B.part(m, "Base", Vector3.new(w + 0.5, 0.1, d + 0.5), cf * CFrame.new(0, 0.05, 0), edge, SMOOTH)
	B.part(m, "Rim", Vector3.new(w, 0.08, d), cf * CFrame.new(0, 0.14, 0), rim, SMOOTH)
	local pad = B.part(m, "Pad", Vector3.new(w - 0.7, 0.08, d - 0.7), cf * CFrame.new(0, 0.22, 0), fill, SMOOTH)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Title"
	bb.Size = UDim2.new(math.max(4, w * 0.75), 0, 3.2, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.0, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "TextLabel"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextSize = titleSize
	t.Text = title
	t.TextColor3 = Color3.fromRGB(255, 240, 215)
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(70, 45, 25); st.Parent = t
	t.Parent = bb
	bb.Parent = pad
	return m, pad
end

B.BUTTON_YELLOW = Color3.fromRGB(255, 244, 0) -- the yellow of the reference picture (FINISH NOW buttons, DEPOSIT area)
B.BUTTON_YELLOW_BASE = Color3.fromRGB(110, 72, 50)

local function floatTitle(pad, w, title, titleSize, height)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Title"
	bb.Size = UDim2.new(math.max(4, w * 0.75), 0, 3.2, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, height or 3.0, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "TextLabel"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextSize = titleSize
	t.Text = title
	t.TextColor3 = Color3.fromRGB(255, 240, 215)
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(70, 45, 25); st.Parent = t
	t.Parent = bb
	bb.Parent = pad
end

-- DEPOSIT EGGS area: not a button, just a flat yellow rectangle with lighter edges, everything at the same
-- height; it does not move or change colour when stepped on (Pad attribute Static), it only deposits.
local function depositArea(parent, name, cf, w, d, title)
	local m = B.model(parent, name)
	local T, E = 0.25, 0.6
	local edge = B.BUTTON_YELLOW:Lerp(Color3.new(1, 1, 1), 0.55)
	local pad = B.part(m, "Pad", Vector3.new(w - 2 * E, T, d - 2 * E), cf * CFrame.new(0, T / 2, 0), B.BUTTON_YELLOW, SMOOTH)
	pad:SetAttribute("Static", true)
	for _, sx in ipairs({ -1, 1 }) do
		B.part(m, "Edge", Vector3.new(E, T, d), cf * CFrame.new(sx * (w / 2 - E / 2), T / 2, 0), edge, SMOOTH)
		B.part(m, "Edge", Vector3.new(w - 2 * E, T, E), cf * CFrame.new(0, T / 2, sx * (d / 2 - E / 2)), edge, SMOOTH)
	end
	local B2 = 0.5
	for _, sx in ipairs({ -1, 1 }) do
		B.part(m, "Border", Vector3.new(B2, T, d + 2 * B2), cf * CFrame.new(sx * (w / 2 + B2 / 2), T / 2, 0), B.BUTTON_YELLOW_BASE, SMOOTH)
		B.part(m, "Border", Vector3.new(w, T, B2), cf * CFrame.new(0, T / 2, sx * (d / 2 + B2 / 2)), B.BUTTON_YELLOW_BASE, SMOOTH)
	end
	floatTitle(pad, w, title, 30)
	return m, pad
end

-- small yellow LEGO button (studs on top, brown base) like the reference picture; size of the x2 EGGS mat
function B.studButton(parent, name, cf, title, size)
	local m = B.model(parent, name)
	local w = size or 3.8
	B.part(m, "Base", Vector3.new(w + 0.5, 0.3, w + 0.5), cf * CFrame.new(0, 0.15, 0), B.BUTTON_YELLOW_BASE, SMOOTH)
	local pad = B.part(m, "Pad", Vector3.new(w, 0.5, w), cf * CFrame.new(0, 0.55, 0), B.BUTTON_YELLOW)
	pad.Material = Enum.Material.Plastic
	pad.TopSurface = Enum.SurfaceType.Studs
	floatTitle(pad, w, title, 20, 3.2)
	return m, pad
end

-- DEPOSIT EGGS aura: a soft yellow glow on the mat (top face) that fades in and out, + a few sparkles going up.
-- Off by default; the client switches it on for the player's OWN mat while they carry eggs (GameClient).
function B.depositAura(pad)
	local old = pad:FindFirstChild("DepositAura"); if old then old:Destroy() end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "DepositAura"
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = 2.5
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.Enabled = false
	local cg = Instance.new("CanvasGroup")
	cg.Name = "Glow"
	cg.Size = UDim2.fromScale(1, 1)
	cg.BackgroundTransparency = 1
	cg.GroupTransparency = 0.3
	cg.Parent = sg
	local function edge(pos, size, rot)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = pos
		f.Size = size
		f.BackgroundColor3 = Color3.fromRGB(255, 250, 185)
		local g = Instance.new("UIGradient")
		g.Rotation = rot -- bright at the edge, fading towards the middle of the mat
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		f.Parent = cg
	end
	edge(UDim2.fromScale(0.5, 0.11), UDim2.fromScale(1, 0.22), 90)
	edge(UDim2.fromScale(0.5, 0.89), UDim2.fromScale(1, 0.22), -90)
	edge(UDim2.fromScale(0.055, 0.5), UDim2.fromScale(0.11, 1), 0)
	edge(UDim2.fromScale(0.945, 0.5), UDim2.fromScale(0.11, 1), 180)
	sg.Parent = pad
	local old2 = pad:FindFirstChild("DepositSparkles"); if old2 then old2:Destroy() end
	local e = Instance.new("ParticleEmitter")
	e.Name = "DepositSparkles"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 250, 170), Color3.fromRGB(255, 210, 60))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.3)
	e.Speed = NumberRange.new(1.5, 2.5)
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(10, 10)
	e.Rate = 12
	e.Enabled = false
	e.Parent = pad
end

function B.shopDeposit(parent, depositCf, x2Cf)
	local m = B.model(parent, "ShopButtons")
	depositArea(m, "DepositButton", depositCf, 12, 6.6, "Deposit Eggs")
	local dpad = m.DepositButton:FindFirstChild("Pad")
	if dpad then B.depositAura(dpad) end
	flatMat(m, "DepositX2", x2Cf, 3.8, 3.8, Color3.fromRGB(185, 55, 145), "x2 Eggs", 20)
	return m
end

-- scales a machine model built at `cf` and puts its Base back exactly on cf (ground point)
-- 3/4-size floor button (FINISH NOW): same frame and the same heights as the normal buttons
-- (dark studded base 0.2625 high, studded pad 0.35 high), 3/4 of their width
B.FINISH_YELLOW = Color3.fromRGB(230, 185, 0)
function B.smallButton(parent, name, cf, text, color)
	local m = B.model(parent, name)
	local base = B.part(m, "Base", Vector3.new(4.725, 0.2625, 4.725), cf * CFrame.new(0, 0.13125, 0), C.StoneDark)
	base.TopSurface = Enum.SurfaceType.Studs
	local pad = B.part(m, "Pad", Vector3.new(3.675, 0.35, 3.675), cf * CFrame.new(0, 0.2625 + 0.175, 0) * CFrame.Angles(0, math.rad(90), 0), color, SMOOTH)
	pad.TopSurface = Enum.SurfaceType.Studs
	surfaceText(pad, Enum.NormalId.Top, text, Color3.new(1, 1, 1), 50, color:Lerp(Color3.new(0, 0, 0), 0.55))
	local label = pad:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
	label.TextScaled = false
	label.TextWrapped = true
	label.TextSize = 28
	return m, pad
end

function B.scaleMachine(m, cf, s)
	m:ScaleTo(s)
	local base = m:FindFirstChild("Base")
	local want = cf * Vector3.new(0, base.Size.Y / 2, 0)
	m:PivotTo(m:GetPivot() + (want - base.Position))
	return m
end

-- small wooden crate (farm decoration)
function B.woodCrate(parent, pos, s)
	s = s or 1
	local m = B.model(parent, "DuckCrate")
	local yaw = CFrame.Angles(0, math.random() * math.pi, 0)
	local function at(h) return CFrame.new(pos.X, B.GROUND + h, pos.Z) * yaw end
	B.part(m, "Box", Vector3.new(1.8, 1.2, 1.8) * s, at(0.6 * s), C.WoodLight)
	B.part(m, "Rim", Vector3.new(1.9, 0.2, 1.9) * s, at(1.07 * s), C.WoodDark)
	B.part(m, "Rim", Vector3.new(1.9, 0.2, 1.9) * s, at(0.13 * s), C.WoodDark)
	return m
end

-- INCUBATOR: warm wooden/orange machine with a glass chamber (hollow panes) around an egg on a heating
-- plate, copper pipes and a small control box. ~7.4 x 6 studs, 5.5 tall. "EggSpot" marks the egg centre.
function B.incubator(parent, cf)
	local m = B.model(parent, "Incubator")
	local ORANGE = Color3.fromRGB(230, 140, 60)
	local COPPER = Color3.fromRGB(200, 115, 60)
	local GLASS = { Transparency = 0.6, Material = Enum.Material.Glass, CanCollide = true, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
	local glassColor = Color3.fromRGB(210, 235, 255)
	local function P(name, size, pos, color, extra) return B.part(m, name, size, cf * CFrame.new(pos), color, extra) end
	P("Base", Vector3.new(7.4, 0.5, 6.0), Vector3.new(0, 0.25, 0), C.WoodDark)
	P("Stand", Vector3.new(3.8, 1.0, 3.8), Vector3.new(0, 1.0, -0.4), ORANGE)
	P("HeatPlate", Vector3.new(3.0, 0.1, 3.0), Vector3.new(0, 1.55, -0.4), Color3.fromRGB(255, 150, 60), { Material = Enum.Material.Neon })
	-- glass chamber: 4 thin panes (hollow, so the egg inside is never inside a solid part)
	P("GlassFront", Vector3.new(3.24, 3.0, 0.12), Vector3.new(0, 3.1, -1.96), glassColor, GLASS)
	P("GlassBack", Vector3.new(3.24, 3.0, 0.12), Vector3.new(0, 3.1, 1.16), glassColor, GLASS)
	P("GlassSide", Vector3.new(0.12, 3.0, 3.0), Vector3.new(-1.56, 3.1, -0.4), glassColor, GLASS)
	P("GlassSide", Vector3.new(0.12, 3.0, 3.0), Vector3.new(1.56, 3.1, -0.4), glassColor, GLASS)
	P("Cap", Vector3.new(3.6, 0.4, 3.6), Vector3.new(0, 4.8, -0.4), COPPER)
	P("CapKnob", Vector3.new(1.6, 0.5, 1.6), Vector3.new(0, 5.25, -0.4), ORANGE)
	local bulb = P("HeatBulb", Vector3.new(0.6, 0.15, 0.6), Vector3.new(0, 4.525, -0.4), Color3.fromRGB(255, 170, 80), { Material = Enum.Material.Neon, CanCollide = false })
	local wl = Instance.new("PointLight"); wl.Color = Color3.fromRGB(255, 170, 90); wl.Brightness = 0.6; wl.Range = 7; wl.Shadows = false; wl.Parent = bulb
	P("EggSpot", Vector3.new(0.2, 0.2, 0.2), Vector3.new(0, 1.6 + 0.72, -0.4), C.Cream,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	-- copper pipes behind the chamber and a control box
	for _, sx in ipairs({ -1, 1 }) do
		cylY(m, "Pipe", 4.7, 0.45, cf * CFrame.new(sx * 2.6, 2.85, 1.6), COPPER)
	end
	B.part(m, "PipeTop", Vector3.new(5.65, 0.45, 0.45), cf * CFrame.new(0, 5.425, 1.6), COPPER, { Shape = Enum.PartType.Cylinder })
	-- small chimney standing on the top pipe
	cylY(m, "Chimney", 1.0, 0.5, cf * CFrame.new(0, 6.15, 1.6), Color3.fromRGB(110, 110, 120))
	P("ChimneyCap", Vector3.new(0.7, 0.2, 0.7), Vector3.new(0, 6.75, 1.6), Color3.fromRGB(70, 72, 80))
	P("ControlBox", Vector3.new(0.8, 1.2, 1.2), Vector3.new(3.1, 1.1, -1.4), Color3.fromRGB(70, 72, 80))
	P("Dial", Vector3.new(0.06, 0.3, 0.3), Vector3.new(3.03, 1.35, -2.03), C.Cream, SMOOTH).Size = Vector3.new(0.3, 0.3, 0.06)
	P("Lamp", Vector3.new(0.25, 0.25, 0.06), Vector3.new(3.1, 0.85, -2.03), Color3.fromRGB(255, 80, 60), { Material = Enum.Material.Neon })
	-- status text (shown by the server while an egg is incubating)
	local anchor = P("StatusAnchor", Vector3.new(0.2, 0.2, 0.2), Vector3.new(0, 6.6, -0.4), C.Cream,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local bb = Instance.new("BillboardGui")
	bb.Name = "Status"
	bb.Size = UDim2.fromScale(6, 1.4)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 60
	bb.Enabled = false
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 140)
	t.Text = ""
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(80, 40, 10); st.Parent = t
	t.Parent = bb
	bb.Parent = anchor
	return m
end

function B.egg(parent, cf, color, s)
	s = s or 1
	return B.part(parent, "DecoEgg", Vector3.new(0.6, 0.8, 0.6) * s, cf, color, { CanCollide = false })
end

function B.miniDuck(parent, cf, level, scale)
	local Config = B.shared("DuckConfig")
	local d = game.ReplicatedStorage.Assets.DuckTemplate:Clone()
	Config.paintDuck(d, level)
	d:ScaleTo(scale)
	d:PivotTo(cf)
	d.Name = "MiniDuck"
	d.Parent = parent
	return d
end

function B.eggNest(parent, pos)
	local m = B.model(parent, "EggNest")
	local straw = Color3.fromRGB(200, 160, 90)
	B.part(m, "Straw", Vector3.new(2.4, 0.3, 2.4), onGround(pos, 0.15), straw)
	for k = 0, 7 do
		local a = k * math.pi / 4
		B.part(m, "Twig", Vector3.new(0.5, 0.5, 1.0), onGround(pos, 0.55) * CFrame.Angles(0, -a, 0) * CFrame.new(1.25, 0, 0), C.Wood)
	end
	local Config = B.shared("DuckConfig")
	for k, o in ipairs({ Vector3.new(-0.45, 0, -0.25), Vector3.new(0.45, 0, -0.15), Vector3.new(0, 0, 0.55) }) do
		B.egg(m, onGround(pos, 0.7) * CFrame.new(o) * yaw(), Config.eggColor(({ 1, 2, 5 })[k]))
	end
	return m
end

-- Island "king duck" statue: same model and size as before, no crown, painted in the
-- island's own colour (colors = { primary = Color3, secondary = Color3 })
function B.duckStatue(parent, pos, facing, colors, baseY)
	local m = B.model(parent, "DuckStatue")
	local y0 = baseY or B.GROUND
	B.part(m, "Plinth", Vector3.new(3, 1.4, 3), CFrame.new(pos.X, y0 + 0.7, pos.Z), C.Stone)
	B.part(m, "PlinthTop", Vector3.new(2.4, 0.4, 2.4), CFrame.new(pos.X, y0 + 1.6, pos.Z), C.StoneDark)
	local p0 = Vector3.new(pos.X, y0 + 1.8, pos.Z)
	local duck = B.miniDuck(m, CFrame.lookAt(p0, p0 + flat(facing)), colors and 1 or 10, 0.85)
	if colors then
		for _, p in ipairs(duck:GetDescendants()) do
			if p:IsA("BasePart") then
				local role = p:GetAttribute("Role")
				if role == "Primary" or role == "Head" then p.Color = colors.primary end
				if role == "Secondary" then p.Color = colors.secondary end
			end
		end
		duck:SetAttribute("IslandColor", colors.primary)
	end
	return m
end

-- Exhibition of EVERY duck tier (Config.Levels) with its product: two aisles, 4 columns x ceil(N / 4) rows
-- (43 ducks: 11 rows, 4.8 apart; up to 32 ducks: 8 rows, 5.5 apart). Column 1 (left wall) = the first rows' worth
-- of tiers, then column 2, 3, 4. The gallery ends 39 studs behind the entrance (the island fence is at ~40).
-- Each pedestal shows the duck facing its aisle, its egg on a small stand and the name on the pedestal.
-- cf = centre of the entrance end on the ground; the gallery goes back along +Z, the entrance faces -Z.
function B.duckGallery(parent, cf)
	local O = B.shared("DuckOutfits")
	local Config = B.shared("DuckConfig")
	local E = B.shared("EggModels")
	local g = B.model(parent, "DuckGallery")
	local function P(n, size, pos, color, extra) return B.part(g, n, size, cf * CFrame.new(pos), color, extra) end
	local ROWS, Z0 = math.max(8, math.ceil(#Config.Levels / 4)), -12
	local DZ = (ROWS <= 8) and 5.5 or 4.8
	local PED_D = (ROWS <= 8) and 4.6 or 4.4
	local zEnd = Z0 + (ROWS - 1) * DZ + PED_D / 2 + 0.7
	local floorLen, floorMid = zEnd + 15, (zEnd - 15) / 2
	P("Floor", Vector3.new(26, 0.4, floorLen), Vector3.new(0, 0.2, floorMid), C.TileA)
	for _, x in ipairs({ -7, 7 }) do P("Aisle", Vector3.new(4.6, 0.1, floorLen), Vector3.new(x, 0.45, floorMid), C.TileB, SMOOTH) end
	local COLUMNS = { { x = -11, face = 1 }, { x = -3, face = -1 }, { x = 3, face = 1 }, { x = 11, face = -1 } }
	for level, info in ipairs(Config.Levels) do
		local col = COLUMNS[math.floor((level - 1) / ROWS) + 1]
		if not col then break end
		local z = Z0 + ((level - 1) % ROWS) * DZ
		local pcf = cf * CFrame.new(col.x, 0, z)
		local ped = B.part(g, "Pedestal", Vector3.new(3.4, 1.4, PED_D), pcf * CFrame.new(0, 1.1, 0), C.Stone)
		B.part(g, "PedestalCap", Vector3.new(3.6, 0.3, PED_D + 0.2), pcf * CFrame.new(0, 1.95, 0), C.Yellow)
		-- duck faces the aisle; its body bottom (0.2 above the pivot) rests on the cap
		local base = (pcf * CFrame.new(0, 2.1 - 0.2, -0.9)).Position
		local look = cf:VectorToWorldSpace(Vector3.new(col.face, 0, 0))
		local d = O.buildLevel(level, CFrame.lookAt(base, base + look), 1)
		d:SetAttribute("DisplayName", info.name)
		-- stand it on the cap by its LOWEST block (feet, pots, tentacles ... never sink into the pedestal)
		local capTop = (pcf * CFrame.new(0, 2.1, 0)).Position.Y
		local low = math.huge
		for _, p in ipairs(d:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local hs = p.Size / 2
				local ex = math.abs(p.CFrame.RightVector.Y) * hs.X + math.abs(p.CFrame.UpVector.Y) * hs.Y + math.abs(p.CFrame.LookVector.Y) * hs.Z
				low = math.min(low, p.Position.Y - ex)
			end
		end
		d:PivotTo(d:GetPivot() + Vector3.new(0, capTop + 0.01 - low, 0))
		d.Parent = g
		-- its product on a little stand next to it
		local stand = B.part(g, "EggStand", Vector3.new(0.9, 0.3, 0.9), pcf * CFrame.new(0, 2.25, 1.5), C.WoodLight, SMOOTH)
		local egg = E.build(info.egg, pcf * CFrame.new(0, 2.4 + 0.45 * 1.3, 1.5), 1.3)
		egg.Name = "GalleryEgg"
		egg.Parent = g
		-- if the product touches something the duck holds (a pan, a staff ...), the duck steps back a little
		-- (boxes compared in the pedestal's frame: every visible block of the duck against the product and its stand)
		local function box(p)
			local c = pcf:ToObjectSpace(p.CFrame)
			local hs = p.Size / 2
			local r, u, l = c.RightVector, c.UpVector, c.LookVector
			local ext = Vector3.new(
				math.abs(r.X) * hs.X + math.abs(u.X) * hs.Y + math.abs(l.X) * hs.Z,
				math.abs(r.Y) * hs.X + math.abs(u.Y) * hs.Y + math.abs(l.Y) * hs.Z,
				math.abs(r.Z) * hs.X + math.abs(u.Z) * hs.Y + math.abs(l.Z) * hs.Z)
			return c.Position - ext, c.Position + ext
		end
		local function touching()
			local shown = { stand }
			for _, q in ipairs(egg:GetDescendants()) do if q:IsA("BasePart") and q.Transparency < 1 then table.insert(shown, q) end end
			for _, p in ipairs(d:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 1 then
					local a0, a1 = box(p)
					for _, q in ipairs(shown) do
						local b0, b1 = box(q)
						if a0.X < b1.X and b0.X < a1.X and a0.Y < b1.Y and b0.Y < a1.Y and a0.Z < b1.Z and b0.Z < a1.Z then return true end
					end
				end
			end
			return false
		end
		if touching() then -- a smaller product at the very end of the pedestal ...
			egg:Destroy()
			stand.CFrame = pcf * CFrame.new(0, 2.25, PED_D / 2 - 0.45)
			egg = E.build(info.egg, pcf * CFrame.new(0, 2.4 + 0.45, PED_D / 2 - 0.45), 1)
			egg.Name = "GalleryEgg"
			egg.Parent = g
			for _ = 1, 2 do -- ... and the duck steps back a little if it still touches
				if not touching() then break end
				d:PivotTo(d:GetPivot() + pcf:VectorToWorldSpace(Vector3.new(0, 0, -0.15)))
			end
		end
		-- name (and tier) on the pedestal side facing the aisle
		local sg = Instance.new("SurfaceGui")
		sg.Face = (col.face == 1) and Enum.NormalId.Right or Enum.NormalId.Left
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0.2
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = "#" .. level .. "  " .. info.name
		t.TextColor3 = Color3.fromRGB(255, 255, 255)
		local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(60, 50, 40); st.Parent = t
		local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0.2, 0); pad.PaddingBottom = UDim.new(0.2, 0); pad.PaddingLeft = UDim.new(0.05, 0); pad.PaddingRight = UDim.new(0.05, 0); pad.Parent = t
		t.Parent = sg
		sg.Parent = ped
	end
	-- entrance arch with the gallery name
	for _, x in ipairs({ -12.5, 12.5 }) do
		P("ArchPost", Vector3.new(0.8, 6, 0.8), Vector3.new(x, 3.4, -15.5), C.WoodDark)
	end
	P("ArchBeam", Vector3.new(26.6, 0.8, 0.8), Vector3.new(0, 6.8, -15.5), C.Wood)
	local sign = P("ArchSign", Vector3.new(12, 1.6, 0.3), Vector3.new(0, 8.0, -15.5), C.WoodDark, SMOOTH)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "DUCK GALLERY"
	t.TextColor3 = C.Yellow
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(60, 35, 20); st.Parent = t
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0.15, 0); pad.PaddingBottom = UDim.new(0.15, 0); pad.Parent = t
	t.Parent = sg
	sg.Parent = sign
	return g
end

function B.duckFamily(parent, pos, dir)
	local m = B.model(parent, "DuckFamily")
	dir = flat(dir).Unit
	local p0 = Vector3.new(pos.X, B.GROUND, pos.Z)
	local mom = B.miniDuck(m, CFrame.lookAt(p0, p0 + dir), 2, 0.9)
	mom:SetAttribute("DecoBob", 1)
	for i = 1, 3 do
		-- mum is ~4.4 long, ducklings ~2 long: keep a small gap between all of them
		local p = p0 - dir * (3.7 + (i - 1) * 2.4)
		local baby = B.miniDuck(m, CFrame.lookAt(p, p + dir), 1, 0.4)
		baby:SetAttribute("DecoBob", 1.6)
	end
	return m
end

function B.giantEgg(parent, pos)
	local m = B.model(parent, "GiantEgg")
	local layers = { { 1.6, 0.6 }, { 2.2, 0.8 }, { 2.4, 1.0 }, { 2.2, 0.8 }, { 1.8, 0.6 }, { 1.2, 0.5 } }
	local y = B.GROUND
	B.part(m, "Base", Vector3.new(2.8, 0.4, 2.8), onGround(pos, 0.2), C.Grass)
	y += 0.4
	for _, l in ipairs(layers) do
		B.part(m, "Shell", Vector3.new(l[1], l[2], l[1]), CFrame.new(pos.X, y + l[2] / 2, pos.Z), C.Cream)
		y += l[2]
	end
	for _, s in ipairs({ { Vector3.new(1.2, 1.8, 0.2), Color3.fromRGB(80, 170, 255) }, { Vector3.new(-0.5, 2.6, 1.05), Color3.fromRGB(255, 140, 200) }, { Vector3.new(0.3, 3.3, -0.9), Color3.fromRGB(255, 205, 40) } }) do
		B.part(m, "Spot", Vector3.new(0.5, 0.5, 0.5), CFrame.new(pos.X + s[1].X, B.GROUND + s[1].Y, pos.Z + s[1].Z), s[2])
	end
	return m
end

function B.bench(parent, pos, facing)
	local m = B.model(parent, "Bench")
	local f = flat(facing).Unit
	local cf = CFrame.lookAt(Vector3.new(pos.X, B.GROUND, pos.Z), Vector3.new(pos.X, B.GROUND, pos.Z) + f)
	B.part(m, "Seat", Vector3.new(4, 0.4, 1.4), cf * CFrame.new(0, 1.4, 0), C.Wood)
	for _, x in ipairs({ -1.6, 1.6 }) do
		B.part(m, "Leg", Vector3.new(0.4, 1.2, 1.2), cf * CFrame.new(x, 0.6, 0), C.WoodDark)
		B.part(m, "BackPost", Vector3.new(0.3, 1.3, 0.3), cf * CFrame.new(x, 2.25, 0.55), C.WoodDark)
	end
	B.part(m, "Back", Vector3.new(4, 0.8, 0.25), cf * CFrame.new(0, 2.5, 0.83), C.Wood)
	return m
end

function B.signpost(parent, pos, facing)
	local m = B.model(parent, "Signpost")
	local f = flat(facing).Unit
	local cf = CFrame.lookAt(Vector3.new(pos.X, B.GROUND, pos.Z), Vector3.new(pos.X, B.GROUND, pos.Z) + f)
	B.part(m, "Post", Vector3.new(0.5, 4, 0.5), cf * CFrame.new(0, 2, 0), C.WoodDark)
	B.part(m, "Board", Vector3.new(2.8, 1.1, 0.3), cf * CFrame.new(0, 3.3, -0.4), C.WoodLight)
	B.part(m, "Icon", Vector3.new(0.7, 0.6, 0.1), cf * CFrame.new(0, 3.3, -0.6), C.Yellow, SMOOTH)
	B.part(m, "IconBeak", Vector3.new(0.3, 0.2, 0.1), cf * CFrame.new(-0.5, 3.35, -0.6), Color3.fromRGB(255, 120, 20), SMOOTH)
	return m
end

function B.sparkles(part, color, rate)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkles"
	e.Rate = rate or 2
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(color or Color3.fromRGB(255, 240, 160))
	e.LightEmission = 0.6
	e.Parent = part
	return e
end

return B
