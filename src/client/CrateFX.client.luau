-- Duck Evolution - crate effects (client only, visual)
-- Moves the crates tagged "CrateFX" that are in the workspace and near the camera:
--   (the crates themselves never move: moving them broke them while streaming)
--   FXRing: spins its ring of glowing cubes
--   FXPulse: its light breathes                     FXSiren: its light alternates red / blue (police)
-- The particles are in the models already. Nothing here changes the game state.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RANGE = 90
local STEP = 1 / 30
local RED, BLUE = Color3.fromRGB(255, 50, 50), Color3.fromRGB(60, 120, 255)

local crates = {}
local function add(m)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) or crates[m] then return end
	local ring = m:FindFirstChild("FXRing")
	local core = m.PrimaryPart
	local base = m:GetPivot()
	crates[m] = {
		base = base,
		ring = ring,
		ringRel = ring and base:ToObjectSpace(ring:GetPivot()),
		light = core and core:FindFirstChild("FXLight"),
		light0 = core and core:FindFirstChild("FXLight") and core.FXLight.Brightness or 0.7,
		phase = math.random() * 6,
		pulse = m:GetAttribute("FXPulse"),
		siren = m:GetAttribute("FXSiren"),
	}
end
for _, m in ipairs(CollectionService:GetTagged("CrateFX")) do add(m) end
CollectionService:GetInstanceAddedSignal("CrateFX"):Connect(function(m) task.defer(add, m) end)
CollectionService:GetInstanceRemovedSignal("CrateFX"):Connect(function(m) crates[m] = nil end)

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < STEP then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	for m, c in pairs(crates) do
		if not m.Parent then crates[m] = nil; continue end
		if (c.base.Position - camPos).Magnitude > RANGE then continue end
		-- parts may arrive a little after the model (replication): look them up until found
		if not c.light then
			local core = m.PrimaryPart or m:FindFirstChild("Core")
			c.light = core and core:FindFirstChild("FXLight")
			if c.light then c.light0 = c.light.Brightness end
		end
		if not c.ring or #c.ring:GetChildren() < 12 then
			c.ring = m:FindFirstChild("FXRing")
			if c.ring and #c.ring:GetChildren() < 12 then c.ring = nil end
			if c.ring then c.ringRel = c.base:ToObjectSpace(c.ring:GetPivot()) end
		end
		local pivot = c.base
		if c.ring and c.ring.Parent then
			c.ring:PivotTo(pivot * c.ringRel * CFrame.Angles(0, t * 1.3, 0))
		end
		if c.light then
			if c.siren then
				local on = math.floor(t * 2.5) % 2 == 0
				c.light.Color = on and RED or BLUE
				c.light.Brightness = c.light0 * 1.6
			elseif c.pulse then
				c.light.Brightness = c.light0 * (0.6 + 0.5 * (math.sin(t * 2.2 + c.phase) * 0.5 + 0.5))
			end
		end
	end
end)

-- Glow: each crate has a Highlight "FXGlow" (off by default). Roblox draws at most 31 Highlights at once,
-- so only the nearest GLOW_MAX crates within GLOW_RANGE glow. Checked twice a second.
local GLOW_MAX, GLOW_RANGE = 24, 120
task.spawn(function()
	while true do
		task.wait(0.5)
		local cam = workspace.CurrentCamera
		if cam then
			local camPos = cam.CFrame.Position
			local list = {}
			for m, c in pairs(crates) do
				local g = m.Parent and m:FindFirstChild("FXGlow")
				if g then
					local d = (c.base.Position - camPos).Magnitude
					table.insert(list, { g = g, d = d })
				end
			end
			table.sort(list, function(a, b) return a.d < b.d end)
			for i, e in ipairs(list) do
				local on = i <= GLOW_MAX and e.d <= GLOW_RANGE
				if e.g.Enabled ~= on then e.g.Enabled = on end
			end
		end
	end
end)
