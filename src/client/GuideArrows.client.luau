-- GuideArrows (12-10): a short guide for NEW players. The server sets the player attribute GuideStep:
--   1 = buy a duck, 2 = pick up eggs in the egg box, 3 = deposit them, 4 = collect the cash, 5 = done.
--   (12-12 b) The FIRST time the lake is ready to TRANSFORM (server attribute TransformGuide), the same arrows lead to
--   the TRANSFORM button, once.
-- Glowing chevrons slide along the ground from the player to the next target, a big arrow bounces above the target
-- with a pulsing ring under it, and a hint shows at the top of the screen. Visual only (this client).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer

local DONE = 5
local SPACING = 2.4      -- studs between two chevrons
local SPEED = 5          -- studs per second the chevrons slide towards the target
local MAX_CHEVRONS = 45

local function child(inst, ...)
	for _, name in ipairs({ ... }) do
		inst = inst and inst:FindFirstChild(name)
	end
	return inst
end

local STEPS = {
	{ title = "Buy your first duck!", color = Color3.fromRGB(255, 215, 50), find = function(isl) return child(isl, "BuyButtons", "Buy1", "Pad") end },
	{ title = "Pick up the eggs in the egg box!", color = Color3.fromRGB(255, 240, 200), find = function(isl) return child(isl, "Lake", "Collector", "Center") end },
	{ title = "Deposit your eggs!", color = Color3.fromRGB(90, 255, 120), find = function(isl) return child(isl, "ShopButtons", "DepositButton", "Pad") end },
	{ title = "Collect your cash!", color = Color3.fromRGB(255, 200, 40), find = function(isl) return child(isl, "Processor", "CollectButton", "Pad") end },
}

-- the FIRST crate a player picks up: arrows to the incubator (server attribute CrateGuide), shown before the steps
local CRATE = { title = "Take the crate to the Incubator!", color = Color3.fromRGB(200, 120, 255), find = function(isl) return child(isl, "Machines", "IncubateButton", "Pad") end }
-- the FIRST TRANSFORM (12-12 b)
local TRANSFORM = { title = "Your lake is full! TRANSFORM your big duck!", color = Color3.fromRGB(255, 205, 30), find = function(isl) return child(isl, "BuyButtons", "Transform", "Pad") end }
local function currentInfo()
	if player:GetAttribute("CrateGuide") == true then return CRATE, "crate" end
	if player:GetAttribute("TransformGuide") == true then return TRANSFORM, "transform" end
	local step = player:GetAttribute("GuideStep")
	return (type(step) == "number" and STEPS[step]) or nil, step
end

local folder = Instance.new("Folder")
folder.Name = "GuideArrows"
folder.Parent = workspace

local function neonPart(size, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Size = size
	p.Color = color
	p.Parent = folder
	return p
end

-- one chevron ">" lying flat on the ground (two bars meeting at the tip, pointing along -Z)
local ARM_L = CFrame.new(-0.4, 0, -0.15) * CFrame.Angles(0, math.atan2(-0.8, 0.9), 0)
local ARM_R = CFrame.new(0.4, 0, -0.15) * CFrame.Angles(0, math.atan2(0.8, 0.9), 0)
local chevrons = {}
local function getChevron(i)
	local c = chevrons[i]
	if not c then
		c = { neonPart(Vector3.new(0.34, 0.1, 1.25), Color3.new(1, 1, 1)), neonPart(Vector3.new(0.34, 0.1, 1.25), Color3.new(1, 1, 1)) }
		chevrons[i] = c
	end
	return c
end
local function hideChevrons(from)
	for i = from, #chevrons do
		for _, p in ipairs(chevrons[i]) do p.Transparency = 1 end
	end
end

-- target marker: a big arrow pointing down (bouncing, turning) + a pulsing ring on the ground
local marker = {
	shaft = neonPart(Vector3.new(0.5, 1.4, 0.5), Color3.new(1, 1, 1)),
	l = neonPart(Vector3.new(0.5, 1.3, 0.5), Color3.new(1, 1, 1)),
	r = neonPart(Vector3.new(0.5, 1.3, 0.5), Color3.new(1, 1, 1)),
}
local function showMarker(on)
	for _, p in pairs(marker) do p.Transparency = on and 0 or 1 end
end
showMarker(false)

-- hint at the top of the screen
local gui = Instance.new("ScreenGui")
gui.Name = "GuideHint"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")
do -- (12-11) the same scale as the HUD on every screen (big PC monitors too)
	local sc = Instance.new("UIScale")
	sc.Parent = gui
	local SC = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DuckConfig"))
	local function fitG() sc.Scale = SC.hudScale(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) end
	fitG()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitG)
end
local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 0)
box.Position = UDim2.new(0.5, 0, 0, 166) -- (below the HOME button and the production info)
box.Size = UDim2.fromOffset(440, 74)
box.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
box.BackgroundTransparency = 0.25
box.Visible = false
box.Parent = gui
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 14)
local boxStroke = Instance.new("UIStroke", box)
boxStroke.Thickness = 3
local boxScale = Instance.new("UIScale", box)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local function text(props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in pairs(props) do t[k] = v end
	local s = Instance.new("UIStroke", t)
	s.Thickness = 2
	s.Color = Color3.new(0, 0, 0)
	t.Parent = box
	return t
end
local stepText = text({ Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -32, 0, 22) })
local titleText = text({ Position = UDim2.fromOffset(16, 28), Size = UDim2.new(1, -32, 0, 38) })

local currentStep
-- (12-12 e) "TUTORIAL COMPLETE" is ALWAYS shown when step 4 is done, even if the crate / TRANSFORM hint becomes active at
-- the same moment: it stays 3.5 s and only then the next hint (if any) appears
local lastGuideNum = player:GetAttribute("GuideStep")
local completeUntil = 0
local refreshHint
refreshHint = function()
	local gs = player:GetAttribute("GuideStep")
	if type(gs) == "number" and gs >= DONE and type(lastGuideNum) == "number" and lastGuideNum < DONE then
		lastGuideNum = gs
		currentStep = "complete"
		completeUntil = os.clock() + 3.5
		box.Visible = true
		stepText.Text = "TUTORIAL COMPLETE"
		stepText.TextColor3 = Color3.fromRGB(90, 255, 120)
		titleText.Text = "Great job! Have fun with your ducks!"
		boxStroke.Color = Color3.fromRGB(90, 255, 120)
		boxScale.Scale = 0.6
		TweenService:Create(boxScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(3.6, function()
			if currentStep == "complete" then currentStep = nil; refreshHint() end
		end)
		return
	end
	if type(gs) == "number" then lastGuideNum = gs end
	if currentStep == "complete" and os.clock() < completeUntil then return end -- (the message is still showing)
	local _, key = currentInfo()
	local step = (key == "crate" or key == "transform") and key or gs
	if step == currentStep then return end
	currentStep = step
	local info = (step == "crate") and CRATE or (step == "transform") and TRANSFORM or (type(step) == "number" and STEPS[step])
	if info then
		box.Visible = true
		stepText.Text = (step == "crate") and "NEW: MYSTERY CRATE" or (step == "transform") and "NEW: TRANSFORM" or ("STEP " .. step .. " / " .. #STEPS)
		stepText.TextColor3 = info.color
		titleText.Text = info.count and info.count() or info.title
		boxStroke.Color = info.color
		boxScale.Scale = 0.6
		TweenService:Create(boxScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	else
		box.Visible = false
	end
end
player:GetAttributeChangedSignal("GuideStep"):Connect(refreshHint)
player:GetAttributeChangedSignal("CrateGuide"):Connect(refreshHint)
player:GetAttributeChangedSignal("TransformGuide"):Connect(refreshHint)
refreshHint()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundY(x, z, fallback)
	local list = { folder }
	if player.Character then table.insert(list, player.Character) end
	rayParams.FilterDescendantsInstances = list
	local hit = workspace:Raycast(Vector3.new(x, fallback + 8, z), Vector3.new(0, -20, 0), rayParams)
	return hit and hit.Position.Y or fallback
end

RunService.RenderStepped:Connect(function()
	local info = currentInfo()
	local island = workspace:FindFirstChild("PlayerIsland" .. tostring(player:GetAttribute("Plot") or 0))
	local target = info and island and info.find(island)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (target and root) then
		hideChevrons(1)
		showMarker(false)
		return
	end
	local t = os.clock()
	local color = info.color
	local pulse = 0.5 + 0.5 * math.sin(t * 5)
	local goal = target.Position
	local feet = root.Position - Vector3.new(0, 3, 0)
	local flat = Vector3.new(goal.X - feet.X, 0, goal.Z - feet.Z)
	local dist = flat.Magnitude
	-- chevrons from the player to the target, sliding forward
	local used = 0
	if dist > 4 then
		local dir = flat.Unit
		local startD, endD = 2.2, dist - 2.6
		local offset = (t * SPEED) % SPACING
		local d = startD + offset
		while d < endD and used < MAX_CHEVRONS do
			used += 1
			local x, z = feet.X + dir.X * d, feet.Z + dir.Z * d
			local pos = Vector3.new(x, groundY(x, z, feet.Y) + 0.12, z)
			local cf = CFrame.lookAt(pos, pos + dir)
			-- fade in near the player and out near the target; a wave of brightness runs along the line
			local fade = math.clamp((d - startD) / 2, 0, 1) * math.clamp((endD - d) / 2, 0, 1)
			local wave = 0.5 + 0.5 * math.sin(t * 6 - d * 0.6)
			local c = getChevron(used)
			c[1].CFrame = cf * ARM_L
			c[2].CFrame = cf * ARM_R
			for _, p in ipairs(c) do
				p.Color = color:Lerp(Color3.new(1, 1, 1), wave * 0.35)
				p.Transparency = 1 - fade * (0.55 + 0.45 * wave)
			end
			d += SPACING
		end
	end
	hideChevrons(used + 1)
	-- marker above the target
	showMarker(true)
	local gy = groundY(goal.X, goal.Z, goal.Y)
	local top = Vector3.new(goal.X, gy + 4.6 + math.sin(t * 4) * 0.45, goal.Z)
	local spin = CFrame.new(top) * CFrame.Angles(0, t * 1.5, 0)
	marker.shaft.CFrame = spin * CFrame.new(0, 0.9, 0)
	marker.l.CFrame = spin * CFrame.new(-0.36, -0.15, 0) * CFrame.Angles(0, 0, math.rad(40))
	marker.r.CFrame = spin * CFrame.new(0.36, -0.15, 0) * CFrame.Angles(0, 0, math.rad(-40))
	for name, p in pairs(marker) do
		p.Color = color
		p.Transparency = 0
	end
end)
