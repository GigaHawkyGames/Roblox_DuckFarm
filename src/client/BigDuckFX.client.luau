-- BIG DUCK FX (REWORK 12-12, client, visual only): Remotes.BigDuckFX("transform", newTier, absorbed) - glowing orbs fly
-- from the small spots into the big duck, then a light ring and sparkles burst around it. ("rebirth": a bigger burst.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DuckConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function myIsland() return workspace:FindFirstChild("PlayerIsland" .. tostring(player:GetAttribute("Plot") or 0)) end
local function part(props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do p[k] = v end
	p.Parent = workspace
	return p
end
local function sparkles(at, color, n, speed)
	local holder = part({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(at) })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Enabled = false
	e.Parent = holder
	e:Emit(n)
	Debris:AddItem(holder, 2)
end
local function ring(at, color, size, time)
	local r = part({ Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.15, Size = Vector3.new(0.2, 2, 2), CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)) })
	TweenService:Create(r, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, size, size), Transparency = 1 }):Play()
	Debris:AddItem(r, time + 0.1)
end

Remotes:WaitForChild("BigDuckFX").OnClientEvent:Connect(function(kind, tier)
	local isl = myIsland()
	if not isl then return end
	local pads = isl:FindFirstChild("Lake") and isl.Lake:FindFirstChild("Slots")
	if not pads then return end
	-- the big duck's spot: the middle of its 4 lily pads
	local c, n = Vector3.zero, 0
	for _, idx in ipairs(Config.CENTRAL_PADS) do
		local p = pads:FindFirstChild(string.format("Slot%02d", idx))
		if p then c += p.Position; n += 1 end
	end
	if n == 0 then return end
	c = c / n + Vector3.new(0, 4, 0)
	local color = Config.Levels[math.clamp(tonumber(tier) or 1, 1, #Config.Levels)].primary
	if kind == "transform" then
		-- orbs from the small spots (and the waiting spots) into the big duck
		local from = {}
		for _, p in ipairs(pads:GetChildren()) do
			local o = p:GetAttribute("UnlockOrder")
			local idx = p:GetAttribute("SlotIndex")
			local wait = table.find(Config.WAIT_PADS, idx) ~= nil
			if (o and o <= Config.SMALL_SLOTS) or wait then table.insert(from, p.Position + Vector3.new(0, 2, 0)) end
		end
		for i, pos in ipairs(from) do
			local orb = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Color = Color3.fromRGB(255, 230, 120), CFrame = CFrame.new(pos) })
			local a0 = Instance.new("Attachment", orb); a0.Position = Vector3.new(0, 0.5, 0)
			local a1 = Instance.new("Attachment", orb); a1.Position = Vector3.new(0, -0.5, 0)
			local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.35; tr.LightEmission = 1
			tr.Color = ColorSequence.new(Color3.fromRGB(255, 240, 160)); tr.Transparency = NumberSequence.new(0.1, 1); tr.Parent = orb
			local t = 0.55 + (i % 4) * 0.06
			local mid = pos:Lerp(c, 0.5) + Vector3.new(0, 6, 0)
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < t do
					local a = (os.clock() - t0) / t
					local p1 = pos:Lerp(mid, a)
					local p2 = mid:Lerp(c, a)
					orb.CFrame = CFrame.new(p1:Lerp(p2, a))
					task.wait()
				end
				orb:Destroy()
			end)
		end
		task.wait(0.75)
		ring(c - Vector3.new(0, 3.2, 0), color:Lerp(Color3.new(1, 1, 1), 0.3), 34, 0.8)
		ring(c - Vector3.new(0, 3.2, 0), Color3.fromRGB(255, 225, 90), 22, 0.6)
		sparkles(c, color, 70, 22)
	elseif kind == "rebirth" then
		ring(c - Vector3.new(0, 3.2, 0), Color3.fromRGB(200, 120, 255), 60, 1.1)
		ring(c - Vector3.new(0, 3.2, 0), Color3.fromRGB(255, 225, 90), 40, 0.9)
		sparkles(c, Color3.fromRGB(200, 140, 255), 110, 30)
	end
end)
