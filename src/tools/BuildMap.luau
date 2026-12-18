-- Duck Evolution - map builder entry point (edit-time tool)
-- Usage (command bar / assistant): require(game.ServerStorage.Tools.BuildMap:Clone()).run()
-- Rebuilds islands, bridges, lakes, chutes and decoration from scratch.
local M = {}

function M.run()
	local tools = game.ServerStorage.Tools:Clone()
	local B = require(tools.SceneBuilder)
	local S = require(tools.StallBuilder)
	-- fresh copy of ReplicatedStorage.Shared so edited modules are used (require() caches modules)
	local oldCopy = game.ReplicatedStorage:FindFirstChild("Shared_Build")
	if oldCopy then oldCopy:Destroy() end
	local sharedCopy = game.ReplicatedStorage.Shared:Clone()
	sharedCopy.Name = "Shared_Build"
	sharedCopy.Parent = game.ReplicatedStorage
	B.SharedFolder = sharedCopy
	local C = B.C
	local G = B.GROUND
	local flat = B.flat
	local Y = Vector3.yAxis

	local CENTRAL_A = 95        -- central hexagon apothem (edge distance)
	local RING = 192            -- player island centre distance
	local ISLAND_A = 82         -- player dodecagon apothem (bigger: the shop and the egg processor stand side by side)
	local BRIDGE_W = 12
	local R0, R1 = CENTRAL_A, RING - ISLAND_A   -- bridge ends (both are straight island edges)

	-- lake / chute layout (lake-local x = right, z = towards the bridge)
	local WT = G + 0.4                          -- water surface
	local LILY_TOP = WT + 0.2
	local LAKE_BACK = 34                        -- lake centre is 26 studs behind the island centre (room for the BUY plaza in front)
	local LAKE_HX, LAKE_HZ, LAKE_RC, RIM_W = 32, 36, 10, 3 -- half width / half length (longer: bigger ducks)
	local ROWS_Z = { 21, 11.5, 2, -7.5, -17, -26.5 }
	local DUCK_X = { 7, 14.5, 22 }
	local CHUTE_OFF = 4.3
	local MAIN_FRONT, MAIN_BACK = 30.5, -34
	local function hb(z) return WT + 0.25 + 0.02 * (MAIN_FRONT - z) end   -- main chute floor bottom
	local function mainWallTop(z) return hb(z) + 0.3 + 0.8 end

	math.randomseed(4242)

	for _, n in ipairs({ "PlayerIsland1", "PlayerIsland2", "PlayerIsland3", "PlayerIsland4", "PlayerIsland5", "PlayerIsland6", "CentralIsland", "Bridges", "SpawnLocation" }) do
		local o = workspace:FindFirstChild(n)
		if o then o:Destroy() end
	end
	workspace.Terrain:Clear()
	task.wait()
	workspace.Terrain:FillBlock(CFrame.new(0, -10, 0), Vector3.new(1024, 12, 1024), Enum.Material.Water) -- ocean only
	-- the ocean is solid: ONE invisible collision slab whose top is exactly the water surface (y -4),
	-- so players walk on the water instead of swimming (the terrain water keeps its look)
	local oldOcean = workspace:FindFirstChild("OceanSurface")
	if oldOcean then oldOcean:Destroy() end
	B.part(workspace, "OceanSurface", Vector3.new(2048, 1, 2048), CFrame.new(0, -4.5, 0), C.Water,
		{ Transparency = 1, CanCollide = true, CanTouch = false, CastShadow = false })

	local spokes = {}
	for i = 1, 6 do
		local a = math.rad((i - 1) * 60)
		spokes[i] = Vector3.new(math.cos(a), 0, math.sin(a))
	end

	local function edgeOpenings(verts, center, dirs)
		local open = {}
		for k = 1, #verts do
			local mid = flat((verts[k] + verts[k % #verts + 1]) / 2 - center).Unit
			for _, d in ipairs(dirs) do
				if mid:Dot(d) > 0.999 then open[k] = true end
			end
		end
		return open
	end

	local function ground(m, center, apothem, n, normal0, bandW)
		local inner = B.regularPolygon(center, apothem - bandW, n, normal0)
		local outer, normals = B.regularPolygon(center, apothem, n, normal0)
		local g = B.model(m, "Ground")
		B.alignedPolygon(g, "Grass", inner, normal0, G - 1, G, C.Grass, true) -- one stud direction over the whole island
		B.ring(g, "GrassEdge", inner, outer, G - 1, G, C.GrassDark, true)
		B.regularFan(g, "Dirt", center, outer, -6, G - 1, C.Dirt, false)
		B.regularFan(g, "Rock", center, outer, -14, -6, C.StoneDark, false)
		return outer, normals
	end

	------------------------------------------------------------
	-- CENTRAL ISLAND (hexagon)
	------------------------------------------------------------
	do
		local m = Instance.new("Model")
		m.Name = "CentralIsland"
		local center = Vector3.zero
		local _, hexNormals = ground(m, center, CENTRAL_A, 6, spokes[1], 3)

		-- plaza: concentric hexagon bands (smooth stone) + raised border
		local plaza = B.model(m, "Plaza")
		local h15 = B.regularPolygon(center, 15, 6, spokes[1])
		local h19 = B.regularPolygon(center, 19, 6, spokes[1])
		local h22 = B.regularPolygon(center, 22, 6, spokes[1])
		local h245 = B.regularPolygon(center, 24.5, 6, spokes[1])
		B.regularFan(plaza, "Paving", center, h15, G, G + 0.2, C.TileA, false)
		B.ring(plaza, "PavingRing", h15, h19, G, G + 0.2, C.TileB, false)
		B.ring(plaza, "Paving", h19, h22, G, G + 0.2, C.TileA, false)
		B.ring(plaza, "Border", h22, h245, G, G + 0.3, C.Curb, true)

		-- stone avenues from the plaza to every bridge: 3 tiles wide, chequered, with curbs
		for i, s in ipairs(spokes) do
			local av = B.model(m, "Avenue" .. i)
			local right = s:Cross(Y)
			local L = CENTRAL_A - 24.5
			local rows = 18
			local pitch = L / rows
			for row = 0, rows - 1 do
				for col = -1, 1 do
					local c = s * (24.5 + pitch * (row + 0.5)) + right * (col * 4)
					B.flatRect(av, "Tile", c, right, 4, pitch, G, G + 0.2, (row + col) % 2 == 0 and C.TileA or C.TileB, B.SMOOTH)
				end
			end
			for _, sd in ipairs({ -1, 1 }) do
				B.flatRect(av, "Curb", s * (24.5 + L / 2) + right * sd * 6.5, right, 1, L, G, G + 0.3, C.Curb)
			end
		end

		-- fountain: octagonal basin with stone rim and step, a column with a bowl and 8 little
		-- waterfalls, and the big duck sitting flush on a golden plinth (the duck is collidable)
		local f = B.model(m, "Fountain")
		local g0 = G + 0.2
		local function oct(a) return (B.regularPolygon(center, a, 8, spokes[1])) end
		local _, octNormals = B.regularPolygon(center, 1, 8, spokes[1])
		B.ring(f, "Step", oct(11.5), oct(13.5), g0, g0 + 0.6, C.StoneDark, true)
		B.ring(f, "BasinWall", oct(10), oct(11.5), g0, g0 + 2.6, C.Stone, true)
		B.ring(f, "BasinCap", oct(9.7), oct(11.8), g0 + 2.6, g0 + 3.0, C.TileA, true)
		B.regularFan(B.model(f, "BasinWater"), "Water", center, oct(10), g0, g0 + 1.8, C.Water, false, { Reflectance = 0.1 })
		B.regularFan(f, "Column", center, oct(2), g0 + 1.8, g0 + 6.0, C.Stone, false)
		B.regularFan(f, "Bowl", center, oct(5), g0 + 6.0, g0 + 6.6, C.Stone, true)
		B.ring(f, "BowlRim", oct(4.4), oct(5), g0 + 6.6, g0 + 7.2, C.TileA, true)
		B.regularFan(B.model(f, "BowlWater"), "Water", center, oct(4.4), g0 + 6.6, g0 + 7.0, C.Water, false, { Reflectance = 0.1 })
		B.regularFan(f, "UpperColumn", center, oct(1.4), g0 + 7.0, g0 + 9.0, C.Stone, false)
		B.regularFan(f, "Plinth", center, oct(3.4), g0 + 9.0, g0 + 9.8, C.Yellow, true)
		B.ring(f, "PlinthTrim", oct(3.4), oct(3.8), g0 + 9.0, g0 + 9.5, C.StoneDark, true)
		-- waterfalls hanging from the bowl rim into the basin (touching the bowl, not inside it)
		for _, nrm in ipairs(octNormals) do
			B.flatRect(f, "Waterfall", nrm * 5.15, nrm:Cross(Vector3.yAxis), 1.6, 0.3, g0 + 1.8, g0 + 7.2, C.Water,
				{ Transparency = 0.35, CanCollide = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
		end
		-- lily pads and two ducklings floating in the basin
		for k = 0, 3 do
			local a = math.rad(22.5 + k * 90)
			B.part(f, "LilyPad", Vector3.new(0.2, 2, 2), CFrame.new(math.cos(a) * 7.5, g0 + 1.9, math.sin(a) * 7.5) * CFrame.Angles(0, 0, math.rad(90)), C.LilyPad,
				{ Shape = Enum.PartType.Cylinder, CanCollide = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
		end
		for _, deg in ipairs({ 67.5, 247.5 }) do
			local a = math.rad(deg)
			local p = Vector3.new(math.cos(a) * 7.5, g0 + 1.8, math.sin(a) * 7.5)
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			B.miniDuck(f, CFrame.lookAt(p, p + tangent), 1, 0.5):SetAttribute("DecoBob", 1.4)
		end
		-- the big duck: body bottom exactly on the plinth top (template body starts 0.2 above its pivot)
		local DUCK_SCALE = 2.0
		local bigDuck = B.miniDuck(f, CFrame.new(0, g0 + 9.8 - 0.2 * DUCK_SCALE, 0) * CFrame.Angles(0, math.rad(180), 0), 1, DUCK_SCALE)
		bigDuck.Name = "Duck"
		for _, d in ipairs(bigDuck:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = d.Name ~= "Root"
				d.CanQuery = true
			end
		end
		-- night: the giant duck glows softly (a faint warm Highlight + 3 small lights around it) and
		-- a few soft presence lights sit in the basin water. DayNight turns all of it off during the day.
		local hl = Instance.new("Highlight")
		hl.Name = "NightGlow"
		hl.FillColor = Color3.fromRGB(255, 225, 150)
		hl.FillTransparency = 0.74
		hl.OutlineColor = Color3.fromRGB(255, 220, 140)
		hl.OutlineTransparency = 0.7
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Enabled = false
		hl.Parent = bigDuck
		local fglow = B.model(f, "FountainGlow")
		local HIDDEN = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		for k = 0, 2 do
			local a = math.rad(60 + k * 120)
			local h = B.part(fglow, "DuckLightPoint", Vector3.new(0.2, 0.2, 0.2), CFrame.new(math.cos(a) * 4.5, g0 + 12.5, math.sin(a) * 4.5), C.Water, HIDDEN)
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 215, 140); l.Brightness = 1; l.Range = 8; l.Shadows = false; l.Parent = h
		end
		-- two discreet warm lights just outside the basin light the fountain and the plaza right around it
		-- (the engine's lighting saturates quickly: the range, not the brightness, decides how far it spreads)
		for _, deg in ipairs({ 30, 210 }) do
			local a = math.rad(deg)
			local h = B.part(fglow, "PlazaLightPoint", Vector3.new(0.2, 0.2, 0.2), CFrame.new(math.cos(a) * 10, g0 + 6, math.sin(a) * 10), C.Water, HIDDEN)
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 200, 130); l.Brightness = 0.5; l.Range = 15; l.Shadows = false; l.Parent = h
		end

		-- water spray over the bowl and a soft mist over the basin
		local function emitterPart(name, size, y)
			return B.part(f, name, size, CFrame.new(0, y, 0), C.Water, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		end
		local spray = Instance.new("ParticleEmitter")
		spray.Name = "Spray"
		spray.Rate = 14
		spray.Lifetime = NumberRange.new(0.6, 0.9)
		spray.Speed = NumberRange.new(3, 5)
		spray.SpreadAngle = Vector2.new(20, 20)
		spray.EmissionDirection = Enum.NormalId.Top
		spray.Acceleration = Vector3.new(0, -20, 0)
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.08) })
		spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		spray.Color = ColorSequence.new(Color3.fromRGB(190, 230, 255))
		spray.Parent = emitterPart("SprayEmitter", Vector3.new(7, 0.1, 7), g0 + 7.1)
		local mist = spray:Clone()
		mist.Name = "Mist"
		mist.Rate = 6
		mist.Speed = NumberRange.new(0.5, 1.2)
		mist.Acceleration = Vector3.new(0, 0, 0)
		mist.Lifetime = NumberRange.new(1.2, 2)
		mist.Parent = emitterPart("MistEmitter", Vector3.new(16, 0.1, 16), g0 + 1.9)

		-- fence along the hexagon (inset 1), open at the 6 bridges; end posts stand on the curbs
		local fenceVerts = B.regularPolygon(center, CENTRAL_A - 1, 6, spokes[1])
		B.fencePolygon(m, fenceVerts, edgeOpenings(fenceVerts, center, spokes), BRIDGE_W / 2 + 0.5, function(pos)
			for _, s in ipairs(spokes) do
				local along = pos:Dot(s)
				local lat = (flat(pos) - s * along).Magnitude
				if along > 24 and lat > 5.99 and lat < 7.01 then return G + 0.3 end
			end
			return G
		end)

		-- decoration (keeps the middle ring r 33..78 free for leaderboards / future buildings)
		local deco = B.model(m, "Decor")
		local reg = B.newRegistry(function(p, r)
			if not B.insideRegular(p, center, hexNormals, CENTRAL_A, 4 + r) then return false end
			if p.Magnitude < 29.5 + r then return false end
			for _, s in ipairs(spokes) do
				local along = p:Dot(s)
				if along > 0 and (p - s * along).Magnitude < 8 + r then return false end
			end
			return true
		end)
		for _, s in ipairs(spokes) do
			local right = s:Cross(Y)
			for _, along in ipairs({ 45, 75 }) do
				for _, sd in ipairs({ -1, 1 }) do
					local p = s * along + right * sd * 9.5
					B.reserve(reg, p, 4) -- big lamps are the main lights: small lanterns keep away from them
					B.lamp(deco, p)
				end
			end
		end
		local sectors = {}
		for k = 0, 5 do
			local a = math.rad(30 + k * 60)
			sectors[k + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
		end
		-- benches + flower beds facing the fountain at the plaza edge
		for _, d in ipairs(sectors) do
			local right = d:Cross(Y)
			local bp = d * 32
			if B.tryPlace(reg, bp, 2.3) then B.bench(deco, bp, -d) end
			for _, sd in ipairs({ -1, 1 }) do
				local fp = d * 32 + right * sd * 6
				if B.tryPlace(reg, fp, 2.9) then B.flowers(deco, fp, 6) end
			end
		end
		-- 3 leaderboards (visual structures only) around the spawn side + future building zones
		local markers = B.model(m, "Markers")
		local leaderboards = B.model(m, "Leaderboards")
		local galleryCf -- (set below; decorations are kept out of the gallery afterwards)
		local boards = {
			{ "TopContributors", "TOP CONTRIBUTORS" },
			{ "MostEggsCollected", "MOST EGGS COLLECTED" },
			{ "LongestLoginStreak", "LONGEST LOGIN STREAK" },
		}
		for k, d in ipairs(sectors) do
			local p = d * 56
			if k >= 4 then -- sectors at 210, 270 and 330 degrees
				local base = Vector3.new(p.X, G, p.Z)
				B.leaderboard(leaderboards, boards[k - 3][1], CFrame.lookAt(base, Vector3.new(0, G, 0)), boards[k - 3][2])
			elseif k == 2 then -- sector at 90 degrees: gallery of the 10 duck outfits, entrance facing the plaza
				local gp = d * 58
				local base = Vector3.new(gp.X, G, gp.Z)
				galleryCf = CFrame.lookAt(base, Vector3.new(0, G, 0))
				B.duckGallery(m, galleryCf)
			else
				B.part(markers, "FutureBuildingZone", Vector3.new(30, 1, 30),
					CFrame.lookAt(Vector3.new(p.X, G + 0.5, p.Z), Vector3.new(0, G + 0.5, 0)), C.Stone,
					{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			end
		end
		-- night lighting: a few small lanterns only where the big lamps don't reach
		-- (spacing >= 7 studs between any two lights: lanterns use radius 3, big lamps reserve 4)
		for k, d in ipairs(sectors) do
			-- one lantern per sector between the benches and the leaderboards / gallery / building zones
			local p = d * 40
			if B.tryPlace(reg, p, 3) then B.lantern(deco, p) end
		end

		-- outer gardens in the hexagon corners
		local function scatter(count, radius, fn)
			local placed, tries = 0, 0
			while placed < count and tries < count * 60 do
				tries += 1
				local d = sectors[math.random(#sectors)]
				local right = d:Cross(Y)
				local p = d * (80 + math.random() * 26) + right * ((math.random() - 0.5) * 50)
				if p.Magnitude > 78 and B.tryPlace(reg, p, radius) then
					fn(p)
					placed += 1
				end
			end
		end
		scatter(14, 6.6, function(p) B.tree(deco, p, 0.9 + math.random() * 0.25) end)
		scatter(8, 4.4, function(p) B.pine(deco, p, 1) end)
		scatter(16, 2.7, function(p) B.bush(deco, p, 1) end)
		scatter(10, 2.0, function(p) B.rocks(deco, p, 1 + math.random() * 0.4) end)
		scatter(14, 2.9, function(p) B.flowers(deco, p, 5) end)
		scatter(8, 0.7, function(p) B.mushroom(deco, p) end)
		scatter(20, 0.7, function(p) B.grassTuft(deco, p) end)
		scatter(3, 3.5, function(p) B.lantern(deco, p) end) -- a few lanterns in the gardens (spaced out)
		-- the duck gallery (31 tiers, 2 aisles) stays free of decorations
		if galleryCf then
			local decoM = m:FindFirstChild("Decor")
			for _, dec in ipairs(decoM and decoM:GetChildren() or {}) do
				local ok, dcf, size = pcall(function() return dec:GetBoundingBox() end)
				if not ok then dcf, size = dec.CFrame, dec.Size end
				local rel = galleryCf:PointToObjectSpace(dcf.Position)
				local rad = math.max(size.X, size.Z) / 2
				if dec.Name ~= "Lamp" and math.abs(rel.X) < 13 + rad + 0.5 and rel.Z > -16 - rad and rel.Z < 29 + rad + 0.5 then dec:Destroy() end
			end
		end
		m.Parent = workspace

		local sp = Instance.new("SpawnLocation")
		sp.Name = "SpawnLocation"
		sp.Anchored = true
		-- invisible and non-solid: players appear on the plaza, no blue plate in the way
		sp.Size = Vector3.new(6, 1, 6)
		sp.CFrame = CFrame.new(0, G + 0.7, -19)
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
		sp.Neutral = true
		sp.Parent = workspace
	end
	task.wait()

	------------------------------------------------------------
	-- PLAYER ISLANDS (dodecagons, one flat edge facing the bridge)
	------------------------------------------------------------
	local bridges = Instance.new("Model")
	bridges.Name = "Bridges"

	for i = 1, 6 do
		local dirOut = spokes[i]
		local center = dirOut * RING
		local fwd = -dirOut
		local right = fwd:Cross(Y)
		local m = Instance.new("Model")
		m.Name = "PlayerIsland" .. i
		local function W(f, r, y) return center + fwd * f + right * r + Vector3.new(0, y or 0, 0) end
		local function toLocal(p) local v = flat(p - center); return v:Dot(fwd), v:Dot(right) end

		local _, normals = ground(m, center, ISLAND_A, 12, fwd, 3)

		-- lake frame
		local Lc = center - fwd * LAKE_BACK
		local function Lw(x, y, z) return Lc + right * x + fwd * z + Vector3.new(0, y, 0) end
		local lake = B.model(m, "Lake")
		lake:SetAttribute("Center", Lc)
		local inner = B.roundedRect(Lc, right, fwd, LAKE_HX, LAKE_HZ, LAKE_RC, 4)
		local outer = B.roundedRect(Lc, right, fwd, LAKE_HX + RIM_W, LAKE_HZ + RIM_W, LAKE_RC + RIM_W, 4)
		local waterModel = B.model(lake, "Water")
		B.convexFan(waterModel, "Water", Lc, inner, G, WT, C.Water, false, { Reflectance = 0.08 })
		B.ring(lake, "Rim", inner, outer, G, G + 1.2, C.Stone, true)
		-- soft blue night glow on the water: 6 weak lights in the open water between the duck columns.
		-- Invisible holders right at the surface; DayNight switches them on only at night.
		local glow = B.model(lake, "LakeGlow")
		-- 6 per lake, spread over different parts of the water:
		--   2 near the horizontal chute where the eggs pass, 2 by the side edges, 2 at the back (original spots)
		-- 9 lights = 3 rows of 3, one row under each egg channel (x = -21.75, 0, 21.75), evenly along the lake
		-- (z values avoid the channel supports at z 10, -6, -22, -29). The holders sit between the water and the
		-- channel floor; the faint discs lie on the water under the channels.
		local glowSpots = {}
		for _, gx in ipairs({ -21.75, 0, 21.75 }) do
			for _, gz in ipairs({ 3, -16.5, -30 }) do table.insert(glowSpots, { gx, gz }) end
		end
		for _, gp in ipairs(glowSpots) do
			do
				local gx, gz = gp[1], gp[2]
				local h = B.part(glow, "GlowPoint", Vector3.new(0.2, 0.2, 0.2), CFrame.new(Lw(gx, WT + 0.5, gz)), C.Water,
					{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
				-- faint neon disc lying on the water (DayNight hides it completely during the day)
				B.part(glow, "GlowTile", Vector3.new(0.05, 3.6, 3.6), CFrame.new(Lw(gx, WT + 0.08, gz)) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(90, 170, 255), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 1,
					CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(70, 150, 255)
				l.Brightness = 1.2
				l.Range = 11
				l.Shadows = false
				l.Parent = h
			end
		end

		-- egg box at night: a soft warm light above it so the box and its eggs are easy to see
		do
			local h = B.part(glow, "BoxLightPoint", Vector3.new(0.2, 0.2, 0.2), CFrame.new(Lw(0, WT + 2.9, 31.3)), C.Water, -- just above the box walls
				{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 205, 140); l.Brightness = 0.7; l.Range = 12; l.Shadows = false; l.Parent = h
		end

		-- Ducks stand in 6 columns (front to back). Each column has a VERTICAL chute beside it;
		-- all vertical chutes drop into ONE horizontal chute at the front, which runs to the centre,
		-- where a short outlet chute pours everything into the big collector box.
		-- Joints: the lower chute has a gap in its wall exactly as wide as the incoming chute's channel,
		-- and the incoming floor sits 0.05 above the lower floor, so nothing crosses or overlaps.
		local slots = B.model(lake, "Slots")
		local chutes = B.model(lake, "Chutes")
		-- duck columns (|x|): spread out into the room freed by the old channels (big ducks need it)
		local COLS = { 7.0, 16.8, 26.7 }
		local ROWS = { 17.5, 7.8, -1.9, -11.6, -21.3, -31 }    -- duck rows (z), front first (9.7 apart)
		local K = 1.2                                         -- chute size factor (eggs are 1.2x bigger)
		local CI, OI = 1.4 * K, 1.6 * K                       -- chute / outlet interior widths
		local OUT_HALF = OI / 2 + 0.25                        -- outlet outer half width
		local HZ = 23.5                                       -- horizontal chute centre line
		local HB = HZ - (CI / 2 + 0.25)                       -- its back face
		local BOX_Z0, BOX_Z1, BOX_HW = 27, 35.6, 8            -- collector box (lake-local)
		local function ob(z) return WT + 0.45 + 0.04 * (BOX_Z0 - z) end            -- outlet floor bottom
		local OUT_TOP = ob(HZ) + 0.25
		local function hbx(ax) return OUT_TOP + 0.05 + 0.025 * (ax - OUT_HALF) end   -- horizontal floor bottom
		local VZ0, VZ1 = -34, HB - 0.03                       -- vertical chutes: back end / front end
		local function vb(ax, z) return hbx(ax) + 0.25 + 0.05 + 0.025 * (VZ1 - z) end -- vertical floor bottom
		local wood = { floor = C.WoodLight, wall = C.Wood }
		-- 3 vertical channels, each one BETWEEN two duck columns (serves both of them):
		--   middle channel x = 0 (columns -6.3 and +6.3): pours straight into the outlet chute
		--   outer channels x = +-21.75 (columns 16.6 and 26.9 of each side): drop into the horizontal chute
		local OUTER_LANE = (COLS[2] + COLS[3]) / 2
		local function laneFor(j) return (j == 1) and 0 or OUTER_LANE end
		local EGG_HALF = 0.74 -- half height of an egg at Config.EGG_SCALE (1.62): route points are egg centres
		local back = -fwd

		-- outlet (horizontal chute centre -> box); its side walls are open where the two halves join and
		-- its back end is open for the middle channel (sloped chutes keep a 0.03-0.04 clearance at joints)
		B.chuteRun(chutes, "OutletChute", Lw(0, ob(HB), HB), Lw(0, ob(BOX_Z0 - 0.04), BOX_Z0 - 0.04), OI, 0.25, 0.6, 0.25, back,
			{ back = { { 0.25, 0.25 + CI } }, front = { { 0.25, 0.25 + CI } } }, false, wood)
		-- middle channel (ends 0.03 behind the outlet, ~0.3 above its floor)
		B.chuteRun(chutes, "LaneChuteM", Lw(0, vb(0, VZ0), VZ0), Lw(0, vb(0, VZ1), VZ1), CI, 0.25, 0.6, 0.25, back, {}, true, wood)
		for _, pz in ipairs({ 12.65, -6.75, -26.15, -33 }) do
			B.flatRect(chutes, "LaneSupport", Lw(0, 0, pz), right, 0.6, 0.6, WT, vb(0, pz + 0.3), C.WoodDark)
		end
		B.flatRect(chutes, "OutletSupport", Lw(0, 0, 25.6), right, 0.6, 0.6, WT, ob(25.9), C.WoodDark)

		local function fmt(p) return string.format("%.3f,%.3f,%.3f", p.X, p.Y, p.Z) end
		for _, sx in ipairs({ 1, -1 }) do
			-- horizontal collecting chute (one half per side, both flowing to the centre)
			local gapsBack = { { 23.6 - OUTER_LANE - CI / 2, 23.6 - OUTER_LANE + CI / 2 } }
			B.chuteRun(chutes, "CollectChute" .. (sx > 0 and "R" or "L"),
				Lw(sx * 23.6, hbx(23.6), HZ), Lw(sx * (OUT_HALF + 0.04), hbx(OUT_HALF + 0.04), HZ), CI, 0.25, 0.6, 0.25, back,
				{ back = gapsBack }, true, wood)
			for _, px in ipairs({ 7.15, 17.45 }) do
				B.flatRect(chutes, "CollectSupport", Lw(sx * px, 0, HZ), right, 0.6, 0.6, WT, hbx(px - 0.3), C.WoodDark)
			end
			-- outer vertical channel of this side (between columns 2 and 3)
			B.chuteRun(chutes, "LaneChute" .. (sx > 0 and "R" or "L"),
				Lw(sx * OUTER_LANE, vb(OUTER_LANE, VZ0), VZ0), Lw(sx * OUTER_LANE, vb(OUTER_LANE, VZ1), VZ1), CI, 0.25, 0.6, 0.25, back, {}, true, wood)
			for _, pz in ipairs({ 12.65, -6.75, -26.15, -33 }) do
				B.flatRect(chutes, "LaneSupport", Lw(sx * OUTER_LANE, 0, pz), right, 0.6, 0.6, WT, vb(OUTER_LANE, pz + 0.3), C.WoodDark)
			end
			for j = 1, #COLS do
				local cxa = laneFor(j)
				local cx = sx * cxa
				local colX = sx * COLS[j]
				for k, zd in ipairs(ROWS) do
					local idx = (k - 1) * 6 + (j - 1) * 2 + (sx > 0 and 1 or 2)
					local pad = B.part(slots, string.format("Slot%02d", idx), Vector3.new(0.2, 5.6, 5.6), -- bigger pads for the bigger ducks (clear of the rounded corners)
						CFrame.new(Lw(colX, WT + 0.1, zd)) * CFrame.Angles(0, 0, math.rad(90)), C.LilyPad,
						{ Shape = Enum.PartType.Cylinder, CanCollide = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
					pad:SetAttribute("SlotIndex", idx)
					pad:SetAttribute("Row", k)
					pad:SetAttribute("Column", j * sx)
					-- egg route: duck -> vertical chute -> horizontal chute -> outlet -> box
					local E = 0.25 + EGG_HALF -- floor thickness + half egg: egg centre above a floor bottom
					local pts, kinds
					if j == 1 then
						-- duck -> middle channel -> outlet -> box
						pts = {
							Lw(colX, LILY_TOP + 1.6, zd),
							Lw(0, vb(0, zd) + E, zd),
							Lw(0, vb(0, VZ1) + E, VZ1),
							Lw(0, ob(HB + 0.4) + E, HB + 0.4),
							Lw(0, ob(BOX_Z0 - 0.04) + E, BOX_Z0 - 0.04),
							Lw(0, WT + 0.3 + EGG_HALF, 28.0),
						}
						kinds = { "hop", "slide", "drop", "slide", "drop" }
					else
						-- duck -> outer channel -> horizontal chute -> outlet -> box
						pts = {
							Lw(colX, LILY_TOP + 1.6, zd),
							Lw(cx, vb(cxa, zd) + E, zd),
							Lw(cx, vb(cxa, VZ1) + E, VZ1),
							Lw(cx, hbx(cxa) + E, HZ),
							Lw(sx * (OUT_HALF + 0.2), hbx(OUT_HALF + 0.2) + E, HZ),
							Lw(0, ob(HZ) + E, HZ),
							Lw(0, ob(BOX_Z0 - 0.04) + E, BOX_Z0 - 0.04),
							Lw(0, WT + 0.3 + EGG_HALF, 28.0),
						}
						kinds = { "hop", "slide", "drop", "slide", "drop", "slide", "drop" }
					end
					local strs, times = {}, {}
					for q, p in ipairs(pts) do
						table.insert(strs, fmt(p))
						if q < #pts then
							local kd = kinds[q]
							local tt = (kd == "hop" and 0.6) or (kd == "drop" and 0.25) or ((pts[q + 1] - p).Magnitude / 5)
							table.insert(times, string.format("%.3f", tt))
						end
					end
					pad:SetAttribute("EggRoute", table.concat(strs, ";"))
					pad:SetAttribute("EggTimes", table.concat(times, ","))
					pad:SetAttribute("EggKinds", table.concat(kinds, ","))
				end
			end
		end
		-- unlock / fill order: front row first; inside a row from LEFT to RIGHT as seen by a player
		-- standing in front of the lake (looking at the ducks): that is +right first
		do
			local list = slots:GetChildren()
			local function key(p)
				local d = p.Position - Lc
				return math.floor(d:Dot(fwd) * 10 + 0.5), d:Dot(right)
			end
			table.sort(list, function(a, b)
				local za, xa = key(a)
				local zb, xb = key(b)
				if za ~= zb then return za > zb end
				return xa > xb
			end)
			for n, p in ipairs(list) do p:SetAttribute("UnlockOrder", n) end
		end

		-- big collector box (16 x 8.6) at the front of the lake, fed by the outlet chute
		local col = B.model(lake, "Collector")
		local fy = WT + 0.3
		local zMid = (BOX_Z0 + BOX_Z1) / 2
		B.flatRect(col, "BoxFloor", Lw(0, 0, zMid), right, 2 * BOX_HW, BOX_Z1 - BOX_Z0, WT, fy, C.WoodDark)
		-- Low walls (1.8 above the box floor): players simply walk in and out to collect the eggs.
		-- Eggs are kept in by invisible guards on top of the walls that only collide with box eggs
		-- (collision group "EggGuard" <-> "BoxEgg"; players walk straight through them).
		local WALL_H = 1.8
		local PS = game:GetService("PhysicsService")
		for _, g in ipairs({ "BoxEgg", "EggGuard" }) do
			if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end
		end
		PS:CollisionGroupSetCollidable("EggGuard", "Default", false)
		PS:CollisionGroupSetCollidable("EggGuard", "EggGuard", false)
		PS:CollisionGroupSetCollidable("EggGuard", "BoxEgg", true)
		for _, cxs in ipairs({ -1, 1 }) do
			for _, cz in ipairs({ BOX_Z0 + 0.4, BOX_Z1 - 0.4 }) do
				B.flatRect(col, "CornerPost", Lw(cxs * (BOX_HW - 0.4), 0, cz), right, 0.8, 0.8, fy, fy + WALL_H + 0.3, C.WoodDark)
				B.part(col, "PostCap", Vector3.new(1.0, 0.3, 1.0), CFrame.fromMatrix(Lw(cxs * (BOX_HW - 0.4), fy + WALL_H + 0.45, cz), right, Y), C.Yellow)
			end
		end
		local inW = BOX_HW - 0.8 -- 7.2: walls run between the corner posts
		local GUARD = { Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false, CollisionGroup = "EggGuard" }
		local function guard(cx, cz, sx_, sz_)
			-- 0.12 shorter at each end so it never touches the post caps
			if sx_ > sz_ then sx_ -= 0.24 else sz_ -= 0.24 end
			B.flatRect(col, "WallGuard", Lw(cx, 0, cz), right, sx_, sz_, fy + WALL_H, fy + WALL_H + 3.2, C.WoodDark, GUARD)
		end
		local function wall(cx, cz, sx_, sz_)
			B.flatRect(col, "BoxPlank", Lw(cx, 0, cz), right, sx_, sz_, fy, fy + 0.8, C.Wood)
			B.flatRect(col, "BoxPlank", Lw(cx, 0, cz), right, sx_, sz_, fy + 0.8, fy + WALL_H - 0.2, C.WoodLight)
			B.flatRect(col, "BoxTrim", Lw(cx, 0, cz), right, sx_, sz_, fy + WALL_H - 0.2, fy + WALL_H, C.WoodDark)
			guard(cx, cz, sx_, sz_)
		end
		-- back wall with the outlet slot (as wide as the outlet chute)
		wall(-(OUT_HALF + inW) / 2, BOX_Z0 + 0.2, inW - OUT_HALF, 0.4)
		wall((OUT_HALF + inW) / 2, BOX_Z0 + 0.2, inW - OUT_HALF, 0.4)
		B.flatRect(col, "WallGuard", Lw(0, 0, BOX_Z0 + 0.2), right, 2 * OUT_HALF, 0.4, fy, fy + WALL_H + 3.2, C.WoodDark, GUARD) -- eggs can't roll back out
		wall(0, BOX_Z1 - 0.2, 2 * inW, 0.4)                   -- front wall
		for _, s in ipairs({ -1, 1 }) do
			wall(s * (BOX_HW - 0.2), zMid, 0.4, (BOX_Z1 - BOX_Z0) - 1.6) -- side walls
			for _, by in ipairs({ 0.35, 1.25 }) do
				B.flatRect(col, "MetalBand", Lw(s * (BOX_HW + 0.05), 0, zMid), right, 0.1, (BOX_Z1 - BOX_Z0) - 1.6, fy + by - 0.125, fy + by + 0.125, C.StoneDark, B.SMOOTH)
			end
		end
		for _, by in ipairs({ 0.35, 1.45 }) do
			B.flatRect(col, "MetalBand", Lw(0, 0, BOX_Z1 + 0.05), right, 2 * inW, 0.1, fy + by - 0.125, fy + by + 0.125, C.StoneDark, B.SMOOTH)
		end
		-- egg emblem on the front (between the metal bands)
		for _, e in ipairs({ { 0.6, 0.2, 0.6 }, { 0.85, 0.25, 0.825 }, { 0.6, 0.2, 1.05 } }) do
			B.part(col, "Emblem", Vector3.new(e[1], e[2], 0.3), CFrame.fromMatrix(Lw(0, fy + e[3], BOX_Z1 + 0.15), right, Y), C.Cream, B.SMOOTH)
		end
		local glow = B.part(col, "Center", Vector3.new(1, 1, 1), CFrame.new(Lw(0, fy + 1.5, zMid)), C.Yellow, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		B.sparkles(glow, Color3.fromRGB(255, 235, 150), 1.5)

		-- landing boardwalk (bridge -> island), front yards and paths
		local paths = B.model(m, "Paths")
		for k = 0, 2 do
			B.flatRect(paths, "Boardwalk", W(ISLAND_A - 1 - k * 2, 0), right, 14, 2, G, G + 0.2, k % 2 == 0 and C.Wood or C.WoodLight)
		end
		-- shop yard (swapped with the incubator 2026-11-30): r 9.4..20.5 in front of the shop, f 21.5..49 (DEPOSIT mat in the middle, x2 EGGS left of the shop)
		B.yard(paths, "ShopYard", W(35.25, 14.95), right, 11.1, 27.5, G, G + 0.2)
		-- main dirt path: one straight line from the boardwalk right up to the lake rim in front of the egg box
		local mainPts = { W(ISLAND_A - 6, 0), W(5, 0) }
		B.path(paths, "DirtPath", mainPts, 7, G, G + 0.2, { C.Yard, C.Yard }, true) -- all dirt: one colour, studs
		-- shop path: a short straight link from the main path to the shop yard
		local branch = { W(43.5, 3.5), W(43.5, 9.4) }
		B.path(paths, "ShopPath", branch, 5, G, G + 0.2, { C.Yard, C.Yard }, true)
		-- machine path: straight off the main path (its edge is r = -3.5) to the machine yard, in line
		-- with the FUSE button
		B.path(paths, "MachinePath", { W(45.4, -3.5), W(45.4, -17) }, 6, G, G + 0.2, { C.Yard, C.Yard }, true) -- to the middle of the machine yard
		-- machine yard (rectangular platform, same style as the other yards): f 23.5..54, r -19..-41
		-- the 6 front buttons stand on the grass in front of the lake (main path in the middle), facing the
		-- island entrance, 7.5 studs apart; left to right as seen from the path:
		-- AUTO COLLECT, BUY 1, BUY 5, MERGE (on the main path), BUY 10, BUY 25, TRANSFORM (texts/colours are set by the server)
		local FRONT_BUTTONS = { { "AutoCollect", 24.5, "AUTO COLLECT", nil, 15 }, { "Buy1", 17, "BUY 1", 1 }, { "Buy5", 9.5, "BUY 5", 5 },
			{ "Merge", 0, "MERGE", nil, 26 }, { "Buy10", -9.5, "BUY 10", 10 }, { "Buy25", -17, "BUY 25", 25 }, { "Transform", -24.5, "TRANSFORM", nil, 20 } }
		do
			local buy = B.model(m, "BuyButtons")
			for _, b in ipairs(FRONT_BUTTONS) do
				local p = W(13.5, b[2], b[1] == "Merge" and G + 0.2 or G) -- MERGE stands on the dirt path
				local bcf = CFrame.lookAt(p, p + fwd)
				local btn, pad = B.machineButton(buy, b[1], bcf, b[3], Color3.fromRGB(45, 160, 75))
				if b[5] then pad:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel").TextSize = b[5] end
				B.scaleMachine(btn, bcf, B.BUTTON_SCALE)
				if b[4] then btn:SetAttribute("Amount", b[4]) end
			end
		end
		-- machine yard: f 23.5..57, r -19..-41 (FUSION machine + EGG PROCESSOR, both facing the path)
		B.yard(paths, "MachineYard", W(45.5, -29), right, 24, 39, G, G + 0.2) -- f 26 .. 65, r -41 .. -17 -- f 23.5 .. 62.5

		-- MACHINES. Path side (-r): the DUCK FUSION machine (FUSE button) and the EGG PROCESSOR (DEPOSIT /
		-- COLLECT), side by side on the machine yard facing the path. Shop side (+r): the INCUBATOR
		-- (decorative for now, Mystery Boxes later) beside the shop, with its own sign.
		do
			local machines = B.model(m, "Machines")
			local function at(f, r) local p = W(f, r, G + 0.2); return CFrame.lookAt(p, p + right) end
			local MS = 1.6
			-- (no DUCK FUSION machine any more: merging is the MERGE button in front of the lake)
			-- egg processor on the whole machine yard: big processing tower (f 50 .. 61) -> belt -> cash machine
			-- (f 33 .. 40); SPEED UP / COLLECT pads at r -22.3
			B.eggProcessor(m, at(43, -32))
			-- shop: big DEPOSIT EGGS mat + small x2 EGGS mat on the shop yard, facing the path
			local dp, xp = W(32.3, 15, G + 0.2), W(44.4, 15, G + 0.2)
			B.shopDeposit(m, CFrame.lookAt(dp, dp - right), CFrame.lookAt(xp, xp - right))
			-- incubator beside the shop, facing the main path
			B.yard(paths, "IncubatorYard", W(59.25, 20.15), right, 21.5, 18.5, G, G + 0.2) -- r 9.4 .. 30.9, front edge in line with the shop yard -- f 21.5 .. 40, r 13 .. 33.5 -- f 23.5..40, r 13..33.5 (room for its buttons)
			B.path(paths, "IncubatorPath", { W(60.5, 3.5), W(60.5, 9.4) }, 5, G, G + 0.2, { C.Yard, C.Yard }, true)
			local ip = W(60.5, 23.4, G + 0.2)
			local incCf = CFrame.lookAt(ip, ip - right)
			B.scaleMachine(B.incubator(machines, incCf), incCf, MS)
			-- INCUBATE (main button, in the middle in front of the incubator) + a half-size FINISH NOW on its
			-- right (seen from the path). Neither does anything yet.
			local ibp = W(60.5, 15, G + 0.2) -- same line as the DEPOSIT mat (r 15)
			local ibcf = CFrame.lookAt(ibp, ibp - right)
			B.scaleMachine(B.machineButton(machines, "IncubateButton", ibcf, "INCUBATE", Color3.fromRGB(255, 140, 40)), ibcf, B.BUTTON_SCALE)
			local ifp = W(54.6375, 15, G + 0.2)
			B.smallButton(machines, "IncubatorFinish", CFrame.lookAt(ifp, ifp - right), "FINISH NOW", B.FINISH_YELLOW)
			-- one sign per machine, all the same design (board above the machine, nothing in front of it)
			B.machineSign(machines, "IncubatorSign", incCf * CFrame.new(0, 0, 5.6), 6.6, 11.6, 2.6, "INCUBATOR",
				Color3.fromRGB(200, 115, 60), Color3.fromRGB(120, 60, 30), C.Cream, Color3.fromRGB(70, 30, 10))
		end

		-- each island has its own colour: king duck statue + shop stall walls
		local ISLAND_COLORS = {
			{ primary = Color3.fromRGB(230, 40, 40), secondary = Color3.fromRGB(160, 20, 25) },   -- 1 red
			{ primary = Color3.fromRGB(40, 120, 255), secondary = Color3.fromRGB(20, 75, 190) },  -- 2 blue
			{ primary = Color3.fromRGB(150, 70, 235), secondary = Color3.fromRGB(100, 40, 175) }, -- 3 purple
			{ primary = Color3.fromRGB(50, 200, 80), secondary = Color3.fromRGB(25, 140, 50) },   -- 4 green
			{ primary = Color3.fromRGB(255, 150, 20), secondary = Color3.fromRGB(215, 95, 10) },  -- 5 orange
			{ primary = Color3.fromRGB(255, 105, 190), secondary = Color3.fromRGB(220, 60, 145) }, -- 6 pink
		}

		-- shop stall at 0.85 of the original design (the vendor is added at normal player size);
		-- its front stays on the edge of the shop yard
		local STALL_SCALE = 0.85
		local STALL_STRETCH = 1.3 -- 30% longer and wider, same height
		local stallPos = W(33, 20.5 + 5.5 * STALL_SCALE * STALL_STRETCH, G)
		S.build(m, CFrame.lookAt(stallPos, stallPos - right), ISLAND_COLORS[i].primary, STALL_SCALE, STALL_STRETCH)

		-- markers
		local markers = B.model(m, "Markers")
		B.part(markers, "PlayerSpawn", Vector3.new(4, 1, 4), CFrame.lookAt(W(ISLAND_A - 9.5, 0, G + 0.7), W(0, 0, G + 0.7)), C.Grass,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })

		-- fence (inset 1), open at the bridge; end posts stand on the boardwalk
		local fv = B.regularPolygon(center, ISLAND_A - 1, 12, fwd)
		B.fencePolygon(m, fv, edgeOpenings(fv, center, { fwd }), BRIDGE_W / 2 + 0.5, function(pos)
			local f, r = toLocal(pos)
			if f >= ISLAND_A - 6 and math.abs(r) <= 7 then return G + 0.2 end
			return G
		end)

		-- decoration
		local deco = B.model(m, "Decor")
		local function inRect(f, r, f0, f1, r0, r1) return f >= f0 and f <= f1 and r >= r0 and r <= r1 end
		local reg = B.newRegistry(function(p, rad)
			if not B.insideRegular(p, center, normals, ISLAND_A, 4 + rad) then return false end
			local v = flat(p - Lc)
			local lx, lz = v:Dot(right), v:Dot(fwd)
			local qx, qz = math.abs(lx) - (LAKE_HX - LAKE_RC), math.abs(lz) - (LAKE_HZ - LAKE_RC)
			local sdf = Vector2.new(math.max(qx, 0), math.max(qz, 0)).Magnitude + math.min(math.max(qx, qz), 0) - (LAKE_RC + RIM_W)
			if sdf < rad + 1.5 then return false end
			if B.distToPolyline(p, mainPts) < 3.5 + rad + 0.6 then return false end
			if B.distToPolyline(p, branch) < 2.5 + rad + 0.6 then return false end
			local f, r = toLocal(p)
			if inRect(f, r, ISLAND_A - 8, ISLAND_A + 1, -8.5 - rad, 8.5 + rad) then return false end
			if inRect(f, r, 18 - rad, 49.5 + rad, 7 - rad, 37 + rad) then return false end -- shop + its yard
			if inRect(f, r, 26 - rad, 65 + rad, -41 - rad, -17 + rad) then return false end -- machine yard
			if inRect(f, r, 50 - rad, 68.5 + rad, 9.4 - rad, 31 + rad) then return false end -- incubator yard
			if inRect(f, r, 58 - rad, 63 + rad, 3 - rad, 9.4 + rad) then return false end -- incubator path
			if inRect(f, r, 42.4 - rad, 48.4 + rad, -19 - rad, -3 + rad) then return false end -- machine path
			if inRect(f, r, 9.5 - rad, 17.5 + rad, -28 - rad, 28 + rad) then return false end -- BUY buttons
			return true
		end)
		-- lamps beside the boardwalk
		for _, sd in ipairs({ -1, 1 }) do
			local p = W(ISLAND_A - 4.5, sd * 9)
			B.reserve(reg, p, 4)
			B.lamp(deco, p)
		end

		-- lanterns + pebbles along the main path
		local function along(pts, every, fn)
			local acc = 0
			for k = 1, #pts - 1 do
				local a, b = flat(pts[k]), flat(pts[k + 1])
				local L = (b - a).Magnitude
				local dir = (b - a).Unit
				local t = 0
				while t < L do
					if acc <= 0 then
						fn(a + dir * t, dir)
						acc = every
					end
					local step = math.min(L - t, acc)
					t += step
					acc -= step
					if step <= 0 then break end
				end
			end
		end
		-- the island's duck statue, on a small stone base between the main path and the shop yard
		do
			local statueP = W(49, 6.75)
			B.reserve(reg, statueP, 3.3)
			B.flatRect(paths, "StatueBase", statueP, right, 4.6, 4.6, G, G + 0.2, C.Stone, B.SMOOTH)
			local statue = B.duckStatue(deco, statueP, -right, ISLAND_COLORS[i], G + 0.2)
			for _, p in ipairs(statue:GetDescendants()) do -- the island's coloured duck is solid
				if p:IsA("BasePart") then p.CanCollide = true end
			end
			m:SetAttribute("IslandColor", ISLAND_COLORS[i].primary)
		end
		-- night lighting on the player island (small lanterns, not too many)
		-- on the lake rim (stone ring, top at G + 1.2), spread around the water
		-- one small lantern on each of the 4 rounded corners of the lake rim (middle of the stone ring)
		local RCo = (LAKE_RC + RIM_W / 2) * math.cos(math.rad(45))
		local RX, RZ = LAKE_HX - LAKE_RC + RCo, LAKE_HZ - LAKE_RC + RCo
		for _, q in ipairs({ { RX, RZ }, { -RX, RZ }, { RX, -RZ }, { -RX, -RZ } }) do
			local p = Lw(q[1], 0, q[2])
			B.reserve(reg, p, 3)
			B.lantern(deco, p, G + 1.2)
		end
		local side = 1
		along(mainPts, 14, function(p, dir)
			local nrm = Vector3.new(-dir.Z, 0, dir.X)
			local q = p + nrm * side * 5
			if B.tryPlace(reg, q, 3) then B.lantern(deco, q) end
			side = -side
		end)
		along(mainPts, 1.7, function(p, dir)
			if math.random() < 0.45 then
				local nrm = Vector3.new(-dir.Z, 0, dir.X)
				local q = p + nrm * (math.random() < 0.5 and 1 or -1) * (4.3 + math.random() * 0.5)
				if B.tryPlace(reg, q, 0.45) then B.pebble(deco, q, G) end
			end
		end)
		-- duck-themed spots in the left garden
		-- each island's king duck statue has its own colour (no crown)
		-- (moved for the machine zone: the island's statue now greets the player at the entrance,
		-- the duck family walks behind the machines; the old bench was removed)
		local famHead = W(52, -13)
		if B.tryPlace(reg, famHead + fwd * 4, 5.5) then B.duckFamily(deco, famHead, -fwd) end
		local function scatter(count, radius, fn)
			local placed, tries = 0, 0
			while placed < count and tries < count * 80 do
				tries += 1
				local a = math.random() * math.pi * 2
				local d = math.sqrt(math.random()) * (ISLAND_A + 2)
				local p = center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				if B.tryPlace(reg, p, radius) then
					fn(p)
					placed += 1
				end
			end
		end
		-- fill the open grass (old machine spot, around the egg box, shop sides): same kinds of objects
		-- as before, a few more of them; the registry keeps them apart and off paths / yards / lake
		local function scatterIn(f0, f1, r0, r1, count, radius, fn)
			local placed, tries = 0, 0
			while placed < count and tries < count * 60 do
				tries += 1
				local f, r = f0 + math.random() * (f1 - f0), r0 + math.random() * (r1 - r0)
				local p = W(f, r)
				if f * f + r * r < (ISLAND_A - 5.5 - radius) ^ 2 and B.tryPlace(reg, p, radius) then fn(p); placed += 1 end
			end
		end
		scatterIn(50, 62, -32, -6, 1, 5.8, function(p) B.tree(deco, p, 0.8 + math.random() * 0.2) end)
		scatterIn(50, 62, -32, -6, 2, 3.0, function(p) B.bush(deco, p, 0.8 + math.random() * 0.3) end)
		scatterIn(50, 62, -32, -6, 2, 2.9, function(p) B.flowers(deco, p, 5) end)
		scatterIn(50, 60, -40, -28, 1, 1.7, function(p) B.eggNest(deco, p) end)
		scatterIn(62, 70, 18, 32, 2, 1.6, function(p) B.woodCrate(deco, p, 0.8 + math.random() * 0.3) end)
		scatterIn(0, 22, -60, -41, 1, 4.0, function(p) B.pine(deco, p, 0.9) end)
		scatter(1, 1.8, function(p) B.giantEgg(deco, p) end)
		scatter(3, 1.7, function(p) B.eggNest(deco, p) end)
		scatter(8, 5.8, function(p) B.tree(deco, p, 0.75 + math.random() * 0.25) end)
		scatter(5, 4.0, function(p) B.pine(deco, p, 0.9) end)
		scatter(16, 3.0, function(p) B.bush(deco, p, 0.8 + math.random() * 0.3) end)
		scatter(10, 2.0, function(p) B.rocks(deco, p, 0.8 + math.random() * 0.5) end)
		scatter(15, 2.9, function(p) B.flowers(deco, p, 5) end)
		scatter(2, 1.6, function(p) B.woodCrate(deco, p, 0.9) end)
		scatter(8, 0.7, function(p) B.mushroom(deco, p) end)
		scatter(34, 0.7, function(p) B.grassTuft(deco, p) end)
		scatter(1, 3.5, function(p) B.lantern(deco, p) end) -- one lantern in the gardens

		-- keep the two outer front buttons (AUTO COLLECT / TRANSFORM) free of decorations
		for _, b in ipairs(FRONT_BUTTONS) do
			if b[1] == "AutoCollect" or b[1] == "Transform" then
				local bcf = CFrame.lookAt(W(13.5, b[2], G), W(13.5, b[2], G) + fwd)
				for _, dec in ipairs(deco:GetChildren()) do
					local ok, cf, size = pcall(function() return dec:GetBoundingBox() end)
					if not ok then cf, size = dec.CFrame, dec.Size end
					local rel = bcf:PointToObjectSpace(cf.Position)
					local rad = math.max(size.X, size.Z) / 2
					if math.abs(rel.X) < 3.15 + rad + 0.6 and math.abs(rel.Z) < 3.15 + rad + 0.6 then dec:Destroy() end
				end
			end
		end
		-- decorations on the box walls must not work as steps
		for _, p in ipairs(col:GetDescendants()) do
			if p:IsA("BasePart") and (p.Name == "Emblem" or p.Name == "MetalBand" or p.Name == "PostCap") then p.CanCollide = false end
		end
		m:SetAttribute("LakeCenter", Lc)
		m.Parent = workspace

		B.bridge(bridges, "Bridge" .. i, dirOut, R0, R1, BRIDGE_W, R0 - 1.5, R1 + 1.5)
		task.wait()
	end
	bridges.Parent = workspace

	sharedCopy:Destroy()
	local count = 0
	for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("BasePart") then count += 1 end end
	return "built v6, parts=" .. count
end

return M
