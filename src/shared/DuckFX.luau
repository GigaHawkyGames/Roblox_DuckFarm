-- Duck Evolution - DUCK / EGG EFFECTS (shared data + builders; the server adds them, they replicate)
-- Every duck type except the Original gets its own soft particles in its colour (keyed by its OUTFIT, so inserting new
-- tiers never mixes them up); from AURA_FROM (the Scuba Duck) up also a soft glow on the ground under it. Its eggs /
-- products (in the chutes and in the box) get a small version of the same particles.
local Config = require(script.Parent:WaitForChild("DuckConfig"))
local FX = {}
FX.MIN_TIER = 2 -- every duck except the Original
FX.AURA_TIER = Config.levelOfOutfit("Scuba") or 20 -- ground glow from here up

local function id(n) return "rbxassetid://" .. n end
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local c3 = Color3.fromRGB

-- per outfit: tex (particle), color (one colour or a list), style (rise / fall / float), light (colour),
-- glow (LightEmission 0..1), aura (flat glow texture under the duck, from AURA_TIER up)
FX.BY_OUTFIT = {
	Rubber = { tex = id(1053546634), color = c3(255, 255, 255), style = "float", light = c3(255, 240, 150), glow = 1 },           -- clean shine
	Mud = { tex = id(7216854591), color = c3(130, 95, 60), style = "rise", light = c3(160, 120, 80), glow = 0 },                     -- muddy puffs
	Bee = { tex = id(867619398), color = c3(255, 220, 60), style = "float", light = c3(255, 210, 60), glow = 0.6 },                   -- pollen
	Mushroom = { tex = id(7833655167), color = { c3(255, 120, 120), c3(255, 255, 255) }, style = "float", light = c3(255, 120, 120), glow = 0.4 }, -- spores
	Dummy = { tex = id(7451697448), color = c3(235, 205, 110), style = "fall", light = c3(235, 205, 110), glow = 0 },                 -- straw bits
	Goose = { tex = id(6324521395), color = c3(255, 255, 255), style = "rise", light = c3(255, 255, 255), glow = 0 },                 -- little puffs
	Chubby = { tex = id(243134865), color = c3(255, 140, 170), style = "float", light = c3(255, 150, 180), glow = 0.3 },              -- hearts
	Snowman = { tex = id(575880543), color = c3(225, 238, 255), style = "around", light = c3(200, 230, 255), glow = 0.1 },          -- snowflakes swirling around the body (12-11: was falling from above the head, too bright)
	Ninja = { tex = id(9248060680), color = c3(70, 60, 90), style = "rise", light = c3(150, 110, 200), glow = 0 },                   -- dark mist
	Miner = { tex = id(1084969783), color = c3(255, 170, 70), style = "rise", light = c3(255, 160, 70), glow = 1 },                   -- pickaxe sparks
	Wizard = { tex = id(1084970835), color = c3(190, 120, 255), style = "float", light = c3(180, 120, 255), glow = 1 },               -- magic
	Football = { tex = id(11583750711), color = c3(255, 255, 255), style = "float", light = c3(120, 230, 110), glow = 0.2 },          -- little balls
	Cactus = { tex = SPARK, color = { c3(255, 225, 130), c3(170, 230, 110) }, style = "rise", light = c3(255, 200, 100), glow = 0.4 }, -- desert sparkles (12-11: the old 'heat' texture showed grey squares)
	Pirate = { tex = id(242223105), color = c3(255, 245, 220), style = "float", light = c3(255, 210, 90), glow = 0 },                 -- skulls
	Skeleton = { tex = id(10717728332), color = c3(160, 255, 200), style = "float", light = c3(150, 255, 190), glow = 0.6 },          -- ghostly wisps
	Astronaut = { tex = id(1084976679), color = { c3(255, 255, 255), c3(150, 200, 255) }, style = "float", light = c3(130, 180, 255), glow = 1 }, -- star specks
	Chef = { tex = id(1084987899), color = c3(255, 255, 255), style = "rise", light = c3(255, 220, 150), glow = 0 },                  -- steam
	Robot = { tex = id(183390139), color = c3(170, 225, 255), style = "rise", light = c3(70, 230, 255), glow = 0.3 },                 -- gears
	Cowboy = { tex = id(1024781782), color = c3(215, 175, 115), style = "rise", light = c3(255, 205, 130), glow = 0 },                -- dust
	King = { tex = id(90801442894167), color = c3(255, 215, 70), style = "float", light = c3(255, 215, 90), glow = 0.5 },             -- crowns
	Farmer = { tex = id(289092576), color = { c3(140, 200, 80), c3(230, 210, 110) }, style = "fall", light = c3(170, 230, 110), glow = 0 }, -- leaves
	Firefighter = { tex = FIRE, color = { c3(255, 200, 80), c3(255, 90, 20) }, style = "rise", light = c3(255, 130, 50), glow = 1 },   -- flames
	Police = { tex = id(1084962479), color = { c3(255, 60, 60), c3(70, 120, 255) }, style = "float", light = c3(130, 130, 255), glow = 1 }, -- red / blue lights
	Doctor = { tex = id(1084966670), color = c3(120, 240, 200), style = "rise", light = c3(140, 255, 220), glow = 1 },                -- plus signs
	Painter = { tex = id(7016047535), color = { c3(255, 70, 70), c3(255, 210, 40), c3(70, 200, 90), c3(70, 140, 255) }, style = "float", light = c3(255, 160, 230), glow = 0.3 }, -- paint
	Detective = { tex = SMOKE, color = c3(170, 160, 150), style = "rise", light = c3(220, 200, 160), glow = 0 },                     -- pipe smoke
	Clown = { tex = SPARK, color = { c3(255, 70, 70), c3(255, 220, 40), c3(60, 120, 235), c3(90, 220, 110) }, style = "float", light = c3(255, 200, 80), glow = 0.6 }, -- confetti
	Mailbox = { tex = id(1084979589), color = c3(255, 255, 255), style = "float", light = c3(120, 170, 255), glow = 0.3 },            -- little letters
	Rockstar = { tex = id(15454710616), color = c3(255, 255, 255), style = "rise", light = c3(255, 80, 210), glow = 0 },              -- notes
	Scuba = { tex = id(1084987256), color = c3(200, 245, 255), style = "rise", light = c3(80, 210, 255), glow = 1, aura = id(1084965356) }, -- bubbles
	Octopus = { tex = id(7451831540), color = c3(150, 60, 200), style = "rise", light = c3(220, 100, 200), glow = 0.3, aura = id(1084999891) }, -- ink swirls
	Viking = { tex = id(243098098), color = c3(160, 215, 255), style = "float", light = c3(140, 190, 255), glow = 1, aura = id(1084996536) }, -- sparks of lightning
	Samurai = { tex = id(243344623), color = c3(255, 200, 225), style = "fall", light = c3(255, 160, 200), glow = 0.2, aura = id(1084982817) }, -- petals
	Knight = { tex = id(871125127), color = c3(215, 225, 245), style = "float", light = c3(170, 190, 255), glow = 0.8, aura = id(1084952073) }, -- diamonds
	Superhero = { tex = id(13768810492), color = c3(255, 225, 70), style = "float", light = c3(255, 210, 60), glow = 1, aura = id(1084955488) }, -- stars
	Vampire = { tex = id(18356613650), color = c3(60, 10, 20), style = "float", light = c3(255, 40, 70), glow = 0, aura = id(1084969997) },  -- bats
	Alien = { tex = id(10205180639), color = c3(130, 255, 130), style = "rise", light = c3(90, 255, 90), glow = 1, aura = id(105656535781351) }, -- green dots
	Frost = { tex = id(1865692546), color = c3(255, 255, 255), style = "fall", light = c3(170, 230, 255), glow = 1, aura = id(1084975295) }, -- snow
	Lava = { tex = id(85713311564743), color = c3(255, 255, 255), style = "rise", light = c3(255, 100, 20), glow = 0.4, aura = id(1084977655) }, -- flame
	Angel = { tex = id(242842525), color = c3(255, 255, 255), style = "fall", light = c3(255, 235, 170), glow = 0.3, aura = id(1084950842) }, -- feathers
	Dragon = { tex = id(10545078665), color = { c3(255, 210, 70), c3(255, 100, 30) }, style = "rise", light = c3(120, 255, 160), glow = 1, aura = id(6700009498) }, -- fire wisps
	Galaxy = { tex = id(18808384606), color = c3(255, 255, 255), style = "float", light = c3(170, 120, 255), glow = 1, aura = id(8187308066) }, -- portals
}
-- FX.LIST[level] (kept for older callers): the entry of that level's outfit
FX.LIST = {}
for level, info in ipairs(Config.Levels) do
	if level >= FX.MIN_TIER and info.outfit then FX.LIST[level] = FX.BY_OUTFIT[info.outfit] end
end
local TOP = math.max(FX.MIN_TIER + 1, #Config.Levels)

local function seq(c)
	if typeof(c) ~= "table" then return ColorSequence.new(c) end
	local k = {}
	for i, v in ipairs(c) do table.insert(k, ColorSequenceKeypoint.new((i - 1) / math.max(1, #c - 1), v)) end
	return ColorSequence.new(k)
end
local function ns(a, b) return NumberSequence.new(a, b) end
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(0.75, 0.1), NumberSequenceKeypoint.new(1, 1) })

local function emitter(parent, e, size, rate, life, speed)
	local p = Instance.new("ParticleEmitter")
	p.Name = "DuckFX"
	p.Texture = e.tex
	p.Color = seq(e.color)
	p.LightEmission = e.glow or 0.5
	p.Size = ns(size, size * 0.6)
	p.Transparency = FADE
	p.Lifetime = NumberRange.new(life, life * 1.5)
	p.Rate = rate
	p.Rotation = NumberRange.new(0, 360)
	p.RotSpeed = NumberRange.new(-40, 40)
	if e.style == "fall" then
		p.EmissionDirection = Enum.NormalId.Bottom
		p.Speed = NumberRange.new(speed * 0.5, speed)
		p.Acceleration = Vector3.new(0, -0.3, 0)
	elseif e.style == "float" then
		p.EmissionDirection = Enum.NormalId.Top
		p.Speed = NumberRange.new(speed * 0.2, speed * 0.5)
		p.SpreadAngle = Vector2.new(70, 70)
	else
		p.EmissionDirection = Enum.NormalId.Top
		p.Speed = NumberRange.new(speed * 0.6, speed)
		p.SpreadAngle = Vector2.new(25, 25)
	end
	p.Parent = parent
	return p
end

local function light(parent, color, brightness, range)
	local l = Instance.new("PointLight")
	l.Name = "DuckFXLight"
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = parent
	return l
end

-- duck model (server, after it is dressed and scaled)
function FX.applyDuck(model, level)
	local e = FX.LIST[level]
	-- on the visible Body part: emitters on the tiny invisible Root (the PrimaryPart) are not drawn
	local body = model:FindFirstChild("Body") or model.PrimaryPart
	if not e or not body then return end
	local _, size = model:GetBoundingBox()
	local k = (level - FX.MIN_TIER) / (TOP - FX.MIN_TIER) -- 0 at the first tier .. 1 at the last tier: stronger later
	-- particles big enough to read on a 3-4 stud duck
	local s = math.max(0.9, size.X * 0.3) * (1 + k * 0.3)
	-- emitted from points around the duck (not from inside the Body part, which hid them):
	-- "fall" from above the head, the others from around the middle of the duck
	local cf0, size0 = model:GetBoundingBox()
	if e.style == "around" then
		-- (12-11) gently drifting AROUND the body: emitted from the surface of the Body part, slow, soft, small
		local p = emitter(body, e, s * 0.5, 5 + k * 3, 1.8, 0.5)
		p.Shape = Enum.ParticleEmitterShape.Sphere
		p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		p.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		p.EmissionDirection = Enum.NormalId.Top
		p.Speed = NumberRange.new(0.15, 0.45)
		p.SpreadAngle = Vector2.new(180, 180)
		p.Acceleration = Vector3.new(0, -0.25, 0)
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		return
	end
	local at = Instance.new("Attachment")
	at.Name = "DuckFXAt"
	at.Parent = body
	at.WorldPosition = cf0.Position + Vector3.new(0, e.style == "fall" and size0.Y * 0.75 or size0.Y * 0.2, 0)
	local em = emitter(at, e, s, 3.5 + k * 3, 2, 1.6 + k * 0.8)
em.SpreadAngle = Vector2.new(math.max(em.SpreadAngle.X, 40), math.max(em.SpreadAngle.Y, 40))
	-- (no glow halo behind the duck: it looked like blinking white fog)
	-- (no PointLight: many lit ducks next to each other washed the whole scene out white; the glow is the aura)
	if e.aura and level >= FX.AURA_TIER then
		local a = Instance.new("Attachment")
		a.Name = "DuckFXAura"
		a.Parent = body
		local bottom = model:GetBoundingBox().Position.Y - size.Y / 2 + 0.08 -- just above the feet
		a.WorldPosition = Vector3.new(body.Position.X, bottom, body.Position.Z)
		local p = Instance.new("ParticleEmitter")
		p.Name = "DuckFXAura"
		p.Texture = e.aura
		p.Color = seq(e.light)
		p.LightEmission = 1
		p.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		p.EmissionDirection = Enum.NormalId.Top
		p.Speed = NumberRange.new(0.01)
		p.Size = ns(size.X * 1.1, size.X * 1.7)
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		p.Lifetime = NumberRange.new(2.2)
		p.Rate = 0.9
		p.Rotation = NumberRange.new(0, 360)
		p.RotSpeed = NumberRange.new(25)
		p.LockedToPart = true
		p.Parent = a
	end
end

-- egg model (chute egg or box egg): a small version of its duck's particles
function FX.applyEgg(model, level)
	local e = FX.LIST[level]
	local shell = model.PrimaryPart
	if not e or not shell then return end
	local k = (level - FX.MIN_TIER) / (TOP - FX.MIN_TIER)
	local at = Instance.new("Attachment")
	at.Name = "DuckFXAt"
	at.Position = Vector3.new(0, shell.Size.Y * 0.55, 0)
	at.Parent = shell
	emitter(at, e, math.max(0.35, shell.Size.X * 0.4), 1.5 + k * 1.5, 1.3, 0.7)
	-- (no light on eggs: there can be dozens of them in one box)
end

return FX
