-- DUCK INDEX REWARD REVEAL (REWORK 12-12, client, visual only). The server gives the reward and then fires
-- Remotes.IndexReward(rewardNumber, items) - items = { {kind = coins / feathers / spins / boost / crate / duck, amount, tier} }.
-- Shown like a crate opening: the screen dims, the Duck Index book shakes and bursts with light rays, and the rewards fly out
-- to their places - 1 reward in the middle, 2 left and right, 3 or more in an even row - each card popping in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DuckConfig"))
local CrateConfig = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
local DuckOutfits = require(ReplicatedStorage.Shared:WaitForChild("DuckOutfits"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Crates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Crates")

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local ICONS2 = "rbxassetid://133273098529001"
local RECT = { coin = { 860, 466, 149, 151 }, wheel = { 353, 250, 159, 166 }, book = { 859, 273, 155, 135 } }
local UP_SHEET, UP_K = "rbxassetid://73903494426281", 1023 / 1536
local FEATHER_RECT = { 623, 351, 324, 306 }
local KIT = "rbxassetid://80802791043649"

local function new(class, parent, props)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	for k, v in pairs(props or {}) do o[k] = v end
	o.Parent = parent
	return o
end
local function label(parent, props, stroke)
	local t = new("TextLabel", parent, { BackgroundTransparency = 1, FontFace = FONT, TextColor3 = WHITE, TextScaled = true })
	for k, v in pairs(props) do t[k] = v end
	new("UIStroke", t, { Thickness = stroke or 3, Color = rgb(30, 20, 40), LineJoinMode = Enum.LineJoinMode.Round })
	return t
end

local gui = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "IndexReveal", ResetOnSpawn = false, DisplayOrder = 30, IgnoreGuiInset = true, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local uiScale = new("UIScale", gui)
local function fit() uiScale.Scale = Config.hudScale(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- a 3D model in a ViewportFrame (crate or duck)
local function modelPic(parent, m, props)
	local vf = new("ViewportFrame", parent, { BackgroundTransparency = 1, Ambient = rgb(200, 200, 200), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
	for k, v in pairs(props or {}) do vf[k] = v end
	if not m then return vf end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Light") then d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			if d.Name:sub(1, 2) == "FX" then d:Destroy() end
		end
	end
	m:PivotTo(CFrame.Angles(0, math.rad(200), 0))
	m.Parent = vf
	local cf, sz = m:GetBoundingBox()
	local cam = new("Camera", vf, { FieldOfView = 30 })
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.2, 1).Unit * (sz.Magnitude * 0.5 / math.tan(math.rad(15)) * 0.9), cf.Position)
	vf.CurrentCamera = cam
	return vf
end
local function crateModel(tier)
	local info = CrateConfig.byTier(math.clamp(tier or 1, 1, #CrateConfig.CRATES))
	local src = info and Crates:FindFirstChild(info.model)
	return src and src:Clone()
end

-- the picture + text of one reward
local function itemVisual(card, it)
	local pic = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(112, 112), ZIndex = 33 }
	local title, sub = "", ""
	if it.kind == "coins" then
		new("ImageLabel", card, { BackgroundTransparency = 1, Image = ICONS2, ImageRectOffset = Vector2.new(RECT.coin[1], RECT.coin[2]), ImageRectSize = Vector2.new(RECT.coin[3], RECT.coin[4]), ScaleType = Enum.ScaleType.Fit, AnchorPoint = pic.AnchorPoint, Position = pic.Position, Size = pic.Size, ZIndex = 33 })
		title, sub = "+" .. Config.format(it.amount or 0), "Coins"
	elseif it.kind == "feathers" then
		new("ImageLabel", card, { BackgroundTransparency = 1, Image = UP_SHEET, ScaleType = Enum.ScaleType.Fit,
			ImageRectOffset = Vector2.new(math.floor(FEATHER_RECT[1] * UP_K), math.floor(FEATHER_RECT[2] * UP_K)), ImageRectSize = Vector2.new(math.floor(FEATHER_RECT[3] * UP_K), math.floor(FEATHER_RECT[4] * UP_K)),
			AnchorPoint = pic.AnchorPoint, Position = pic.Position, Size = pic.Size, ZIndex = 33 })
		title, sub = "+" .. Config.format(it.amount or 0), "Golden Feathers"
	elseif it.kind == "spins" then
		new("ImageLabel", card, { BackgroundTransparency = 1, Image = ICONS2, ImageRectOffset = Vector2.new(RECT.wheel[1], RECT.wheel[2]), ImageRectSize = Vector2.new(RECT.wheel[3], RECT.wheel[4]), ScaleType = Enum.ScaleType.Fit, AnchorPoint = pic.AnchorPoint, Position = pic.Position, Size = pic.Size, ZIndex = 33 })
		title, sub = "+" .. tostring(it.amount or 1), (it.amount == 1) and "Wheel Spin" or "Wheel Spins"
	elseif it.kind == "boost" then
		new("ImageLabel", card, { BackgroundTransparency = 1, Image = KIT, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new(0, 128), ScaleType = Enum.ScaleType.Fit, AnchorPoint = pic.AnchorPoint, Position = pic.Position, Size = pic.Size, ZIndex = 33 })
		title, sub = "x" .. tostring(it.amount or 2) .. " Coins", tostring(it.minutes or 0) .. " minutes"
	elseif it.kind == "crate" then
		modelPic(card, crateModel(it.tier), pic)
		local info = CrateConfig.byTier(it.tier or 1)
		title, sub = "Mystery Crate", info and info.name or ""
	elseif it.kind == "duck" then
		local ok, m = pcall(DuckOutfits.buildLevel, it.tier or 1, CFrame.new(), 1)
		modelPic(card, ok and m or nil, pic)
		local lv = Config.Levels[it.tier or 1]
		title, sub = lv and lv.name or "Duck", "Tier " .. tostring(it.tier or 1)
	else
		title = tostring(it.kind)
	end
	label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.new(1, -14, 0, 34), Text = title, TextColor3 = rgb(255, 235, 120), ZIndex = 34 })
	label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 168), Size = UDim2.new(1, -14, 0, 22), Text = sub, ZIndex = 34 }, 2)
end

local CARD_W, CARD_H, GAP = 170, 204, 26
-- x offsets (from the screen centre) of n cards: 1 = middle, 2 = left / right, more = an even row
local function slots(n)
	local out = {}
	local total = n * CARD_W + (n - 1) * GAP
	for i = 1, n do out[i] = -total / 2 + CARD_W / 2 + (i - 1) * (CARD_W + GAP) end
	return out
end

local queue, showing = {}, false
local function show(n, items)
	showing = true
	gui:ClearAllChildren()
	uiScale = new("UIScale", gui)
	fit()
	gui.Enabled = true
	local dim = new("TextButton", gui, { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(10, 5, 20), BackgroundTransparency = 1, ZIndex = 30 })
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	local center = new("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 31 })
	local title = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.2, 0), Size = UDim2.fromOffset(620, 64), Text = "DUCK INDEX REWARD!", ZIndex = 35 }, 4)
	new("UIGradient", title, { Rotation = 90, Color = ColorSequence.new(rgb(255, 245, 160), rgb(255, 170, 30)) })
	local tScale = new("UIScale", title, { Scale = 0.3 })
	TweenService:Create(tScale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	-- sunburst: 8 bars through the centre (16 rays), fading towards their ends, turning slowly
	local rays = new("Frame", center, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40), ZIndex = 31 })
	for k = 0, 7 do
		local bar = new("Frame", rays, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.09, 0, 1, 0), Rotation = k * 22.5, BackgroundColor3 = rgb(255, 225, 120), ZIndex = 31 })
		new("UIGradient", bar, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) })
	end
	-- (12-12 d) no crate: the Duck Index BOOK (its HUD icon) shakes, then bursts open
	local box = new("ImageLabel", center, { BackgroundTransparency = 1, Image = ICONS2, ImageRectOffset = Vector2.new(RECT.book[1], RECT.book[2]), ImageRectSize = Vector2.new(RECT.book[3], RECT.book[4]),
		ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(170, 170), ZIndex = 32 })
	local alive = true
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		rays.Rotation = t * 40
		if box.Parent then
			local k = math.clamp(t / 0.9, 0, 1)
			box.Rotation = math.sin(t * 38) * 9 * k
			box.Position = UDim2.fromOffset(math.sin(t * 51) * 5 * k, math.cos(t * 43) * 3 * k)
		end
	end)
	task.wait(0.95)
	-- burst: flash, rays grow, the chest pops away, the cards fly out to their places
	local flash = new("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.15, ZIndex = 36 })
	TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(rays, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(820, 820) }):Play()
	box:Destroy()
	local xs = slots(#items)
	for i, it in ipairs(items) do
		local card = new("Frame", center, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(CARD_W, CARD_H), BackgroundColor3 = WHITE, ZIndex = 32 })
		new("UICorner", card, { CornerRadius = UDim.new(0, 18) })
		new("UIGradient", card, { Rotation = 90, Color = ColorSequence.new(rgb(120, 85, 190), rgb(55, 35, 100)) })
		new("UIStroke", card, { Thickness = 4, Color = rgb(255, 205, 80) })
		itemVisual(card, it)
		local sc = new("UIScale", card, { Scale = 0.2 })
		task.delay((i - 1) * 0.12, function()
			TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Position = UDim2.fromOffset(xs[i], 0) }):Play()
			TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
	end
	local ok = new("TextButton", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.84, 0), Size = UDim2.fromOffset(240, 62), Text = "AWESOME!", FontFace = FONT, TextScaled = true, TextColor3 = WHITE, BackgroundColor3 = rgb(60, 200, 90), ZIndex = 35 })
	new("UICorner", ok, { CornerRadius = UDim.new(0, 16) })
	new("UIStroke", ok, { Thickness = 4, Color = rgb(20, 90, 35), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	new("UIStroke", ok, { Thickness = 2.5, Color = rgb(20, 60, 25) })
	new("UIPadding", ok, { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) })
	local closed = false
	local function close()
		if closed then return end
		closed = true
		alive = false
		conn:Disconnect()
		gui.Enabled = false
		gui:ClearAllChildren()
		showing = false
		local nxt = table.remove(queue, 1)
		if nxt then task.defer(show, nxt[1], nxt[2]) end
	end
	ok.Activated:Connect(close)
	task.delay(1.2, function() if not closed then dim.Activated:Connect(close) end end)
	task.delay(8, close)
end

Remotes:WaitForChild("IndexReward").OnClientEvent:Connect(function(n, items)
	if type(items) ~= "table" or #items == 0 then return end
	if showing then table.insert(queue, { n, items }) else task.spawn(show, n, items) end
end)
