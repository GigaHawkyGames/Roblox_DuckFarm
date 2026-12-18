-- Duck Evolution - CRATE MENU (client, visual only)
-- When the player carries a mystery crate (player attribute HeldCrate = crate tier, set by the server),
-- a panel slides in on the right: the crate (3D), its name, the ducks it can give with their chances
-- (CrateConfig) on a darker inner box, in the crate's own colours (attributes on the crate model).
-- Under it: DISCARD (red) -> Remotes.DiscardCrate. The server decides everything; this only shows it.
-- Also: the "holding" arm pose while a crate is carried (it sits on the right hand), and the HATCH animation
-- (Remotes.CrateHatch: the crate in the incubator shakes, bursts apart, the duck appears spinning + screen effects).
local Players = game:GetService("Players")
-- HUD scale: the same rule as MainUI (phones / tablets get a bigger HUD)
local function hudScaleFor(vp) -- (the same scale as MainUI on every device)
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DuckConfig")).hudScale(vp) -- (12-11: one shared rule)
end
local TOUCH_DEVICE = game:GetService("UserInputService").TouchEnabled
local function TOUCH_ONLY() return TOUCH_DEVICE end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local CrateConfig = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
local DuckConfig = require(ReplicatedStorage.Shared:WaitForChild("DuckConfig"))
local DuckOutfits = require(ReplicatedStorage.Shared:WaitForChild("DuckOutfits"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Crates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Crates")
local KIT = ReplicatedStorage:WaitForChild("UIKit")
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local SHEET = "rbxassetid://80802791043649" -- kit icon sheet (8 x 8 icons of 128 px); 37 = cross
local SND_HOVER, SND_CLICK = "rbxassetid://136108770017536", "rbxassetid://122835655736085"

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
	new("UIStroke", t, { Name = "TextOutline", Thickness = stroke or 3, Color = BLACK, LineJoinMode = Enum.LineJoinMode.Round })
	return t
end
local function dark(c, k) return c:Lerp(BLACK, k) end
local function light(c, k) return c:Lerp(WHITE, k) end

------------------------------------------------------------
-- layout
------------------------------------------------------------
local gui = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "CrateMenu", ResetOnSpawn = false, DisplayOrder = 6, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local uiScale = new("UIScale", gui)
local function fit() -- same rule as the HUD (MainUI)
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	uiScale.Scale = hudScaleFor(vp)
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local W = 330
-- The menu is as tall as the screen allows: from under the production text (HUD y 124) down to just
-- above the duck counter (bottom-right box), left of the HUD's right menu. Recomputed on resize.
local HOME = UDim2.new(1, -236, 0, 124)
local AWAY = UDim2.new(1, 420, 0, 124)
local root = new("Frame", gui, { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = AWAY, Size = UDim2.fromOffset(W, 590), Visible = false })

local panel = new("Frame", root, { Name = "Panel", Size = UDim2.fromOffset(W, 500), BackgroundColor3 = WHITE })
new("UICorner", panel, { CornerRadius = UDim.new(0, 18) })
local edge = new("UIStroke", panel, { Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local grad = new("UIGradient", panel, { Rotation = 90 })
-- subtle diagonal stripes (like the kit panels)
local stripes = new("Frame", panel, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true })
new("UICorner", stripes, { CornerRadius = UDim.new(0, 18) })
for k = -4, 10 do
	new("Frame", stripes, { BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(k * 44, 250), Size = UDim2.fromOffset(14, 760), Rotation = 25 })
end

local title = label(panel, { Name = "Title", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, 12), Size = UDim2.fromOffset(W - 28, 46), ZIndex = 3 })

local vf = new("ViewportFrame", panel, { Name = "Preview", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, 60), Size = UDim2.fromOffset(230, 168),
	BackgroundTransparency = 1, Ambient = rgb(190, 190, 190), LightColor = rgb(255, 255, 255), LightDirection = Vector3.new(-0.5, -1, -0.7), ZIndex = 3 })
local cam = new("Camera", vf)
vf.CurrentCamera = cam

-- the darker box that separates the chances from the rest of the panel
-- (12-12 f) a scrolling list: every duck the crate can give (worst first), it scrolls when they do not all fit
local inner = new("ScrollingFrame", panel, { Name = "Chances", Position = UDim2.fromOffset(14, 236), Size = UDim2.fromOffset(W - 28, 250), BackgroundTransparency = 0.08, ZIndex = 3,
	ScrollBarThickness = 6, ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.3, ScrollingDirection = Enum.ScrollingDirection.Y,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 })
new("UICorner", inner, { CornerRadius = UDim.new(0, 12) })
local innerEdge = new("UIStroke", inner, { Thickness = 3, Transparency = 0.2 })
new("UIPadding", inner, { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 14) })
new("UIListLayout", inner, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Top })

-- DISCARD (kit wide button, red)
local discard = KIT.Wide:Clone()
discard.Name = "Discard"
discard.AnchorPoint = Vector2.new(0.5, 0)
discard.Position = UDim2.fromOffset(W / 2, 514)
discard.Size = UDim2.fromOffset(W - 20, 70)
discard.BackgroundColor3 = rgb(150, 15, 30)
do
	local bb = discard:FindFirstChild("ButtonBackground")
	if bb then
		local g = bb:FindFirstChild("BackgroundGradient")
		if g then g.Color = ColorSequence.new(rgb(255, 110, 120), rgb(225, 30, 55)) end
		local st = bb:FindFirstChild("InnerStroke")
		local sg = st and st:FindFirstChild("InnerStrokeGradient")
		if sg then sg.Color = ColorSequence.new(rgb(255, 60, 80), WHITE) end
	end
	local icon = discard:FindFirstChild("Icon")
	if icon then
		icon.Image = SHEET
		icon.ImageRectSize = Vector2.new(128, 128)
		icon.ImageRectOffset = Vector2.new((37 % 8) * 128, math.floor(37 / 8) * 128)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0, 46, 0.46, 0)
		icon.Size = UDim2.fromOffset(46, 46)
	end
	local l = discard:FindFirstChild("Label")
	if l then
		l.Text = "Discard"
		l.Position = UDim2.new(0.56, 0, 0.46, 0)
		l.Size = UDim2.new(0.62, 0, 0.5, 0)
	end
end
discard.Parent = root
-- (REWORK 12-12) STORE: the crate goes into the CRATE BACKPACK (Remotes.CrateBag "store"); DISCARD gets the right half
local store = discard:Clone()
store.Name = "Store"
do
	local bb = store:FindFirstChild("ButtonBackground")
	if bb then
		local g = bb:FindFirstChild("BackgroundGradient")
		if g then g.Color = ColorSequence.new(rgb(120, 205, 255), rgb(30, 120, 225)) end
		local st = bb:FindFirstChild("InnerStroke")
		local sg = st and st:FindFirstChild("InnerStrokeGradient")
		if sg then sg.Color = ColorSequence.new(rgb(60, 150, 255), WHITE) end
	end
	store.BackgroundColor3 = rgb(15, 60, 150)
	local icon = store:FindFirstChild("Icon")
	if icon then icon.Visible = false end
	local l = store:FindFirstChild("Label")
	if l then l.Text = "Store"; l.Position = UDim2.new(0.5, 0, 0.46, 0); l.Size = UDim2.new(0.8, 0, 0.5, 0) end
	local dicon = discard:FindFirstChild("Icon")
	if dicon then dicon.Visible = false end
	local dl = discard:FindFirstChild("Label")
	if dl then dl.Position = UDim2.new(0.5, 0, 0.46, 0); dl.Size = UDim2.new(0.8, 0, 0.5, 0) end
end
store.Parent = root

local rows = 4
local ROW_H = 46 -- height of one chance row (duck picture, name + tier, % on the right)
local ROW_GAP = 6
local PREVIEW_H = 150 -- (12-12 f) the crate picture always has the same medium size
local function relayout()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	local canvasH = vp.Y / uiScale.Scale
	local canvasW = vp.X / uiScale.Scale
	local top, bottom = 104, canvasH - 126 -- (under HOME, above the duck counter)
	-- on narrow screens the menu reaches over the egg basket (bottom centre): stop above it
	if canvasW - 250 - W < canvasW / 2 + 125 then bottom = math.min(bottom, canvasH - 196) end
	-- (12-12 f) fixed crate picture; the chances box is as tall as its rows need (scrolls when the screen is too short)
	local GAP = 14
	local pvTop = 12 + 46 + GAP
	local maxPanel = math.clamp(bottom - top - 84, 400, 860)
	local contentH = 16 + rows * ROW_H + math.max(0, rows - 1) * ROW_GAP
	local innerH = math.min(contentH, math.max(16 + ROW_H, maxPanel - pvTop - PREVIEW_H - GAP * 2))
	local panelH = pvTop + PREVIEW_H + GAP + innerH + GAP
	local total = panelH + 84
	local y = top + math.max(0, (bottom - top - total) / 2)
	-- (moves further left while the Studio TEST panel is open, so both can be used)
	HOME = UDim2.new(1, player:GetAttribute("TestPanelOpen") and -310 or -250, 0, y) -- (left of the right menu)
	AWAY = UDim2.new(1, 420, 0, y)
	root.Size = UDim2.fromOffset(W, total)
	panel.Size = UDim2.fromOffset(W, panelH)
	-- short screens (phones): the whole menu shrinks so the DISCARD button stays on screen
	local fitScale = root:FindFirstChild("FitScale") or new("UIScale", root, { Name = "FitScale" })
	fitScale.Scale = math.clamp((canvasH - y - 10) / total, 0.5, 1)
	inner.Size = UDim2.fromOffset(W - 28, innerH)
	inner.Position = UDim2.fromOffset(14, pvTop + PREVIEW_H + GAP)
	vf.Position = UDim2.fromOffset(W / 2, pvTop)
	vf.Size = UDim2.fromOffset(W - 30, PREVIEW_H)
	discard.Position = UDim2.fromOffset(W * 0.75 + 3, panelH + 12)
	discard.Size = UDim2.fromOffset(W / 2 - 8, 70)
	store.Position = UDim2.fromOffset(W * 0.25 - 3, panelH + 12)
	store.Size = UDim2.fromOffset(W / 2 - 8, 70)
	end
relayout()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	task.defer(function()
		relayout()
		if root.Visible then root.Position = HOME end
	end)
end)
player:GetAttributeChangedSignal("TestPanelOpen"):Connect(function()
	relayout()
	if root.Visible then TweenService:Create(root, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = HOME }):Play() end
end)

local hoverSnd = new("Sound", gui, { SoundId = SND_HOVER, Volume = 0.4 })
local clickSnd = new("Sound", gui, { SoundId = SND_CLICK, Volume = 0.55 })
do -- Settings > Sound Effects slider
	local SS = game:GetService("SoundService")
	local function vol() local k = (tonumber(SS:GetAttribute("SfxVol")) or 0.8) / 0.8; hoverSnd.Volume = 0.4 * k; clickSnd.Volume = 0.55 * k end
	SS:GetAttributeChangedSignal("SfxVol"):Connect(vol); vol()
end
local function buttonFeel(btn, action) -- button feel: hover 1.06, press 0.9, release bounce
	local sc = btn:FindFirstChild("ButtonScale") or new("UIScale", btn, { Name = "ButtonScale" })
	local hit = btn:FindFirstChild("HitTarget") or new("TextButton", btn, { Name = "HitTarget", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 })
	hit.AutoButtonColor = false
	local hovering, live = false, nil
	local function to(s, t, style)
		if live then live:Cancel() end
		live = TweenService:Create(sc, TweenInfo.new(t or 0.12, style or Enum.EasingStyle.Quad), { Scale = s })
		live:Play()
	end
	hit.MouseEnter:Connect(function() if TOUCH_ONLY() then return end hovering = true; to(1.06); hoverSnd:Play() end) -- (no hover on phones)
	hit.MouseLeave:Connect(function() hovering = false; to(1) end)
	hit.MouseButton1Down:Connect(function() to(0.9, 0.07) end)
	hit.Activated:Connect(function()
		clickSnd:Play()
		sc.Scale = 0.9
		to(hovering and 1.06 or 1, 0.3, Enum.EasingStyle.Back)
		action()
	end)
end
buttonFeel(discard, function() Remotes.DiscardCrate:FireServer() end)
buttonFeel(store, function() task.spawn(function() Remotes:WaitForChild("CrateBag"):InvokeServer("store") end) end)
-- the STORE label shows the backpack room (n/max)
local function refreshStore()
	local ok, bag = pcall(function() return game:GetService("HttpService"):JSONDecode(player:GetAttribute("CrateBag") or "[]") end)
	local n = ok and type(bag) == "table" and #bag or 0
	local cap = player:GetAttribute("BagCapacity") or 3
	local l = store:FindFirstChild("Label")
	if l then l.Text = cap <= 0 and "Locked" or ("Store " .. n .. "/" .. cap) end -- (12-12 c: unlock it in the Upgrades)
end
player:GetAttributeChangedSignal("CrateBag"):Connect(refreshStore)
player:GetAttributeChangedSignal("BagCapacity"):Connect(refreshStore)
refreshStore()

------------------------------------------------------------
-- fill in a crate
------------------------------------------------------------
local spinModel, spinCenter, spinDist
local function short(name) return (name:gsub(" Duck$", "")) end
local function pct(display) return (display:gsub("%.00%%$", "%%")) end

local function fill(tier)
	local info = CrateConfig.byTier(tier)
	local model = info and Crates:FindFirstChild(info.model)
	if not info or not model then return false end
	local glow = model:GetAttribute("ColorGlow") or rgb(255, 200, 60)
	local body = model:GetAttribute("ColorBody") or glow
	-- panel in the crate's colours: its glow colour at the top fading into its body colour
	panel.BackgroundColor3 = WHITE
	grad.Color = ColorSequence.new(light(glow, 0.1), dark(body:Lerp(glow, 0.45), 0.15))
	edge.Color = dark(glow, 0.55)
	inner.BackgroundColor3 = dark(body:Lerp(glow, 0.3), 0.7)
	innerEdge.Color = dark(glow, 0.7)
	title.Text = info.name
	-- 3D preview
	vf:ClearAllChildren()
	cam = new("Camera", vf)
	vf.CurrentCamera = cam
	local m = model:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Light") then d:Destroy()
		elseif d:IsA("BasePart") and (d.Name == "FXShell" or d.Name == "FXShellOuter" or d.Name == "FXTop" or d.Name == "FXSky") then d:Destroy() end
	end
	m:PivotTo(CFrame.new())
	m.Parent = vf
	local cf, size = m:GetBoundingBox()
	spinModel, spinCenter, spinDist = m, cf.Position, size.Magnitude * 0.74 -- (12-12 f: always the same medium size)
	-- chances (12-12 f): EVERY duck from the one the shop sells (worst, most likely) up to the big duck (best)
	local shopT = player:GetAttribute("ShopTier") or 1
	local ct = player:GetAttribute("CentralTier") or shopT
	local rewards = CrateConfig.rangeRewards(shopT, ct)
	rows = #rewards
	relayout()
	for _, c in ipairs(inner:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	inner.CanvasPosition = Vector2.zero
	for i, r in ipairs(rewards) do
		local best = i == #rewards and #rewards > 1
		local row = new("Frame", inner, { Name = "Row" .. i, LayoutOrder = i, BackgroundColor3 = best and rgb(255, 210, 60) or WHITE, BackgroundTransparency = best and 0.8 or 0.93,
			Size = UDim2.new(1, 0, 0, ROW_H), ZIndex = 4 })
		new("UICorner", row, { CornerRadius = UDim.new(0, 10) })
		-- the duck (3D, facing the camera)
		local dv = new("ViewportFrame", row, { BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 1), Size = UDim2.fromOffset(ROW_H - 2, ROW_H - 2), Ambient = rgb(200, 200, 200),
			LightColor = WHITE, LightDirection = Vector3.new(-0.4, -1, -0.8), ZIndex = 5 })
		local okD, duck = pcall(DuckOutfits.buildLevel, r.tier, CFrame.new(), 1)
		if okD and duck then
			for _, p in ipairs(duck:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
			duck:PivotTo(CFrame.Angles(0, math.pi + math.rad(25), 0))
			duck.Parent = dv
			local dcf, dsz = duck:GetBoundingBox()
			local dcam = new("Camera", dv, { FieldOfView = 30 })
			dcam.CFrame = CFrame.lookAt(dcf.Position + Vector3.new(0, dsz.Y * 0.1, 1).Unit * (dsz.Magnitude * 0.5 / math.tan(math.rad(15)) * 1.0), dcf.Position)
			dv.CurrentCamera = dcam
		end
		local x0 = ROW_H + 6
		label(row, { Text = short(r.duck), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x0, 3), Size = UDim2.new(0.62, -x0, 0, 24), ZIndex = 5, TextColor3 = light(glow, 0.55) }, 3)
		label(row, { Text = "Tier " .. r.tier .. (best and "  (Big Duck)" or ""), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x0, 28), Size = UDim2.new(0.62, -x0, 0, 14), ZIndex = 5 }, 2)
		label(row, { Text = pct(r.display), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0.34, 0, 0, 30), ZIndex = 5 }, 3)
	end
	return true
end

RunService.RenderStepped:Connect(function()
	if root.Visible and spinModel then
		local a = os.clock() * 0.8
		cam.CFrame = CFrame.lookAt(spinCenter + Vector3.new(math.sin(a) * spinDist, spinDist * 0.38, math.cos(a) * spinDist), spinCenter)
	end
end)

------------------------------------------------------------
-- show / hide with the HeldCrate attribute
------------------------------------------------------------
local live
local function refresh()
	local tier = player:GetAttribute("HeldCrate") or 0
	if live then live:Cancel() end
	if tier > 0 and fill(tier) then
		root.Visible = true
		live = TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = HOME })
		live:Play()
	elseif root.Visible then
		live = TweenService:Create(root, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = AWAY })
		live.Completed:Connect(function(state) if state == Enum.PlaybackState.Completed then root.Visible = false end end)
		live:Play()
	end
end
player:GetAttributeChangedSignal("HeldCrate"):Connect(refresh)
player:GetAttributeChangedSignal("CentralTier"):Connect(function() if root.Visible then refresh() end end)
player:GetAttributeChangedSignal("ShopTier"):Connect(function() if root.Visible then refresh() end end)
refresh()

------------------------------------------------------------
-- "holding" arm pose while a crate is carried (the crate is welded to the right hand by the server)
------------------------------------------------------------
local holdTrack
local function setHold()
	if holdTrack then holdTrack:Stop(0.2); holdTrack = nil end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if (player:GetAttribute("HeldCrate") or 0) <= 0 or not animator then return end
	local folder = char:FindFirstChild("Animate") and char.Animate:FindFirstChild("toolnone")
	local anim = folder and folder:FindFirstChildOfClass("Animation")
	if not anim then
		anim = Instance.new("Animation")
		anim.AnimationId = hum.RigType == Enum.HumanoidRigType.R15 and "rbxassetid://507768375" or "rbxassetid://182393478"
	end
	local ok, track = pcall(animator.LoadAnimation, animator, anim)
	if not ok then return end
	holdTrack = track
	holdTrack.Priority = Enum.AnimationPriority.Action
	holdTrack.Looped = true
	holdTrack:Play(0.2)
end
player:GetAttributeChangedSignal("HeldCrate"):Connect(setHold)
player.CharacterAdded:Connect(function(char)
	char:WaitForChild("Humanoid")
	task.wait(0.5)
	setHold()
end)
if player.Character then task.spawn(setHold) end

------------------------------------------------------------
-- HATCH animation (Remotes.CrateHatch: crate tier, duck level)
------------------------------------------------------------
local SHINE = "rbxassetid://131090264316783"
local Sounds = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Sounds"))
local fx = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "HatchFX", ResetOnSpawn = false, DisplayOrder = 30, IgnoreGuiInset = true })
local fxScale = new("UIScale", fx)
local function fitFx()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	fxScale.Scale = hudScaleFor(vp)
end
fitFx()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitFx)

local function flash(color, from, time)
	local f = new("Frame", fx, { BackgroundColor3 = color or WHITE, BackgroundTransparency = from or 0.2, Size = UDim2.fromScale(1, 1) })
	f.Size = UDim2.new(1 / fxScale.Scale, 0, 1 / fxScale.Scale, 0)
	TweenService:Create(f, TweenInfo.new(time or 0.6, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(f, (time or 0.6) + 0.1)
end

local function banner(lvl, color)
	local holder = new("Frame", fx, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(620, 260) })
	local sc = new("UIScale", holder, { Scale = 0.2 })
	local rays = new("ImageLabel", holder, { BackgroundTransparency = 1, Image = SHINE, ImageColor3 = color, ImageTransparency = 0.15, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 460) })
	local top = label(holder, { Text = "NEW DUCK!", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(560, 84), TextColor3 = light(color, 0.35), ZIndex = 2 }, 5)
	local name = label(holder, { Text = DuckConfig.Levels[lvl].name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(520, 58), ZIndex = 2 }, 4)
	local tier = label(holder, { Text = "Tier " .. lvl, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromOffset(300, 34), ZIndex = 2, TextColor3 = light(color, 0.6) }, 3)
	TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local spin = true
	task.spawn(function()
		while spin and rays.Parent do
			rays.Rotation = (rays.Rotation + 1.2) % 360
			RunService.RenderStepped:Wait()
		end
	end)
	task.delay(2.6, function()
		local t = TweenInfo.new(0.4, Enum.EasingStyle.Quad)
		TweenService:Create(sc, t, { Scale = 1.15 }):Play()
		TweenService:Create(rays, t, { ImageTransparency = 1 }):Play()
		for _, l in ipairs({ top, name, tier }) do
			TweenService:Create(l, t, { TextTransparency = 1 }):Play()
			TweenService:Create(l.TextOutline, t, { Transparency = 1 }):Play()
		end
		task.wait(0.45)
		spin = false
		holder:Destroy()
	end)
end

local function sparkleBurst(pos, color, n)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1; p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(WHITE, color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(10, 20)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Rate = 0
	e.Parent = p
	e:Emit(n or 60)
	local l = Instance.new("PointLight")
	l.Color = color; l.Range = 18; l.Brightness = 4
	l.Parent = p
	TweenService:Create(l, TweenInfo.new(1.2), { Brightness = 0 }):Play()
	Debris:AddItem(p, 2)
end

-- HATCH in the middle of the screen: the crate (big, in a viewport) shakes harder and harder, bursts into
-- pieces with a white flash, and the duck pops out growing and turning one full circle, over rotating
-- rays in the crate's colour, with "NEW DUCK!" above and its name + tier below.
local function stripVisual(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Highlight") or d:IsA("Attachment") then d:Destroy() end
	end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and (p.Transparency > 0.8 or p.Name:find("^FX")) then p:Destroy() end
	end
end
local hatching = false
local function playHatch(crateTier, lvl, isNew)
	while hatching do task.wait(0.2) end
	hatching = true
	local info = CrateConfig.byTier(crateTier)
	local model = info and Crates:FindFirstChild(info.model)
	local color = model and model:GetAttribute("ColorGlow") or rgb(255, 220, 90)
	local full = UDim2.new(1 / fxScale.Scale, 0, 1 / fxScale.Scale, 0)
	-- (12-11) no dark backdrop any more: it showed as a half-transparent black square behind the hatch
	local dim = new("Frame", fx, { BackgroundTransparency = 1, Size = full, Visible = false })
	local stage = new("Frame", fx, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 560) })
	local sc = new("UIScale", stage, { Scale = 0.3 })
	local rays = new("ImageLabel", stage, { BackgroundTransparency = 1, Image = SHINE, ImageColor3 = color, ImageTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 760) })
	local vf2 = new("ViewportFrame", stage, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = rgb(200, 200, 200), LightColor = WHITE, LightDirection = Vector3.new(-0.4, -1, -0.8), ZIndex = 2 })
	local cam2 = new("Camera", vf2, { FieldOfView = 40 })
	vf2.CurrentCamera = cam2
	local function frame(m, k)
		local cf, size = m:GetBoundingBox()
		local dist = (size.Magnitude * 0.5) / math.tan(math.rad(20)) * (k or 1.15)
		cam2.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.18, dist), cf.Position)
	end
	local spin = true
	task.spawn(function()
		while spin do
			rays.Rotation = (rays.Rotation + 0.8) % 360
			RunService.RenderStepped:Wait()
		end
	end)
	-- the crate
	local crate = model and model:Clone()
	if crate then
		stripVisual(crate)
		crate:PivotTo(CFrame.Angles(0, math.rad(-25), 0))
		crate.Parent = vf2
		frame(crate)
	end
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(rays, TweenInfo.new(0.4), { ImageTransparency = 0.6 }):Play()
	task.wait(0.35)
	-- 1) shake, harder and harder
	if crate then
		local base = crate:GetPivot()
		local t0 = os.clock()
		while os.clock() - t0 < 1.5 do
			local k = (os.clock() - t0) / 1.5
			local a = 0.04 + k * k * 0.32
			crate:PivotTo(base * CFrame.new((math.random() - 0.5) * a, math.abs(math.sin(os.clock() * 32)) * a * 0.6, 0)
				* CFrame.Angles((math.random() - 0.5) * a, (math.random() - 0.5) * a * 1.4, (math.random() - 0.5) * a))
			RunService.RenderStepped:Wait()
		end
		crate:PivotTo(base)
	end
	-- 2) burst: every piece flies out and fades (moved by hand: no physics inside a viewport)
	flash(WHITE, 0.05, 0.8)
	Sounds.play("crateBreak")
	if isNew then task.delay(0.35, function() Sounds.play("discover", true) end) end -- (NEW DUCK! jingle right after the burst)
	local cf0 = crate and crate:GetBoundingBox() or CFrame.new()
	local center = cf0.Position
	if crate then
		local parts = {}
		for _, p in ipairs(crate:GetDescendants()) do
			if p:IsA("BasePart") then
				local out = p.Position - center
				out = out.Magnitude > 0.05 and out.Unit or Vector3.yAxis
				table.insert(parts, { p = p, cf = p.CFrame, v = out * (9 + math.random() * 7) + Vector3.new(0, 6 + math.random() * 5, 0),
					r = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12, t0 = p.Transparency })
			end
		end
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 0.9 do
				local t = os.clock() - t0
				for _, e in ipairs(parts) do
					e.p.CFrame = CFrame.new(e.cf.Position + e.v * t + Vector3.new(0, -30 * t * t, 0)) * (e.cf - e.cf.Position) * CFrame.Angles(e.r.X * t, e.r.Y * t, e.r.Z * t)
					e.p.Transparency = e.t0 + (1 - e.t0) * (t / 0.9)
				end
				RunService.RenderStepped:Wait()
			end
			crate:Destroy()
		end)
	end
	TweenService:Create(rays, TweenInfo.new(0.3), { ImageTransparency = 0.15 }):Play()
	-- texts
	local top = label(stage, { Text = isNew and "NEW DUCK!" or "YOU GOT", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(600, 86), TextColor3 = light(color, 0.35), ZIndex = 3 }, 5)
	local name = label(stage, { Text = DuckConfig.Levels[lvl].name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(560, 60), ZIndex = 3 }, 4)
	local tier = label(stage, { Text = "Tier " .. lvl, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 18), Size = UDim2.fromOffset(300, 36), ZIndex = 3, TextColor3 = light(color, 0.6) }, 3)
	local texts = { top, name, tier }
	for _, l in ipairs(texts) do
		local ts = new("UIScale", l, { Scale = 0.2 })
		TweenService:Create(ts, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	-- 3) the duck: grows and turns one full circle, then floats
	local ok, duck = pcall(DuckOutfits.buildLevel, lvl, CFrame.new(), 1)
	if ok and duck then
		for _, p in ipairs(duck:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		local face = CFrame.Angles(0, math.pi, 0) -- facing the camera
		duck:PivotTo(face)
		duck.Parent = vf2
		frame(duck, 1.05)
		local t0 = os.clock()
		while os.clock() - t0 < 1.1 do
			local k = (os.clock() - t0) / 1.1
			local e = 1 - (1 - k) ^ 3
			duck:ScaleTo(0.15 + 0.85 * e)
			duck:PivotTo(face * CFrame.Angles(0, (1 - e) * math.pi * 2, 0))
			RunService.RenderStepped:Wait()
		end
		duck:ScaleTo(1)
		duck:PivotTo(face)
		t0 = os.clock()
		while os.clock() - t0 < 2.2 do
			local t = os.clock() - t0
			duck:PivotTo(face * CFrame.new(0, math.sin(t * 3) * 0.06, 0) * CFrame.Angles(0, math.sin(t * 1.5) * 0.25, 0))
			RunService.RenderStepped:Wait()
		end
	else
		task.wait(3)
	end
	-- 4) everything fades away
	local t = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
	TweenService:Create(sc, t, { Scale = 1.15 }):Play()
	TweenService:Create(rays, t, { ImageTransparency = 1 }):Play()
	TweenService:Create(vf2, t, { ImageTransparency = 1 }):Play()
	TweenService:Create(dim, t, { BackgroundTransparency = 1 }):Play()
	for _, l in ipairs(texts) do
		TweenService:Create(l, t, { TextTransparency = 1 }):Play()
		TweenService:Create(l.TextOutline, t, { Transparency = 1 }):Play()
	end
	task.wait(0.4)
	spin = false
	stage:Destroy()
	dim:Destroy()
	hatching = false
end

-- the crate in the incubator turns slowly while it hatches (server attribute Spin; Base = its resting pivot)
local spinAcc = 0
RunService.Heartbeat:Connect(function(dt)
	spinAcc += dt
	if spinAcc < 1 / 30 then return end
	spinAcc = 0
	for i = 1, 6 do
		local isl = workspace:FindFirstChild("PlayerIsland" .. i)
		local mz = isl and isl:FindFirstChild("Machines")
		local inc = mz and mz:FindFirstChild("Incubator")
		-- the light inside the chamber breathes while a crate hatches
		local hp = inc and inc:FindFirstChild("HeatPlate")
		local il = hp and hp:FindFirstChild("IncLight")
		if il and inc:GetAttribute("IncState") == "busy" then
			il.Brightness = (il:GetAttribute("Base") or 2) * (0.7 + 0.35 * math.sin(os.clock() * 2.4 + i))
		end
		local c = inc and inc:FindFirstChild("IncubatorCrate")
		local base = c and c:GetAttribute("Base")
		if c and typeof(base) == "CFrame" then
			if c:GetAttribute("Spin") then
				c:PivotTo(base * CFrame.Angles(0, (os.clock() * 0.5) % (math.pi * 2), 0))
			elseif c:GetPivot() ~= base then
				c:PivotTo(base)
			end
		end
	end
end)
Remotes:WaitForChild("CrateHatch").OnClientEvent:Connect(function(crateTier, lvl, isNew)
	if isNew then Sounds.hold("discover", 10) end -- (the jingle plays at the burst, not when the Index updates)
	task.spawn(playHatch, crateTier, lvl, isNew)
end)
