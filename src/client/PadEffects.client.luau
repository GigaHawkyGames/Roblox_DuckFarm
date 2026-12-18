-- PadEffects (12-10): when the player DEPOSITS eggs or COLLECTS cash (Remotes.PadFX from the server), eggs / coins
-- burst out around the player with a few sparks and a soft ground flash, hang in the air for a moment and then fly
-- into the player. Visual only (this client).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local COUNT = 10           -- coins per COLLECT burst
local SPARKS = 7           -- sparks with the coins
local DEPOSIT_SPARKS = 16  -- DEPOSIT: only sparkles (no eggs): glowing bits + a burst of star sparkles
local DEPOSIT_STARS = 45
local BURST, HOLD, FLY = 0.38, 0.22, 0.4

local folder = Instance.new("Folder")
folder.Name = "PadEffects"
folder.Parent = workspace

local items, sparks, flashes = {}, {}, {}

local function basePart(size, color, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local EGG_COLORS = { Color3.fromRGB(255, 248, 232), Color3.fromRGB(255, 236, 200), Color3.fromRGB(250, 250, 255), Color3.fromRGB(255, 215, 90) }
local COIN_TEMPLATE = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("CoinMini") -- the game's 3D coin (rim, orange centre, $)
local EGG_SIZE, COIN_SIZE = Vector3.new(0.75, 0.95, 0.75), COIN_TEMPLATE.Size * 1.25

local function makeItem(kind)
	if kind == "collect" then
		local p = COIN_TEMPLATE:Clone()
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Size = COIN_SIZE
		return p, nil
	end
	local p = basePart(EGG_SIZE, EGG_COLORS[math.random(#EGG_COLORS)])
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p, mesh
end

local function setScale(it, s)
	if it.mesh then it.mesh.Scale = Vector3.new(s, s, s) else it.part.Size = COIN_SIZE * s end
end

local function burst(kind)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local now = os.clock()
	local origin = root.Position - Vector3.new(0, 2.3, 0)
	local glow = kind == "collect" and Color3.fromRGB(255, 215, 60) or Color3.fromRGB(255, 245, 210)
	-- coins (COLLECT only)
	for i = 1, (kind == "collect") and COUNT or 0 do
		local a = (i / COUNT) * math.pi * 2 + (math.random() - 0.5) * 0.6
		local r = 3 + math.random() * 1.6
		local part, mesh = makeItem(kind)
		part.Transparency = 1
		part.CFrame = CFrame.new(origin)
		part.Parent = folder
		local it = {
			part = part, mesh = mesh, kind = kind, root = root,
			t0 = now + (i - 1) * 0.02,
			from = origin,
			out = origin + Vector3.new(math.cos(a) * r, 1.3 + math.random() * 1.7, math.sin(a) * r),
			spin = math.random() * math.pi * 2, phase = math.random() * 6,
		}
		setScale(it, 0.3)
		table.insert(items, it)
	end
	-- a few sparks
	local big = kind == "deposit"
	for _ = 1, big and DEPOSIT_SPARKS or SPARKS do
		local sz = big and (0.45 + math.random() * 0.3) or 0.22
		local p = basePart(Vector3.new(sz, sz, sz), (math.random() < 0.5) and glow or Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
		local dir = Vector3.new(math.random() - 0.5, 0.6 + math.random() * 0.8, math.random() - 0.5).Unit
		p.CFrame = CFrame.new(origin + Vector3.new(0, 0.6, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45))
		p.Parent = folder
		table.insert(sparks, { part = p, t0 = now + (big and math.random() * 0.15 or 0), from = p.Position, vel = dir * (big and (5 + math.random() * 5) or (7 + math.random() * 5)), size = sz, life = big and 0.9 or 0.5 })
	end
	-- DEPOSIT: a burst of real star sparkles (particles)
	if big then
		local holder = basePart(Vector3.new(0.2, 0.2, 0.2), glow)
		holder.Transparency = 1
		holder.CFrame = CFrame.new(origin + Vector3.new(0, 1.2, 0))
		holder.Parent = folder
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 200, 60))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.25, 1.3), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0, 0.3)
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Speed = NumberRange.new(7, 15)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 4
		e.Acceleration = Vector3.new(0, 3, 0)
		e.RotSpeed = NumberRange.new(-200, 200)
		e.Rotation = NumberRange.new(0, 360)
		e.Rate = 0
		e.Parent = holder
		e:Emit(DEPOSIT_STARS)
		task.delay(1.5, function() holder:Destroy() end)
	end
	-- (12-10: no ground circle any more)
end

Remotes:WaitForChild("PadFX").OnClientEvent:Connect(function(kind)
	if kind == "deposit" or kind == "collect" then burst(kind) end
end)

local function easeOut(a) return 1 - (1 - a) ^ 3 end

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	-- eggs / coins: burst out -> hang -> fly into the player
	for k = #items, 1, -1 do
		local it = items[k]
		local t = now - it.t0
		local p = it.part
		if not it.root.Parent or t > BURST + HOLD + FLY then
			p:Destroy()
			table.remove(items, k)
		elseif t >= 0 then
			p.Transparency = 0
			local pos, s
			if t < BURST then
				local a = t / BURST
				pos = it.from:Lerp(it.out, easeOut(a)) + Vector3.new(0, math.sin(a * math.pi) * 0.9, 0)
				s = 0.3 + 0.7 * easeOut(a)
			elseif t < BURST + HOLD then
				pos = it.out + Vector3.new(0, math.sin((t - BURST) * 14 + it.phase) * 0.12, 0)
				s = 1
			else
				local a = (t - BURST - HOLD) / FLY
				pos = it.out:Lerp(it.root.Position, a * a)
				s = 1 - 0.65 * a
			end
			setScale(it, s)
			local spin = it.spin + t * (it.kind == "collect" and 9 or 3)
			local wobble = it.kind == "collect" and CFrame.identity or CFrame.Angles(math.sin(t * 8 + it.phase) * 0.25, 0, 0)
			p.CFrame = CFrame.new(pos) * CFrame.Angles(0, spin, 0) * wobble
		end
	end
	-- sparks: fly out, slow down, fade
	for k = #sparks, 1, -1 do
		local s = sparks[k]
		local t = now - s.t0
		if t > s.life then
			s.part:Destroy()
			table.remove(sparks, k)
		elseif t < 0 then
			s.part.Transparency = 1
		else
			local pos = s.from + s.vel * t + Vector3.new(0, -9 * t * t, 0)
			s.part.CFrame = CFrame.new(pos) * CFrame.Angles(t * 10, t * 7, 0)
			s.part.Transparency = (t / s.life) ^ 1.5
			s.part.Size = Vector3.new(s.size, s.size, s.size) * (1 - 0.8 * t / s.life)
		end
	end
	-- ground flash: grows and fades
	for k = #flashes, 1, -1 do
		local f = flashes[k]
		local t = now - f.t0
		if t > 0.45 then
			f.part:Destroy()
			table.remove(flashes, k)
		else
			local d = 1 + 8 * easeOut(t / 0.45)
			f.part.Size = Vector3.new(0.05, d, d)
			f.part.Transparency = 0.4 + 0.6 * (t / 0.45)
		end
	end
end)
