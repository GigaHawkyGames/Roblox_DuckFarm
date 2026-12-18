-- Duck Evolution - duck outfits (42 visual variants of the base duck; some also reshape the duck's body)
-- The template's eyes are only on the FRONT face of the head (EyeWhiteFront / EyeFront), so both eyes read from the
-- front: outfits that cover the eyes draw them again on top.
-- Usage: local d = DuckOutfits.build("Ninja", cframe, scale); d.Parent = workspace
-- Every outfit keeps the original blocky duck and adds its own clothes/accessories.
-- Positions are in the duck template space (scale 1, pivot = feet, front = -Z).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.DuckConfig)

local O = {}

-- every duck with an outfit, in evolution order (taken from DuckConfig.Levels)
O.List = {}
for _, info in ipairs(Config.Levels) do
	if info.outfit then table.insert(O.List, { key = info.outfit, name = info.name, level = info.level }) end
end

local BLACK = Color3.fromRGB(30, 30, 36)
local WHITE = Color3.fromRGB(245, 245, 245)
local GOLD = Color3.fromRGB(255, 200, 40)
local RED = Color3.fromRGB(200, 35, 40)
local BROWN = Color3.fromRGB(110, 70, 40)
local GREY = Color3.fromRGB(150, 152, 160)

local function add(m, name, size, cf, color, opts)
	local p = Instance.new("Part")
	p.Name = "Outfit_" .. name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	if typeof(cf) == "Vector3" then cf = CFrame.new(cf) end
	p.CFrame = m.Root.CFrame * cf
	p.Color = color
	if opts then for k, v in pairs(opts) do p[k] = v end end
	p.Parent = m
	return p
end

-- clothes covering the body (torso + chest), from y = 0.25 up to yTop
local function shirt(m, color, yBot, yTop)
	local h = yTop - yBot
	add(m, "Shirt", Vector3.new(2.26, h, 3.06), Vector3.new(0, yBot + h / 2, 0.2), color)
	-- the front piece never ends on the same plane as the main piece (no z-fighting)
	local cb, ct = math.max(yBot, 0.55), (yTop < 1.55) and (yTop + 0.02) or 1.55
	if ct > cb then
		add(m, "ShirtFront", Vector3.new(1.86, ct - cb, 0.56), Vector3.new(0, (cb + ct) / 2, -1.5), color)
	end
end

local function neon(color) return { Material = Enum.Material.Neon, Color = color } end

local OUTFITS = {}











------------------------------------------------------------------------------
-- TIERS 12 .. 31
------------------------------------------------------------------------------
local rgb = Color3.fromRGB
local SILVER = rgb(195, 200, 210)
-- a band all around the shirt (+ its front piece when it reaches the chest)
local function stripe(m, name, y, h, color, opts)
	add(m, name, Vector3.new(2.3, h, 3.1), Vector3.new(0, y, 0.2), color, opts)
	if y > 0.55 and y < 1.55 then add(m, name .. "Front", Vector3.new(1.9, h + 0.02, 0.6), Vector3.new(0, y, -1.5), color, opts) end
end
local function sideItem(m, name, size, pos, color, opts) return add(m, name, size, pos, color, opts) end
local function light(part, range, brightness)
	local l = Instance.new("PointLight"); l.Range = range or 5; l.Brightness = brightness or 0.4; l.Color = part.Color; l.Parent = part
end





















------------------------------------------------------------------------------
-- 12 FUNNY / SIMPLE DUCKS (catalogue v2, 2026-11-30). Some change the duck's own body (Goose, Chubby, Snowman,
-- Mailbox): reshape() moves / resizes a template part, moveHead() moves the whole head (eyes and beak included).
------------------------------------------------------------------------------
local function tplAll(m, name)
	local list = {}
	for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") and p.Name == name then table.insert(list, p) end end
	return list
end
local function reshape(m, name, size, cf)
	if typeof(cf) == "Vector3" then cf = CFrame.new(cf) end
	for _, p in ipairs(tplAll(m, name)) do
		if size then p.Size = size end
		if cf then p.CFrame = m.Root.CFrame * cf end
	end
end
local HEAD_PARTS = { Head = true, BeakTop = true, BeakBottom = true, EyeWhite = true, Eye = true, EyeWhiteFront = true, EyeFront = true }
local function moveHead(m, offset)
	local w = m.Root.CFrame:VectorToWorldSpace(offset)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and HEAD_PARTS[p.Name] then p.CFrame += w end
	end
end
local function wings(m) -- left (x < 0), right
	local l, r
	for _, p in ipairs(tplAll(m, "Wing")) do
		if m.Root.CFrame:PointToObjectSpace(p.Position).X < 0 then l = p else r = p end
	end
	return l, r
end
local function recolorEyes(m, white, pupil)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "EyeWhite" and white then p.Color = white end
			if role == "Eye" and pupil then p.Color = pupil end
		end
	end
end
local function ball(m, name, d, pos, color, opts)
	local o = { Shape = Enum.PartType.Ball }
	if opts then for k, v in pairs(opts) do o[k] = v end end
	return add(m, name, Vector3.new(d, d, d), pos, color, o)
end
local function colorsOf(key) return Config.Levels[Config.levelOfOutfit(key) or 1] end

OUTFITS.Rubber = function(m)
	-- the classic bath toy: glossy plastic, a big beak, rosy cheeks, soap bubbles on the head and foam on the back
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			p.Material = Enum.Material.SmoothPlastic
			local role = p:GetAttribute("Role")
			if role == "Primary" or role == "Secondary" or role == "Head" then p.Reflectance = 0.06 end
		end
	end
	reshape(m, "BeakTop", Vector3.new(1.15, 0.36, 0.85), Vector3.new(0, 2.03, -2.12))
	reshape(m, "BeakBottom", Vector3.new(0.95, 0.22, 0.6), Vector3.new(0, 1.78, -2.0))
	for _, s in ipairs({ -1, 1 }) do add(m, "Blush", Vector3.new(0.06, 0.18, 0.32), Vector3.new(s * 0.78, 2.0, -1.05), rgb(255, 150, 140)) end
	local SOAP = rgb(220, 245, 255)
	ball(m, "Bubble", 0.5, Vector3.new(0.3, 3.25, -0.75), SOAP, { Transparency = 0.25, Reflectance = 0.3 })
	ball(m, "Bubble", 0.32, Vector3.new(-0.25, 3.16, -1.25), SOAP, { Transparency = 0.25, Reflectance = 0.3 })
	ball(m, "Bubble", 0.22, Vector3.new(0.05, 3.62, -1.05), SOAP, { Transparency = 0.25, Reflectance = 0.3 })
	ball(m, "Foam", 0.5, Vector3.new(-0.35, 1.7, 0.9), rgb(250, 252, 255))
	ball(m, "Foam", 0.38, Vector3.new(0.3, 1.66, 1.2), rgb(250, 252, 255))
end

OUTFITS.Mud = function(m)
	-- covered in mud: muddy bottom, splats everywhere and a little worm friend on the head
	local MUD, DARK, WET = rgb(110, 75, 45), rgb(85, 57, 35), rgb(135, 95, 58)
	stripe(m, "MudBoots", 0.35, 0.28, MUD)
	add(m, "Splat", Vector3.new(0.55, 0.06, 0.6), Vector3.new(0.25, 3.03, -1.15), MUD)
	add(m, "Splat", Vector3.new(0.3, 0.06, 0.3), Vector3.new(-0.4, 3.03, -0.55), DARK)
	add(m, "Splat", Vector3.new(0.5, 0.4, 0.06), Vector3.new(-0.35, 0.95, -1.78), MUD)
	add(m, "Splat", Vector3.new(0.25, 0.25, 0.06), Vector3.new(0.4, 1.25, -1.78), DARK)
	add(m, "Splat", Vector3.new(0.6, 0.06, 0.7), Vector3.new(0.2, 1.63, 0.9), MUD)
	add(m, "Splat", Vector3.new(0.06, 0.3, 0.35), Vector3.new(0.78, 2.85, -0.6), MUD)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Splat", Vector3.new(0.06, 0.35, 0.5), Vector3.new(s * 1.4, 1.1, s > 0 and 0.7 or 0.1), WET)
		add(m, "Drip", Vector3.new(0.07, 0.3, 0.12), Vector3.new(s * 1.415, 0.82, s > 0 and 0.6 or 0.2), MUD)
	end
	local WORM = rgb(240, 140, 150)
	add(m, "Worm", Vector3.new(0.16, 0.16, 0.42), Vector3.new(-0.3, 3.08, -0.95), WORM)
	add(m, "Worm", Vector3.new(0.15, 0.32, 0.15), Vector3.new(-0.3, 3.17, -1.2), WORM)
	for _, x in ipairs({ -0.35, -0.25 }) do add(m, "WormEye", Vector3.new(0.04, 0.06, 0.04), Vector3.new(x, 3.26, -1.3), BLACK) end
end

OUTFITS.Bee = function(m)
	stripe(m, "Stripe", 0.64, 0.22, BLACK)
	stripe(m, "Stripe", 1.15, 0.22, BLACK)
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs({ 0.64, 1.15 }) do add(m, "WingStripe", Vector3.new(0.06, 0.22, 1.84), Vector3.new(s * 1.4, y, 0.4), BLACK) end
		-- see-through bee wings on the back
		add(m, "BeeWing", Vector3.new(0.08, 1.0, 1.3), CFrame.new(s * 0.55, 2.15, 0.85) * CFrame.Angles(0.35, 0, s * 0.45), rgb(220, 245, 255), { Transparency = 0.35, Reflectance = 0.15 })
		add(m, "Antenna", Vector3.new(0.09, 0.6, 0.09), CFrame.new(s * 0.32, 3.28, -1.25) * CFrame.Angles(-0.25, 0, -s * 0.3), BLACK)
		ball(m, "AntennaTip", 0.22, Vector3.new(s * 0.41, 3.6, -1.33), BLACK)
	end
	add(m, "Stinger", Vector3.new(0.18, 0.18, 0.35), Vector3.new(0, 1.45, 2.5), BLACK)
	add(m, "StingerTip", Vector3.new(0.08, 0.08, 0.2), Vector3.new(0, 1.45, 2.75), BLACK)
end

OUTFITS.Mushroom = function(m)
	-- a big red toadstool cap with white dots, and two baby mushrooms growing on the back
	local CAP, DOT, GILL = rgb(220, 40, 45), rgb(252, 250, 245), rgb(235, 215, 185)
	add(m, "Gills", Vector3.new(2.1, 0.08, 2.1), Vector3.new(0, 3.04, -1.0), GILL)
	add(m, "Cap", Vector3.new(2.3, 0.42, 2.3), Vector3.new(0, 3.29, -1.0), CAP)
	add(m, "CapTop", Vector3.new(1.7, 0.32, 1.7), Vector3.new(0, 3.66, -1.0), CAP)
	add(m, "CapCrown", Vector3.new(1.0, 0.18, 1.0), Vector3.new(0, 3.91, -1.0), CAP)
	for _, d in ipairs({ { 0.64, -0.45, 0.22 }, { -0.64, -1.55, 0.22 }, { -0.64, -0.42, 0.18 }, { 0.64, -1.6, 0.18 } }) do
		add(m, "Dot", Vector3.new(d[3], 0.04, d[3]), Vector3.new(d[1], 3.84, d[2]), DOT)
	end
	add(m, "Dot", Vector3.new(0.26, 0.04, 0.26), Vector3.new(0, 4.02, -1.0), DOT)
	add(m, "Dot", Vector3.new(0.34, 0.24, 0.04), Vector3.new(0.55, 3.29, -2.17), DOT)
	add(m, "Dot", Vector3.new(0.26, 0.2, 0.04), Vector3.new(-0.6, 3.29, -2.17), DOT)
	add(m, "Dot", Vector3.new(0.34, 0.24, 0.04), Vector3.new(0.3, 3.29, 0.17), DOT)
	add(m, "Dot", Vector3.new(0.04, 0.24, 0.34), Vector3.new(-1.17, 3.29, -1.3), DOT)
	add(m, "Dot", Vector3.new(0.04, 0.24, 0.34), Vector3.new(1.17, 3.29, -0.6), DOT)
	for _, b in ipairs({ { 0.45, 0.95, 1 }, { -0.4, 1.25, 0.75 } }) do
		local x, z, k = b[1], b[2], b[3]
		add(m, "BabyStem", Vector3.new(0.18 * k, 0.28 * k, 0.18 * k), Vector3.new(x, 1.6 + 0.14 * k, z), DOT)
		add(m, "BabyCap", Vector3.new(0.48 * k, 0.16 * k, 0.48 * k), Vector3.new(x, 1.6 + 0.36 * k, z), CAP)
	end
end

OUTFITS.Dummy = function(m)
	-- a training dummy: sewn-on X eyes, a target on the chest, seams, a patch, a rope belt and straw poking out
	local SACK = colorsOf("Dummy").primary
	local STITCH, STRAW, ROPE = rgb(80, 50, 30), rgb(240, 210, 110), rgb(150, 110, 65)
	recolorEyes(m, SACK, SACK)
	for _, s in ipairs({ -1, 1 }) do
		for _, r in ipairs({ 1, -1 }) do
			local o = (r > 0) and 0 or 0.012 -- (the two bars of an X never share a face)
			add(m, "StitchEye", Vector3.new(0.4, 0.08, 0.05), CFrame.new(s * 0.54, 2.4, -1.89 - o) * CFrame.Angles(0, 0, r * math.rad(45)), STITCH)
		end
	end
	add(m, "Target", Vector3.new(1.0, 0.9, 0.04), Vector3.new(0, 1.0, -1.77), rgb(210, 40, 40))
	add(m, "Target", Vector3.new(0.66, 0.6, 0.04), Vector3.new(0, 1.0, -1.81), rgb(250, 245, 235))
	add(m, "Target", Vector3.new(0.3, 0.28, 0.04), Vector3.new(0, 1.0, -1.85), rgb(210, 40, 40))
	add(m, "Seam", Vector3.new(0.06, 1.3, 0.04), Vector3.new(0, 2.25, -0.23), STITCH)
	add(m, "Patch", Vector3.new(0.06, 0.45, 0.5), Vector3.new(1.4, 1.1, 0.6), rgb(160, 125, 85))
	for _, z in ipairs({ 0.38, 0.82 }) do add(m, "PatchStitch", Vector3.new(0.04, 0.45, 0.06), Vector3.new(1.45, 1.1, z), STITCH) end
	stripe(m, "Rope", 0.45, 0.12, ROPE)
	for k, a in ipairs({ -0.5, -0.2, 0.15, 0.45 }) do
		add(m, "Straw", Vector3.new(0.07, 0.42, 0.07), CFrame.new(a * 0.8, 3.18, -1.0 + (k % 2) * 0.3) * CFrame.Angles(0.2 * (k % 2 == 0 and 1 or -1), 0, a), STRAW)
	end
	for _, s in ipairs({ -1, 1 }) do add(m, "Straw", Vector3.new(0.07, 0.07, 0.35), CFrame.new(s * 1.25, 0.95, 1.42) * CFrame.Angles(0, s * 0.3, 0), STRAW) end
end

OUTFITS.Goose = function(m)
	-- a long-necked (and slightly angry) goose that stole a slice of bread
	moveHead(m, Vector3.new(0, 1.25, -0.3)) -- head y 2.75 .. 4.25, front z -2.05, eyes at y 3.65
	add(m, "Neck", Vector3.new(0.85, 1.5, 0.85), Vector3.new(0, 2.25, -1.25), colorsOf("Goose").primary)
	add(m, "BeakKnob", Vector3.new(0.5, 0.25, 0.3), Vector3.new(0, 3.62, -2.1), rgb(235, 110, 25))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Brow", Vector3.new(0.42, 0.1, 0.06), CFrame.new(s * 0.52, 3.98, -2.13) * CFrame.Angles(0, 0, s * -0.35), BLACK)
	end
	local bread = CFrame.new(0.4, 3.18, -2.7) * CFrame.Angles(0, 0.45, 0.2)
	add(m, "Crust", Vector3.new(0.68, 0.58, 0.06), bread, rgb(170, 110, 50))
	add(m, "Bread", Vector3.new(0.56, 0.46, 0.08), bread * CFrame.new(0, -0.01, -0.02), rgb(240, 205, 140))
end

OUTFITS.Chubby = function(m)
	-- a round, chubby duck: wide belly, the head a bit higher, tiny wings, rosy cheeks and a napkin bib
	reshape(m, "Body", Vector3.new(3.0, 1.9, 3.4), Vector3.new(0, 1.15, 0.25))
	reshape(m, "Chest", Vector3.new(2.5, 1.35, 0.5), Vector3.new(0, 1.12, -1.6))
	moveHead(m, Vector3.new(0, 0.55, -0.1))
	local l, r = wings(m)
	for _, w in ipairs({ l, r }) do
		local s = (w == l) and -1 or 1
		w.Size = Vector3.new(0.3, 0.6, 1.1)
		w.CFrame = m.Root.CFrame * CFrame.new(s * 1.62, 1.35, 0.4) * CFrame.Angles(0, 0, s * -0.25)
	end
	reshape(m, "Tail", nil, Vector3.new(0, 1.75, 2.15))
	reshape(m, "TailTip", nil, Vector3.new(0, 2.15, 2.4))
	for _, s in ipairs({ -1, 1 }) do add(m, "Cheek", Vector3.new(0.06, 0.25, 0.4), Vector3.new(s * 0.78, 2.55, -1.15), rgb(255, 140, 130)) end
	add(m, "Bib", Vector3.new(1.5, 0.95, 0.06), Vector3.new(0, 1.3, -1.88), WHITE)
	for _, c in ipairs({ { -0.5, 1.6 }, { 0, 1.6 }, { 0.5, 1.6 }, { -0.25, 1.3 }, { 0.25, 1.3 }, { -0.5, 1.0 }, { 0, 1.0 }, { 0.5, 1.0 } }) do
		add(m, "BibCheck", Vector3.new(0.24, 0.24, 0.04), Vector3.new(c[1], c[2], -1.93), RED)
	end
	add(m, "BibTie", Vector3.new(1.62, 0.12, 1.62), Vector3.new(0, 1.98, -1.1), WHITE)
end

OUTFITS.Snowman = function(m)
	-- two stacked snow blocks, coal eyes and buttons, a carrot nose, stick arms, a scarf and a top hat
	local COAL, CARROT, HAT, SCARF, STICK = rgb(35, 35, 40), rgb(255, 130, 30), rgb(30, 30, 36), rgb(215, 45, 45), rgb(110, 75, 45)
	reshape(m, "Body", Vector3.new(2.5, 1.5, 2.5), Vector3.new(0, 0.95, 0.15))
	reshape(m, "Chest", Vector3.new(1.95, 1.05, 1.95), Vector3.new(0, 2.2, -0.15))
	moveHead(m, Vector3.new(0, 1.15, 0.45)) -- head y 2.65 .. 4.15, front z -1.3, eyes at y 3.55
	reshape(m, "BeakTop", Vector3.new(0.38, 0.38, 0.75), Vector3.new(0, 3.3, -1.65))
	reshape(m, "BeakBottom", Vector3.new(0.24, 0.24, 0.4), Vector3.new(0, 3.3, -2.2))
	for _, n in ipairs({ "BeakTop", "BeakBottom" }) do for _, p in ipairs(tplAll(m, n)) do p.Color = CARROT end end
	recolorEyes(m, COAL, COAL)
	local l, r = wings(m)
	for _, w in ipairs({ l, r }) do
		local s = (w == l) and -1 or 1
		w.Size = Vector3.new(1.3, 0.14, 0.14)
		w.Color = STICK
		w.CFrame = m.Root.CFrame * CFrame.new(s * 1.45, 2.45, -0.15) * CFrame.Angles(0, 0, s * 0.5)
		add(m, "Twig", Vector3.new(0.45, 0.1, 0.1), CFrame.new(s * 1.95, 2.85, -0.15) * CFrame.Angles(0, 0, s * 1.2), STICK)
	end
	reshape(m, "Tail", Vector3.new(0.9, 0.5, 0.5), Vector3.new(0, 1.0, 1.55))
	reshape(m, "TailTip", Vector3.new(0.5, 0.3, 0.3), Vector3.new(0, 1.3, 1.62))
	for _, y in ipairs({ 2.45, 2.05 }) do add(m, "Button", Vector3.new(0.2, 0.2, 0.06), Vector3.new(0, y, -1.15), COAL) end
	for _, y in ipairs({ 1.25, 0.75 }) do add(m, "Button", Vector3.new(0.22, 0.22, 0.06), Vector3.new(0, y, -1.13), COAL) end
	add(m, "Scarf", Vector3.new(1.65, 0.26, 1.65), Vector3.new(0, 2.8, -0.55), SCARF)
	add(m, "ScarfEnd", Vector3.new(0.32, 0.7, 0.1), Vector3.new(0.45, 2.45, -1.43), SCARF)
	add(m, "HatBrim", Vector3.new(1.75, 0.12, 1.75), Vector3.new(0, 4.21, -0.55), HAT)
	add(m, "Hat", Vector3.new(1.15, 0.85, 1.15), Vector3.new(0, 4.69, -0.55), HAT)
	add(m, "HatBand", Vector3.new(1.19, 0.16, 1.19), Vector3.new(0, 4.37, -0.55), SCARF)
end

OUTFITS.Cactus = function(m)
	-- a cactus duck in a terracotta pot: little spines all over and a pink flower on the head
	local SPINE, POT, POT_DARK = rgb(250, 245, 215), rgb(205, 105, 60), rgb(170, 80, 45)
	add(m, "Pot", Vector3.new(2.45, 0.6, 3.25), Vector3.new(0, 0.36, 0.2), POT)
	add(m, "PotFront", Vector3.new(2.05, 0.58, 0.55), Vector3.new(0, 0.36, -1.5), POT)
	add(m, "PotRim", Vector3.new(2.6, 0.18, 3.4), Vector3.new(0, 0.74, 0.2), POT_DARK)
	add(m, "PotRimFront", Vector3.new(2.24, 0.16, 0.6), Vector3.new(0, 0.74, -1.52), POT_DARK)
	local spines = {
		{ 0.78, 2.9, -0.6, "x" }, { -0.78, 2.9, -0.45, "x" }, { 0.78, 1.8, -0.5, "x" }, { -0.78, 1.75, -0.7, "x" },
		{ 1.4, 1.25, 0.1, "x" }, { -1.4, 1.2, 0.8, "x" }, { 1.4, 1.0, 1.0, "x" }, { -1.4, 1.3, -0.1, "x" },
		{ 0.35, 3.05, -0.5, "y" }, { -0.45, 3.05, -1.4, "y" }, { 0.5, 1.65, 1.0, "y" }, { -0.5, 1.65, 0.4, "y" },
		{ 0.3, 1.25, -1.78, "z" }, { -0.35, 1.05, -1.78, "z" },
	}
	for _, sp in ipairs(spines) do
		local ax = sp[4]
		local size = ax == "x" and Vector3.new(0.22, 0.06, 0.06) or (ax == "y" and Vector3.new(0.06, 0.22, 0.06) or Vector3.new(0.06, 0.06, 0.22))
		add(m, "Spine", size, Vector3.new(sp[1], sp[2], sp[3]), SPINE)
	end
	local PINK, YEL = rgb(255, 110, 170), rgb(255, 220, 60)
	for _, o in ipairs({ { 0.17, 0 }, { -0.17, 0 }, { 0, 0.17 }, { 0, -0.17 } }) do
		add(m, "Petal", Vector3.new(0.2, 0.1, 0.2), Vector3.new(0.3 + o[1], (o[1] ~= 0) and 3.05 or 3.055, -1.15 + o[2]), PINK)
	end
	add(m, "FlowerHeart", Vector3.new(0.16, 0.14, 0.16), Vector3.new(0.3, 3.08, -1.15), YEL)
end

OUTFITS.Skeleton = function(m)
	-- bone white with dark eye sockets (a faint glow inside), ribs, a spine, cracks and a fancy bow tie
	local DARK, BONE2 = rgb(40, 38, 46), rgb(205, 198, 180)
	recolorEyes(m, DARK, rgb(150, 255, 190))
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "Eye" then p.Material = Enum.Material.Neon end
			if role == "Beak" then p.Color = rgb(222, 214, 192) end
		end
	end
	for _, y in ipairs({ 0.72, 0.98, 1.24 }) do add(m, "Rib", Vector3.new(1.3, 0.1, 0.04), Vector3.new(0, y, -1.77), DARK) end
	add(m, "Sternum", Vector3.new(0.14, 0.85, 0.05), Vector3.new(0, 0.98, -1.79), BONE2)
	for _, z in ipairs({ -0.1, 0.35, 0.8, 1.25 }) do add(m, "Vertebra", Vector3.new(0.3, 0.12, 0.26), Vector3.new(0, 1.66, z), BONE2) end
	for _, s in ipairs({ -0.12, 0.12 }) do add(m, "Nostril", Vector3.new(0.08, 0.04, 0.12), Vector3.new(s, 2.27, -2.2), DARK) end
	add(m, "Crack", Vector3.new(0.05, 0.35, 0.04), CFrame.new(-0.25, 2.8, -1.77) * CFrame.Angles(0, 0, 0.4), DARK)
	add(m, "Crack", Vector3.new(0.04, 0.3, 0.05), CFrame.new(-0.77, 2.85, -0.7) * CFrame.Angles(0.5, 0, 0), DARK)
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ 0.1, 0.55, 1.0 }) do add(m, "WingGap", Vector3.new(0.04, 0.6, 0.08), Vector3.new(s * 1.39, 1.0, z), DARK) end
	end
	for _, x in ipairs({ -0.2, 0.2 }) do add(m, "Bow", Vector3.new(0.3, 0.22, 0.06), Vector3.new(x, 1.62, -1.8), BLACK) end
	add(m, "BowKnot", Vector3.new(0.12, 0.14, 0.08), Vector3.new(0, 1.62, -1.82), RED)
end


OUTFITS.Octopus = function(m)
	-- an octopus hat (bulb) on the head and 8 curly tentacles with suckers around the bottom
	local c = colorsOf("Octopus")
	local PINK, DARK, SUCK = c.primary, c.secondary, rgb(255, 205, 225)
	add(m, "Mantle", Vector3.new(1.7, 0.9, 1.8), Vector3.new(0, 3.42, -0.84), PINK)
	add(m, "MantleTop", Vector3.new(1.25, 0.45, 1.35), Vector3.new(0, 4.08, -0.75), PINK)
	for _, sp in ipairs({ { 0.5, 3.55 }, { -0.35, 3.72 } }) do add(m, "Spot", Vector3.new(0.3, 0.25, 0.04), Vector3.new(sp[1], sp[2], -1.77), DARK) end
	add(m, "Spot", Vector3.new(0.04, 0.3, 0.35), Vector3.new(0.87, 3.5, -0.5), DARK)
	local centre = Vector3.new(0, 0, 0.2)
	for k = 0, 7 do
		local a = (k + 0.5) / 8 * math.pi * 2
		local dir = Vector3.new(math.sin(a), 0, -math.cos(a))
		local function at(r, y) return centre + Vector3.new(dir.X * r, y, dir.Z * (r + 0.4)) end
		local function seg(r, y, s, name)
			local p = at(r, y)
			return add(m, name or "Tentacle", Vector3.new(s, s * 0.8, s), CFrame.lookAt(p, p + dir), PINK)
		end
		seg(1.3, 0.25, 0.5)
		seg(1.72, 0.22, 0.38)
		seg(2.0, 0.34, 0.28)
		seg(2.06, 0.55, 0.2, "TentacleTip")
		local sp = at(1.72, 0.39)
		add(m, "Sucker", Vector3.new(0.16, 0.04, 0.16), CFrame.lookAt(sp, sp + dir), SUCK)
	end
end

------------------------------------------------------------------------------
-- REWORK 2026-12-10: every duck has legs now (the template has LegL/LegR (Role "Leg") and FootL/FootR
-- (Role "Foot"); the soles are at y = -0.5 and the model pivot is there). New / improved outfits: Ninja, Football,
-- King, Mailbox, Galaxy, Dragon, Angel, Lava, Frost, Superhero, Knight, Samurai. LEGWEAR = matching shoes / boots
-- for the other ducks (run after their outfit).
------------------------------------------------------------------------------
local SOLE = -0.5
local function roleParts(m, role)
	local list = {}
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p:GetAttribute("Role") == role then table.insert(list, p) end
	end
	return list
end
local function paintRole(m, role, color, opts)
	for _, p in ipairs(roleParts(m, role)) do
		if color then p.Color = color end
		if opts then for k, v in pairs(opts) do p[k] = v end end
	end
end
local function paintLegs(m, legColor, footColor, opts)
	paintRole(m, "Leg", legColor, opts)
	paintRole(m, "Foot", footColor or legColor, opts)
end
local function hideRole(m, role) paintRole(m, role, nil, { Transparency = 1 }) end
-- shoes / boots: a shoe around each foot and (when top is given) a shaft up the leg to y = top
-- o.sides = { -1 } or { 1 } for one foot only, o.long = long pointed shoe, o.trim = band at the top of the shaft,
-- o.sole = sole colour, o.shoe = shoe colour (default = color), o.mat = material
local function boots(m, color, top, o)
	o = o or {}
	local mat = o.mat and { Material = o.mat } or nil
	local len, zc = o.long and 0.98 or 0.8, o.long and -0.23 or -0.14
	for _, s in ipairs(o.sides or { -1, 1 }) do
		local x = s * 0.42
		add(m, "Boot", Vector3.new(0.62, 0.22, len), Vector3.new(x, SOLE + 0.11, zc), o.shoe or color, mat)
		if o.sole then add(m, "BootSole", Vector3.new(0.64, 0.05, len + 0.02), Vector3.new(x, SOLE + 0.025, zc), o.sole) end
		if top and top > SOLE + 0.24 then
			local h = top - (SOLE + 0.2)
			add(m, "BootShaft", Vector3.new(0.38, h, 0.38), Vector3.new(x, SOLE + 0.2 + h / 2, 0.2), color, mat)
			if o.trim then add(m, "BootTrim", Vector3.new(0.44, 0.09, 0.44), Vector3.new(x, top - 0.02, 0.2), o.trim, o.trimOpts) end
		end
	end
end
-- a CFrame at p whose UpVector points along d
local function along(p, d)
	d = d.Unit
	local r = d:Cross(Vector3.new(0, 0, 1))
	if r.Magnitude < 0.01 then r = d:Cross(Vector3.new(1, 0, 0)) end
	r = r.Unit
	return CFrame.fromMatrix(p, r, d, r:Cross(d))
end
-- a straight bar from a to b (w = width, t = thickness)
local function bar(m, name, a, b, w, t, color, opts)
	return add(m, name, Vector3.new(w, (b - a).Magnitude + w * 0.5, t), along((a + b) / 2, b - a), color, opts)
end
local function wedge(m, name, size, cf, color, opts)
	local p = Instance.new("WedgePart")
	p.Name = "Outfit_" .. name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	if typeof(cf) == "Vector3" then cf = CFrame.new(cf) end
	p.CFrame = m.Root.CFrame * cf
	p.Color = color
	if opts then for k, v in pairs(opts) do p[k] = v end end
	p.Parent = m
	return p
end
local function glowOpts(color, extra)
	local o = { Material = Enum.Material.Neon, Color = color }
	if extra then for k, v in pairs(extra) do o[k] = v end end
	return o
end

OUTFITS.Ninja = function(m)
	-- dark gi with a crossed collar, a red sash with a knot, a full hood with a face mask (the eyes show through a slit),
	-- a katana across the back, a shuriken on the sash and black tabi on the feet
	local GI, GI2, SASH, STEEL = rgb(34, 36, 46), rgb(64, 68, 86), rgb(205, 30, 42), rgb(205, 212, 222)
	shirt(m, GI, 0.25, 1.65)
	for _, s in ipairs({ -1, 1 }) do
		local z = -1.81 - (s > 0 and 0.006 or 0)
		bar(m, "Lapel", Vector3.new(s * 0.5, 1.55, z), Vector3.new(s * 0.02, 0.78, z), 0.18, 0.06, GI2)
	end
	stripe(m, "Sash", 0.66, 0.22, SASH)
	add(m, "SashKnot", Vector3.new(0.32, 0.3, 0.1), Vector3.new(0.52, 0.66, -1.86), SASH)
	add(m, "SashTail", Vector3.new(0.13, 0.42, 0.06), CFrame.new(0.44, 0.34, -1.87) * CFrame.Angles(0, 0, 0.22), SASH)
	add(m, "SashTail", Vector3.new(0.13, 0.36, 0.06), CFrame.new(0.62, 0.37, -1.875) * CFrame.Angles(0, 0, -0.28), SASH)
	local sh = Vector3.new(-0.5, 0.66, -1.84)
	add(m, "Shuriken", Vector3.new(0.3, 0.3, 0.04), sh, STEEL)
	add(m, "Shuriken", Vector3.new(0.3, 0.3, 0.04), CFrame.new(sh + Vector3.new(0, 0, -0.012)) * CFrame.Angles(0, 0, math.rad(45)), STEEL)
	add(m, "ShurikenHole", Vector3.new(0.08, 0.08, 0.04), sh + Vector3.new(0, 0, -0.03), GI)
	-- hood + mask
	add(m, "HoodTop", Vector3.new(1.7, 0.4, 1.7), Vector3.new(0, 3.0, -1.0), GI)
	for _, s in ipairs({ -1, 1 }) do add(m, "HoodSide", Vector3.new(0.1, 1.5, 1.7), Vector3.new(s * 0.81, 2.25, -1.0), GI) end
	add(m, "HoodBack", Vector3.new(1.7, 1.5, 0.12), Vector3.new(0, 2.25, -0.19), GI)
	add(m, "HoodBrow", Vector3.new(1.7, 0.2, 0.1), Vector3.new(0, 2.77, -1.82), GI)
	add(m, "MaskFace", Vector3.new(1.7, 0.58, 0.1), Vector3.new(0, 1.82, -1.82), GI)
	add(m, "Headband", Vector3.new(1.76, 0.16, 1.76), Vector3.new(0, 2.92, -1.0), SASH)
	add(m, "BandKnot", Vector3.new(0.3, 0.26, 0.16), Vector3.new(0, 2.92, -0.06), SASH)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "BandTail", Vector3.new(0.13, 0.08, 0.75), CFrame.new(s * 0.14, 2.8, 0.3) * CFrame.Angles(-0.5, s * 0.3, 0), SASH)
	end
	-- katana across the back (hilt over the right shoulder)
	local d = Vector3.new(0.56, 0.56, -0.61)
	local K = along(Vector3.new(-0.12, 2.18, 1.02), d)
	add(m, "Sheath", Vector3.new(0.2, 1.7, 0.24), K, rgb(60, 20, 25))
	add(m, "SheathTip", Vector3.new(0.21, 0.12, 0.25), K * CFrame.new(0, -0.86, 0), GOLD)
	add(m, "Tsuba", Vector3.new(0.42, 0.07, 0.42), K * CFrame.new(0, 0.88, 0), GOLD)
	add(m, "Hilt", Vector3.new(0.15, 0.55, 0.17), K * CFrame.new(0, 1.18, 0), BLACK)
	for _, y in ipairs({ 1.05, 1.2, 1.35 }) do add(m, "HiltWrap", Vector3.new(0.16, 0.06, 0.18), K * CFrame.new(0, y, 0), WHITE) end
	-- tabi
	paintLegs(m, GI, GI)
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs({ -0.2, 0.02 }) do add(m, "LegWrap", Vector3.new(0.34, 0.06, 0.34), Vector3.new(s * 0.42, y, 0.2), GI2) end
		add(m, "TabiSplit", Vector3.new(0.04, 0.17, 0.22), Vector3.new(s * 0.32, SOLE + 0.085, -0.4), GI2)
	end
end

OUTFITS.Football = function(m)
	-- a red kit: jersey with collar, V-neck and sleeves, number 10 on the back, white shorts, red socks,
	-- black boots and a ball at its feet
	local KIT, BOOT = rgb(210, 30, 45), rgb(28, 28, 34)
	shirt(m, KIT, 0.62, 1.65)
	add(m, "Shorts", Vector3.new(2.28, 0.42, 3.08), Vector3.new(0, 0.43, 0.2), WHITE)
	add(m, "ShortsFront", Vector3.new(1.88, 0.16, 0.58), Vector3.new(0, 0.58, -1.5), WHITE)
	stripe(m, "Hem", 0.66, 0.06, WHITE)
	add(m, "Collar", Vector3.new(1.62, 0.16, 1.62), Vector3.new(0, 1.6, -1.0), WHITE)
	for _, s in ipairs({ -1, 1 }) do
		local z = -1.81 - (s > 0 and 0.006 or 0)
		bar(m, "VNeck", Vector3.new(s * 0.32, 1.55, z), Vector3.new(0, 1.3, z), 0.1, 0.06, WHITE)
		add(m, "Sleeve", Vector3.new(0.36, 0.45, 1.86), Vector3.new(s * 1.22, 1.3, 0.4), KIT)
		add(m, "SleeveBand", Vector3.new(0.37, 0.08, 1.87), Vector3.new(s * 1.22, 1.1, 0.4), WHITE)
	end
	local Z = 1.76
	add(m, "Number1", Vector3.new(0.12, 0.46, 0.06), Vector3.new(-0.3, 0.9, Z), WHITE)
	for _, x in ipairs({ 0.02, 0.38 }) do add(m, "Number0", Vector3.new(0.1, 0.46, 0.06), Vector3.new(x, 0.9, Z), WHITE) end
	for _, y in ipairs({ 0.72, 1.08 }) do add(m, "Number0", Vector3.new(0.46, 0.1, 0.06), Vector3.new(0.2, y, Z), WHITE) end
	add(m, "Crest", Vector3.new(0.24, 0.28, 0.05), Vector3.new(-0.45, 1.3, -1.805), GOLD)
	add(m, "Armband", Vector3.new(0.38, 0.16, 0.7), Vector3.new(-1.22, 0.88, 0.4), GOLD)
	add(m, "Sweatband", Vector3.new(1.56, 0.18, 1.56), Vector3.new(0, 2.85, -1.0), WHITE)
	add(m, "SweatStripe", Vector3.new(1.58, 0.05, 1.58), Vector3.new(0, 2.85, -1.0), KIT)
	-- socks, boots, ball
	paintRole(m, "Leg", KIT)
	for _, s in ipairs({ -1, 1 }) do add(m, "SockBand", Vector3.new(0.34, 0.07, 0.34), Vector3.new(s * 0.42, 0.08, 0.2), WHITE) end
	boots(m, BOOT, nil, { sole = WHITE })
	for _, s in ipairs({ -1, 1 }) do add(m, "BootStripe", Vector3.new(0.64, 0.05, 0.36), Vector3.new(s * 0.42, SOLE + 0.13, -0.1), WHITE) end
	local bp = Vector3.new(0.62, SOLE + 0.34, -1.05)
	add(m, "Ball", Vector3.new(0.68, 0.68, 0.68), bp, WHITE)
	for _, o in ipairs({ { 0, 0, -1 }, { 0, 1, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 } }) do
		local size = Vector3.new(o[1] ~= 0 and 0.04 or 0.26, o[2] ~= 0 and 0.04 or 0.26, o[3] ~= 0 and 0.04 or 0.26)
		add(m, "BallPatch", size, bp + Vector3.new(o[1], o[2], o[3]) * 0.35, BLACK)
	end
end

OUTFITS.King = function(m)
	-- purple tunic with gold trim and belt, an ermine collar, a gold chain with a medallion, a long red royal cape with
	-- ermine edges, a tall crown with pearls and jewels, a scepter, white hose and velvet slippers
	local ROBE, VELVET, TUNIC, GOLD2 = rgb(180, 20, 42), rgb(125, 10, 30), rgb(95, 38, 155), rgb(235, 165, 25)
	local RUBY, SAPPHIRE, EMERALD = rgb(230, 30, 50), rgb(40, 110, 255), rgb(40, 200, 90)
	shirt(m, TUNIC, 0.25, 1.65)
	stripe(m, "Trim", 0.32, 0.1, GOLD)
	stripe(m, "Belt", 0.66, 0.14, GOLD2)
	add(m, "BeltGem", Vector3.new(0.22, 0.2, 0.05), Vector3.new(0, 0.66, -1.84), RUBY)
	add(m, "Ermine", Vector3.new(1.95, 0.3, 1.95), Vector3.new(0, 1.66, -0.9), WHITE)
	for _, x in ipairs({ -0.6, -0.2, 0.2, 0.6 }) do add(m, "ErmineSpot", Vector3.new(0.1, 0.13, 0.04), Vector3.new(x, 1.66, -1.895), BLACK) end
	for _, s in ipairs({ -1, 1 }) do
		local z = -1.81 - (s > 0 and 0.006 or 0)
		bar(m, "Chain", Vector3.new(s * 0.55, 1.5, z), Vector3.new(0, 1.12, z), 0.07, 0.05, GOLD)
	end
	add(m, "Medallion", Vector3.new(0.32, 0.32, 0.06), Vector3.new(0, 1.04, -1.84), GOLD)
	add(m, "MedallionGem", Vector3.new(0.15, 0.15, 0.04), Vector3.new(0, 1.04, -1.885), SAPPHIRE)
	-- royal cape down to the ground
	add(m, "Cape", Vector3.new(2.5, 2.05, 0.14), Vector3.new(0, 0.58, 1.86), ROBE)
	add(m, "CapeShoulders", Vector3.new(2.54, 0.16, 1.75), Vector3.new(0, 1.7, 0.95), ROBE)
	for _, s in ipairs({ -1, 1 }) do add(m, "CapeSide", Vector3.new(0.14, 2.05, 0.75), Vector3.new(s * 1.2, 0.58, 1.48), ROBE) end
	add(m, "ErmineHem", Vector3.new(2.58, 0.24, 0.22), Vector3.new(0, -0.33, 1.86), WHITE)
	for _, s in ipairs({ -1, 1 }) do add(m, "ErmineEdge", Vector3.new(0.22, 2.05, 0.22), Vector3.new(s * 1.28, 0.58, 1.86), WHITE) end
	for _, x in ipairs({ -0.9, -0.3, 0.3, 0.9 }) do add(m, "ErmineSpot", Vector3.new(0.1, 0.12, 0.04), Vector3.new(x, -0.33, 1.99), BLACK) end
	for _, y in ipairs({ 0.2, 0.9 }) do
		for _, s in ipairs({ -1, 1 }) do add(m, "ErmineSpot", Vector3.new(0.1, 0.12, 0.04), Vector3.new(s * 1.28, y, 1.99), BLACK) end
	end
	-- crown
	local CY = 3.0
	add(m, "CrownRim", Vector3.new(1.7, 0.08, 1.7), Vector3.new(0, CY + 0.04, -1.0), GOLD2)
	add(m, "CrownBand", Vector3.new(1.62, 0.34, 1.62), Vector3.new(0, CY + 0.17, -1.0), GOLD)
	add(m, "CrownVelvet", Vector3.new(1.3, 0.44, 1.3), Vector3.new(0, CY + 0.32, -1.0), VELVET)
	for k = 0, 3 do
		local a = k * math.pi / 2
		local mid = Vector3.new(math.sin(a), 0, -math.cos(a)) * 0.7 + Vector3.new(0, 0, -1.0)
		add(m, "CrownPoint", Vector3.new(0.34, 0.42, 0.34), Vector3.new(mid.X, CY + 0.55, mid.Z), GOLD)
		ball(m, "Pearl", 0.16, Vector3.new(mid.X, CY + 0.84, mid.Z), WHITE)
		local b = a + math.pi / 4
		local cor = Vector3.new(math.sin(b), 0, -math.cos(b)) * 0.95 + Vector3.new(0, 0, -1.0)
		add(m, "CrownPoint", Vector3.new(0.24, 0.26, 0.24), CFrame.new(cor.X, CY + 0.47, cor.Z) * CFrame.Angles(0, b, 0), GOLD)
		ball(m, "Pearl", 0.12, Vector3.new(cor.X, CY + 0.66, cor.Z), WHITE)
	end
	ball(m, "CrownOrb", 0.26, Vector3.new(0, CY + 0.66, -1.0), GOLD)
	add(m, "CrownCross", Vector3.new(0.08, 0.28, 0.08), Vector3.new(0, CY + 0.92, -1.0), GOLD)
	add(m, "CrownCross", Vector3.new(0.22, 0.08, 0.08), Vector3.new(0, CY + 0.95, -1.0), GOLD)
	add(m, "Jewel", Vector3.new(0.22, 0.22, 0.06), Vector3.new(0, CY + 0.17, -1.84), RUBY)
	add(m, "Jewel", Vector3.new(0.22, 0.22, 0.06), Vector3.new(0, CY + 0.17, -0.16), RUBY)
	for _, s in ipairs({ -1, 1 }) do add(m, "Jewel", Vector3.new(0.06, 0.22, 0.22), Vector3.new(s * 0.84, CY + 0.17, -1.0), EMERALD) end
	-- scepter
	add(m, "Scepter", Vector3.new(0.14, 2.3, 0.14), Vector3.new(1.62, 0.65, -0.6), GOLD)
	add(m, "ScepterCollar", Vector3.new(0.3, 0.12, 0.3), Vector3.new(1.62, 1.84, -0.6), GOLD2)
	ball(m, "ScepterOrb", 0.42, Vector3.new(1.62, 2.1, -0.6), RUBY, { Reflectance = 0.15 })
	add(m, "ScepterCross", Vector3.new(0.07, 0.24, 0.07), Vector3.new(1.62, 2.42, -0.6), GOLD)
	add(m, "ScepterCross", Vector3.new(0.18, 0.07, 0.07), Vector3.new(1.62, 2.45, -0.6), GOLD)
	-- white hose + velvet slippers
	paintRole(m, "Leg", WHITE)
	boots(m, VELVET, nil, { long = true, sole = GOLD2 })
	for _, s in ipairs({ -1, 1 }) do ball(m, "Pompom", 0.16, Vector3.new(s * 0.42, SOLE + 0.24, -0.6), GOLD) end
end

OUTFITS.Mailbox = function(m)
	-- the body is a blue mailbox (stepped round top) with a framed door, rivets, a slot with a letter sticking out, an
	-- address label and a red flag; the head pops out of the top wearing a postman's cap and holding a letter
	local c = colorsOf("Mailbox")
	local METAL, TRIM = rgb(200, 205, 215), rgb(20, 55, 135)
	reshape(m, "Body", Vector3.new(2.2, 1.9, 3.1), Vector3.new(0, 1.15, 0.2))
	add(m, "Roof", Vector3.new(1.9, 0.22, 3.1), Vector3.new(0, 2.21, 0.2), c.primary)
	add(m, "Roof2", Vector3.new(1.4, 0.18, 3.1), Vector3.new(0, 2.41, 0.2), c.primary)
	add(m, "Roof3", Vector3.new(0.8, 0.12, 3.1), Vector3.new(0, 2.56, 0.2), c.primary)
	reshape(m, "Chest", Vector3.new(1.9, 1.7, 0.3), Vector3.new(0, 1.15, -1.45))
	moveHead(m, Vector3.new(0, 0.95, 0))
	add(m, "Door", Vector3.new(1.5, 1.3, 0.05), Vector3.new(0, 1.1, -1.62), c.secondary)
	for _, y in ipairs({ 0.43, 1.77 }) do add(m, "DoorFrame", Vector3.new(1.62, 0.06, 0.04), Vector3.new(0, y, -1.66), TRIM) end
	for _, s in ipairs({ -1, 1 }) do add(m, "DoorFrame", Vector3.new(0.06, 1.4, 0.04), Vector3.new(s * 0.78, 1.1, -1.66), TRIM) end
	add(m, "Slot", Vector3.new(0.9, 0.1, 0.04), Vector3.new(0, 1.55, -1.665), BLACK)
	local env = CFrame.new(0.05, 1.66, -1.69) * CFrame.Angles(-0.3, 0, 0.06)
	add(m, "Envelope", Vector3.new(0.6, 0.3, 0.03), env, WHITE)
	add(m, "EnvelopeStripe", Vector3.new(0.6, 0.05, 0.035), env * CFrame.new(0, 0.12, 0), RED)
	add(m, "Handle", Vector3.new(0.12, 0.3, 0.08), Vector3.new(0.55, 1.0, -1.68), METAL)
	add(m, "Label", Vector3.new(0.8, 0.22, 0.04), Vector3.new(0, 0.72, -1.665), WHITE)
	for _, x in ipairs({ -0.22, -0.07, 0.08, 0.22 }) do add(m, "LabelText", Vector3.new(0.09, 0.1, 0.03), Vector3.new(x, 0.72, -1.69), TRIM) end
	for _, x in ipairs({ -0.62, 0.62 }) do
		for _, y in ipairs({ 0.55, 1.65 }) do add(m, "Rivet", Vector3.new(0.08, 0.08, 0.03), Vector3.new(x, y, -1.66), METAL) end
	end
	-- envelope icon on the left side, flag on the right side
	add(m, "SideIcon", Vector3.new(0.04, 0.38, 0.6), Vector3.new(-1.12, 1.78, 0.4), WHITE)
	for _, s in ipairs({ -1, 1 }) do bar(m, "SideIconV", Vector3.new(-1.14, 1.95, 0.4 + s * 0.28), Vector3.new(-1.14, 1.76, 0.4), 0.04, 0.04, TRIM) end
	add(m, "FlagHinge", Vector3.new(0.14, 0.22, 0.22), Vector3.new(1.17, 1.65, 0.9), METAL)
	add(m, "FlagPost", Vector3.new(0.1, 1.0, 0.1), Vector3.new(1.27, 2.05, 0.9), METAL)
	add(m, "Flag", Vector3.new(0.05, 0.4, 0.62), Vector3.new(1.27, 2.36, 0.6), RED)
	-- postman cap (head top is at 3.95 now)
	local HT = 3.95
	add(m, "Cap", Vector3.new(1.6, 0.36, 1.6), Vector3.new(0, HT + 0.18, -1.0), TRIM)
	add(m, "CapTop", Vector3.new(1.74, 0.14, 1.74), Vector3.new(0, HT + 0.43, -1.0), TRIM)
	add(m, "CapBand", Vector3.new(1.64, 0.1, 1.64), Vector3.new(0, HT + 0.06, -1.0), BLACK)
	add(m, "CapVisor", Vector3.new(1.2, 0.08, 0.55), Vector3.new(0, HT + 0.03, -1.98), BLACK)
	add(m, "CapBadge", Vector3.new(0.3, 0.24, 0.05), Vector3.new(0, HT + 0.22, -1.83), GOLD)
	-- letter in the beak
	local letter = CFrame.new(0.42, 2.88, -2.42) * CFrame.Angles(0, -0.4, 0.15)
	add(m, "Letter", Vector3.new(0.75, 0.5, 0.05), letter, WHITE)
	add(m, "Stamp", Vector3.new(0.18, 0.18, 0.04), letter * CFrame.new(0.22, 0.1, -0.04), RED)
	add(m, "LetterLine", Vector3.new(0.4, 0.04, 0.04), letter * CFrame.new(-0.1, -0.05, -0.035), GREY)
	add(m, "LetterLine", Vector3.new(0.3, 0.04, 0.04), letter * CFrame.new(-0.15, -0.14, -0.035), GREY)
end

OUTFITS.Galaxy = function(m)
	-- a cosmic duck: stars all over, glowing star eyes, a tilted planet ring with a little planet and moon, a star tiara,
	-- a black hole with a glowing disc behind the head, a comet for a tail and glowing feet
	local VOID = rgb(6, 4, 16)
	local NEB_P, NEB_B, NEB_K, STAR, MOON = rgb(175, 85, 255), rgb(80, 205, 255), rgb(255, 95, 205), rgb(255, 255, 255), rgb(255, 232, 140)
	local PALETTE = { STAR, NEB_B, NEB_K, MOON, STAR, NEB_P }
	local function glow(name, size, cf, col, extra) return add(m, name, size, cf, col, glowOpts(col, extra)) end
	recolorEyes(m, rgb(28, 20, 75), STAR)
	paintRole(m, "Eye", nil, { Material = Enum.Material.Neon })
	local stars = {
		{ 1.385, 1.2, 0.0, "x" }, { 1.385, 0.85, 0.7, "x" }, { 1.385, 1.32, 1.05, "x" },
		{ -1.385, 1.15, 0.15, "x" }, { -1.385, 0.8, 0.85, "x" }, { -1.385, 1.3, 1.1, "x" },
		{ 1.105, 0.4, -0.85, "x" }, { -1.105, 0.35, -0.6, "x" }, { 1.105, 0.35, 1.45, "x" },
		{ 0.5, 1.605, 0.95, "y" }, { -0.6, 1.605, 0.45, "y" }, { 0.15, 1.605, 1.45, "y" }, { -0.2, 1.605, -0.05, "y" },
		{ -0.42, 1.2, -1.755, "z" }, { 0.45, 0.8, -1.755, "z" }, { 0.12, 0.62, -1.755, "z" }, { -0.6, 0.75, -1.755, "z" },
		{ 0.755, 2.75, -0.6, "x" }, { 0.755, 1.85, -0.85, "x" }, { -0.755, 2.6, -0.45, "x" }, { -0.755, 1.8, -1.2, "x" },
		{ 0.42, 1.755, 1.8, "y" }, { -0.35, 1.755, 1.7, "y" },
	}
	for k, sd in ipairs(stars) do
		local sz = (k % 3 == 0) and 0.14 or 0.1
		local ax = sd[4]
		local size = Vector3.new(ax == "x" and 0.03 or sz, ax == "y" and 0.03 or sz, ax == "z" and 0.03 or sz)
		glow("Star", size, Vector3.new(sd[1], sd[2], sd[3]), PALETTE[(k % #PALETTE) + 1])
	end
	-- tilted planet ring around the body
	local ringCf = CFrame.new(0, 0.95, 0.2) * CFrame.Angles(math.rad(12), 0, math.rad(-10))
	for _, z in ipairs({ -2.25, 2.25 }) do glow("Ring", Vector3.new(3.7, 0.07, 0.16), ringCf * CFrame.new(0, 0, z), NEB_B) end
	for _, s in ipairs({ -1, 1 }) do glow("Ring", Vector3.new(0.16, 0.07, 4.66), ringCf * CFrame.new(s * 1.85, 0, 0), NEB_B) end
	ball(m, "Planet", 0.34, (ringCf * CFrame.new(1.85, 0, 1.0)).Position, NEB_K, { Material = Enum.Material.SmoothPlastic })
	ball(m, "Moon", 0.26, (ringCf * CFrame.new(-1.85, 0, -1.1)).Position, MOON, { Material = Enum.Material.SmoothPlastic })
	-- star tiara + north star
	glow("Tiara", Vector3.new(1.58, 0.06, 1.58), Vector3.new(0, 3.03, -1.0), NEB_P)
	for _, k in ipairs({ -2, -1, 1, 2 }) do
		local y = 3.12 + (2 - math.abs(k)) * 0.07
		glow("TiaraStar", Vector3.new(0.15, 0.15, 0.15), CFrame.new(k * 0.3, y, -1.62) * CFrame.Angles(0, math.rad(45), math.rad(45)), (k % 2 == 0) and NEB_B or MOON)
	end
	local big = glow("NorthStar", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 3.5, -1.55) * CFrame.Angles(0, math.rad(45), math.rad(45)), MOON)
	light(big, 7, 0.7)
	-- black hole behind the head
	ball(m, "BlackHole", 0.72, Vector3.new(0, 3.08, 0.08), VOID)
	local discCf = CFrame.new(0, 3.08, 0.12) * CFrame.Angles(math.rad(70), 0, math.rad(90))
	local disc = glow("Accretion", Vector3.new(0.05, 1.4, 1.4), discCf, rgb(255, 150, 70), { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
	glow("AccretionInner", Vector3.new(0.06, 0.98, 0.98), discCf, rgb(255, 230, 160), { Shape = Enum.PartType.Cylinder })
	light(disc, 6, 0.5)
	-- comet tail
	for _, t in ipairs(tplAll(m, "TailTip")) do t.Color = NEB_B; t.Material = Enum.Material.Neon end
	glow("Comet", Vector3.new(0.42, 0.3, 0.35), Vector3.new(0, 1.85, 2.62), NEB_B, { Transparency = 0.3 })
	glow("Comet", Vector3.new(0.3, 0.22, 0.3), Vector3.new(0, 1.87, 2.9), NEB_P, { Transparency = 0.5 })
	glow("Comet", Vector3.new(0.18, 0.14, 0.25), Vector3.new(0, 1.89, 3.15), NEB_K, { Transparency = 0.7 })
	-- dark legs with glowing feet
	paintLegs(m, rgb(24, 15, 56), NEB_P)
	paintRole(m, "Foot", nil, { Material = Enum.Material.Neon })
	for _, s in ipairs({ -1, 1 }) do glow("LegStar", Vector3.new(0.08, 0.08, 0.03), Vector3.new(s * 0.42, 0.0, 0.035), STAR) end
end

OUTFITS.Dragon = function(m)
	-- a real little dragon: slit amber eyes, horns, a fin ridge, bat wings, belly plates, scales, a long spiked tail with a
	-- spade, smoking nostrils, fire breath and clawed feet
	local c = colorsOf("Dragon")
	local SCALE, DARK = c.primary, c.secondary
	local HORN, BELLY, CLAW = rgb(245, 225, 175), rgb(250, 190, 80), rgb(250, 240, 215)
	local MEMB, BONE, SPIKE = rgb(115, 24, 22), rgb(80, 14, 14), rgb(255, 165, 40)
	local function fire(name, size, cf, col, extra) return add(m, name, size, cf, col, glowOpts(col, extra)) end
	recolorEyes(m, rgb(255, 205, 50), rgb(255, 160, 20))
	paintRole(m, "EyeWhite", nil, { Material = Enum.Material.Neon })
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Slit", Vector3.new(0.07, 0.3, 0.03), Vector3.new(s * 0.56, 2.38, -1.88), BLACK)
		add(m, "Brow", Vector3.new(0.44, 0.1, 0.08), CFrame.new(s * 0.52, 2.72, -1.83) * CFrame.Angles(0, 0, s * 0.3), DARK)
	end
	-- snout: nostrils with smoke, fire breath
	paintRole(m, "Beak", rgb(230, 85, 50))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Nostril", Vector3.new(0.1, 0.04, 0.12), Vector3.new(s * 0.22, 2.265, -2.3), BLACK)
	end
	fire("FireCore", Vector3.new(0.3, 0.24, 0.6), Vector3.new(0, 1.97, -2.75), rgb(255, 235, 120))
	local f = fire("Fire", Vector3.new(0.5, 0.42, 0.5), Vector3.new(0, 1.98, -3.05), rgb(255, 130, 20), { Transparency = 0.1 })
	fire("FireTip", Vector3.new(0.34, 0.3, 0.32), Vector3.new(0, 2.02, -3.4), rgb(255, 70, 20), { Transparency = 0.25 })
	fire("Spark", Vector3.new(0.1, 0.1, 0.1), Vector3.new(0.3, 2.25, -3.2), rgb(255, 200, 60))
	fire("Spark", Vector3.new(0.08, 0.08, 0.08), Vector3.new(-0.28, 1.8, -3.35), rgb(255, 200, 60))
	light(f, 7, 0.7)
	-- horns + frills
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Horn", Vector3.new(0.28, 0.48, 0.28), CFrame.new(s * 0.48, 3.14, -0.62) * CFrame.Angles(0.6, 0, s * -0.25), HORN)
		add(m, "HornTip", Vector3.new(0.2, 0.4, 0.2), CFrame.new(s * 0.56, 3.42, -0.3) * CFrame.Angles(1.15, 0, s * -0.3), HORN)
		add(m, "Frill", Vector3.new(0.06, 0.38, 0.5), CFrame.new(s * 0.79, 2.35, -0.55) * CFrame.Angles(0.35, 0, 0), DARK)
	end
	-- fin ridge (head + back)
	for _, fd in ipairs({ { 3.0, -1.35, 0.26 }, { 3.0, -0.95, 0.34 }, { 3.0, -0.55, 0.28 }, { 1.6, -0.1, 0.36 }, { 1.6, 0.35, 0.44 }, { 1.6, 0.8, 0.44 }, { 1.6, 1.25, 0.36 } }) do
		local h = fd[3]
		wedge(m, "Spike", Vector3.new(0.12, h, h * 1.1), Vector3.new(0, fd[1] + h / 2, fd[2]), SPIKE)
	end
	-- bat wings
	for _, s in ipairs({ -1, 1 }) do
		local F = CFrame.new(s * 0.9, 1.68, 0.75) * CFrame.Angles(0, 0, s * -0.45)
		add(m, "WingArm", Vector3.new(0.16, 1.9, 0.16), F * CFrame.new(0, 0.95, 0), BONE)
		add(m, "WingClaw", Vector3.new(0.12, 0.26, 0.12), F * CFrame.new(0, 2.0, -0.1) * CFrame.Angles(-0.6, 0, 0), CLAW)
		add(m, "Membrane", Vector3.new(0.07, 1.8, 0.6), F * CFrame.new(0, 0.95, 0.38), MEMB)
		add(m, "Membrane", Vector3.new(0.07, 1.35, 0.55), F * CFrame.new(0, 0.72, 0.95), MEMB)
		add(m, "Membrane", Vector3.new(0.07, 0.85, 0.5), F * CFrame.new(0, 0.47, 1.47), MEMB)
		add(m, "WingBone", Vector3.new(0.1, 0.1, 0.62), F * CFrame.new(0, 1.85, 0.38), BONE)
		add(m, "WingBone", Vector3.new(0.1, 0.1, 0.57), F * CFrame.new(0, 1.395, 0.95), BONE)
		add(m, "WingBone", Vector3.new(0.1, 0.1, 0.52), F * CFrame.new(0, 0.895, 1.47), BONE)
	end
	-- belly plates + scales
	for k, y in ipairs({ 0.65, 0.9, 1.15, 1.38 }) do
		add(m, "Belly", Vector3.new((k == 1 or k == 4) and 1.1 or 1.35, 0.2, 0.06), Vector3.new(0, y, -1.78), BELLY)
	end
	add(m, "BellyLow", Vector3.new(1.7, 0.24, 0.06), Vector3.new(0, 0.36, -1.33), BELLY)
	for _, s in ipairs({ -1, 1 }) do
		for _, sc in ipairs({ { 1.25, 0.0 }, { 1.25, 0.6 }, { 0.92, 0.3 }, { 0.92, 0.9 } }) do
			add(m, "Scale", Vector3.new(0.04, 0.2, 0.2), CFrame.new(s * 1.385, sc[1], sc[2]) * CFrame.Angles(math.rad(45), 0, 0), DARK)
		end
	end
	-- long tail with spikes and a spade
	add(m, "TailSeg", Vector3.new(0.72, 0.5, 0.7), Vector3.new(0, 1.15, 2.55), SCALE)
	add(m, "TailSeg", Vector3.new(0.54, 0.4, 0.62), Vector3.new(0, 0.84, 2.98), SCALE)
	add(m, "TailSeg", Vector3.new(0.4, 0.3, 0.52), Vector3.new(0, 0.58, 3.32), DARK)
	add(m, "TailSpade", Vector3.new(0.08, 0.56, 0.56), CFrame.new(0, 0.6, 3.68) * CFrame.Angles(math.rad(45), 0, 0), DARK)
	for _, t in ipairs({ { 1.4, 2.55, 0.26 }, { 1.04, 2.98, 0.22 }, { 0.73, 3.32, 0.18 } }) do
		wedge(m, "TailSpike", Vector3.new(0.1, t[3], t[3]), Vector3.new(0, t[1] + t[3] / 2, t[2]), SPIKE)
	end
	-- scaly legs with claws
	paintLegs(m, DARK, SCALE)
	for _, s in ipairs({ -1, 1 }) do
		for _, dx in ipairs({ -0.18, 0, 0.18 }) do
			add(m, "Claw", Vector3.new(0.1, 0.1, 0.14), Vector3.new(s * 0.42 + dx, SOLE + 0.05, -0.53), CLAW)
		end
	end
end

OUTFITS.Angel = function(m)
	-- a long white robe with a gold hem, toga sash and cord, an octagonal glowing halo, big feathered wings, a golden
	-- harp, rosy cheeks, little sparkles and gold sandals
	local HALO, ROBE, SOFTGOLD = rgb(255, 222, 95), rgb(242, 246, 255), rgb(255, 205, 80)
	local F1, F2, F3 = rgb(255, 255, 255), rgb(238, 243, 255), rgb(222, 231, 252)
	local smooth = { Material = Enum.Material.SmoothPlastic }
	shirt(m, ROBE, 0.25, 1.65)
	add(m, "Skirt", Vector3.new(2.34, 0.42, 3.14), Vector3.new(0, 0.12, 0.2), ROBE)
	add(m, "Hem", Vector3.new(2.38, 0.1, 3.18), Vector3.new(0, -0.07, 0.2), SOFTGOLD)
	add(m, "Sash", Vector3.new(0.22, 1.2, 0.06), CFrame.new(0.05, 1.02, -1.81) * CFrame.Angles(0, 0, 0.62), SOFTGOLD)
	add(m, "SashBack", Vector3.new(0.22, 1.2, 0.06), CFrame.new(0.05, 0.95, 1.76) * CFrame.Angles(0, 0, -0.62), SOFTGOLD)
	stripe(m, "Cord", 0.62, 0.07, SOFTGOLD)
	add(m, "Tassel", Vector3.new(0.1, 0.32, 0.06), Vector3.new(-0.5, 0.42, -1.84), SOFTGOLD)
	ball(m, "TasselKnot", 0.14, Vector3.new(-0.5, 0.6, -1.84), SOFTGOLD)
	-- octagonal halo
	local hc = CFrame.new(0, 3.55, -0.95) * CFrame.Angles(math.rad(-12), 0, 0)
	local hb
	for _, s in ipairs({ -1, 1 }) do
		hb = add(m, "Halo", Vector3.new(0.66, 0.1, 0.16), hc * CFrame.new(0, 0, s * 0.55), HALO, neon(HALO))
		add(m, "Halo", Vector3.new(0.16, 0.1, 0.66), hc * CFrame.new(s * 0.55, 0, 0), HALO, neon(HALO))
		for _, t in ipairs({ -1, 1 }) do
			add(m, "Halo", Vector3.new(0.42, 0.1, 0.16), hc * CFrame.new(s * 0.44, 0, t * 0.44) * CFrame.Angles(0, math.atan2(t, s), 0), HALO, neon(HALO))
		end
	end
	light(hb, 7, 0.6)
	-- feathered wings (rows get shorter towards the back, all ending at the wing tip)
	for _, s in ipairs({ -1, 1 }) do
		local F = CFrame.new(s * 0.75, 1.7, 1.0) * CFrame.Angles(0, 0, s * -0.55) * CFrame.Angles(0.25, 0, 0)
		add(m, "WingArm", Vector3.new(0.2, 2.0, 0.4), F * CFrame.new(0, 1.0, 0), F1, smooth)
		add(m, "Feather", Vector3.new(0.18, 1.75, 0.42), F * CFrame.new(0, 1.03, 0.4), F2, smooth)
		add(m, "Feather", Vector3.new(0.16, 1.35, 0.42), F * CFrame.new(0, 1.23, 0.8), F1, smooth)
		add(m, "Feather", Vector3.new(0.14, 0.95, 0.42), F * CFrame.new(0, 1.43, 1.2), F3, smooth)
		add(m, "Feather", Vector3.new(0.12, 0.55, 0.38), F * CFrame.new(0, 1.63, 1.58), F2, smooth)
		add(m, "WingTip", Vector3.new(0.14, 0.45, 0.3), F * CFrame.new(0, 2.15, 0.1), F1, smooth)
	end
	-- golden harp
	local hx = 1.62
	local p1, p2, p3, p4 = Vector3.new(hx, 0.32, -1.05), Vector3.new(hx, 1.5, -1.05), Vector3.new(hx, 1.25, -0.3), Vector3.new(hx, 0.32, -0.95)
	bar(m, "HarpColumn", p1, p2, 0.12, 0.12, GOLD)
	bar(m, "HarpNeck", p2, p3, 0.12, 0.12, GOLD)
	bar(m, "HarpBody", p3, p4, 0.16, 0.16, GOLD)
	add(m, "HarpBase", Vector3.new(0.14, 0.1, 0.3), Vector3.new(hx, 0.3, -1.0), GOLD)
	for k = 1, 4 do
		local z = -1.05 + k * 0.15
		local top = 1.5 - 0.25 * (z + 1.05) / 0.75
		local bot = 1.25 - 0.93 * (-0.3 - z) / 0.65
		add(m, "HarpString", Vector3.new(0.025, top - bot - 0.05, 0.025), Vector3.new(hx, (top + bot) / 2, z), WHITE)
	end
	-- sparkles + blush
	for _, sp in ipairs({ { 1.25, 3.15, -0.4 }, { -1.3, 2.75, -0.7 }, { 0.95, 2.3, -1.95 }, { -0.85, 3.45, -1.6 } }) do
		add(m, "Sparkle", Vector3.new(0.1, 0.1, 0.1), CFrame.new(sp[1], sp[2], sp[3]) * CFrame.Angles(math.rad(45), 0, math.rad(45)), HALO, neon(HALO))
	end
	for _, s in ipairs({ -1, 1 }) do add(m, "Blush", Vector3.new(0.06, 0.18, 0.32), Vector3.new(s * 0.78, 2.05, -1.05), rgb(255, 170, 175)) end
	-- gold sandals
	for _, s in ipairs({ -1, 1 }) do
		add(m, "SandalSole", Vector3.new(0.6, 0.05, 0.76), Vector3.new(s * 0.42, SOLE + 0.025, -0.12), SOFTGOLD)
		add(m, "SandalStrap", Vector3.new(0.58, 0.06, 0.12), Vector3.new(s * 0.42, SOLE + 0.17, -0.25), SOFTGOLD)
		add(m, "SandalLace", Vector3.new(0.34, 0.06, 0.34), Vector3.new(s * 0.42, -0.24, 0.2), SOFTGOLD)
	end
end

OUTFITS.Lava = function(m)
	-- a magma golem: rocky body with glowing cracks, magma eyes and mouth, a little volcano erupting on the head,
	-- lava drips, obsidian shards on the back, rock legs and a lava puddle under its feet
	local ROCK, ROCK2, OBS = rgb(60, 47, 45), rgb(88, 68, 62), rgb(26, 20, 24)
	local MAGMA, HOT, CORE = rgb(255, 95, 15), rgb(255, 165, 35), rgb(255, 235, 120)
	local function glow(name, size, cf, col) return add(m, name, size, cf, col or MAGMA, glowOpts(col or MAGMA)) end
	local function crack(pts) for i = 1, #pts - 1 do bar(m, "Crack", pts[i], pts[i + 1], 0.06, 0.06, MAGMA, neon(MAGMA)) end end
	for _, r in ipairs({ "Primary", "Secondary", "Head" }) do paintRole(m, r, nil, { Material = Enum.Material.Slate }) end
	recolorEyes(m, HOT, CORE)
	paintRole(m, "EyeWhite", nil, { Material = Enum.Material.Neon })
	paintRole(m, "Eye", nil, { Material = Enum.Material.Neon })
	paintRole(m, "Beak", ROCK2, { Material = Enum.Material.Basalt })
	glow("Mouth", Vector3.new(0.84, 0.06, 0.64), Vector3.new(0, 1.95, -2.02))
	-- glowing cracks
	for _, s in ipairs({ -1, 1 }) do
		local x = s * 1.385
		crack({ Vector3.new(x, 1.35, -0.35), Vector3.new(x, 1.05, 0.05), Vector3.new(x, 1.15, 0.45), Vector3.new(x, 0.8, 0.85), Vector3.new(x, 0.7, 1.2) })
		crack({ Vector3.new(x, 1.05, 0.05), Vector3.new(x, 0.7, -0.2) })
		local hx = s * 0.765
		crack({ Vector3.new(hx, 2.85, -0.4), Vector3.new(hx, 2.55, -0.7), Vector3.new(hx, 2.62, -1.05), Vector3.new(hx, 2.25, -1.4) })
	end
	crack({ Vector3.new(-0.5, 1.4, -1.765), Vector3.new(-0.15, 1.05, -1.765), Vector3.new(-0.3, 0.75, -1.765), Vector3.new(0.1, 0.56, -1.765) })
	crack({ Vector3.new(-0.15, 1.05, -1.765), Vector3.new(0.35, 1.2, -1.765), Vector3.new(0.62, 1.0, -1.765) })
	crack({ Vector3.new(-0.9, 0.9, 1.715), Vector3.new(-0.4, 0.6, 1.715), Vector3.new(0.2, 0.75, 1.715), Vector3.new(0.8, 0.4, 1.715) })
	crack({ Vector3.new(-0.6, 1.615, 0.3), Vector3.new(-0.1, 1.615, 0.7), Vector3.new(0.2, 1.615, 1.2), Vector3.new(0.75, 1.615, 1.4) })
	-- volcano on the head
	local Y0 = 3.0
	local basalt = { Material = Enum.Material.Basalt }
	for _, z in ipairs({ -1.6, -0.4 }) do add(m, "Crater", Vector3.new(1.5, 0.3, 0.3), Vector3.new(0, Y0 + 0.15, z), ROCK2, basalt) end
	for _, s in ipairs({ -1, 1 }) do add(m, "Crater", Vector3.new(0.3, 0.3, 0.9), Vector3.new(s * 0.6, Y0 + 0.15, -1.0), ROCK2, basalt) end
	for _, z in ipairs({ -1.38, -0.62 }) do add(m, "CraterTop", Vector3.new(1.0, 0.22, 0.24), Vector3.new(0, Y0 + 0.41, z), ROCK, basalt) end
	for _, s in ipairs({ -1, 1 }) do add(m, "CraterTop", Vector3.new(0.24, 0.22, 0.52), Vector3.new(s * 0.38, Y0 + 0.41, -1.0), ROCK, basalt) end
	glow("LavaPool", Vector3.new(0.9, 0.08, 0.9), Vector3.new(0, Y0 + 0.2, -1.0), MAGMA)
	glow("LavaPool", Vector3.new(0.54, 0.08, 0.54), Vector3.new(0, Y0 + 0.46, -1.0), HOT)
	local erupt = glow("Eruption", Vector3.new(0.28, 0.42, 0.28), Vector3.new(0, Y0 + 0.7, -1.0), HOT)
	glow("Eruption", Vector3.new(0.2, 0.3, 0.2), Vector3.new(0, Y0 + 1.0, -1.0), CORE)
	glow("Blob", Vector3.new(0.16, 0.16, 0.16), Vector3.new(0.25, Y0 + 1.05, -0.85), MAGMA)
	glow("Blob", Vector3.new(0.12, 0.12, 0.12), Vector3.new(-0.22, Y0 + 1.25, -1.15), HOT)
	glow("Blob", Vector3.new(0.14, 0.14, 0.14), Vector3.new(-0.3, Y0 + 0.85, -0.8), MAGMA)
	light(erupt, 8, 0.8)
	-- drips
	for _, s in ipairs({ -1, 1 }) do
		glow("Drip", Vector3.new(0.06, 0.5, 0.14), Vector3.new(s * 0.77, 2.75, -1.58), MAGMA)
		glow("DripEnd", Vector3.new(0.08, 0.16, 0.18), Vector3.new(s * 0.775, 2.45, -1.58), HOT)
		glow("Drip", Vector3.new(0.1, 0.24, 0.1), Vector3.new(s * 1.3, 0.48, 0.9), MAGMA)
	end
	-- obsidian shards on the back
	for _, sd in ipairs({
		{ CFrame.new(-0.45, 1.85, 0.55) * CFrame.Angles(0.3, 0.4, -0.3), 0.6, 0.3 },
		{ CFrame.new(0.42, 1.8, 1.0) * CFrame.Angles(-0.25, 0.5, 0.3), 0.48, 0.26 },
		{ CFrame.new(-0.05, 1.75, 1.38) * CFrame.Angles(0.4, 0.2, 0.05), 0.4, 0.22 },
	}) do
		add(m, "Shard", Vector3.new(sd[3], sd[2], sd[3]), sd[1], OBS, { Material = Enum.Material.Glass, Reflectance = 0.2 })
		glow("ShardTip", Vector3.new(sd[3] * 0.6, 0.12, sd[3] * 0.6), sd[1] * CFrame.new(0, sd[2] / 2 + 0.03, 0), MAGMA)
	end
	-- rock legs + lava puddle
	paintLegs(m, ROCK, ROCK2, basalt)
	for _, s in ipairs({ -1, 1 }) do
		bar(m, "LegCrack", Vector3.new(s * 0.42 - 0.06, 0.15, 0.035), Vector3.new(s * 0.42 + 0.05, -0.2, 0.035), 0.05, 0.03, MAGMA, neon(MAGMA))
	end
	glow("Puddle", Vector3.new(1.55, 0.04, 1.35), Vector3.new(0, SOLE + 0.02, -0.08), MAGMA)
	glow("Puddle", Vector3.new(0.95, 0.05, 0.75), Vector3.new(0.1, SOLE + 0.025, -0.15), HOT)
end

OUTFITS.Frost = function(m)
	-- an ice mage: a frost mantle with a snowy fur collar and a snowflake, a jagged crown of ice with a glowing crystal,
	-- icicles, frosty breath, a staff with a glowing snowflake and ice skates
	local ICE, ICE2, DEEP = rgb(195, 238, 255), rgb(140, 210, 250), rgb(55, 125, 215)
	local SNOW, GLOW, BLADE = rgb(250, 252, 255), rgb(150, 235, 255), rgb(215, 225, 238)
	local glass = { Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.15 }
	local metal = { Material = Enum.Material.Metal }
	local function glow(name, size, cf, col) return add(m, name, size, cf, col or GLOW, glowOpts(col or GLOW)) end
	recolorEyes(m, SNOW, rgb(40, 170, 255))
	paintRole(m, "Eye", nil, { Material = Enum.Material.Neon })
	add(m, "Mantle", Vector3.new(2.3, 1.35, 0.12), Vector3.new(0, 0.95, 1.84), DEEP)
	add(m, "MantleShoulders", Vector3.new(2.34, 0.12, 1.5), Vector3.new(0, 1.66, 1.05), DEEP)
	add(m, "MantleHem", Vector3.new(2.34, 0.14, 0.18), Vector3.new(0, 0.32, 1.84), SNOW)
	add(m, "FurCollar", Vector3.new(2.0, 0.34, 2.04), Vector3.new(0, 1.69, -0.75), SNOW)
	for _, a in ipairs({ 0, 60, -60 }) do glow("BackFlake", Vector3.new(0.55, 0.06, 0.03), CFrame.new(0, 0.85, 1.915) * CFrame.Angles(0, 0, math.rad(a))) end
	-- ice crown
	add(m, "CrownBand", Vector3.new(1.58, 0.14, 1.58), Vector3.new(0, 3.06, -1.0), ICE, { Material = Enum.Material.Ice })
	local spikes = { { -0.55, -1.6, 0.42 }, { -0.25, -1.65, 0.6 }, { 0.25, -1.65, 0.55 }, { 0.55, -1.6, 0.4 }, { 0.68, -1.1, 0.5 }, { -0.68, -1.1, 0.55 }, { 0.6, -0.5, 0.42 }, { -0.6, -0.5, 0.38 }, { 0.2, -0.38, 0.45 }, { -0.2, -0.38, 0.5 } }
	for k, sp in ipairs(spikes) do
		local h, ox, oz = sp[3], sp[1], sp[2] + 1.0
		add(m, "IceSpike", Vector3.new(0.2, h, 0.2), CFrame.new(sp[1], 3.08 + h / 2, sp[2]) * CFrame.Angles(oz * 0.35, 0, -ox * 0.35) * CFrame.Angles(0, math.rad(45), 0), k % 2 == 0 and ICE or ICE2, glass)
	end
	local big = glow("CrownCrystal", Vector3.new(0.26, 0.95, 0.26), CFrame.new(0, 3.55, -1.68) * CFrame.Angles(0, math.rad(45), 0))
	light(big, 7, 0.6)
	-- icicles under the beak, the wings and the tail
	local function icicle(p, h) add(m, "Icicle", Vector3.new(0.08, h, 0.08), CFrame.new(p) * CFrame.Angles(0, math.rad(45), 0), ICE, glass) end
	for _, x in ipairs({ -0.3, 0, 0.3 }) do icicle(Vector3.new(x, 1.86, -2.42), 0.2) end
	for _, s in ipairs({ -1, 1 }) do for _, z in ipairs({ -0.2, 0.4, 1.0 }) do icicle(Vector3.new(s * 1.28, 0.47, z), 0.28) end end
	for _, x in ipairs({ -0.3, 0, 0.3 }) do icicle(Vector3.new(x, 1.02, 2.2), 0.28) end
	-- frosty breath
	for k, b in ipairs({ { 0.1, 2.15, -2.75, 0.22 }, { 0.25, 2.25, -3.05, 0.3 }, { 0.45, 2.4, -3.4, 0.38 } }) do
		add(m, "Breath", Vector3.new(b[4], b[4], b[4]), CFrame.new(b[1], b[2], b[3]) * CFrame.Angles(0.3 * k, 0.5 * k, 0), SNOW, { Transparency = 0.3 + k * 0.13, Material = Enum.Material.SmoothPlastic })
	end
	glow("BreathSparkle", Vector3.new(0.09, 0.09, 0.09), CFrame.new(0.32, 2.55, -3.2) * CFrame.Angles(math.rad(45), 0, math.rad(45)))
	-- staff with a glowing snowflake
	add(m, "IceStaff", Vector3.new(0.14, 2.6, 0.14), Vector3.new(1.7, 0.8, -0.6), ICE, { Material = Enum.Material.Ice })
	local fc = CFrame.new(1.7, 2.55, -0.6)
	for _, a in ipairs({ 0, 60, -60 }) do
		local arm = fc * CFrame.Angles(0, 0, math.rad(a))
		glow("StaffFlake", Vector3.new(0.75, 0.08, 0.06), arm)
		for _, s in ipairs({ -1, 1 }) do glow("StaffFlakeTip", Vector3.new(0.05, 0.18, 0.06), arm * CFrame.new(s * 0.26, 0, 0)) end
	end
	local core = glow("StaffCore", Vector3.new(0.2, 0.2, 0.2), fc * CFrame.Angles(math.rad(45), 0, math.rad(45)), SNOW)
	light(core, 6, 0.5)
	-- ice skates (they replace the feet)
	paintRole(m, "Leg", ICE2)
	hideRole(m, "Foot")
	for _, s in ipairs({ -1, 1 }) do
		local x = s * 0.42
		add(m, "Skate", Vector3.new(0.6, 0.34, 0.78), Vector3.new(x, SOLE + 0.29, -0.12), SNOW)
		add(m, "SkateLace", Vector3.new(0.22, 0.24, 0.04), Vector3.new(x, SOLE + 0.32, -0.52), DEEP)
		for _, z in ipairs({ -0.38, 0.12 }) do add(m, "SkatePost", Vector3.new(0.08, 0.08, 0.08), Vector3.new(x, SOLE + 0.09, z), BLADE, metal) end
		add(m, "SkateBlade", Vector3.new(0.06, 0.06, 0.95), Vector3.new(x, SOLE + 0.03, -0.14), BLADE, metal)
		add(m, "SkateTip", Vector3.new(0.06, 0.12, 0.08), Vector3.new(x, SOLE + 0.09, -0.6), BLADE, metal)
	end
end

OUTFITS.Superhero = function(m)
	-- blue suit with red trunks, a gold belt, a diamond emblem with a lightning bolt, a big billowing cape with gold
	-- clasps, red gloves, a domino mask, slick hair with a curl and red boots
	local SUIT, SUIT2 = rgb(30, 75, 205), rgb(18, 45, 140)
	local CAPE, CAPE2, GOLDY = rgb(215, 25, 35), rgb(160, 15, 25), rgb(255, 205, 30)
	shirt(m, SUIT, 0.25, 1.65)
	add(m, "Trunks", Vector3.new(2.3, 0.3, 3.1), Vector3.new(0, 0.37, 0.2), CAPE)
	stripe(m, "Belt", 0.6, 0.14, GOLDY)
	add(m, "Buckle", Vector3.new(0.34, 0.24, 0.06), Vector3.new(0, 0.6, -1.86), GOLDY)
	add(m, "BuckleCore", Vector3.new(0.16, 0.1, 0.04), Vector3.new(0, 0.6, -1.9), CAPE)
	add(m, "EmblemRim", Vector3.new(0.64, 0.64, 0.04), CFrame.new(0, 1.13, -1.8) * CFrame.Angles(0, 0, math.rad(45)), CAPE)
	add(m, "Emblem", Vector3.new(0.52, 0.52, 0.04), CFrame.new(0, 1.13, -1.825) * CFrame.Angles(0, 0, math.rad(45)), GOLDY)
	local Z = -1.855
	bar(m, "Bolt", Vector3.new(0.1, 1.36, Z), Vector3.new(-0.06, 1.14, Z), 0.08, 0.03, CAPE)
	bar(m, "Bolt", Vector3.new(-0.09, 1.14, Z - 0.004), Vector3.new(0.09, 1.14, Z - 0.004), 0.08, 0.03, CAPE)
	bar(m, "Bolt", Vector3.new(0.06, 1.14, Z - 0.008), Vector3.new(-0.1, 0.9, Z - 0.008), 0.08, 0.03, CAPE)
	-- billowing cape
	add(m, "CapeShoulders", Vector3.new(2.36, 0.12, 1.5), Vector3.new(0, 1.67, 1.0), CAPE)
	add(m, "Cape", Vector3.new(1.0, 1.8, 0.12), CFrame.new(0, 0.82, 1.88) * CFrame.Angles(-0.13, 0, 0), CAPE)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Cape", Vector3.new(0.8, 1.8, 0.12), CFrame.new(s * 0.82, 0.82, 1.78) * CFrame.Angles(-0.13, s * -0.38, s * 0.06), CAPE2)
		add(m, "Clasp", Vector3.new(0.24, 0.24, 0.1), Vector3.new(s * 0.95, 1.7, 0.2), GOLDY)
		add(m, "Glove", Vector3.new(0.4, 0.96, 0.6), Vector3.new(s * 1.22, 1.05, -0.25), CAPE)
		add(m, "GloveCuff", Vector3.new(0.46, 1.02, 0.14), Vector3.new(s * 1.22, 1.05, 0.1), CAPE2)
	end
	-- domino mask (deep enough to hide the template eyes; new eyes drawn on it)
	add(m, "Mask", Vector3.new(1.58, 0.46, 1.66), Vector3.new(0, 2.4, -1.04), SUIT2)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "MaskEye", Vector3.new(0.36, 0.22, 0.04), Vector3.new(s * 0.5, 2.42, -1.885), WHITE)
		add(m, "MaskPupil", Vector3.new(0.15, 0.16, 0.03), Vector3.new(s * 0.55, 2.42, -1.915), BLACK)
		add(m, "MaskTip", Vector3.new(0.06, 0.26, 0.34), CFrame.new(s * 0.8, 2.52, -1.5) * CFrame.Angles(0, 0, s * -0.45), SUIT2)
	end
	add(m, "Hair", Vector3.new(1.56, 0.14, 1.56), Vector3.new(0, 3.06, -1.0), BLACK)
	add(m, "HairTuft", Vector3.new(0.7, 0.18, 0.35), Vector3.new(0, 3.12, -1.6), BLACK)
	add(m, "Curl", Vector3.new(0.12, 0.2, 0.08), CFrame.new(0.12, 2.9, -1.82) * CFrame.Angles(0, 0, 0.5), BLACK)
	add(m, "Curl", Vector3.new(0.1, 0.12, 0.08), CFrame.new(0.06, 2.77, -1.83) * CFrame.Angles(0, 0, -0.4), BLACK)
	paintRole(m, "Leg", SUIT)
	boots(m, CAPE, 0.05, { trim = GOLDY })
end

OUTFITS.Knight = function(m)
	-- full plate armour over chainmail, a quartered blue/white tabard, layered pauldrons, gauntlets, a great helm with a
	-- beak-shaped visor and an eye slit, a cascading red plume, a longsword resting on the ground, a heater shield with
	-- a gold cross and armoured legs
	local STEEL, STEEL2, STEELD = rgb(205, 210, 220), rgb(168, 175, 188), rgb(112, 117, 130)
	local BLUE, WHITE2, GOLDK, PLUME = rgb(35, 65, 170), rgb(240, 240, 246), rgb(240, 190, 50), rgb(215, 30, 40)
	local metal = { Material = Enum.Material.Metal }
	local function plate(name, size, cf, col) return add(m, name, size, cf, col or STEEL, metal) end
	shirt(m, STEELD, 0.25, 1.65)
	for _, p in ipairs(m:GetChildren()) do
		if p.Name == "Outfit_Shirt" or p.Name == "Outfit_ShirtFront" then p.Material = Enum.Material.DiamondPlate end
	end
	local TZ = -1.81
	for _, q in ipairs({ { -1, 1, BLUE }, { 1, 1, WHITE2 }, { -1, -1, WHITE2 }, { 1, -1, BLUE } }) do
		add(m, "Tabard", Vector3.new(0.56, 0.5, 0.06), Vector3.new(q[1] * 0.28, 1.0 + q[2] * 0.25, TZ), q[3])
	end
	for _, y in ipairs({ 0.48, 1.52 }) do add(m, "TabardTrim", Vector3.new(1.2, 0.06, 0.07), Vector3.new(0, y, TZ - 0.005), GOLDK) end
	for _, s in ipairs({ -1, 1 }) do add(m, "TabardTrim", Vector3.new(0.06, 1.1, 0.07), Vector3.new(s * 0.57, 1.0, TZ - 0.005), GOLDK) end
	add(m, "TabardBack", Vector3.new(1.1, 0.95, 0.06), Vector3.new(0, 0.7, 1.76), BLUE)
	add(m, "TabardBackCross", Vector3.new(0.12, 0.7, 0.04), Vector3.new(0, 0.7, 1.8), GOLDK)
	add(m, "TabardBackCross", Vector3.new(0.6, 0.12, 0.045), Vector3.new(0, 0.82, 1.8), GOLDK)
	stripe(m, "Belt", 0.6, 0.12, BROWN)
	add(m, "Buckle", Vector3.new(0.24, 0.18, 0.05), Vector3.new(0, 0.6, -1.86), GOLDK)
	stripe(m, "Fauld", 0.43, 0.12, STEEL2, metal)
	stripe(m, "Fauld", 0.3, 0.12, STEEL, metal)
	for _, s in ipairs({ -1, 1 }) do
		plate("Pauldron", Vector3.new(0.62, 0.2, 1.15), CFrame.new(s * 1.2, 1.63, -0.05))
		plate("Pauldron", Vector3.new(0.54, 0.16, 1.05), CFrame.new(s * 1.33, 1.47, -0.05), STEEL2)
		plate("Pauldron", Vector3.new(0.46, 0.14, 0.95), CFrame.new(s * 1.43, 1.33, -0.05))
		add(m, "PauldronRim", Vector3.new(0.64, 0.05, 1.17), Vector3.new(s * 1.2, 1.745, -0.05), GOLDK)
		plate("Gauntlet", Vector3.new(0.4, 0.5, 0.45), CFrame.new(s * 1.22, 0.9, -0.35))
	end
	plate("Gorget", Vector3.new(1.7, 0.25, 1.72), CFrame.new(0, 1.6, -0.95))
	-- great helm with a beak visor
	plate("Helm", Vector3.new(1.66, 1.62, 1.74), CFrame.new(0, 2.27, -1.0))
	plate("Visor", Vector3.new(1.12, 0.58, 0.86), CFrame.new(0, 2.0, -2.17), STEEL2)
	plate("VisorTip", Vector3.new(0.78, 0.4, 0.26), CFrame.new(0, 2.0, -2.7), STEEL2)
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1.95, -2.15, -2.35 }) do add(m, "BreathHole", Vector3.new(0.04, 0.08, 0.08), Vector3.new(s * 0.565, 2.08, z), BLACK) end
	end
	add(m, "EyeSlit", Vector3.new(1.3, 0.12, 0.04), Vector3.new(0, 2.48, -1.89), BLACK)
	for _, s in ipairs({ -1, 1 }) do add(m, "EyeGlint", Vector3.new(0.18, 0.06, 0.03), Vector3.new(s * 0.42, 2.48, -1.915), WHITE) end
	add(m, "HelmBrow", Vector3.new(1.7, 0.1, 0.1), Vector3.new(0, 2.64, -1.89), STEEL2, metal)
	add(m, "HelmCrest", Vector3.new(0.16, 0.08, 1.7), Vector3.new(0, 3.1, -1.0), GOLDK)
	add(m, "HelmBand", Vector3.new(1.7, 0.08, 1.78), Vector3.new(0, 1.52, -1.0), GOLDK)
	add(m, "PlumeHolder", Vector3.new(0.2, 0.16, 0.2), Vector3.new(0, 3.16, -1.15), GOLDK)
	for k, pl in ipairs({ { 3.42, -1.12, 0.0, 0.5 }, { 3.66, -0.75, 0.55, 0.48 }, { 3.7, -0.33, 1.1, 0.44 }, { 3.52, 0.02, 1.65, 0.4 } }) do
		add(m, "Plume", Vector3.new(0.26 - k * 0.015, pl[4], 0.48), CFrame.new(0, pl[1], pl[2]) * CFrame.Angles(pl[3], 0, 0), k % 2 == 0 and rgb(240, 70, 70) or PLUME)
	end
	-- longsword resting point-down on the ground
	local sx, sz = 1.62, -0.75
	plate("Blade", Vector3.new(0.12, 1.85, 0.28), CFrame.new(sx, 0.47, sz))
	add(m, "Fuller", Vector3.new(0.13, 1.5, 0.07), Vector3.new(sx, 0.6, sz), STEELD, metal)
	add(m, "Crossguard", Vector3.new(0.18, 0.13, 0.9), Vector3.new(sx, 1.46, sz), GOLDK)
	add(m, "Grip", Vector3.new(0.14, 0.45, 0.14), Vector3.new(sx, 1.75, sz), BROWN)
	add(m, "Pommel", Vector3.new(0.22, 0.2, 0.22), Vector3.new(sx, 2.06, sz), GOLDK)
	-- heater shield
	local shx = -1.75
	add(m, "Shield", Vector3.new(0.14, 1.0, 1.05), Vector3.new(shx, 1.05, -0.3), BLUE)
	add(m, "ShieldPoint", Vector3.new(0.14, 0.74, 0.74), CFrame.new(shx, 0.56, -0.3) * CFrame.Angles(math.rad(45), 0, 0), BLUE)
	add(m, "ShieldRim", Vector3.new(0.16, 0.08, 1.09), Vector3.new(shx, 1.56, -0.3), GOLDK)
	for _, s in ipairs({ -1, 1 }) do add(m, "ShieldRim", Vector3.new(0.16, 0.92, 0.08), Vector3.new(shx, 1.1, -0.3 + s * 0.545), GOLDK) end
	add(m, "ShieldCross", Vector3.new(0.06, 0.9, 0.16), Vector3.new(shx - 0.08, 0.95, -0.3), GOLDK)
	add(m, "ShieldCross", Vector3.new(0.07, 0.16, 0.7), Vector3.new(shx - 0.085, 1.22, -0.3), GOLDK)
	-- armoured legs
	boots(m, STEEL, 0.12, { mat = Enum.Material.Metal, long = true, trim = STEEL2 })
	for _, s in ipairs({ -1, 1 }) do plate("KneeCop", Vector3.new(0.42, 0.16, 0.44), CFrame.new(s * 0.42, 0.16, 0.18), STEEL2) end
end

OUTFITS.Samurai = function(m)
	-- lacquered red o-yoroi: laced plate rows, hanging kusazuri, big sode on the shoulders, a black kabuto with a
	-- layered neck guard, turned-back flaps, gold horns and a red sun, a fierce menpo over the beak, katana and
	-- wakizashi at the hip, a sashimono banner on the back, shin guards and straw sandals
	local LAC, LAC2, BLK = rgb(180, 25, 35), rgb(135, 15, 25), rgb(28, 26, 30)
	local GOLDS, CORD, CLOTH, STRAW = rgb(232, 182, 60), rgb(240, 225, 190), rgb(238, 235, 225), rgb(215, 185, 120)
	local lac = { Reflectance = 0.06 }
	shirt(m, BLK, 0.25, 1.65)
	for k, y in ipairs({ 0.45, 0.78, 1.11, 1.44 }) do stripe(m, "Plate", y, 0.28, k % 2 == 0 and LAC or LAC2, lac) end
	add(m, "PlateFront", Vector3.new(1.9, 0.3, 0.6), Vector3.new(0, 0.45, -1.5), LAC2, lac)
	for _, x in ipairs({ -0.5, -0.17, 0.17, 0.5 }) do add(m, "Odoshi", Vector3.new(0.04, 1.25, 0.03), Vector3.new(x, 0.95, -1.815), CORD) end
	for _, y in ipairs({ 0.78, 1.11, 1.44 }) do
		for _, s in ipairs({ -1, 1 }) do add(m, "Stud", Vector3.new(0.08, 0.08, 0.03), Vector3.new(s * 0.75, y, -1.815), GOLDS) end
	end
	-- kusazuri (front, back, sides), flaring out at the bottom
	local function panel(cf, w)
		add(m, "Kusazuri", Vector3.new(w, 0.55, 0.1), cf, LAC, lac)
		for _, ly in ipairs({ -0.06, 0.12 }) do add(m, "KusazuriLace", Vector3.new(w + 0.01, 0.04, 0.11), cf * CFrame.new(0, ly, 0), BLK) end
		add(m, "KusazuriTrim", Vector3.new(w + 0.02, 0.05, 0.12), cf * CFrame.new(0, -0.27, 0), GOLDS)
	end
	panel(CFrame.new(0, 0.06, -1.42) * CFrame.Angles(0.15, 0, 0), 1.3)
	panel(CFrame.new(0, 0.06, 1.85) * CFrame.Angles(-0.15, 0, 0), 1.3)
	for _, s in ipairs({ -1, 1 }) do panel(CFrame.new(s * 1.2, 0.06, 0.3) * CFrame.Angles(0, s * math.rad(90), 0) * CFrame.Angles(-0.15, 0, 0), 1.4) end
	-- sode
	for _, s in ipairs({ -1, 1 }) do
		local sc = CFrame.new(s * 1.47, 1.2, 0.2) * CFrame.Angles(0, 0, s * 0.1)
		for k, ly in ipairs({ 0.3, 0.0, -0.3 }) do add(m, "Sode", Vector3.new(0.12, 0.28, 1.2), sc * CFrame.new(0, ly, 0), k % 2 == 0 and LAC2 or LAC, lac) end
		add(m, "SodeCord", Vector3.new(0.13, 0.05, 1.21), sc * CFrame.new(0, 0.45, 0), GOLDS)
	end
	-- kabuto
	add(m, "KabutoRim", Vector3.new(1.68, 0.06, 1.68), Vector3.new(0, 2.98, -1.0), GOLDS)
	add(m, "Kabuto", Vector3.new(1.62, 0.5, 1.62), Vector3.new(0, 3.24, -1.0), BLK, lac)
	add(m, "KabutoTop", Vector3.new(1.2, 0.18, 1.2), Vector3.new(0, 3.58, -1.0), BLK, lac)
	add(m, "Tehen", Vector3.new(0.24, 0.07, 0.24), Vector3.new(0, 3.7, -1.0), GOLDS)
	for k = 1, 3 do
		local e, y = 0.86 + k * 0.1, 2.9 - (k - 1) * 0.2
		local col = k % 2 == 0 and LAC2 or LAC
		add(m, "Shikoro", Vector3.new(2 * e, 0.18, 0.12), Vector3.new(0, y, -1.0 + e), col, lac)
		for _, s in ipairs({ -1, 1 }) do add(m, "Shikoro", Vector3.new(0.12, 0.18, e + 0.5), Vector3.new(s * e, y, -1.0 + (e - 0.5) / 2), col, lac) end
	end
	for _, s in ipairs({ -1, 1 }) do
		local fc = CFrame.new(s * 0.95, 3.12, -1.6) * CFrame.Angles(0, s * 0.6, 0)
		add(m, "Fukigaeshi", Vector3.new(0.1, 0.36, 0.42), fc, LAC, lac)
		add(m, "FukigaeshiEdge", Vector3.new(0.11, 0.38, 0.06), fc * CFrame.new(0, 0, -0.22), GOLDS)
		bar(m, "Kuwagata", Vector3.new(s * 0.14, 3.2, -1.83), Vector3.new(s * 0.55, 4.0, -1.88), 0.12, 0.05, GOLDS)
	end
	add(m, "Maedate", Vector3.new(0.05, 0.4, 0.4), CFrame.new(0, 3.24, -1.84) * CFrame.Angles(0, math.rad(90), 0), GOLDS, { Shape = Enum.PartType.Cylinder })
	add(m, "MaedateSun", Vector3.new(0.05, 0.28, 0.28), CFrame.new(0, 3.24, -1.875) * CFrame.Angles(0, math.rad(90), 0), RED, { Shape = Enum.PartType.Cylinder })
	-- menpo (a fierce lacquered mask over the beak) + brows
	add(m, "Menpo", Vector3.new(1.12, 0.6, 0.86), Vector3.new(0, 1.99, -2.14), LAC, lac)
	add(m, "MenpoCheek", Vector3.new(1.62, 0.5, 0.1), Vector3.new(0, 1.78, -1.8), LAC, lac)
	add(m, "Moustache", Vector3.new(0.8, 0.1, 0.06), Vector3.new(0, 1.9, -2.6), BLK)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "MoustacheEnd", Vector3.new(0.18, 0.08, 0.06), CFrame.new(s * 0.46, 1.84, -2.6) * CFrame.Angles(0, 0, s * 0.5), BLK)
		add(m, "Brow", Vector3.new(0.42, 0.09, 0.06), CFrame.new(s * 0.52, 2.72, -1.84) * CFrame.Angles(0, 0, s * 0.3), BLK)
	end
	add(m, "Teeth", Vector3.new(0.6, 0.06, 0.04), Vector3.new(0, 1.78, -2.585), WHITE)
	add(m, "Throat", Vector3.new(1.3, 0.24, 0.08), Vector3.new(0, 1.42, -1.86), LAC2, lac)
	-- katana + wakizashi at the left hip (frame: guard at the origin, scabbard towards +Z)
	local function sword(K, len, tl)
		add(m, "Saya", Vector3.new(0.12, 0.16, len), K * CFrame.new(0, 0, len / 2), BLK, lac)
		add(m, "Kojiri", Vector3.new(0.13, 0.17, 0.08), K * CFrame.new(0, 0, len + 0.02), GOLDS)
		add(m, "Tsuba", Vector3.new(0.07, 0.34, 0.3), K * CFrame.new(0, 0, -0.03), GOLDS)
		add(m, "Tsuka", Vector3.new(0.11, 0.13, tl), K * CFrame.new(0, 0, -0.06 - tl / 2), BLK)
		for k = 1, 3 do add(m, "TsukaWrap", Vector3.new(0.115, 0.06, 0.06), K * CFrame.new(0, 0, -0.06 - tl * k / 4), CORD) end
		add(m, "Kashira", Vector3.new(0.12, 0.14, 0.05), K * CFrame.new(0, 0, -0.06 - tl - 0.02), GOLDS)
	end
	sword(CFrame.new(-1.46, 0.62, -0.45) * CFrame.Angles(0.22, 0, 0), 1.55, 0.55)
	sword(CFrame.new(-1.36, 0.42, -0.3) * CFrame.Angles(0.3, 0, 0), 1.05, 0.38)
	-- sashimono banner
	add(m, "SashiPole", Vector3.new(0.08, 2.5, 0.08), Vector3.new(0.75, 2.3, 1.55), BLK)
	add(m, "SashiBar", Vector3.new(0.78, 0.06, 0.06), Vector3.new(1.1, 3.5, 1.55), BLK)
	add(m, "Sashimono", Vector3.new(0.72, 1.05, 0.04), Vector3.new(1.1, 2.94, 1.55), CLOTH)
	for _, z in ipairs({ 1.52, 1.58 }) do
		add(m, "SashiSun", Vector3.new(0.04, 0.42, 0.42), CFrame.new(1.1, 2.98, z) * CFrame.Angles(0, math.rad(90), 0), RED, { Shape = Enum.PartType.Cylinder })
	end
	-- shin guards + straw sandals
	paintRole(m, "Foot", STRAW)
	paintRole(m, "Leg", CLOTH)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Suneate", Vector3.new(0.38, 0.38, 0.38), Vector3.new(s * 0.42, -0.12, 0.2), BLK, lac)
		for _, dx in ipairs({ -0.1, 0.1 }) do add(m, "SuneateBar", Vector3.new(0.05, 0.3, 0.03), Vector3.new(s * 0.42 + dx, -0.12, -0.003), GOLDS) end
		add(m, "SandalStrap", Vector3.new(0.58, 0.05, 0.1), Vector3.new(s * 0.42, SOLE + 0.165, -0.25), BLK)
	end
end

------------------------------------------------------------------------------
-- REWORK 2 (2026-12-10): Miner, Wizard, Pirate, Astronaut, Chef, Robot, Cowboy, Farmer, Firefighter, Police, Doctor,
-- Painter, Detective, Clown, Rockstar, Scuba, Viking, Vampire, Alien (their shoes stay in LEGWEAR below)
------------------------------------------------------------------------------
local METAL = { Material = Enum.Material.Metal }

OUTFITS.Miner = function(m)
	-- denim overalls with a bib, straps and a gold nugget in the pocket, a tool belt with a pouch, a hard hat with a
	-- working headlamp, dirt smudges, a pickaxe, a glowing lantern and steel-toe boots
	local DENIM, DENIM2, HELMET, LEATHER = rgb(45, 85, 165), rgb(30, 60, 125), rgb(255, 135, 0), rgb(95, 62, 35)
	local DIRT, IRON = rgb(70, 60, 55), rgb(120, 122, 130)
	shirt(m, DENIM, 0.25, 1.05)
	add(m, "Bib", Vector3.new(1.1, 0.55, 0.08), Vector3.new(0, 1.3, -1.8), DENIM)
	add(m, "BibPocket", Vector3.new(0.5, 0.3, 0.05), Vector3.new(0, 1.22, -1.86), DENIM2)
	add(m, "Nugget", Vector3.new(0.2, 0.16, 0.12), CFrame.new(0.1, 1.4, -1.86) * CFrame.Angles(0.3, 0.4, 0.2), GOLD, { Reflectance = 0.3, Material = Enum.Material.Metal })
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Strap", Vector3.new(0.22, 0.1, 3.08), Vector3.new(s * 0.45, 1.66, 0.2), DENIM)
		add(m, "StrapBack", Vector3.new(0.22, 0.6, 0.06), Vector3.new(s * 0.45, 1.33, 1.76), DENIM)
		add(m, "Button", Vector3.new(0.14, 0.14, 0.05), Vector3.new(s * 0.45, 1.5, -1.865), GOLD)
		add(m, "ToeCap", Vector3.new(0.5, 0.12, 0.18), Vector3.new(s * 0.42, SOLE + 0.17, -0.5), IRON, METAL)
	end
	stripe(m, "Belt", 0.95, 0.14, LEATHER)
	add(m, "Buckle", Vector3.new(0.26, 0.2, 0.05), Vector3.new(0, 0.95, -1.835), IRON)
	add(m, "Pouch", Vector3.new(0.25, 0.35, 0.42), Vector3.new(1.2, 0.72, -0.9), LEATHER)
	add(m, "Smudge", Vector3.new(0.2, 0.1, 0.04), Vector3.new(-0.52, 2.04, -1.77), DIRT)
	add(m, "Smudge", Vector3.new(0.04, 0.16, 0.24), Vector3.new(0.77, 2.0, -1.2), DIRT)
	add(m, "Smudge", Vector3.new(0.3, 0.04, 0.22), Vector3.new(-0.3, 1.665, 0.9), DIRT)
	-- hard hat + headlamp
	add(m, "HelmetBrim", Vector3.new(2.0, 0.15, 2.0), Vector3.new(0, 3.075, -1.0), HELMET)
	add(m, "Helmet", Vector3.new(1.64, 0.55, 1.64), Vector3.new(0, 3.425, -1.0), HELMET)
	add(m, "HelmetTop", Vector3.new(1.2, 0.18, 1.2), Vector3.new(0, 3.79, -1.0), HELMET)
	add(m, "HelmetRidge", Vector3.new(0.24, 0.1, 1.66), Vector3.new(0, 3.75, -1.0), rgb(225, 110, 0))
	add(m, "LampHousing", Vector3.new(0.5, 0.42, 0.28), Vector3.new(0, 3.42, -1.95), rgb(70, 70, 75))
	local lens = add(m, "Lamp", Vector3.new(0.36, 0.28, 0.06), Vector3.new(0, 3.42, -2.11), rgb(255, 250, 200), neon(rgb(255, 250, 200)))
	local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 8; sl.Angle = 45; sl.Brightness = 0.6; sl.Parent = lens
	-- pickaxe
	bar(m, "PickHandle", Vector3.new(1.62, -0.35, -0.3), Vector3.new(1.62, 2.0, -0.75), 0.15, 0.15, BROWN)
	add(m, "PickHead", Vector3.new(0.16, 0.18, 0.62), CFrame.new(1.62, 2.0, -1.03) * CFrame.Angles(-0.32, 0, 0), IRON, METAL)
	add(m, "PickHead", Vector3.new(0.16, 0.18, 0.62), CFrame.new(1.62, 2.0, -0.47) * CFrame.Angles(0.32, 0, 0), IRON, METAL)
	-- lantern on the left
	local lc = CFrame.new(-1.52, 0.42, -0.6)
	for _, o in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do add(m, "LanternPost", Vector3.new(0.05, 0.36, 0.05), lc * CFrame.new(o[1] * 0.13, 0, o[2] * 0.13), BLACK) end
	for _, y in ipairs({ -0.2, 0.2 }) do add(m, "LanternCap", Vector3.new(0.34, 0.06, 0.34), lc * CFrame.new(0, y, 0), BLACK) end
	add(m, "LanternRing", Vector3.new(0.04, 0.16, 0.16), lc * CFrame.new(0, 0.3, 0), BLACK)
	local core = add(m, "LanternFlame", Vector3.new(0.2, 0.26, 0.2), lc, rgb(255, 210, 90), neon(rgb(255, 210, 90)))
	light(core, 6, 0.6)
end

OUTFITS.Wizard = function(m)
	-- a starry robe down to the ankles, a tall bent hat with a buckle, stars and a moon, a long layered beard with bushy
	-- brows, a gnarled staff with a glowing orb and a floating spell book with sparkles
	local PURPLE, DARK, BEARD, WOOD, ORB = rgb(95, 50, 175), rgb(62, 30, 125), rgb(245, 245, 250), rgb(105, 70, 40), rgb(90, 220, 255)
	shirt(m, PURPLE, 0.25, 1.65)
	add(m, "Robe", Vector3.new(2.34, 0.42, 3.14), Vector3.new(0, 0.12, 0.2), PURPLE)
	add(m, "RobeHem", Vector3.new(2.38, 0.1, 3.18), Vector3.new(0, -0.07, 0.2), GOLD)
	add(m, "Collar", Vector3.new(1.75, 0.24, 1.75), Vector3.new(0, 1.62, -0.95), DARK)
	local function star(name, p, axis, size)
		local rot = axis == "x" and CFrame.Angles(math.rad(45), 0, 0) or CFrame.Angles(0, 0, math.rad(45))
		local sz = axis == "x" and Vector3.new(0.03, size, size) or Vector3.new(size, size, 0.03)
		add(m, name, sz, CFrame.new(p) * rot, GOLD)
	end
	for _, sd in ipairs({ { 1.185, 0.15, -0.8, "x" }, { -1.185, 0.1, 0.5, "x" }, { 1.185, 0.05, 1.2, "x" }, { -0.65, 0.1, -1.385, "z" }, { 0.55, 0.0, -1.385, "z" }, { 0.5, 0.9, 1.745, "z" }, { -0.6, 0.6, 1.745, "z" } }) do
		star("RobeStar", Vector3.new(sd[1], sd[2], sd[3]), sd[4], 0.16)
	end
	-- beard + brows
	for k, b in ipairs({ { 1.2, 0.4, 1.62, 0.3 }, { 1.0, 0.4, 1.25, 0.26 }, { 0.7, 0.35, 0.9, 0.22 }, { 0.36, 0.25, 0.62, 0.18 } }) do
		add(m, "Beard", Vector3.new(b[1], b[2], b[4]), Vector3.new(0, b[3], -1.95), k % 2 == 0 and rgb(232, 234, 240) or BEARD)
	end
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Moustache", Vector3.new(0.4, 0.12, 0.14), CFrame.new(s * 0.3, 1.8, -2.32) * CFrame.Angles(0, 0, s * -0.3), BEARD)
		add(m, "Brow", Vector3.new(0.38, 0.12, 0.1), CFrame.new(s * 0.52, 2.74, -1.83) * CFrame.Angles(0, 0, s * -0.2), BEARD)
	end
	-- hat
	add(m, "HatBrim", Vector3.new(2.2, 0.12, 2.2), Vector3.new(0, 3.06, -1.0), DARK)
	add(m, "Hat", Vector3.new(1.4, 0.5, 1.4), Vector3.new(0, 3.37, -1.0), PURPLE)
	add(m, "HatBand", Vector3.new(1.44, 0.14, 1.44), Vector3.new(0, 3.2, -1.0), GOLD)
	add(m, "HatBuckle", Vector3.new(0.3, 0.22, 0.05), Vector3.new(0, 3.2, -1.745), DARK)
	add(m, "Hat", Vector3.new(1.1, 0.5, 1.1), Vector3.new(0, 3.86, -0.95), PURPLE)
	add(m, "Hat", Vector3.new(0.8, 0.45, 0.8), Vector3.new(0, 4.32, -0.85), PURPLE)
	add(m, "Hat", Vector3.new(0.55, 0.4, 0.55), Vector3.new(0, 4.7, -0.68), PURPLE)
	add(m, "HatTip", Vector3.new(0.38, 0.3, 0.38), CFrame.new(0, 4.96, -0.42) * CFrame.Angles(0.6, 0, 0), PURPLE)
	add(m, "HatTipStar", Vector3.new(0.18, 0.18, 0.18), CFrame.new(0, 5.05, -0.2) * CFrame.Angles(math.rad(45), 0, math.rad(45)), GOLD, neon(GOLD))
	star("HatStar", Vector3.new(0.2, 3.9, -1.515), "z", 0.15)
	star("HatStar", Vector3.new(-0.32, 3.45, -1.715), "z", 0.13)
	add(m, "HatMoon", Vector3.new(0.1, 0.1, 0.03), Vector3.new(0.38, 3.42, -1.715), GOLD)
	add(m, "HatMoon", Vector3.new(0.1, 0.1, 0.03), Vector3.new(0.45, 3.5, -1.715), GOLD)
	add(m, "HatMoon", Vector3.new(0.1, 0.1, 0.03), Vector3.new(0.4, 3.58, -1.715), GOLD)
	-- gnarled staff + orb
	bar(m, "Staff", Vector3.new(1.7, -0.45, -0.7), Vector3.new(1.62, 1.2, -0.8), 0.16, 0.16, WOOD)
	bar(m, "Staff", Vector3.new(1.62, 1.2, -0.8), Vector3.new(1.72, 2.6, -0.7), 0.15, 0.15, WOOD)
	add(m, "StaffKnot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(1.62, 1.2, -0.8) * CFrame.Angles(0.4, 0.4, 0), WOOD)
	for _, o in ipairs({ { -0.16, 0 }, { 0.16, 0 }, { 0, -0.16 }, { 0, 0.16 } }) do
		bar(m, "StaffClaw", Vector3.new(1.72, 2.6, -0.7), Vector3.new(1.72 + o[1], 2.98, -0.7 + o[2]), 0.06, 0.06, WOOD)
	end
	local orb = ball(m, "Orb", 0.38, Vector3.new(1.72, 2.85, -0.7), ORB, { Material = Enum.Material.Neon })
	light(orb, 6, 0.6)
	-- floating spell book
	local bk = CFrame.new(-1.68, 1.6, -0.7) * CFrame.Angles(0.3, 0.4, 0.15)
	add(m, "Book", Vector3.new(0.44, 0.08, 0.56), bk, rgb(140, 30, 40))
	add(m, "BookPages", Vector3.new(0.4, 0.07, 0.52), bk * CFrame.new(0, 0.07, 0), rgb(250, 240, 215))
	add(m, "BookRune", Vector3.new(0.14, 0.02, 0.14), bk * CFrame.new(0.08, 0.115, -0.1) * CFrame.Angles(0, math.rad(45), 0), ORB, neon(ORB))
	for _, sp in ipairs({ { -1.45, 1.95, -0.95 }, { -1.9, 1.85, -0.45 }, { -1.6, 2.15, -0.5 } }) do
		add(m, "Sparkle", Vector3.new(0.08, 0.08, 0.08), CFrame.new(sp[1], sp[2], sp[3]) * CFrame.Angles(math.rad(45), 0, math.rad(45)), ORB, neon(ORB))
	end
end

OUTFITS.Pirate = function(m)
	-- a captain: open red coat with gold trim, cuffs and buttons over a ruffled shirt, coat tails, a black belt, a
	-- tricorn with a skull and a feather, an eye patch, a hook, a parrot on the shoulder and a cutlass
	local COAT, COAT2, SHIRTC, IRON = rgb(165, 28, 35), rgb(120, 15, 22), rgb(245, 240, 225), rgb(200, 205, 215)
	shirt(m, COAT, 0.25, 1.65)
	add(m, "ShirtPanel", Vector3.new(0.7, 0.95, 0.05), Vector3.new(0, 1.07, -1.805), SHIRTC)
	for k, y in ipairs({ 1.42, 1.25, 1.08 }) do add(m, "Ruffle", Vector3.new(0.5 - k * 0.06, 0.14, 0.1), Vector3.new(0, y, -1.85), SHIRTC) end
	for _, s in ipairs({ -1, 1 }) do
		add(m, "CoatTrim", Vector3.new(0.08, 1.0, 0.06), Vector3.new(s * 0.39, 1.05, -1.81), GOLD)
		for _, y in ipairs({ 1.35, 1.05 }) do add(m, "Button", Vector3.new(0.12, 0.12, 0.05), Vector3.new(s * 0.62, y, -1.805), GOLD) end
		add(m, "Cuff", Vector3.new(0.4, 0.95, 0.3), Vector3.new(s * 1.22, 1.05, -0.4), COAT2)
		add(m, "CuffTrim", Vector3.new(0.42, 0.97, 0.06), Vector3.new(s * 1.22, 1.05, -0.24), GOLD)
		add(m, "CoatTailSide", Vector3.new(0.08, 0.45, 2.6), Vector3.new(s * 1.16, 0.05, 0.4), COAT)
	end
	add(m, "CoatTailBack", Vector3.new(2.3, 0.45, 0.08), Vector3.new(0, 0.05, 1.74), COAT)
	add(m, "CoatHem", Vector3.new(2.34, 0.06, 0.1), Vector3.new(0, -0.15, 1.74), GOLD)
	stripe(m, "Belt", 0.62, 0.2, BLACK)
	add(m, "Buckle", Vector3.new(0.4, 0.3, 0.06), Vector3.new(0, 0.62, -1.86), GOLD)
	-- tricorn
	add(m, "HatBase", Vector3.new(1.9, 0.3, 1.5), Vector3.new(0, 3.15, -1.0), BLACK)
	add(m, "HatCrown", Vector3.new(1.4, 0.55, 1.1), Vector3.new(0, 3.575, -1.0), BLACK)
	add(m, "HatBrimUp", Vector3.new(1.94, 0.35, 0.15), Vector3.new(0, 3.45, -1.8), BLACK)
	add(m, "HatTrim", Vector3.new(1.96, 0.06, 0.17), Vector3.new(0, 3.63, -1.8), GOLD)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "HatBrimSide", Vector3.new(0.15, 0.35, 1.3), CFrame.new(s * 0.95, 3.42, -0.85) * CFrame.Angles(0, s * 0.35, 0), BLACK)
	end
	add(m, "Skull", Vector3.new(0.3, 0.26, 0.05), Vector3.new(0, 3.47, -1.9), WHITE)
	for _, s in ipairs({ -1, 1 }) do add(m, "Crossbone", Vector3.new(0.46, 0.06, 0.04), CFrame.new(0, 3.42, -1.885) * CFrame.Angles(0, 0, s * 0.6), WHITE) end
	add(m, "Feather", Vector3.new(0.12, 0.7, 0.24), CFrame.new(0.85, 3.85, -0.6) * CFrame.Angles(0, 0, -0.5), rgb(250, 250, 250))
	add(m, "FeatherTip", Vector3.new(0.1, 0.25, 0.2), CFrame.new(1.05, 4.15, -0.6) * CFrame.Angles(0, 0, -0.7), RED)
	-- eye patch, hook
	add(m, "EyePatch", Vector3.new(0.46, 0.46, 0.08), Vector3.new(0.52, 2.4, -1.9), BLACK)
	add(m, "PatchStrap", Vector3.new(1.56, 0.08, 1.56), CFrame.new(0, 2.6, -1.0) * CFrame.Angles(0, 0, -0.2), BLACK)
	add(m, "HookCup", Vector3.new(0.36, 0.36, 0.16), Vector3.new(-1.22, 0.95, -0.62), IRON, METAL)
	add(m, "Hook", Vector3.new(0.08, 0.08, 0.3), Vector3.new(-1.22, 0.95, -0.85), IRON, METAL)
	add(m, "Hook", Vector3.new(0.08, 0.3, 0.08), Vector3.new(-1.22, 0.84, -1.0), IRON, METAL)
	add(m, "Hook", Vector3.new(0.08, 0.08, 0.16), Vector3.new(-1.22, 0.71, -0.94), IRON, METAL)
	-- parrot on the right shoulder
	local PG, PB, PR = rgb(40, 180, 70), rgb(40, 110, 230), rgb(220, 40, 40)
	add(m, "ParrotBody", Vector3.new(0.3, 0.42, 0.3), Vector3.new(0.85, 1.81, 0.3), PG)
	add(m, "ParrotHead", Vector3.new(0.28, 0.26, 0.28), Vector3.new(0.85, 2.15, 0.22), PG)
	add(m, "ParrotBeak", Vector3.new(0.12, 0.12, 0.14), Vector3.new(0.85, 2.11, 0.02), rgb(255, 205, 40))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "ParrotEye", Vector3.new(0.02, 0.06, 0.06), Vector3.new(0.85 + s * 0.145, 2.19, 0.14), BLACK)
		add(m, "ParrotWing", Vector3.new(0.06, 0.3, 0.26), Vector3.new(0.85 + s * 0.17, 1.82, 0.32), PB)
	end
	add(m, "ParrotTail", Vector3.new(0.14, 0.32, 0.1), CFrame.new(0.85, 1.6, 0.5) * CFrame.Angles(0.5, 0, 0), PR)
	-- cutlass
	add(m, "Cutlass", Vector3.new(0.1, 0.18, 1.5), CFrame.new(1.6, 0.9, -0.4) * CFrame.Angles(0.08, 0, 0), IRON, METAL)
	add(m, "CutlassGuard", Vector3.new(0.15, 0.4, 0.15), Vector3.new(1.6, 0.86, 0.42), GOLD)
	add(m, "CutlassGrip", Vector3.new(0.12, 0.15, 0.4), Vector3.new(1.6, 0.86, 0.69), BROWN)
end

OUTFITS.Astronaut = function(m)
	-- a proper space suit: sleeves with orange stripes, gloves, a mission patch, a chest control unit with lights and a
	-- screen, a hose to the life-support pack (with tanks, lights and an antenna) and a bubble helmet with a gold visor
	local SUIT, PANEL, DARKG, ORANGE, BLUE = rgb(242, 242, 246), rgb(205, 208, 216), rgb(110, 112, 122), rgb(255, 120, 30), rgb(40, 90, 200)
	shirt(m, SUIT, 0.25, 1.65)
	stripe(m, "SuitBand", 0.5, 0.1, PANEL)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Sleeve", Vector3.new(0.38, 0.96, 1.86), Vector3.new(s * 1.22, 1.05, 0.4), SUIT)
		add(m, "SleeveStripe", Vector3.new(0.39, 0.1, 1.87), Vector3.new(s * 1.22, 1.25, 0.4), ORANGE)
		add(m, "Glove", Vector3.new(0.42, 0.98, 0.34), Vector3.new(s * 1.22, 1.05, -0.45), PANEL)
	end
	add(m, "Patch", Vector3.new(0.04, 0.3, 0.45), Vector3.new(-1.43, 1.15, 0.5), BLUE)
	add(m, "PatchStripe", Vector3.new(0.045, 0.08, 0.45), Vector3.new(-1.435, 1.1, 0.5), WHITE)
	add(m, "PatchStar", Vector3.new(0.045, 0.08, 0.08), Vector3.new(-1.435, 1.22, 0.38), WHITE)
	add(m, "ControlBox", Vector3.new(0.9, 0.55, 0.18), Vector3.new(0, 1.05, -1.87), PANEL)
	for k, c in ipairs({ RED, rgb(60, 255, 90), rgb(255, 200, 40) }) do
		add(m, "ControlLight", Vector3.new(0.12, 0.12, 0.04), Vector3.new(-0.3 + (k - 1) * 0.2, 1.17, -1.98), c, neon(c))
	end
	add(m, "ControlDial", Vector3.new(0.2, 0.2, 0.04), Vector3.new(0.3, 0.97, -1.98), DARKG)
	add(m, "ControlScreen", Vector3.new(0.4, 0.12, 0.04), Vector3.new(-0.1, 0.92, -1.98), rgb(60, 230, 255), neon(rgb(60, 230, 255)))
	bar(m, "Hose", Vector3.new(0.45, 1.1, -1.95), Vector3.new(0.9, 1.6, -1.45), 0.1, 0.1, DARKG)
	bar(m, "Hose", Vector3.new(0.9, 1.6, -1.45), Vector3.new(0.9, 1.72, 0.5), 0.1, 0.1, DARKG)
	-- life support pack
	add(m, "Backpack", Vector3.new(1.5, 1.0, 0.7), Vector3.new(0, 2.1, 0.75), PANEL)
	for _, s in ipairs({ -1, 1 }) do add(m, "Tank", Vector3.new(0.36, 0.9, 0.36), Vector3.new(s * 0.45, 2.1, 1.28), SUIT) end
	add(m, "PackLight", Vector3.new(0.14, 0.14, 0.04), Vector3.new(0, 2.35, 1.12), rgb(60, 255, 90), neon(rgb(60, 255, 90)))
	add(m, "PackLight", Vector3.new(0.14, 0.14, 0.04), Vector3.new(0, 2.1, 1.12), RED, neon(RED))
	add(m, "Antenna", Vector3.new(0.06, 0.6, 0.06), Vector3.new(0.6, 2.9, 0.75), DARKG)
	add(m, "AntennaTip", Vector3.new(0.14, 0.14, 0.14), Vector3.new(0.6, 3.22, 0.75), RED, neon(rgb(255, 60, 60)))
	-- helmet
	add(m, "HelmetRing", Vector3.new(1.9, 0.22, 1.9), Vector3.new(0, 1.6, -1.0), PANEL)
	add(m, "Helmet", Vector3.new(2.0, 1.75, 2.7), Vector3.new(0, 2.45, -1.3), rgb(170, 220, 255), { Transparency = 0.6, Reflectance = 0.2 })
	add(m, "Visor", Vector3.new(1.6, 0.06, 0.75), CFrame.new(0, 3.22, -1.95) * CFrame.Angles(-0.55, 0, 0), GOLD, { Reflectance = 0.35, Transparency = 0.1 })
end

OUTFITS.Chef = function(m)
	-- a tall pleated toque, a double-breasted jacket, a red neckerchief, an apron with a pocket, a curled moustache,
	-- a frying pan with a fried egg, a wooden spoon and checked trousers
	local JACKET, BTN, APRON2, CHECK = rgb(248, 248, 250), rgb(30, 30, 36), rgb(225, 228, 235), rgb(255, 255, 255)
	shirt(m, JACKET, 0.25, 1.65)
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs({ 1.4, 1.2, 1.0 }) do add(m, "Button", Vector3.new(0.12, 0.12, 0.05), Vector3.new(s * 0.32, y, -1.805), BTN) end
	end
	add(m, "JacketFold", Vector3.new(0.06, 0.95, 0.05), Vector3.new(0.12, 1.07, -1.805), APRON2)
	add(m, "Apron", Vector3.new(1.75, 0.6, 0.08), Vector3.new(0, 0.6, -1.82), WHITE)
	add(m, "ApronPocket", Vector3.new(0.5, 0.25, 0.05), Vector3.new(0.35, 0.55, -1.875), APRON2)
	add(m, "ApronString", Vector3.new(2.3, 0.1, 3.1), Vector3.new(0, 0.88, 0.2), WHITE)
	add(m, "HatBand", Vector3.new(1.6, 0.4, 1.6), Vector3.new(0, 3.2, -1.0), WHITE)
	add(m, "HatPuff", Vector3.new(1.95, 0.85, 1.95), Vector3.new(0, 3.82, -1.0), WHITE)
	add(m, "HatTop", Vector3.new(1.5, 0.35, 1.5), Vector3.new(0, 4.4, -1.0), WHITE)
	for _, x in ipairs({ -0.6, -0.2, 0.2, 0.6 }) do
		add(m, "HatPleat", Vector3.new(0.05, 0.36, 0.04), Vector3.new(x, 3.2, -1.82), APRON2)
		add(m, "HatPleat", Vector3.new(0.05, 0.8, 0.04), Vector3.new(x * 1.2, 3.82, -1.99), APRON2)
	end
	add(m, "Neckerchief", Vector3.new(1.62, 0.25, 1.62), Vector3.new(0, 1.62, -1.0), RED)
	add(m, "NeckerchiefKnot", Vector3.new(0.3, 0.28, 0.12), Vector3.new(0, 1.5, -1.87), RED)
	add(m, "Moustache", Vector3.new(0.9, 0.15, 0.1), Vector3.new(0, 1.68, -2.08), BTN)
	for _, s in ipairs({ -1, 1 }) do add(m, "MoustacheCurl", Vector3.new(0.12, 0.2, 0.1), Vector3.new(s * 0.5, 1.77, -2.08), BTN) end
	-- frying pan with an egg
	add(m, "Pan", Vector3.new(0.1, 0.9, 0.9), CFrame.new(1.55, 1.25, -1.15) * CFrame.Angles(0, 0, math.rad(90)), BTN, { Shape = Enum.PartType.Cylinder })
	bar(m, "PanHandle", Vector3.new(1.45, 1.25, -0.72), Vector3.new(1.25, 1.15, -0.45), 0.1, 0.1, BROWN)
	add(m, "EggWhite", Vector3.new(0.04, 0.5, 0.5), CFrame.new(1.55, 1.32, -1.15) * CFrame.Angles(0, 0, math.rad(90)), WHITE, { Shape = Enum.PartType.Cylinder })
	add(m, "EggYolk", Vector3.new(0.2, 0.08, 0.2), Vector3.new(1.58, 1.37, -1.12), rgb(255, 185, 30))
	-- wooden spoon
	bar(m, "Spoon", Vector3.new(-1.5, 0.7, -0.6), Vector3.new(-1.5, 1.85, -0.75), 0.08, 0.08, rgb(200, 150, 90))
	add(m, "SpoonBowl", Vector3.new(0.12, 0.3, 0.22), Vector3.new(-1.5, 1.98, -0.77), rgb(200, 150, 90))
	-- checked trousers
	for _, s in ipairs({ -1, 1 }) do
		for _, c in ipairs({ { -0.07, -0.2 }, { 0.07, -0.05 }, { -0.07, 0.1 } }) do add(m, "Check", Vector3.new(0.1, 0.1, 0.03), Vector3.new(s * 0.42 + c[1], c[2], 0.035), CHECK) end
	end
end

OUTFITS.Robot = function(m)
	-- a wind-up toy robot: metal body, a visor with glowing eyes, ear discs, an antenna, a chest screen with a heart and
	-- level bars, side vents, claw hands, shoulder plates, rivets and a wind-up key on the back
	local DARK, MID = rgb(60, 62, 70), rgb(120, 125, 135)
	local CYAN, GREEN, AMBER, REDL = rgb(60, 230, 255), rgb(60, 255, 90), rgb(255, 200, 40), rgb(255, 60, 60)
	for _, r in ipairs({ "Primary", "Secondary", "Head" }) do paintRole(m, r, nil, METAL) end
	paintRole(m, "Beak", rgb(255, 150, 40), METAL)
	add(m, "Visor", Vector3.new(1.56, 0.56, 1.7), Vector3.new(0, 2.4, -1.02), DARK)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "EyeLight", Vector3.new(0.42, 0.18, 0.04), Vector3.new(s * 0.4, 2.4, -1.89), CYAN, neon(CYAN))
		add(m, "Ear", Vector3.new(0.12, 0.5, 0.5), CFrame.new(s * 0.81, 2.3, -0.9), MID, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
		add(m, "EarCore", Vector3.new(0.13, 0.28, 0.28), CFrame.new(s * 0.82, 2.3, -0.9), DARK, { Shape = Enum.PartType.Cylinder })
		add(m, "ShoulderPlate", Vector3.new(0.45, 0.3, 1.0), Vector3.new(s * 1.356, 1.6, 0.1), DARK, METAL)
		for _, y in ipairs({ 1.15, 0.85 }) do add(m, "Claw", Vector3.new(0.1, 0.12, 0.3), Vector3.new(s * 1.22, y, -0.68), MID, METAL) end
		add(m, "Palm", Vector3.new(0.34, 0.5, 0.15), Vector3.new(s * 1.22, 1.0, -0.55), DARK, METAL)
		for _, y in ipairs({ 0.3, 0.42 }) do add(m, "Vent", Vector3.new(0.04, 0.05, 0.6), Vector3.new(s * 1.115, y, 0.3), DARK) end
		add(m, "HeadRivet", Vector3.new(0.08, 0.08, 0.03), Vector3.new(s * 0.6, 2.85, -1.765), MID)
	end
	add(m, "Antenna", Vector3.new(0.1, 0.6, 0.1), Vector3.new(0, 3.3, -1.0), MID, METAL)
	local tip = ball(m, "AntennaBall", 0.26, Vector3.new(0, 3.7, -1.0), REDL, { Material = Enum.Material.Neon })
	light(tip, 4, 0.5)
	-- chest screen: a pixel heart + level bars
	add(m, "ScreenFrame", Vector3.new(1.2, 0.8, 0.06), Vector3.new(0, 1.02, -1.78), DARK)
	add(m, "Screen", Vector3.new(1.04, 0.64, 0.03), Vector3.new(0, 1.02, -1.825), rgb(15, 25, 50))
	local hx, hy, Z = -0.22, 1.04, -1.85
	add(m, "Heart", Vector3.new(0.14, 0.07, 0.03), Vector3.new(hx - 0.105, hy + 0.14, Z), REDL, neon(REDL))
	add(m, "Heart", Vector3.new(0.14, 0.07, 0.03), Vector3.new(hx + 0.105, hy + 0.14, Z), REDL, neon(REDL))
	for k, w in ipairs({ 0.49, 0.35, 0.21, 0.07 }) do add(m, "Heart", Vector3.new(w, 0.07, 0.03), Vector3.new(hx, hy + 0.14 - k * 0.07, Z), REDL, neon(REDL)) end
	for k, h in ipairs({ 0.2, 0.34, 0.44 }) do
		local c = (k == 3) and AMBER or GREEN
		add(m, "LevelBar", Vector3.new(0.08, h, 0.03), Vector3.new(0.18 + k * 0.1, 0.8 + h / 2, Z), c, neon(c))
	end
	for _, x in ipairs({ -0.6, 0, 0.6 }) do add(m, "Rivet", Vector3.new(0.12, 0.12, 0.06), Vector3.new(x, 0.5, 1.73), DARK) end
	-- wind-up key
	add(m, "KeyShaft", Vector3.new(0.14, 0.14, 0.42), Vector3.new(0, 0.85, 1.9), GOLD, METAL)
	add(m, "KeyBow", Vector3.new(0.78, 0.3, 0.08), Vector3.new(0, 0.85, 2.12), GOLD, METAL)
	for _, s in ipairs({ -1, 1 }) do add(m, "KeyHole", Vector3.new(0.18, 0.12, 0.09), Vector3.new(s * 0.22, 0.85, 2.12), DARK) end
end

OUTFITS.Cowboy = function(m)
	-- a pinched stetson with a concho, a dotted bandana, a plaid shirt under a leather vest with fringe and a sheriff
	-- star, a big buckle, a coiled lasso and a straw in the beak
	local HAT, HAT2, SHIRTC, PLAID, VEST, LEATHER = rgb(125, 80, 42), rgb(95, 58, 30), rgb(90, 140, 205), rgb(150, 185, 230), rgb(120, 72, 38), rgb(60, 38, 22)
	shirt(m, SHIRTC, 0.25, 1.65)
	for _, x in ipairs({ -0.75, -0.25, 0.25, 0.75 }) do
		add(m, "Plaid", Vector3.new(0.07, 1.4, 3.08), Vector3.new(x, 0.95, 0.2), PLAID)
		if math.abs(x) < 0.9 then add(m, "PlaidFront", Vector3.new(0.07, 1.0, 0.58), Vector3.new(x, 1.05, -1.5), PLAID) end
	end
	for _, y in ipairs({ 0.85, 1.25 }) do stripe(m, "PlaidH", y, 0.06, PLAID) end
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Vest", Vector3.new(0.55, 1.05, 0.06), Vector3.new(s * 0.62, 1.03, -1.83), VEST)
		for _, dx in ipairs({ -0.2, -0.07, 0.07, 0.2 }) do add(m, "Fringe", Vector3.new(0.06, 0.16, 0.04), Vector3.new(s * 0.62 + dx, 0.44, -1.84), rgb(175, 120, 70)) end
	end
	add(m, "VestBack", Vector3.new(2.0, 1.1, 0.06), Vector3.new(0, 1.0, 1.77), VEST)
	add(m, "Star", Vector3.new(0.24, 0.24, 0.04), Vector3.new(0.62, 1.25, -1.88), GOLD)
	add(m, "Star", Vector3.new(0.24, 0.24, 0.04), CFrame.new(0.62, 1.25, -1.885) * CFrame.Angles(0, 0, math.rad(45)), GOLD)
	stripe(m, "Belt", 0.62, 0.16, LEATHER)
	add(m, "Buckle", Vector3.new(0.42, 0.3, 0.06), Vector3.new(0, 0.62, -1.86), GOLD)
	add(m, "BuckleMark", Vector3.new(0.2, 0.12, 0.04), Vector3.new(0, 0.62, -1.9), HAT2)
	-- bandana
	add(m, "Bandana", Vector3.new(1.62, 0.3, 1.62), Vector3.new(0, 1.62, -1.0), RED)
	add(m, "BandanaFront", Vector3.new(0.9, 0.35, 0.1), Vector3.new(0, 1.4, -1.89), RED)
	add(m, "BandanaPoint", Vector3.new(0.42, 0.22, 0.1), Vector3.new(0, 1.16, -1.89), RED)
	for _, d in ipairs({ { -0.25, 1.45 }, { 0.2, 1.36 }, { 0, 1.18 } }) do add(m, "BandanaDot", Vector3.new(0.07, 0.07, 0.03), Vector3.new(d[1], d[2], -1.955), WHITE) end
	-- stetson
	add(m, "HatBrim", Vector3.new(2.5, 0.12, 2.3), Vector3.new(0, 3.06, -1.0), HAT)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "BrimCurl", Vector3.new(0.25, 0.3, 2.2), Vector3.new(s * 1.22, 3.18, -1.0), HAT)
		add(m, "CrownRidge", Vector3.new(0.45, 0.14, 1.3), Vector3.new(s * 0.38, 3.8, -1.0), HAT)
	end
	add(m, "HatCrown", Vector3.new(1.3, 0.62, 1.3), Vector3.new(0, 3.43, -1.0), HAT)
	add(m, "HatBand", Vector3.new(1.34, 0.15, 1.34), Vector3.new(0, 3.2, -1.0), LEATHER)
	add(m, "Concho", Vector3.new(0.18, 0.18, 0.05), Vector3.new(0.4, 3.2, -1.69), SILVER, METAL)
	add(m, "Straw", Vector3.new(0.04, 0.04, 0.7), CFrame.new(0.35, 1.9, -2.5) * CFrame.Angles(0, 0.4, 0.1), rgb(232, 200, 110))
	for k = 0, 5 do
		local a = k * math.pi / 3
		add(m, "Lasso", Vector3.new(0.15, 0.15, 0.45), CFrame.new(1.65, 0.9 + math.cos(a) * 0.4, 0.2 + math.sin(a) * 0.4) * CFrame.Angles(a, 0, 0), rgb(200, 160, 90))
	end
end

OUTFITS.Farmer = function(m)
	-- a plaid shirt under denim overalls (bib, straps, buttons, a patch and a carrot in the pocket), a straw hat with a
	-- red band, a wheat stalk and a baby chick on the brim, a straw in the beak and a pitchfork
	local DENIM, DENIM2, PLAID, PLAID2, STRAW = rgb(60, 100, 170), rgb(45, 78, 140), rgb(200, 45, 45), rgb(150, 25, 25), rgb(232, 200, 110)
	shirt(m, PLAID, 0.25, 1.65)
	for _, y in ipairs({ 1.2, 1.5 }) do stripe(m, "PlaidH", y, 0.06, PLAID2) end
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Sleeve", Vector3.new(0.36, 0.92, 1.86), Vector3.new(s * 1.22, 1.05, 0.4), PLAID)
		add(m, "SleeveBand", Vector3.new(0.37, 0.06, 1.87), Vector3.new(s * 1.22, 1.25, 0.4), PLAID2)
	end
	add(m, "Overalls", Vector3.new(2.28, 0.85, 3.08), Vector3.new(0, 0.67, 0.2), DENIM)
	add(m, "OverallsFront", Vector3.new(1.88, 0.56, 0.58), Vector3.new(0, 0.82, -1.5), DENIM)
	add(m, "Bib", Vector3.new(1.0, 0.5, 0.08), Vector3.new(0, 1.32, -1.82), DENIM)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Strap", Vector3.new(0.2, 0.1, 3.1), Vector3.new(s * 0.42, 1.68, 0.2), DENIM)
		add(m, "BibButton", Vector3.new(0.14, 0.14, 0.05), Vector3.new(s * 0.36, 1.48, -1.885), GOLD)
	end
	add(m, "Pocket", Vector3.new(0.45, 0.3, 0.05), Vector3.new(0, 1.25, -1.885), DENIM2)
	add(m, "Carrot", Vector3.new(0.12, 0.3, 0.12), CFrame.new(0.12, 1.45, -1.88) * CFrame.Angles(0, 0, -0.2), rgb(255, 130, 30))
	add(m, "CarrotTop", Vector3.new(0.14, 0.12, 0.06), Vector3.new(0.16, 1.64, -1.88), rgb(60, 170, 60))
	add(m, "Patch", Vector3.new(0.38, 0.32, 0.05), Vector3.new(-0.55, 0.75, -1.805), rgb(200, 160, 60))
	-- straw hat
	add(m, "HatBrim", Vector3.new(2.6, 0.1, 2.6), Vector3.new(0, 3.05, -1.0), STRAW)
	add(m, "HatCrown", Vector3.new(1.3, 0.5, 1.3), Vector3.new(0, 3.35, -1.0), STRAW)
	add(m, "HatBand", Vector3.new(1.34, 0.14, 1.34), Vector3.new(0, 3.17, -1.0), RED)
	for _, e in ipairs({ { 1.2, -0.3 }, { -1.15, -1.9 }, { 0.5, 0.25 } }) do add(m, "BrimFray", Vector3.new(0.22, 0.1, 0.18), Vector3.new(e[1], 3.05, e[2]), rgb(200, 165, 80)) end
	bar(m, "Wheat", Vector3.new(0.6, 3.15, -0.75), Vector3.new(0.75, 3.75, -0.6), 0.04, 0.04, rgb(210, 175, 70))
	add(m, "WheatHead", Vector3.new(0.09, 0.2, 0.09), Vector3.new(0.77, 3.86, -0.58), rgb(230, 190, 80))
	-- baby chick on the brim
	local CH = rgb(255, 230, 70)
	add(m, "ChickBody", Vector3.new(0.24, 0.22, 0.24), Vector3.new(-0.85, 3.21, -1.85), CH)
	add(m, "ChickHead", Vector3.new(0.16, 0.16, 0.16), Vector3.new(-0.85, 3.38, -1.92), CH)
	add(m, "ChickBeak", Vector3.new(0.06, 0.04, 0.06), Vector3.new(-0.85, 3.37, -2.02), rgb(255, 140, 30))
	for _, s in ipairs({ -1, 1 }) do add(m, "ChickEye", Vector3.new(0.02, 0.04, 0.04), Vector3.new(-0.85 + s * 0.08, 3.41, -1.96), BLACK) end
	add(m, "Straw", Vector3.new(0.06, 0.06, 0.7), CFrame.new(0.25, 1.86, -2.55) * CFrame.Angles(0, 0.35, 0), STRAW)
	-- pitchfork
	add(m, "ForkHandle", Vector3.new(0.15, 2.9, 0.15), Vector3.new(1.7, 0.95, -0.5), BROWN)
	add(m, "ForkBar", Vector3.new(0.12, 0.12, 0.75), Vector3.new(1.7, 2.4, -0.5), GREY, METAL)
	for _, z in ipairs({ -0.82, -0.5, -0.18 }) do add(m, "ForkTine", Vector3.new(0.1, 0.45, 0.1), Vector3.new(1.7, 2.68, z), GREY, METAL) end
end

OUTFITS.Firefighter = function(m)
	-- a turnout coat with reflective stripes, clips and a raised collar, gloves, a classic helmet with a long back brim,
	-- ridges and a gold shield, a hose over the shoulder with a brass nozzle spraying water, and an axe
	local COAT, HELM, HELM2, REFLECT, BRASS, GLOVE = rgb(45, 45, 55), rgb(205, 35, 35), rgb(160, 25, 25), rgb(215, 255, 90), rgb(205, 165, 60), rgb(230, 190, 70)
	shirt(m, COAT, 0.25, 1.65)
	stripe(m, "Reflector", 0.6, 0.14, REFLECT)
	stripe(m, "Reflector", 1.22, 0.14, REFLECT)
	add(m, "Closure", Vector3.new(0.08, 1.0, 0.05), Vector3.new(0, 1.05, -1.805), rgb(30, 30, 36))
	for _, y in ipairs({ 0.9, 1.38 }) do add(m, "Clip", Vector3.new(0.22, 0.08, 0.05), Vector3.new(0, y, -1.835), SILVER, METAL) end
	add(m, "Collar", Vector3.new(1.8, 0.32, 1.8), Vector3.new(0, 1.66, -0.9), COAT)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Sleeve", Vector3.new(0.36, 0.92, 1.86), Vector3.new(s * 1.22, 1.05, 0.4), COAT)
		add(m, "SleeveReflect", Vector3.new(0.37, 0.1, 1.87), Vector3.new(s * 1.22, 0.9, 0.4), REFLECT)
		add(m, "Glove", Vector3.new(0.4, 0.5, 0.36), Vector3.new(s * 1.22, 0.95, -0.45), GLOVE)
	end
	-- helmet
	add(m, "HelmetBrim", Vector3.new(1.95, 0.12, 2.6), Vector3.new(0, 3.06, -0.75), HELM)
	add(m, "Helmet", Vector3.new(1.64, 0.55, 1.64), Vector3.new(0, 3.395, -1.0), HELM)
	add(m, "HelmetTop", Vector3.new(1.2, 0.2, 1.3), Vector3.new(0, 3.76, -1.0), HELM)
	add(m, "HelmetRidge", Vector3.new(0.26, 0.22, 1.72), Vector3.new(0, 3.8, -1.0), HELM2)
	for _, s in ipairs({ -1, 1 }) do add(m, "HelmetRidge", Vector3.new(0.14, 0.16, 1.68), Vector3.new(s * 0.45, 3.72, -1.0), HELM2) end
	add(m, "Shield", Vector3.new(0.75, 0.6, 0.08), Vector3.new(0, 3.45, -1.86), GOLD)
	add(m, "ShieldInner", Vector3.new(0.5, 0.4, 0.05), Vector3.new(0, 3.45, -1.91), HELM2)
	add(m, "ShieldMark", Vector3.new(0.1, 0.28, 0.04), Vector3.new(0, 3.45, -1.94), WHITE)
	-- hose over the right shoulder + nozzle + water
	local pts = { Vector3.new(0.8, 1.0, 1.8), Vector3.new(0.85, 1.75, 1.0), Vector3.new(0.95, 1.75, -0.6), Vector3.new(1.45, 1.2, -1.05) }
	for i = 1, #pts - 1 do bar(m, "Hose", pts[i], pts[i + 1], 0.16, 0.16, rgb(225, 190, 70)) end
	add(m, "Nozzle", Vector3.new(0.2, 0.2, 0.45), Vector3.new(1.48, 1.18, -1.3), BRASS, METAL)
	add(m, "NozzleTip", Vector3.new(0.14, 0.14, 0.14), Vector3.new(1.48, 1.18, -1.58), BLACK)
	for k, w in ipairs({ { 0.16, -1.8 }, { 0.22, -2.1 }, { 0.28, -2.45 } }) do
		add(m, "Water", Vector3.new(w[1], w[1], 0.3), Vector3.new(1.48, 1.17 - k * 0.04, w[2]), rgb(120, 200, 255), { Transparency = 0.35 + k * 0.1, Material = Enum.Material.SmoothPlastic })
	end
	-- axe on the left
	add(m, "AxeHandle", Vector3.new(0.15, 1.9, 0.15), Vector3.new(-1.65, 1.3, -0.5), BROWN)
	add(m, "AxeHead", Vector3.new(0.12, 0.5, 0.7), Vector3.new(-1.65, 2.1, -0.82), HELM)
	add(m, "AxeEdge", Vector3.new(0.1, 0.5, 0.12), Vector3.new(-1.65, 2.1, -1.23), SILVER, METAL)
end

OUTFITS.Police = function(m)
	-- a navy uniform with breast pockets, a gold badge, a name tag, a tie, epaulettes, a duty belt with a radio,
	-- a flashlight and handcuffs, a baton and a cap with a checkered band
	local NAVY, NAVY2 = rgb(30, 45, 95), rgb(20, 30, 70)
	shirt(m, NAVY, 0.25, 1.65)
	stripe(m, "Belt", 0.62, 0.2, BLACK)
	add(m, "Buckle", Vector3.new(0.35, 0.28, 0.06), Vector3.new(0, 0.62, -1.86), SILVER, METAL)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Pocket", Vector3.new(0.4, 0.3, 0.05), Vector3.new(s * 0.48, 1.18, -1.805), NAVY2)
		add(m, "PocketFlap", Vector3.new(0.42, 0.08, 0.06), Vector3.new(s * 0.48, 1.33, -1.81), NAVY2)
		add(m, "Epaulette", Vector3.new(0.5, 0.08, 0.9), Vector3.new(s * 0.78, 1.69, -0.2), NAVY2)
		add(m, "EpauletteButton", Vector3.new(0.12, 0.05, 0.12), Vector3.new(s * 0.78, 1.745, -0.55), SILVER)
	end
	add(m, "Badge", Vector3.new(0.28, 0.32, 0.05), Vector3.new(0.48, 1.22, -1.85), GOLD, METAL)
	add(m, "BadgeStar", Vector3.new(0.12, 0.12, 0.03), CFrame.new(0.48, 1.22, -1.885) * CFrame.Angles(0, 0, math.rad(45)), NAVY)
	add(m, "NameTag", Vector3.new(0.34, 0.1, 0.04), Vector3.new(-0.48, 1.44, -1.84), SILVER)
	add(m, "Tie", Vector3.new(0.2, 0.6, 0.05), Vector3.new(0, 1.15, -1.81), BLACK)
	add(m, "TieKnot", Vector3.new(0.24, 0.14, 0.06), Vector3.new(0, 1.48, -1.815), BLACK)
	-- duty belt: radio, flashlight, handcuffs
	add(m, "Radio", Vector3.new(0.25, 0.35, 0.18), Vector3.new(-1.2, 0.55, -0.85), BLACK)
	add(m, "RadioAntenna", Vector3.new(0.04, 0.25, 0.04), Vector3.new(-1.25, 0.84, -0.85), BLACK)
	add(m, "RadioLight", Vector3.new(0.03, 0.06, 0.06), Vector3.new(-1.335, 0.62, -0.85), rgb(60, 255, 90), neon(rgb(60, 255, 90)))
	add(m, "Flashlight", Vector3.new(0.14, 0.14, 0.5), Vector3.new(1.2, 0.48, -0.75), BLACK)
	add(m, "FlashlightLens", Vector3.new(0.12, 0.12, 0.03), Vector3.new(1.2, 0.48, -1.015), rgb(255, 250, 200), neon(rgb(255, 250, 200)))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Cuff", Vector3.new(0.22, 0.22, 0.04), CFrame.new(s * 0.15, 0.62, 1.83) * CFrame.Angles(0, math.rad(90), 0), SILVER, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
		add(m, "CuffHole", Vector3.new(0.12, 0.12, 0.05), CFrame.new(s * 0.15, 0.62, 1.835) * CFrame.Angles(0, math.rad(90), 0), BLACK, { Shape = Enum.PartType.Cylinder })
	end
	add(m, "Baton", Vector3.new(0.15, 1.4, 0.15), Vector3.new(1.6, 1.0, -0.6), BLACK)
	-- cap with a checkered band
	add(m, "Cap", Vector3.new(1.62, 0.42, 1.62), Vector3.new(0, 3.21, -1.0), NAVY)
	add(m, "CapTop", Vector3.new(1.9, 0.18, 1.9), Vector3.new(0, 3.51, -1.0), NAVY)
	add(m, "CapBand", Vector3.new(1.66, 0.14, 1.66), Vector3.new(0, 3.08, -1.0), BLACK)
	for i = -5, 5 do
		add(m, "CapCheck", Vector3.new(0.13, 0.07, 0.03), Vector3.new(i * 0.14, 3.08 + ((i % 2 == 0) and 0.035 or -0.035), -1.84), WHITE)
	end
	add(m, "Visor", Vector3.new(1.3, 0.1, 0.6), Vector3.new(0, 3.02, -1.98), BLACK)
	add(m, "CapBadge", Vector3.new(0.3, 0.28, 0.06), Vector3.new(0, 3.3, -1.84), GOLD, METAL)
end

OUTFITS.Doctor = function(m)
	-- an open white lab coat over teal scrubs (lapels, sleeves, coat tails), a pocket with a pen, an ID badge, a
	-- stethoscope, a surgical mask under the beak, a head mirror and a doctor's bag with a red cross
	local COAT, COAT2, SCRUB, MASK = rgb(250, 250, 252), rgb(220, 224, 232), rgb(70, 165, 165), rgb(170, 215, 240)
	shirt(m, SCRUB, 0.25, 1.65)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "CoatFront", Vector3.new(0.62, 1.02, 0.06), Vector3.new(s * 0.62, 1.07, -1.81), COAT)
		add(m, "Lapel", Vector3.new(0.22, 0.5, 0.05), CFrame.new(s * 0.38, 1.33, -1.86) * CFrame.Angles(0, 0, s * -0.35), COAT2)
		add(m, "Sleeve", Vector3.new(0.36, 0.94, 1.86), Vector3.new(s * 1.22, 1.05, 0.4), COAT)
		add(m, "TailSide", Vector3.new(0.08, 0.5, 2.6), Vector3.new(s * 1.16, 0.05, 0.35), COAT)
		add(m, "TailFront", Vector3.new(0.6, 0.5, 0.06), Vector3.new(s * 0.82, 0.05, -1.36), COAT)
	end
	add(m, "CoatBack", Vector3.new(2.3, 1.45, 0.06), Vector3.new(0, 0.95, 1.76), COAT)
	add(m, "TailBack", Vector3.new(2.3, 0.5, 0.08), Vector3.new(0, 0.05, 1.76), COAT)
	add(m, "Pocket", Vector3.new(0.3, 0.22, 0.04), Vector3.new(0.62, 0.8, -1.86), COAT2)
	add(m, "Pen", Vector3.new(0.06, 0.28, 0.04), Vector3.new(0.68, 0.95, -1.885), rgb(40, 90, 220))
	add(m, "IdBadge", Vector3.new(0.24, 0.3, 0.04), Vector3.new(-0.62, 1.15, -1.86), WHITE)
	add(m, "IdPhoto", Vector3.new(0.1, 0.12, 0.03), Vector3.new(-0.66, 1.18, -1.885), rgb(255, 205, 40))
	add(m, "IdStripe", Vector3.new(0.24, 0.05, 0.03), Vector3.new(-0.62, 1.05, -1.885), rgb(40, 90, 220))
	-- stethoscope + mask
	add(m, "Tube", Vector3.new(1.6, 0.1, 1.6), Vector3.new(0, 1.62, -1.0), BLACK)
	for _, s in ipairs({ -1, 1 }) do add(m, "TubeDrop", Vector3.new(0.08, 0.5, 0.08), Vector3.new(s * 0.55, 1.36, -1.87), BLACK) end
	add(m, "Chestpiece", Vector3.new(0.24, 0.24, 0.1), Vector3.new(-0.55, 1.04, -1.9), SILVER, METAL)
	add(m, "Mask", Vector3.new(0.9, 0.32, 0.08), Vector3.new(0, 1.55, -1.86), MASK)
	for _, s in ipairs({ -1, 1 }) do add(m, "MaskFold", Vector3.new(0.9, 0.03, 0.02), Vector3.new(0, 1.55 + s * 0.07, -1.905), rgb(140, 190, 220)) end
	add(m, "HeadBand", Vector3.new(1.58, 0.15, 1.58), Vector3.new(0, 2.88, -1.0), GREY)
	add(m, "Mirror", Vector3.new(0.45, 0.45, 0.06), Vector3.new(0, 2.88, -1.83), rgb(210, 230, 240), { Reflectance = 0.4 })
	add(m, "CrossH", Vector3.new(0.55, 0.16, 0.04), Vector3.new(0, 1.2, 1.81), RED)
	add(m, "CrossV", Vector3.new(0.16, 0.55, 0.05), Vector3.new(0, 1.2, 1.815), RED)
	-- doctor's bag on the left
	local bx = -1.72
	add(m, "Bag", Vector3.new(0.6, 0.45, 0.32), Vector3.new(bx, 0.6, -0.4), rgb(30, 30, 36))
	add(m, "BagClasp", Vector3.new(0.62, 0.08, 0.1), Vector3.new(bx, 0.82, -0.4), GOLD)
	add(m, "BagHandle", Vector3.new(0.3, 0.08, 0.06), Vector3.new(bx, 0.98, -0.4), rgb(30, 30, 36))
	for _, dx in ipairs({ -0.13, 0.13 }) do add(m, "BagHandlePost", Vector3.new(0.05, 0.14, 0.05), Vector3.new(bx + dx, 0.9, -0.4), rgb(30, 30, 36)) end
	add(m, "BagCrossH", Vector3.new(0.24, 0.08, 0.04), Vector3.new(bx, 0.58, -0.58), RED)
	add(m, "BagCrossV", Vector3.new(0.08, 0.24, 0.045), Vector3.new(bx, 0.58, -0.58), RED)
end

OUTFITS.Painter = function(m)
	-- a striped shirt with paint splats, a red neckerchief, a tilted beret, a curly moustache and goatee, a palette
	-- with paint blobs and a brush with wet paint
	local NAVY, BERET = rgb(30, 40, 90), rgb(200, 30, 45)
	shirt(m, WHITE, 0.25, 1.65)
	for _, y in ipairs({ 0.5, 0.82, 1.14, 1.46 }) do stripe(m, "Stripe", y, 0.12, NAVY) end
	add(m, "Neckerchief", Vector3.new(1.62, 0.22, 1.62), Vector3.new(0, 1.63, -1.0), BERET)
	add(m, "NeckKnot", Vector3.new(0.26, 0.26, 0.1), CFrame.new(0.2, 1.48, -1.86) * CFrame.Angles(0, 0, math.rad(45)), BERET)
	for _, sp in ipairs({ { -0.5, 0.66, rgb(230, 40, 40) }, { 0.45, 1.0, rgb(40, 110, 240) }, { -0.25, 1.3, rgb(255, 210, 30) }, { 0.35, 0.62, rgb(40, 190, 80) } }) do
		add(m, "Splat", Vector3.new(0.18, 0.15, 0.04), Vector3.new(sp[1], sp[2], -1.82), sp[3])
		add(m, "SplatDrop", Vector3.new(0.07, 0.07, 0.04), Vector3.new(sp[1] + 0.14, sp[2] - 0.1, -1.82), sp[3])
	end
	add(m, "Beret", Vector3.new(1.85, 0.28, 1.85), CFrame.new(0.12, 3.14, -1.0) * CFrame.Angles(0, 0, 0.12), BERET)
	add(m, "BeretTop", Vector3.new(1.4, 0.14, 1.4), CFrame.new(0.16, 3.32, -1.0) * CFrame.Angles(0, 0, 0.12), BERET)
	add(m, "BeretStem", Vector3.new(0.14, 0.2, 0.14), Vector3.new(0.2, 3.46, -1.0), BERET)
	add(m, "Moustache", Vector3.new(0.8, 0.14, 0.1), Vector3.new(0, 1.69, -2.08), BLACK)
	for _, s in ipairs({ -1, 1 }) do add(m, "MoustacheCurl", Vector3.new(0.12, 0.16, 0.1), Vector3.new(s * 0.46, 1.77, -2.08), BLACK) end
	add(m, "Goatee", Vector3.new(0.22, 0.24, 0.1), Vector3.new(0, 1.42, -1.86), BLACK)
	-- palette + brush
	add(m, "Palette", Vector3.new(0.08, 0.75, 1.0), Vector3.new(-1.6, 1.05, -0.6), rgb(205, 165, 115))
	add(m, "PaletteHole", Vector3.new(0.09, 0.14, 0.14), Vector3.new(-1.6, 0.85, -0.3), rgb(150, 110, 70))
	for k, c in ipairs({ rgb(230, 40, 40), rgb(40, 110, 240), rgb(255, 210, 30), rgb(40, 190, 80), WHITE }) do
		add(m, "Paint", Vector3.new(0.06, 0.16, 0.16), Vector3.new(-1.66, 1.2 + ((k % 2 == 0) and -0.18 or 0.05), -0.95 + k * 0.13), c)
	end
	bar(m, "BrushHandle", Vector3.new(1.55, 0.8, -0.6), Vector3.new(1.55, 1.75, -1.0), 0.08, 0.08, BROWN)
	add(m, "BrushFerrule", Vector3.new(0.1, 0.12, 0.1), Vector3.new(1.55, 1.83, -1.03), SILVER, METAL)
	add(m, "BrushTip", Vector3.new(0.14, 0.2, 0.14), Vector3.new(1.55, 1.98, -1.07), rgb(40, 110, 240))
end

OUTFITS.Detective = function(m)
	-- a belted trench coat (popped collar, lapels, epaulettes, coat tails), a plaid deerstalker with front and back
	-- brims and tied ear flaps, a big magnifying glass, a pipe and a notebook
	local COAT, COAT2, HAT, HAT2 = rgb(190, 160, 110), rgb(160, 130, 85), rgb(130, 105, 75), rgb(95, 75, 52)
	shirt(m, COAT, 0.25, 1.65)
	add(m, "Collar", Vector3.new(1.8, 0.4, 1.8), Vector3.new(0, 1.7, -0.9), COAT2)
	stripe(m, "Belt", 0.7, 0.16, COAT2)
	add(m, "Buckle", Vector3.new(0.3, 0.22, 0.05), Vector3.new(0, 0.7, -1.84), BROWN)
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs({ 1.0, 1.25 }) do add(m, "Button", Vector3.new(0.13, 0.13, 0.05), Vector3.new(s * 0.2, y, -1.805), BROWN) end
		add(m, "Lapel", Vector3.new(0.24, 0.5, 0.05), CFrame.new(s * 0.55, 1.33, -1.81) * CFrame.Angles(0, 0, s * -0.35), COAT2)
		add(m, "Epaulette", Vector3.new(0.45, 0.08, 0.7), Vector3.new(s * 0.8, 1.69, 0.0), COAT2)
		add(m, "TailSide", Vector3.new(0.08, 0.5, 2.7), Vector3.new(s * 1.16, 0.0, 0.3), COAT)
		add(m, "TailFront", Vector3.new(0.6, 0.5, 0.08), Vector3.new(s * 0.82, 0.0, -1.34), COAT)
	end
	add(m, "TailBack", Vector3.new(2.3, 0.5, 0.08), Vector3.new(0, 0.0, 1.76), COAT)
	-- deerstalker
	add(m, "Hat", Vector3.new(1.6, 0.45, 1.6), Vector3.new(0, 3.22, -1.0), HAT)
	add(m, "HatTop", Vector3.new(1.2, 0.18, 1.2), Vector3.new(0, 3.53, -1.0), HAT)
	add(m, "HatButton", Vector3.new(0.16, 0.08, 0.16), Vector3.new(0, 3.66, -1.0), HAT2)
	add(m, "HatPlaid", Vector3.new(1.62, 0.05, 1.62), Vector3.new(0, 3.15, -1.0), HAT2)
	for _, x in ipairs({ -0.4, 0.4 }) do add(m, "HatPlaid", Vector3.new(0.05, 0.46, 1.62), Vector3.new(x, 3.22, -1.0), HAT2) end
	add(m, "BrimFront", Vector3.new(1.2, 0.08, 0.45), Vector3.new(0, 3.03, -2.0), HAT)
	add(m, "BrimBack", Vector3.new(1.2, 0.08, 0.45), Vector3.new(0, 3.03, 0.0), HAT)
	for _, s in ipairs({ -1, 1 }) do add(m, "EarFlap", Vector3.new(0.08, 0.35, 0.6), Vector3.new(s * 0.82, 3.3, -1.0), HAT) end
	add(m, "FlapBow", Vector3.new(0.34, 0.08, 0.1), Vector3.new(0, 3.66, -1.2), HAT2)
	-- magnifying glass, pipe, notebook
	add(m, "LensHandle", Vector3.new(0.12, 0.8, 0.12), Vector3.new(1.65, 1.3, -0.9), BLACK)
	add(m, "LensRing", Vector3.new(0.1, 0.7, 0.7), Vector3.new(1.65, 2.0, -0.9), GOLD, METAL)
	add(m, "Lens", Vector3.new(0.12, 0.52, 0.52), Vector3.new(1.65, 2.0, -0.9), rgb(170, 220, 255), { Transparency = 0.35, Reflectance = 0.2 })
	add(m, "Pipe", Vector3.new(0.12, 0.12, 0.5), Vector3.new(0.3, 1.85, -2.45), BROWN)
	add(m, "PipeBowl", Vector3.new(0.26, 0.3, 0.26), Vector3.new(0.3, 1.98, -2.78), BROWN)
	add(m, "PipeEmber", Vector3.new(0.18, 0.03, 0.18), Vector3.new(0.3, 2.14, -2.78), rgb(255, 120, 30), neon(rgb(255, 120, 30)))
	add(m, "Notebook", Vector3.new(0.08, 0.45, 0.35), Vector3.new(-1.55, 1.0, -0.75), rgb(110, 60, 40))
	add(m, "NotebookPages", Vector3.new(0.06, 0.41, 0.31), Vector3.new(-1.6, 1.0, -0.75), rgb(250, 245, 225))
end

OUTFITS.Clown = function(m)
	-- a half-purple half-yellow jumpsuit with pompom buttons and polka dots, a two-layer ruffle, white face paint with
	-- blue diamonds and rosy cheeks, a red nose, a rainbow wig, a tiny top hat with a flower, a squirt flower and a balloon
	local SUIT, YEL, BLUE, GREEN, PINK = rgb(140, 80, 210), rgb(255, 220, 40), rgb(60, 170, 255), rgb(70, 210, 110), rgb(255, 110, 180)
	add(m, "SuitL", Vector3.new(1.13, 1.4, 3.06), Vector3.new(-0.565, 0.95, 0.2), SUIT)
	add(m, "SuitR", Vector3.new(1.13, 1.4, 3.06), Vector3.new(0.565, 0.95, 0.2), YEL)
	add(m, "SuitFrontL", Vector3.new(0.93, 1.0, 0.56), Vector3.new(-0.465, 1.05, -1.5), SUIT)
	add(m, "SuitFrontR", Vector3.new(0.93, 1.0, 0.56), Vector3.new(0.465, 1.05, -1.5), YEL)
	for k, y in ipairs({ 1.3, 1.0, 0.7 }) do ball(m, "Pompom", 0.18, Vector3.new(0, y, -1.82), ({ PINK, BLUE, GREEN })[k]) end
	for _, d in ipairs({ { -1.14, 0.35, -0.7, "x", YEL }, { 1.14, 0.35, -0.6, "x", SUIT }, { -1.14, 0.38, 1.2, "x", PINK }, { 1.14, 0.32, 1.3, "x", BLUE }, { -0.6, 0.6, 1.735, "z", YEL }, { 0.55, 0.9, 1.735, "z", SUIT } }) do
		local size = d[4] == "x" and Vector3.new(0.04, 0.22, 0.22) or Vector3.new(0.22, 0.22, 0.04)
		add(m, "Dot", size, Vector3.new(d[1], d[2], d[3]), d[5])
	end
	add(m, "Ruffle", Vector3.new(2.15, 0.16, 2.15), Vector3.new(0, 1.55, -0.95), PINK)
	add(m, "Ruffle", Vector3.new(1.85, 0.16, 1.85), Vector3.new(0, 1.68, -0.95), GREEN)
	-- face
	paintRole(m, "Head", rgb(252, 252, 252))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "FaceDiamond", Vector3.new(0.16, 0.16, 0.04), CFrame.new(s * 0.52, 2.8, -1.77) * CFrame.Angles(0, 0, math.rad(45)), BLUE)
		add(m, "Cheek", Vector3.new(0.2, 0.2, 0.04), Vector3.new(s * 0.62, 1.95, -1.77), rgb(255, 90, 100))
	end
	ball(m, "Nose", 0.42, Vector3.new(0, 2.15, -2.62), rgb(235, 30, 40), { Reflectance = 0.1 })
	-- rainbow wig
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Wig", Vector3.new(0.6, 0.6, 0.8), Vector3.new(s * 0.98, 2.7, -0.75), s < 0 and PINK or BLUE)
		add(m, "Wig", Vector3.new(0.5, 0.5, 0.7), Vector3.new(s * 0.95, 3.15, -0.7), GREEN)
		add(m, "Wig", Vector3.new(0.4, 0.4, 0.5), Vector3.new(s * 0.72, 3.42, -0.85), YEL)
	end
	-- tiny top hat with a flower
	local hat = CFrame.new(0.05, 3.06, -1.15) * CFrame.Angles(0, 0, 0.18)
	add(m, "TinyHatBrim", Vector3.new(0.7, 0.06, 0.7), hat, BLACK)
	add(m, "TinyHat", Vector3.new(0.5, 0.45, 0.5), hat * CFrame.new(0, 0.25, 0), BLACK)
	add(m, "TinyHatBand", Vector3.new(0.52, 0.08, 0.52), hat * CFrame.new(0, 0.08, 0), RED)
	for _, o in ipairs({ { 0.1, 0 }, { -0.1, 0 }, { 0, 0.1 }, { 0, -0.1 } }) do add(m, "HatPetal", Vector3.new(0.04, 0.1, 0.1), hat * CFrame.new(0.27, 0.12 + o[1], o[2]), PINK) end
	add(m, "HatFlowerHeart", Vector3.new(0.05, 0.08, 0.08), hat * CFrame.new(0.28, 0.12, 0), YEL)
	-- squirt flower on the chest
	for _, o in ipairs({ { 0.1, 0 }, { -0.1, 0 }, { 0, 0.1 }, { 0, -0.1 } }) do add(m, "Petal", Vector3.new(0.15, 0.15, 0.05), Vector3.new(0.55 + o[1], 1.35 + o[2], -1.835), WHITE) end
	add(m, "FlowerHeart", Vector3.new(0.12, 0.12, 0.05), Vector3.new(0.55, 1.35, -1.865), YEL)
	-- balloon
	bar(m, "BalloonString", Vector3.new(1.42, 1.2, -0.45), Vector3.new(1.62, 2.78, -0.18), 0.03, 0.03, WHITE)
	ball(m, "Balloon", 0.75, Vector3.new(1.65, 3.15, -0.15), RED, { Reflectance = 0.15, Material = Enum.Material.SmoothPlastic })
	add(m, "BalloonKnot", Vector3.new(0.1, 0.1, 0.1), Vector3.new(1.63, 2.78, -0.17), RED)
end

OUTFITS.Rockstar = function(m)
	-- an open leather jacket with zips, lapels and studded shoulders over a tee with a lightning bolt, a chain with a
	-- skull, big pink shades, a pink/purple mohawk, an earring and an electric guitar held across the body
	local LEATHER, LEATHER2, TEE, PINK, PURPLE = rgb(28, 28, 34), rgb(48, 48, 56), rgb(240, 240, 240), rgb(255, 60, 170), rgb(150, 60, 255)
	shirt(m, LEATHER, 0.25, 1.65)
	add(m, "Tee", Vector3.new(0.7, 0.95, 0.05), Vector3.new(0, 1.07, -1.805), TEE)
	local Z = -1.84
	bar(m, "TeeBolt", Vector3.new(0.1, 1.42, Z), Vector3.new(-0.06, 1.2, Z), 0.08, 0.03, PINK)
	bar(m, "TeeBolt", Vector3.new(-0.09, 1.2, Z - 0.004), Vector3.new(0.09, 1.2, Z - 0.004), 0.08, 0.03, PINK)
	bar(m, "TeeBolt", Vector3.new(0.06, 1.2, Z - 0.008), Vector3.new(-0.1, 0.95, Z - 0.008), 0.08, 0.03, PINK)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Zip", Vector3.new(0.04, 1.0, 0.05), Vector3.new(s * 0.37, 1.05, -1.83), SILVER, METAL)
		add(m, "Lapel", Vector3.new(0.26, 0.6, 0.05), CFrame.new(s * 0.52, 1.3, -1.83) * CFrame.Angles(0, 0, s * -0.3), LEATHER2)
		add(m, "ShoulderStuds", Vector3.new(0.45, 0.3, 1.0), Vector3.new(s * 1.22, 1.65, 0.1), SILVER, METAL)
		for _, z in ipairs({ -0.25, 0.1, 0.45 }) do
			add(m, "Stud", Vector3.new(0.12, 0.12, 0.12), CFrame.new(s * 1.22, 1.84, z) * CFrame.Angles(math.rad(45), 0, math.rad(45)), SILVER, METAL)
		end
	end
	add(m, "Chain", Vector3.new(1.6, 0.06, 1.6), Vector3.new(0, 1.58, -1.0), SILVER, METAL)
	add(m, "Skull", Vector3.new(0.14, 0.14, 0.04), Vector3.new(0, 1.52, -1.86), SILVER, METAL)
	-- big shades (deep enough to hide the template eyes)
	add(m, "Shades", Vector3.new(1.8, 0.56, 1.7), Vector3.new(0, 2.41, -1.02), BLACK)
	for _, s in ipairs({ -1, 1 }) do add(m, "Lens", Vector3.new(0.62, 0.42, 0.04), Vector3.new(s * 0.45, 2.41, -1.89), PINK, { Reflectance = 0.3 }) end
	-- mohawk + earring
	for k, z in ipairs({ -1.55, -1.25, -0.95, -0.65, -0.4 }) do
		local h = 0.5 + ((k % 2 == 1) and 0.18 or 0)
		add(m, "Mohawk", Vector3.new(0.22, h, 0.28), CFrame.new(0, 3.0 + h / 2 - 0.03, z) * CFrame.Angles(0.25, 0, 0), (k % 2 == 1) and PINK or PURPLE)
	end
	add(m, "Earring", Vector3.new(0.04, 0.16, 0.16), Vector3.new(0.92, 2.0, -0.6), SILVER, METAL)
	-- electric guitar across the body
	local G = CFrame.new(0.2, 0.78, -2.05) * CFrame.Angles(0, 0, -0.6)
	add(m, "GuitarBody", Vector3.new(0.75, 0.6, 0.14), G, RED)
	add(m, "GuitarBody", Vector3.new(0.9, 0.35, 0.14), G * CFrame.new(0, -0.28, 0), RED)
	add(m, "Pickguard", Vector3.new(0.3, 0.3, 0.03), G * CFrame.new(0.14, -0.08, -0.08), WHITE)
	for _, y in ipairs({ 0.05, -0.15 }) do add(m, "Pickup", Vector3.new(0.34, 0.06, 0.03), G * CFrame.new(-0.05, y, -0.085), BLACK) end
	add(m, "GuitarNeck", Vector3.new(0.12, 1.2, 0.08), G * CFrame.new(0, 0.9, 0), BROWN)
	add(m, "GuitarHead", Vector3.new(0.2, 0.3, 0.08), G * CFrame.new(0, 1.6, 0), BLACK)
	bar(m, "GuitarStrap", Vector3.new(-0.7, 1.55, -1.83), Vector3.new(0.35, 0.95, -1.83), 0.1, 0.04, BLACK)
end

OUTFITS.Scuba = function(m)
	-- a wetsuit with stripes, a weight belt, twin tanks with a valve and a hose to the regulator, a dive mask and
	-- snorkel, a dive computer, rising bubbles and a little fish friend
	local WET, CYAN, TANK = rgb(25, 40, 70), rgb(0, 200, 210), rgb(255, 205, 40)
	shirt(m, WET, 0.25, 1.65)
	stripe(m, "SuitStripe", 1.3, 0.12, CYAN)
	stripe(m, "WeightBelt", 0.62, 0.16, BLACK)
	for _, x in ipairs({ -0.55, 0.55 }) do add(m, "Weight", Vector3.new(0.3, 0.24, 0.1), Vector3.new(x, 0.62, -1.86), GREY, METAL) end
	add(m, "BeltBuckle", Vector3.new(0.26, 0.2, 0.06), Vector3.new(0, 0.62, -1.85), SILVER, METAL)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Tank", Vector3.new(0.5, 0.5, 1.4), Vector3.new(s * 0.3, 1.88, 0.75), TANK)
		for _, z in ipairs({ 0.4, 1.1 }) do add(m, "TankBand", Vector3.new(0.52, 0.52, 0.08), Vector3.new(s * 0.3, 1.88, z), BLACK) end
	end
	add(m, "TankValve", Vector3.new(0.22, 0.22, 0.3), Vector3.new(0, 1.95, -0.06), GREY, METAL)
	bar(m, "Hose", Vector3.new(0.2, 1.95, -0.1), Vector3.new(0.88, 1.9, -0.9), 0.1, 0.1, BLACK)
	bar(m, "Hose", Vector3.new(0.88, 1.9, -0.9), Vector3.new(0.5, 1.88, -1.95), 0.1, 0.1, BLACK)
	add(m, "Regulator", Vector3.new(0.24, 0.24, 0.2), Vector3.new(0.45, 1.88, -2.05), rgb(40, 40, 45))
	-- mask + snorkel
	add(m, "MaskStrap", Vector3.new(1.6, 0.16, 1.6), Vector3.new(0, 2.72, -1.0), BLACK)
	add(m, "MaskFrame", Vector3.new(1.66, 0.1, 0.12), Vector3.new(0, 2.73, -1.83), BLACK)
	add(m, "MaskFrame", Vector3.new(1.66, 0.1, 0.12), Vector3.new(0, 2.09, -1.83), BLACK)
	for _, x in ipairs({ -0.78, 0.78 }) do add(m, "MaskFrame", Vector3.new(0.1, 0.54, 0.12), Vector3.new(x, 2.41, -1.83), BLACK) end
	add(m, "MaskGlass", Vector3.new(1.46, 0.54, 0.04), Vector3.new(0, 2.41, -1.89), rgb(150, 220, 255), { Transparency = 0.45, Reflectance = 0.25 })
	add(m, "Snorkel", Vector3.new(0.15, 1.0, 0.15), Vector3.new(-0.84, 2.9, -0.5), TANK)
	add(m, "SnorkelTop", Vector3.new(0.17, 0.17, 0.4), Vector3.new(-0.84, 3.48, -0.65), TANK)
	-- dive computer, bubbles, fish
	add(m, "DiveComputer", Vector3.new(0.06, 0.24, 0.32), Vector3.new(-1.41, 1.05, 0.0), BLACK)
	add(m, "DiveScreen", Vector3.new(0.02, 0.14, 0.2), Vector3.new(-1.445, 1.05, 0.0), CYAN, neon(CYAN))
	for _, b in ipairs({ { 1.0, 2.2, -2.05, 0.12 }, { 1.1, 2.55, -1.95, 0.16 }, { 1.02, 2.95, -1.85, 0.2 } }) do
		ball(m, "Bubble", b[4], Vector3.new(b[1], b[2], b[3]), rgb(200, 240, 255), { Transparency = 0.35, Reflectance = 0.3 })
	end
	local FISH = rgb(255, 140, 30)
	local fc = CFrame.new(-1.55, 2.3, -1.0) * CFrame.Angles(0, 0.3, 0)
	add(m, "Fish", Vector3.new(0.14, 0.26, 0.4), fc, FISH)
	add(m, "FishStripe", Vector3.new(0.15, 0.27, 0.06), fc * CFrame.new(0, 0, -0.05), WHITE)
	add(m, "FishTail", Vector3.new(0.1, 0.3, 0.14), fc * CFrame.new(0, 0, 0.26) * CFrame.Angles(math.rad(45), 0, 0), FISH)
	for _, s in ipairs({ -1, 1 }) do add(m, "FishEye", Vector3.new(0.02, 0.05, 0.05), fc * CFrame.new(s * 0.075, 0.04, -0.13), BLACK) end
end

OUTFITS.Viking = function(m)
	-- a green tunic with a belt, a fur mantle and a red cape, an iron helmet with curved horns and a nose guard, a big
	-- braided beard with beads, hair braids, a painted round shield with an iron boss and a bearded axe
	local FUR, FUR2, TUNIC, LEATHER, BEARD, IRON, HORN = rgb(125, 95, 62), rgb(95, 70, 45), rgb(60, 110, 70), rgb(95, 60, 32), rgb(215, 110, 40), rgb(140, 145, 155), rgb(245, 235, 210)
	shirt(m, TUNIC, 0.25, 1.65)
	stripe(m, "Belt", 0.6, 0.16, LEATHER)
	add(m, "Buckle", Vector3.new(0.3, 0.26, 0.06), Vector3.new(0, 0.6, -1.86), IRON, METAL)
	stripe(m, "TunicHem", 0.32, 0.1, rgb(200, 170, 90))
	add(m, "Fur", Vector3.new(2.36, 0.4, 1.9), Vector3.new(0, 1.66, 0.6), FUR)
	for _, c in ipairs({ { -0.95, 0.2 }, { 0.95, 0.2 }, { -0.6, 1.1 }, { 0.6, 1.1 } }) do add(m, "FurClump", Vector3.new(0.5, 0.3, 0.5), Vector3.new(c[1], 1.86, c[2]), FUR2) end
	add(m, "Cape", Vector3.new(2.3, 1.3, 0.12), Vector3.new(0, 0.9, 1.84), rgb(130, 35, 35))
	-- helmet + horns
	add(m, "HelmetRim", Vector3.new(1.7, 0.15, 1.7), Vector3.new(0, 3.075, -1.0), rgb(170, 120, 60))
	add(m, "Helmet", Vector3.new(1.64, 0.55, 1.64), Vector3.new(0, 3.425, -1.0), IRON, METAL)
	add(m, "HelmetBand", Vector3.new(0.16, 0.08, 1.7), Vector3.new(0, 3.72, -1.0), rgb(170, 120, 60))
	add(m, "HelmetBand", Vector3.new(1.7, 0.08, 0.16), Vector3.new(0, 3.72, -1.0), rgb(170, 120, 60))
	add(m, "NoseGuard", Vector3.new(0.18, 0.5, 0.08), Vector3.new(0, 2.85, -1.84), IRON, METAL)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Horn", Vector3.new(0.28, 0.5, 0.28), CFrame.new(s * 0.95, 3.35, -1.0) * CFrame.Angles(0, 0, -s * 0.9), HORN)
		add(m, "Horn", Vector3.new(0.22, 0.42, 0.22), CFrame.new(s * 1.22, 3.7, -1.0) * CFrame.Angles(0, 0, -s * 0.35), HORN)
		add(m, "HornTip", Vector3.new(0.15, 0.3, 0.15), CFrame.new(s * 1.26, 4.05, -1.0) * CFrame.Angles(0, 0, s * 0.2), HORN)
		add(m, "HairBraid", Vector3.new(0.18, 0.7, 0.18), Vector3.new(s * 0.8, 2.2, -0.35), BEARD)
		add(m, "BraidBead", Vector3.new(0.21, 0.1, 0.21), Vector3.new(s * 0.8, 1.9, -0.35), IRON, METAL)
	end
	-- beard
	add(m, "Beard", Vector3.new(1.15, 0.55, 0.3), Vector3.new(0, 1.6, -1.95), BEARD)
	add(m, "Beard", Vector3.new(0.9, 0.35, 0.26), Vector3.new(0, 1.18, -1.93), BEARD)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "BeardBraid", Vector3.new(0.18, 0.5, 0.18), Vector3.new(s * 0.25, 0.75, -1.92), BEARD)
		add(m, "BeardBead", Vector3.new(0.21, 0.1, 0.21), Vector3.new(s * 0.25, 0.55, -1.92), IRON, METAL)
		add(m, "Moustache", Vector3.new(0.45, 0.14, 0.16), CFrame.new(s * 0.3, 1.82, -2.25) * CFrame.Angles(0, 0, s * -0.3), BEARD)
	end
	-- round shield
	local shx, shy, shz = -1.6, 1.0, -0.2
	local cyl = { Shape = Enum.PartType.Cylinder }
	add(m, "ShieldRim", Vector3.new(0.08, 1.32, 1.32), Vector3.new(shx + 0.04, shy, shz), IRON, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	add(m, "Shield", Vector3.new(0.12, 1.25, 1.25), Vector3.new(shx, shy, shz), BROWN, cyl)
	add(m, "ShieldPaint", Vector3.new(0.04, 1.1, 1.1), Vector3.new(shx - 0.08, shy, shz), rgb(180, 30, 35), cyl)
	add(m, "ShieldBand", Vector3.new(0.045, 1.1, 0.24), Vector3.new(shx - 0.085, shy, shz), rgb(240, 235, 220))
	ball(m, "ShieldBoss", 0.36, Vector3.new(shx - 0.12, shy, shz), IRON, METAL)
	-- bearded axe
	add(m, "AxeHandle", Vector3.new(0.15, 1.8, 0.15), Vector3.new(1.62, 0.95, -0.6), BROWN)
	add(m, "AxeHead", Vector3.new(0.12, 0.6, 0.45), Vector3.new(1.62, 1.62, -0.9), IRON, METAL)
	add(m, "AxeBeard", Vector3.new(0.12, 0.28, 0.22), Vector3.new(1.62, 1.28, -0.98), IRON, METAL)
	add(m, "AxeEdge", Vector3.new(0.1, 0.72, 0.1), Vector3.new(1.62, 1.55, -1.15), SILVER, METAL)
end

OUTFITS.Vampire = function(m)
	-- a black suit with a red brocade vest, a white jabot and a gold medallion, a cape with a tall red-lined collar,
	-- slicked hair with a widow's peak, glowing red eyes, fangs and two little bats
	local CAPE, LINING, VEST, SHIRTC = rgb(20, 18, 24), rgb(150, 0, 25), rgb(110, 0, 20), rgb(245, 245, 245)
	shirt(m, CAPE, 0.25, 1.65)
	add(m, "Vest", Vector3.new(1.2, 0.95, 0.05), Vector3.new(0, 1.05, -1.805), VEST)
	add(m, "ShirtPanel", Vector3.new(0.4, 0.95, 0.05), Vector3.new(0, 1.07, -1.83), SHIRTC)
	for k, y in ipairs({ 1.45, 1.3, 1.15 }) do add(m, "Jabot", Vector3.new(0.42 - k * 0.05, 0.14, 0.08), Vector3.new(0, y, -1.87), SHIRTC) end
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs({ 0.75, 0.95 }) do add(m, "VestButton", Vector3.new(0.1, 0.1, 0.04), Vector3.new(s * 0.36, y, -1.845), GOLD) end
	end
	add(m, "Medallion", Vector3.new(0.3, 0.3, 0.06), Vector3.new(0, 0.82, -1.88), GOLD, METAL)
	add(m, "MedallionGem", Vector3.new(0.14, 0.14, 0.04), Vector3.new(0, 0.82, -1.925), LINING)
	-- cape + tall collar (red inside)
	add(m, "Cape", Vector3.new(2.4, 1.85, 0.12), Vector3.new(0, 0.6, 1.86), CAPE)
	add(m, "CapeShoulders", Vector3.new(2.44, 0.12, 1.6), Vector3.new(0, 1.67, 1.0), CAPE)
	add(m, "CollarBack", Vector3.new(2.04, 1.04, 0.1), Vector3.new(0, 2.2, 0.02), CAPE)
	add(m, "Collar", Vector3.new(2.0, 1.0, 0.06), Vector3.new(0, 2.2, -0.06), LINING)
	for _, s in ipairs({ -1, 1 }) do add(m, "CollarSide", Vector3.new(0.1, 0.9, 0.6), CFrame.new(s * 1.0, 2.15, -0.3) * CFrame.Angles(0, s * 0.4, 0), LINING) end
	-- hair, eyes, fangs
	add(m, "Hair", Vector3.new(1.56, 0.25, 1.56), Vector3.new(0, 3.12, -1.0), BLACK)
	add(m, "WidowPeak", Vector3.new(0.4, 0.3, 0.1), Vector3.new(0, 2.9, -1.79), BLACK)
	for _, s in ipairs({ -1, 1 }) do add(m, "HairSide", Vector3.new(0.06, 0.6, 1.0), Vector3.new(s * 0.78, 2.75, -0.8), BLACK) end
	recolorEyes(m, nil, rgb(255, 30, 50))
	paintRole(m, "Eye", nil, { Material = Enum.Material.Neon })
	for _, x in ipairs({ -0.2, 0.2 }) do add(m, "Fang", Vector3.new(0.1, 0.18, 0.06), Vector3.new(x, 1.68, -2.2), WHITE) end
	-- two little bats
	local function bat(cf)
		add(m, "BatBody", Vector3.new(0.2, 0.2, 0.2), cf, BLACK)
		for _, s in ipairs({ -1, 1 }) do
			add(m, "BatWing", Vector3.new(0.4, 0.06, 0.25), cf * CFrame.new(s * 0.28, 0.04, 0) * CFrame.Angles(0, 0, s * 0.4), BLACK)
			add(m, "BatEar", Vector3.new(0.05, 0.08, 0.05), cf * CFrame.new(s * 0.06, 0.13, 0), BLACK)
			add(m, "BatEye", Vector3.new(0.04, 0.04, 0.02), cf * CFrame.new(s * 0.05, 0.03, -0.105), rgb(255, 40, 50), neon(rgb(255, 40, 50)))
		end
	end
	bat(CFrame.new(1.45, 3.1, -0.6) * CFrame.Angles(0, -0.4, 0.15))
	bat(CFrame.new(-1.5, 2.6, 0.2) * CFrame.Angles(0, 0.5, -0.2))
end

OUTFITS.Alien = function(m)
	-- a silver suit with glowing bands, a metal collar and shoulder pads, a ringed-planet emblem, a belt with lights, a
	-- third eye, antennae, a flying saucer hovering above the head with a tractor beam and a ray gun
	local SUIT, SUIT2, GLOW, GLOW2, ANT = rgb(185, 190, 205), rgb(140, 145, 160), rgb(200, 60, 255), rgb(80, 255, 120), rgb(60, 150, 45)
	shirt(m, SUIT, 0.25, 1.65)
	stripe(m, "GlowBand", 1.5, 0.1, GLOW, neon(GLOW))
	stripe(m, "GlowBand", 0.45, 0.1, GLOW, neon(GLOW))
	add(m, "Collar", Vector3.new(1.75, 0.22, 1.75), Vector3.new(0, 1.62, -0.95), SUIT2, METAL)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "ShoulderPad", Vector3.new(0.5, 0.25, 1.0), Vector3.new(s * 1.25, 1.62, 0.1), SUIT2, METAL)
		add(m, "PadLight", Vector3.new(0.12, 0.05, 0.12), Vector3.new(s * 1.25, 1.77, -0.2), GLOW2, neon(GLOW2))
	end
	add(m, "EmblemDisc", Vector3.new(0.05, 0.46, 0.46), CFrame.new(0, 1.08, -1.8) * CFrame.Angles(0, math.rad(90), 0), GLOW2, { Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder })
	add(m, "EmblemRing", Vector3.new(0.75, 0.06, 0.04), CFrame.new(0, 1.08, -1.84) * CFrame.Angles(0, 0, 0.35), WHITE, neon(WHITE))
	stripe(m, "Belt", 0.8, 0.12, SUIT2)
	for k, x in ipairs({ -0.2, 0, 0.2 }) do
		local c = ({ GLOW2, GLOW, rgb(255, 200, 40) })[k]
		add(m, "BeltLight", Vector3.new(0.08, 0.08, 0.04), Vector3.new(x, 0.8, -1.83), c, neon(c))
	end
	add(m, "ThirdEye", Vector3.new(0.35, 0.35, 0.06), Vector3.new(0, 2.78, -1.78), WHITE)
	add(m, "ThirdPupil", Vector3.new(0.18, 0.18, 0.04), Vector3.new(0, 2.78, -1.82), BLACK)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Antenna", Vector3.new(0.1, 0.8, 0.1), CFrame.new(s * 0.42, 3.35, -1.0) * CFrame.Angles(0, 0, -s * 0.35), ANT)
		ball(m, "AntennaBall", 0.26, Vector3.new(s * 0.58, 3.74, -1.0), GLOW, { Material = Enum.Material.Neon })
	end
	-- flying saucer + tractor beam
	local U = Vector3.new(0, 4.35, -1.0)
	add(m, "Saucer", Vector3.new(0.14, 1.5, 1.5), CFrame.new(U) * CFrame.Angles(0, 0, math.rad(90)), SILVER, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	ball(m, "SaucerDome", 0.7, U + Vector3.new(0, 0.15, 0), rgb(150, 240, 255), { Transparency = 0.35, Reflectance = 0.2 })
	for k = 0, 5 do
		local a = k * math.pi / 3
		local c = (k % 2 == 0) and GLOW or GLOW2
		add(m, "SaucerLight", Vector3.new(0.1, 0.08, 0.1), U + Vector3.new(math.cos(a) * 0.7, -0.02, math.sin(a) * 0.7), c, neon(c))
	end
	local beam = add(m, "TractorBeam", Vector3.new(1.2, 0.85, 0.85), CFrame.new(U + Vector3.new(0, -0.67, 0)) * CFrame.Angles(0, 0, math.rad(90)), GLOW2, { Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	light(beam, 5, 0.4)
	-- ray gun
	add(m, "RayGrip", Vector3.new(0.15, 0.4, 0.2), Vector3.new(1.6, 0.95, -0.62), SUIT2)
	ball(m, "RayBody", 0.4, Vector3.new(1.6, 1.2, -0.75), SUIT2, METAL)
	add(m, "RayBarrel", Vector3.new(0.16, 0.16, 0.6), Vector3.new(1.6, 1.2, -1.15), SUIT)
	for _, z in ipairs({ -1.0, -1.2, -1.38 }) do add(m, "RayRing", Vector3.new(0.24, 0.24, 0.06), Vector3.new(1.6, 1.2, z), GLOW2, neon(GLOW2)) end
	ball(m, "RayTip", 0.2, Vector3.new(1.6, 1.2, -1.5), GLOW2, { Material = Enum.Material.Neon })
end

-- matching shoes / legs for the other ducks (after their outfit; the reworked outfits above do their own)
local LEGWEAR = {}
LEGWEAR.Rubber = function(m) paintLegs(m, nil, nil, { Material = Enum.Material.SmoothPlastic, Reflectance = 0.06 }) end
LEGWEAR.Mud = function(m)
	paintLegs(m, rgb(120, 82, 50), rgb(95, 62, 38))
	for _, s in ipairs({ -1, 1 }) do add(m, "MudSplat", Vector3.new(0.3, 0.05, 0.3), Vector3.new(s * 0.42 + 0.06, SOLE + 0.18, -0.2), rgb(85, 57, 35)) end
end
LEGWEAR.Bee = function(m) paintLegs(m, BLACK, BLACK) end
LEGWEAR.Mushroom = function(m) paintRole(m, "Leg", rgb(245, 238, 222)) end
LEGWEAR.Dummy = function(m)
	paintLegs(m, rgb(150, 110, 65), rgb(125, 90, 52), { Material = Enum.Material.Wood })
	for _, s in ipairs({ -1, 1 }) do add(m, "Rope", Vector3.new(0.34, 0.06, 0.34), Vector3.new(s * 0.42, 0.05, 0.2), rgb(200, 160, 100)) end
end
LEGWEAR.Miner = function(m)
	paintRole(m, "Leg", rgb(40, 80, 160))
	boots(m, rgb(95, 62, 35), -0.06, { sole = rgb(40, 40, 45), trim = rgb(60, 40, 22) })
end
LEGWEAR.Wizard = function(m)
	local PURPLE = rgb(100, 50, 170)
	paintRole(m, "Leg", rgb(70, 35, 125))
	boots(m, PURPLE, nil, { long = true })
	for _, s in ipairs({ -1, 1 }) do
		add(m, "ShoeCurl", Vector3.new(0.18, 0.2, 0.16), Vector3.new(s * 0.42, SOLE + 0.27, -0.7), PURPLE)
		ball(m, "ShoeBell", 0.14, Vector3.new(s * 0.42, SOLE + 0.42, -0.72), GOLD)
	end
end
LEGWEAR.Pirate = function(m)
	-- a wooden peg leg on the left, a tall black boot on the right
	for _, role in ipairs({ "Leg", "Foot" }) do
		for _, p in ipairs(roleParts(m, role)) do
			if m.Root.CFrame:PointToObjectSpace(p.Position).X < 0 then p.Transparency = 1 end
		end
	end
	add(m, "PegLeg", Vector3.new(0.2, 0.7, 0.2), Vector3.new(-0.42, -0.1, 0.2), BROWN, { Material = Enum.Material.Wood })
	add(m, "PegTip", Vector3.new(0.14, 0.12, 0.14), Vector3.new(-0.42, SOLE + 0.06, 0.2), rgb(70, 45, 25))
	add(m, "PegBand", Vector3.new(0.24, 0.06, 0.24), Vector3.new(-0.42, 0.12, 0.2), GOLD)
	boots(m, BLACK, 0.02, { sides = { 1 }, trim = rgb(110, 70, 40) })
end
LEGWEAR.Astronaut = function(m)
	paintRole(m, "Leg", rgb(240, 240, 245))
	boots(m, rgb(235, 235, 240), 0.0, { sole = rgb(120, 122, 130), trim = rgb(40, 90, 200) })
end
LEGWEAR.Chef = function(m)
	paintRole(m, "Leg", rgb(55, 55, 62))
	boots(m, WHITE, nil, { sole = rgb(40, 40, 45) })
end
LEGWEAR.Robot = function(m)
	paintLegs(m, rgb(150, 152, 162), rgb(85, 88, 98), { Material = Enum.Material.Metal })
	for _, s in ipairs({ -1, 1 }) do
		ball(m, "KneeJoint", 0.34, Vector3.new(s * 0.42, 0.0, 0.2), rgb(60, 62, 70), { Material = Enum.Material.Metal })
		add(m, "FootLight", Vector3.new(0.2, 0.06, 0.03), Vector3.new(s * 0.42, SOLE + 0.08, -0.495), rgb(60, 230, 255), neon(rgb(60, 230, 255)))
	end
end
LEGWEAR.Cowboy = function(m)
	boots(m, rgb(115, 68, 36), 0.05, { sole = rgb(60, 38, 22), trim = rgb(160, 105, 60) })
	for _, s in ipairs({ -1, 1 }) do
		add(m, "SpurStrap", Vector3.new(0.4, 0.05, 0.4), Vector3.new(s * 0.42, SOLE + 0.24, 0.2), rgb(60, 38, 22))
		add(m, "Spur", Vector3.new(0.04, 0.2, 0.2), CFrame.new(s * 0.42, SOLE + 0.22, 0.48) * CFrame.Angles(math.rad(45), 0, 0), GOLD)
	end
end
LEGWEAR.Farmer = function(m)
	paintRole(m, "Leg", rgb(60, 100, 170))
	boots(m, rgb(70, 125, 60), 0.0, { sole = rgb(40, 60, 35) })
end
LEGWEAR.Firefighter = function(m)
	paintRole(m, "Leg", rgb(45, 45, 55))
	boots(m, rgb(35, 35, 42), 0.05, { trim = rgb(215, 255, 90), sole = rgb(160, 25, 25) })
end
LEGWEAR.Police = function(m)
	paintRole(m, "Leg", rgb(30, 45, 95))
	boots(m, BLACK, nil, { sole = rgb(20, 20, 24) })
end
LEGWEAR.Doctor = function(m)
	paintRole(m, "Leg", rgb(70, 165, 165))
	boots(m, WHITE, nil, { sole = rgb(200, 205, 215) })
end
LEGWEAR.Painter = function(m)
	paintRole(m, "Leg", WHITE)
	boots(m, rgb(250, 250, 250), nil)
	local dots = { { -0.1, -0.3, rgb(230, 40, 40) }, { 0.12, -0.1, rgb(40, 110, 240) }, { 0.05, -0.42, rgb(255, 210, 30) } }
	for _, s in ipairs({ -1, 1 }) do
		for _, d in ipairs(dots) do add(m, "PaintDot", Vector3.new(0.12, 0.05, 0.12), Vector3.new(s * 0.42 + d[1] * s, SOLE + 0.245, d[2]), d[3]) end
	end
end
LEGWEAR.Detective = function(m)
	paintRole(m, "Leg", rgb(110, 105, 100))
	boots(m, rgb(95, 60, 35), nil, { long = true })
end
LEGWEAR.Clown = function(m)
	paintRole(m, "Leg", rgb(255, 220, 40))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "ClownShoe", Vector3.new(0.72, 0.28, 1.2), Vector3.new(s * 0.44, SOLE + 0.14, -0.35), RED)
		add(m, "ClownSole", Vector3.new(0.74, 0.06, 1.22), Vector3.new(s * 0.44, SOLE + 0.03, -0.35), WHITE)
		ball(m, "ClownPom", 0.16, Vector3.new(s * 0.44, SOLE + 0.3, -0.62), WHITE)
		for _, y in ipairs({ -0.15, 0.08 }) do add(m, "LegStripe", Vector3.new(0.32, 0.08, 0.32), Vector3.new(s * 0.42, y, 0.2), RED) end
	end
end
LEGWEAR.Rockstar = function(m)
	paintRole(m, "Leg", rgb(40, 40, 50))
	boots(m, BLACK, 0.05, { trim = SILVER, sole = rgb(15, 15, 18) })
end
LEGWEAR.Scuba = function(m)
	paintLegs(m, rgb(25, 40, 70), rgb(25, 40, 70))
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Flipper", Vector3.new(0.68, 0.08, 1.35), Vector3.new(s * 0.42, SOLE + 0.04, -0.45), rgb(0, 200, 210))
		add(m, "FlipperRib", Vector3.new(0.06, 0.1, 0.9), Vector3.new(s * 0.42, SOLE + 0.05, -0.65), rgb(0, 150, 160))
	end
end
LEGWEAR.Octopus = function(m) local c = colorsOf("Octopus"); paintLegs(m, c.primary, c.secondary) end
LEGWEAR.Viking = function(m)
	boots(m, rgb(120, 90, 60), 0.02, { trim = rgb(205, 185, 150) })
	for _, s in ipairs({ -1, 1 }) do
		bar(m, "BootStrap", Vector3.new(s * 0.42 - 0.17, -0.25, -0.005), Vector3.new(s * 0.42 + 0.17, -0.05, -0.005), 0.05, 0.03, rgb(60, 40, 25))
	end
end
LEGWEAR.Vampire = function(m)
	paintRole(m, "Leg", BLACK)
	boots(m, rgb(20, 20, 24), nil, { long = true, sole = rgb(150, 0, 25) })
end
LEGWEAR.Alien = function(m)
	boots(m, rgb(180, 185, 200), 0.0, { trim = rgb(200, 60, 255), trimOpts = neon(rgb(200, 60, 255)) })
end
LEGWEAR.Skeleton = function(m)
	local BONE, DARK = rgb(222, 214, 192), rgb(40, 38, 46)
	paintLegs(m, BONE, BONE)
	for _, s in ipairs({ -1, 1 }) do
		add(m, "Knee", Vector3.new(0.31, 0.04, 0.31), Vector3.new(s * 0.42, -0.02, 0.2), DARK)
		for _, dx in ipairs({ -0.09, 0.09 }) do add(m, "ToeGap", Vector3.new(0.03, 0.17, 0.2), Vector3.new(s * 0.42 + dx, SOLE + 0.08, -0.4), DARK) end
	end
end

-- Adds the clothes of an outfit to an UNSCALED DuckTemplate clone (call before ScaleTo).
function O.dress(m, key)
	local f = key and OUTFITS[key]
	if f then f(m) end
	local lw = key and LEGWEAR[key]
	if lw then lw(m) end
	if key then m:SetAttribute("Outfit", key) end
end

-- A complete duck of a level: colours from DuckConfig + its outfit. Used by the game and the gallery.
function O.buildLevel(level, cf, scale)
	local m = ReplicatedStorage.Assets.DuckTemplate:Clone()
	m.Name = "MiniDuck"
	Config.paintDuck(m, level)
	O.dress(m, Config.Levels[level].outfit)
	m:ScaleTo(scale or 1)
	m:PivotTo(cf)
	return m
end

function O.build(key, cf, scale)
	return O.buildLevel(Config.levelOfOutfit(key) or 1, cf, scale)
end

return O
