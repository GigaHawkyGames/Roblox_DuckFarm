-- Duck Evolution - MAIN HUD (v7, layouts and art from the "UIverse Ready to Use HUD Kit")
-- Templates: ReplicatedStorage.UIKit = script-free copies of the kit pieces (Tile, Wide, Counter, Toast, Offer,
-- Action, Slot, Window, DailyWindow, CodesWindow, GiftWindow). The kit's own scripts are NOT used: this script
-- clones the templates, recolours them with the kit's colour themes and adds the feel (hover grow, press
-- squash, click bounce + burst, shine sweep) with TweenService.
-- Layout: top = HOME button + production; top-left = SETTINGS / CODES / GIFTS; left = permanent Rebirth
-- bonus; right = menu tiles (DAILY / INDEX / REBIRTH / UPGRADES) + wide LUCKY WHEEL; bottom-left = Rebirth
-- + Golden Feathers (with "Collected N / 500" today) + Coins, each in a fading box; bottom-centre = egg basket.
-- Windows: Daily, Duck Index, Rebirth, Upgrades, Settings, Codes, Gifts (kit windows).
-- All values come from the player's attributes (set by the server). This script only DRAWS and sends
-- requests (Remotes.BuyUpgrade / Rebirth / GoHome); the server validates everything.

local Players = game:GetService("Players")
local TOUCH_DEVICE = game:GetService("UserInputService").TouchEnabled
local function TOUCH_ONLY() return TOUCH_DEVICE end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DuckConfig"))
local DuckOutfits = require(ReplicatedStorage.Shared:WaitForChild("DuckOutfits"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local KIT = ReplicatedStorage:WaitForChild("UIKit")
local player = Players.LocalPlayer

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

------------------------------------------------------------
-- KIT ART
------------------------------------------------------------
local SHEET = "rbxassetid://80802791043649" -- 8 x 8 icons of 128 px
local SHEET_INDEX = { gift = 0, rebirth = 1, book = 2, backpack = 3, wheel = 4, calendar = 5, gear = 6, teleport = 7,
	potion_purple = 8, star = 11, crown = 12, magnet = 13, cash = 14, coin = 15, gem = 17, lock = 18, question = 19,
	tree = 20, fire = 23, crate = 26, trade = 28, upgrade = 29, bag = 30, home = 31, trophy = 33, key = 35, check = 36,
	cross = 37, plus = 38, egg_basic = 40, egg_golden = 41 }
local IMG = { growth = "rbxassetid://129449151240797", shine = "rbxassetid://131090264316783" }
local BURST_IMG = "rbxassetid://73663005164552"
local SND_HOVER, SND_CLICK = "rbxassetid://136108770017536", "rbxassetid://122835655736085"

-- kit colour themes: { dark edge, background gradient, inner stroke gradient }
local function seq(a, b) return ColorSequence.new(a, b) end
local THEME = {
	orange = { rgb(170, 95, 0), seq(rgb(255, 230, 90), rgb(255, 150, 20)), seq(rgb(255, 200, 40), WHITE) },
	green = { rgb(20, 120, 40), seq(rgb(150, 255, 110), rgb(40, 190, 70)), seq(rgb(80, 255, 120), WHITE) },
	red = { rgb(150, 15, 30), seq(rgb(255, 110, 120), rgb(225, 30, 55)), seq(rgb(255, 60, 80), WHITE) },
	blue = { rgb(15, 55, 160), seq(rgb(110, 190, 255), rgb(30, 100, 230)), seq(rgb(60, 150, 255), WHITE) },
	purple = { rgb(90, 20, 150), seq(rgb(220, 120, 255), rgb(150, 40, 230)), seq(rgb(200, 120, 255), WHITE) },
	cyan = { rgb(0, 110, 160), seq(rgb(120, 235, 255), rgb(20, 170, 235)), seq(rgb(60, 220, 255), WHITE) },
	grey = { rgb(40, 40, 45), seq(rgb(150, 150, 155), rgb(90, 90, 95)), seq(rgb(130, 130, 135), rgb(200, 200, 200)) },
	gold = { rgb(160, 100, 0), seq(rgb(255, 240, 120), rgb(255, 180, 20)), seq(rgb(255, 220, 80), WHITE) },
}

------------------------------------------------------------
-- HELPERS
------------------------------------------------------------
local function new(class, parent, props)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	for k, v in pairs(props or {}) do o[k] = v end
	o.Parent = parent
	return o
end
local function clone(name, parent, props)
	local o = KIT[name]:Clone()
	for k, v in pairs(props or {}) do o[k] = v end
	o.Parent = parent
	return o
end
local function theme(frame, name)
	local t = THEME[name]
	frame.BackgroundColor3 = t[1]
	local k = t[2].Keypoints
	frame:SetAttribute("BurstColor", k[1].Value:Lerp(k[#k].Value, 0.5)) -- click stars take the button's colour
	local bb = frame:FindFirstChild("ButtonBackground")
	if bb then
		local g = bb:FindFirstChild("BackgroundGradient")
		if g then g.Color = t[2] end
		local s = bb:FindFirstChild("InnerStroke")
		local sg = s and s:FindFirstChild("InnerStrokeGradient")
		if sg then sg.Color = t[3] end
	end
end
local ICONS2 = "rbxassetid://133273098529001" -- the user's HUD icons ("Icons2")
local ICONS2_RECT = {
	i2_gear = { 27, 36, 188, 184 }, i2_ticket = { 226, 49, 184, 160 }, i2_gift = { 422, 25, 164, 184 }, i2_calendarclock = { 626, 31, 181, 190 },
	i2_home = { 811, 40, 199, 164 }, i2_rebirth = { 19, 259, 161, 159 }, i2_arrow = { 202, 261, 132, 140 }, i2_wheel = { 353, 250, 159, 166 },
	i2_trophy = { 523, 261, 157, 143 }, i2_calendar = { 696, 262, 151, 145 }, i2_book = { 859, 273, 155, 135 }, i2_shop = { 14, 463, 173, 136 },
	i2_backpack = { 192, 465, 152, 154 }, i2_podium = { 360, 488, 156, 110 }, i2_medal = { 532, 460, 146, 159 }, i2_exit = { 703, 464, 145, 151 },
	i2_coin = { 860, 466, 149, 151 },
}
local function setImage(img, v) -- v = a name on the kit icon sheet, an Icons2 name (i2_...) or an asset id
	local r = ICONS2_RECT[v]
	if r then
		img.Image = ICONS2
		img.ImageRectOffset = Vector2.new(r[1], r[2])
		img.ImageRectSize = Vector2.new(r[3], r[4])
		if img:IsA("ImageLabel") or img:IsA("ImageButton") then img.ScaleType = Enum.ScaleType.Fit end
	elseif string.find(v, "rbxasset", 1, true) then
		img.Image = v
		img.ImageRectSize = Vector2.zero
		img.ImageRectOffset = Vector2.zero
	else
		local i = SHEET_INDEX[v] or SHEET_INDEX.question
		img.Image = SHEET
		img.ImageRectSize = Vector2.new(128, 128)
		img.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
	end
	return img
end
-- kit lettering: Montserrat Heavy, white with a black outline
local function label(parent, props)
	local t = new("TextLabel", parent, { BackgroundTransparency = 1, FontFace = FONT, TextColor3 = WHITE, TextScaled = true })
	local th = 3
	for k, v in pairs(props or {}) do if k == "StrokeT" then th = v else t[k] = v end end
	if th > 0 then new("UIStroke", t, { Name = "TextOutline", Thickness = th, Color = BLACK, LineJoinMode = Enum.LineJoinMode.Round }) end
	return t
end
local function image(parent, v, props)
	local i = new("ImageLabel", parent, { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit })
	setImage(i, v)
	for k, p in pairs(props or {}) do i[k] = p end
	return i
end
local function pop(o, from)
	local sc = o:FindFirstChild("Pop") or new("UIScale", o, { Name = "Pop" })
	sc.Scale = from or 1.15
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end
local function decode(attr)
	local ok, t = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute(attr) or "[]")
	return ok and type(t) == "table" and t or {}
end

------------------------------------------------------------
-- SCREEN + BUTTON FEEL
------------------------------------------------------------
local gui = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "MainUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5, IgnoreGuiInset = true })
local hudScale = new("UIScale", gui, { Name = "HUDScale" })
local hoverSnd = new("Sound", gui, { SoundId = SND_HOVER, Volume = 0.4 })
local clickSnd = new("Sound", gui, { SoundId = SND_CLICK, Volume = 0.55 })
local function play(s) s.PlaybackSpeed = 0.95 + math.random() * 0.1; s.TimePosition = 0; s:Play() end

local STAR_IMG = "rbxasset://textures/particles/sparkles_main.dds" -- white star, tinted per button
local function burst(btn)
	local col = btn:GetAttribute("BurstColor")
	local holder = new("Frame", btn, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 40 })
	for i = 1, 12 do
		local a = (math.pi * 2 / 12) * i + math.rad(math.random(-14, 14))
		local d = math.random(45, 75)
		local s = math.random(16, 26)
		local c = col or Color3.fromHSV(math.random(), 0.75, 1) -- (no colour: rainbow stars, e.g. Lucky Wheel)
		local p = image(holder, STAR_IMG, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.cos(a) * 4, 0.5, math.sin(a) * 4), Size = UDim2.fromOffset(s, s), Rotation = math.random(-180, 180), ImageColor3 = c, ZIndex = 41 })
		TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quart), { Position = UDim2.new(0.5, math.cos(a) * d, 0.5, math.sin(a) * d), Rotation = p.Rotation + math.random(-150, 150) }):Play()
		TweenService:Create(p, TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.16), { ImageTransparency = 1 }):Play()
	end
	task.delay(0.6, function() holder:Destroy() end)
end

-- the kit's two light stripes sweep across the button now and then
local function shine(frame)
	local bb = frame:FindFirstChild("ButtonBackground")
	local hl = bb and bb:FindFirstChild("BackgroundHighlights")
	if not hl then return end
	local n, w = hl:FindFirstChild("NarrowHighlight"), hl:FindFirstChild("WideHighlight")
	if not (n and w) then return end
	local n0, w0 = n.Position, w.Position
	task.spawn(function()
		task.wait(1 + math.random() * 5)
		while frame.Parent do
			local out = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(n, out, { Position = UDim2.new(1.3, 0, n0.Y.Scale, n0.Y.Offset) }):Play()
			TweenService:Create(w, out, { Position = UDim2.new(1.45, 0, w0.Y.Scale, w0.Y.Offset) }):Play()
			task.wait(0.36)
			n.Position = UDim2.new(-0.5, 0, n0.Y.Scale, n0.Y.Offset)
			w.Position = UDim2.new(-0.35, 0, w0.Y.Scale, w0.Y.Offset)
			local back = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(n, back, { Position = n0 }):Play()
			TweenService:Create(w, back, { Position = w0 }):Play()
			task.wait(5 + math.random() * 4)
		end
	end)
end

-- kit button feel: hover grow + sound, press squash, click bounce + burst (uses the kit's ButtonScale / HitTarget)
local function wire(frame, onClick)
	local sc = frame:FindFirstChild("ButtonScale") or new("UIScale", frame, { Name = "ButtonScale" })
	local hit = frame:FindFirstChild("HitTarget") or new("TextButton", frame, { Name = "HitTarget", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 })
	hit.AutoButtonColor = false
	local hovering, live = false, nil
	local function to(s, t, style)
		if live then live:Cancel() end
		live = TweenService:Create(sc, TweenInfo.new(t or 0.12, style or Enum.EasingStyle.Quad), { Scale = s })
		live:Play()
	end
	hit.MouseEnter:Connect(function() if TOUCH_ONLY() then return end hovering = true; to(1.06); play(hoverSnd) end) -- (no hover on phones: it would stick)
	hit.MouseLeave:Connect(function() hovering = false; to(1) end)
	hit.MouseButton1Down:Connect(function() to(0.9, 0.07) end)
	hit.Activated:Connect(function()
		play(clickSnd)
		burst(frame)
		sc.Scale = 0.9
		to(hovering and 1.06 or 1, 0.3, Enum.EasingStyle.Back)
		onClick()
	end)
	if frame.Name == "RebirthBonus" then
		shine(frame)
	else
		local bb = frame:FindFirstChild("ButtonBackground")
		local hl = bb and bb:FindFirstChild("BackgroundHighlights")
		if hl then hl.Visible = false end
	end
	return frame
end

------------------------------------------------------------
-- 3D GOLDEN FEATHER (the game's own feather model; the kit has no feather)
------------------------------------------------------------
local function feather3D(parent, size)
	local vf = new("ViewportFrame", parent, { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ZIndex = 4,
		Ambient = rgb(205, 205, 205), LightColor = rgb(120, 120, 120), LightDirection = Vector3.new(-0.4, -1, -0.6) })
	local m = Instance.new("Model")
	local tilt = CFrame.Angles(0, 0, math.rad(-32))
	local function part(sz, cf, color, shape)
		local p = Instance.new("Part")
		p.Anchored = true; p.Size = sz; p.CFrame = tilt * cf; p.Color = color; p.Material = Enum.Material.SmoothPlastic
		if shape then local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p end
		p.Parent = m
	end
	local O = 0.2 -- black outline (bigger copies behind)
	part(Vector3.new(1.25 + O * 2, 3.1 + O * 2, 0.2), CFrame.new(0, 0.35, -0.5), BLACK, true)
	part(Vector3.new(0.16 + O * 2, 1.6 + O, 0.2), CFrame.new(0, -1.55, -0.5), BLACK)
	part(Vector3.new(1.25, 3.1, 0.25), CFrame.new(0, 0.35, 0), rgb(255, 190, 25), true)
	part(Vector3.new(0.62, 2.7, 0.27), CFrame.new(-0.27, 0.42, 0.05), rgb(255, 232, 90), true)
	part(Vector3.new(0.09, 2.75, 0.3), CFrame.new(0.05, 0.25, 0.12), rgb(205, 120, 15))
	part(Vector3.new(0.16, 1.5, 0.25), CFrame.new(0, -1.5, 0), rgb(215, 125, 25))
	for _, b in ipairs({ { -0.33, 0.95, 35 }, { 0.36, 0.55, -35 }, { -0.36, -0.05, 35 }, { 0.33, -0.45, -35 } }) do
		part(Vector3.new(0.4, 0.06, 0.3), CFrame.new(b[1], b[2], 0.14) * CFrame.Angles(0, 0, math.rad(b[3])), rgb(215, 130, 10))
	end
	part(Vector3.new(0.16, 0.9, 0.3), CFrame.new(-0.34, 1.05, 0.16), rgb(255, 255, 240), true)
	m.Parent = vf
	local cf, sz = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 20
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, (math.max(sz.X, sz.Y) * 0.5) / math.tan(math.rad(10)) * 0.8), cf.Position)
	cam.Parent = vf
	vf.CurrentCamera = cam
	local base = m:GetPivot()
	local phase = math.random() * 6
	RunService.RenderStepped:Connect(function()
		if not vf.Parent then return end
		local t = os.clock()
		m:PivotTo(base * CFrame.Angles(0, math.sin(t * 1.3 + phase) * 0.18, math.sin(t * 0.9 + phase) * 0.05))
	end)
	return vf
end

-- a rectangle that fades out to the right (dark tint + coloured edge), like the reference counters
local function fadeBox(parent, pos, size, tint, edge, soft)
	if soft then tint = tint:Lerp(rgb(10, 10, 14), 0.55); edge = edge:Lerp(rgb(30, 30, 30), 0.35) end
	local f = new("Frame", parent, { Position = pos, Size = size, BackgroundColor3 = tint })
	local t0, t1 = soft and 0.45 or 0.25, soft and 0.72 or 0.55
	new("UIGradient", f, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t0), NumberSequenceKeypoint.new(0.65, t1), NumberSequenceKeypoint.new(1, 1) }) })
	local st = new("UIStroke", f, { Thickness = soft and 3 or 3.5, Color = edge, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	new("UIGradient", st, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.3), NumberSequenceKeypoint.new(1, 1) }) })
	return f
end
local function gradText(t, a, b)
	new("UIGradient", t, { Rotation = 90, Color = seq(a, b) })
	return t
end

local soonToast -- forward declared (defined below)
local wheelWin
local upWin, rbWin, dailyWin, indexWin, setWin, codesWin, giftWin, refreshUpgrades, refreshRebirth, refreshIndex
local jukeWin, openJukebox -- (12-14: the MUSIC button at the top left opens the jukebox too)
-- (12-12 e) the duck a "duck" reward really gives: the shop tier + plus, never above the big central duck (as the server)
local function rewardDuckTier(plus)
	local shop = player:GetAttribute("ShopTier") or player:GetAttribute("BuyTier") or 1
	return math.max(1, math.min(#Config.Levels, shop + (plus or 1), player:GetAttribute("CentralTier") or #Config.Levels))
end
local playWin, refreshPlaytime, refreshBadges, makeBadge
local helpWin, openHelp
local shopWin, openShop

------------------------------------------------------------
-- TOP: HOME button, production info (+ slot for future boosts / timers)
------------------------------------------------------------
local ICON_SCALE = 1.15 -- HOME, the top-left tiles and the right menu are drawn 15% bigger
do
	local holder = new("Frame", gui, { Name = "HomeHolder", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(260, 72) })
	new("UIScale", holder, { Scale = ICON_SCALE })
	local home = clone("Wide", holder, { Name = "Home", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(260, 72) })
	theme(home, "cyan")
	setImage(home.Icon, "home")
	home.Icon.AnchorPoint = Vector2.new(0.5, 0.5)
	home.Icon.Position = UDim2.new(0, 50, 0.46, 0)
	home.Icon.Size = UDim2.fromOffset(62, 62)
	home.Label.AnchorPoint = Vector2.new(0, 0.5)
	home.Label.Position = UDim2.new(0, 92, 0.46, 0)
	home.Label.Size = UDim2.new(1, -120, 0.54, 0)
	home.Label.Text = "Home"
	wire(home, function() Remotes.GoHome:FireServer() end)
end
local prodText = label(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(640, 30), Text = "" })
-- (12-13) SERVER RESTART banner: the creator scheduled a delayed restart (an update); the message + the time left
do
	local bar = new("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 160), Size = UDim2.fromOffset(620, 64), BackgroundColor3 = rgb(235, 120, 20), Visible = false, ZIndex = 40 })
	new("UICorner", bar, { CornerRadius = UDim.new(0, 12) })
	new("UIStroke", bar, { Thickness = 3, Color = BLACK })
	local msgL = label(bar, { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 32), Text = "", ZIndex = 41 })
	local timeL = label(bar, { Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 22), Text = "", TextColor3 = rgb(255, 245, 200), ZIndex = 41, StrokeT = 2 })
	task.spawn(function()
		while true do
			local at = workspace:GetAttribute("RestartAt")
			local left = at and (at - os.time()) or -1
			bar.Visible = left > 0
			if left > 0 then
				msgL.Text = "\u{26A0} " .. tostring(workspace:GetAttribute("RestartMsg") or "")
				timeL.Text = string.format("Server restarts in %d:%02d", left // 60, left % 60)
			end
			task.wait(1)
		end
	end)
end
-- (12-13) walking onto ANOTHER player's island: a red note under "Your Ducks lay" for 5 s (once each time you go in).
-- Each island has the attributes IslandCenter / IslandHalf (its ground area), so this works with streaming too.
do
	local awayText = label(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 128), Size = UDim2.fromOffset(640, 28), Text = "This is not your island!", TextColor3 = rgb(255, 85, 85), Visible = false })
	local lastOn, token = nil, 0
	task.spawn(function()
		while true do
			task.wait(0.3)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local mine = tonumber(player:GetAttribute("Plot"))
			local on
			if root and mine then
				for i = 1, 6 do
					local isl = i ~= mine and workspace:FindFirstChild("PlayerIsland" .. i)
					local c, h = isl and isl:GetAttribute("IslandCenter"), isl and isl:GetAttribute("IslandHalf")
					if c and h and math.abs(root.Position.X - c.X) <= h.X and math.abs(root.Position.Z - c.Z) <= h.Z then on = isl; break end
				end
			end
			if on ~= lastOn then
				lastOn = on
				token += 1
				local my = token
				awayText.Visible = on ~= nil
				if on then
					pop(awayText, 1.3)
					task.delay(5, function() if token == my then awayText.Visible = false end end)
				end
			end
		end
	end)
end
local boostRow = new("Frame", gui, { Name = "Boosts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 130), Size = UDim2.fromOffset(640, 30) })
new("UIListLayout", boostRow, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 30) })
-- active temporary coin boost (Daily Rewards): "x2 COINS BOOST 14:59"
do
	local boostText = label(boostRow, { Name = "CoinBoost", Size = UDim2.fromOffset(360, 30), Text = "", TextColor3 = rgb(255, 225, 80), Visible = false, ZIndex = 5 })
	task.spawn(function()
		while boostText.Parent do
			local ends, mult = player:GetAttribute("BoostEnds") or 0, player:GetAttribute("BoostMult") or 1
			local left = ends - os.time()
			if mult > 1 and left > 0 then
				boostText.Visible = true
				boostText.Text = "x" .. mult .. " COINS BOOST  " .. string.format("%d:%02d", math.floor(left / 60), left % 60)
			else
				boostText.Visible = false
			end
			task.wait(1)
		end
	end)
end

------------------------------------------------------------
-- TUTORIAL LOCK (12-10): until the 4 guide steps are done (GuideStep 5: buy a duck, eggs, deposit, collect)
-- the HUD menus can't be opened. Their buttons get a dark cover with a lock; pressing one says why. Every
-- window also refuses to open (win.open) while locked. The mystery-crate guide is NOT part of this.
------------------------------------------------------------
local lockables = {}
local function tutorialLocked()
	local s = player:GetAttribute("GuideStep")
	return s ~= nil and s < 5
end
local function lockToast() soonToast(nil, "Finish the tutorial first!", "lock") end
local function lockable(frame, onClick) -- registers a HUD button: covered + blocked while the tutorial runs
	local cover = new("Frame", frame, { Name = "TutorialLock", BackgroundColor3 = BLACK, BackgroundTransparency = 0.4, Size = UDim2.fromScale(1, 1), ZIndex = 18, Visible = false, Active = false })
	new("UICorner", cover, { CornerRadius = UDim.new(0.18, 0) })
	image(cover, "lock", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.6, 0.6), ZIndex = 19 })
	table.insert(lockables, cover)
	cover.Visible = tutorialLocked()
	return function(...)
		if tutorialLocked() then lockToast(); return end
		return onClick(...)
	end
end
do
	local wasLocked = tutorialLocked()
	player:GetAttributeChangedSignal("GuideStep"):Connect(function()
		local now = tutorialLocked()
		for _, c in ipairs(lockables) do
			if c.Visible and not now then -- unlock: the cover fades away
				local ic = c:FindFirstChildWhichIsA("ImageLabel")
				TweenService:Create(c, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
				if ic then TweenService:Create(ic, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play() end
				task.delay(0.55, function() if not tutorialLocked() then c.Visible = false; c.BackgroundTransparency = 0.4; if ic then ic.ImageTransparency = 0 end end end)
			elseif now then
				c.Visible = true
			end
		end
		if wasLocked and not now then task.delay(1.5, function() soonToast(nil, "All menus unlocked!", "check") end) end
		wasLocked = now
	end)
end

------------------------------------------------------------
-- TOP-LEFT: SETTINGS / CODES / GIFTS (small kit tiles, below Roblox's own top bar)
------------------------------------------------------------
local TOPLEFT_SCALE = 1.15 -- SETTINGS / CODES / GIFTS
-- (12-14) 5 smaller tiles (SETTINGS / CODES / GIFTS / MUSIC / HELP, Help on the far right), about as wide as the 4 before
local TL_TILE, TL_STEP = 56, 62
local topLeft = new("Frame", gui, { Name = "TopLeft", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(TL_STEP * 5 - (TL_STEP - TL_TILE), TL_TILE + 4) })
new("UIScale", topLeft, { Scale = TOPLEFT_SCALE })
local function smallTile(name, text, icon, themeName, x, onClick)
	local t = clone("Tile", topLeft, { Name = name, AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(TL_TILE, TL_TILE) })
	theme(t, themeName)
	setImage(t.Icon, icon)
	t.Label.Text = text
	return wire(t, lockable(t, onClick))
end
smallTile("Settings", "Settings", "i2_gear", "grey", 0, function() setWin.open() end)
smallTile("Codes", "Codes", "i2_ticket", "blue", TL_STEP, function() codesWin.open() end)
smallTile("Gifts", "Gifts", "i2_gift", "purple", TL_STEP * 2, function() giftWin.open() end)
do -- MUSIC: a white double note (with a dark shadow, like the kit icons) -> the jukebox window
	local mt = smallTile("Music", "Music", "rbxassetid://13780950231", "orange", TL_STEP * 3, function() if openJukebox then openJukebox() end end)
	local ic = topLeft.Music:FindFirstChild("Icon")
	if ic then
		local sh = ic:Clone()
		sh.Name = "IconShadow"
		sh.ImageColor3 = rgb(70, 35, 0)
		sh.Position = ic.Position + UDim2.fromOffset(2, 3)
		sh.ZIndex = math.max(1, ic.ZIndex - 1)
		sh.Parent = ic.Parent
	end
end
smallTile("Help", "Help", "i2_book", "green", TL_STEP * 4, function() openHelp() end)

------------------------------------------------------------
-- RIGHT: menu (kit tiles 2 x 2 + the wide LUCKY WHEEL button)
------------------------------------------------------------
local rightMenu = new("Frame", gui, { Name = "RightMenu", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, -30), Size = UDim2.fromOffset(204, 314) })
new("UIScale", rightMenu, { Scale = 1.1 })
local function tile(name, text, icon, themeName, x, y, onClick)
	local t = clone("Tile", rightMenu, { Name = name, AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(x, y) })
	theme(t, themeName)
	setImage(t.Icon, icon)
	t.Label.Text = text
	return wire(t, lockable(t, onClick))
end
tile("Daily", "Daily", "i2_calendar", "red", 0, 0, function() dailyWin.open() end)
tile("Playtime", "Playtime", "i2_calendarclock", "orange", 110, 0, function() refreshPlaytime(); playWin.open() end)
tile("Index", "Index", "i2_book", "blue", 0, 110, function() refreshIndex(); indexWin.open() end)
tile("Rebirth", "Rebirth", "i2_rebirth", "purple", 110, 110, function() refreshRebirth(); rbWin.open() end)
tile("Upgrades", "Upgrades", "i2_arrow", "green", 0, 220, function() refreshUpgrades(); upWin.open() end)
tile("LuckyWheel", "Wheel", "i2_wheel", "gold", 110, 220, function() wheelWin.open() end)
-- (12-12 c: the lake counter moved to the bottom left, next to the backpack: CrateBackpack script)

------------------------------------------------------------
-- LEFT: permanent Rebirth bonus (kit offer: shine + icon + label)
------------------------------------------------------------
-- as wide as the 3 tiles above it (left edge of SETTINGS to right edge of GIFTS), like LUCKY WHEEL under its tiles
local bonus = clone("Wide", gui, { Name = "RebirthBonus", AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(14, 60 + math.floor((TL_TILE + 4) * TOPLEFT_SCALE) + 22), Size = UDim2.fromOffset(math.floor(230 * TOPLEFT_SCALE), 80) }) -- just under SETTINGS / CODES / GIFTS
theme(bonus, "green")
bonus.Icon.Visible = false
bonus.Label.Position = UDim2.fromScale(0.5, 0.46)
bonus.Label.Size = UDim2.fromScale(0.86, 0.56)
bonus.Label.Text = "x2 Coins"
do
	local edge = bonus:FindFirstChild("OuterStroke")
	if edge then
		edge.Color = WHITE
		edge.Thickness = 4
		local g = new("UIGradient", edge, { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 60, 60)), ColorSequenceKeypoint.new(0.25, rgb(255, 200, 40)), ColorSequenceKeypoint.new(0.5, rgb(70, 220, 90)),
			ColorSequenceKeypoint.new(0.75, rgb(60, 150, 255)), ColorSequenceKeypoint.new(1, rgb(200, 80, 255)) }) })
		task.spawn(function() -- the rainbow edge turns slowly
			while bonus.Parent do g.Rotation = (g.Rotation + 2) % 360; task.wait(1 / 30) end
		end)
	end
end
local permTag = label(bonus, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(-8, -4), Size = UDim2.fromOffset(150, 30), Text = "PERMANENT!", TextColor3 = rgb(255, 90, 90), Rotation = -6, ZIndex = 30, StrokeT = 3 })
gradText(permTag, rgb(255, 140, 140), rgb(235, 40, 40))
local bonusPrice = label(bonus, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(180, 26), Text = "", ZIndex = 8, StrokeT = 2.5 })
local MarketplaceService = game:GetService("MarketplaceService")
local PASS = Config.X2_CASH.gamePassId
if PASS > 0 then
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, PASS, Enum.InfoType.GamePass)
		if ok and info and info.PriceInRobux then
			bonusPrice:SetAttribute("Price", "\u{E002} " .. info.PriceInRobux)
			if not player:GetAttribute("X2Cash") then bonusPrice.Text = "\u{E002} " .. info.PriceInRobux end
		end
	end)
end
do -- (12-11) friend code: the x2 Coins pass shows the 2-Robux friend price
	local function friendTag()
		if player:GetAttribute("FriendPrice") and not player:GetAttribute("OwnX2Coins") then bonusPrice.Text = "\u{E002} 2" end
	end
	player:GetAttributeChangedSignal("FriendPrice"):Connect(friendTag)
	task.delay(3, friendTag)
end
wire(bonus, lockable(bonus, function()
	if player:GetAttribute("X2Cash") and PASS > 0 then
		soonToast(nil, "Permanent x2 Coins is active!", "coin")
	elseif PASS > 0 then
		openShop("X2Coins") -- (the passes are bought in the Coin Shop)
	elseif game:GetService("RunService"):IsStudio() then
		-- no game pass yet: in Studio the button switches the x2 on / off to test it (server-gated)
		local ok, msg = Remotes:WaitForChild("DevToggleX2"):InvokeServer()
		soonToast(nil, tostring(msg), "coin")
	else
		soonToast(nil, "Permanent x2 Coins - coming soon!", "coin")
	end
end))

------------------------------------------------------------
-- BOTTOM LEFT: Rebirth, Golden Feathers (+ collected today / 500), Coins - each in a fading box
------------------------------------------------------------
local leftBottom = new("Frame", gui, { Name = "Counters", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.fromOffset(460, 210) })
local rbText = gradText(label(leftBottom, { Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(240, 40), Text = "Rebirth 0", TextXAlignment = Enum.TextXAlignment.Left, StrokeT = 3 }), rgb(255, 190, 235), rgb(225, 90, 200))

local fBox = fadeBox(leftBottom, UDim2.fromOffset(0, 46), UDim2.fromOffset(440, 62), rgb(95, 60, 5), rgb(215, 150, 20), true)
do -- the Golden Feather picture from the upgrade icons
	local fi = new("ImageLabel", fBox, { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Image = "rbxassetid://73903494426281", Position = UDim2.fromOffset(2, 1), Size = UDim2.fromOffset(60, 60), ZIndex = 5 })
	fi.ImageRectOffset = Vector2.new(math.floor(623 * 1023 / 1536), math.floor(351 * 1023 / 1536)); fi.ImageRectSize = Vector2.new(math.floor(324 * 1023 / 1536), math.floor(306 * 1023 / 1536))
end
local featherText = gradText(label(fBox, { Position = UDim2.fromOffset(70, 11), Size = UDim2.fromOffset(160, 40), Text = "0", TextXAlignment = Enum.TextXAlignment.Left, StrokeT = 3.5, ZIndex = 5 }), rgb(255, 245, 140), rgb(255, 170, 20))
label(fBox, { Position = UDim2.fromOffset(244, 4), Size = UDim2.fromOffset(150, 22), Text = "Collected", ZIndex = 5, StrokeT = 2.5 })
local dayBox = new("Frame", fBox, { Position = UDim2.fromOffset(244, 28), Size = UDim2.fromOffset(150, 30), BackgroundColor3 = rgb(40, 28, 5), ZIndex = 5 })
new("UIStroke", dayBox, { Thickness = 3, Color = rgb(215, 150, 20) })
local dayText = label(dayBox, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 0.8, 0), Text = "0 / " .. Config.FEATHERS_PER_DAY, ZIndex = 6, StrokeT = 2 })

local cBox = fadeBox(leftBottom, UDim2.fromOffset(0, 120), UDim2.fromOffset(420, 74), rgb(25, 80, 15), rgb(90, 200, 60), true)
local cCounter = cBox
image(cBox, "i2_coin", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(66, 66), ZIndex = 5 })
local coinsText = gradText(label(cBox, { Position = UDim2.fromOffset(76, 9), Size = UDim2.fromOffset(150, 56), Text = "0", TextXAlignment = Enum.TextXAlignment.Left, StrokeT = 3.5, ZIndex = 5 }), rgb(190, 255, 120), rgb(40, 210, 60))
local plusBtn = clone("Tile", cBox, { Name = "CoinShop", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 244, 0.5, -1), Size = UDim2.fromOffset(50, 50), ZIndex = 5 })
theme(plusBtn, "green")
setImage(plusBtn.Icon, "plus")
plusBtn.Icon.AnchorPoint = Vector2.new(0.5, 0.5)
plusBtn.Icon.Position = UDim2.new(0.5, 0, 0.5, -3)
plusBtn.Icon.Size = UDim2.fromScale(0.66, 0.66)
plusBtn.Label.Visible = false
do -- mirror the + picture left-right (a negative rect width flips it)
	local ic = plusBtn.Icon
	if ic.ImageRectSize.X > 0 then
		ic.ImageRectOffset = Vector2.new(ic.ImageRectOffset.X + ic.ImageRectSize.X, ic.ImageRectOffset.Y)
		ic.ImageRectSize = Vector2.new(-ic.ImageRectSize.X, ic.ImageRectSize.Y)
	end
end
wire(plusBtn, lockable(plusBtn, function() openShop() end))
local multText = gradText(label(cBox, { Position = UDim2.fromOffset(302, 21), Size = UDim2.fromOffset(100, 32), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }), rgb(170, 235, 255), rgb(70, 170, 255))
local gainTemplate = KIT.Counter.GainPopup

-- recent earnings: the kit's "+N" popup rises above the coin counter
local function pushEarning(amount)
	local g = gainTemplate:Clone()
	g.Name = "Gain"
	g.Visible = true
	g.Text = "+" .. Config.format(amount) .. "$"
	g.Position = UDim2.new(0, 78, 0, 0)
	g.ZIndex = 8
	g.Parent = cCounter
	pop(g, 0.5)
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(g, info, { Position = UDim2.new(0, 78, 0, -46), TextTransparency = 1 }):Play()
	local st = g:FindFirstChildOfClass("UIStroke")
	if st then TweenService:Create(st, info, { Transparency = 1 }):Play() end
	task.delay(1.45, function() g:Destroy() end)
end

------------------------------------------------------------
-- BOTTOM CENTRE: egg basket (kit slot card: eggs carried + box capacity)
------------------------------------------------------------
local basket = new("Frame", gui, { Name = "EggBasket", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(330, 222) })
local BASKET_EDGE = rgb(115, 62, 18) -- dark brown outline
-- the basket picture (eggs in a golden basket with an empty cream label): the picture has empty space around it,
-- so it is drawn bigger than the basket frame; the carried-eggs value sits on its cream label
-- the egg sign picture (a duck on a wooden board with an egg and an empty white label): the picture has empty space
-- above and below, so it is drawn bigger than its content; the carried-eggs value sits on the white label
local BASKET_IMG = "rbxassetid://115246763896827"
local IMG = 330
new("ImageLabel", basket, { Name = "BasketImage", BackgroundTransparency = 1, Image = BASKET_IMG, ScaleType = Enum.ScaleType.Fit,
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -0.2 * IMG), Size = UDim2.fromOffset(IMG, IMG), ZIndex = 2 })
local pill = new("Frame", basket, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (0.635 - 0.5) * IMG, 0, (0.585 - 0.2) * IMG), Size = UDim2.fromOffset(0.46 * IMG, 0.17 * IMG), BackgroundTransparency = 1, ZIndex = 6 })
local eggCount = label(pill, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 0.9, 0), Text = "0", TextColor3 = rgb(95, 50, 10), ZIndex = 7, StrokeT = 0 })
local boxBar = new("Frame", basket, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(200, 26), BackgroundColor3 = rgb(30, 30, 40) })
new("UICorner", boxBar, { CornerRadius = UDim.new(0, 8) })
new("UIStroke", boxBar, { Thickness = 3, Color = BLACK })
local boxFill = new("Frame", boxBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE })
new("UICorner", boxFill, { CornerRadius = UDim.new(0, 8) })
new("UIGradient", boxFill, { Rotation = 90, Color = seq(rgb(255, 225, 90), rgb(255, 145, 20)) })
local boxText = label(boxBar, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -12, 0.78, 0), Text = "Box 0 / 50", ZIndex = 3, StrokeT = 2.5 })

-- "+value" popups: every collected egg sends its worth up out of the basket, starting small and growing,
-- in the egg's own colour; a GOLDEN egg's number is gold and shows its multiplier. Exactly one number per egg.
local function eggPopup(value, mult, color)
	local golden = mult and mult > 1
	local c = typeof(color) == "Color3" and color or rgb(255, 235, 140)
	local text = "+" .. Config.format(math.floor(value + 0.5))
	if golden then text ..= "  x" .. string.format("%.1f", mult) end
	local w, h = golden and 300 or 230, golden and 54 or 44
	local x = (math.random() - 0.5) * 0.5
	local t = label(basket, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5 + x, 0, 0, 30), Size = UDim2.fromOffset(w, h), Text = text, ZIndex = 30, StrokeT = 0 })
	local top, bottom = c:Lerp(WHITE, 0.45), c
	if golden then top, bottom = rgb(255, 248, 170), rgb(255, 175, 20) end
	new("UIGradient", t, { Rotation = 90, Color = seq(top, bottom) })
	local st = new("UIStroke", t, { Thickness = golden and 4 or 3, Color = golden and rgb(110, 60, 0) or c:Lerp(BLACK, 0.72), LineJoinMode = Enum.LineJoinMode.Round })
	local sc = new("UIScale", t, { Scale = 0.3 })
	TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = golden and 1.15 or 1 }):Play()
	TweenService:Create(t, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5 + x * 1.3, 0, 0, golden and -70 or -48) }):Play()
	local fade = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.85)
	TweenService:Create(t, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(st, fade, { Transparency = 1 }):Play()
	task.delay(1.3, function() t:Destroy() end)
end
local Sounds = require(ReplicatedStorage.Shared:WaitForChild("Sounds"))
Remotes:WaitForChild("EggCollected").OnClientEvent:Connect(function(_, _, _, value, mult, color)
	Sounds.play("pickup")
	value = tonumber(value)
	if value then eggPopup(value, tonumber(mult) or 1, color) end
end)

------------------------------------------------------------
-- BOTTOM RIGHT: total ducks, counted in Original Ducks (Ninja = 3, Miner = 9 ...)
------------------------------------------------------------
local duckBox = fadeBox(gui, UDim2.new(1, -14, 1, -48), UDim2.fromOffset(236, 54), rgb(20, 70, 110), rgb(80, 180, 255))
duckBox.AnchorPoint = Vector2.new(1, 1)
duckBox:FindFirstChildOfClass("UIGradient").Rotation = 180 -- fades out to the left
duckBox:FindFirstChildOfClass("UIStroke"):FindFirstChildOfClass("UIGradient").Rotation = 180
local duckIcon = new("ViewportFrame", duckBox, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(52, 52), BackgroundTransparency = 1, ZIndex = 5,
	Ambient = rgb(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
do
	local ok, m = pcall(DuckOutfits.buildLevel, 1, CFrame.Angles(0, math.rad(200), 0), 1)
	if ok and m then
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m.Parent = duckIcon
		local cf, sz = m:GetBoundingBox()
		local cam = new("Camera", duckIcon, { FieldOfView = 30 })
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.1, 1) * ((sz.Magnitude * 0.5) / math.tan(math.rad(15)) * 0.8), cf.Position)
		duckIcon.CurrentCamera = cam
	end
end
local duckText = gradText(label(duckBox, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(170, 36), Text = "0 Ducks", TextXAlignment = Enum.TextXAlignment.Right, StrokeT = 3.5, ZIndex = 5 }), rgb(170, 235, 255), rgb(60, 160, 255))

-- (12-11 / 12-12) FRIEND BOOSTS, in a purple box above the duck counter: 3 pictures in a row (Production, Deposit, Coins),
-- the name under each and the multiplier under that. With Roblox friends in the server: x1.1 per friend (max x1.5) on
-- Production (1+ friends), Deposit (2+) and Coins (3+). A locked boost is grey and says how many friends it needs.
do
	local fb = fadeBox(gui, UDim2.new(1, -14, 1, -108), UDim2.fromOffset(236, 132), rgb(70, 30, 110), rgb(200, 120, 255))
	fb.Name = "FriendBoosts"
	fb.AnchorPoint = Vector2.new(1, 1)
	local gr = fb:FindFirstChildOfClass("UIGradient"); if gr then gr.Rotation = 180 end
	local sg = fb:FindFirstChildOfClass("UIStroke"); sg = sg and sg:FindFirstChildOfClass("UIGradient"); if sg then sg.Rotation = 180 end
	local title = gradText(label(fb, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(220, 22), Text = "FRIEND BOOST", ZIndex = 5, StrokeT = 2.5 }), rgb(240, 200, 255), rgb(190, 110, 255))
	local COLS = {
		{ kind = "production", icon = "upgrade", name = "Production" },
		{ kind = "deposit", icon = "egg_basic", name = "Deposit" },
		{ kind = "coins", icon = "coin", name = "Coins" },
	}
	local cells = {}
	for i, c in ipairs(COLS) do
		local x = 12 + (i - 1) * 72 + 36
		local ic = image(fb, c.icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 30), Size = UDim2.fromOffset(44, 44), ZIndex = 5 })
		local lock = image(fb, "lock", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + 14, 66), Size = UDim2.fromOffset(22, 22), ZIndex = 6 })
		local nm = label(fb, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 76), Size = UDim2.fromOffset(72, 18), Text = c.name, ZIndex = 5, StrokeT = 2 })
		local mult = label(fb, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 96), Size = UDim2.fromOffset(70, 26), Text = "", ZIndex = 5, StrokeT = 2.5 })
		cells[c.kind] = { icon = ic, lock = lock, name = nm, mult = mult }
	end
	local function refreshFriends()
		local n = math.clamp(tonumber(player:GetAttribute("FriendCount")) or 0, 0, Config.FRIEND_MAX)
		title.Text = n == 0 and "FRIEND BOOST" or ("FRIEND BOOST \u{2022} " .. n .. (n == 1 and " FRIEND" or " FRIENDS"))
		for _, c in ipairs(COLS) do
			local cell = cells[c.kind]
			local need = Config.FRIEND_NEED[c.kind]
			local m = Config.friendMult(n, c.kind)
			local on = m > 1
			cell.icon.ImageTransparency = on and 0 or 0.55
			cell.icon.ImageColor3 = on and WHITE or rgb(170, 170, 180)
			cell.lock.Visible = not on
			cell.name.TextTransparency = on and 0 or 0.3
			if on then
				cell.mult.Text = "x" .. string.format("%.1f", m)
				cell.mult.TextColor3 = rgb(130, 255, 110)
			else
				cell.mult.Text = need .. (need == 1 and " friend" or " friends")
				cell.mult.TextColor3 = rgb(185, 185, 200)
			end
		end
	end
	player:GetAttributeChangedSignal("FriendCount"):Connect(refreshFriends)
	refreshFriends()
end

------------------------------------------------------------
-- TOAST (kit toast: "coming soon" and quick messages)
------------------------------------------------------------
local toast = clone("Toast", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Visible = false, ZIndex = 40 })
local toastScale = toast.ToastScale
local toastId = 0
function soonToast(what, text, icon)
	toastId += 1
	local id = toastId
	toast.Message.Text = text or (what .. " - coming soon!")
	setImage(toast.Icon, icon or "gift")
	toast.Visible = true
	toastScale.Scale = 0.4
	TweenService:Create(toastScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(1.8, function()
		if toastId ~= id then return end
		TweenService:Create(toastScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.2, function() if toastId == id then toast.Visible = false end end)
	end)
end

------------------------------------------------------------
-- WINDOWS (kit window: coloured studded header with icon, title and X; dark studded body)
------------------------------------------------------------
local dim = new("TextButton", gui, { Name = "Dim", Text = "", AutoButtonColor = false, BackgroundColor3 = BLACK, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20 })
local openWin
-- CONSOLE / GAMEPAD: when a window opens with a controller, its first button is selected (move with the stick / D-pad,
-- A = press); B closes the window. The HUD buttons are reached with Roblox's UI navigation (the Select / View button).
local GuiService = game:GetService("GuiService")
local UIS_PAD = game:GetService("UserInputService")
local function usingGamepad()
	local t = UIS_PAD:GetLastInputType()
	return t.Name:find("Gamepad") ~= nil
end
local function firstButton(frame)
	local best, by, bx
	for _, d in ipairs(frame:GetDescendants()) do
		if d:IsA("GuiButton") and d.Selectable and d.Visible and d.AbsoluteSize.X > 4 then
			local vis, a = true, d.Parent
			while vis and a and a ~= frame do if a:IsA("GuiObject") and not a.Visible then vis = false end a = a.Parent end
			local isClose = d:FindFirstAncestor("CloseButton") ~= nil or d.Name == "CloseButton"
			if vis and not isClose then
				local p = d.AbsolutePosition
				if not best or p.Y < by - 4 or (math.abs(p.Y - by) <= 4 and p.X < bx) then best, by, bx = d, p.Y, p.X end
			end
		end
	end
	return best
end
-- (12-13) the crate menu (a crate in your hand) and the crate backpack are other ScreenGuis drawn ABOVE the HUD: while a
-- menu window is open they go behind it (and its dark background), so they never cover the window or its X button
local OVERLAY_ORDER = { CrateMenu = 6, CrateBackpack = 8 }
local function overlaysBehind(on)
	for name, order in pairs(OVERLAY_ORDER) do
		local g = player.PlayerGui:FindFirstChild(name)
		if g and g:IsA("ScreenGui") then g.DisplayOrder = on and 1 or order end
	end
end
local function closeWindow()
	if not openWin then return end
	local w = openWin
	openWin = nil
	overlaysBehind(false)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(w.frame) then GuiService.SelectedObject = nil end
	TweenService:Create(w.scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.6 }):Play()
	TweenService:Create(dim, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
	task.delay(0.15, function() if openWin ~= w then w.frame.Visible = false; if not openWin then dim.Visible = false end end end)
end
-- (clicking outside a menu does NOT close it: only its X button does - or B on a controller)
game:GetService("ContextActionService"):BindActionAtPriority("DuckCloseWindow", function(_, state)
	if state ~= Enum.UserInputState.Begin or not openWin then return Enum.ContextActionResult.Pass end
	closeWindow()
	return Enum.ContextActionResult.Sink
end, false, 3000, Enum.KeyCode.ButtonB)

local refitWindows -- (below)
-- a window never goes off a small screen (phones): it shrinks to fit between Roblox's top bar and the bottom
local allWindows = {}
local function windowFit(win)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 800)
	local s = math.max(hudScale.Scale, 0.01)
	local vw, vh = vp.X / s, vp.Y / s -- (the HUD's own units)
	local top = 58 / s + 6 -- (Roblox's top bar, fixed)
	local f = win.frame
	local cy = f.Position.Y.Scale * vh + f.Position.Y.Offset
	local cx = f.Position.X.Scale * vw + f.Position.X.Offset
	local hw, hh = f.Size.X.Offset / 2, f.Size.Y.Offset / 2
	local fit = math.min(1, (cy - top) / hh, (vh - cy - 6) / hh, (cx - 6) / hw, (vw - cx - 6) / hw)
	return math.max(0.4, fit)
end
refitWindows = function()
	for _, win in ipairs(allWindows) do
		if win.frame.Visible then win.scale.Scale = windowFit(win) end
	end
end
local function window(title, themeName, icon, w, h, template)
	local win = {}
	table.insert(allWindows, win)
	local f = clone(template or "Window", gui, { Name = title .. "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromOffset(w, h), Visible = false, ZIndex = 21 })
	local hd = f:FindFirstChild("Header")
	if hd then
		theme(hd, themeName)
		hd.Title.Text = title
		hd.TitleShadow.Text = title
		setImage(hd.Icon, icon)
		wire(hd.CloseButton, closeWindow)
	elseif f:FindFirstChild("CloseButton") then
		wire(f.CloseButton, closeWindow)
	end
	win.body = f:FindFirstChild("Body") or f
	win.msg = label(win.body, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -40, 0, 26), Text = "", ZIndex = 30 })
	win.scale = f:FindFirstChild("PopScale") or new("UIScale", f, { Name = "PopScale" })
	win.frame = f
	function win.open()
		if tutorialLocked() and not win.always then lockToast(); return end -- (no menu until the 4 tutorial steps are done)
		if openWin == win then return end -- (already open: only the X closes it)
		if openWin then openWin.frame.Visible = false end
		openWin = win
		overlaysBehind(true)
		dim.Visible = true
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.45 }):Play()
		f.Visible = true
		local fit = windowFit(win)
		win.scale.Scale = 0.5 * fit
		TweenService:Create(win.scale, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = fit }):Play()
		if usingGamepad() then -- (controller: select the window's first button)
			task.delay(0.3, function() if openWin == win then GuiService.SelectedObject = firstButton(f) end end)
		end
	end
	function win.flash(t, good)
		win.msg.Text = t
		win.msg.TextColor3 = good and rgb(150, 255, 110) or rgb(255, 120, 120)
		pop(win.msg, 1.3)
		task.delay(2.5, function() if win.msg.Text == t then win.msg.Text = "" end end)
	end
	return win
end

local REASONS = {
	["no price"] = "Coming soon!", ["not enough feathers"] = "Not enough Golden Feathers!", ["max level"] = "Already at max level!",
	["requirements not set"] = "Rebirth is coming soon!", ["not enough coins"] = "You need more Coins!",
	["not enough ducks discovered"] = "Discover more ducks first!", ["max rebirths"] = "You reached the max Rebirth!",
	["too fast"] = "Please wait a moment...", ["transform first"] = "Transform further first!", ["not enough ducks"] = "You need more Ducks!",
	["claimed"] = "Already claimed today - come back tomorrow!", ["discover first"] = "Discover that duck first!",
	-- (12-12 g) Sky Pond
	["sky pond"] = "Buy the SKY POND in Upgrades first!", ["sky upkeep"] = "Pay the Sky Pond upkeep in Upgrades first!",
	["upkeep paid"] = "Upkeep already paid for this Rebirth!", ["not yet"] = "Not available yet!", ["no sky pond"] = "Buy the Sky Pond first!",
}
-- (12-12 g) a small 3D picture of the SKY POND (ReplicatedStorage.Assets.SkyPondPreview) for the Upgrades / Rebirth cards
local function skyPondPic(parent, props)
	local vf = new("ViewportFrame", parent, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = rgb(205, 205, 205), LightColor = WHITE, LightDirection = Vector3.new(-0.4, -1, -0.6), ZIndex = 8 })
	for k, v in pairs(props or {}) do vf[k] = v end
	local src = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("SkyPondPreview")
	if src then
		local m = src:Clone()
		m:PivotTo(CFrame.Angles(0, math.rad(-35), 0))
		m.Parent = vf
		local cf, sz = m:GetBoundingBox()
		local cam = new("Camera", vf, { FieldOfView = 30 })
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0.55, 1).Unit * (sz.Magnitude * 0.5 / math.tan(math.rad(15)) * 0.95), cf.Position)
		vf.CurrentCamera = cam
	end
	return vf
end

-- UPGRADES window (like the reference): 2 columns of bright coloured lego cards that scroll. Each card: name
-- (top left), a big picture (left), "now > next" (right) above a purple button with a feather and the price
-- (coins for Cash Storage); MAX at the last level. Pictures: one image sheet (UPGRADE_ICON_SHEET, 4 x 3 cells
-- of 256 px); until it is set, simple drawn / kit pictures are used.
local UPGRADE_ICON_SHEET = "rbxassetid://73903494426281" -- the user's 9 icons (transparent PNG) -- rbxassetid of DuckEvolution_upgrade_icons.png (set when it's uploaded)
local UPGRADE_ICON_SCALE = 1023 / 1536 -- (Roblox stores the 1536 x 1024 picture at 1023 x 682)
local UP_ICON_RECT = { -- x, y, w, h of each picture in the ORIGINAL 1536 x 1024 image
	EggStorage = { 171, 11, 371, 337 }, ProductionSpeed = { 572, 12, 399, 329 }, CashStorage = { 1018, 25, 372, 314 },
	OfflineEarnings = { 168, 350, 367, 308 }, GoldenLuck = { 623, 351, 324, 306 }, GoldenEggChance = { 1026, 356, 366, 293 },
	EggValue = { 173, 677, 374, 310 }, CrateDrops = { 612, 670, 349, 336 }, IncubatorSpeed = { 1038, 659, 405, 347 },
}
UP_ICON_RECT.Feather = UP_ICON_RECT.GoldenLuck
UP_ICON_RECT.SkyEggStorage = UP_ICON_RECT.EggStorage -- (12-12 g)
UP_ICON_RECT.ProcessorBoost = UP_ICON_RECT.ProductionSpeed
local UP_ICON_CELL = {} -- (ids that have a picture in the image)
for id in pairs(UP_ICON_RECT) do UP_ICON_CELL[id] = id end
local function sheetIcon(parent, cell, props)
	local r = UP_ICON_RECT[cell]
	local k = UPGRADE_ICON_SCALE
	local img = new("ImageLabel", parent, { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Image = UPGRADE_ICON_SHEET,
		ImageRectOffset = Vector2.new(math.floor(r[1] * k), math.floor(r[2] * k)), ImageRectSize = Vector2.new(math.floor(r[3] * k), math.floor(r[4] * k)) })
	for key, v in pairs(props or {}) do img[key] = v end
	return img
end
local HAS_SHEET = UPGRADE_ICON_SHEET ~= ""
local CARD_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local function cardLabel(parent, props)
	local t = new("TextLabel", parent, { BackgroundTransparency = 1, FontFace = CARD_FONT, TextColor3 = WHITE, TextScaled = true })
	local th = 3
	for k, v in pairs(props or {}) do if k == "StrokeT" then th = v else t[k] = v end end
	new("UIStroke", t, { Thickness = th, Color = rgb(25, 20, 35), LineJoinMode = Enum.LineJoinMode.Round })
	return t
end
local UP_COLORS = { -- bright, like the reference cards
	green = rgb(105, 210, 80), red = rgb(240, 100, 100), blue = rgb(95, 165, 240), yellow = rgb(245, 222, 95), purple = rgb(180, 100, 245),
	pink = rgb(248, 130, 205), orange = rgb(255, 168, 55), teal = rgb(70, 205, 190), gold = rgb(248, 196, 60), cyan = rgb(85, 205, 245), brown = rgb(220, 150, 85),
}
local CARD_W, CARD_H, CARD_GAP = 420, 196, 16
upWin = window("Upgrades", "purple", "upgrade", 2 * CARD_W + 3 * CARD_GAP + 14, 610)
do -- header picture: the Golden Feather (the upgrades currency) instead of the arrow
	local hd = upWin.frame:FindFirstChild("Header")
	local ic = hd and hd:FindFirstChild("Icon")
	if ic then
		if HAS_SHEET then
			local r, k = UP_ICON_RECT.Feather, UPGRADE_ICON_SCALE
			ic.Image = UPGRADE_ICON_SHEET; ic.ScaleType = Enum.ScaleType.Fit
			ic.ImageRectOffset = Vector2.new(math.floor(r[1] * k), math.floor(r[2] * k)); ic.ImageRectSize = Vector2.new(math.floor(r[3] * k), math.floor(r[4] * k))
		else
			ic.ImageTransparency = 1
			local f = feather3D(ic, math.max(40, math.floor(ic.AbsoluteSize.Y > 0 and ic.AbsoluteSize.Y or 64)))
			f.Size = UDim2.fromScale(1, 1)
		end
	end
end
local function pct(v) local s2 = string.format("%.2f", v * 100):gsub("%.?0+$", ""); return s2 .. "%" end
local function mult(v) local s2 = string.format("%.2f", v):gsub("%.?0+$", ""); return s2 .. "x" end
local function shortDuck(level)
	local lv = Config.Levels[math.clamp(level, 1, #Config.Levels)]
	return (lv.name:gsub(" Duck$", ""))
end
local function upFormat(id, v)
	if id == "EggStorage" then return tostring(v) .. " eggs" end
	if id == "CashStorage" then return "$" .. Config.format(v) end
	if id == "OfflineEarnings" then return pct(v) end
	if id == "GoldenLuck" then return "+" .. pct(v) end
	if id == "GoldenEggChance" then return pct(Config.RARE_EGG_BASE_CHANCE + v) end
	if id == "CrateDrops" then return "+" .. math.floor((v - 1) * 100 + 0.5) .. "%" end -- (extra chance of a crate per egg)
	if id == "RebirthStartDuck" then return "+$" .. Config.format(Config.headStartCoins(v, (player:GetAttribute("Rebirths") or 0) + 1)) end -- (12-12 g: start coins)
	if id == "SkyEggStorage" then return tostring(v) .. " eggs" end
	if id == "BulkBuy" then return "x" .. Config.format(v) end
	if id == "CrateBackpack" then return v <= 0 and "Locked" or (tostring(v) .. (v == 1 and " crate" or " crates")) end
	return mult(v)
end
-- fallback pictures (used until the icon sheet is uploaded)
local function eggShape(parent, pos, size, top, bottom, z)
	local e = new("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundColor3 = WHITE, ZIndex = z or 5 })
	new("UICorner", e, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", e, { Thickness = 3, Color = rgb(110, 65, 25) })
	new("UIGradient", e, { Rotation = 60, Color = seq(top, bottom) })
	return e
end
local function fallbackIcon(id, box)
	if id == "GoldenLuck" then local f = feather3D(box, 110); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); return end
	if id == "EggStorage" then
		image(box, "crate", { Size = UDim2.fromScale(0.95, 0.7), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), ZIndex = 6 })
		eggShape(box, UDim2.fromScale(0.5, 0.32), UDim2.fromScale(0.42, 0.52), rgb(255, 252, 238), rgb(255, 205, 140), 5)
		return
	end
	local ic = ({ ProductionSpeed = "egg_basic", CashStorage = "cash", OfflineEarnings = "calendar", GoldenEggChance = "egg_golden", EggValue = "coin",
		CrateDrops = "question", IncubatorSpeed = "fire", RebirthBoost = "rebirth", CrateBackpack = "crate" })[id] or "star"
	image(box, ic, { Size = UDim2.fromScale(0.95, 0.95), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
end
local function duckIcon(box, level)
	local vf = new("ViewportFrame", box, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6,
		Ambient = rgb(200, 200, 200), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
	local function show(lv)
		vf:ClearAllChildren()
		local ok, m = pcall(DuckOutfits.buildLevel, lv, CFrame.Angles(0, math.rad(200), 0), 1)
		if not (ok and m) then return end
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m.Parent = vf
		local cf, sz = m:GetBoundingBox()
		local cam = new("Camera", vf, { FieldOfView = 30 })
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.1, 1) * ((sz.Magnitude * 0.5) / math.tan(math.rad(15)) * 0.85), cf.Position)
		vf.CurrentCamera = cam
	end
	show(level)
	return show
end
local function upIcon(id, box)
	if id == "RebirthStartDuck" then image(box, "i2_coin", { Size = UDim2.fromScale(0.9, 0.9), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 }); return end
	if id == "SkyPond" then skyPondPic(box, { ZIndex = 6 }); return end
	if id == "BulkBuy" then duckIcon(box, 1); return end
	-- (12-13) green double "up" chevrons (like the reference), drawn with bars, at the top right of a picture
	local function upChevrons(parent)
		local holder = new("Frame", parent, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1.14, -0.08), Size = UDim2.fromScale(0.48, 0.52), ZIndex = 9 })
		-- each chevron = 2 bars that meet at the tip; the dark outline is a slightly bigger copy BEHIND both bars, so
		-- the two halves join into one piece (no line in the middle)
		for k = 0, 1 do
			local y = 0.3 + k * 0.4
			for pass = 1, 2 do
				for side = -1, 1, 2 do
					local outline = pass == 1
					local bar = new("Frame", holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5 + side * 0.16, 0, y, 0),
						Size = outline and UDim2.new(0.56, 6, 0.24, 6) or UDim2.fromScale(0.56, 0.24), Rotation = side * 42, BorderSizePixel = 0,
						BackgroundColor3 = outline and Color3.fromRGB(20, 70, 25) or Color3.fromRGB(80, 235, 70), ZIndex = outline and 9 or 10 })
					new("UICorner", bar, { CornerRadius = UDim.new(0.5, 0) })
					if not outline then new("UIGradient", bar, { Rotation = 90, Color = seq(Color3.fromRGB(175, 255, 125), Color3.fromRGB(45, 195, 55)) }) end
				end
			end
		end
		return holder
	end
	if id == "FeatherBoost" then -- the Golden Luck feather + up chevrons
		if HAS_SHEET and UP_ICON_CELL.GoldenLuck then
			sheetIcon(box, UP_ICON_CELL.GoldenLuck, { Size = UDim2.fromScale(0.86, 0.86), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.4, 0.58), ZIndex = 6 })
		else
			local f = feather3D(box, 100); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.45, 0.55)
		end
		upChevrons(box)
		return
	end
	if id == "WalkSpeed" then -- a white running man (with a dark shadow) + up chevrons
		local RUN = "rbxassetid://123652566388954"
		new("ImageLabel", box, { BackgroundTransparency = 1, Image = RUN, ImageColor3 = Color3.fromRGB(25, 30, 45), ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.4, 4, 0.6, 5), Size = UDim2.fromScale(0.8, 0.8), ZIndex = 6 })
		new("ImageLabel", box, { BackgroundTransparency = 1, Image = RUN, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.4, 0.6), Size = UDim2.fromScale(0.8, 0.8), ZIndex = 7 })
		upChevrons(box)
		return
	end
	if HAS_SHEET and UP_ICON_CELL[id] then
		sheetIcon(box, UP_ICON_CELL[id], { Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	else
		fallbackIcon(id, box)
	end
end
-- a lego surface (rows of little squares) on a coloured panel
local function studs(parent, col, w, h, step, size, z)
	for y = 6, h - size, step do
		for x = 6, w - size, step do
			local st = new("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = col:Lerp(WHITE, 0.18), BackgroundTransparency = 0.55, ZIndex = z })
			new("UICorner", st, { CornerRadius = UDim.new(0, 3) })
			new("UIStroke", st, { Thickness = 1.5, Color = col:Lerp(BLACK, 0.22), Transparency = 0.45 })
		end
	end
end
local upScroll = new("ScrollingFrame", upWin.body, { Name = "UpgradeList", BackgroundTransparency = 1, Position = UDim2.fromOffset(CARD_GAP, CARD_GAP), Size = UDim2.new(1, -CARD_GAP, 1, -CARD_GAP - 40),
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 10,
	ScrollBarImageColor3 = rgb(255, 255, 255), ZIndex = 22 })
new("UIGridLayout", upScroll, { CellSize = UDim2.fromOffset(CARD_W, CARD_H), CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP), SortOrder = Enum.SortOrder.LayoutOrder })
new("UIPadding", upScroll, { PaddingBottom = UDim.new(0, CARD_GAP), PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2) })
local BTN_PURPLE = rgb(170, 85, 255)
local STUDS_IMG = "rbxassetid://112234904981076" -- the kit's lego studs (raised / sunk), tiled
-- card colours by POSITION (2 columns): never the same colour as the card beside or above it
local CARD_COLORS = { "green", "orange", "blue", "teal", "red", "yellow", "pink", "green", "blue", "purple", "orange", "red", "teal", "yellow" }
-- lego studs drawn as little squares. "grid": rows of studs that alternate RAISED (lighter, shadow below) and
-- SUNK (dark square, shadow on top), like the reference cards. "two": just 2 raised studs, very soft.
local function stud(parent, x, y, size, col, raised, z, soft)
	local f = new("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), ZIndex = z,
		BackgroundColor3 = raised and col:Lerp(WHITE, 0.12) or col:Lerp(BLACK, 0.3), BackgroundTransparency = soft and 0.75 or (raised and 0.5 or 0.62) })
	new("UICorner", f, { CornerRadius = UDim.new(0, 4) })
	local sh = new("Frame", f, { Size = UDim2.new(1, 0, 0, math.max(3, math.floor(size * 0.18))), ZIndex = z,
		BackgroundColor3 = BLACK, BackgroundTransparency = soft and 0.85 or (raised and 0.72 or 0.7) })
	if raised then sh.AnchorPoint = Vector2.new(0, 1); sh.Position = UDim2.fromScale(0, 1) end
	new("UICorner", sh, { CornerRadius = UDim.new(0, 3) })
	return f
end
local function studGrid(parent, col, w, h, step, size, z)
	local cols = math.floor((w - 12) / step)
	local rows = math.floor((h - 12) / step)
	local ox, oy = math.floor((w - (cols - 1) * step - size) / 2), math.floor((h - (rows - 1) * step - size) / 2)
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do stud(parent, ox + c * step, oy + r * step, size, col, (r + c) % 2 == 0, z) end
	end
end
-- a "3D" lego panel: the coloured face on a darker band (the shadow below it); one light black outline around
-- the whole piece and no line between the face and the band (a soft dark fade hides the join)
local DEPTH = 7
local function panel3D(parent, col, props, studMode, round, w, h)
	local holder = new("Frame", parent, { BackgroundTransparency = 1, ZIndex = 23 })
	for k, v in pairs(props or {}) do holder[k] = v end
	local z = holder.ZIndex
	local base = new("Frame", holder, { Name = "Base", Size = UDim2.fromScale(1, 1), BackgroundColor3 = col:Lerp(BLACK, 0.52), ZIndex = z })
	local face = new("Frame", holder, { Name = "Face", Size = UDim2.new(1, 0, 1, -DEPTH), BackgroundColor3 = col, ZIndex = z + 1 })
	if round then
		new("UICorner", base, { CornerRadius = UDim.new(0, round) })
		new("UICorner", face, { CornerRadius = UDim.new(0, round) })
	end
	new("UIStroke", base, { Thickness = 2.5, Color = BLACK, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	-- light on top, a soft dark fade at the bottom of the face (blends into the band)
	local light = new("Frame", face, { Size = UDim2.fromScale(1, 0.45), BackgroundColor3 = WHITE, ZIndex = z + 1 })
	if round then new("UICorner", light, { CornerRadius = UDim.new(0, round) }) end
	new("UIGradient", light, { Rotation = 90, Transparency = NumberSequence.new(0.84, 1) })
	local fade = new("Frame", face, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.22), BackgroundColor3 = BLACK, ZIndex = z + 1 })
	new("UIGradient", fade, { Rotation = 90, Transparency = NumberSequence.new(1, 0.82) })
	if studMode then -- the kit's lego studs, tiled (studMode = tile size in px)
		local st = new("ImageLabel", face, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = STUDS_IMG, ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(studMode, studMode), ImageColor3 = WHITE, ImageTransparency = 0.1, ZIndex = z + 1 })
		if round then new("UICorner", st, { CornerRadius = UDim.new(0, round) }) end
	end
	return holder, face
end
-- (12-10) the same dark see-through body as Upgrades, for other windows (Welcome Back, Daily, Playtime, Index, Rebirth)
local function darkBody(win)
	win.frame.BackgroundColor3 = rgb(15, 15, 22)
	win.frame.BackgroundTransparency = 0.35
	local bs = win.frame:FindFirstChild("BodyStuds")
	if bs then bs.ImageTransparency = 1 end
end
-- the window body: only a dark see-through background (no studs)
upWin.frame.BackgroundColor3 = rgb(15, 15, 22)
upWin.frame.BackgroundTransparency = 0.35
do
	local bs = upWin.frame:FindFirstChild("BodyStuds")
	if bs then bs.ImageTransparency = 1 end
	-- purple header: no dense studs, just 2 soft studs; close button: no shine, bold darker X
	local hd = upWin.frame:FindFirstChild("Header")
	if hd then
		local cb = hd:FindFirstChild("CloseButton")
		if cb then
			local cbb = cb:FindFirstChild("ButtonBackground")
			if cbb then
				cbb.ImageTransparency = 1
				local hl = cbb:FindFirstChild("BackgroundHighlights"); if hl then hl.Visible = false; hl:ClearAllChildren() end
				local g = cbb:FindFirstChild("BackgroundGradient"); if g then g.Color = seq(rgb(205, 40, 50), rgb(150, 18, 30)) end
				local inner = cbb:FindFirstChild("InnerStroke"); if inner then inner.Transparency = 0.6 end
			end
			cb.BackgroundColor3 = rgb(110, 10, 22)
			local x = cb:FindFirstChild("Label")
			if x then
				x.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Heavy)
				x.Size = UDim2.fromScale(0.7, 0.7)
				x.TextColor3 = rgb(235, 235, 240)
				local o = x:FindFirstChild("TextOutline"); if o then o.Thickness = 4 end
			end
		end
	end
end
-- (12-12 h) UPGRADE FEEDBACK: after buying a level, the real effect in game numbers ("Processor: $0.255/s -> $0.260/s")
-- in the window, and the thing it changes lights up on the island (glow + sparkles + a rising "+..." text)
local UpFX = {}
do
	local function n2(v) return (v < 10 and string.format("%.3f", v) or (v < 1000 and string.format("%.2f", v) or Config.format(v))):gsub("(%.%d-)0+$", "%1"):gsub("%.$", "") end
	local function pc(v) return (string.format("%.2f", v * 100):gsub("(%.%d-)0+$", "%1"):gsub("%.$", "")) .. "%" end
	local function val(id, l) return Config.upgradeValue(id, l) end
	-- what changes, in the game's own numbers (before -> after)
	function UpFX.text(id, a, b)
		local ups = decode("Upgrades")
		if id == "EggStorage" then return "Egg box: " .. val(id, a) .. " -> " .. val(id, b) .. " eggs" end
		if id == "SkyEggStorage" then return "Sky Pond box: " .. val(id, a) .. " -> " .. val(id, b) .. " eggs" end
		if id == "ProductionSpeed" then return "Ducks lay every " .. n2(Config.DUCK_EGG_INTERVAL / val(id, a)) .. "s -> " .. n2(Config.DUCK_EGG_INTERVAL / val(id, b)) .. "s" end
		if id == "OfflineEarnings" then return "Offline income: " .. pc(val(id, a)) .. " -> " .. pc(val(id, b)) end
		if id == "GoldenLuck" then return "Feather chance per egg: +" .. pc(val(id, a)) .. " -> +" .. pc(val(id, b)) end
		if id == "GoldenEggChance" then return "Golden eggs: " .. pc(Config.RARE_EGG_BASE_CHANCE + val(id, a)) .. " -> " .. pc(Config.RARE_EGG_BASE_CHANCE + val(id, b)) end
		if id == "EggValue" then return "Every egg is worth x" .. n2(val(id, a)) .. " -> x" .. n2(val(id, b)) end
		if id == "CrateDrops" then
			local CC = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
			return "Crate chance per big egg: " .. pc(CC.CENTRAL_EGG_CHANCE * val(id, a)) .. " -> " .. pc(CC.CENTRAL_EGG_CHANCE * val(id, b))
		end
		if id == "IncubatorSpeed" then
			local CC = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
			return "Crates hatch in " .. n2(CC.INCUBATE_BASE / val(id, a)) .. "s -> " .. n2(CC.INCUBATE_BASE / val(id, b)) .. "s"
		end
		if id == "ProcessorBoost" then
			local sp = val("ProcessorSpeed", tonumber(ups.ProcessorSpeed) or 0)
			return "Processor: $" .. n2(sp * val(id, a)) .. "/s -> $" .. n2(sp * val(id, b)) .. "/s"
		end
		if id == "BulkBuy" then return "BUY 25 now buys " .. Config.format(25 * val(id, b)) .. " ducks (was " .. Config.format(25 * val(id, a)) .. ")" end
		if id == "RebirthStartDuck" then return "Next Rebirth starts with $" .. Config.format(Config.headStartCoins(val(id, b), (player:GetAttribute("Rebirths") or 0) + 1)) end
		if id == "CrateBackpack" then return "Backpack: " .. val(id, a) .. " -> " .. val(id, b) .. (val(id, b) == 1 and " crate" or " crates") end
		if id == "WalkSpeed" then return "Walk speed: x" .. n2(val(id, a)) .. " -> x" .. n2(val(id, b)) end
		if id == "FeatherBoost" then return "Golden Feathers: x" .. n2(val(id, a)) .. " -> x" .. n2(val(id, b)) end
		return nil
	end
	-- the island part that shows the change
	local function myIsland() return workspace:FindFirstChild("PlayerIsland" .. tostring(player:GetAttribute("Plot") or 0)) end
	local function targets(id)
		local isl = myIsland()
		if not isl then return {} end
		local function f(...)
			local o = isl
			for _, n in ipairs({ ... }) do o = o and o:FindFirstChild(n) end
			return o
		end
		local ducks = f("Runtime", "Ducks")
		local big = ducks and ducks:FindFirstChild("CentralDuck")
		if id == "EggStorage" then return { f("Lake", "Collector") } end
		if id == "SkyEggStorage" then return { f("SkyPond", "SkyLake", "Collector") } end
		if id == "ProductionSpeed" or id == "GoldenEggChance" then
			local t = { big, ducks and ducks:FindFirstChild("SkyCentralDuck") }
			if ducks then for _, m in ipairs(ducks:GetChildren()) do if m ~= big and #t < 14 then table.insert(t, m) end end end
			return t
		end
		if id == "EggValue" then return { f("ShopButtons", "DepositButton") } end
		if id == "CrateDrops" then return { big } end
		if id == "IncubatorSpeed" then return { f("Machines", "Incubator") } end
		if id == "ProcessorBoost" then return { f("Processor", "Board"), f("Processor", "SpeedButton") } end
		if id == "BulkBuy" then local bb = f("BuyButtons"); local t = {} if bb then for _, b in ipairs(bb:GetChildren()) do if b:GetAttribute("Amount") then table.insert(t, b) end end end return t end
		return {}
	end
	local function glow(obj, color, tag)
		if not obj then return end
		local h = Instance.new("Highlight")
		h.FillColor, h.OutlineColor = color, Color3.new(1, 1, 1)
		h.FillTransparency, h.OutlineTransparency = 0.45, 0
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee = obj
		h.Parent = obj
		TweenService:Create(h, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		game:GetService("Debris"):AddItem(h, 2.4)
		local pos = obj:IsA("Model") and obj:GetPivot().Position or obj.Position
		local size = obj:IsA("Model") and select(2, obj:GetBoundingBox()) or obj.Size
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(pos + Vector3.new(0, size.Y / 2 + 1, 0))
		p.Parent = workspace
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Speed = NumberRange.new(6, 14)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = 0
		e.Parent = p
		e:Emit(40)
		if tag then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(260, 46)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.Parent = p
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
			t.TextScaled = true
			t.TextColor3 = color
			t.Text = tag
			local st = Instance.new("UIStroke", t); st.Thickness = 3
			t.Parent = bb
			TweenService:Create(bb, TweenInfo.new(2, Enum.EasingStyle.Quad), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
			TweenService:Create(t, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
			TweenService:Create(st, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		end
		game:GetService("Debris"):AddItem(p, 2.5)
	end
	function UpFX.play(id, a, b)
		local color = Color3.fromRGB(255, 225, 90)
		local tag = "UPGRADED!"
		for k, obj in ipairs(targets(id)) do glow(obj, color, k == 1 and tag or nil) end
		-- HUD numbers that change: pop them
		if id == "ProductionSpeed" or id == "GoldenEggChance" or id == "EggValue" then pop(prodText, 1.3) end
		if id == "CrateBackpack" then
			local row = player.PlayerGui:FindFirstChild("LakeCounterRow")
			local btn = row and row:FindFirstChild("BackpackButton")
			if btn then pop(btn, 1.35) end
		end
	end
end
local upRows = {}
local order = 0
for _, id in ipairs(Config.UPGRADE_ORDER) do
	local u = Config.UPGRADES[id]
	if u.inMenu == false then continue end
	order += 1
	local col = UP_COLORS[CARD_COLORS[(order - 1) % #CARD_COLORS + 1]] or UP_COLORS.purple
	local card, face = panel3D(upScroll, col, { Name = id, LayoutOrder = order, ZIndex = 23 }, 120, 6, CARD_W, CARD_H)
	local title = cardLabel(face, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -150, 0, 44), Text = u.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 30, StrokeT = 3.5 })
	new("UITextSizeConstraint", title, { MaxTextSize = 38 })
	-- (12-13) the level bought so far ("Lv 3/10"; "Lv 37" when there is no limit)
	local lvlL = cardLabel(face, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(128, 32), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rgb(255, 240, 150), ZIndex = 30, StrokeT = 3 })
	new("UITextSizeConstraint", lvlL, { MaxTextSize = 28 })
	local icon = new("Frame", face, { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 56), Size = UDim2.fromOffset(124, 124), ZIndex = 29 })
	local showDuck = upIcon(id, icon)
	local info = cardLabel(face, { Position = UDim2.fromOffset(148, 60), Size = UDim2.new(1, -162, 0, 42), Text = "", TextColor3 = col:Lerp(WHITE, 0.62), ZIndex = 30, StrokeT = 3.5 })
	new("UITextSizeConstraint", info, { MaxTextSize = 36 })
	-- price button: compact purple lego button with SHARP corners, light black edge, 3D base; never grey
	local coinsCur = u.currency == "coins"
	local btn, bface = panel3D(face, u.special == "sky" and rgb(40, 190, 70) or BTN_PURPLE, { Name = "Buy", Position = UDim2.fromOffset(148, 110), Size = UDim2.new(1, -162, 0, 58 + DEPTH), ZIndex = 31 }, 72, nil, CARD_W - 162, 58 + DEPTH)
	local cur
	if coinsCur then
		cur = image(bface, "coin", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(42, 42), ZIndex = 35 })
	elseif HAS_SHEET then
		cur = sheetIcon(bface, UP_ICON_CELL.Feather, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(50, 50), ZIndex = 35 })
	else
		cur = feather3D(bface, 50); cur.AnchorPoint = Vector2.new(0, 0.5); cur.Position = UDim2.new(0, 6, 0.5, 0); cur.ZIndex = 35
	end
	local price = cardLabel(bface, { Position = UDim2.fromOffset(60, 10), Size = UDim2.new(1, -74, 1, -20), Text = "", ZIndex = 36, StrokeT = 3 })
	btn:SetAttribute("BurstColor", rgb(205, 140, 255))
	wire(btn, function()
		local before = tonumber(decode("Upgrades")[id]) or 0
		local ok, res = Remotes.BuyUpgrade:InvokeServer(id)
		local fx = ok and u.special ~= "sky" and UpFX.text(id, before, tonumber(res) or before + 1) or nil
		upWin.flash(ok and (u.special == "sky" and "Sky Pond done!" or (u.name .. " Lv " .. tostring(res) .. "!" .. (fx and ("  " .. fx) or ""))) or (REASONS[res] or tostring(res)), ok)
		if ok then
			pop(card, 1.05)
			if u.special ~= "sky" then UpFX.play(id, before, tonumber(res) or before + 1) end
		end
	end)
	upRows[id] = { card = card, info = info, btn = btn, price = price, coins = coinsCur, showDuck = showDuck, cur = cur, lvl = lvlL }
end
function refreshUpgrades()
	local levels = decode("Upgrades")
	local discovered = decode("Discovered")
	local skyOwned = (tonumber(levels.SkyPond) or 0) >= 1
	local nR = player:GetAttribute("Rebirths") or 0
	for id, r in pairs(upRows) do
		local lvl = tonumber(levels[id]) or 0
		local max = Config.upgradeMax(id)
		-- (12-12 g) SKY POND: shown one Rebirth before it is needed; its egg box upgrade only once it is bought
		if id == "SkyPond" then r.card.Visible = skyOwned or Config.skyShown(nR) end
		if id == "SkyEggStorage" then r.card.Visible = skyOwned end
		local now = Config.upgradeValue(id, lvl)
		if r.lvl then
			local u = Config.UPGRADES[id]
			local newLvl = id == "SkyPond" and "" or ((u.unlimited or max >= 100) and ("Lv " .. lvl) or ("Lv " .. lvl .. "/" .. max))
			if r.lvl.Text ~= newLvl then
				if r.lvl.Text ~= "" and newLvl ~= "" then pop(r.lvl, 1.4) end
				r.lvl.Text = newLvl
			end
		end
		local secret = false -- (Rebirth Start Duck: the next duck stays hidden until it is discovered)
		if id == "RebirthStartDuck" and r.showDuck then -- (REWORK 12-12: the duck it gives = the shop's duck)
			local want = player:GetAttribute("ShopTier") or 1
			if r.duckShown ~= want then r.duckShown = want; r.showDuck(want) end
		end
		if id == "SkyPond" then
			if not skyOwned then
				r.info.Text = "2nd lake + big duck"
				r.price.Text = "BUY " .. Config.format(Config.skyPrice())
			elseif nR < Config.SKY_REBIRTH or nR >= Config.REBIRTH_MAX then
				r.info.Text = "Owned!"
				r.price.Text = "OWNED"
			elseif player:GetAttribute("SkyUpkeepPaid") then
				r.info.Text = "Upkeep paid"
				r.price.Text = "PAID"
			else
				r.info.Text = "Upkeep for Rebirth " .. (nR + 1)
				r.price.Text = "PAY " .. Config.format(Config.skyUpkeep(nR + 1))
			end
		elseif secret then
			r.info.Text = upFormat(id, now) .. "  >  ???"
			local cost = Config.upgradeCost(id, lvl + 1)
			r.price.Text = cost and Config.format(cost) or "SOON"
		elseif lvl >= max then
			r.info.Text = upFormat(id, now)
			r.price.Text = "MAX"
		elseif id == "CrateBackpack" and lvl == 0 then
			-- (12-12 c) the backpack is LOCKED until its first level is bought: a gold UNLOCK button, then a normal card
			r.info.Text = "Locked  >  1 crate"
			local cost = Config.upgradeCost(id, 1)
			r.price.Text = "UNLOCK " .. (cost and Config.format(cost) or "")
		else
			r.info.Text = upFormat(id, now) .. "  >  " .. upFormat(id, Config.upgradeValue(id, lvl + 1))
			local cost = Config.upgradeCost(id, lvl + 1)
			r.price.Text = cost and Config.format(cost) or "SOON"
		end
		if id == "CrateBackpack" then
			local locked = lvl == 0
			local col = locked and rgb(255, 170, 30) or BTN_PURPLE
			local face, base = r.btn:FindFirstChild("Face"), r.btn:FindFirstChild("Base")
			if face then face.BackgroundColor3 = col end
			if base then base.BackgroundColor3 = col:Lerp(BLACK, 0.52) end
			r.btn:SetAttribute("BurstColor", locked and rgb(255, 215, 90) or rgb(205, 140, 255))
		end
	end
end

-- REBIRTH window (visual, little text): the coin multiplier now > next, the ducks it unlocks, the feathers it
-- gives, the 3 requirements as picture cards with a progress bar, and the button.
rbWin = window("Rebirth", "purple", "i2_rebirth", 660, 560)
darkBody(rbWin)
do
	local body = rbWin.body
	local RW = 660 - 40
	-- big multiplier row
	local multRow = select(2, panel3D(body, rgb(70, 200, 90), { Position = UDim2.fromOffset(20, 14), Size = UDim2.fromOffset(RW, 84), ZIndex = 4 }, 120, 8, RW, 84))
	image(multRow, "i2_coin", { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(64, 64), ZIndex = 8 })
	local multNow = cardLabel(multRow, { Position = UDim2.fromOffset(86, 10), Size = UDim2.new(0.34, 0, 0, 56), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8, StrokeT = 3.5 })
	local arrow = image(multRow, "i2_arrow", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.56, 0, 0.47, 0), Size = UDim2.fromOffset(48, 48), Rotation = 90, ZIndex = 8 })
	local multNext = cardLabel(multRow, { Position = UDim2.new(0.63, 0, 0, 8), Size = UDim2.new(0.34, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 245, 120), ZIndex = 8, StrokeT = 4 })
	-- the duck you start with after this Rebirth (Rebirth Start Duck upgrade) + the reward (feathers).
	-- (the ducks the Rebirth unlocks are NOT shown: they stay a secret until they are discovered)
	local startFace = select(2, panel3D(body, rgb(95, 165, 240), { Position = UDim2.fromOffset(20, 110), Size = UDim2.fromOffset(304, 150), ZIndex = 4 }, 120, 8, 304, 150))
	cardLabel(startFace, { Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(280, 30), Text = "You start with", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8 })
	local startVf = new("Frame", startFace, { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 36), Size = UDim2.fromOffset(96, 96), ZIndex = 8 })
	local startName = cardLabel(startFace, { Position = UDim2.fromOffset(118, 50), Size = UDim2.fromOffset(176, 40), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, StrokeT = 3 })
	local startTierText = cardLabel(startFace, { Position = UDim2.fromOffset(118, 92), Size = UDim2.fromOffset(120, 24), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(215, 235, 255), ZIndex = 9, StrokeT = 2.5 })
	local rewFace = select(2, panel3D(body, rgb(245, 200, 60), { Position = UDim2.fromOffset(336, 110), Size = UDim2.fromOffset(304, 150), ZIndex = 4 }, 120, 8, 304, 150))
	cardLabel(rewFace, { Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(280, 30), Text = "Reward", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8 })
	sheetIcon(rewFace, "Feather", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(30, 38), Size = UDim2.fromOffset(92, 92), ZIndex = 8 })
	local rewText = cardLabel(rewFace, { Position = UDim2.fromOffset(132, 54), Size = UDim2.fromOffset(150, 58), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, StrokeT = 3.5 })
	-- requirements (REWORK 12-12): 2 picture cards - the BIG duck's tier and the coins
	local reqs = {}
	local REQ_COL = { rgb(180, 100, 245), rgb(105, 210, 80) }
	for k = 1, 2 do
		local face = select(2, panel3D(body, REQ_COL[k], { Position = UDim2.fromOffset(20 + (k - 1) * 315, 272), Size = UDim2.fromOffset(305, 118), ZIndex = 4 }, 120, 8, 305, 118))
		local pic = new("Frame", face, { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(60, 60), ZIndex = 8 })
		local val = cardLabel(face, { Position = UDim2.fromOffset(74, 14), Size = UDim2.new(1, -84, 0, 44), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, StrokeT = 3 })
		local bar = new("Frame", face, { Position = UDim2.new(0, 10, 1, -36), Size = UDim2.new(1, -20, 0, 22), BackgroundColor3 = rgb(25, 22, 35), ZIndex = 8 })
		new("UICorner", bar, { CornerRadius = UDim.new(0, 6) })
		new("UIStroke", bar, { Thickness = 2, Color = BLACK, Transparency = 0.2 })
		local fill = new("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, ZIndex = 9 })
		new("UICorner", fill, { CornerRadius = UDim.new(0, 6) })
		local fillGrad = new("UIGradient", fill, { Rotation = 90 })
		local badge = image(face, "check", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -8), Size = UDim2.fromOffset(34, 34), ZIndex = 10 })
		reqs[k] = { pic = pic, val = val, fill = fill, grad = fillGrad, badge = badge }
	end
	image(reqs[2].pic, "i2_coin", { Size = UDim2.fromScale(1, 1), ZIndex = 9 })
	local reqDuck
	-- (12-12 g) SKY POND requirement (Rebirth 17: buy it; later Rebirths: pay its upkeep): a wide card with its picture
	local skyHolder, skyFace = panel3D(body, rgb(176, 122, 72), { Position = UDim2.fromOffset(20, 400), Size = UDim2.fromOffset(RW, 104), ZIndex = 4, Visible = false }, 120, 8, RW, 104)
	local skyPicBox = new("Frame", skyFace, { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(150, 92), ZIndex = 8 })
	skyPondPic(skyPicBox, { ZIndex = 8 })
	local skyTitle = cardLabel(skyFace, { Position = UDim2.fromOffset(170, 8), Size = UDim2.new(1, -220, 0, 38), Text = "SKY POND", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, StrokeT = 3.5 })
	local skyLine = cardLabel(skyFace, { Position = UDim2.fromOffset(170, 50), Size = UDim2.new(1, -220, 0, 30), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 235, 200), ZIndex = 9, StrokeT = 2.5 })
	local skyBadge = image(skyFace, "check", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(46, 46), ZIndex = 10 })
	local note = label(body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 398), Size = UDim2.fromOffset(620, 20), Text = "Resets Coins, Eggs, Ducks, Crates, the Big Duck & Processor Speed", TextColor3 = rgb(200, 205, 225), ZIndex = 5, StrokeT = 2 })
	local rbBtn = clone("Action", body, { Name = "RebirthButton", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 424), Size = UDim2.fromOffset(280, 64), ZIndex = 5 })
	local function skyLayout(on) -- the window grows by the card's height while the Sky Pond is needed
		skyHolder.Visible = on
		local dy = on and 112 or 0
		note.Position = UDim2.new(0.5, 0, 0, 398 + dy)
		rbBtn.Position = UDim2.new(0.5, 0, 0, 424 + dy)
		rbWin.frame.Size = UDim2.fromOffset(660, 560 + dy)
	end
	rbBtn.Label.Text = "REBIRTH"
	wire(rbBtn, function()
		local ok, res = Remotes.Rebirth:InvokeServer()
		rbWin.flash(ok and ("Rebirth " .. tostring(res) .. "!") or (REASONS[res] or tostring(res)), ok)
	end)
	local shownStart
	local function setReq(k, ok, frac, text)
		local r = reqs[k]
		r.val.Text = text
		r.fill.Size = UDim2.fromScale(math.clamp(frac, 0.02, 1), 1)
		r.grad.Color = ok and seq(rgb(150, 255, 120), rgb(40, 190, 70)) or seq(rgb(255, 225, 90), rgb(240, 150, 30))
		setImage(r.badge, ok and "check" or "cross")
	end
	function refreshRebirth()
		local n = player:GetAttribute("Rebirths") or 0
		local boost = 1
		local x2 = player:GetAttribute("X2Cash") and Config.X2_CASH.multiplier or 1
		local now = Config.rebirthMultiplier(n) * boost * x2
		multNow.Text = "x" .. Config.format(now)
		if n >= Config.REBIRTH_MAX then
			multNext.Text = "MAX"
			rewText.Text = "-"
			for k = 1, 2 do setReq(k, true, 1, "MAX") end
			theme(rbBtn, "grey")
			return
		end
		multNext.Text = "x" .. Config.format(Config.rebirthMultiplier(n + 1) * boost * x2)
		local discovered = decode("Discovered")
		local st = Config.rebirthStartTier(tonumber(decode("Upgrades").RebirthStartDuck) or 0, n + 1)
		if shownStart ~= st then
			shownStart = st
			startVf:ClearAllChildren()
			duckIcon(startVf, st)
			startName.Text = Config.Levels[st].name
		end
		local head = Config.headStartCoins(Config.upgradeValue("RebirthStartDuck", tonumber(decode("Upgrades").RebirthStartDuck) or 0), n + 1)
		startTierText.Text = "Tier " .. st .. (head > 0 and ("  +$" .. Config.format(head)) or "")
		rewText.Text = "+" .. Config.format(Config.rebirthFeathers(n + 1))
		local req = Config.rebirthRequirement(n + 1)
		local tier = player:GetAttribute("CentralTier") or 1 -- (REWORK 12-12: the BIG central duck's tier)
		local coins = player:GetAttribute("Coins") or 0
		-- the transformer duck needed: shown only once discovered (otherwise a "?")
		local known = discovered[req.tier] == true
		local key = known and req.tier or -req.tier
		if reqDuck ~= key then
			reqDuck = key
			reqs[1].pic:ClearAllChildren()
			if known then
				duckIcon(reqs[1].pic, req.tier)
			else
				cardLabel(reqs[1].pic, { Size = UDim2.fromScale(1, 1), Text = "?", ZIndex = 9, StrokeT = 3.5 })
			end
		end
		setReq(1, tier >= req.tier, tier / req.tier, "Big Duck Tier " .. tier .. "/" .. req.tier)
		local okC = player:GetAttribute("InfiniteCoins") or coins >= req.coins
		setReq(2, okC, okC and 1 or coins / req.coins, Config.format(coins) .. "/" .. Config.format(req.coins))
		local all = tier >= req.tier and okC
		-- (12-12 g) the Sky Pond card
		skyLayout(req.sky == true)
		if req.sky then
			local owned = player:GetAttribute("SkyOwned") == true
			local okS = owned and (not req.upkeep or player:GetAttribute("SkyUpkeepPaid") == true)
			if not owned then
				skyTitle.Text = "UNLOCK THE SKY POND"
				skyLine.Text = "Buy it in UPGRADES (" .. Config.format(Config.skyPrice()) .. " coins) to continue"
			elseif req.upkeep and not okS then
				skyTitle.Text = "SKY POND UPKEEP"
				skyLine.Text = "Pay it in UPGRADES (" .. Config.format(req.upkeep) .. " coins) to continue"
			else
				skyTitle.Text = "SKY POND"
				skyLine.Text = req.upkeep and "Upkeep paid - ready!" or "Unlocked - ready!"
			end
			setImage(skyBadge, okS and "check" or "cross")
			all = all and okS
		end
		theme(rbBtn, all and "green" or "grey")
	end
end

-- LUCKY WHEEL: 8 prizes (Config.WHEEL; the best ones are the rarest). One free spin a day + spins from the
-- Daily Rewards. The server picks the prize (Remotes.SpinWheel); the wheel only spins to it.
-- PAID RANDOM ITEMS (Roblox policy): the chance of every wheel prize is shown before buying spins (wheel window
-- ODDS button + Coin Shop), and the spin packs are hidden where Roblox restricts paid random items.
local function wheelPrizeName(p)
	if p.kind == "feathers" then return Config.scaleReward(p, player:GetAttribute("Rebirths") or 0).amount .. " Golden Feathers" end
	if p.kind == "boost" then return "x" .. p.mult .. " Boost (" .. Config.boostMinutes(p.minutes) .. " min)" end
	if p.kind == "crate" then return "Mystery Crate" end
	if p.kind == "duck" then return "Rare Duck" end
	return (p.label == "Jackpot" and "Jackpot (" .. p.minutes .. " min of Coins)") or (p.minutes .. " min of Coins")
end
local function wheelOdds()
	local total = 0
	for _, p in ipairs(Config.WHEEL) do total += p.weight end
	local list = {}
	for _, p in ipairs(Config.WHEEL) do table.insert(list, { name = wheelPrizeName(p), pct = p.weight / total * 100, color = p.color }) end
	return list
end
local function pctText(v) return (v >= 10 or math.abs(v - math.floor(v + 0.5)) < 0.05) and string.format("%d%%", math.floor(v + 0.5)) or string.format("%.1f%%", v) end
local spinsRestricted = false -- (set below from PolicyService)
local onSpinsPolicy = {}
task.spawn(function()
	local ok, info = pcall(game:GetService("PolicyService").GetPolicyInfoForPlayerAsync, game:GetService("PolicyService"), player)
	spinsRestricted = not (ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false)
	for _, f in ipairs(onSpinsPolicy) do pcall(f) end
end)
wheelWin = window("Lucky Wheel", "purple", "i2_wheel", 640, 680, "WheelWindow")
do
	local f = wheelWin.frame
	f.Position = UDim2.new(0.5, -130, 0.5, 34) -- (below HOME; a bit to the left so the history fits on its right)
	f.Timer.Position = UDim2.new(0.5, 0, 0, 500); f.Timer.Size = UDim2.new(1, 0, 0, 30)
	f.SpinButton.Position = UDim2.new(0.5, -40, 0, 566); f.CloseButton.Position = UDim2.new(0.5, 110, 0, 566)
	for _, n2 in ipairs({ "BuySpin2Button", "BuySpin5Button", "BuySpin10Button" }) do local bt = f:FindFirstChild(n2); if bt then bt.Position = UDim2.new(bt.Position.X.Scale, bt.Position.X.Offset, 0, 646) end end
	local spinner = f.Spinner
	local SPIN = Remotes:WaitForChild("SpinWheel")
	local PRIZE = Remotes:WaitForChild("WheelPrize")
	local N = #Config.WHEEL
	local SEG = 360 / N
	for _, c in ipairs(spinner:GetChildren()) do c:Destroy() end
	-- THE WHEEL, drawn with UI: 8 coloured slices (Config.WHEEL colours, slice i = prize i, clockwise from the top),
	-- dark dividers, a white rim with gold studs. A slice = a colour disk cut by two half-planes (UIGradient hard
	-- edges): one on the disk, one on its CanvasGroup.
	spinner.Image = ""
	spinner.ImageTransparency = 1
	local Z = spinner.ZIndex
	local DARKW = rgb(45, 30, 70)
	local CUT = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.502, 1), NumberSequenceKeypoint.new(1, 1) })
	local function disk(parent, size, color, z)
		local d = new("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = color, ZIndex = z })
		new("UICorner", d, { CornerRadius = UDim.new(1, 0) })
		return d
	end
	disk(spinner, UDim2.fromScale(1, 1), rgb(0, 0, 0), Z)                      -- outer edge
	local ring = disk(spinner, UDim2.new(1, -8, 1, -8), WHITE, Z)              -- black rim (gold studs on it)
	new("UIGradient", ring, { Rotation = 90, Color = seq(rgb(48, 46, 54), rgb(10, 10, 12)) })
	disk(spinner, UDim2.new(1, -46, 1, -46), rgb(0, 0, 0), Z)                  -- inner edge
	local slices = new("Frame", spinner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -54, 1, -54), BackgroundTransparency = 1, ZIndex = Z + 1 })
	for i, p in ipairs(Config.WHEEL) do
		local a0 = (i - 1) * SEG
		local cg = new("CanvasGroup", slices, { Name = "Slice" .. i, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = Z + 1 })
		new("UIGradient", cg, { Rotation = a0 + 180, Transparency = CUT })
		local d = disk(cg, UDim2.fromScale(1, 1), p.color, Z + 1)
		new("UIGradient", d, { Rotation = a0 + SEG, Transparency = CUT })
	end
	for i = 0, N - 1 do -- dividers (each in a full-size holder turned around the wheel centre)
		local holder = new("Frame", spinner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = i * SEG, BackgroundTransparency = 1, ZIndex = Z + 3 })
		new("Frame", holder, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.new(0, 5, 0.5, -26), BackgroundColor3 = DARKW, BorderSizePixel = 0, ZIndex = Z + 3 })
	end
	for k = 0, 2 * N - 1 do -- gold studs on the rim
		local ang = math.rad(k * SEG / 2)
		local st = new("Frame", spinner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(ang) * 196, 0.5, -math.cos(ang) * 196), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = rgb(255, 200, 40), ZIndex = Z + 3 })
		new("UICorner", st, { CornerRadius = UDim.new(1, 0) })
		new("UIStroke", st, { Thickness = 1.5, Color = rgb(150, 95, 10) })
	end
	-- hub
	local hub = new("Frame", f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 290), Size = UDim2.fromOffset(70, 70), BackgroundColor3 = rgb(255, 210, 60), ZIndex = Z + 8 })
	new("UICorner", hub, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", hub, { Thickness = 5, Color = DARKW })
	new("UIGradient", hub, { Rotation = 90, Color = seq(rgb(255, 232, 120), rgb(240, 160, 30)) })
	image(hub, "i2_gift", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(48, 48), ZIndex = hub.ZIndex + 1 })
	local ptr = f:FindFirstChild("Pointer"); if ptr then ptr.ZIndex = Z + 9 end
	-- a prize picture (wheel slices, the YOU WON popup and the history)
	local buyTier = player:GetAttribute("BuyTier") or 1
	local function prizeIcon(box, p, z)
		if p.kind == "coins" then
			local k = p.minutes >= 60 and 1 or (p.minutes >= 10 and 0.9 or 0.78)
			image(box, "i2_coin", { Size = UDim2.fromScale(k, k), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z })
			if p.minutes >= 60 then image(box, "i2_coin", { Size = UDim2.fromScale(0.55, 0.55), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.8, 0.78), ZIndex = z + 1 }) end
		elseif p.kind == "feathers" then
			sheetIcon(box, "Feather", { Size = UDim2.fromScale(1, 1), ZIndex = z })
		elseif p.kind == "boost" then
			image(box, "i2_coin", { Size = UDim2.fromScale(0.82, 0.82), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.45, 0.45), ZIndex = z })
			cardLabel(box, { Text = "x" .. p.mult, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.72), Size = UDim2.fromScale(0.85, 0.55), TextColor3 = rgb(255, 245, 120), ZIndex = z + 1, StrokeT = 3 })
		elseif p.kind == "crate" then
			image(box, "i2_gift", { Size = UDim2.fromScale(1, 1), ZIndex = z })
		elseif p.kind == "duck" then
			local d = duckIcon(box, rewardDuckTier(1))
			for _, v in ipairs(box:GetChildren()) do if v:IsA("ViewportFrame") then v.ZIndex = z end end
		end
	end
	-- prizes on the slices (they turn with the wheel): the label near the rim, the picture below it
	for i, p in ipairs(Config.WHEEL) do
		local th = (i - 0.5) * SEG
		local r = 118
		local seg = new("Frame", spinner, { Name = "Prize" .. i, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(92, 112),
			Position = UDim2.new(0.5, math.sin(math.rad(th)) * r, 0.5, -math.cos(math.rad(th)) * r), Rotation = th, ZIndex = Z + 5 })
		local lab = cardLabel(seg, { Text = p.label, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, 0, 0, 28), ZIndex = Z + 6, StrokeT = 2.5 })
		if p.kind == "feathers" then -- (the amount grows with every Rebirth)
			local function upd() lab.Text = "+" .. Config.scaleReward(p, player:GetAttribute("Rebirths") or 0).amount end
			upd()
			player:GetAttributeChangedSignal("Rebirths"):Connect(upd)
		end
		local icon = new("Frame", seg, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 32), Size = UDim2.fromOffset(58, 58), ZIndex = Z + 5 })
		prizeIcon(icon, p, Z + 5)
	end
	-- buttons
	local timer = f.Timer
	local spinBtn = f.SpinButton
	local spinning = false
	local function freeReady() return (player:GetAttribute("WheelFreeDay") or 0) ~= Config.dayIndex() end
	local function refreshWheel()
		local spins = player:GetAttribute("WheelSpins") or 0
		if freeReady() then
			spinBtn.Label.Text = "FREE SPIN"
			theme(spinBtn, "green")
		elseif spins > 0 then
			spinBtn.Label.Text = "SPIN (" .. spins .. ")"
			theme(spinBtn, "green")
		else
			spinBtn.Label.Text = "NO SPINS"
			theme(spinBtn, "grey")
		end
	end
	for _, a2 in ipairs({ "WheelSpins", "WheelFreeDay" }) do player:GetAttributeChangedSignal(a2):Connect(refreshWheel) end
	refreshWheel()
	task.spawn(function()
		while f.Parent do
			if freeReady() then
				timer.Text = "Free spin ready!"
			else
				local left = (Config.dayIndex() + 1) * 86400 - os.time()
				timer.Text = string.format("Next free spin  %d:%02d:%02d", left // 3600, (left % 3600) // 60, left % 60)
			end
			task.wait(1)
		end
	end)
	-- HISTORY (right of the wheel): the last prizes won, newest on top (saved on the server: WheelHistory)
	local hist = select(2, panel3D(f, rgb(120, 70, 200), { Name = "History", Position = UDim2.new(0.5, 232, 0, 80), Size = UDim2.fromOffset(270, 420), ZIndex = 4 }, 120, 10, 270, 420))
	cardLabel(hist, { Text = "History", Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8, StrokeT = 3.5 })
	local histList = new("Frame", hist, { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 1, -54), ZIndex = 8 })
	new("UIListLayout", histList, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	local histEmpty = label(hist, { Text = "No prizes yet - spin the wheel!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.new(1, -30, 0, 50), TextWrapped = true, TextColor3 = rgb(225, 215, 245), ZIndex = 9, StrokeT = 2 })
	local function ago(t)
		local s2 = math.max(0, os.time() - (t or 0))
		if s2 < 60 then return "now" elseif s2 < 3600 then return (s2 // 60) .. "m ago" elseif s2 < 86400 then return (s2 // 3600) .. "h ago" end
		return (s2 // 86400) .. "d ago"
	end
	local function refreshHistory()
		histList:ClearAllChildren()
		new("UIListLayout", histList, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
		local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("WheelHistory") or "[]")
		list = ok and type(list) == "table" and list or {}
		histEmpty.Visible = #list == 0
		for k, h in ipairs(list) do
			local p = Config.WHEEL[tonumber(h.p) or 0]
			if p and k <= 10 then
				local row = new("Frame", histList, { LayoutOrder = k, Size = UDim2.new(1, 0, 0, 31), BackgroundColor3 = p.color:Lerp(BLACK, 0.45), BackgroundTransparency = 0.15, ZIndex = 9 })
				new("UICorner", row, { CornerRadius = UDim.new(0, 8) })
				new("UIStroke", row, { Thickness = 2, Color = p.color, Transparency = 0.2 })
				local ic = new("Frame", row, { BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 1), Size = UDim2.fromOffset(29, 29), ZIndex = 10 })
				prizeIcon(ic, p, 10)
				local short = tostring(h.t or p.label):gsub(" %(.-%)$", "")
				label(row, { Text = short, Position = UDim2.fromOffset(36, 4), Size = UDim2.new(1, -82, 1, -8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11, StrokeT = 2 })
				label(row, { Text = ago(h.at), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), Size = UDim2.fromOffset(42, 16), TextColor3 = rgb(225, 215, 245), ZIndex = 11, StrokeT = 1.5 })
			end
		end
	end
	player:GetAttributeChangedSignal("WheelHistory"):Connect(refreshHistory)
	refreshHistory()
	-- YOU WON popup: in the middle of the screen, the prize picture on turning light rays, sparkles; the prize
	-- detail appears when the server gives it (Remotes.WheelPrize); then the popup goes away by itself
	local popup = new("Frame", gui, { Name = "WheelWin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 520), BackgroundTransparency = 1, Visible = false, ZIndex = 90 })
	local popScale = new("UIScale", popup, { Scale = 1 })
	local rays = new("ImageLabel", popup, { BackgroundTransparency = 1, Image = "rbxassetid://131090264316783", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(760, 760), ImageColor3 = rgb(255, 220, 100), ImageTransparency = 0.05, ZIndex = 90 })
	local rays2 = new("ImageLabel", popup, { BackgroundTransparency = 1, Image = "rbxassetid://131090264316783", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(600, 600), ImageColor3 = rgb(255, 255, 255), ImageTransparency = 0.3, ZIndex = 90 })
	local card = select(2, panel3D(popup, rgb(150, 80, 245), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 330), ZIndex = 91 }, 110, 18, 360, 330))
	local winTitle = cardLabel(card, { Text = "YOU WON!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(330, 58), TextColor3 = WHITE, ZIndex = 96, StrokeT = 4.5 })
	new("UIGradient", winTitle, { Rotation = 90, Color = seq(rgb(255, 250, 170), rgb(255, 180, 30)) })
	local winPicBg = new("Frame", card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(140, 140), BackgroundColor3 = WHITE, ZIndex = 95 })
	new("UICorner", winPicBg, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", winPicBg, { Thickness = 5, Color = DARKW })
	local winPic = new("Frame", winPicBg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), BackgroundTransparency = 1, ZIndex = 96 })
	local winName = cardLabel(card, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 216), Size = UDim2.fromOffset(320, 40), ZIndex = 96, StrokeT = 3.5 })
	local winText = cardLabel(card, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 260), Size = UDim2.fromOffset(320, 44), TextWrapped = true, TextColor3 = rgb(255, 245, 140), ZIndex = 96, StrokeT = 3.5 })
	local popToken = 0
	local function hidePopup(token)
		if token and token ~= popToken then return end
		if not popup.Visible then return end
		TweenService:Create(popScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.24, function() if not token or token == popToken then popup.Visible = false end end)
	end
	popup.InputBegan:Connect(function(io) if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then hidePopup() end end)
	local function sparkles()
		for k = 1, 14 do
			local ang = math.rad(k * 360 / 14 + math.random(-10, 10))
			local st = image(popup, STAR_IMG, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), ImageColor3 = Config.WHEEL[(k % N) + 1].color:Lerp(WHITE, 0.3), ZIndex = 97 })
			local d = 190 + math.random() * 90
			TweenService:Create(st, TweenInfo.new(0.9, Enum.EasingStyle.Quart), { Position = UDim2.new(0.5, math.cos(ang) * d, 0.5, math.sin(ang) * d), Rotation = math.random(-180, 180), ImageTransparency = 1, Size = UDim2.fromOffset(14, 14) }):Play()
			task.delay(1, function() st:Destroy() end)
		end
	end
	local prizeText = {} -- [prize index] = text from the server (it can arrive before the wheel stops)
	local function showDetail(text)
		winText.Text = text
		winText.TextTransparency = 1
		TweenService:Create(winText, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
		pop(winText, 1.5)
		sparkles()
	end
	local function showPopup(i)
		popToken += 1
		local token = popToken
		local p = Config.WHEEL[i]
		winTitle.Text = p.weight <= 4 and "JACKPOT!" or "YOU WON!"
		winName.Text = p.kind == "feathers" and "Golden Feathers" or ((p.kind == "boost" and "Coin Boost" or (p.kind == "crate" and "Mystery Crate" or (p.kind == "duck" and "A new Duck!" or p.label))))
		winPicBg.BackgroundColor3 = p.color:Lerp(WHITE, 0.55)
		card.BackgroundColor3 = p.color -- (the card is the colour of the slice that won)
		local cardBase = card.Parent and card.Parent:FindFirstChild("Base")
		if cardBase then cardBase.BackgroundColor3 = p.color:Lerp(BLACK, 0.52) end
		winPic:ClearAllChildren()
		prizeIcon(winPic, p, 96)
		winText.Text = "..."
		popup.Visible = true
		popScale.Scale = 0.2
		TweenService:Create(popScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		play(clickSnd)
		sparkles()
		if prizeText.i == i and prizeText.text then showDetail(prizeText.text) end
		task.spawn(function()
			while popup.Visible and token == popToken do
				rays.Rotation = (rays.Rotation + 0.6) % 360
				rays2.Rotation = (rays2.Rotation - 0.9) % 360
				task.wait(1 / 60)
			end
		end)
		task.delay(4.2, function() hidePopup(token) end) -- (the message goes away by itself)
	end
	PRIZE.OnClientEvent:Connect(function(i, text)
		prizeText = { i = i, text = tostring(text) }
		if popup.Visible and not spinning then showDetail(prizeText.text) end
	end)
	wire(spinBtn, function()
		if spinning then return end
		spinning = true -- (at once: a second tap while the server answers must not start another spin)
		hidePopup()
		local ok, i = SPIN:InvokeServer()
		if not ok then
			spinning = false
			wheelWin.flash(i == "no spins" and "No spins left! Come back tomorrow or claim your Daily Reward." or (i == "too fast" and "Wait for the wheel..." or tostring(i)), false)
			return
		end
		prizeText = {}
		local Sounds = require(ReplicatedStorage.Shared:WaitForChild("Sounds"))
		local cur = spinner.Rotation
		local want = -((i - 0.5) * SEG) + (math.random() - 0.5) * SEG * 0.6
		local target = cur + 360 * 5 + ((want - cur) % 360) -- (5 turns: slower top speed, no "jumping" look)
		local nv = Instance.new("NumberValue"); nv.Value = cur
		local lastSeg = math.floor(cur / SEG)
		local conn = nv.Changed:Connect(function(v)
			spinner.Rotation = v
			local sg = math.floor(v / SEG)
			if sg ~= lastSeg then lastSeg = sg; Sounds.play("tick") end -- (one tick per slice: fast at first, slower and slower)
		end)
		local tw = TweenService:Create(nv, TweenInfo.new(5.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Value = target })
		tw:Play()
		tw.Completed:Wait()
		conn:Disconnect(); nv:Destroy()
		spinner.Rotation = target % 360
		spinning = false
		showPopup(i)
	end)
	local packs = { BuySpin2Button = 2, BuySpin5Button = 5, BuySpin10Button = 10 }
	for name, n in pairs(packs) do
		local bt = f:FindFirstChild(name)
		if bt then
			local pr = bt:FindFirstChild("PriceRow")
			if pr then
				if pr:FindFirstChild("Amount") then pr.Amount.Text = "+" .. n .. " Spins" end
				if pr:FindFirstChild("Price") then pr.Price.Text = "" end
			end
			local it = Config.shopItem("Spins" .. n)
			if pr and pr:FindFirstChild("Price") then pr.Price.Text = "\u{E002} " .. it.price end
			wire(bt, function() -- (Coin Shop item: the server checks and gives it)
				local ok, res = Remotes:WaitForChild("ShopBuy"):InvokeServer("Spins" .. n)
				if ok then
					if res ~= "prompt" then wheelWin.flash(tostring(res), true) end
				else
					wheelWin.flash(res == "soon" and "Spin packs are coming soon!" or res == "restricted" and "Spin packs are not available in your country." or "Please wait a moment...", false)
				end
			end)
		end
	end
	wheelWin.msg.AnchorPoint = Vector2.new(0.5, 0)
	wheelWin.msg.Position = UDim2.new(0.5, 0, 0, 44)
	-- ODDS: the chance of every prize
	local oddsBtn = new("TextButton", f, { Name = "OddsButton", Text = "", AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -265, 0, 120), Size = UDim2.fromOffset(92, 46), BackgroundColor3 = rgb(255, 196, 40), ZIndex = 25 })
	new("UICorner", oddsBtn, { CornerRadius = UDim.new(0, 10) })
	new("UIStroke", oddsBtn, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	label(oddsBtn, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), Text = "ODDS", ZIndex = 26 })
	local odds = new("Frame", f, { Name = "OddsPanel", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 290), Size = UDim2.fromOffset(400, 420), BackgroundColor3 = rgb(35, 30, 55), ZIndex = 40 })
	new("UICorner", odds, { CornerRadius = UDim.new(0, 14) })
	new("UIStroke", odds, { Thickness = 4, Color = BLACK })
	label(odds, { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 36), Text = "Prize chances (every spin)", TextColor3 = rgb(255, 214, 60), ZIndex = 41 })
	for k, o in ipairs(wheelOdds()) do
		local y = 52 + (k - 1) * 42
		local dot = new("Frame", odds, { Position = UDim2.fromOffset(18, y + 9), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = o.color, ZIndex = 41 })
		new("UICorner", dot, { CornerRadius = UDim.new(1, 0) })
		local nm = label(odds, { Position = UDim2.fromOffset(48, y), Size = UDim2.new(1, -150, 0, 38), Text = o.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41, StrokeT = 2 })
		new("UITextSizeConstraint", nm, { MaxTextSize = 20 })
		label(odds, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, y), Size = UDim2.fromOffset(90, 38), Text = pctText(o.pct), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rgb(140, 255, 110), ZIndex = 41, StrokeT = 2 })
	end
	local closeOdds = new("TextButton", odds, { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 45 })
	closeOdds.Activated:Connect(function() odds.Visible = false end)
	oddsBtn.Activated:Connect(function() play(clickSnd); odds.Visible = not odds.Visible end)
	-- spin packs hidden where paid random items are restricted (Roblox policy)
	table.insert(onSpinsPolicy, function()
		for _, n2 in ipairs({ "BuySpin2Button", "BuySpin5Button", "BuySpin10Button" }) do local bt = f:FindFirstChild(n2); if bt then bt.Visible = not spinsRestricted end end
	end)
	task.spawn(function() -- idle: the wheel turns slowly while the window is open (not while spinning)
		while f.Parent do
			if f.Visible and not spinning then spinner.Rotation = (spinner.Rotation + 0.25) % 360 end
			task.wait(1 / 30)
		end
	end)
end

-- DAILY window: 7 days in a row, from worse to better (Config.DAILY). The server checks the day and gives
-- the reward (Remotes.ClaimDaily); this window only shows the state from the player attributes.
dailyWin = window("Daily Rewards", "red", "i2_calendar", 720, 520) -- (same look as Playtime: lego cards in a grid)
darkBody(dailyWin)
local refreshDaily
local function dailyState() -- day that can be claimed now (nil = already claimed today), days done this week
	local today = Config.dayIndex()
	local last, streak = player:GetAttribute("DailyLast") or 0, player:GetAttribute("DailyStreak") or 0
	if last == today then return nil, streak end
	if last == today - 1 and streak < #Config.DAILY then return streak + 1, streak end
	return 1, 0
end
local function duck3D(parent, level, size)
	local vf = new("ViewportFrame", parent, { Name = "Duck3D", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ZIndex = 6,
		Ambient = rgb(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
	local ok, m = pcall(DuckOutfits.buildLevel, level, CFrame.Angles(0, math.rad(200), 0), 1)
	if ok and m then
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		m.Parent = vf
		local cf, sz = m:GetBoundingBox()
		local cam = new("Camera", vf, { FieldOfView = 30 })
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.1, 1) * ((sz.Magnitude * 0.5) / math.tan(math.rad(15)) * 0.8), cf.Position)
		vf.CurrentCamera = cam
	end
	return vf
end
local function dailyText(r)
	if r.kind == "coins" then
		local amount = math.max(r.min or 0, math.floor((player:GetAttribute("RewardIncome") or 0) * (player:GetAttribute("CashMultiplier") or 1) * r.minutes * 60))
		return Config.format(amount) .. " Coins"
	elseif r.kind == "feathers" then
		return r.amount .. " Feathers"
	elseif r.kind == "boost" then
		return "x" .. r.mult .. " Coins " .. (r.minutes >= 60 and (math.floor(r.minutes / 60) .. "h") or (r.minutes .. " min")) .. (r.feathers and (" + " .. r.feathers .. " Feathers") or "")
	elseif r.kind == "crate" then
		return "Mystery Crate"
	elseif r.kind == "duck" then
		return Config.Levels[rewardDuckTier(r.plus)].name
	elseif r.kind == "spins" then
		return r.amount .. (r.amount == 1 and " Wheel Spin" or " Wheel Spins")
	end
	return "?"
end
-- the full text of a Playtime / Duck Index reward (with its extra feathers / spins)
local function rewardText(r)
	local t = dailyText(r)
	if r.kind == "boost" and r.feathers then return t .. (r.spins and (" + " .. r.spins .. " Spins") or "") end -- (boost text has the feathers)
	if r.feathers then t ..= " + " .. r.feathers .. " Feathers" end
	if r.spins then t ..= " + " .. r.spins .. (r.spins == 1 and " Spin" or " Spins") end
	return t
end
-- a reward picture in a box (kit icons / Golden Feather / a 3D duck)
local function rewardIcon(box, r, z)
	if r.kind == "feathers" then
		sheetIcon(box, "Feather", { Size = UDim2.fromScale(1, 1), ZIndex = z })
	elseif r.kind == "duck" then
		local vf = duck3D(box, rewardDuckTier(r.plus), 10)
		vf.Size = UDim2.fromScale(1, 1); vf.Position = UDim2.fromScale(0.5, 0.5); vf.ZIndex = z
	else
		local ic = ({ coins = "i2_coin", boost = "potion_purple", crate = "crate", spins = "i2_wheel" })[r.kind] or "gift"
		image(box, ic, { Size = UDim2.fromScale(1, 1), ZIndex = z })
	end
end
local dailyInfo = label(dailyWin.body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(520, 30), Text = "", TextColor3 = rgb(255, 190, 180), ZIndex = 5 })
local dailyGrid = new("Frame", dailyWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 46), Size = UDim2.new(1, -28, 1, -84), ZIndex = 5 })
new("UIListLayout", dailyGrid, { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
local dailyRows = {}
for r = 1, 2 do -- 4 days on top, 3 centred below (day 7 the last)
	dailyRows[r] = new("Frame", dailyGrid, { BackgroundTransparency = 1, LayoutOrder = r, Size = UDim2.new(1, 0, 0, 176), ZIndex = 5 })
	new("UIListLayout", dailyRows[r], { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
end
local dailySlots, dailyBoxes = {}, {}
for k = 1, 7 do
	local r = Config.DAILY[k]
	if r then
		local slot = clone("Slot", dailyRows[k <= 4 and 1 or 2], { Name = "Day" .. k, LayoutOrder = k, Size = UDim2.fromOffset(150, 176) })
		theme(slot, k == 7 and "gold" or "red") -- (day 7, the best one, in gold)
		slot.Title.Text = "Day " .. k
		slot.Title.Size = UDim2.new(0.9, 0, 0, 24)
		slot.Icon.Visible = false
		local box = new("Frame", slot, { Name = "RewardBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = slot.Icon.Position, Size = UDim2.fromOffset(62, 62), ZIndex = 6 })
		rewardIcon(box, r, 6)
		dailyBoxes[k] = box
		slot.Word.TextWrapped = true
		wire(slot.StatusButton, function()
			local can = dailyState()
			if can ~= k then
				dailyWin.flash(can and ("Claim Day " .. can .. " first!") or REASONS.claimed, false)
				return
			end
			local ok, res, text = Remotes.ClaimDaily:InvokeServer()
			dailyWin.flash(ok and ("Day " .. tostring(res) .. ": " .. tostring(text)) or (REASONS[res] or tostring(res)), ok)
			refreshDaily()
		end)
		dailySlots[k] = slot
	end
end
-- red "!" in the top-right corner of a menu tile while there is something to do there
function makeBadge(tileF)
	local b = new("Frame", tileF, { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = rgb(235, 40, 50), ZIndex = 30, Visible = false })
	new("UICorner", b, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", b, { Thickness = 2.5, Color = WHITE })
	label(b, { Text = "!", Size = UDim2.fromScale(1, 1), ZIndex = 31, StrokeT = 2 })
	task.spawn(function() -- a little bounce so it gets noticed
		local sc = new("UIScale", b, { Scale = 1 })
		while b.Parent do
			if b.Visible then
				TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true), { Scale = 1.2 }):Play()
			end
			task.wait(1.6)
		end
	end)
	return b
end
local dailyBadge -- red "!" on the Daily tile while a reward is waiting
local lastDuckTier
function refreshDaily()
	local can, done = dailyState()
	dailyInfo.Text = can and ("Day " .. can .. " is ready to claim!") or "Come back tomorrow for the next day!"
	for k, slot in pairs(dailySlots) do
		local r = Config.scaleReward(Config.DAILY[k], player:GetAttribute("Rebirths") or 0) -- (better with every Rebirth)
		slot.Word.Text = rewardText(r)
		if r.kind == "duck" then -- (the duck shown follows the BUY tier)
			local lvl = rewardDuckTier(r.plus)
			if lastDuckTier ~= lvl then
				dailyBoxes[k]:ClearAllChildren()
				rewardIcon(dailyBoxes[k], r, 6)
				lastDuckTier = lvl
			end
		end
		local b = slot.StatusButton
		if k <= done then
			b.Label.Text = "CLAIMED"; theme(b, "green")
		elseif k == can then
			b.Label.Text = "CLAIM!"; theme(b, "gold")
		elseif not can and k == done + 1 then
			b.Label.Text = "TOMORROW"; theme(b, "grey")
		else
			b.Label.Text = "DAY " .. k; theme(b, "grey")
		end
	end
	if dailyBadge then dailyBadge.Visible = can ~= nil end
	if refreshBadges then refreshBadges() end
end
do
	local tileD = rightMenu:FindFirstChild("Daily")
	if tileD then dailyBadge = makeBadge(tileD) end
end
for _, attr in ipairs({ "DailyLast", "DailyStreak", "IncomePerSec", "RewardIncome", "CashMultiplier", "BuyTier", "Rebirths", "CentralTier", "ShopTier" }) do
	player:GetAttributeChangedSignal(attr):Connect(function() refreshDaily() end)
end
task.spawn(function() -- a new day can start while playing
	while true do task.wait(30); refreshDaily() end
end)
refreshDaily()

-- PLAYTIME window: rewards for the minutes played TODAY (Config.PLAYTIME); the server counts the time and gives
-- the rewards (Remotes.ClaimPlaytime). The client counts on from PlayBase (seconds at server time PlayAt).
playWin = window("Playtime", "orange", "i2_calendarclock", 720, 520)
darkBody(playWin)
local function playSecs()
	if (player:GetAttribute("PlayDay") or -1) ~= Config.dayIndex() then return 0 end
	return (player:GetAttribute("PlayBase") or 0) + math.max(0, workspace:GetServerTimeNow() - (player:GetAttribute("PlayAt") or workspace:GetServerTimeNow()))
end
local function playClaimed()
	local set = {}
	for _, i in ipairs(decode("PlayClaimed")) do set[tonumber(i)] = true end
	return set
end
local function mmss(t) t = math.max(0, math.floor(t)); return string.format("%d:%02d", t // 60, t % 60) end
local playInfo = label(playWin.body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(480, 30), Text = "", TextColor3 = rgb(255, 215, 140), ZIndex = 5 })
local playGrid = new("Frame", playWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 46), Size = UDim2.new(1, -28, 1, -84), ZIndex = 5 })
new("UIGridLayout", playGrid, { CellSize = UDim2.fromOffset(150, 176), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
local playSlots = {}
for i, r in ipairs(Config.PLAYTIME) do
	local card = clone("Slot", playGrid, { Name = "Play" .. i, LayoutOrder = i, Size = UDim2.fromOffset(150, 176) })
	theme(card, "orange")
	card.Title.Text = r.at .. " min"
	card.Title.Size = UDim2.new(0.9, 0, 0, 24)
	card.Icon.Visible = false
	local box = new("Frame", card, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = card.Icon.Position, Size = UDim2.fromOffset(62, 62), ZIndex = 6 })
	rewardIcon(box, r, 6)
	card.Word.TextWrapped = true
	wire(card.StatusButton, function()
		local ok, res = Remotes:WaitForChild("ClaimPlaytime"):InvokeServer(i)
		playWin.flash(ok and ("+ " .. tostring(res)) or ({ ["not yet"] = "Keep playing to unlock it!", claimed = "Already claimed today!" })[res] or tostring(res), ok)
		if ok then pop(card, 1.08) end
		refreshPlaytime()
	end)
	playSlots[i] = card
end
function refreshPlaytime()
	local secs = playSecs()
	local claimed = playClaimed()
	playInfo.Text = "Played today: " .. mmss(secs) .. "   (resets every day)"
	for i, card in ipairs(playSlots) do
		local r = Config.PLAYTIME[i]
		card.Word.Text = rewardText(Config.scaleReward(r, player:GetAttribute("Rebirths") or 0)) -- (better with every Rebirth)
		local b = card.StatusButton
		if claimed[i] then
			b.Label.Text = "CLAIMED"; theme(b, "green")
		elseif secs >= r.at * 60 then
			b.Label.Text = "CLAIM!"; theme(b, "gold")
		else
			b.Label.Text = mmss(r.at * 60 - secs); theme(b, "grey")
		end
	end
end
task.spawn(function()
	while true do
		if playWin.frame.Visible then refreshPlaytime() end
		task.wait(1)
	end
end)
for _, attr in ipairs({ "PlayBase", "PlayAt", "PlayDay", "PlayClaimed", "Rebirths" }) do player:GetAttributeChangedSignal(attr):Connect(function() refreshPlaytime() end) end

-- DUCK INDEX window: every duck type; discovered ones in colour with their name, the others as a dark silhouette
indexWin = window("Duck Index", "blue", "book", 720, 560)
darkBody(indexWin)
-- REWARDS every 4 ducks discovered (Config.INDEX_REWARDS): progress bar to the next one, its prize and CLAIM
local idxPanel = select(2, panel3D(indexWin.body, rgb(60, 140, 230), { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 96), ZIndex = 5 }, 110, 8, 692, 96))
local idxInfo = cardLabel(idxPanel, { Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(330, 28), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9, StrokeT = 3 })
local idxRewBox = new("Frame", idxPanel, { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 34), Size = UDim2.fromOffset(48, 48), ZIndex = 9 })
local idxRewText = cardLabel(idxPanel, { Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(410, 20), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 240, 150), ZIndex = 9, StrokeT = 2.5 })
local idxBar = new("Frame", idxPanel, { Position = UDim2.fromOffset(68, 58), Size = UDim2.fromOffset(420, 22), BackgroundColor3 = rgb(20, 30, 55), ZIndex = 9 })
new("UICorner", idxBar, { CornerRadius = UDim.new(0, 6) })
new("UIStroke", idxBar, { Thickness = 2, Color = BLACK, Transparency = 0.2 })
local idxFill = new("Frame", idxBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, ZIndex = 10 })
new("UICorner", idxFill, { CornerRadius = UDim.new(0, 6) })
local idxFillGrad = new("UIGradient", idxFill, { Rotation = 90, Color = seq(rgb(255, 225, 90), rgb(240, 150, 30)) })
local idxBarText = cardLabel(idxBar, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 0.9, 0), Text = "", ZIndex = 11, StrokeT = 2 })
local idxClaim = clone("Action", idxPanel, { Name = "ClaimIndex", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, -3), Size = UDim2.fromOffset(170, 58), ZIndex = 9 })
idxClaim.Label.Text = "CLAIM"
local idxRewardShown
wire(idxClaim, function()
	local ok, res = Remotes:WaitForChild("ClaimIndex"):InvokeServer()
	indexWin.flash(ok and ("+ " .. tostring(res)) or ({ ["not yet"] = "Discover more ducks first!", ["all claimed"] = "All Index rewards claimed!" })[res] or tostring(res), ok)
	if ok then burst(idxClaim) end
end)
local idxList = new("ScrollingFrame", indexWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 114), Size = UDim2.new(1, -28, 1, -154), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = rgb(150, 160, 180), ZIndex = 5 })
new("UIGridLayout", idxList, { CellSize = UDim2.fromOffset(150, 176), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
new("UIPadding", idxList, { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) })
local idxCards, idxShown = {}, {}
local function duckView(card, level, known)
	local old = card:FindFirstChild("Duck")
	if old then old:Destroy() end
	local vf = new("ViewportFrame", card, { Name = "Duck", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(110, 110), ZIndex = 5,
		Ambient = rgb(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
	local ok, m = pcall(DuckOutfits.buildLevel, level, CFrame.new(), 1)
	if not ok or not m then return end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			if not known then p.Color = rgb(20, 22, 30); p.Material = Enum.Material.SmoothPlastic end
		elseif p:IsA("Light") or p:IsA("ParticleEmitter") or p:IsA("Script") then
			p:Destroy()
		end
	end
	m:PivotTo(CFrame.Angles(0, math.rad(200), 0))
	m.Parent = vf
	local cf, sz = m:GetBoundingBox()
	local cam = new("Camera", vf, { FieldOfView = 30 })
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, sz.Y * 0.1, 1) * ((sz.Magnitude * 0.5) / math.tan(math.rad(15)) * 0.82), cf.Position)
	vf.CurrentCamera = cam
end
for l = 1, #Config.Levels do
	local card = clone("Slot", idxList, { Name = "Duck" .. l, LayoutOrder = l, Size = UDim2.fromOffset(150, 176) })
	card.Title.Text = "#" .. l
	card.Title.Size = UDim2.new(0.9, 0, 0, 24)
	card.Icon.Visible = false
	card.Shine.Position = UDim2.new(0.5, 0, 0, 82)
	card.Word.Position = UDim2.new(0.5, 0, 1, -40)
	card.Word.Size = UDim2.new(0.92, 0, 0, 34)
	card.Word.TextWrapped = true
	card.StatusButton.Visible = false
	idxCards[l] = card
end
function refreshIndex()
	local disc = decode("Discovered")
	local n = 0
	for l, card in ipairs(idxCards) do
		local known = disc[l] == true or disc[tostring(l)] == true
		if known then n += 1 end
		if idxShown[l] ~= known then
			idxShown[l] = known
			theme(card, known and "cyan" or "grey")
			card.Word.Text = known and (Config.Levels[l].name or ("Duck " .. l)) or "???"
			duckView(card, l, known)
		end
	end
	idxInfo.Text = "Discovered " .. n .. " / " .. #Config.Levels
	local claimedN = player:GetAttribute("IndexClaimed") or 0
	local r = Config.INDEX_REWARDS[claimedN + 1]
	if not r then
		idxRewText.Text = "All Index rewards claimed!"
		idxBarText.Text = n .. " / " .. #Config.Levels
		idxFill.Size = UDim2.fromScale(math.clamp(n / #Config.Levels, 0.02, 1), 1)
		idxClaim.Label.Text = "DONE"; theme(idxClaim, "grey")
		return
	end
	local prev = claimedN > 0 and Config.INDEX_REWARDS[claimedN].need or 0
	local ready = n >= r.need
	idxRewText.Text = "Reward for " .. r.need .. " ducks: " .. rewardText(r)
	idxBarText.Text = math.min(n, r.need) .. " / " .. r.need
	idxFill.Size = UDim2.fromScale(math.clamp((n - prev) / (r.need - prev), 0.02, 1), 1)
	idxFillGrad.Color = ready and seq(rgb(150, 255, 120), rgb(40, 190, 70)) or seq(rgb(255, 225, 90), rgb(240, 150, 30))
	idxClaim.Label.Text = ready and "CLAIM!" or "LOCKED"
	theme(idxClaim, ready and "gold" or "grey")
	if idxRewardShown ~= claimedN then
		idxRewardShown = claimedN
		idxRewBox:ClearAllChildren()
		rewardIcon(idxRewBox, r, 10)
	end
	if refreshBadges then refreshBadges() end
end
player:GetAttributeChangedSignal("IndexClaimed"):Connect(function() refreshIndex() end)
player:GetAttributeChangedSignal("Discovered"):Connect(refreshIndex) -- only the cards that changed are rebuilt
task.defer(refreshIndex)

-- SETTINGS window: 3 sliders (Music, Sound Effects, Brightness). Applied at once on this client; saved on the server
-- (Remotes.SaveSettings, numbers 0..1 checked there) so they come back next time (attributes SetMusic / SetSfx / SetBright).
setWin = window("Settings", "grey", "gear", 560, 540)
local SoundService = game:GetService("SoundService")
local UIS = game:GetService("UserInputService")
local SETTINGS = { music = 0.7, sfx = 0.8, bright = 0.5, speed = 0 } -- (speed: 0..1 = walk speed x1..x2, 12-13 speed code)
local Lighting = game:GetService("Lighting")
local brightCC = Lighting:FindFirstChild("PlayerBrightness") or Instance.new("ColorCorrectionEffect")
brightCC.Name = "PlayerBrightness"
brightCC.Parent = Lighting
local function applySettings()
	SoundService:SetAttribute("MusicVol", SETTINGS.music)
	SoundService:SetAttribute("SfxVol", SETTINGS.sfx)
	SoundService:SetAttribute("MusicOn", SETTINGS.music > 0)
	SoundService:SetAttribute("SfxOn", SETTINGS.sfx > 0)
	local k = SETTINGS.sfx / 0.8 -- (80% = the normal volume)
	hoverSnd.Volume = 0.4 * k
	clickSnd.Volume = 0.55 * k
	brightCC.Brightness = (SETTINGS.bright - 0.5) * 0.3 -- (50% = the game's own light; 0% darker, 100% brighter)
	brightCC.Contrast = (SETTINGS.bright - 0.5) * -0.08
end
local saveToken = 0
local function saveSettings()
	saveToken += 1
	local my = saveToken
	task.delay(0.8, function() -- (one save after the player lets go)
		if my == saveToken then Remotes:WaitForChild("SaveSettings"):FireServer(SETTINGS.music, SETTINGS.sfx, SETTINGS.bright) end
	end)
end
local sliders = {}
local function sliderRow(y, key, text, sub, color, fmt)
	local row = new("Frame", setWin.body, { Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 76), BackgroundColor3 = rgb(45, 50, 65), ZIndex = 4 })
	new("UICorner", row, { CornerRadius = UDim.new(0, 8) })
	new("UIStroke", row, { Thickness = 3, Color = BLACK })
	label(row, { Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(240, 30), Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	label(row, { Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(200, 20), Text = sub, TextColor3 = rgb(190, 200, 220), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, StrokeT = 2 })
	local valueL = label(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.fromOffset(70, 30), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color, ZIndex = 5 })
	local track = new("TextButton", row, { Name = "Track", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 46), Size = UDim2.fromOffset(250, 14), BackgroundColor3 = rgb(25, 28, 38), ZIndex = 5 })
	new("UICorner", track, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", track, { Thickness = 2, Color = BLACK })
	local fill = new("Frame", track, { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = color, ZIndex = 6 })
	new("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
	local knob = new("Frame", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = WHITE, ZIndex = 7 })
	new("UICorner", knob, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", knob, { Thickness = 3, Color = BLACK })
	local function show()
		local v = SETTINGS[key]
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		valueL.Text = fmt and fmt(v) or (math.floor(v * 100 + 0.5) .. "%")
	end
	local dragging = false
	local function setFromX(x)
		local v = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local steps = key == "speed" and 10 or 20 -- (steps of 5%; walk speed: steps of 0.1)
		v = math.floor(v * steps + 0.5) / steps
		if v ~= SETTINGS[key] then SETTINGS[key] = v; applySettings(); show() end
	end
	track.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(io.Position.X)
		end
	end)
	UIS.InputChanged:Connect(function(io)
		if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then setFromX(io.Position.X) end
	end)
	UIS.InputEnded:Connect(function(io)
		if dragging and (io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if key == "speed" then Remotes:WaitForChild("SaveWalkSpeed"):FireServer(1 + SETTINGS.speed) else saveSettings() end
			if key == "sfx" then play(clickSnd) end -- (hear the new volume)
		end
	end)
	sliders[key] = show
	show()
	return row
end
sliderRow(14, "music", "Music", "Background music volume", rgb(120, 200, 255))
sliderRow(100, "sfx", "Sound Effects", "Eggs, buttons, rewards", rgb(140, 235, 120))
sliderRow(186, "bright", "Brightness", "Make the game darker / brighter", rgb(255, 214, 60))
-- the saved values (set by the server when the data loads)
local loadedSettings = false
local function loadSettings()
	if loadedSettings or player:GetAttribute("SetMusic") == nil then return end
	loadedSettings = true
	SETTINGS.music = math.clamp(tonumber(player:GetAttribute("SetMusic")) or 0.7, 0, 1)
	SETTINGS.sfx = math.clamp(tonumber(player:GetAttribute("SetSfx")) or 0.8, 0, 1)
	SETTINGS.bright = math.clamp(tonumber(player:GetAttribute("SetBright")) or 0.5, 0, 1)
	applySettings()
	for _, f in pairs(sliders) do f() end
end
player:GetAttributeChangedSignal("SetMusic"):Connect(loadSettings)
applySettings()
loadSettings()

-- (12-11) TIME OF DAY: 5 picture buttons. "My Time" (default) = the player's own clock and time zone (LocalDayNight);
-- the others fix the sky to morning / day / sunset / night for this player only. Saved on the server (SetTime).
do
	local MODES = {
		{ key = 0, name = "My Time", emoji = "\u{1F552}", phase = nil, a = rgb(120, 200, 255), b = rgb(60, 120, 220) },
		{ key = 1, name = "Morning", emoji = "\u{1F305}", phase = "morning", a = rgb(255, 205, 225), b = rgb(240, 140, 170) },
		{ key = 2, name = "Day", emoji = "\u{2600}\u{FE0F}", phase = "noon", a = rgb(255, 240, 140), b = rgb(255, 190, 40) },
		{ key = 3, name = "Sunset", emoji = "\u{1F307}", phase = "afternoon", a = rgb(255, 190, 130), b = rgb(240, 110, 70) },
		{ key = 4, name = "Night", emoji = "\u{1F319}", phase = "night", a = rgb(150, 140, 230), b = rgb(70, 60, 160) },
	}
	local row = new("Frame", setWin.body, { Position = UDim2.fromOffset(18, 272), Size = UDim2.new(1, -36, 0, 150), BackgroundColor3 = rgb(45, 50, 65), ZIndex = 4 })
	new("UICorner", row, { CornerRadius = UDim.new(0, 8) })
	new("UIStroke", row, { Thickness = 3, Color = BLACK })
	label(row, { Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(240, 30), Text = "Time of Day", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	local note = label(row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(240, 22), Text = "", TextColor3 = rgb(190, 200, 220), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5, StrokeT = 2 })
	local holder = new("Frame", row, { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 42), Size = UDim2.new(1, -20, 0, 98), ZIndex = 5 })
	new("UIListLayout", holder, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8) })
	local btns = {}
	local current = 0
	local function paint()
		for k, b in pairs(btns) do
			local on = k == current
			b.stroke.Color = on and WHITE or BLACK
			b.stroke.Thickness = on and 4 or 3
			b.frame.BackgroundTransparency = on and 0 or 0.35
			b.check.Visible = on
		end
		local m = MODES[current + 1]
		note.Text = current == 0 and ("Your clock: " .. os.date("%H:%M")) or (m.name .. " for you only")
	end
	local function applyMode(k, save)
		current = math.clamp(math.floor(tonumber(k) or 0), 0, 4)
		Lighting:SetAttribute("PlayerPhase", MODES[current + 1].phase)
		paint()
		if save then Remotes:WaitForChild("SaveTimeMode"):FireServer(current) end
	end
	for _, m in ipairs(MODES) do
		local f = new("TextButton", holder, { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(92, 96), BackgroundColor3 = WHITE, ZIndex = 6, LayoutOrder = m.key })
		new("UICorner", f, { CornerRadius = UDim.new(0, 10) })
		new("UIGradient", f, { Rotation = 90, Color = seq(m.a, m.b) })
		local stroke = new("UIStroke", f, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		-- (12-12 c) LEGO pictures: pixel art made of little bricks, each with its stud on top (like the game's blocks)
		local pic = new("Frame", f, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(54, 54), ZIndex = 7 })
		local LEGO = {
			[0] = { map = { "..OOOOO..", ".OWWKWWO.", "OWWWKWWWO", "OWWWKWWWO", "OWWWRKKWO", "OWWWWWWWO", "OWWWWWWWO", ".OWWWWWO.", "..OOOOO.." },
				pal = { O = rgb(60, 45, 75), W = rgb(250, 250, 245), K = rgb(40, 35, 50), R = rgb(230, 60, 60) } },
			[1] = { map = { ".........", "...YYY...", "..YYLYY..", ".YYLYYYY.", ".YYYYYYY.", "BBBBBBBBB", ".........", ".BBBBBBB.", "........." },
				pal = { Y = rgb(255, 200, 60), L = rgb(255, 240, 160), B = rgb(80, 165, 255) } },
			[2] = { map = { "....Y....", ".Y..Y..Y.", "..YYYYY..", "..YLLYY..", "YYYLYYYYY", "..YYYYY..", "..YYYYY..", ".Y..Y..Y.", "....Y...." },
				pal = { Y = rgb(255, 205, 40), L = rgb(255, 245, 170) } },
			[3] = { map = { ".........", "...YYY...", "..YYYYY..", ".YYLYYYY.", ".YYYYYYY.", "PPPPPPPPP", ".........", ".PPPPPPP.", "........." },
				pal = { Y = rgb(255, 120, 55), L = rgb(255, 200, 120), P = rgb(150, 70, 150) } },
			[4] = { map = { "..MMM...S", ".MMM.....", "MMM......", "MMM...S..", "MMM......", "MMM......", ".MMM....S", "..MMMM...", "...MMMM.." },
				pal = { M = rgb(255, 235, 140), S = rgb(255, 255, 255) } },
		}
		local art = LEGO[m.key]
		local CELL = 6
		for r, line in ipairs(art.map) do
			for c = 1, #line do
				local col = art.pal[line:sub(c, c)]
				if col then
					local brick = new("Frame", pic, { Position = UDim2.fromOffset((c - 1) * CELL, (r - 1) * CELL), Size = UDim2.fromOffset(CELL, CELL), BackgroundColor3 = col, ZIndex = 8 })
					new("UIStroke", brick, { Thickness = 1, Color = col:Lerp(BLACK, 0.45), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
					local stud = new("Frame", brick, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = col:Lerp(WHITE, 0.35), ZIndex = 9 })
					new("UICorner", stud, { CornerRadius = UDim.new(1, 0) })
				end
			end
		end
		label(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -8, 0, 24), Text = m.name, ZIndex = 7, StrokeT = 2.5 })
		local check = label(f, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(28, 28), Text = "\u{2714}", TextColor3 = rgb(120, 255, 120), ZIndex = 8, StrokeT = 2.5, Visible = false })
		btns[m.key] = { frame = f, stroke = stroke, check = check }
		wire(f, function() applyMode(m.key, true) end)
	end
	local function loadMode() applyMode(player:GetAttribute("SetTime") or 0, false) end
	player:GetAttributeChangedSignal("SetTime"):Connect(function() if (player:GetAttribute("SetTime") or 0) ~= current then loadMode() end end)
	loadMode()
	task.spawn(function() while true do task.wait(20); if current == 0 then paint() end end end)
end
-- (12-13) WALK SPEED slider (x1..x2): only after the speed code (attribute SpeedUnlocked); the window grows for it.
-- Saved and applied on the server (Remotes.SaveWalkSpeed, checked there).
do
	local speedRow = sliderRow(436, "speed", "Walk Speed", "Secret code reward", rgb(255, 140, 220), function(v) return "x" .. string.format("%.1f", 1 + v) end)
	local function refreshSpeed()
		local on = player:GetAttribute("SpeedUnlocked") == true
		speedRow.Visible = on
		setWin.frame.Size = UDim2.fromOffset(560, on and 630 or 540)
		SETTINGS.speed = math.clamp((tonumber(player:GetAttribute("SetSpeed")) or 1) - 1, 0, 1)
		sliders.speed()
	end
	player:GetAttributeChangedSignal("SpeedUnlocked"):Connect(refreshSpeed)
	player:GetAttributeChangedSignal("SetSpeed"):Connect(refreshSpeed)
	refreshSpeed()
end

-- JUKEBOX window (press E at the record trophy next to the duck at your island entrance): the songs, LOOP and
-- FAVOURITES (the star on each song; "Favourites only" plays just those). Click a song to play it now.
-- The music is local (only you hear it); loop / favourites are saved with the settings. Every join starts at song 1.
jukeWin = window("Jukebox", "purple", "star", 540, 690)
do
	local Sounds = require(ReplicatedStorage.Shared:WaitForChild("Sounds"))
	local list = new("Frame", jukeWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 1, -56), ZIndex = 4 })
	new("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	local function favMask() return tonumber(SoundService:GetAttribute("MusicFavs")) or 0 end
	local function isFav(n) return math.floor(favMask() / 2 ^ (n - 1)) % 2 == 1 end
	local function save()
		Remotes:WaitForChild("SaveSettings"):FireServer(SETTINGS.music, SETTINGS.sfx, SETTINGS.bright, 0,
			SoundService:GetAttribute("MusicLoop") == true, favMask(), SoundService:GetAttribute("MusicFavOnly") == true)
	end
	-- top row: LOOP and FAVOURITES ONLY
	local top = new("Frame", list, { BackgroundTransparency = 1, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 50), ZIndex = 5 })
	local function toggle(x, w, text)
		local btn = new("TextButton", top, { Text = "", AutoButtonColor = true, Position = UDim2.new(x, x > 0 and 5 or 0, 0, 0), Size = UDim2.new(w, -5, 1, 0), BackgroundColor3 = rgb(70, 75, 90), ZIndex = 5 })
		new("UICorner", btn, { CornerRadius = UDim.new(0, 8) })
		new("UIStroke", btn, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local l = label(btn, { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), Text = text, ZIndex = 6 })
		return btn, l
	end
	local loopBtn, loopTxt = toggle(0, 0.42, "LOOP: OFF")
	local favBtn, favTxt = toggle(0.42, 0.58, "FAVOURITES ONLY: OFF")
	local rows = {}
	local function paint()
		local loopOn = SoundService:GetAttribute("MusicLoop") == true
		local favOn = SoundService:GetAttribute("MusicFavOnly") == true
		loopBtn.BackgroundColor3 = loopOn and rgb(60, 185, 80) or rgb(70, 75, 90)
		loopTxt.Text = loopOn and "LOOP: ON" or "LOOP: OFF"
		favBtn.BackgroundColor3 = favOn and rgb(230, 160, 20) or rgb(70, 75, 90)
		favTxt.Text = favOn and "FAVOURITES ONLY: ON" or "FAVOURITES ONLY: OFF"
		local now = tonumber(SoundService:GetAttribute("MusicTrack")) or 0
		for n, r in pairs(rows) do
			local on = now == n
			r.frame.BackgroundColor3 = on and rgb(120, 70, 200) or rgb(45, 50, 65)
			r.state.Text = on and (loopOn and "ON LOOP" or "PLAYING") or ""
			local fav = isFav(n)
			r.star.ImageTransparency = fav and 0 or 0.65
			r.star.ImageColor3 = fav and Color3.new(1, 1, 1) or rgb(120, 120, 130)
		end
	end
	wire(loopBtn, function()
		SoundService:SetAttribute("MusicLoop", not SoundService:GetAttribute("MusicLoop"))
		save(); paint()
		jukeWin.flash(SoundService:GetAttribute("MusicLoop") and "Loop ON: the song repeats" or "Loop OFF: the next song plays after", true)
	end)
	wire(favBtn, function()
		local on = not SoundService:GetAttribute("MusicFavOnly")
		SoundService:SetAttribute("MusicFavOnly", on)
		save(); paint()
		if on and favMask() == 0 then jukeWin.flash("Tap the stars to choose your favourite songs!", false)
		else jukeWin.flash(on and "Only your favourite songs will play" or "All the songs will play", true) end
	end)
	for i, m in ipairs(Sounds.MUSIC) do
		local row = new("TextButton", list, { Text = "", AutoButtonColor = true, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = rgb(45, 50, 65), ZIndex = 5 })
		new("UICorner", row, { CornerRadius = UDim.new(0, 8) })
		new("UIStroke", row, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label(row, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -190, 1, -16), Text = i .. ".  " .. m.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		local st = label(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0), Size = UDim2.fromOffset(110, 24), Text = "", TextColor3 = rgb(255, 214, 60), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6, StrokeT = 2 })
		local starBtn = new("TextButton", row, { Text = "", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 42), ZIndex = 7 })
		local star = image(starBtn, "star", { Size = UDim2.fromScale(1, 1), ZIndex = 7 })
		rows[i] = { frame = row, state = st, star = star }
		starBtn.Activated:Connect(function()
			play(clickSnd)
			local bit = 2 ^ (i - 1)
			SoundService:SetAttribute("MusicFavs", isFav(i) and favMask() - bit or favMask() + bit)
			save(); paint()
			jukeWin.flash(isFav(i) and (m.name .. " added to favourites") or (m.name .. " removed from favourites"), isFav(i))
		end)
		row.Activated:Connect(function()
			play(clickSnd)
			SoundService:SetAttribute("MusicPlay", i .. ":" .. os.clock())
			jukeWin.flash("Now playing: " .. m.name, true)
			if SETTINGS.music <= 0 then jukeWin.flash("Music is at 0% - turn it up in Settings", false) end
		end)
	end
	for _, at in ipairs({ "MusicTrack", "MusicLoop", "MusicFavOnly", "MusicFavs" }) do SoundService:GetAttributeChangedSignal(at):Connect(paint) end
	openJukebox = function() paint(); jukeWin.open() end -- (12-14: the MUSIC button at the top left)
	paint()
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		if prompt.Name == "JukeboxPrompt" then paint(); jukeWin.open() end
	end)
end

-- JOIN COMMUNITY (sign + floor button next to the incubator): the server checks everything (GameServer tryCommunity).
-- Stepping on the button when not a member -> Roblox's own "join community" prompt, then the server checks again.
do
	local GroupService = game:GetService("GroupService")
	local claimRemote = Remotes:WaitForChild("CommunityClaim")
	Remotes:WaitForChild("CommunityJoin").OnClientEvent:Connect(function()
		local gid = Config.COMMUNITY.groupId
		if gid <= 0 then return end
		local ok = pcall(GroupService.PromptJoinAsync, GroupService, gid)
		if ok then task.wait(1); claimRemote:InvokeServer() end
	end)
	-- the sign on your island shows the coins you get (same formula as the server: Config.communityReward)
	local function amountText()
		return "+$" .. Config.format(Config.communityReward(player:GetAttribute("Rebirths") or 0, player:GetAttribute("RewardIncome") or 0, player:GetAttribute("CashMultiplier") or 1))
	end
	task.spawn(function()
		while true do
			local isl = workspace:FindFirstChild("PlayerIsland" .. tostring(player:GetAttribute("Plot") or 0))
			local sign = isl and isl:FindFirstChild("CommunitySign")
			local f = sign and sign:FindFirstChild("Board") and sign.Board:FindFirstChild("Face")
			local amt = f and f:FindFirstChild("Frame") and f.Frame:FindFirstChild("Pill") and f.Frame.Pill:FindFirstChild("Amount")
			if amt then amt.Text = amountText() end
			task.wait(1)
		end
	end)
end

-- WELCOME BACK window (offline earnings = EGGS): when you come back, how long you were away and the eggs your ducks
-- laid. CLAIM = free; CLAIM x2 = Robux product (Config.SHOP OfflineX2). The eggs go into the egg basket (deposit them).
-- The server keeps the amount (OfflineEggs / OfflineSecs attributes); leaving without claiming gives them x1.
do
	-- (12-10) simple and clean, like the reference: "Offline Eggs", a 3D egg basket, the amount and two buttons
	local backWin = window("Welcome Back", "orange", "i2_calendarclock", 560, 545)
	backWin.always = true -- (opens even during the tutorial: the offline eggs must never stay hidden)
	darkBody(backWin)
	local body = backWin.body
	local function fmtTime(s)
		s = math.floor(s or 0)
		local h, m = s // 3600, (s % 3600) // 60
		if h > 0 then return h .. "h " .. m .. "m" end
		return math.max(1, m) .. " min"
	end
	label(body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(420, 46), Text = "Offline Eggs", ZIndex = 6, StrokeT = 3.5 })
	local awayText = label(body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(420, 22), Text = "", TextColor3 = rgb(220, 220, 230), ZIndex = 6, StrokeT = 2 })
	-- (12-10) the offline picture (the user's image), with a soft breathing pulse
	local pic = new("ImageLabel", body, { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Image = "rbxthumb://type=Asset&id=125058276147119&w=420&h=420", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.fromOffset(300, 176), ZIndex = 6 })
	local picScale = new("UIScale", pic)
	RunService.RenderStepped:Connect(function()
		if not backWin.frame.Visible then return end
		local t = os.clock()
		picScale.Scale = 1 + math.sin(t * 2) * 0.03
		pic.Rotation = math.sin(t * 1.3) * 2
	end)
	local amountText = gradText(label(body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 264), Size = UDim2.fromOffset(470, 58), Text = "", ZIndex = 6, StrokeT = 4 }), rgb(255, 240, 170), rgb(255, 165, 40))
	-- (12-10) lego buttons: the 3D lego panel with studs (like the Upgrades cards), the text on top
	local function button(x, top, sub, col)
		local b, face = panel3D(body, col, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, 342), Size = UDim2.fromOffset(222, 88), ZIndex = 6 }, 24, 12, 222, 88)
		b:SetAttribute("BurstColor", col)
		local t1 = label(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, sub and 0.38 or 0.5, 0), Size = UDim2.new(1, -24, 0, sub and 40 or 48), Text = top, ZIndex = 9, StrokeT = 3 })
		local t2 = sub and label(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.78, 0), Size = UDim2.new(1, -24, 0, 22), Text = sub, ZIndex = 9, StrokeT = 2 }) or nil
		return b, t1, t2
	end
	local claimBtn = button(-120, "Claim", nil, rgb(75, 200, 60))
	local x2Btn, _, x2Sub = button(120, "Claim x2", "\u{E002} " .. (Config.shopItem("OfflineX2") and Config.shopItem("OfflineX2").price or ""), rgb(250, 190, 25))
	local tag = label(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 196, 0, 330), Size = UDim2.fromOffset(130, 28), Rotation = 12, Text = "x2 Eggs!", ZIndex = 9, StrokeT = 2.5 })
	new("UIGradient", tag, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 95, 95)), ColorSequenceKeypoint.new(0.25, rgb(255, 220, 60)), ColorSequenceKeypoint.new(0.5, rgb(95, 255, 120)), ColorSequenceKeypoint.new(0.75, rgb(95, 185, 255)), ColorSequenceKeypoint.new(1, rgb(225, 115, 255)) }) })
	task.spawn(function() -- (the real price from Roblox)
		local id = Config.shopId("OfflineX2")
		if id > 0 then
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Product)
			if ok and info and info.PriceInRobux then x2Sub.Text = "\u{E002} " .. info.PriceInRobux end
		end
	end)
	local function refresh()
		awayText.Text = "You were away for " .. fmtTime(player:GetAttribute("OfflineSecs"))
		local eggs = player:GetAttribute("OfflineEggs") or 0
		amountText.Text = Config.format(eggs) .. (eggs == 1 and " Egg" or " Eggs")
		return eggs
	end
	local busy = false
	wire(claimBtn, function()
		if busy then return end
		busy = true
		local ok = Remotes:WaitForChild("OfflineClaim"):InvokeServer()
		busy = false
		if ok then closeWindow(); soonToast(nil, "Eggs added to your basket - DEPOSIT them in the shop!", "coin") end
	end)
	wire(x2Btn, function()
		local ok, res = Remotes:WaitForChild("ShopBuy"):InvokeServer("OfflineX2")
		if ok and res ~= "prompt" then backWin.flash(tostring(res), true) end
		if not ok then backWin.flash(res == "nothing" and "Already claimed!" or "Please wait a moment...", false) end
	end)
	local shown = false
	local function check()
		local coins = refresh()
		if coins > 0 and not shown then
			shown = true
			task.delay(2.5, function() -- (after the HUD has appeared)
				if (player:GetAttribute("OfflineEggs") or 0) > 0 then refresh(); backWin.open() end
			end)
		elseif coins <= 0 and shown then
			if backWin.frame.Visible then closeWindow() end
			shown = false
		end
	end
	for _, at in ipairs({ "OfflineEggs", "OfflineSecs" }) do player:GetAttributeChangedSignal(at):Connect(check) end
	-- closing with X = CLAIM (free), so the eggs never stay hidden
	backWin.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if not backWin.frame.Visible and (player:GetAttribute("OfflineEggs") or 0) > 0 and not busy then
			busy = true
			Remotes:WaitForChild("OfflineClaim"):InvokeServer()
			busy = false
		end
	end)
	check()
end

-- HOW TO PLAY window: 4 simple pictures (lake, deposit, collect, incubator) - Shared.HowToPlay (also on the island signs)
helpWin = window("How to Play", "green", "i2_book", 780, 560)
local helpBuilt = false
function openHelp()
	if not helpBuilt then -- (built the first time it opens: the pictures are 3D models)
		helpBuilt = true
		local holder = new("Frame", helpWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -16), ZIndex = 5 })
		require(ReplicatedStorage.Shared:WaitForChild("HowToPlay")).build(holder)
	end
	helpWin.open()
end

-- CODES window (kit layout; codes are added later)
codesWin = window("Codes", "blue", "check", 600, 330, "CodesWindow")
codesWin.body.Message.Text = "There are <font color=\"#5BA8FF\">no codes</font> right now.\nNew codes will come with updates!"
wire(codesWin.body.RedeemButton, function()
	local box = codesWin.body.CodeBoxFrame:FindFirstChild("CodeBox")
	if not box or box.Text == "" then codesWin.flash("Type a code first!", false) return end
	local ok, msg = Remotes.RedeemCode:InvokeServer(box.Text)
	codesWin.flash(tostring(msg), ok)
	if ok then box.Text = "" end
end)

-- GIFTS window (kit layout; gifting is added with the shop)
-- GIFTS window: buy a game pass FOR another player in this server (Robux; the server checks everything and gives it
-- to them - Config.SHOP "gift" items). Pick the pass, pick the player (or type the name), press the green button.
giftWin = window("Gifts", "purple", "gift", 580, 520, "GiftWindow")
do
	local body = giftWin.body
	local giftPass = "X2Coins"
	local giftTo -- (a Player)
	local passBtns = {}
	body.PlayerList.Position = UDim2.fromOffset(18, 152) -- (12-13: 6 passes in 2 rows above the list)
	body.PlayerList.Size = UDim2.new(1, -36, 0, 172)
	body.Empty.Position = UDim2.new(0.5, 0, 0, 230)
	local passRow = new("Frame", body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 52), Size = UDim2.new(1, -36, 0, 92), ZIndex = 5 })
	new("UIGridLayout", passRow, { CellSize = UDim2.fromOffset(170, 42), CellPadding = UDim2.fromOffset(8, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder })
	local function paintGift()
		local it = Config.shopItem(giftPass)
		body.Section.Text = "- Gift \"" .. it.name .. "\" To -"
		for k, b in pairs(passBtns) do b.BackgroundColor3 = k == giftPass and rgb(150, 80, 245) or rgb(45, 50, 65) end
		for _, row in ipairs(body.PlayerList:GetChildren()) do
			if row:IsA("TextButton") then row.BackgroundColor3 = (giftTo and row.Name == tostring(giftTo.UserId)) and rgb(150, 80, 245) or rgb(45, 50, 65) end
		end
	end
	for gi, key in ipairs(Config.ALL_PASSES) do
		local it = Config.shopItem(key)
		local b = new("TextButton", passRow, { Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(160, 44), BackgroundColor3 = rgb(45, 50, 65), ZIndex = 6, LayoutOrder = gi })
		new("UICorner", b, { CornerRadius = UDim.new(0, 8) })
		new("UIStroke", b, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label(b, { Size = UDim2.new(1, -10, 1, -8), Position = UDim2.fromOffset(5, 4), Text = it.name, ZIndex = 7, StrokeT = 2 })
		b.Activated:Connect(function() play(clickSnd); giftPass = key; paintGift() end)
		passBtns[key] = b
	end
	local function refreshPlayers()
		for _, c in ipairs(body.PlayerList:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
		local list = body.PlayerList:FindFirstChildOfClass("UIListLayout") or new("UIListLayout", body.PlayerList, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.Name })
		local n = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then
				n += 1
				local row = new("TextButton", body.PlayerList, { Name = tostring(p.UserId), Text = "", AutoButtonColor = true, Size = UDim2.new(1, -12, 0, 44), BackgroundColor3 = rgb(45, 50, 65), ZIndex = 6 })
				new("UICorner", row, { CornerRadius = UDim.new(0, 8) })
				new("UIStroke", row, { Thickness = 2.5, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
				label(row, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 1, -12), Text = p.DisplayName .. "  (@" .. p.Name .. ")", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7, StrokeT = 2 })
				row.Activated:Connect(function() play(clickSnd); giftTo = p; body.UserBoxFrame.UserBox.Text = p.Name; paintGift() end)
			end
		end
		body.PlayerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
		body.Empty.Visible = n == 0
		if giftTo and giftTo.Parent ~= Players then giftTo = nil end
		paintGift()
	end
	if not Config.GIFTS_ENABLED then
		local soon = new("Frame", body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 90), BackgroundColor3 = rgb(150, 80, 245), Rotation = -4, ZIndex = 30 })
		new("UICorner", soon, { CornerRadius = UDim.new(0, 12) })
		new("UIStroke", soon, { Thickness = 4, Color = BLACK })
		label(soon, { Size = UDim2.new(1, -20, 1, -16), Position = UDim2.fromOffset(10, 8), Text = "COMING SOON!", ZIndex = 31 })
	end
	Players.PlayerAdded:Connect(refreshPlayers)
	Players.PlayerRemoving:Connect(function() task.defer(refreshPlayers) end)
	refreshPlayers()
	body.UserBoxFrame.UserBox.PlaceholderText = "Player name"
	body.UserBoxFrame.UserBox.FocusLost:Connect(function()
		local t = body.UserBoxFrame.UserBox.Text:lower()
		giftTo = nil
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and (p.Name:lower() == t or p.DisplayName:lower() == t) then giftTo = p end
		end
		paintGift()
	end)
	wire(body.ConfirmButton, function()
		if not Config.GIFTS_ENABLED then giftWin.flash("Gifts are coming soon!", false) return end
		if not giftTo or giftTo.Parent ~= Players then giftWin.flash("Choose a player in this server first!", false) return end
		local ok, res = Remotes:WaitForChild("ShopBuy"):InvokeServer("Gift" .. giftPass, giftTo.UserId)
		if ok then
			giftWin.flash(res == "prompt" and "Complete the purchase to send the gift!" or tostring(res), true)
		else
			giftWin.flash(({ owned = giftTo.DisplayName .. " already has it!", soon = "Gifts are coming soon!", ["no player"] = "That player left the server." })[res] or "Please wait a moment...", false)
		end
	end)
end

-- (12-13) FINISH NOW: now and then (server: one ad every 10 min) a free short video ad instead of Robux. The ad is
-- only offered when Roblox has one for this player (AdService); otherwise the Robux purchase opens as before.
do
	local AdService = game:GetService("AdService")
	local RunServiceF = game:GetService("RunService")
	local finWin = window("Finish Now", "orange", "i2_calendarclock", 520, 330)
	darkBody(finWin)
	local body = finWin.body
	local info = label(body, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 40), Text = "Finish it right now!", ZIndex = 5 })
	local function bigButton(y, col, text, sub)
		local b = new("TextButton", body, { Text = "", AutoButtonColor = true, Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -48, 0, 82), BackgroundColor3 = col, ZIndex = 5 })
		new("UICorner", b, { CornerRadius = UDim.new(0, 10) })
		new("UIStroke", b, { Thickness = 3, Color = BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label(b, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 44), Text = text, ZIndex = 6 })
		label(b, { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 0, 22), Text = sub, TextColor3 = rgb(235, 240, 255), ZIndex = 6, StrokeT = 2 })
		return b
	end
	local adBtn = bigButton(62, rgb(55, 180, 75), "\u{25B6} WATCH AN AD - FREE", "A short video ad (up to 30 s), then it is finished")
	local buyBtn = bigButton(156, rgb(150, 80, 245), "\u{E002} 10 - FINISH NOW", "Pay with Robux")
	local current
	wire(adBtn, function()
		local key = current
		closeWindow()
		if key then
			local ok, res = Remotes:WaitForChild("FinishChoice"):InvokeServer(key, "ad")
			if not ok and res == "wait" then Remotes:WaitForChild("FinishChoice"):InvokeServer(key, "robux") end
		end
	end)
	wire(buyBtn, function()
		local key = current
		closeWindow()
		if key then Remotes:WaitForChild("FinishChoice"):InvokeServer(key, "robux") end
	end)
	Remotes:WaitForChild("FinishOffer").OnClientEvent:Connect(function(key)
		if key ~= "FinishProcessor" and key ~= "FinishIncubator" then return end
		current = key
		local avail = RunServiceF:IsStudio() -- (Studio: the ad is simulated)
		if not avail then
			local ok, res = pcall(function() return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo) end)
			avail = ok and type(res) == "table" and res.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
		end
		if not avail then Remotes:WaitForChild("FinishChoice"):InvokeServer(key, "robux") return end
		local it = Config.shopItem(key)
		buyBtn:FindFirstChildOfClass("TextLabel").Text = "\u{E002} " .. (it and it.price or 10) .. " - FINISH NOW"
		info.Text = key == "FinishProcessor" and "Finish the egg tower now!" or "Finish the incubator now!"
		finWin.open()
	end)
end

-- COIN SHOP window (the "+" next to your coins): coin packs, boosts, wheel spins and game passes for Robux.
-- The prices are read from Roblox once the products exist (Config.SHOP_IDS); until then Config.SHOP's prices show.
shopWin = window("Coin Shop", "green", "i2_coin", 760, 620)
do
	local scroll = new("ScrollingFrame", shopWin.body, { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 1, -48), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, BorderSizePixel = 0, ZIndex = 4 })
	new("UIListLayout", scroll, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local THEMES = { Coins = "gold", Boosts = "purple", ["Wheel Spins"] = "blue", ["Game Passes"] = "green" }
	local cards = {}
	local secLabels = {}
	local prices = {}
	local function priceText(it)
		if it.kind == "pass" and player:GetAttribute("Own" .. it.key) then
			if Config.PASS_TOGGLES[it.key] then return player:GetAttribute(it.key .. "On") and "ON" or "OFF" end -- (12-13: the switch)
			return "OWNED"
		end
		if it.kind == "pass" and player:GetAttribute("FriendPrice") then -- (12-11 friend code: every pass for 2 Robux)
			local f = Config.shopItem("Friend" .. it.key)
			return "\u{E002} " .. (f and f.price or 2)
		end
		return "\u{E002} " .. (prices[it.key] or it.price)
	end
	local function wordText(it)
		if it.kind == "coins" then
			local r = player:GetAttribute("Rebirths") or 0
			local amount = math.max(math.floor(it.min * 2 ^ r), math.floor((player:GetAttribute("RewardIncome") or 0) * (player:GetAttribute("CashMultiplier") or 1) * it.minutes * 60))
			return Config.format(amount) .. " Coins"
		end
		return it.text or ""
	end
	local order = 0
	for _, sec in ipairs(Config.SHOP_SECTIONS) do
		order += 1
		secLabels[sec] = label(scroll, { LayoutOrder = order, Size = UDim2.new(1, -20, 0, 34), Text = sec, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 214, 60), ZIndex = 5 })
		if sec == "Wheel Spins" then -- (Roblox policy: the chances are shown before buying)
			local parts = {}
			for _, o in ipairs(wheelOdds()) do table.insert(parts, o.name .. " " .. pctText(o.pct)) end
			local oddsLine = label(secLabels[sec], { Position = UDim2.fromOffset(150, 0), Size = UDim2.new(1, -150, 1, 0), Text = "Chances: " .. table.concat(parts, "  |  "), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(220, 220, 235), ZIndex = 6, StrokeT = 1.5 })
			table.insert(onSpinsPolicy, function()
				if spinsRestricted then oddsLine.Text = "Spin packs are not available in your country." end
			end)
		end
		order += 1
		local grid = new("Frame", scroll, { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -20, 0, 176), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5 })
		new("UIGridLayout", grid, { CellSize = UDim2.fromOffset(160, 176), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
		local k = 0
		for _, it in ipairs(Config.SHOP) do
			if it.section == sec then
				k += 1
				local card = clone("Slot", grid, { Name = it.key, LayoutOrder = k, Size = UDim2.fromOffset(160, 176) })
				theme(card, THEMES[sec] or "gold")
				card.Title.Text = it.name
				card.Title.Size = UDim2.new(0.92, 0, 0, 24)
				card.Icon.Visible = false
				local box = new("Frame", card, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = card.Icon.Position, Size = UDim2.fromOffset(60, 60), ZIndex = 6 })
				if it.icon == "duck_up" then -- (12-13 Auto Transform) a duck with a green up arrow
					duckIcon(new("Frame", box, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.45, 0.55), Size = UDim2.fromScale(1.5, 1.5), ZIndex = 6 }), 4)
					image(box, "i2_arrow", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1.15, -0.05), Size = UDim2.fromScale(0.5, 0.5), ImageColor3 = rgb(120, 255, 110), ZIndex = 8 })
				elseif it.icon == "potion_purple" or it.icon == "egg_golden" or it.icon == "magnet" then setImage(new("ImageLabel", box, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6 }), it.icon)
				else image(box, it.icon, { Size = UDim2.fromScale(1, 1), ZIndex = 6 }) end
				card.Word.TextWrapped = true
				wire(card.StatusButton, function()
					if it.kind == "pass" and player:GetAttribute("Own" .. it.key) then
						if Config.PASS_TOGGLES[it.key] then -- (12-13) owned: the button switches it ON / OFF
							local ok, on = Remotes:WaitForChild("PassToggle"):InvokeServer(it.key)
							if ok then shopWin.flash(it.name .. (on and " ON" or " OFF"), on); pop(card, 1.08) end
							return
						end
						shopWin.flash("You already have " .. it.name .. "!", true) return
					end
					local ok, res = Remotes:WaitForChild("ShopBuy"):InvokeServer(it.key)
					if ok then
						if res ~= "prompt" then shopWin.flash(tostring(res), true); pop(card, 1.08) end
					else
						shopWin.flash(({ owned = "You already have it!", soon = "Coming soon!", restricted = "Not available in your country." })[res] or "Please wait a moment...", false)
					end
				end)
				cards[it.key] = { card = card, it = it }
				if it.kind == "spins" then table.insert(onSpinsPolicy, function() card.Visible = not spinsRestricted end) end
				local id = Config.shopId(it.key)
				if id > 0 then
					task.spawn(function()
						local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, it.kind == "pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
						if ok and info and info.PriceInRobux then prices[it.key] = info.PriceInRobux end
					end)
				end
			end
		end
	end
	local function refreshShop()
		for _, c in pairs(cards) do
			c.card.Word.Text = wordText(c.it)
			local b = c.card.StatusButton
			b.Label.Text = priceText(c.it)
			theme(b, (b.Label.Text == "OWNED" or b.Label.Text == "OFF") and "grey" or "green")
		end
	end
	for _, a in ipairs({ "OwnX2Coins", "OwnX2Eggs", "OwnAutoCollect", "RewardIncome", "CashMultiplier", "Rebirths", "FriendPrice",
		"OwnAutoCoins", "OwnAutoTransform", "OwnBuyMax", "AutoCoinsOn", "AutoTransformOn", "BuyMaxOn" }) do player:GetAttributeChangedSignal(a):Connect(refreshShop) end
	-- openShop(key?): with a shop key (e.g. "X2Eggs") the list scrolls to that card and it pops
	function openShop(key)
		refreshShop()
		shopWin.open()
		local c = key and cards[key]
		if c then
			task.delay(0.1, function()
				local lab = secLabels[c.it.section]
				if lab then scroll.CanvasPosition = Vector2.new(0, math.max(0, lab.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y - 4)) end
				pop(c.card, 1.15)
				if c.it.kind == "pass" and not player:GetAttribute("Own" .. c.it.key) then shopWin.flash("Get " .. c.it.name .. " here!", true) end
			end)
		end
	end
	-- the x2 EGGS / AUTO COLLECT floor buttons (server) send you here when you don't have the pass yet
	local lastOpen = 0
	Remotes:WaitForChild("OpenShop").OnClientEvent:Connect(function(key)
		if type(key) ~= "string" or os.clock() - lastOpen < 2 then return end
		lastOpen = os.clock()
		openShop(key)
	end)
	refreshShop()
end

------------------------------------------------------------
-- RESPONSIVE: one UIScale for the whole HUD (phone / tablet / PC)
------------------------------------------------------------
-- EVERY DEVICE (PC, phones, tablets) uses the SAME layout as the PC, only scaled to the screen. The one extra rule:
-- the top-left buttons never go under Roblox's top bar (menu / chat buttons) when the HUD is scaled down.
local BONUS_GAP = bonus.Position.Y.Offset - topLeft.Position.Y.Offset -- (TopLeft -> x2 Coins)
local function fit()
	task.defer(refitWindows)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 800)
	local s = Config.hudScale(vp) -- (12-11: shared rule; big PC screens no longer stop at x1.25)
	hudScale.Scale = s
	local top = 60 + math.max(0, math.ceil(60 / s) - 60) -- (= 60 on PC; a bit lower on small screens)
	topLeft.Position = UDim2.fromOffset(14, top)
	bonus.Position = UDim2.fromOffset(14, top + BONUS_GAP)
end
fit()
-- only a real change of the screen (rotating / resizing) re-fits, once it has settled
local lastVp = workspace.CurrentCamera.ViewportSize
local fitToken = 0
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	fitToken += 1
	local my = fitToken
	task.delay(0.3, function()
		if my ~= fitToken then return end
		local vp = workspace.CurrentCamera.ViewportSize
		if math.abs(vp.X - lastVp.X) < 8 and math.abs(vp.Y - lastVp.Y) < 8 then return end
		lastVp = vp
		fit()
	end)
end)

------------------------------------------------------------
-- LIVE DATA (player attributes from the server; nothing hardcoded)
------------------------------------------------------------
local lastCoins = player:GetAttribute("Coins")
local lastCarried = player:GetAttribute("CarriedValue") or 0
local shownCoins = lastCoins or 0
local coinTween

local function refreshCoins()
	local coins = player:GetAttribute("Coins") or 0
	if player:GetAttribute("InfiniteCoins") then
		coinsText.Text = "INFINITE"
	elseif lastCoins and coins > lastCoins then
		local nv = Instance.new("NumberValue")
		nv.Value = shownCoins
		nv.Changed:Connect(function(v) coinsText.Text = Config.format(math.floor(v)) end)
		if coinTween then coinTween:Cancel() end
		coinTween = TweenService:Create(nv, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Value = coins })
		coinTween.Completed:Connect(function() coinsText.Text = Config.format(player:GetAttribute("Coins") or 0); nv:Destroy() end)
		coinTween:Play()
		pushEarning(coins - lastCoins)
		pop(cCounter, 1.12)
	else
		if coinTween then coinTween:Cancel() end
		coinsText.Text = Config.format(coins)
	end
	shownCoins = coins
	lastCoins = coins
end
local function refreshBonus()
	local mult = player:GetAttribute("RebirthMultiplier") or 1
	local nd = player:GetAttribute("TotalDucks") or 0
	duckText.Text = Config.format(nd) .. (nd == 1 and " Duck" or " Ducks")
	multText.Text = "x" .. Config.format(player:GetAttribute("CashMultiplier") or mult) .. " Coins"
	bonusPrice.Text = player:GetAttribute("X2Cash") and "OWNED" or (bonusPrice:GetAttribute("Price") or "")
	rbText.Text = "Rebirth " .. (player:GetAttribute("Rebirths") or 0)
end
local function refreshFeathers()
	featherText.Text = Config.format(player:GetAttribute("GoldenFeathers") or 0)
	local today = player:GetAttribute("FeathersToday") or 0
	dayText.Text = Config.format(today) .. " / " .. Config.format(Config.FEATHERS_PER_DAY)
	dayText.TextColor3 = today >= Config.FEATHERS_PER_DAY and rgb(255, 120, 120) or WHITE
end
local function refreshEggs()
	local carried = player:GetAttribute("CarriedValue") or 0 -- coins these eggs give (before the coin multiplier)
	eggCount.Text = Config.format(carried)
	local stored, cap = player:GetAttribute("StoredEggs") or 0, player:GetAttribute("BoxCapacity") or 0
	boxText.Text = "Box " .. stored .. " / " .. cap
	if player:GetAttribute("SkyOwned") then -- (12-12 g) + the Sky Pond's box
		boxText.Text ..= "   Sky " .. (player:GetAttribute("SkyStored") or 0) .. " / " .. (player:GetAttribute("SkyCapacity") or 50)
	end
	boxBar.Size = UDim2.fromOffset(player:GetAttribute("SkyOwned") and 320 or 200, 26)
	TweenService:Create(boxFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(cap > 0 and math.clamp(stored / cap, 0, 1) or 0, 1) }):Play()
	if carried > lastCarried then
		pop(basket, 1.12) -- (the "+value" number comes from Remotes.EggCollected: one per egg)
	end
	lastCarried = carried
end
local function refreshProduction()
	-- the real average: eggs laid per second x their value (+ golden eggs and the Egg Value upgrade)
	-- egg value / laying time of every duck (e.g. an 8-coin egg every 8 s = 1 / sec), rounded to a whole number
	-- the egg value of every duck in the lake, added up (e.g. 3 Original Ducks = 3 x $8 = $24 / sec)
	-- (12-12 e) the REAL value per second: every duck lays one egg every 8 s, so it is the egg values / 8 (+ golden
	-- eggs and the Egg Value upgrade) = attribute EggsPerSec; small amounts keep their decimals ($1.13 / sec)
	local sum = player:GetAttribute("EggValueSum") or 0
	local ps = player:GetAttribute("EggsPerSec") or 0
	local txt
	if ps >= 100 then txt = Config.format(ps)
	elseif ps >= 10 then txt = string.format("%.1f", ps)
	else txt = string.format("%.2f", ps) end
	if ps < 100 then txt = txt:gsub("(%.%d-)0+$", "%1"):gsub("%.$", "") end
	prodText.Text = sum > 0 and ("Your Ducks lay $" .. txt .. " / sec") or "Buy ducks to start laying eggs!"
end

local hooks = {
	Coins = { refreshCoins }, InfiniteCoins = { refreshCoins },
	RebirthMultiplier = { refreshBonus }, Rebirths = { refreshBonus }, TotalDucks = { refreshBonus }, CashMultiplier = { refreshBonus }, X2Cash = { refreshBonus },
	GoldenFeathers = { refreshFeathers }, FeathersToday = { refreshFeathers },
	CarriedEggs = { refreshEggs }, CarriedValue = { refreshEggs }, StoredEggs = { refreshEggs }, BoxCapacity = { refreshEggs },
	SkyStored = { refreshEggs }, SkyCapacity = { refreshEggs }, SkyOwned = { refreshEggs },
	IncomePerSec = { refreshProduction }, EggsPerSec = { refreshProduction }, EggValueSum = { refreshProduction },
}
for attr, fns in pairs(hooks) do
	player:GetAttributeChangedSignal(attr):Connect(function() for _, fn in ipairs(fns) do fn() end end)
end
for _, attr in ipairs({ "Upgrades", "GoldenFeathers", "Coins", "BuyTier", "Discovered", "Rebirths", "SkyOwned", "SkyUpkeepPaid" }) do
	player:GetAttributeChangedSignal(attr):Connect(function() if openWin == upWin then refreshUpgrades() end end)
end
for _, attr in ipairs({ "Rebirths", "Coins", "Discovered", "Upgrades", "CentralTier", "BuyTier", "X2Cash", "SkyOwned", "SkyUpkeepPaid" }) do
	player:GetAttributeChangedSignal(attr):Connect(function() if openWin == rbWin then refreshRebirth() end end)
end
-- "!" BADGES: Playtime (a reward ready), Index (a reward ready), Rebirth (requirements met), Wheel (a spin
-- ready). (Daily has its own; Settings / Codes / Upgrades never get one.)
do
	local badges = {}
	for _, name in ipairs({ "Playtime", "Index", "Rebirth", "LuckyWheel" }) do
		local t = rightMenu:FindFirstChild(name)
		if t then badges[name] = makeBadge(t) end
	end
	local function canRebirth()
		local n = player:GetAttribute("Rebirths") or 0
		if n >= Config.REBIRTH_MAX then return false end
		local req = Config.rebirthRequirement(n + 1)
		if not req then return false end
		return (player:GetAttribute("CentralTier") or 1) >= req.tier
			and (player:GetAttribute("InfiniteCoins") or (player:GetAttribute("Coins") or 0) >= req.coins)
			and (not req.sky or player:GetAttribute("SkyOwned") == true) and (not req.upkeep or player:GetAttribute("SkyUpkeepPaid") == true)
	end
	local function indexReady()
		local r = Config.INDEX_REWARDS[(player:GetAttribute("IndexClaimed") or 0) + 1]
		if not r then return false end
		local n = 0
		for _, v in pairs(decode("Discovered")) do if v == true then n += 1 end end
		return n >= r.need
	end
	local function playReady()
		local secs, claimed = playSecs(), playClaimed()
		for i, r in ipairs(Config.PLAYTIME) do if not claimed[i] and secs >= r.at * 60 then return true end end
		return false
	end
	local function wheelReady()
		return (player:GetAttribute("WheelFreeDay") or 0) ~= Config.dayIndex() or (player:GetAttribute("WheelSpins") or 0) > 0
	end
	function refreshBadges()
		if badges.Playtime then badges.Playtime.Visible = playReady() end
		if badges.Index then badges.Index.Visible = indexReady() end
		if badges.Rebirth then badges.Rebirth.Visible = canRebirth() end
		if badges.LuckyWheel then badges.LuckyWheel.Visible = wheelReady() end
	end
	for _, attr in ipairs({ "Rebirths", "BuyTier", "CentralTier", "Coins", "InfiniteCoins", "IndexClaimed", "Discovered", "PlayBase", "PlayAt", "PlayDay", "PlayClaimed", "WheelFreeDay", "WheelSpins" }) do
		player:GetAttributeChangedSignal(attr):Connect(refreshBadges)
	end
	task.spawn(function() while true do task.wait(1); refreshBadges() end end) -- (playtime / a new day)
	refreshBadges()
end
refreshCoins(); refreshBonus(); refreshFeathers(); refreshEggs(); refreshProduction()
refreshUpgrades(); refreshRebirth()
