-- Duck Evolution - PRODUCT models: what each duck makes (DuckConfig.Levels[*].egg = style key, eggName = its name).
-- Usage: local p = EggModels.build("Football", cframe, scale) -> Model "Egg" (PrimaryPart = Shell)
-- Every product is ~0.9 studs tall around its pivot and built from small voxel blocks (lego-like, chunky).
-- The COLLISION core is the same for all of them: an invisible Shell 0.7 x 0.66 x 0.7 + CapTop / CapBottom
-- (0.9 tall in total), so every product behaves exactly like the old eggs in the box (physics, capacity).
-- The visible blocks never collide (the server welds them to the Shell, massless).

local O = {}
local rgb = Color3.fromRGB
local SMOOTH = Enum.SurfaceType.Smooth
local NEON, GLASS, METAL = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal

local function part(m, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = typeof(cf) == "CFrame" and cf or CFrame.new(cf)
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.TopSurface = SMOOTH
	p.BottomSurface = SMOOTH
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = m
	return p
end

-- the invisible collision core (same for every product)
local function core(m)
	local s = part(m, "Shell", Vector3.new(0.7, 0.66, 0.7), Vector3.zero, Color3.new(1, 1, 1))
	s.Transparency = 1
	part(m, "CapTop", Vector3.new(0.5, 0.12, 0.5), Vector3.new(0, 0.39, 0), Color3.new(1, 1, 1)).Transparency = 1
	part(m, "CapBottom", Vector3.new(0.5, 0.12, 0.5), Vector3.new(0, -0.39, 0), Color3.new(1, 1, 1)).Transparency = 1
	m.PrimaryPart = s
	return s
end

-- a voxel block
local function box(m, color, sx, sy, sz, x, y, z, mat)
	return part(m, "Vox", Vector3.new(sx, sy, sz), Vector3.new(x or 0, y or 0, z or 0), color, mat)
end
-- a rotated voxel block
local function boxR(m, color, sx, sy, sz, cf, mat)
	return part(m, "Vox", Vector3.new(sx, sy, sz), cf, color, mat)
end
-- a block with bevelled (stepped) edges: 3 crossing boxes
local function blob(m, color, sx, sy, sz, x, y, z, s, mat)
	s = s or 0.08
	x, y, z = x or 0, y or 0, z or 0
	box(m, color, sx, sy - 2 * s, sz - 2 * s, x, y, z, mat)
	box(m, color, sx - 2 * s, sy, sz - 2 * s, x, y, z, mat)
	box(m, color, sx - 2 * s, sy - 2 * s, sz, x, y, z, mat)
end
-- a round voxel ball: a cube with a square bump on every face
local function sphere(m, color, d, x, y, z, mat)
	x, y, z = x or 0, y or 0, z or 0
	box(m, color, d * 0.8, d * 0.8, d * 0.8, x, y, z, mat)
	box(m, color, d, d * 0.52, d * 0.52, x, y, z, mat)
	box(m, color, d * 0.52, d, d * 0.52, x, y, z, mat)
	box(m, color, d * 0.52, d * 0.52, d, x, y, z, mat)
end
-- a small square on a face of a block centred at c with half sizes h: face "F" (-Z) "B" "L" (-X) "R" "T" (top)
local function dot(m, color, face, c, h, u, v, w, hh, mat)
	local t = 0.03
	if face == "F" then return box(m, color, w, hh, t, c.X + u, c.Y + v, c.Z - h.Z - t / 2, mat)
	elseif face == "B" then return box(m, color, w, hh, t, c.X - u, c.Y + v, c.Z + h.Z + t / 2, mat)
	elseif face == "L" then return box(m, color, t, hh, w, c.X - h.X - t / 2, c.Y + v, c.Z - u, mat)
	elseif face == "R" then return box(m, color, t, hh, w, c.X + h.X + t / 2, c.Y + v, c.Z + u, mat)
	else return box(m, color, w, t, hh, c.X + u, c.Y + h.Y + t / 2, c.Z + v, mat) end
end

local WHITE, BLACK, CREAM = rgb(250, 250, 250), rgb(30, 30, 36), rgb(255, 246, 222)
local GOLD, RED, BROWN = rgb(255, 200, 40), rgb(210, 40, 45), rgb(120, 75, 40)

local S = {}

S.Original = function(m) -- a classic voxel egg: stepped round shape, warm cream with speckles and a shine
	local C1, C2 = rgb(255, 244, 215), rgb(240, 222, 185)
	box(m, C2, 0.46, 0.06, 0.46, 0, -0.42, 0)
	blob(m, C1, 0.7, 0.5, 0.7, 0, -0.14, 0, 0.09)
	blob(m, C1, 0.6, 0.18, 0.6, 0, 0.2, 0, 0.06)
	box(m, C1, 0.44, 0.1, 0.44, 0, 0.33, 0)
	box(m, C1, 0.26, 0.06, 0.26, 0, 0.41, 0)
	local c, h = Vector3.new(0, -0.14, 0), Vector3.new(0.35, 0.25, 0.35)
	dot(m, C2, "F", c, h, 0.14, 0.05, 0.08, 0.08); dot(m, C2, "R", c, h, -0.1, -0.08, 0.07, 0.07); dot(m, C2, "B", c, h, 0.05, 0.1, 0.08, 0.08)
	dot(m, WHITE, "F", c, h, -0.15, 0.12, 0.08, 0.14)
end

S.Rubber = function(m) -- a pink soap bar with bubbles on top
	local SOAP, SOAP2, BUB = rgb(255, 170, 205), rgb(255, 140, 185), rgb(215, 240, 255)
	blob(m, SOAP, 0.86, 0.38, 0.6, 0, -0.22, 0, 0.07)
	box(m, SOAP2, 0.5, 0.03, 0.22, 0, -0.015, 0) -- pressed logo
	local b = part(m, "Bubble", Vector3.new(0.34, 0.34, 0.34), Vector3.new(-0.12, 0.16, 0.02), BUB, GLASS); b.Shape = Enum.PartType.Ball; b.Transparency = 0.25
	b = part(m, "Bubble", Vector3.new(0.24, 0.24, 0.24), Vector3.new(0.2, 0.1, -0.08), BUB, GLASS); b.Shape = Enum.PartType.Ball; b.Transparency = 0.25
	b = part(m, "Bubble", Vector3.new(0.16, 0.16, 0.16), Vector3.new(0.08, 0.36, 0.05), BUB, GLASS); b.Shape = Enum.PartType.Ball; b.Transparency = 0.25
	box(m, WHITE, 0.06, 0.06, 0.03, -0.17, 0.22, -0.16) -- shine on the big bubble
end

S.Mud = function(m) -- a mud pie in a tin with a worm on top
	local TIN, MUD, MUD2, WORM = rgb(190, 195, 205), rgb(115, 78, 45), rgb(90, 60, 35), rgb(240, 140, 150)
	box(m, TIN, 0.8, 0.16, 0.8, 0, -0.38, 0, METAL)
	blob(m, MUD, 0.86, 0.22, 0.86, 0, -0.2, 0, 0.06)
	blob(m, MUD2, 0.6, 0.2, 0.6, 0, 0.0, 0, 0.06)
	box(m, MUD, 0.32, 0.1, 0.3, 0.05, 0.14, -0.05)
	box(m, MUD2, 0.08, 0.18, 0.08, -0.25, -0.15, -0.44) -- drips
	box(m, MUD2, 0.08, 0.12, 0.08, 0.28, -0.18, -0.44)
	box(m, WORM, 0.1, 0.24, 0.1, 0.2, 0.18, 0.12)
	box(m, WORM, 0.1, 0.1, 0.2, 0.2, 0.3, 0.04)
	box(m, BLACK, 0.03, 0.03, 0.03, 0.17, 0.31, -0.07)
	box(m, BLACK, 0.03, 0.03, 0.03, 0.23, 0.31, -0.07)
end

S.Bee = function(m) -- a clay honey pot with honey dripping over the rim and a dipper
	local POT, POT2, HONEY = rgb(200, 120, 55), rgb(170, 95, 40), rgb(255, 185, 25)
	blob(m, POT, 0.72, 0.56, 0.72, 0, -0.16, 0, 0.1)
	box(m, POT2, 0.5, 0.1, 0.5, 0, 0.16, 0)
	box(m, POT, 0.6, 0.08, 0.6, 0, 0.24, 0)
	box(m, HONEY, 0.5, 0.04, 0.5, 0, 0.29, 0)
	for _, d in ipairs({ { -0.15, 0.12 }, { 0.12, 0.2 }, { 0.22, 0.08 } }) do box(m, HONEY, 0.1, d[2], 0.03, d[1], 0.24 - d[2] / 2, -0.315) end
	box(m, HONEY, 0.03, 0.16, 0.1, 0.315, 0.16, 0.1)
	box(m, POT2, 0.6, 0.08, 0.03, 0, -0.18, -0.365) -- band
	boxR(m, BROWN, 0.05, 0.45, 0.05, CFrame.new(0.12, 0.42, 0.05) * CFrame.Angles(0, 0, -0.35))
	box(m, HONEY, 0.14, 0.12, 0.14, 0.04, 0.3, 0.05)
end

S.Mushroom = function(m) -- a red toadstool with white dots
	local STEM, CAP, GILL = rgb(250, 242, 225), rgb(220, 40, 45), rgb(235, 215, 185)
	box(m, STEM, 0.3, 0.42, 0.3, 0, -0.24, 0)
	box(m, STEM, 0.38, 0.08, 0.38, 0, -0.41, 0)
	box(m, GILL, 0.7, 0.05, 0.7, 0, -0.02, 0)
	blob(m, CAP, 0.86, 0.26, 0.86, 0, 0.12, 0, 0.07)
	blob(m, CAP, 0.56, 0.16, 0.56, 0, 0.3, 0, 0.05)
	local c, h = Vector3.new(0, 0.12, 0), Vector3.new(0.43, 0.13, 0.43)
	for _, f in ipairs({ "F", "B", "L", "R" }) do dot(m, WHITE, f, c, h, 0.15, 0.0, 0.14, 0.1) end
	box(m, WHITE, 0.12, 0.03, 0.12, 0.13, 0.395, -0.1)
	box(m, WHITE, 0.1, 0.03, 0.1, -0.14, 0.395, 0.12)
	box(m, WHITE, 0.1, 0.03, 0.1, 0.33, 0.265, 0.28)
end

S.Dummy = function(m) -- a bale of hay with two twine bands
	local HAY, HAY2, TWINE = rgb(230, 195, 95), rgb(205, 165, 70), rgb(150, 60, 40)
	blob(m, HAY, 0.86, 0.62, 0.66, 0, -0.1, 0, 0.06)
	for _, x in ipairs({ -0.22, 0.22 }) do box(m, TWINE, 0.07, 0.64, 0.68, x, -0.1, 0) end
	local c, h = Vector3.new(0, -0.1, 0), Vector3.new(0.43, 0.31, 0.33)
	for _, d in ipairs({ { "F", 0.05, 0.1 }, { "F", -0.36, -0.12 }, { "B", 0.1, -0.05 }, { "L", 0.1, 0.12 }, { "R", -0.1, -0.1 } }) do
		dot(m, HAY2, d[1], c, h, d[2], d[3], 0.12, 0.05)
	end
	for _, s in ipairs({ { -0.3, 0.25, 0.3 }, { 0.05, 0.28, -0.1 }, { 0.32, 0.25, 0.15 } }) do
		boxR(m, HAY2, 0.04, 0.18, 0.04, CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0.3, 0, s[1]))
	end
end

S.Goose = function(m) -- a loaf of bread with cuts on the top
	local CRUST, CRUST2, INSIDE = rgb(205, 140, 70), rgb(170, 105, 50), rgb(245, 220, 165)
	blob(m, CRUST, 0.86, 0.42, 0.58, 0, -0.2, 0, 0.07)
	blob(m, CRUST2, 0.76, 0.2, 0.5, 0, 0.08, 0, 0.06)
	for _, x in ipairs({ -0.22, 0.02, 0.26 }) do boxR(m, INSIDE, 0.06, 0.03, 0.36, CFrame.new(x, 0.19, 0) * CFrame.Angles(0, 0.5, 0)) end
	box(m, INSIDE, 0.03, 0.3, 0.42, -0.445, -0.16, 0) -- the cut end
	box(m, INSIDE, 0.03, 0.12, 0.34, -0.395, 0.06, 0)
end

S.Chubby = function(m) -- a burger: bun, patty, cheese, lettuce, tomato and sesame seeds
	local BUN, PATTY, CHEESE, LETTUCE, TOMATO = rgb(225, 160, 80), rgb(100, 60, 35), rgb(255, 200, 40), rgb(110, 190, 60), rgb(220, 50, 45)
	blob(m, BUN, 0.8, 0.16, 0.8, 0, -0.37, 0, 0.05)
	blob(m, PATTY, 0.84, 0.14, 0.84, 0, -0.22, 0, 0.04)
	box(m, CHEESE, 0.86, 0.04, 0.86, 0, -0.13, 0)
	box(m, CHEESE, 0.14, 0.1, 0.03, 0.2, -0.18, -0.445)
	box(m, CHEESE, 0.03, 0.08, 0.14, 0.445, -0.17, -0.1)
	box(m, LETTUCE, 0.9, 0.04, 0.9, 0, -0.09, 0)
	for _, d in ipairs({ { -0.3, -0.45 }, { 0.1, -0.45 }, { 0.45, 0.2 }, { -0.45, 0.1 } }) do box(m, LETTUCE, 0.12, 0.06, 0.12, d[1], -0.11, d[2]) end
	box(m, TOMATO, 0.76, 0.05, 0.76, 0, -0.045, 0)
	blob(m, BUN, 0.82, 0.3, 0.82, 0, 0.13, 0, 0.08)
	blob(m, BUN, 0.56, 0.08, 0.56, 0, 0.3, 0, 0.04)
	for _, s in ipairs({ { -0.15, -0.1 }, { 0.12, 0.08 }, { 0.2, -0.18 }, { -0.1, 0.18 }, { 0.32, 0.25 } }) do box(m, CREAM, 0.07, 0.03, 0.04, s[1], 0.35, s[2]) end
end

S.Snowman = function(m) -- a big snowball with a few icy blue bits
	local SNOW, ICE = rgb(248, 252, 255), rgb(200, 225, 248)
	sphere(m, SNOW, 0.86, 0, -0.02, 0)
	local c, h = Vector3.new(0, -0.02, 0), Vector3.new(0.43, 0.43, 0.43)
	dot(m, ICE, "F", c, h, -0.12, 0.08, 0.12, 0.1); dot(m, ICE, "R", c, h, 0.1, -0.1, 0.1, 0.1); dot(m, ICE, "L", c, h, -0.05, 0.12, 0.1, 0.08)
	dot(m, ICE, "B", c, h, 0.08, -0.05, 0.12, 0.12); dot(m, ICE, "T", c, h, 0.1, -0.1, 0.1, 0.1)
	dot(m, WHITE, "F", c, h, 0.12, 0.2, 0.08, 0.06)
end

S.Ninja = function(m) -- an onigiri (rice ball triangle) wrapped in nori
	local RICE, NORI = rgb(250, 250, 245), rgb(30, 45, 35)
	box(m, RICE, 0.84, 0.24, 0.5, 0, -0.32, 0)
	box(m, RICE, 0.66, 0.22, 0.5, 0, -0.09, 0)
	box(m, RICE, 0.46, 0.2, 0.5, 0, 0.12, 0)
	box(m, RICE, 0.26, 0.16, 0.5, 0, 0.3, 0)
	box(m, NORI, 0.42, 0.34, 0.54, 0, -0.27, 0)
	for _, d in ipairs({ { -0.28, 0.0 }, { 0.22, 0.18 }, { 0.1, -0.05 } }) do box(m, rgb(235, 225, 190), 0.04, 0.04, 0.03, d[1], d[2], -0.265) end -- sesame
end

S.Miner = function(m) -- a grey rock full of gold nuggets (and one blue gem)
	local ROCK, ROCK2 = rgb(130, 128, 135), rgb(105, 103, 110)
	blob(m, ROCK, 0.8, 0.68, 0.74, 0, -0.08, 0, 0.1)
	box(m, ROCK2, 0.4, 0.12, 0.4, 0.1, 0.3, 0.05)
	local c, h = Vector3.new(0, -0.08, 0), Vector3.new(0.4, 0.34, 0.37)
	for _, d in ipairs({ { "F", -0.15, 0.1, 0.16 }, { "F", 0.18, -0.12, 0.12 }, { "R", 0.05, 0.08, 0.16 }, { "L", -0.1, -0.1, 0.14 }, { "B", 0.1, 0.12, 0.14 }, { "T", -0.15, 0.1, 0.16 } }) do
		local p = dot(m, GOLD, d[1], c, h, d[2], d[3], d[4], d[4], METAL)
		p.Size += (d[1] == "F" or d[1] == "B") and Vector3.new(0, 0, 0.05) or ((d[1] == "T") and Vector3.new(0, 0.05, 0) or Vector3.new(0.05, 0, 0))
	end
	dot(m, rgb(80, 200, 255), "F", c, h, 0.12, 0.18, 0.1, 0.1, NEON)
end

S.Wizard = function(m) -- a round potion bottle with purple magic, a cork and a label
	local GLASSC, POTION, CORK = rgb(200, 230, 255), rgb(170, 70, 255), rgb(180, 130, 80)
	blob(m, POTION, 0.56, 0.44, 0.56, 0, -0.2, 0, 0.08, NEON)
	local g = part(m, "Glass", Vector3.new(0.68, 0.56, 0.68), Vector3.new(0, -0.17, 0), GLASSC, GLASS); g.Transparency = 0.55
	box(m, GLASSC, 0.24, 0.18, 0.24, 0, 0.19, 0, GLASS).Transparency = 0.4
	box(m, CORK, 0.22, 0.14, 0.22, 0, 0.34, 0)
	box(m, rgb(250, 240, 210), 0.3, 0.2, 0.03, 0, -0.17, -0.355)
	box(m, rgb(120, 60, 200), 0.12, 0.08, 0.03, 0, -0.17, -0.37)
	box(m, WHITE, 0.06, 0.18, 0.03, -0.24, -0.05, -0.355) -- shine
end

S.Football = function(m) -- a voxel football: white ball with black patches
	sphere(m, WHITE, 0.86, 0, 0, 0)
	local c, h = Vector3.zero, Vector3.new(0.43, 0.43, 0.43)
	for _, f in ipairs({ "F", "B", "L", "R", "T" }) do dot(m, BLACK, f, c, h, 0, 0, 0.24, 0.24) end
	local hc = Vector3.new(0.344, 0.344, 0.344) -- (corner patches sit on the inner cube, beside the bumps)
	for _, f in ipairs({ "F", "B", "L", "R" }) do
		dot(m, BLACK, f, c, hc, 0.3, 0.3, 0.1, 0.1); dot(m, BLACK, f, c, hc, -0.3, -0.3, 0.1, 0.1)
	end
end

S.Cactus = function(m) -- a little cactus in a terracotta pot, with a pink flower
	local POT, POT2, SOIL, GREEN, GREEN2 = rgb(205, 105, 60), rgb(170, 80, 45), rgb(95, 65, 40), rgb(95, 175, 75), rgb(70, 145, 55)
	box(m, POT, 0.56, 0.32, 0.56, 0, -0.29, 0)
	box(m, POT2, 0.66, 0.1, 0.66, 0, -0.1, 0)
	box(m, SOIL, 0.5, 0.03, 0.5, 0, -0.045, 0)
	blob(m, GREEN, 0.3, 0.56, 0.3, 0, 0.22, 0, 0.05)
	box(m, GREEN, 0.18, 0.1, 0.12, -0.22, 0.16, 0)
	box(m, GREEN, 0.12, 0.2, 0.12, -0.28, 0.26, 0)
	box(m, GREEN, 0.18, 0.1, 0.12, 0.22, 0.24, 0)
	box(m, GREEN, 0.12, 0.16, 0.12, 0.28, 0.32, 0)
	for _, s in ipairs({ { 0, 0.1, -0.165 }, { 0, 0.32, -0.165 }, { 0.165, 0.2, 0 }, { -0.165, 0.38, 0 } }) do box(m, rgb(250, 245, 215), 0.04, 0.04, 0.04, s[1], s[2], s[3]) end
	box(m, GREEN2, 0.04, 0.5, 0.03, 0.08, 0.2, -0.16)
	box(m, rgb(255, 110, 170), 0.16, 0.08, 0.16, 0, 0.52, 0)
	box(m, rgb(255, 220, 60), 0.07, 0.04, 0.07, 0, 0.57, 0)
end

S.Pirate = function(m) -- a treasure chest with gold bands, a lock and coins peeking out
	local WOOD, WOOD2 = rgb(135, 85, 45), rgb(105, 65, 35)
	box(m, WOOD, 0.84, 0.44, 0.6, 0, -0.2, 0)
	box(m, WOOD2, 0.86, 0.06, 0.62, 0, 0.02, 0)
	box(m, GOLD, 0.6, 0.06, 0.4, 0, 0.07, 0, METAL) -- coins
	box(m, WOOD, 0.84, 0.16, 0.6, 0, 0.15, 0.03)
	box(m, WOOD, 0.7, 0.1, 0.6, 0, 0.28, 0.03)
	for _, x in ipairs({ -0.3, 0.3 }) do
		box(m, GOLD, 0.08, 0.46, 0.62, x, -0.2, 0, METAL)
		box(m, GOLD, 0.08, 0.28, 0.62, x, 0.2, 0.03, METAL)
	end
	box(m, GOLD, 0.16, 0.18, 0.04, 0, -0.04, -0.32, METAL)
	box(m, BLACK, 0.05, 0.07, 0.03, 0, -0.06, -0.345)
	box(m, rgb(220, 50, 60), 0.08, 0.08, 0.08, 0.15, 0.12, -0.15) -- ruby
end

S.Skeleton = function(m) -- a cartoon skull
	local BONE, BONE2, HOLE = rgb(240, 236, 222), rgb(215, 208, 190), rgb(35, 32, 40)
	blob(m, BONE, 0.76, 0.56, 0.72, 0, 0.08, 0, 0.1)
	box(m, BONE, 0.52, 0.22, 0.56, 0, -0.29, -0.04)
	for _, x in ipairs({ -0.17, 0.17 }) do box(m, HOLE, 0.18, 0.2, 0.03, x, 0.06, -0.365) end
	box(m, HOLE, 0.08, 0.1, 0.03, 0, -0.1, -0.365)
	for _, x in ipairs({ -0.15, -0.05, 0.05, 0.15 }) do box(m, BONE2, 0.03, 0.14, 0.03, x, -0.29, -0.335) end
	box(m, BONE2, 0.04, 0.2, 0.03, 0.22, 0.28, -0.355) -- crack
end

S.Astronaut = function(m) -- a grey moon rock with craters and glowing specks
	local ROCK, ROCK2, CRATER = rgb(175, 178, 188), rgb(150, 152, 162), rgb(120, 122, 132)
	sphere(m, ROCK, 0.84, 0, 0, 0)
	local c, h = Vector3.zero, Vector3.new(0.42, 0.42, 0.42)
	for _, d in ipairs({ { "F", -0.12, 0.1, 0.2 }, { "R", 0.1, -0.1, 0.18 }, { "T", 0.05, 0.05, 0.22 }, { "B", -0.05, 0.08, 0.2 }, { "L", 0.12, -0.12, 0.16 } }) do
		dot(m, ROCK2, d[1], c, h, d[2], d[3], d[4] + 0.06, d[4] + 0.06)
		local p = dot(m, CRATER, d[1], c, h, d[2], d[3], d[4] - 0.04, d[4] - 0.04)
		p.CFrame += (p.Position - c).Unit * 0.012
	end
	dot(m, rgb(120, 200, 255), "F", c, h, 0.16, -0.18, 0.06, 0.06, NEON)
	dot(m, rgb(120, 200, 255), "R", c, h, -0.18, 0.16, 0.05, 0.05, NEON)
end

S.Chef = function(m) -- a roast chicken on a plate (golden, with two drumsticks and a bit of parsley)
	local ROAST, ROAST2, SHINE, BONE, PLATE = rgb(205, 125, 55), rgb(170, 95, 40), rgb(235, 165, 85), rgb(250, 240, 215), rgb(245, 245, 250)
	box(m, PLATE, 0.9, 0.05, 0.9, 0, -0.42, 0)
	blob(m, ROAST, 0.78, 0.42, 0.6, 0, -0.17, 0.04, 0.09)
	blob(m, ROAST2, 0.58, 0.14, 0.46, 0, 0.08, 0.06, 0.05)
	box(m, SHINE, 0.3, 0.03, 0.2, -0.05, 0.165, 0.0)
	for _, s in ipairs({ -1, 1 }) do
		boxR(m, ROAST, 0.2, 0.26, 0.2, CFrame.new(s * 0.22, -0.02, -0.28) * CFrame.Angles(0.5, 0, s * 0.3))
		boxR(m, BONE, 0.07, 0.16, 0.07, CFrame.new(s * 0.27, 0.13, -0.38) * CFrame.Angles(0.5, 0, s * 0.3))
		box(m, BONE, 0.11, 0.06, 0.11, s * 0.29, 0.21, -0.42)
	end
	for _, p in ipairs({ { 0.35, 0.3 }, { -0.36, 0.3 }, { 0.38, -0.3 } }) do box(m, rgb(80, 170, 60), 0.1, 0.05, 0.1, p[1], -0.37, p[2]) end
end

S.Robot = function(m) -- a battery with a copper top and a glowing bolt
	local BODY, TOP, TERM = rgb(40, 42, 50), rgb(220, 140, 50), rgb(200, 205, 215)
	blob(m, BODY, 0.56, 0.6, 0.56, 0, -0.14, 0, 0.07)
	blob(m, TOP, 0.56, 0.2, 0.56, 0, 0.24, 0, 0.07, METAL)
	box(m, TERM, 0.18, 0.06, 0.18, 0, 0.37, 0, METAL)
	box(m, TERM, 0.56, 0.04, 0.56, 0, 0.14, 0, METAL)
	local Y = rgb(255, 230, 50)
	boxR(m, Y, 0.07, 0.22, 0.03, CFrame.new(-0.03, -0.06, -0.295) * CFrame.Angles(0, 0, 0.45), NEON)
	boxR(m, Y, 0.07, 0.22, 0.04, CFrame.new(0.03, -0.24, -0.3) * CFrame.Angles(0, 0, 0.45), NEON)
	box(m, Y, 0.1, 0.04, 0.03, 0.0, -0.15, -0.297, NEON)
end

S.Cowboy = function(m) -- a cowboy boot with stitching and a silver spur
	local LEATHER, DARK, STITCH = rgb(150, 90, 45), rgb(100, 58, 30), rgb(235, 200, 140)
	box(m, LEATHER, 0.36, 0.5, 0.4, -0.1, 0.12, 0)
	box(m, DARK, 0.4, 0.08, 0.44, -0.1, 0.38, 0)
	blob(m, LEATHER, 0.76, 0.24, 0.4, 0.08, -0.26, 0, 0.06)
	box(m, LEATHER, 0.16, 0.14, 0.34, 0.5, -0.31, 0)
	box(m, DARK, 0.2, 0.12, 0.4, -0.2, -0.43, 0)
	box(m, DARK, 0.52, 0.05, 0.4, 0.25, -0.405, 0)
	for _, y in ipairs({ 0.0, 0.2 }) do box(m, STITCH, 0.24, 0.04, 0.03, -0.1, y, -0.215) end
	box(m, STITCH, 0.04, 0.3, 0.03, -0.1, 0.1, -0.215)
	box(m, rgb(200, 205, 215), 0.06, 0.06, 0.18, -0.33, -0.26, 0, METAL)
	boxR(m, GOLD, 0.12, 0.12, 0.03, CFrame.new(-0.37, -0.26, 0) * CFrame.Angles(0, math.rad(90), math.rad(45)), METAL)
end

S.King = function(m) -- a golden crown with red velvet, jewels and spikes
	local VELVET = rgb(170, 25, 45)
	blob(m, VELVET, 0.6, 0.36, 0.6, 0, -0.02, 0, 0.08)
	box(m, GOLD, 0.82, 0.3, 0.82, 0, -0.27, 0, METAL)
	box(m, GOLD, 0.86, 0.06, 0.86, 0, -0.42, 0, METAL)
	for _, p in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
		box(m, GOLD, 0.14, (p[1] == 0 or p[2] == 0) and 0.28 or 0.2, 0.14, p[1] * 0.34, -0.02, p[2] * 0.34, METAL)
	end
	box(m, GOLD, 0.06, 0.18, 0.06, 0, 0.25, 0, METAL)
	box(m, GOLD, 0.16, 0.06, 0.06, 0, 0.29, 0, METAL)
	local c, h = Vector3.new(0, -0.27, 0), Vector3.new(0.41, 0.15, 0.41)
	dot(m, RED, "F", c, h, 0, 0, 0.14, 0.12); dot(m, rgb(40, 110, 255), "R", c, h, 0, 0, 0.12, 0.12)
	dot(m, rgb(40, 200, 90), "L", c, h, 0, 0, 0.12, 0.12); dot(m, RED, "B", c, h, 0, 0, 0.12, 0.12)
	dot(m, WHITE, "F", c, h, -0.25, 0, 0.06, 0.06); dot(m, WHITE, "F", c, h, 0.25, 0, 0.06, 0.06)
end

S.Farmer = function(m) -- an orange pumpkin with grooves, a stem and a leaf
	local ORANGE, GROOVE, STEM, LEAF = rgb(250, 140, 30), rgb(215, 105, 20), rgb(110, 80, 40), rgb(90, 170, 60)
	blob(m, ORANGE, 0.86, 0.62, 0.8, 0, -0.1, 0, 0.12)
	local c, h = Vector3.new(0, -0.1, 0), Vector3.new(0.43, 0.31, 0.4)
	for _, f in ipairs({ "F", "B" }) do for _, u in ipairs({ -0.18, 0.18 }) do dot(m, GROOVE, f, c, h, u, 0, 0.05, 0.44) end end
	for _, f in ipairs({ "L", "R" }) do dot(m, GROOVE, f, c, h, 0, 0, 0.05, 0.44) end
	box(m, ORANGE, 0.5, 0.06, 0.5, 0, 0.24, 0)
	box(m, STEM, 0.1, 0.18, 0.1, 0, 0.34, 0)
	boxR(m, LEAF, 0.2, 0.03, 0.14, CFrame.new(0.12, 0.3, 0.02) * CFrame.Angles(0, 0.4, -0.3))
end

S.Firefighter = function(m) -- a red fire hydrant with silver caps
	local R, R2, SIL = rgb(215, 40, 35), rgb(175, 28, 25), rgb(200, 205, 215)
	box(m, R2, 0.62, 0.1, 0.62, 0, -0.4, 0)
	box(m, R, 0.44, 0.5, 0.44, 0, -0.1, 0)
	box(m, R2, 0.5, 0.06, 0.5, 0, 0.13, 0)
	box(m, R, 0.4, 0.12, 0.4, 0, 0.22, 0)
	box(m, R, 0.24, 0.08, 0.24, 0, 0.32, 0)
	box(m, SIL, 0.1, 0.06, 0.1, 0, 0.39, 0, METAL)
	for _, s in ipairs({ -1, 1 }) do
		box(m, R, 0.12, 0.16, 0.16, s * 0.28, -0.05, 0)
		box(m, SIL, 0.04, 0.12, 0.12, s * 0.36, -0.05, 0, METAL)
	end
	box(m, R, 0.2, 0.2, 0.1, 0, -0.08, -0.27)
	box(m, SIL, 0.16, 0.16, 0.04, 0, -0.08, -0.34, METAL)
	box(m, rgb(255, 210, 40), 0.46, 0.05, 0.46, 0, -0.32, 0)
end

S.Police = function(m) -- a pink frosted donut with sprinkles, standing on its edge
	local DOUGH, ICING = rgb(220, 160, 90), rgb(255, 130, 180)
	for _, p in ipairs({ { 0, 0.3, 0.86, 0.26 }, { 0, -0.3, 0.86, 0.26 }, { 0.3, 0, 0.26, 0.42 }, { -0.3, 0, 0.26, 0.42 } }) do
		box(m, DOUGH, p[3], p[4], 0.34, p[1], p[2], 0.02)
		box(m, ICING, p[3] - 0.06, p[4] - 0.06, 0.05, p[1], p[2], -0.17)
	end
	local spr = { { -0.25, 0.3, 0 }, { 0.05, 0.33, 1.2 }, { 0.3, 0.22, 0.4 }, { 0.32, -0.08, 2 }, { 0.22, -0.32, 0.8 }, { -0.1, -0.31, 1.6 }, { -0.33, -0.12, 0.3 }, { -0.31, 0.12, 2.4 } }
	local cols = { rgb(255, 255, 255), rgb(80, 180, 255), rgb(255, 220, 60), rgb(110, 220, 120) }
	for k, s in ipairs(spr) do boxR(m, cols[(k - 1) % 4 + 1], 0.1, 0.03, 0.03, CFrame.new(s[1], s[2], -0.205) * CFrame.Angles(0, 0, s[3])) end
end

S.Doctor = function(m) -- a white medkit with red crosses and a handle
	local CASE, EDGE = rgb(245, 245, 248), rgb(200, 205, 215)
	blob(m, CASE, 0.84, 0.56, 0.5, 0, -0.14, 0, 0.06)
	box(m, EDGE, 0.86, 0.05, 0.52, 0, 0.0, 0)
	box(m, RED, 0.3, 0.1, 0.03, 0, -0.16, -0.265)
	box(m, RED, 0.1, 0.3, 0.04, 0, -0.16, -0.27)
	box(m, RED, 0.24, 0.03, 0.08, 0, 0.155, 0)
	box(m, RED, 0.08, 0.035, 0.24, 0, 0.157, 0)
	for _, x in ipairs({ -0.18, 0.18 }) do box(m, EDGE, 0.06, 0.12, 0.06, x, 0.2, 0, METAL) end
	box(m, BLACK, 0.42, 0.06, 0.08, 0, 0.27, 0)
	for _, x in ipairs({ -0.3, 0.3 }) do box(m, EDGE, 0.08, 0.1, 0.03, x, 0.02, -0.265, METAL) end
end

S.Painter = function(m) -- a paint bucket with blue paint dripping and a brush
	local TIN, TIN2, PAINT = rgb(200, 205, 215), rgb(165, 170, 180), rgb(50, 120, 240)
	box(m, TIN, 0.62, 0.62, 0.62, 0, -0.13, 0, METAL)
	box(m, TIN2, 0.66, 0.06, 0.66, 0, 0.17, 0, METAL)
	box(m, PAINT, 0.54, 0.04, 0.54, 0, 0.2, 0)
	for _, d in ipairs({ { -0.15, 0.22 }, { 0.12, 0.34 }, { 0.22, 0.14 } }) do box(m, PAINT, 0.1, d[2], 0.03, d[1], 0.18 - d[2] / 2, -0.325) end
	box(m, PAINT, 0.03, 0.2, 0.1, 0.325, 0.08, 0.12)
	box(m, rgb(250, 250, 250), 0.4, 0.2, 0.03, 0, -0.22, -0.325)
	box(m, PAINT, 0.14, 0.1, 0.03, 0, -0.22, -0.34)
	box(m, TIN2, 0.04, 0.2, 0.04, -0.33, 0.23, 0, METAL)
	box(m, TIN2, 0.04, 0.2, 0.04, 0.33, 0.23, 0, METAL)
	box(m, TIN2, 0.7, 0.04, 0.04, 0, 0.34, 0, METAL)
	boxR(m, BROWN, 0.06, 0.36, 0.06, CFrame.new(0.12, 0.32, 0.1) * CFrame.Angles(0.2, 0, -0.35))
	boxR(m, PAINT, 0.12, 0.1, 0.1, CFrame.new(0.06, 0.2, 0.07) * CFrame.Angles(0.2, 0, -0.35))
end

S.Detective = function(m) -- a leather briefcase with gold latches and a handle
	local LEATHER, DARK = rgb(120, 72, 40), rgb(90, 52, 28)
	blob(m, LEATHER, 0.86, 0.6, 0.42, 0, -0.12, 0, 0.06)
	box(m, DARK, 0.88, 0.05, 0.44, 0, 0.08, 0)
	for _, x in ipairs({ -0.25, 0.25 }) do box(m, GOLD, 0.1, 0.1, 0.04, x, 0.08, -0.225, METAL) end
	for _, x in ipairs({ -0.16, 0.16 }) do box(m, DARK, 0.06, 0.12, 0.06, x, 0.23, 0) end
	box(m, DARK, 0.38, 0.06, 0.08, 0, 0.3, 0)
	box(m, rgb(235, 220, 190), 0.22, 0.14, 0.03, 0.2, -0.22, -0.225) -- name tag
	box(m, DARK, 0.03, 0.5, 0.03, -0.38, -0.15, -0.22)
end

S.Clown = function(m) -- a cream pie: tin, golden crust, a big swirl of cream and a cherry
	local TIN, CRUST, CREAM2, CHERRY = rgb(200, 205, 215), rgb(225, 170, 90), rgb(255, 250, 240), rgb(220, 20, 40)
	box(m, TIN, 0.84, 0.12, 0.84, 0, -0.39, 0, METAL)
	blob(m, CRUST, 0.88, 0.16, 0.88, 0, -0.26, 0, 0.04)
	blob(m, CREAM2, 0.78, 0.24, 0.78, 0, -0.07, 0, 0.08)
	blob(m, CREAM2, 0.5, 0.18, 0.5, 0, 0.14, 0, 0.06)
	box(m, CREAM2, 0.26, 0.12, 0.26, 0, 0.28, 0)
	local c = part(m, "Cherry", Vector3.new(0.18, 0.18, 0.18), Vector3.new(0, 0.42, 0), CHERRY); c.Shape = Enum.PartType.Ball
	box(m, rgb(70, 140, 50), 0.03, 0.12, 0.03, 0.03, 0.54, 0)
	for _, d in ipairs({ { -0.3, 0.3 }, { 0.32, -0.25 }, { -0.28, -0.32 }, { 0.3, 0.3 } }) do box(m, rgb(255, 120, 180), 0.08, 0.04, 0.08, d[1], 0.06, d[2]) end
end

S.Mailbox = function(m) -- a cardboard parcel with tape, a label and a red "fragile" sticker
	local CARD, CARD2, TAPE = rgb(205, 160, 105), rgb(180, 135, 85), rgb(225, 190, 130)
	blob(m, CARD, 0.84, 0.64, 0.7, 0, -0.1, 0, 0.04)
	box(m, TAPE, 0.86, 0.66, 0.14, 0, -0.1, 0)
	box(m, TAPE, 0.14, 0.03, 0.72, 0, 0.235, 0)
	box(m, WHITE, 0.3, 0.22, 0.03, -0.2, -0.05, -0.365)
	for _, y in ipairs({ -0.0, -0.08 }) do box(m, rgb(120, 120, 130), 0.22, 0.03, 0.03, -0.2, y, -0.38) end
	box(m, RED, 0.18, 0.14, 0.03, 0.24, -0.25, -0.365)
	box(m, CARD2, 0.84, 0.04, 0.03, 0, 0.17, -0.365)
end

S.Rockstar = function(m) -- a black speaker with a big woofer, a tweeter and pink lights
	local CASE, GRILL, CONE = rgb(35, 35, 42), rgb(70, 70, 80), rgb(120, 120, 130)
	blob(m, CASE, 0.66, 0.86, 0.52, 0, 0, 0, 0.05)
	box(m, GRILL, 0.5, 0.5, 0.03, 0, -0.12, -0.27)
	box(m, CONE, 0.32, 0.32, 0.04, 0, -0.12, -0.285)
	box(m, CASE, 0.12, 0.12, 0.04, 0, -0.12, -0.31)
	box(m, GRILL, 0.22, 0.22, 0.03, 0, 0.27, -0.27)
	box(m, CONE, 0.1, 0.1, 0.04, 0, 0.27, -0.285)
	box(m, rgb(255, 60, 170), 0.5, 0.04, 0.03, 0, 0.42 - 0.07, -0.265, NEON)
	box(m, rgb(60, 200, 255), 0.5, 0.04, 0.03, 0, -0.4, -0.265, NEON)
end

S.Scuba = function(m) -- an open clam shell with a big white pearl
	local SHELL, SHELL2, INNER = rgb(255, 190, 200), rgb(235, 150, 170), rgb(255, 225, 230)
	blob(m, SHELL, 0.86, 0.2, 0.7, 0, -0.33, 0, 0.05)
	box(m, INNER, 0.7, 0.03, 0.56, 0, -0.215, 0)
	local lid = CFrame.new(0, -0.05, 0.24) * CFrame.Angles(math.rad(-55), 0, 0)
	boxR(m, SHELL, 0.86, 0.16, 0.6, lid * CFrame.new(0, 0, -0.25))
	for _, x in ipairs({ -0.25, 0, 0.25 }) do boxR(m, SHELL2, 0.05, 0.03, 0.56, lid * CFrame.new(x, 0.095, -0.25)) end
	for _, x in ipairs({ -0.25, 0, 0.25 }) do box(m, SHELL2, 0.05, 0.03, 0.6, x, -0.44, 0) end
	local p = part(m, "Pearl", Vector3.new(0.32, 0.32, 0.32), Vector3.new(0, -0.06, -0.05), rgb(250, 250, 255)); p.Shape = Enum.PartType.Ball; p.Reflectance = 0.25
end

S.Octopus = function(m) -- a dark ink bottle with a label, an ink drip and a feather quill
	local GLASSC, INK = rgb(60, 70, 140), rgb(25, 25, 60)
	blob(m, INK, 0.6, 0.5, 0.6, 0, -0.2, 0, 0.08)
	local g = part(m, "Glass", Vector3.new(0.66, 0.56, 0.66), Vector3.new(0, -0.18, 0), GLASSC, GLASS); g.Transparency = 0.5
	box(m, GLASSC, 0.3, 0.14, 0.3, 0, 0.16, 0, GLASS).Transparency = 0.35
	box(m, INK, 0.36, 0.05, 0.36, 0, 0.255, 0)
	box(m, rgb(245, 235, 210), 0.34, 0.2, 0.03, 0, -0.2, -0.345)
	box(m, INK, 0.08, 0.18, 0.03, 0.12, 0.17, -0.165)
	boxR(m, WHITE, 0.04, 0.55, 0.12, CFrame.new(0.1, 0.42, 0.02) * CFrame.Angles(0, 0, -0.35))
	boxR(m, rgb(225, 230, 240), 0.03, 0.3, 0.18, CFrame.new(0.14, 0.5, 0.02) * CFrame.Angles(0, 0, -0.35))
end

S.Viking = function(m) -- a viking helmet with a bronze rim, nose guard and two horns
	local STEEL, STEEL2, BRONZE, HORN = rgb(175, 180, 190), rgb(150, 155, 165), rgb(190, 130, 60), rgb(245, 235, 210)
	blob(m, STEEL, 0.78, 0.4, 0.78, 0, -0.08, 0, 0.1, METAL)
	blob(m, STEEL2, 0.5, 0.14, 0.5, 0, 0.16, 0, 0.05, METAL)
	box(m, BRONZE, 0.84, 0.12, 0.84, 0, -0.32, 0, METAL)
	box(m, BRONZE, 0.1, 0.5, 0.06, 0, -0.08, -0.4, METAL)
	box(m, BRONZE, 0.06, 0.4, 0.06, 0, 0.0, -0.41, METAL)
	for _, s in ipairs({ -1, 1 }) do
		boxR(m, HORN, 0.14, 0.32, 0.14, CFrame.new(s * 0.42, 0.06, 0) * CFrame.Angles(0, 0, -s * 0.55))
		boxR(m, HORN, 0.09, 0.2, 0.09, CFrame.new(s * 0.5, 0.27, 0) * CFrame.Angles(0, 0, -s * 0.15))
	end
	for _, x in ipairs({ -0.3, 0.3 }) do box(m, GOLD, 0.06, 0.06, 0.03, x, -0.32, -0.435, METAL) end
end

S.Samurai = function(m) -- a big salmon nigiri: rice, salmon with white stripes and a nori band
	local RICE, SALMON, STRIPE, NORI = rgb(250, 250, 245), rgb(255, 130, 80), rgb(255, 210, 190), rgb(30, 45, 35)
	blob(m, RICE, 0.76, 0.34, 0.5, 0, -0.27, 0, 0.06)
	blob(m, SALMON, 0.86, 0.2, 0.56, 0, -0.02, 0, 0.05)
	for _, x in ipairs({ -0.28, -0.06, 0.16, 0.36 }) do boxR(m, STRIPE, 0.05, 0.03, 0.5, CFrame.new(x, 0.09, 0) * CFrame.Angles(0, 0.4, 0)) end
	box(m, NORI, 0.18, 0.56, 0.6, 0, -0.16, 0)
	box(m, rgb(120, 190, 70), 0.16, 0.05, 0.1, 0.3, 0.12, 0.15) -- a bit of wasabi
end

S.Knight = function(m) -- a little stone castle tower with battlements, a door and a flag
	local STONE, STONE2, DOOR = rgb(170, 170, 178), rgb(140, 140, 150), rgb(110, 70, 40)
	box(m, STONE, 0.62, 0.62, 0.62, 0, -0.14, 0)
	box(m, STONE2, 0.7, 0.08, 0.7, 0, 0.17, 0)
	for _, p in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do box(m, STONE, 0.18, 0.16, 0.18, p[1] * 0.26, 0.29, p[2] * 0.26) end
	box(m, DOOR, 0.2, 0.26, 0.03, 0, -0.32, -0.325)
	box(m, DOOR, 0.12, 0.06, 0.03, 0, -0.16, -0.325)
	box(m, BLACK, 0.08, 0.12, 0.03, -0.17, 0.0, -0.325)
	box(m, BLACK, 0.08, 0.12, 0.03, 0.17, 0.0, -0.325)
	for _, d in ipairs({ { "F", -0.22, -0.22 }, { "F", 0.24, -0.25 }, { "R", 0.1, 0.05 }, { "L", -0.1, -0.2 } }) do
		dot(m, STONE2, d[1], Vector3.new(0, -0.14, 0), Vector3.new(0.31, 0.31, 0.31), d[2], d[3], 0.14, 0.06)
	end
	box(m, BROWN, 0.03, 0.3, 0.03, 0, 0.47, 0)
	box(m, rgb(40, 70, 180), 0.18, 0.12, 0.02, 0.1, 0.55, 0)
end

S.Superhero = function(m) -- a glowing power crystal (stacked diamond) with a gold star
	local C1, C2 = rgb(80, 200, 255), rgb(150, 235, 255)
	box(m, C1, 0.6, 0.26, 0.6, 0, 0, 0, NEON)
	box(m, C2, 0.42, 0.18, 0.42, 0, 0.21, 0, NEON)
	box(m, C2, 0.22, 0.12, 0.22, 0, 0.36, 0, NEON)
	box(m, C1, 0.42, 0.16, 0.42, 0, -0.2, 0, NEON)
	box(m, C1, 0.2, 0.12, 0.2, 0, -0.34, 0, NEON)
	box(m, GOLD, 0.66, 0.06, 0.66, 0, 0.0, 0, METAL)
	boxR(m, GOLD, 0.14, 0.14, 0.03, CFrame.new(0, 0, -0.33) * CFrame.Angles(0, 0, math.rad(45)), METAL)
	box(m, GOLD, 0.14, 0.14, 0.04, 0, 0, -0.335, METAL)
end

S.Vampire = function(m) -- a small upright coffin with a gold cross and purple trim
	local WOOD, WOOD2, TRIM = rgb(60, 35, 40), rgb(45, 25, 30), rgb(120, 40, 140)
	box(m, WOOD, 0.38, 0.28, 0.34, 0, -0.29, 0)
	box(m, WOOD, 0.58, 0.36, 0.34, 0, 0.02, 0)
	box(m, WOOD, 0.42, 0.2, 0.34, 0, 0.29, 0)
	box(m, WOOD2, 0.6, 0.04, 0.36, 0, 0.2, 0)
	box(m, TRIM, 0.6, 0.03, 0.36, 0, -0.16, 0)
	box(m, GOLD, 0.06, 0.32, 0.03, 0, 0.04, -0.185, METAL)
	box(m, GOLD, 0.2, 0.06, 0.03, 0, 0.12, -0.185, METAL)
end

S.Alien = function(m) -- a flying saucer with a glass dome, a tiny alien and coloured lights
	local SIL, SIL2, DOME = rgb(190, 195, 210), rgb(150, 155, 170), rgb(150, 255, 170)
	box(m, SIL2, 0.56, 0.1, 0.56, 0, -0.26, 0, METAL)
	blob(m, SIL, 0.9, 0.16, 0.9, 0, -0.14, 0, 0.05, METAL)
	box(m, SIL2, 0.7, 0.04, 0.7, 0, -0.04, 0, METAL)
	box(m, rgb(110, 220, 80), 0.16, 0.2, 0.16, 0, 0.05, 0)
	box(m, BLACK, 0.12, 0.05, 0.03, 0, 0.09, -0.085)
	local d = part(m, "Dome", Vector3.new(0.44, 0.3, 0.44), Vector3.new(0, 0.1, 0), DOME, GLASS); d.Transparency = 0.45
	box(m, DOME, 0.26, 0.06, 0.26, 0, 0.27, 0, GLASS).Transparency = 0.45
	local cols = { rgb(255, 80, 80), rgb(255, 220, 60), rgb(80, 220, 255), rgb(120, 255, 120) }
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		box(m, cols[k % 4 + 1], 0.08, 0.06, 0.08, math.cos(a) * 0.4, -0.14, math.sin(a) * 0.4, NEON)
	end
end

S.Frost = function(m) -- a cluster of glowing ice crystals on an ice block
	local ICE, ICE2, GLOW = rgb(175, 225, 255), rgb(210, 240, 255), rgb(150, 230, 255)
	blob(m, ICE, 0.7, 0.18, 0.7, 0, -0.36, 0, 0.05, Enum.Material.Ice)
	boxR(m, ICE2, 0.24, 0.66, 0.24, CFrame.new(0, -0.02, 0) * CFrame.Angles(0, math.rad(45), 0), Enum.Material.Ice)
	boxR(m, GLOW, 0.12, 0.2, 0.12, CFrame.new(0, 0.38, 0) * CFrame.Angles(0, math.rad(45), 0), NEON)
	for _, c in ipairs({ { -0.22, -0.1, 0.4, 0.5 }, { 0.22, -0.12, -0.35, 0.42 }, { 0.05, -0.15, 0.6, 0.36 } }) do
		local cf = CFrame.new(c[1], c[2], c[1] * -0.5) * CFrame.Angles(0, 0, c[3]) * CFrame.Angles(0, math.rad(45), 0)
		boxR(m, ICE2, 0.16, c[4], 0.16, cf, Enum.Material.Ice)
		boxR(m, GLOW, 0.08, 0.1, 0.08, cf * CFrame.new(0, c[4] / 2, 0), NEON)
	end
end

S.Lava = function(m) -- a dark magma rock with glowing cracks
	local ROCK, ROCK2, HOT, HOT2 = rgb(55, 45, 45), rgb(40, 32, 32), rgb(255, 110, 20), rgb(255, 200, 60)
	blob(m, ROCK, 0.82, 0.7, 0.76, 0, -0.06, 0, 0.12, Enum.Material.Basalt)
	box(m, ROCK2, 0.4, 0.12, 0.4, -0.1, 0.32, 0.05, Enum.Material.Basalt)
	local c, h = Vector3.new(0, -0.06, 0), Vector3.new(0.41, 0.35, 0.38)
	dot(m, HOT, "F", c, h, -0.1, 0.0, 0.05, 0.4, NEON); dot(m, HOT, "F", c, h, 0.08, -0.12, 0.22, 0.05, NEON)
	dot(m, HOT2, "F", c, h, 0.2, 0.15, 0.08, 0.08, NEON)
	dot(m, HOT, "R", c, h, 0.05, 0.05, 0.05, 0.36, NEON); dot(m, HOT, "L", c, h, -0.1, -0.08, 0.3, 0.05, NEON)
	dot(m, HOT, "B", c, h, 0.1, 0.1, 0.05, 0.3, NEON); dot(m, HOT2, "T", c, h, 0.12, -0.12, 0.1, 0.1, NEON)
end

S.Angel = function(m) -- a fluffy cloud with a cute sleepy face and a little golden halo
	local CLOUD, SHADE = rgb(252, 252, 255), rgb(215, 225, 240)
	blob(m, CLOUD, 0.6, 0.42, 0.52, 0, -0.08, 0, 0.08)
	blob(m, CLOUD, 0.4, 0.34, 0.46, -0.27, -0.14, 0, 0.07)
	blob(m, CLOUD, 0.42, 0.36, 0.46, 0.26, -0.12, 0, 0.07)
	blob(m, CLOUD, 0.36, 0.3, 0.4, -0.05, 0.16, 0, 0.06)
	box(m, SHADE, 0.84, 0.06, 0.44, 0, -0.3, 0)
	for _, x in ipairs({ -0.12, 0.1 }) do box(m, BLACK, 0.08, 0.03, 0.03, x, -0.04, -0.275) end
	box(m, rgb(255, 150, 160), 0.1, 0.05, 0.03, -0.24, -0.1, -0.245)
	box(m, rgb(255, 150, 160), 0.1, 0.05, 0.03, 0.22, -0.1, -0.245)
	box(m, BLACK, 0.06, 0.03, 0.03, -0.01, -0.12, -0.275)
	local HALO = rgb(255, 215, 80)
	for _, p in ipairs({ { 0, -0.14, 0.32, 0.05 }, { 0, 0.14, 0.32, 0.05 }, { -0.14, 0, 0.05, 0.24 }, { 0.14, 0, 0.05, 0.24 } }) do
		box(m, HALO, p[3], 0.04, p[4], p[1], 0.38, p[2], NEON)
	end
end

S.Dragon = function(m) -- a dragon egg: a big scaly egg with gold spots, small horns and glowing cracks
	local SCALE, SCALE2, HORN, GLOWC = rgb(200, 50, 40), rgb(150, 30, 25), rgb(240, 220, 170), rgb(255, 170, 40)
	box(m, SCALE2, 0.46, 0.06, 0.46, 0, -0.42, 0)
	blob(m, SCALE, 0.72, 0.5, 0.72, 0, -0.14, 0, 0.09)
	blob(m, SCALE, 0.62, 0.2, 0.62, 0, 0.21, 0, 0.06)
	box(m, SCALE, 0.44, 0.1, 0.44, 0, 0.35, 0)
	local c, h = Vector3.new(0, -0.14, 0), Vector3.new(0.36, 0.25, 0.36)
	for _, f in ipairs({ "F", "B", "L", "R" }) do
		dot(m, SCALE2, f, c, h, -0.14, 0.1, 0.14, 0.1); dot(m, SCALE2, f, c, h, 0.12, -0.08, 0.14, 0.1)
		dot(m, GOLD, f, c, h, 0.14, 0.14, 0.06, 0.06)
	end
	dot(m, GLOWC, "F", c, h, -0.02, -0.02, 0.04, 0.3, NEON)
	for _, s in ipairs({ -1, 1 }) do boxR(m, HORN, 0.07, 0.16, 0.07, CFrame.new(s * 0.12, 0.45, 0.06) * CFrame.Angles(0.35, 0, -s * 0.3)) end
end

S.Galaxy = function(m) -- a purple planet with bands, a tilted glowing ring and a tiny moon
	local P1, P2, RING = rgb(110, 60, 200), rgb(160, 100, 230), rgb(200, 150, 255)
	sphere(m, P1, 0.66, 0, 0, 0)
	box(m, P2, 0.68, 0.08, 0.68, 0, 0.12, 0)
	box(m, P2, 0.68, 0.06, 0.68, 0, -0.14, 0)
	local tilt = CFrame.Angles(0, 0, math.rad(18))
	for _, p in ipairs({ { 0, 0.42, 0.96, 0.1 }, { 0, -0.42, 0.96, 0.1 }, { 0.43, 0, 0.1, 0.74 }, { -0.43, 0, 0.1, 0.74 } }) do
		boxR(m, RING, p[3], 0.04, p[4], tilt * CFrame.new(p[1], 0, p[2]), NEON)
	end
	box(m, rgb(230, 230, 240), 0.12, 0.12, 0.12, 0.3, 0.32, -0.2)
	box(m, WHITE, 0.06, 0.06, 0.03, -0.12, 0.2, -0.345)
end

O.Styles = S

function O.build(key, cf, scale)
	local m = Instance.new("Model")
	m.Name = "Egg"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (12-11: streams in one piece; the client moves eggs with PivotTo)
	core(m)
	;(S[key] or S.Original)(m)
	m:SetAttribute("EggStyle", S[key] and key or "Original")
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	if cf then m:PivotTo(cf) end
	return m
end

return O
