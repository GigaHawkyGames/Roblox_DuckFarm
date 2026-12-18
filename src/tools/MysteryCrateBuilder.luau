-- Duck Evolution - MYSTERY CRATES (one shape for every crate, the design the user approved)
-- 4 x 4 x 4 studs: 3.4 core, 12 edge rails (0.3) and 8 corner cubes (0.4, sticking out a little).
-- The 4 sides get a raised blocky "?" (+ its dot); top and bottom do not. Faces are flat with soft patches and
-- small drawings (motif). Each crate is a THEME: colours + motif. Pivot = bottom centre, front = -Z.
--   B.build(modelName, themeKey)   B.buildAll(folder) -> the 31 duck crates <id>Crate in tier order
local B = {}
local rgb = Color3.fromRGB

-- body, patch (soft patches; a list = several colours), rail, corner, mark ("?"), art (drawings; a list = cycled),
-- motif: bolts | stars | dots | diamonds | flakes | plus ; artNeon / cornerNeon / markNeon; light; sparkle rate
local T = {}
T.Thunder = { body = rgb(38, 38, 72), patch = rgb(58, 52, 104), rail = rgb(28, 28, 52), corner = rgb(255, 215, 0), mark = rgb(255, 215, 0), art = rgb(255, 232, 90), motif = "bolts", artNeon = true, light = rgb(255, 220, 90) }
T.Starter = { body = rgb(214, 170, 112), patch = rgb(230, 192, 138), rail = rgb(75, 150, 70), corner = rgb(255, 215, 0), mark = rgb(255, 255, 255), art = rgb(110, 185, 75), motif = "dots" }
T.Shadow = { body = rgb(30, 26, 40), patch = rgb(62, 36, 92), rail = rgb(18, 16, 24), corner = rgb(205, 30, 40), mark = rgb(210, 30, 45), art = rgb(160, 95, 230), motif = "stars", artNeon = true, light = rgb(170, 90, 230) }
T.DeepMine = { body = rgb(105, 72, 48), patch = rgb(128, 126, 132), rail = rgb(68, 68, 74), corner = rgb(255, 140, 50), mark = rgb(255, 145, 55), art = rgb(255, 150, 60), motif = "diamonds", artNeon = true, light = rgb(255, 140, 60) }
T.Arcane = { body = rgb(90, 40, 150), patch = rgb(122, 70, 192), rail = rgb(50, 22, 90), corner = rgb(90, 230, 255), mark = rgb(255, 220, 80), art = rgb(120, 230, 255), motif = "stars", artNeon = true, cornerNeon = true, light = rgb(170, 120, 255) }
T.Champion = { body = rgb(60, 160, 65), patch = rgb(84, 182, 82), rail = rgb(245, 245, 245), corner = rgb(255, 215, 0), mark = rgb(255, 255, 255), art = rgb(255, 255, 255), motif = "dots" }
T.Treasure = { body = rgb(85, 52, 32), patch = rgb(112, 70, 42), rail = rgb(58, 34, 20), corner = rgb(240, 190, 50), mark = rgb(240, 190, 50), art = rgb(255, 215, 0), motif = "dots", light = rgb(255, 210, 90) }
T.Orbit = { body = rgb(25, 35, 90), patch = rgb(42, 58, 132), rail = rgb(180, 185, 200), corner = rgb(255, 255, 255), mark = rgb(255, 255, 255), art = rgb(160, 205, 255), motif = "stars", artNeon = true, light = rgb(110, 170, 255) }
T.GoldenKitchen = { body = rgb(245, 236, 212), patch = rgb(232, 88, 88), rail = rgb(200, 40, 40), corner = rgb(240, 190, 50), mark = rgb(205, 40, 40), art = rgb(240, 190, 50), motif = "diamonds" }
T.Mecha = { body = rgb(165, 170, 182), patch = rgb(136, 141, 153), rail = rgb(70, 75, 88), corner = rgb(60, 230, 255), mark = rgb(60, 230, 255), art = rgb(60, 230, 255), motif = "bolts", artNeon = true, cornerNeon = true, light = rgb(60, 230, 255) }
T.Frontier = { body = rgb(200, 160, 108), patch = rgb(172, 122, 76), rail = rgb(110, 70, 40), corner = rgb(240, 190, 50), mark = rgb(110, 70, 40), art = rgb(240, 190, 50), motif = "stars" }
T.Royal = { body = rgb(90, 28, 135), patch = rgb(122, 46, 172), rail = rgb(240, 190, 50), corner = rgb(240, 190, 50), mark = rgb(240, 190, 50), art = { rgb(255, 70, 110), rgb(70, 160, 255), rgb(80, 220, 120) }, motif = "diamonds", artNeon = true, light = rgb(255, 210, 120) }
T.Harvest = { body = rgb(180, 132, 80), patch = rgb(226, 196, 102), rail = rgb(120, 85, 50), corner = rgb(110, 190, 70), mark = rgb(250, 225, 120), art = rgb(110, 190, 70), motif = "dots" }
T.Rescue = { body = rgb(205, 35, 35), patch = rgb(230, 72, 52), rail = rgb(250, 250, 250), corner = rgb(255, 205, 30), mark = rgb(255, 205, 30), art = rgb(255, 150, 30), motif = "diamonds", artNeon = true, light = rgb(255, 120, 60) }
T.Patrol = { body = rgb(25, 40, 95), patch = rgb(42, 62, 132), rail = rgb(20, 20, 30), corner = rgb(230, 40, 40), mark = rgb(255, 255, 255), art = { rgb(255, 50, 50), rgb(60, 130, 255) }, motif = "stars", artNeon = true, light = rgb(140, 140, 255) }
T.Medic = { body = rgb(245, 248, 248), patch = rgb(200, 240, 225), rail = rgb(110, 210, 180), corner = rgb(220, 40, 50), mark = rgb(220, 40, 50), art = rgb(110, 205, 175), motif = "plus" }
T.Palette = { body = rgb(245, 245, 240), patch = { rgb(255, 190, 190), rgb(190, 220, 255), rgb(255, 240, 160) }, rail = rgb(60, 60, 70), corner = rgb(255, 80, 80), mark = rgb(60, 140, 255), art = { rgb(255, 60, 60), rgb(255, 180, 30), rgb(70, 200, 90), rgb(170, 80, 230), rgb(255, 110, 190) }, motif = "dots" }
T.Mystery = { body = rgb(120, 75, 45), patch = rgb(146, 96, 60), rail = rgb(70, 42, 25), corner = rgb(230, 200, 120), mark = rgb(240, 230, 200), art = rgb(70, 42, 25), motif = "dots" }
T.Carnival = { body = rgb(225, 40, 45), patch = rgb(255, 210, 40), rail = rgb(40, 110, 230), corner = rgb(255, 210, 40), mark = rgb(255, 255, 255), art = { rgb(40, 110, 230), rgb(90, 220, 110), rgb(255, 120, 200), rgb(255, 255, 255) }, motif = "dots" }
T.RockstarTour = { body = rgb(25, 22, 30), patch = rgb(80, 30, 120), rail = rgb(120, 40, 190), corner = rgb(255, 70, 200), mark = rgb(255, 70, 200), art = rgb(255, 70, 200), motif = "stars", artNeon = true, cornerNeon = true, light = rgb(255, 70, 200) }
T.DeepSea = { body = rgb(30, 150, 175), patch = rgb(26, 92, 152), rail = rgb(20, 60, 130), corner = rgb(255, 200, 40), mark = rgb(255, 255, 255), art = rgb(215, 245, 255), motif = "dots", light = rgb(80, 220, 255) }
T.Viking = { body = rgb(130, 90, 55), patch = rgb(104, 70, 42), rail = rgb(85, 115, 155), corner = rgb(200, 205, 215), mark = rgb(200, 205, 215), art = rgb(150, 210, 255), motif = "bolts", artNeon = true }
T.Sakura = { body = rgb(180, 30, 40), patch = rgb(36, 28, 32), rail = rgb(25, 22, 26), corner = rgb(240, 190, 50), mark = rgb(240, 190, 50), art = rgb(255, 170, 200), motif = "flakes" }
T.KnightsKeep = { body = rgb(145, 145, 155), patch = rgb(120, 120, 130), rail = rgb(40, 80, 190), corner = rgb(200, 205, 215), mark = rgb(40, 80, 190), art = rgb(200, 205, 215), motif = "diamonds" }
T.Heroic = { body = rgb(35, 85, 210), patch = rgb(220, 35, 40), rail = rgb(220, 35, 40), corner = rgb(255, 215, 0), mark = rgb(255, 215, 0), art = rgb(255, 215, 0), motif = "bolts", artNeon = true, light = rgb(255, 220, 120) }
T.CrimsonNight = { body = rgb(95, 15, 30), patch = rgb(34, 16, 26), rail = rgb(20, 16, 22), corner = rgb(255, 40, 60), mark = rgb(255, 40, 60), art = rgb(255, 40, 60), motif = "stars", artNeon = true, cornerNeon = true, light = rgb(255, 40, 60) }
T.UFO = { body = rgb(50, 20, 75), patch = rgb(82, 36, 112), rail = rgb(30, 10, 45), corner = rgb(90, 255, 90), mark = rgb(90, 255, 90), art = rgb(90, 255, 90), motif = "dots", artNeon = true, cornerNeon = true, markNeon = true, light = rgb(90, 255, 90) }
T.Frostbound = { body = rgb(150, 205, 240), patch = rgb(212, 240, 255), rail = rgb(250, 250, 255), corner = rgb(200, 240, 255), mark = rgb(255, 255, 255), art = rgb(255, 255, 255), motif = "flakes", artNeon = true, light = rgb(170, 230, 255) }
T.MoltenCore = { body = rgb(30, 22, 28), patch = rgb(66, 46, 46), rail = rgb(55, 45, 45), corner = rgb(255, 110, 20), mark = rgb(255, 110, 20), art = rgb(255, 110, 20), motif = "bolts", artNeon = true, cornerNeon = true, markNeon = true, light = rgb(255, 110, 20), sparkles = 6 }
T.Celestial = { body = rgb(250, 250, 255), patch = rgb(255, 240, 200), rail = rgb(240, 190, 50), corner = rgb(255, 230, 120), mark = rgb(240, 190, 50), art = rgb(255, 205, 80), motif = "stars", artNeon = true, cornerNeon = true, light = rgb(255, 240, 190), sparkles = 6 }
T.DragonsHoard = { body = rgb(25, 135, 80), patch = rgb(15, 95, 55), rail = rgb(240, 190, 50), corner = rgb(240, 190, 50), mark = rgb(240, 190, 50), art = rgb(255, 150, 40), motif = "diamonds", artNeon = true, light = rgb(120, 255, 160), sparkles = 6 }
T.Cosmic = { body = rgb(40, 18, 95), patch = { rgb(110, 50, 200), rgb(50, 90, 210), rgb(170, 60, 190) }, rail = rgb(30, 60, 170), corner = rgb(150, 220, 255), mark = rgb(255, 255, 255), art = { rgb(150, 220, 255), rgb(255, 255, 255), rgb(255, 150, 230) }, motif = "stars", artNeon = true, cornerNeon = true, light = rgb(170, 120, 255), sparkles = 10 }
-- crates of the 12 ducks added on 2026-11-30 (catalogue v2)
T.BubbleBath = { body = rgb(150, 210, 245), patch = rgb(225, 243, 255), rail = rgb(255, 205, 40), corner = rgb(255, 140, 180), mark = rgb(255, 255, 255), art = rgb(255, 255, 255), motif = "dots", light = rgb(170, 225, 255) }
T.MudPit = { body = rgb(120, 85, 55), patch = rgb(95, 65, 40), rail = rgb(70, 50, 30), corner = rgb(150, 200, 80), mark = rgb(232, 205, 150), art = rgb(70, 48, 30), motif = "dots" }
T.Beehive = { body = rgb(240, 180, 40), patch = rgb(215, 145, 30), rail = rgb(40, 35, 30), corner = rgb(40, 35, 30), mark = rgb(40, 35, 30), art = rgb(255, 235, 130), motif = "diamonds" }
T.Toadstool = { body = rgb(215, 40, 45), patch = rgb(185, 30, 35), rail = rgb(245, 235, 215), corner = rgb(250, 250, 250), mark = rgb(255, 255, 255), art = rgb(255, 255, 255), motif = "dots" }
T.Training = { body = rgb(205, 170, 115), patch = rgb(180, 145, 95), rail = rgb(120, 85, 50), corner = rgb(220, 40, 45), mark = rgb(220, 40, 45), art = rgb(120, 85, 50), motif = "plus" }
T.Pond = { body = rgb(80, 170, 210), patch = rgb(110, 195, 120), rail = rgb(245, 245, 245), corner = rgb(255, 150, 40), mark = rgb(255, 255, 255), art = rgb(240, 250, 255), motif = "dots", light = rgb(120, 210, 255) }
T.Snack = { body = rgb(240, 200, 120), patch = rgb(205, 125, 60), rail = rgb(130, 70, 35), corner = rgb(235, 55, 45), mark = rgb(255, 215, 60), art = { rgb(235, 55, 45), rgb(255, 215, 60), rgb(110, 190, 70) }, motif = "dots" }
T.SnowDay = { body = rgb(235, 245, 255), patch = rgb(205, 228, 248), rail = rgb(210, 50, 50), corner = rgb(255, 140, 30), mark = rgb(60, 120, 200), art = rgb(110, 170, 235), motif = "flakes", light = rgb(210, 235, 255) }
T.Desert = { body = rgb(225, 185, 120), patch = rgb(205, 160, 100), rail = rgb(90, 160, 70), corner = rgb(255, 120, 170), mark = rgb(90, 160, 70), art = rgb(90, 160, 70), motif = "diamonds", light = rgb(255, 205, 120) }
T.Boneyard = { body = rgb(60, 55, 70), patch = rgb(85, 80, 95), rail = rgb(230, 225, 210), corner = rgb(230, 225, 210), mark = rgb(230, 225, 210), art = rgb(150, 255, 190), motif = "dots", artNeon = true, light = rgb(150, 255, 190) }
T.Postal = { body = rgb(45, 100, 210), patch = rgb(70, 125, 230), rail = rgb(245, 245, 245), corner = rgb(220, 40, 45), mark = rgb(255, 255, 255), art = rgb(255, 210, 40), motif = "diamonds", light = rgb(140, 180, 255) }
T.Kraken = { body = rgb(90, 40, 120), patch = rgb(130, 60, 160), rail = rgb(40, 20, 60), corner = rgb(230, 100, 180), mark = rgb(230, 100, 180), art = rgb(255, 150, 220), motif = "dots", artNeon = true, light = rgb(230, 110, 200) }
B.THEMES = T
-- the 43 duck crates, in duck tier order (must match CrateConfig.CRATES)
B.ORDER = { "Starter", "BubbleBath", "MudPit", "Beehive", "Toadstool", "Training", "Pond", "Snack", "SnowDay", "Shadow", "DeepMine",
	"Arcane", "Champion", "Desert", "Treasure", "Boneyard", "Orbit", "GoldenKitchen", "Mecha", "Frontier", "Royal", "Harvest", "Rescue",
	"Patrol", "Medic", "Palette", "Mystery", "Carnival", "Postal", "RockstarTour", "DeepSea", "Kraken", "Viking", "Sakura", "KnightsKeep",
	"Heroic", "CrimsonNight", "UFO", "Frostbound", "MoltenCore", "Celestial", "DragonsHoard", "Cosmic" }

local function part(m, name, size, cf, color, o)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	if o then for k, v in pairs(o) do p[k] = v end end
	p.Parent = m
	return p
end
local function pick(v, i) if typeof(v) == "table" then return v[(i - 1) % #v + 1] end return v end

local CH, Y0 = 1.7, 2
local function frameOf(n, up) local c = Vector3.new(0, Y0, 0) + n * CH; return CFrame.fromMatrix(c, up:Cross(n), up, n) end
local FACES = {
	front = frameOf(Vector3.new(0, 0, -1), Vector3.yAxis), back = frameOf(Vector3.new(0, 0, 1), Vector3.yAxis),
	left = frameOf(Vector3.new(-1, 0, 0), Vector3.yAxis), right = frameOf(Vector3.new(1, 0, 0), Vector3.yAxis),
	top = frameOf(Vector3.yAxis, Vector3.new(0, 0, 1)), bottom = frameOf(-Vector3.yAxis, Vector3.new(0, 0, -1)),
}
local function rect(m, name, fcf, u, v, w, h, d, base, color, o)
	return part(m, name, Vector3.new(w, h, d), fcf * CFrame.new(u, v, base + d / 2), color, o)
end
local QMARK = {
	{ -0.75, 0.75, 0.75, 1.15 }, { -0.75, -0.35, 0.35, 0.75 }, { 0.35, 0.75, -0.05, 0.75 }, { -0.2, 0.35, -0.05, 0.35 }, { -0.2, 0.2, -0.6, -0.05 },
}
local DOT = { -0.2, 0.2, -1.12, -0.75 }
local BOLTS = {
	{ { -1.55, 1.45 }, { -1.15, 1.05 }, { -1.4, 0.7 }, { -0.95, 0.3 } },
	{ { 1.6, -0.25 }, { 1.2, -0.55 }, { 1.42, -0.9 }, { 0.95, -1.35 } },
	{ { -1.55, -0.95 }, { -1.1, -1.25 }, { -0.7, -1.15 }, { -0.4, -1.55 } },
}
local TOP_BOLTS = {
	{ { -1.5, 0.25 }, { -0.85, -0.1 }, { -0.3, 0.3 }, { 0.35, -0.1 }, { 1.0, 0.25 }, { 1.5, 0.0 } },
	{ { -1.1, 1.55 }, { -0.75, 1.05 }, { -1.05, 0.75 } },
	{ { 0.8, -0.7 }, { 1.15, -1.1 }, { 0.85, -1.5 } },
}
-- where the small drawings go (clear of the "?" on the sides)
local SIDE_SPOTS = { { -1.3, 1.3, 1 }, { -1.3, 0.45, 0.75 }, { 1.3, 1.05, 0.8 }, { 1.3, -0.55, 1 }, { 1.25, -1.35, 0.7 }, { -1.25, -1.3, 0.85 }, { -0.75, -1.45, 0.6 } }
local TOP_SPOTS = { { -1.0, 1.0, 1 }, { 1.0, 1.05, 0.8 }, { 0, 0, 1.2 }, { -1.05, -1.0, 0.8 }, { 1.0, -1.0, 1 }, { 0.05, 1.35, 0.6 }, { -0.05, -1.35, 0.6 } }

local function bolt(m, fcf, pts, color, mirror, mat)
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local au, bu = a[1] * mirror, b[1] * mirror
		local du, dv = bu - au, b[2] - a[2]
		local len = math.sqrt(du * du + dv * dv)
		local base = 0.012 + (k % 2) * 0.02
		part(m, "Art", Vector3.new(0.07, len + 0.06, 0.02), fcf * CFrame.new((au + bu) / 2, (a[2] + b[2]) / 2, base + 0.01) * CFrame.Angles(0, 0, math.atan2(-du, dv)), color, { Material = mat })
	end
end
-- one small drawing centred at (u, v), scale s
local function motif(m, fcf, kind, u, v, s, color, mat)
	local o = { Material = mat }
	local at = function(base, d, rot) return fcf * CFrame.new(u, v, base + d / 2) * CFrame.Angles(0, 0, math.rad(rot or 0)) end
	if kind == "stars" then
		part(m, "Art", Vector3.new(0.3 * s, 0.3 * s, 0.02), at(0.012, 0.02), color, o)
		part(m, "Art", Vector3.new(0.3 * s, 0.3 * s, 0.02), at(0.032, 0.02, 45), color, o)
	elseif kind == "diamonds" then
		part(m, "Art", Vector3.new(0.3 * s, 0.3 * s, 0.03), at(0.012, 0.03, 45), color, o)
	elseif kind == "dots" then
		local p = part(m, "Art", Vector3.new(0.03, 0.34 * s, 0.34 * s), fcf * CFrame.new(u, v, 0.027) * CFrame.Angles(0, math.rad(90), 0), color, o)
		p.Shape = Enum.PartType.Cylinder
	elseif kind == "flakes" then
		for k, r in ipairs({ 0, 60, -60 }) do part(m, "Art", Vector3.new(0.06, 0.42 * s, 0.02), at(0.012 + (k - 1) * 0.02, 0.02, r), color, o) end
	elseif kind == "plus" then
		part(m, "Art", Vector3.new(0.12 * s, 0.4 * s, 0.02), at(0.012, 0.02), color, o)
		part(m, "Art", Vector3.new(0.4 * s, 0.12 * s, 0.02), at(0.032, 0.02), color, o)
	end
end

------------------------------------------------------------
-- EFFECTS: every crate has its OWN particle (no texture is used by two crates) + its own aura.
--   main  = the crate's themed particle (falls from above, rises from the top or bursts out)
--   aura  = a glow around / under the crate: "ground" (flat ring on the floor), "halo" (soft glow behind it)
--   ring  = optional circle of glowing cubes (spun by the client), light pulse / siren (client: CrateFX)
-- Textures: built-in, from free particle packs and free decals (image ids, see ServerStorage.ParticleTextures).
------------------------------------------------------------
local PT = {
	Bat = "rbxassetid://18356613650",
	Crown = "rbxassetid://90801442894167",
	Diamond = "rbxassetid://871125127",
	Dust = "rbxassetid://1024781782",
	Feather = "rbxassetid://242842525",
	Flame = "rbxassetid://85713311564743",
	Gear = "rbxassetid://183390139",
	GreenGlow = "rbxassetid://105656535781351",
	Heart = "rbxassetid://243134865",
	Lava = "rbxassetid://131667725298540",
	Leaf = "rbxassetid://289092576",
	Lightning = "rbxassetid://243098098",
	MusicNote = "rbxassetid://15454710616",
	Portal = "rbxassetid://18808384606",
	Sakura = "rbxassetid://243344623",
	Skull = "rbxassetid://242223105",
	SnowSoft = "rbxassetid://1865692546",
	Snowflake = "rbxassetid://575880543",
}
local function id(n) return "rbxassetid://" .. n end
local TX = {
	ripple = id(838367768), venom = id(1525327413), vortex = id(1084969997), core4 = id(1084970835), circles = id(1084982817),
	ball = id(11583750711), rays = id(1084999891), goldring = id(1084955488), star = id(13768810492), ring = id(1084952073),
	steam = id(1084987899), softglow = id(867619398), elecring = id(1084955012), cloud = id(6324521395), crescent = id(1084977655),
	shining = id(1084991215), sparkles = id(1053546634), glow = id(4509687978), flame = id(8451174579), flare = id(1085001473),
	lights = id(1084962479), sunrays = id(1084975295), plus = id(1084966670), cross = id(1084979589), splash = id(7016047535),
	glowswirl = id(7833655167), mist = id(9248060680), arc = id(5726444189), confetti = "rbxasset://textures/particles/sparkles_main.dds",
	coreswirl = id(6700009498), beams = id(1053548563), bubbles = id(1084987256), wave1 = id(1084965356), wave2 = id(1084996536),
	pinkswirl = id(7451831540), specks = id(1084976679), bolt = id(1084959583), arcs = id(8084911316), void = id(11446801985),
	dots = id(10205180639), fogwhite = id(7216854591), spike = id(7451697448), wisp = id(10545078665), halo = id(1084950842),
	bits = id(1084969783), galaxy = id(8187308066), nebula = id(10717728332),
}
local function seqOf(c)
	if typeof(c) ~= "table" then return ColorSequence.new(c) end
	local k = {}
	for i, v in ipairs(c) do table.insert(k, ColorSequenceKeypoint.new((i - 1) / math.max(1, #c - 1), v)) end
	return ColorSequence.new(k)
end
local function ns(a, b, c)
	if c then return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) }) end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function plate(m, name, y)
	local p = m:FindFirstChild(name)
	if p then return p end
	return part(m, name, Vector3.new(3.4, 0.1, 3.4), CFrame.new(0, y, 0), Color3.new(1, 1, 1), { Transparency = 1, CanQuery = false, CastShadow = false })
end
local function attach(core, name, y)
	local a = core:FindFirstChild(name) or Instance.new("Attachment")
	a.Name = name; a.Position = Vector3.new(0, y, 0); a.Parent = core
	return a
end
-- MAIN particle styles
local STYLE = {
	fall = { place = "sky", dir = Enum.NormalId.Bottom, speed = { 0.6, 1.1 }, life = { 3, 4 }, spread = 30, rot = 120 },
	rise = { place = "top", dir = Enum.NormalId.Top, speed = { 1, 1.8 }, life = { 1.6, 2.4 }, spread = 25, rot = 40 },
	float = { place = "top", dir = Enum.NormalId.Top, speed = { 0.3, 0.6 }, life = { 2.5, 3.5 }, spread = 60, rot = 30 },
	burst = { place = "top", dir = Enum.NormalId.Top, speed = { 3, 4.5 }, life = { 1.5, 2.2 }, spread = 45, rot = 300, accel = -4, drag = 1 },
	zap = { place = "top", dir = Enum.NormalId.Top, speed = { 4, 7 }, life = { 0.2, 0.45 }, spread = 90, rot = 0 },
	fog = { place = "top", dir = Enum.NormalId.Top, speed = { 0.3, 0.6 }, life = { 2, 3 }, spread = 80, rot = 20, accel = -0.8 },
}
local function mainFX(m, core, F)
	local st = STYLE[F.style]
	local holder = st.place == "sky" and plate(m, "FXSky", 7.2) or plate(m, "FXTop", 4.35)
	local e = Instance.new("ParticleEmitter")
	e.Name = "FX_Main"
	e.Texture = F.tex
	e.Color = seqOf(F.color)
	e.LightEmission = F.light or 0.3
	local sz = (F.size or 0.45) * 1.5
	e.Size = ns(sz, sz * (F.shrink or 0.6))
	e.Transparency = ns(F.fadeIn or 0, 1)
	if F.style ~= "fog" then e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) }) end
	e.Lifetime = NumberRange.new(st.life[1], st.life[2])
	e.Speed = NumberRange.new(st.speed[1], st.speed[2])
	e.SpreadAngle = Vector2.new(st.spread, st.spread)
	e.EmissionDirection = st.dir
	e.Rotation = NumberRange.new(0, F.noRotate and 0 or 360)
	e.RotSpeed = NumberRange.new(-st.rot, st.rot)
	if st.accel then e.Acceleration = Vector3.new(0, st.accel, 0) end
	if st.drag then e.Drag = st.drag end
	if F.style == "fall" then e.Acceleration = Vector3.new(0, -0.3, 0) end
	if F.style == "float" then e.Acceleration = Vector3.new(0, 0.2, 0) end
	e.Rate = (F.rate or 3) * 2.5
	e.Parent = holder
	return e
end
-- AURA styles
local function auraFX(core, A)
	if A.kind == "ground" then
		local a = attach(core, "FXGround", -1.95) -- just above the floor, under the crate
		local e = Instance.new("ParticleEmitter")
		e.Name = "FX_Aura"
		e.Texture = A.tex
		e.Color = seqOf(A.color)
		e.LightEmission = 1
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular -- lies flat on the floor
		e.EmissionDirection = Enum.NormalId.Top
		e.Speed = NumberRange.new(0.01)
		e.Size = ns(4, (A.size or 4.5) * 1.5)
		e.Transparency = ns(0.05, 0.4, 1)
		e.Lifetime = NumberRange.new(A.life or 2)
		e.Rate = A.rate or 2
		e.RotSpeed = NumberRange.new(A.spin or 30)
		e.Rotation = NumberRange.new(0, 360)
		e.LockedToPart = true
		e.Parent = a
	else -- halo: a big soft glow behind / around the crate
		local a = attach(core, "FXHalo", 0)
		local e = Instance.new("ParticleEmitter")
		e.Name = "FX_Aura"
		e.Texture = A.tex
		e.Color = seqOf(A.color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.ZOffset = -1 -- a bit behind the crate
		e.Speed = NumberRange.new(0)
		e.Size = ns((A.size or 5.5), (A.size or 5.5) * 1.15)
		e.Transparency = ns(0.65, 0.55, 1)
		e.Lifetime = NumberRange.new(A.life or 2.5)
		e.Rate = A.rate or 1.5
		e.RotSpeed = NumberRange.new(A.spin or 15)
		e.Rotation = NumberRange.new(0, 360)
		e.LockedToPart = true
		e.Parent = a
	end
end
local function ring(m, color, count)
	local r = Instance.new("Model"); r.Name = "FXRing"
	for k = 0, (count or 12) - 1 do
		local a = math.pi * 2 * k / (count or 12)
		part(r, "RingBit", Vector3.new(0.22, 0.22, 0.22), CFrame.new(math.cos(a) * 3.0, 2.0, math.sin(a) * 3.0) * CFrame.Angles(0, -a, math.rad(45)),
			pick(color, k + 1), { Material = Enum.Material.Neon, CastShadow = false })
	end
	r.Parent = m
	return r
end
local c3 = Color3.fromRGB
-- per crate: main {tex, style, color, size, rate, light}, aura {kind, tex, color, size, spin}, ring, pulse, siren
B.FX = {
	Thunder = { main = { tex = PT.Lightning, style = "zap", color = c3(255, 232, 90), size = 1.2, rate = 3, light = 1 }, aura = { kind = "halo", tex = TX.glow, color = c3(255, 220, 90) }, pulse = true },
	Starter = { main = { tex = PT.Leaf, style = "fall", color = { c3(140, 200, 80), c3(240, 210, 110) }, size = 0.45, rate = 2 }, aura = { kind = "ground", tex = TX.ripple, color = c3(150, 230, 110) } },
	Shadow = { main = { tex = TX.venom, style = "fog", color = c3(110, 60, 170), size = 1.6, rate = 3, light = 0.2 }, aura = { kind = "ground", tex = TX.vortex, color = c3(140, 70, 220), spin = 90 } },
	DeepMine = { main = { tex = PT.Lava, style = "burst", color = c3(255, 170, 90), size = 0.35, rate = 2, noRotate = true }, aura = { kind = "ground", tex = PT.Dust, color = c3(150, 120, 90), size = 5 } },
	Arcane = { main = { tex = TX.core4, style = "float", color = c3(120, 230, 255), size = 0.6, rate = 4, light = 1 }, aura = { kind = "ground", tex = TX.circles, color = c3(180, 110, 255), spin = 40 }, ring = c3(90, 230, 255), pulse = true },
	Champion = { main = { tex = TX.ball, style = "burst", color = c3(255, 255, 255), size = 0.4, rate = 2 }, aura = { kind = "halo", tex = TX.rays, color = c3(120, 230, 110), spin = 20 } },
	Treasure = { main = { tex = PT.Skull, style = "rise", color = c3(255, 245, 220), size = 0.55, rate = 1.5, noRotate = true }, aura = { kind = "ground", tex = TX.goldring, color = c3(255, 210, 60) } },
	Orbit = { main = { tex = TX.star, style = "float", color = { c3(255, 255, 255), c3(150, 200, 255) }, size = 0.6, rate = 4, light = 1 }, aura = { kind = "ground", tex = TX.ring, color = c3(110, 170, 255) }, ring = { c3(255, 255, 255), c3(120, 180, 255) } },
	GoldenKitchen = { main = { tex = TX.steam, style = "rise", color = c3(255, 255, 255), size = 1, rate = 1.2, light = 0 }, aura = { kind = "halo", tex = TX.softglow, color = c3(255, 210, 120) } },
	Mecha = { main = { tex = PT.Gear, style = "rise", color = c3(170, 230, 255), size = 0.6, rate = 1.5, light = 0.5 }, aura = { kind = "ground", tex = TX.elecring, color = c3(60, 230, 255), spin = 120 }, pulse = true },
	Frontier = { main = { tex = TX.cloud, style = "fog", color = c3(215, 180, 130), size = 1.4, rate = 2, light = 0 }, aura = { kind = "ground", tex = TX.crescent, color = c3(240, 200, 120), spin = 60 } },
	Royal = { main = { tex = PT.Crown, style = "rise", color = c3(255, 215, 70), size = 0.6, rate = 1.5, noRotate = true, light = 0.6 }, aura = { kind = "ground", tex = TX.shining, color = c3(190, 110, 255) } },
	Harvest = { main = { tex = TX.sparkles, style = "float", color = c3(230, 255, 120), size = 0.4, rate = 4, light = 1 }, aura = { kind = "halo", tex = TX.glow, color = c3(255, 220, 110) } },
	Rescue = { main = { tex = TX.flame, style = "rise", color = c3(255, 110, 20), size = 0.9, rate = 3, light = 0.4 }, aura = { kind = "halo", tex = TX.flare, color = c3(255, 110, 40) } },
	Patrol = { main = { tex = TX.lights, style = "float", color = { c3(255, 50, 50), c3(60, 120, 255) }, size = 0.5, rate = 3, light = 1 }, aura = { kind = "halo", tex = TX.sunrays, color = c3(120, 120, 255), spin = 40 }, siren = true },
	Medic = { main = { tex = PT.Heart, style = "rise", color = c3(255, 110, 140), size = 0.5, rate = 2, noRotate = true, light = 0.3 }, aura = { kind = "ground", tex = TX.cross, color = c3(110, 230, 180), spin = 20 }, pulse = true },
	Palette = { main = { tex = TX.splash, style = "burst", color = { c3(255, 60, 60), c3(255, 200, 30), c3(70, 200, 90), c3(60, 140, 255), c3(200, 80, 230) }, size = 0.6, rate = 3, light = 0.4 }, aura = { kind = "halo", tex = TX.glowswirl, color = { c3(255, 120, 120), c3(120, 200, 255), c3(255, 230, 120) }, spin = 30 } },
	Mystery = { main = { tex = TX.mist, style = "fog", color = c3(150, 120, 90), size = 1.5, rate = 2, light = 0 }, aura = { kind = "ground", tex = TX.arc, color = c3(230, 200, 140), spin = 50 } },
	Carnival = { main = { tex = TX.confetti, style = "burst", color = { c3(255, 60, 60), c3(255, 210, 40), c3(40, 110, 230), c3(90, 220, 110), c3(255, 120, 200) }, size = 0.6, rate = 4, light = 0.3 }, aura = { kind = "ground", tex = TX.coreswirl, color = c3(255, 200, 60), spin = 70 } },
	RockstarTour = { main = { tex = PT.MusicNote, style = "rise", color = c3(255, 255, 255), size = 0.9, rate = 2, light = 0 }, aura = { kind = "halo", tex = TX.beams, color = c3(255, 70, 200), spin = 25 }, pulse = true },
	DeepSea = { main = { tex = TX.bubbles, style = "rise", color = c3(200, 245, 255), size = 0.5, rate = 3, light = 1 }, aura = { kind = "ground", tex = TX.wave1, color = c3(80, 210, 255) } },
	Viking = { main = { tex = PT.Lightning, style = "zap", color = c3(150, 210, 255), size = 1.5, rate = 3, light = 1 }, aura = { kind = "ground", tex = TX.wave2, color = c3(120, 180, 255) } },
	Sakura = { main = { tex = PT.Sakura, style = "fall", color = c3(255, 200, 220), size = 0.8, rate = 3 }, aura = { kind = "halo", tex = TX.pinkswirl, color = c3(255, 150, 200), spin = 25 } },
	KnightsKeep = { main = { tex = PT.Diamond, style = "float", color = c3(210, 220, 240), size = 0.35, rate = 3, light = 0.8 }, aura = { kind = "ground", tex = TX.specks, color = c3(150, 180, 255) } },
	Heroic = { main = { tex = TX.bolt, style = "zap", color = c3(255, 220, 60), size = 1.0, rate = 3, light = 1 }, aura = { kind = "halo", tex = TX.arcs, color = c3(255, 200, 60), spin = 60 }, pulse = true },
	CrimsonNight = { main = { tex = PT.Bat, style = "float", color = c3(40, 10, 20), size = 0.7, rate = 2, noRotate = true, light = 0 }, aura = { kind = "ground", tex = TX.nebula, color = c3(255, 40, 70), size = 5, spin = 20 }, pulse = true },
	UFO = { main = { tex = TX.dots, style = "rise", color = c3(120, 255, 120), size = 0.5, rate = 4, light = 1 }, aura = { kind = "ground", tex = PT.GreenGlow, color = c3(255, 255, 255), size = 5.5, spin = 60 }, ring = c3(90, 255, 90), pulse = true },
	Frostbound = { main = { tex = PT.SnowSoft, style = "fall", color = c3(255, 255, 255), size = 0.45, rate = 5, light = 1 }, aura = { kind = "ground", tex = PT.Snowflake, color = c3(190, 235, 255), size = 4.5, spin = 15 } },
	MoltenCore = { main = { tex = PT.Flame, style = "rise", color = c3(255, 255, 255), size = 0.8, rate = 3, light = 0.3 }, aura = { kind = "halo", tex = TX.spike, color = c3(255, 90, 20), spin = 10 }, pulse = true },
	Celestial = { main = { tex = PT.Feather, style = "fall", color = c3(255, 255, 255), size = 0.6, rate = 2.5 }, aura = { kind = "ground", tex = TX.halo, color = c3(255, 225, 120), size = 4.5 }, ring = c3(255, 225, 120), pulse = true },
	DragonsHoard = { main = { tex = TX.wisp, style = "rise", color = { c3(255, 200, 60), c3(255, 90, 30) }, size = 0.8, rate = 3, light = 0.4 }, aura = { kind = "ground", tex = TX.bits, color = c3(120, 255, 160), spin = 80 }, pulse = true },
	Cosmic = { main = { tex = PT.Portal, style = "float", color = c3(255, 255, 255), size = 0.8, rate = 3, light = 1 }, aura = { kind = "ground", tex = TX.galaxy, color = c3(200, 160, 255), size = 5.5, spin = 25 }, ring = { c3(150, 220, 255), c3(255, 150, 230), c3(255, 255, 255) }, pulse = true },
	BubbleBath = { main = { tex = TX.bubbles, style = "rise", color = c3(220, 245, 255), size = 0.55, rate = 3, light = 0.8 }, aura = { kind = "halo", tex = TX.softglow, color = c3(160, 220, 255) } },
	MudPit = { main = { tex = TX.mist, style = "fog", color = c3(140, 100, 65), size = 1.4, rate = 2, light = 0 }, aura = { kind = "halo", tex = TX.glow, color = c3(170, 125, 80) } },
	Beehive = { main = { tex = TX.sparkles, style = "float", color = c3(255, 215, 60), size = 0.4, rate = 4, light = 1 }, aura = { kind = "halo", tex = TX.glow, color = c3(255, 210, 60) } },
	Toadstool = { main = { tex = TX.glowswirl, style = "float", color = { c3(255, 120, 120), c3(255, 255, 255) }, size = 0.5, rate = 3, light = 0.5 }, aura = { kind = "halo", tex = TX.softglow, color = c3(255, 120, 120) } },
	Training = { main = { tex = PT.Leaf, style = "fall", color = c3(235, 205, 110), size = 0.45, rate = 2 }, aura = { kind = "halo", tex = TX.rays, color = c3(230, 200, 120), spin = 20 } },
	Pond = { main = { tex = TX.ripple, style = "rise", color = c3(170, 230, 255), size = 0.6, rate = 2, light = 0.6 }, aura = { kind = "halo", tex = TX.softglow, color = c3(120, 200, 255) } },
	Snack = { main = { tex = TX.confetti, style = "burst", color = { c3(235, 55, 45), c3(255, 215, 60), c3(110, 190, 70) }, size = 0.5, rate = 3, light = 0.3 }, aura = { kind = "halo", tex = TX.glow, color = c3(255, 190, 90) } },
	SnowDay = { main = { tex = PT.SnowSoft, style = "fall", color = c3(255, 255, 255), size = 0.45, rate = 4, light = 1 }, aura = { kind = "halo", tex = TX.softglow, color = c3(200, 230, 255) } },
	Desert = { main = { tex = TX.cloud, style = "fog", color = c3(225, 195, 140), size = 1.3, rate = 2, light = 0 }, aura = { kind = "halo", tex = TX.sunrays, color = c3(255, 200, 100), spin = 20 } },
	Boneyard = { main = { tex = TX.wisp, style = "float", color = c3(150, 255, 190), size = 0.7, rate = 3, light = 1 }, aura = { kind = "halo", tex = TX.nebula, color = c3(120, 255, 170), spin = 20 }, pulse = true },
	Postal = { main = { tex = TX.specks, style = "float", color = c3(255, 255, 255), size = 0.5, rate = 3, light = 0.6 }, aura = { kind = "halo", tex = TX.rays, color = c3(120, 170, 255), spin = 25 } },
	Kraken = { main = { tex = TX.bubbles, style = "rise", color = c3(255, 170, 230), size = 0.5, rate = 3, light = 1 }, aura = { kind = "halo", tex = TX.pinkswirl, color = c3(220, 100, 200), spin = 25 }, pulse = true },
}
-- glow colour of each crate (Highlight outline + glow shells)
local GLOW = {
	Thunder = "ffe65a", Starter = "c8e650", Shadow = "9628c8", DeepMine = "ff8c32", Arcane = "c878ff", Champion = "50ff8c",
	Treasure = "ffb428", Orbit = "9696ff", GoldenKitchen = "fff0c8", Mecha = "3cf0ff", Frontier = "dcaa6e", Royal = "ffd278",
	Harvest = "e6dc50", Rescue = "ff6e1e", Patrol = "1e3cff", Medic = "6effd2", Palette = "b4ff3c", Mystery = "ffe6aa",
	Carnival = "ffdc28", RockstarTour = "ff46c8", DeepSea = "28c8ff", Viking = "64a0c8", Sakura = "ffa0c8", KnightsKeep = "d2d7e6",
	Heroic = "ff2832", CrimsonNight = "c80028", UFO = "5aff5a", Frostbound = "aaf0ff", MoltenCore = "ff5a00", Celestial = "fff0be",
	DragonsHoard = "28dc64", Cosmic = "6e3cff",
	BubbleBath = "a0dcff", MudPit = "b4875a", Beehive = "ffd23c", Toadstool = "ff5050", Training = "e6c878", Pond = "64c8ff",
	Snack = "ffb450", SnowDay = "dcf0ff", Desert = "ffc864", Boneyard = "96ffbe", Postal = "5a8cff", Kraken = "e664c8",
}
-- glow strength: 1 = soft (only a faint halo, keeps the crate's own colours), 2 = medium, 3 = strong (neon themes)
local GLOW_LEVEL = {
	Starter = 1, Shadow = 1, Champion = 1, Treasure = 1, GoldenKitchen = 1, Frontier = 1, Royal = 1, Harvest = 1,
	Medic = 1, Palette = 1, Mystery = 1, Carnival = 1, Viking = 1, Sakura = 1, KnightsKeep = 1, CrimsonNight = 1,
	Frostbound = 1, MoltenCore = 1, Celestial = 1,
	Thunder = 2, DeepMine = 2, Orbit = 2, Rescue = 2, Patrol = 2, RockstarTour = 2, Heroic = 2, DragonsHoard = 2, Cosmic = 2,
	Arcane = 3, Mecha = 3, DeepSea = 3, UFO = 3,
	BubbleBath = 1, MudPit = 1, Beehive = 1, Toadstool = 1, Training = 1, Pond = 1, Snack = 1, SnowDay = 1, Desert = 1, Postal = 1,
	Boneyard = 2, Kraken = 2,
}
local SHELLS = {
	[1] = { { "FXShellOuter", 5.0, 0.95 } },
	[2] = { { "FXShell", 4.4, 0.91 }, { "FXShellOuter", 5.0, 0.94 } },
	[3] = { { "FXShell", 4.4, 0.85 }, { "FXShellOuter", 5.0, 0.93 } },
}
for key, lv in pairs(GLOW_LEVEL) do if B.FX[key] then B.FX[key].glowLevel = lv end end
for key, hex in pairs(GLOW) do if B.FX[key] then B.FX[key].glow = Color3.fromHex(hex) end end

function B.addFX(m, core, key, Th)
	local F = B.FX[key]
	if F then
		mainFX(m, core, F.main)
		if F.aura.kind ~= "ground" then auraFX(core, F.aura) end -- (no round glow on the floor under the crate)
		if F.ring then ring(m, F.ring, 12) end
	end
	local l = Instance.new("PointLight")
	l.Name = "FXLight"
	l.Color = Th.light or Th.corner
	l.Range = 11
	l.Brightness = 1.2
	l.Shadows = false
	l.Parent = core
	m:SetAttribute("FXPulse", F ~= nil and F.pulse == true)
	m:SetAttribute("FXSiren", F ~= nil and F.siren == true)
	m:SetAttribute("FXRing", F ~= nil and F.ring ~= nil)
	-- glow: a Highlight in the crate's colour (soft fill + bright outline). Off here; the client (CrateFX)
	-- turns on only the nearest ones, because Roblox draws at most 31 Highlights at a time.
	local g = Instance.new("Highlight")
	g.Name = "FXGlow"
	local gc = (F and F.glow) or Th.light or Th.corner
	g.FillColor = gc
	g.OutlineColor = gc:Lerp(Color3.new(1, 1, 1), 0.3)
	g.FillTransparency = 1 -- outline only: the colour glow comes from the shells below
	g.OutlineTransparency = 0
	g.DepthMode = Enum.HighlightDepthMode.Occluded
	g.Enabled = false
	g.Adornee = m
	g.Parent = m
	-- glow shells: two see-through neon cubes around the crate; the Bloom in Lighting makes them glow softly
	for _, sh in ipairs(SHELLS[(F and F.glowLevel) or 2]) do
		local p = part(m, sh[1], Vector3.new(sh[2], sh[2], sh[2]), CFrame.new(), gc,
			{ Material = Enum.Material.Neon, Transparency = sh[3], CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false })
		p.CFrame = core.CFrame
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the whole crate arrives at once (never half drawn)
	game:GetService("CollectionService"):AddTag(m, "CrateFX")
end

function B.build(name, themeKey)
	local Th = T[themeKey or "Thunder"]
	local m = Instance.new("Model")
	m.Name = name or "MysteryCrate"
	local neon = Enum.Material.Neon
	local core = part(m, "Core", Vector3.new(3.4, 3.4, 3.4), CFrame.new(0, Y0, 0), Th.body, { CanCollide = true })
	local R = CH + 0.15
	for _, a in ipairs({ -1, 1 }) do
		for _, b in ipairs({ -1, 1 }) do
			part(m, "Rail", Vector3.new(0.3, 3.4, 0.3), CFrame.new(a * R, Y0, b * R), Th.rail, { CanCollide = true })
			part(m, "Rail", Vector3.new(3.4, 0.3, 0.3), CFrame.new(0, Y0 + a * R, b * R), Th.rail, { CanCollide = true })
			part(m, "Rail", Vector3.new(0.3, 0.3, 3.4), CFrame.new(a * R, Y0 + b * R, 0), Th.rail, { CanCollide = true })
			for _, c in ipairs({ -1, 1 }) do
				part(m, "CornerCube", Vector3.new(0.4, 0.4, 0.4), CFrame.new(a * 1.9, Y0 + b * 1.9, c * 1.9), Th.corner,
					{ CanCollide = true, Material = Th.cornerNeon and neon or Enum.Material.SmoothPlastic })
			end
		end
	end
	local artMat = Th.artNeon and neon or Enum.Material.SmoothPlastic
	local n = 0
	for i, f in ipairs({ "front", "right", "back", "left", "top", "bottom" }) do
		local fcf = FACES[f]
		local mirror = (i % 2 == 0) and -1 or 1
		for k, p in ipairs({ { -0.9, 0.9, 1.2, 0.9 }, { 0.8, -0.8, 1.3, 1.0 }, { 0.6, 1.1, 0.8, 0.6 } }) do
			rect(m, "Patch", fcf, p[1] * mirror, p[2], p[3], p[4], 0.01, 0, pick(Th.patch, k + i))
		end
		local side = not (f == "top" or f == "bottom")
		if side then
			for _, q in ipairs(QMARK) do
				rect(m, "QuestionMark", fcf, (q[1] + q[2]) / 2, (q[3] + q[4]) / 2, q[2] - q[1], q[4] - q[3], 0.18, 0.012, Th.mark, { Material = Th.markNeon and neon or Enum.Material.SmoothPlastic })
			end
			rect(m, "QuestionDot", fcf, (DOT[1] + DOT[2]) / 2, (DOT[3] + DOT[4]) / 2, DOT[2] - DOT[1], DOT[4] - DOT[3], 0.18, 0.012, Th.mark, { Material = Th.markNeon and neon or Enum.Material.SmoothPlastic })
		end
		if Th.motif == "bolts" then
			for _, pts in ipairs(side and BOLTS or TOP_BOLTS) do n += 1; bolt(m, fcf, pts, pick(Th.art, n), mirror, artMat) end
		else
			for _, sp in ipairs(side and SIDE_SPOTS or TOP_SPOTS) do
				n += 1
				motif(m, fcf, Th.motif, sp[1] * mirror, sp[2], sp[3], pick(Th.art, n), artMat)
			end
		end
	end
	B.addFX(m, core, themeKey or "Thunder", Th)
	m.PrimaryPart = core
	core.PivotOffset = CFrame.new(0, -Y0 - 0.1, 0) -- pivot = bottom centre (under the corner cubes)
	m:SetAttribute("Theme", themeKey or "Thunder")
	return m
end
function B.buildAll(folder)
	for tier, key in ipairs(B.ORDER) do
		local nm = key .. "Crate"
		local old = folder:FindFirstChild(nm)
		if old then old:Destroy() end
		local m = B.build(nm, key)
		m:SetAttribute("DuckTier", tier)
		-- theme colours for the UI (the crate menu uses them)
		local Th = T[key]
		m:SetAttribute("ColorBody", Th.body)
		m:SetAttribute("ColorRail", Th.rail)
		m:SetAttribute("ColorCorner", Th.corner)
		m:SetAttribute("ColorGlow", (B.FX[key] and B.FX[key].glow) or Th.light or Th.corner)
		m.Parent = folder
	end
end
return B
