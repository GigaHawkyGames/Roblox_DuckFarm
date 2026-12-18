-- Duck Evolution - bouncing blocky arrows above YOUR island's buttons (built locally: nobody else sees them):
--   TRANSFORM  when the big duck can transform (12 ducks of its tier in the lake: Transform Pad.State = "ready")
--   INCUBATOR  (12-11) when the crate in the incubator is ready to collect (IncubateButton Pad.State = "ready")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local DARK = Color3.fromRGB(25, 20, 45)
local function makeArrow(name, text, color, gradA, gradB)
	local arrow = Instance.new("Model")
	arrow.Name = name
	local function block(bname, cls, size, y, rot)
		local p = Instance.new(cls)
		p.Name = bname; p.Size = size; p.Color = color; p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Studs
		p:SetAttribute("Y", y)
		p:SetAttribute("Rot", rot or CFrame.identity)
		p.Parent = arrow
		return p
	end
	-- (pointing down: a square shaft and a sharp 4-sided head made of 4 wedges meeting at the tip)
	local shaft = block("Shaft", "Part", Vector3.new(1.3, 2.6, 1.3), 2.5)
	local HW, HH = 1.9, 2.8 -- (half width, height of the head)
	for k = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(90 * k), 0) * CFrame.new(0, 0, -HW / 2) * CFrame.Angles(0, 0, math.pi)
		block("Head" .. k, "WedgePart", Vector3.new(k % 2 == 0 and 1.3 or 1.29, HH, HW), -HH / 2 + 1.2, rot)
	end
	arrow.PrimaryPart = shaft
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1; hl.OutlineColor = DARK; hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = arrow
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 60); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.AlwaysOnTop = false; bb.MaxDistance = 120
	bb.Adornee = shaft; bb.Parent = arrow
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.Font = Enum.Font.FredokaOne; t.TextScaled = true
	t.Text = text; t.TextColor3 = Color3.fromRGB(255, 255, 255); t.Parent = bb
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(gradA, gradB); g.Parent = t
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = DARK; st.Parent = t
	return arrow
end

local function myIsland() return workspace:FindFirstChild("PlayerIsland" .. tostring(player:GetAttribute("Plot") or 0)) end
local ARROWS = {
	{ -- TRANSFORM
		model = makeArrow("TransformArrow", "TRANSFORM!", Color3.fromRGB(255, 205, 30), Color3.fromRGB(255, 245, 150), Color3.fromRGB(255, 170, 20)),
		pad = function(isl) local b = isl:FindFirstChild("BuyButtons"); local tr = b and b:FindFirstChild("Transform"); return tr and tr:FindFirstChild("Pad") end,
		state = "ready", height = 5.5,
	},
	{ -- INCUBATOR: the crate is ready
		model = makeArrow("IncubatorArrow", "CRATE READY!", Color3.fromRGB(80, 225, 90), Color3.fromRGB(200, 255, 170), Color3.fromRGB(60, 200, 80)),
		pad = function(isl) local mz = isl:FindFirstChild("Machines"); local b = mz and mz:FindFirstChild("IncubateButton"); return b and b:FindFirstChild("Pad") end,
		state = "ready", height = 5.5,
	},
}

local t0 = os.clock()
RunService.RenderStepped:Connect(function()
	local isl = myIsland()
	local tt = os.clock() - t0
	for i, a in ipairs(ARROWS) do
		local pad = isl and a.pad(isl)
		local show = pad ~= nil and pad:GetAttribute("State") == a.state
		if not show then
			if a.model.Parent then a.model.Parent = nil end
		else
			if a.model.Parent ~= workspace then a.model.Parent = workspace end
			local bounce = math.abs(math.sin(tt * 3.2 + i)) * 1.4
			local top = pad.Position + Vector3.new(0, a.height + bounce, 0)
			local spin = CFrame.Angles(0, tt * 0.8, 0)
			for _, p in ipairs(a.model:GetChildren()) do
				if p:IsA("BasePart") then p.CFrame = CFrame.new(top + Vector3.new(0, p:GetAttribute("Y"), 0)) * spin * p:GetAttribute("Rot") end
			end
		end
	end
end)
