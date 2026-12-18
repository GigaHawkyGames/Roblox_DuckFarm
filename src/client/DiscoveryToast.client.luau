-- Duck Evolution - "DISCOVERED <duck>" notification (client, visual only)
-- When a duck type is discovered for the first time (it goes into the Duck Index), a message appears
-- under "Your Ducks lay ...": the duck (3D) starts as a black silhouette and fades into its colours, and the
-- text is written letter by letter from left to right; it also disappears letter by letter, left to right.
-- Source: the player attribute Discovered (set by the server). Several discoveries are shown one after another.
local Players = game:GetService("Players")
-- HUD scale: the same rule as MainUI (phones / tablets get a bigger HUD)
local function hudScaleFor(vp) -- (the same scale as MainUI on every device)
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DuckConfig")).hudScale(vp) -- (12-11: one shared rule)
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local DuckConfig = require(ReplicatedStorage.Shared:WaitForChild("DuckConfig"))
local DuckOutfits = require(ReplicatedStorage.Shared:WaitForChild("DuckOutfits"))
local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local GOLD = Color3.fromRGB(255, 215, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "DiscoveryToast"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 7
gui.Parent = player:WaitForChild("PlayerGui")
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui
local function fit() -- same rule as the HUD (MainUI)
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	uiScale.Scale = hudScaleFor(vp)
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- under "Your Ducks lay ..." (HUD y 88) and the boosts row (y 120)
local holder = Instance.new("Frame")
holder.Name = "Toast"
holder.BackgroundTransparency = 1
holder.AnchorPoint = Vector2.new(0.5, 0)
holder.Position = UDim2.new(0.5, 0, 0, 152)
holder.Size = UDim2.fromOffset(0, 70)
holder.AutomaticSize = Enum.AutomaticSize.X
holder.Visible = false
holder.Parent = gui
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 0)
list.Parent = holder

local function play(level)
	for _, c in ipairs(holder:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	-- the duck: black silhouette first
	local vf = Instance.new("ViewportFrame")
	vf.BackgroundTransparency = 1
	vf.Size = UDim2.fromOffset(70, 70)
	vf.LayoutOrder = 0
	vf.Ambient = Color3.fromRGB(200, 200, 200)
	vf.LightColor = WHITE
	vf.LightDirection = Vector3.new(-0.5, -1, -0.7)
	vf.ImageColor3 = BLACK
	vf.ImageTransparency = 1
	vf.Parent = holder
	local ok, m = pcall(DuckOutfits.buildLevel, level, CFrame.Angles(0, math.rad(200), 0), 1)
	if ok and m then
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m.Parent = vf
		local cf, sz = m:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.1, 1) * ((sz.Magnitude * 0.5) / math.tan(math.rad(15)) * 0.85), cf.Position)
		cam.Parent = vf
		vf.CurrentCamera = cam
	end
	local gap = Instance.new("Frame")
	gap.BackgroundTransparency = 1
	gap.Size = UDim2.fromOffset(12, 10)
	gap.LayoutOrder = 1
	gap.Parent = holder
	-- the letters (one label each, so they can appear / disappear one by one)
	local letters = {}
	local function addText(text, color, size)
		for _, ch in utf8.codes(text) do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.FontFace = FONT
			t.TextSize = size
			t.TextColor3 = color
			t.TextTransparency = 1
			t.Text = utf8.char(ch)
			t.AutomaticSize = Enum.AutomaticSize.X
			t.Size = UDim2.fromOffset(ch == 32 and 10 or 0, 44)
			t.LayoutOrder = 2 + #letters
			local st = Instance.new("UIStroke")
			st.Thickness = 3
			st.Color = BLACK
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.Transparency = 1
			st.Parent = t
			local sc = Instance.new("UIScale")
			sc.Parent = t
			t.Parent = holder
			table.insert(letters, t)
		end
	end
	addText("DISCOVERED ", WHITE, 30)
	addText(DuckConfig.Levels[level].name .. "!", GOLD, 34)
	holder.Visible = true
	TweenService:Create(vf, TweenInfo.new(0.25), { ImageTransparency = 0 }):Play()
	-- write: left to right
	for _, t in ipairs(letters) do
		t.TextTransparency = 0
		t.UIStroke.Transparency = 0
		t.UIScale.Scale = 1.5
		TweenService:Create(t.UIScale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.wait(0.035)
	end
	-- the duck fades from black into its colours
	TweenService:Create(vf, TweenInfo.new(1.1, Enum.EasingStyle.Quad), { ImageColor3 = WHITE }):Play()
	task.wait(3)
	-- erase: left to right as well
	for _, t in ipairs(letters) do
		TweenService:Create(t, TweenInfo.new(0.12), { TextTransparency = 1 }):Play()
		TweenService:Create(t.UIStroke, TweenInfo.new(0.12), { Transparency = 1 }):Play()
		task.wait(0.03)
	end
	TweenService:Create(vf, TweenInfo.new(0.3), { ImageTransparency = 1 }):Play()
	task.wait(0.35)
	holder.Visible = false
end

-- watch the Duck Index for new entries
local queue, busy = {}, false
local function decode()
	local raw = player:GetAttribute("Discovered")
	if type(raw) ~= "string" then return nil end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
	return ok and type(t) == "table" and t or nil
end
local known = decode()
player:GetAttributeChangedSignal("Discovered"):Connect(function()
	local now = decode()
	if not now then return end
	if not known then known = now; return end -- first value after joining: nothing is new
	for lvl = 1, #DuckConfig.Levels do
		if now[lvl] == true and known[lvl] ~= true then table.insert(queue, lvl) end
	end
	known = now
	if busy then return end
	busy = true
	task.spawn(function()
		while #queue > 0 do play(table.remove(queue, 1)) end
		busy = false
	end)
end)
