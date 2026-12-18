-- Duck Evolution - wooden "Duck Shop" stall + vendor NPC (v6)
-- Local coordinates: origin = centre of the floor at grass level, front = -Z. Floor top = 0.6.
-- One dominant colour (barn red) for the walls and counter, dark wood for the frame.

local B = require(script.Parent.SceneBuilder)
local C = B.C
local S = {}

local STALL_DEFAULT = Color3.fromRGB(186, 58, 48) -- dominant colour (each island passes its own)
local SKIN = Color3.fromRGB(245, 205, 48)
local SHIRT = Color3.fromRGB(245, 240, 225)
local APRON = Color3.fromRGB(40, 140, 80)
local APRON_DARK = Color3.fromRGB(28, 105, 60)
local TROUSERS = Color3.fromRGB(70, 55, 45)
local SMOOTH = { TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }

-- door opening in the +X side wall (stall units, before scaling): z OP_Z0..OP_Z1, y 0.6..OP_TOP
local OP_Z0, OP_Z1, OP_TOP = -0.6, 3.0, 7.6
-- the leaf is hinged on its BACK edge and swings outwards towards the back of the stall,
-- so it never blocks the way a player walks from the shop front to the door
S.DOOR_OPEN_ANGLE = math.rad(-90)

function S.vendor(parent, cf)
	local m = B.model(parent, "DuckVendor")
	local function P(name, size, pos, color, extra)
		return B.part(m, name, size, cf * (typeof(pos) == "CFrame" and pos or CFrame.new(pos)), color, extra)
	end
	for _, x in ipairs({ -0.5, 0.5 }) do
		P("Shoe", Vector3.new(0.96, 0.4, 1.2), Vector3.new(x, 0.2, -0.13), Color3.fromRGB(50, 35, 25))
		P("Leg", Vector3.new(1, 1.8, 1), Vector3.new(x, 1.1, 0), TROUSERS)
	end
	P("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), SHIRT)
	-- green shop apron with a pocket, the duck logo and a name tag
	P("Apron", Vector3.new(1.8, 2.4, 0.2), Vector3.new(0, 2.7, -0.6), APRON, SMOOTH)
	P("ApronStrap", Vector3.new(2.04, 0.2, 1.04), Vector3.new(0, 3.82, 0), APRON_DARK, SMOOTH)
	P("Pocket", Vector3.new(1.0, 0.6, 0.1), Vector3.new(0, 2.1, -0.75), APRON_DARK, SMOOTH)
	P("LogoDuck", Vector3.new(0.6, 0.5, 0.1), Vector3.new(0.1, 3.15, -0.75), SKIN, SMOOTH)
	P("LogoBeak", Vector3.new(0.25, 0.15, 0.12), Vector3.new(-0.3, 3.2, -0.77), Color3.fromRGB(255, 120, 20), SMOOTH)
	P("NameTag", Vector3.new(0.4, 0.2, 0.1), Vector3.new(0.6, 3.55, -0.75), Color3.fromRGB(255, 205, 60), SMOOTH)
	P("BowTie", Vector3.new(0.7, 0.3, 0.15), Vector3.new(0, 3.85, -0.8), Color3.fromRGB(200, 30, 35), SMOOTH)
	P("BowKnot", Vector3.new(0.2, 0.2, 0.2), Vector3.new(0, 3.85, -0.85), Color3.fromRGB(150, 20, 25), SMOOTH)
	-- left arm down, right arm waving hello
	P("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), SKIN)
	P("LeftSleeve", Vector3.new(1.06, 0.7, 1.06), Vector3.new(-1.5, 3.68, 0), SHIRT)
	local shoulder = CFrame.new(1.5, 4.0, 0) * CFrame.Angles(0, 0, math.rad(155))
	P("RightArm", Vector3.new(1, 2, 1), shoulder * CFrame.new(0, -1.0, 0), SKIN)
	P("RightSleeve", Vector3.new(1.06, 0.7, 1.06), shoulder * CFrame.new(0, -0.32, 0), SHIRT)
	local head = P("Head", Vector3.new(2, 1, 1), Vector3.new(0, 4.5, 0), SKIN, SMOOTH)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head
	P("Moustache", Vector3.new(0.8, 0.15, 0.1), Vector3.new(0, 4.32, -0.66), Color3.fromRGB(90, 55, 30), SMOOTH)
	-- green flat cap
	B.part(m, "CapTop", Vector3.new(0.5, 1.75, 1.75), cf * CFrame.new(0, 5.25, 0) * CFrame.Angles(0, 0, math.rad(90)), APRON,
		{ Shape = Enum.PartType.Cylinder, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	P("CapBrim", Vector3.new(1.3, 0.12, 0.7), Vector3.new(0, 5.06, -1.0), APRON_DARK, SMOOTH)
	P("CapButton", Vector3.new(0.3, 0.12, 0.3), Vector3.new(0, 5.56, 0), APRON_DARK, SMOOTH)
	return m
end

-- small wooden crate with straw and eggs (a decorative unit)
local function crate(parent, cf, levels, size)
	size = size or 1.8
	local m = B.model(parent, "DuckCrate")
	local h = size * 0.66
	B.part(m, "Box", Vector3.new(size, h, size), cf * CFrame.new(0, h / 2, 0), C.WoodLight)
	B.part(m, "Rim", Vector3.new(size + 0.1, 0.2, size + 0.1), cf * CFrame.new(0, h - 0.13, 0), C.WoodDark)
	B.part(m, "Rim", Vector3.new(size + 0.1, 0.2, size + 0.1), cf * CFrame.new(0, 0.13, 0), C.WoodDark)
	B.part(m, "Straw", Vector3.new(size - 0.3, 0.1, size - 0.3), cf * CFrame.new(0, h + 0.05, 0), Color3.fromRGB(225, 190, 100), SMOOTH)
	for k, lvl in ipairs(levels or {}) do
		local a = (k - 1) * 2.1
		local off = (#levels == 1) and Vector3.zero or Vector3.new(math.cos(a), 0, math.sin(a)) * size * 0.22
		B.levelEgg(m, cf * CFrame.new(off + Vector3.new(0, h + 0.1 + 0.36, 0)) * CFrame.Angles(0, a, 0), lvl, 0.8)
	end
	return m
end

-- decorative units that are moved (not deformed) when the stall is stretched
local MOVE_ONLY = { DuckCrate = true, Egg = true, MiniDuck = true, Lantern = true, ShopSign = true, DuckVendor = true }

-- color = dominant wall colour (the island's colour); scale = size of the whole stall (1 = original);
-- stretch = extra length/width factor (height unchanged)
function S.build(parent, cf, color, scale, stretch)
	local F = stretch or 1
	local STALL = color or STALL_DEFAULT
	local m = B.model(parent, "Stall")
	local function P(name, size, pos, color, extra)
		return B.part(m, name, size, cf * CFrame.new(pos), color, extra)
	end
	local function PC(name, size, localCf, color, extra)
		return B.part(m, name, size, cf * localCf, color, extra)
	end
	local Config = B.shared("DuckConfig")

	-- floor: y 0..0.6, x -8.5..8.5, z -5.5..5.5
	P("Floor", Vector3.new(17, 0.6, 11), Vector3.new(0, 0.3, 0), C.WoodDark)

	-- back wall: x -8..8, z 4.4..5.0, y 0.6..9.6 (one colour)
	for i = 0, 8 do
		P("BackPlank", Vector3.new(16, 1, 0.6), Vector3.new(0, 1.1 + i, 4.7), STALL)
	end
	-- side walls z -4.2..4.4; the +X wall has the door opening (lower 7 plank rows are split around it)
	for i = 0, 8 do
		for _, s in ipairs({ -1, 1 }) do
			if s == 1 and 1.6 + i <= OP_TOP + 0.001 then
				P("SidePlank", Vector3.new(0.6, 1, OP_Z0 + 4.2), Vector3.new(7.7, 1.1 + i, (OP_Z0 - 4.2) / 2), STALL)
				P("SidePlank", Vector3.new(0.6, 1, 4.4 - OP_Z1), Vector3.new(7.7, 1.1 + i, (OP_Z1 + 4.4) / 2), STALL)
			else
				P("SidePlank", Vector3.new(0.6, 1, 8.6), Vector3.new(s * 7.7, 1.1 + i, 0.1), STALL)
			end
		end
	end

	-- side door: fixed frame + a leaf that turns on its hinge (ServerScriptService.ShopDoors opens it)
	local door = B.model(m, "SideDoor")
	local function D(par, name, size, pos, color, extra) return B.part(par, name, size, cf * CFrame.new(pos), color, extra) end
	local jambH = OP_TOP - 0.6
	D(door, "DoorJamb", Vector3.new(0.7, jambH, 0.3), Vector3.new(7.7, 0.6 + jambH / 2, OP_Z0 + 0.15), C.WoodDark)
	D(door, "DoorJamb", Vector3.new(0.7, jambH, 0.3), Vector3.new(7.7, 0.6 + jambH / 2, OP_Z1 - 0.15), C.WoodDark)
	D(door, "DoorHead", Vector3.new(0.7, 0.3, OP_Z1 - OP_Z0 - 0.6), Vector3.new(7.7, OP_TOP - 0.15, (OP_Z0 + OP_Z1) / 2), C.WoodDark)
	D(door, "DoorStep", Vector3.new(1.0, 0.3, OP_Z1 - OP_Z0 - 0.2), Vector3.new(9.0, 0.15, (OP_Z0 + OP_Z1) / 2), C.WoodDark)
	-- leaf: boards x 7.55..7.85, z (OP_Z0+0.4)..(OP_Z1-0.3); hinge = vertical line at x 7.85 (outer
	-- face) on the BACK edge. The 0.1 gap on the latch (front) side lets it swing past the front jamb.
	local leaf = B.model(door, "DoorLeaf")
	local z0, z1 = OP_Z0 + 0.4, OP_Z1 - 0.3
	local leafH = OP_TOP - 0.3 - 0.6
	local bw = (z1 - z0) / 3
	for k = 0, 2 do
		D(leaf, "DoorBoard", Vector3.new(0.3, leafH, bw), Vector3.new(7.7, 0.6 + leafH / 2, z0 + bw / 2 + k * bw), C.WoodLight, SMOOTH)
	end
	for _, y in ipairs({ 1.5, OP_TOP - 1.2 }) do
		-- braces stay 0.3 away from the hinge edge so they clear the back jamb while swinging
		D(leaf, "DoorBrace", Vector3.new(0.1, 0.3, (z1 - 0.3) - (z0 + 0.1)), Vector3.new(7.9, y, (z0 + 0.1 + z1 - 0.3) / 2), C.WoodDark, SMOOTH)
	end
	D(leaf, "DoorKnob", Vector3.new(0.15, 0.3, 0.3), Vector3.new(7.925, 0.6 + leafH * 0.5, z0 + 0.35), C.Yellow, SMOOTH)
	leaf.WorldPivot = cf * CFrame.new(7.85, 0.6 + leafH / 2, z1)
	leaf:SetAttribute("OpenAngle", S.DOOR_OPEN_ANGLE)
	door:SetAttribute("IsShopDoor", true)

	-- front posts: z -5.0..-4.2, y 0.6..9.6
	for _, x in ipairs({ -7.6, -2.65, 2.65, 7.6 }) do
		P("Post", Vector3.new(0.8, 9, 0.8), Vector3.new(x, 5.1, -4.6), C.WoodDark)
	end
	-- low counter (top at 3.2) so the vendor is clearly visible: front z -4.2..-3.6
	for i = 0, 1 do
		P("CounterPlank", Vector3.new(14.8, 1.1, 0.6), Vector3.new(0, 1.15 + i * 1.1, -3.9), STALL)
	end
	P("CounterTop", Vector3.new(14.8, 0.4, 1.2), Vector3.new(0, 3.0, -3.6), C.WoodLight)
	for _, seg in ipairs({ { -7.2, -3.05 }, { -2.25, 2.25 }, { 3.05, 7.2 } }) do
		local w = seg[2] - seg[1]
		P("CounterTop", Vector3.new(w, 0.4, 1.4), Vector3.new((seg[1] + seg[2]) / 2, 3.0, -4.9), C.WoodLight)
	end
	-- duck emblem on the counter front
	P("Plaque", Vector3.new(3.0, 1.4, 0.2), Vector3.new(0, 1.7, -4.3), C.Cream, SMOOTH)
	P("PlaqueDuck", Vector3.new(1.2, 0.8, 0.1), Vector3.new(0.1, 1.7, -4.45), C.Yellow, SMOOTH)
	P("PlaqueBeak", Vector3.new(0.5, 0.3, 0.1), Vector3.new(-0.75, 1.75, -4.45), Color3.fromRGB(255, 120, 20), SMOOTH)
	P("PlaqueEye", Vector3.new(0.15, 0.15, 0.05), Vector3.new(-0.2, 1.9, -4.54), C.Black, SMOOTH)

	-- (the vendor is added at the end, at normal player size, after the stall is scaled)

	-- things on the counter (counter strip z -4.2..-3.0, top y 3.2)
	P("Basket", Vector3.new(1.8, 0.5, 1.0), Vector3.new(-4.6, 3.45, -3.6), C.WoodLight)
	P("BasketHandle", Vector3.new(0.15, 0.7, 0.15), Vector3.new(-5.4, 4.05, -3.6), C.WoodDark)
	P("BasketHandle", Vector3.new(0.15, 0.7, 0.15), Vector3.new(-3.8, 4.05, -3.6), C.WoodDark)
	P("BasketHandleTop", Vector3.new(1.75, 0.15, 0.15), Vector3.new(-4.6, 4.475, -3.6), C.WoodDark)
	for k, lvl in ipairs({ 1, 2, 1 }) do
		B.levelEgg(m, cf * CFrame.new(-5.1 + (k - 1) * 0.5, 3.7 + 0.27, -3.6), lvl, 0.6)
	end
	local reg = Color3.fromRGB(70, 72, 80)
	P("Register", Vector3.new(1.4, 0.7, 1.0), Vector3.new(3.6, 3.55, -3.6), reg)
	P("RegisterScreen", Vector3.new(0.9, 0.45, 0.12), Vector3.new(3.6, 4.125, -3.3), Color3.fromRGB(40, 42, 48))
	P("RegisterDisplay", Vector3.new(0.7, 0.25, 0.04), Vector3.new(3.6, 4.15, -3.395), Color3.fromRGB(80, 230, 120), { Material = Enum.Material.Neon })
	P("RegisterKeys", Vector3.new(1.0, 0.1, 0.5), Vector3.new(3.6, 3.95, -3.75), C.Cream, SMOOTH)
	local O = B.shared("DuckOutfits")
	local plush = O.buildLevel(2, cf * CFrame.new(5.3, 3.2, -3.6) * CFrame.Angles(0, math.rad(15), 0), 0.42)
	plush.Parent = m
	B.miniDuck(m, cf * CFrame.new(-6.6, 3.2, -3.6) * CFrame.Angles(0, math.rad(-15), 0), 1, 0.42)

	-- back wall shelves with every egg of the game on little stands
	local shelfYs = { 3.6, 5.4, 7.2 }
	for _, y in ipairs(shelfYs) do
		P("Shelf", Vector3.new(14, 0.3, 1.2), Vector3.new(0, y, 3.8), C.WoodDark)
		for _, x in ipairs({ -6.4, 6.4 }) do
			P("ShelfBracket", Vector3.new(0.3, 0.5, 0.8), Vector3.new(x, y - 0.4, 4.0), C.WoodDark)
		end
	end
	local function eggRow(y, firstLevel, lastLevel)
		local n = lastLevel - firstLevel + 1
		for k = 0, n - 1 do
			local x = (k - (n - 1) / 2) * 2.2
			local top = y + 0.15
			P("EggStand", Vector3.new(0.7, 0.15, 0.7), Vector3.new(x, top + 0.075, 3.8), C.Cream, SMOOTH)
			B.levelEgg(m, cf * CFrame.new(x, top + 0.15 + 0.45 * 1.15, 3.8) * CFrame.Angles(0, math.rad(180), 0), firstLevel + k, 1.15)
		end
	end
	eggRow(shelfYs[1], 1, math.min(6, Config.MAX_LEVEL))
	if Config.MAX_LEVEL > 6 then eggRow(shelfYs[2], 7, math.min(12, Config.MAX_LEVEL)) end
	-- top shelf: small boxes of eggs
	for k, x in ipairs({ -5, -1.6, 1.8, 5.2 }) do
		local top = shelfYs[3] + 0.15
		P("SmallBox", Vector3.new(1.4, 0.7, 0.9), Vector3.new(x, top + 0.35, 3.8), (k % 2 == 0) and C.WoodLight or C.Wood)
		B.levelEgg(m, cf * CFrame.new(x - 0.3, top + 0.7 + 0.27, 3.8), k, 0.6)
		B.levelEgg(m, cf * CFrame.new(x + 0.3, top + 0.7 + 0.27, 3.8), k + 4, 0.6)
	end
	-- crates of eggs inside the stall
	crate(m, cf * CFrame.new(-6.1, 0.6, 2.2), { 1, 1, 2 })
	crate(m, cf * CFrame.new(-6.1, 0.6, -0.3), { 3, 4 }, 1.6)
	crate(m, cf * CFrame.new(4.4, 0.6, 3.3), { 5, 6, 7 }) -- back corner, out of the way of the door

	-- front beam (plain, no text)
	P("Sign", Vector3.new(16.6, 1.4, 0.3), Vector3.new(0, 8.7, -5.2), C.WoodDark, SMOOTH)

	-- gable roof (ridge along X); built directly at the stretched size (same height, flatter slope)
	local ridgeY, wallTop, half = 12, 9.6, 5 * F
	local slope = (ridgeY - wallTop) / half
	local run = 6.6 * F
	local drop = run * slope
	local slabLen = math.sqrt(run * run + drop * drop)
	for _, s in ipairs({ -1, 1 }) do
		local center = Vector3.new(0, ridgeY - drop / 2, s * run / 2)
		local dirDown = Vector3.new(0, -drop, s * run).Unit
		PC("Roof", Vector3.new(18 * F, 0.5, slabLen), CFrame.lookAt(center, center + dirDown) * CFrame.new(0, 0.25, 0), C.Roof):SetAttribute("NoStretch", true)
	end
	-- ridge cap sits just above the highest point of the two slabs (depends on the slope)
	local slabTop = ridgeY + 0.5 * math.cos(math.atan(slope))
	local capY = slabTop + 0.26
	P("RidgeCap", Vector3.new(18.4 * F, 0.5, 0.8 * F), Vector3.new(0, capY, 0), C.WoodDark):SetAttribute("NoStretch", true)
	for _, x in ipairs({ -7.7 * F, 7.7 * F }) do
		for _, s in ipairs({ -1, 1 }) do
			local w = Instance.new("WedgePart")
			w:SetAttribute("NoStretch", true)
			w.Name = "Gable"
			w.Anchored = true
			w.Material = Enum.Material.Plastic
			w.Color = STALL
			w.TopSurface = Enum.SurfaceType.Smooth
			w.BottomSurface = Enum.SurfaceType.Smooth
			w.Size = Vector3.new(0.6 * F, ridgeY - wallTop, half)
			local base = CFrame.new(x, wallTop + (ridgeY - wallTop) / 2, s * half / 2)
			w.CFrame = cf * (s == -1 and base or base * CFrame.Angles(0, math.pi, 0))
			w.Parent = m
		end
	end
	-- two compact hanging lanterns (Minecraft style: dark frame, warm light inside) under the front of the
	-- roof, at the outer front posts. Built directly at the stretched size (NoStretch) so the chain meets
	-- the roof underside: underside height at distance d from the ridge = ridgeY - slope * d.
	for _, sx in ipairs({ -1, 1 }) do
		local lan = B.model(m, "ShopLantern")
		local x, z = sx * 7.6 * F, -6.3 * F
		local underside = ridgeY - slope * math.abs(z)
		local DARK = Color3.fromRGB(45, 45, 52)
		local k = 1.35 -- lantern size (1 = the first, smaller version)
		local y0 = underside - 0.05 - (0.9 + 0.15 + 1.03) * k -- bottom of the lantern
		local function L(name, size, y, color, extra)
			local p = B.part(lan, name, size * k, cf * CFrame.new(x, y0 + y * k, z), color, extra)
			p:SetAttribute("NoStretch", true)
			p.CanCollide = false
			return p
		end
		L("Bottom", Vector3.new(1.0, 0.12, 1.0), 0.06, DARK)
		for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
			local p = B.part(lan, "Bar", Vector3.new(0.15, 0.76, 0.15) * k, cf * CFrame.new(x + c[1] * 0.375 * k, y0 + 0.5 * k, z + c[2] * 0.375 * k), DARK)
			p:SetAttribute("NoStretch", true); p.CanCollide = false
		end
		local glowPart = L("Light", Vector3.new(0.6, 0.7, 0.6), 0.5, Color3.fromRGB(255, 160, 75), { Material = Enum.Material.Neon })
		L("Top", Vector3.new(1.0, 0.15, 1.0), 0.955, DARK)
		L("Handle", Vector3.new(0.3, 0.15, 0.3), 1.105, DARK)
		L("Chain", Vector3.new(0.12, 0.9, 0.12), 1.18 + 0.45, DARK)
		local pl = Instance.new("PointLight"); pl.Range = 9; pl.Brightness = 0.6; pl.Color = Color3.fromRGB(255, 180, 110); pl.Shadows = false; pl.Parent = glowPart
	end

	-- "SHOP" sign on top of the roof (block letters on both faces)
	local capTop = capY + 0.25
	local shop = B.model(m, "ShopSign")
	for _, x in ipairs({ -3, 3 }) do
		B.part(shop, "SignPost", Vector3.new(0.4, 1.0, 0.4), cf * CFrame.new(x, capTop + 0.5, 0), C.WoodDark)
	end
	local y0 = capTop + 1.0
	B.part(shop, "SignFrame", Vector3.new(8.4, 0.4, 0.6), cf * CFrame.new(0, y0 + 0.2, 0), C.Wood)
	B.part(shop, "SignFrame", Vector3.new(8.4, 0.4, 0.6), cf * CFrame.new(0, y0 + 3.4, 0), C.Wood)
	B.part(shop, "SignFrame", Vector3.new(0.4, 2.8, 0.6), cf * CFrame.new(-4.0, y0 + 1.8, 0), C.Wood)
	B.part(shop, "SignFrame", Vector3.new(0.4, 2.8, 0.6), cf * CFrame.new(4.0, y0 + 1.8, 0), C.Wood)
	B.part(shop, "SignBoard", Vector3.new(7.6, 2.8, 0.4), cf * CFrame.new(0, y0 + 1.8, 0), C.WoodDark, SMOOTH)
	B.blockText(shop, "SHOP", cf * CFrame.new(0, y0 + 1.8, -0.2), 0.42, 0.15, C.Yellow)
	B.blockText(shop, "SHOP", cf * CFrame.new(0, y0 + 1.8, 0.2) * CFrame.Angles(0, math.pi, 0), 0.42, 0.15, C.Yellow)
	-- crate of eggs outside, next to the stall
	crate(m, cf * CFrame.new(-9.8, 0, -3), { 1, 3, 5 }, 2.2)
	m.PrimaryPart = m:FindFirstChild("Floor")
	-- stretch length and width (x, z) around the stall origin; heights stay the same
	if F ~= 1 then
		local function stretchChildren(node)
			for _, ch in ipairs(node:GetChildren()) do
				if ch:IsA("Model") then
					if MOVE_ONLY[ch.Name] then
						local bb = ch:GetBoundingBox()
						local rel = cf:PointToObjectSpace(bb.Position)
						local target = cf:PointToWorldSpace(Vector3.new(rel.X * F, rel.Y, rel.Z * F))
						ch:PivotTo(ch:GetPivot() + (target - bb.Position))
					else
						stretchChildren(ch)
					end
				elseif ch:IsA("BasePart") and not ch:GetAttribute("NoStretch") then
					local rel = cf:ToObjectSpace(ch.CFrame)
					local function k(axis) return (math.abs(axis.Y) > 0.99) and 1 or F end -- vertical axes keep their length
					local sz = ch.Size
					ch.Size = Vector3.new(sz.X * k(rel.RightVector), sz.Y * k(rel.UpVector), sz.Z * k(rel.LookVector))
					ch.CFrame = cf * CFrame.new(rel.X * F, rel.Y, rel.Z * F) * rel.Rotation
				end
			end
		end
		stretchChildren(m)
	end
	leaf.WorldPivot = cf * CFrame.new(7.85 * F, 0.6 + (OP_TOP - 0.9) / 2, (OP_Z1 - 0.3) * F) -- hinge line
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
		-- move it back so the floor sits exactly on the grass at the stall position
		local floor = m:FindFirstChild("Floor")
		local delta = (cf * Vector3.new(0, 0.3 * scale, 0)) - floor.Position
		m:PivotTo(m:GetPivot() + delta)
		leaf.WorldPivot = cf * CFrame.new(7.85 * F * scale, (0.6 + (OP_TOP - 0.9) / 2) * scale, (OP_Z1 - 0.3) * F * scale) -- hinge line
	end
	scale = scale or 1
	m:SetAttribute("StallScale", scale)
	-- vendor: always the size of a normal player (~5.6 studs), standing on the stall floor behind
	-- the counter (counter top ~2.2 above his feet, so he is visible from the waist up)
	S.vendor(m, cf * CFrame.new(0, 0.6 * scale, -2.0 * F * scale))
	return m
end

return S
