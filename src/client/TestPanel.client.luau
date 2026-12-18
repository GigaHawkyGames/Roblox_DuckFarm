-- Duck Evolution - simple TEST panel (temporary, only for testing the game loop)
-- Shows the player's state and has buttons for the server actions. Everything is validated
-- on the server; this panel only sends requests. Replace it with the real UI later.

-- debugging tool: only shown inside Roblox Studio (the real UI is MainUI)
if not game:GetService("RunService"):IsStudio() then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage.Shared.DuckConfig)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "TestPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50 -- above the HUD and the crate menu
gui.Parent = player:WaitForChild("PlayerGui")

-- (12-12 g) the panel scrolls (it got taller than the screen with the REBIRTH TEST tools)
local frame = Instance.new("ScrollingFrame")
frame.Size = UDim2.new(0, 285, 1, -60)
frame.CanvasSize = UDim2.new()
frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
frame.ScrollingDirection = Enum.ScrollingDirection.Y
frame.ScrollBarThickness = 6
frame.BorderSizePixel = 0
frame.Position = UDim2.new(0, 12, 1, -12)
frame.AnchorPoint = Vector2.new(0, 1)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
frame.BackgroundTransparency = 0.15
frame.Parent = gui
frame.Visible = false -- hidden by default; the TEST button shows it
do
	local t = Instance.new("TextButton")
	t.Name = "TestToggle"
	t.Size = UDim2.fromOffset(70, 26)
	t.AnchorPoint = Vector2.new(1, 1)
	t.Position = UDim2.new(1, -12, 1, -12) -- bottom-right (the HUD uses the bottom-left)
	t.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	t.BackgroundTransparency = 0.15
	t.TextColor3 = Color3.fromRGB(255, 210, 60)
	t.Font = Enum.Font.GothamBold
	t.TextSize = 13
	t.Text = "TEST"
	t.Parent = gui
	Instance.new("UICorner", t).CornerRadius = UDim.new(0, 6)
	-- while the panel is open, the HUD on the right (menu tiles + duck counter) slides out of the way
	local TweenService = game:GetService("TweenService")
	local moved = {}
	local function rightHud(open)
		local main = player.PlayerGui:FindFirstChild("MainUI")
		if not main then return end
		for _, o in ipairs(main:GetChildren()) do
			if o:IsA("GuiObject") and o.AnchorPoint.X == 1 and o.Position.X.Scale == 1 then
				if open and not moved[o] then
					moved[o] = o.Position
					TweenService:Create(o, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = o.Position + UDim2.fromOffset(450, 0) }):Play()
				elseif not open and moved[o] then
					TweenService:Create(o, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = moved[o] }):Play()
					moved[o] = nil
				end
			end
		end
	end
	t.MouseButton1Click:Connect(function()
		frame.Visible = not frame.Visible
		rightHud(frame.Visible)
		player:SetAttribute("TestPanelOpen", frame.Visible or nil) -- (local only) the crate menu moves left
	end)
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.new(1, -12, 1, -44)
end
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
local pad = Instance.new("UIPadding", frame)
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 14)
local list = Instance.new("UIListLayout", frame)
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder

local order = 0
local function label(textSize, color)
	order += 1
	local l = Instance.new("TextLabel")
	l.LayoutOrder = order
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamMedium
	l.TextSize = textSize
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = ""
	l.Parent = frame
	return l
end

local function button(text, color, onClick)
	order += 1
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 34)
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = frame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	b.MouseButton1Click:Connect(onClick)
	return b
end

local title = label(16, Color3.fromRGB(255, 210, 60))
title.Font = Enum.Font.GothamBlack
title.Text = "TEST PANEL"
local info = label(14)
local ducksInfo = label(13, Color3.fromRGB(200, 220, 255))

local message = nil
local function show(text, kind)
	message.Text = text
	message.TextColor3 = (kind == "bad") and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(140, 255, 160)
end

local function slots()
	local ok, t = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Slots") or "[]")
	return ok and t or {}
end

local function countByLevel()
	local counts = table.create(Config.MAX_LEVEL, 0)
	for _, lvl in ipairs(slots()) do
		if lvl > 0 then counts[lvl] += 1 end
	end
	return counts
end

local buyButton = button("Buy " .. Config.Levels[1].name .. " (" .. Config.format(Config.DUCK_PRICE) .. ")", Color3.fromRGB(40, 150, 80), function()
	Remotes.BuyDuck:FireServer()
end)

local fuseButton = button("Fuse (auto)", Color3.fromRGB(150, 70, 220), function()
	-- the server fuses every possible group of 3 identical ducks, again and again (cascade)
	Remotes.FuseDuck:FireServer("all")
end)



-- test tool: type an amount and set your coins to exactly that value
order += 1
local coinsRow = Instance.new("Frame")
coinsRow.LayoutOrder = order
coinsRow.Size = UDim2.new(1, 0, 0, 34)
coinsRow.BackgroundTransparency = 1
coinsRow.Parent = frame
local coinsBox = Instance.new("TextBox")
coinsBox.Size = UDim2.new(0.5, -4, 1, 0)
coinsBox.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
coinsBox.TextColor3 = Color3.new(1, 1, 1)
coinsBox.PlaceholderText = "Amount..."
coinsBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 160)
coinsBox.Font = Enum.Font.GothamBold
coinsBox.TextSize = 15
coinsBox.Text = ""
coinsBox.ClearTextOnFocus = false
coinsBox.Parent = coinsRow
Instance.new("UICorner", coinsBox).CornerRadius = UDim.new(0, 6)
local setCoins = Instance.new("TextButton")
setCoins.Position = UDim2.new(0.5, 4, 0, 0)
setCoins.Size = UDim2.new(0.5, -4, 1, 0)
setCoins.BackgroundColor3 = Color3.fromRGB(200, 160, 20)
setCoins.Font = Enum.Font.GothamBold
setCoins.TextSize = 15
setCoins.TextColor3 = Color3.new(1, 1, 1)
setCoins.Text = "Set coins"
setCoins.Parent = coinsRow
Instance.new("UICorner", setCoins).CornerRadius = UDim.new(0, 6)
local function applyCoins()
	local amount = tonumber((coinsBox.Text:gsub("[%s,%.]", "")))
	if not amount then
		show("Type a number first (e.g. 5000).", "bad")
		return
	end
	local ok, msg = Remotes.SetCoins:InvokeServer(amount)
	show(tostring(msg), ok and "good" or "bad")
end
setCoins.MouseButton1Click:Connect(applyCoins)
coinsBox.FocusLost:Connect(function(enter) if enter then applyCoins() end end)

-- test tool: type an amount and set your Golden Feathers to exactly that value
do
	order += 1
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundTransparency = 1
	row.Parent = frame
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.5, -4, 1, 0)
	box.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = "Feathers..."
	box.PlaceholderColor3 = Color3.fromRGB(150, 150, 160)
	box.Font = Enum.Font.GothamBold
	box.TextSize = 15
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Parent = row
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	local set = Instance.new("TextButton")
	set.Position = UDim2.new(0.5, 4, 0, 0)
	set.Size = UDim2.new(0.5, -4, 1, 0)
	set.BackgroundColor3 = Color3.fromRGB(150, 90, 230)
	set.Font = Enum.Font.GothamBold
	set.TextSize = 15
	set.TextColor3 = Color3.new(1, 1, 1)
	set.Text = "Set feathers"
	set.Parent = row
	Instance.new("UICorner", set).CornerRadius = UDim.new(0, 6)
	local function apply()
		local amount = tonumber((box.Text:gsub("[%s,%.]", "")))
		if not amount then show("Type a number first (e.g. 500).", "bad"); return end
		local ok, msg = Remotes:WaitForChild("SetFeathers"):InvokeServer(amount)
		show(tostring(msg), ok and "good" or "bad")
	end
	set.MouseButton1Click:Connect(apply)
	box.FocusLost:Connect(function(enter) if enter then apply() end end)
end

-- test tool: put a crate in your hand (number = crate tier 1..31, e.g. 1 Starter, 2 Shadow ... 31 Cosmic)
order += 1
local crateRow = Instance.new("Frame")
crateRow.LayoutOrder = order
crateRow.Size = UDim2.new(1, 0, 0, 34)
crateRow.BackgroundTransparency = 1
crateRow.Parent = frame
local crateBox = Instance.new("TextBox")
crateBox.Size = UDim2.new(0.38, -4, 1, 0)
crateBox.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
crateBox.TextColor3 = Color3.new(1, 1, 1)
crateBox.PlaceholderText = "Crate 1-31"
crateBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 160)
crateBox.Font = Enum.Font.GothamBold
crateBox.TextSize = 14
crateBox.Text = ""
crateBox.ClearTextOnFocus = false
crateBox.Parent = crateRow
Instance.new("UICorner", crateBox).CornerRadius = UDim.new(0, 6)
local giveCrate = Instance.new("TextButton")
giveCrate.Position = UDim2.new(0.38, 4, 0, 0)
giveCrate.Size = UDim2.new(0.62, -4, 1, 0)
giveCrate.BackgroundColor3 = Color3.fromRGB(230, 120, 30)
giveCrate.Font = Enum.Font.GothamBold
giveCrate.TextSize = 14
giveCrate.TextColor3 = Color3.new(1, 1, 1)
giveCrate.Text = "Crate in hand"
giveCrate.Parent = crateRow
Instance.new("UICorner", giveCrate).CornerRadius = UDim.new(0, 6)
local crateName = label(12, Color3.fromRGB(255, 190, 120))
do
	local CrateConfig = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
	local function preview()
		local n = tonumber(crateBox.Text)
		local info = n and CrateConfig.byTier(math.floor(n))
		crateName.Text = info and (math.floor(n) .. " = " .. info.name) or "Crates: 1 Starter ... 31 Cosmic"
	end
	crateBox:GetPropertyChangedSignal("Text"):Connect(preview)
	preview()
	local function apply()
		local n = tonumber(crateBox.Text)
		if not n then show("Type a crate number (1 to " .. #CrateConfig.CRATES .. ").", "bad"); return end
		local ok, msg = Remotes:WaitForChild("DevGiveCrate"):InvokeServer(n)
		show(tostring(msg), ok and "good" or "bad")
	end
	giveCrate.MouseButton1Click:Connect(apply)
	crateBox.FocusLost:Connect(function(enter) if enter then apply() end end)
end

-- REBIRTH TEST (12-12 g): jump to any Rebirth, get the next one's requirements, or Rebirth at once (server: DevRebirth)
do
	local head = label(14, Color3.fromRGB(255, 120, 220))
	head.Font = Enum.Font.GothamBlack
	head.Text = "REBIRTH TEST"
	local rInfo = label(12, Color3.fromRGB(235, 205, 255))
	local DEV = Remotes:WaitForChild("DevRebirth", 10)
	local function call(action, n)
		if not DEV then show("DevRebirth not found.", "bad"); return end
		local ok, msg = DEV:InvokeServer(action, n)
		show(tostring(msg), ok and "good" or "bad")
	end
	order += 1
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundTransparency = 1
	row.Parent = frame
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.38, -4, 1, 0)
	box.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = "Rebirth #"
	box.PlaceholderColor3 = Color3.fromRGB(150, 150, 160)
	box.Font = Enum.Font.GothamBold
	box.TextSize = 14
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Parent = row
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	local go = Instance.new("TextButton")
	go.Position = UDim2.new(0.38, 4, 0, 0)
	go.Size = UDim2.new(0.62, -4, 1, 0)
	go.BackgroundColor3 = Color3.fromRGB(190, 60, 170)
	go.Font = Enum.Font.GothamBold
	go.TextSize = 14
	go.TextColor3 = Color3.new(1, 1, 1)
	go.Text = "Go to Rebirth"
	go.Parent = row
	Instance.new("UICorner", go).CornerRadius = UDim.new(0, 6)
	local function jump()
		local n = tonumber(box.Text)
		if not n then show("Type a Rebirth number (0, 1, 2 ... 16 = Sky Pond).", "bad"); return end
		call("jump", math.floor(n))
	end
	go.MouseButton1Click:Connect(jump)
	box.FocusLost:Connect(function(enter) if enter then jump() end end)
	button("Ready for next Rebirth", Color3.fromRGB(150, 70, 200), function() call("ready") end)
	button("Rebirth now (+1)", Color3.fromRGB(120, 40, 170), function() call("now") end)
	local function refreshR()
		local n = player:GetAttribute("Rebirths") or 0
		local req = Config.rebirthRequirement(n + 1)
		local txt = string.format("Now: Rebirth %d | shop tier %d | big duck tier %d\nLake: %d / %d spots%s\nNext (Rebirth %d): big duck tier %d + %s coins",
			n, Config.shopTier(n), player:GetAttribute("CentralTier") or 0, player:GetAttribute("LakeDucks") or 0, player:GetAttribute("LakeMax") or 0,
			player:GetAttribute("SkyOwned") and " | Sky Pond owned" or "", n + 1, req and req.tier or 0, req and Config.format(req.coins) or "-")
		if req and req.sky and not player:GetAttribute("SkyOwned") then txt ..= "\n+ buy the Sky Pond (" .. Config.format(Config.skyPrice()) .. ")" end
		if req and req.upkeep then txt ..= "\n+ Sky Pond upkeep " .. Config.format(req.upkeep) .. (player:GetAttribute("SkyUpkeepPaid") and " (paid)" or " (not paid)") end
		rInfo.Text = txt
	end
	for _, at in ipairs({ "Rebirths", "CentralTier", "LakeDucks", "LakeMax", "SkyOwned", "SkyUpkeepPaid" }) do player:GetAttributeChangedSignal(at):Connect(refreshR) end
	refreshR()
end

message = label(13)
local hint = label(12, Color3.fromRGB(170, 170, 180))
hint.Text = "Jump into your egg box and touch the eggs to collect them. Turn eggs into coins at the EGG PROCESSOR (DEPOSIT, then COLLECT). Step on FUSE at the Duck Fusion machine. Type an amount and press Set coins to test with any money."

------------------------------------------------------------
-- CODES window (developer test codes, redeemed on the server)
------------------------------------------------------------
local codesWindow = Instance.new("Frame")
codesWindow.Name = "CodesWindow"
codesWindow.Size = UDim2.fromOffset(300, 170)
codesWindow.Position = UDim2.fromScale(0.5, 0.5)
codesWindow.AnchorPoint = Vector2.new(0.5, 0.5)
codesWindow.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
codesWindow.Visible = false
codesWindow.Parent = gui
Instance.new("UICorner", codesWindow).CornerRadius = UDim.new(0, 10)

local codesTitle = Instance.new("TextLabel")
codesTitle.Size = UDim2.new(1, -50, 0, 36)
codesTitle.Position = UDim2.fromOffset(14, 6)
codesTitle.BackgroundTransparency = 1
codesTitle.Font = Enum.Font.GothamBlack
codesTitle.TextSize = 20
codesTitle.TextColor3 = Color3.fromRGB(255, 210, 60)
codesTitle.TextXAlignment = Enum.TextXAlignment.Left
codesTitle.Text = "CODES"
codesTitle.Parent = codesWindow

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(30, 30)
closeButton.Position = UDim2.new(1, -38, 0, 8)
closeButton.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 16
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Text = "X"
closeButton.Parent = codesWindow
Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0, 6)

local codeBox = Instance.new("TextBox")
codeBox.Size = UDim2.new(1, -28, 0, 36)
codeBox.Position = UDim2.fromOffset(14, 48)
codeBox.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
codeBox.Font = Enum.Font.GothamMedium
codeBox.TextSize = 16
codeBox.TextColor3 = Color3.fromRGB(30, 30, 30)
codeBox.PlaceholderText = "Enter code"
codeBox.Text = ""
codeBox.ClearTextOnFocus = false
codeBox.Parent = codesWindow
Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 6)

local redeemButton = Instance.new("TextButton")
redeemButton.Size = UDim2.new(1, -28, 0, 34)
redeemButton.Position = UDim2.fromOffset(14, 92)
redeemButton.BackgroundColor3 = Color3.fromRGB(40, 150, 80)
redeemButton.Font = Enum.Font.GothamBold
redeemButton.TextSize = 16
redeemButton.TextColor3 = Color3.new(1, 1, 1)
redeemButton.Text = "REDEEM"
redeemButton.Parent = codesWindow
Instance.new("UICorner", redeemButton).CornerRadius = UDim.new(0, 6)

local codeMessage = Instance.new("TextLabel")
codeMessage.Size = UDim2.new(1, -28, 0, 30)
codeMessage.Position = UDim2.fromOffset(14, 132)
codeMessage.BackgroundTransparency = 1
codeMessage.Font = Enum.Font.GothamMedium
codeMessage.TextSize = 14
codeMessage.TextColor3 = Color3.new(1, 1, 1)
codeMessage.Text = ""
codeMessage.Parent = codesWindow

local busy = false
redeemButton.MouseButton1Click:Connect(function()
	if busy then return end
	busy = true
	local ok, ok2, msg = pcall(function() return Remotes.RedeemCode:InvokeServer(codeBox.Text) end)
	if not ok then ok2, msg = false, "Could not reach the server." end
	codeMessage.Text = msg or ""
	codeMessage.TextColor3 = ok2 and Color3.fromRGB(140, 255, 160) or Color3.fromRGB(255, 120, 120)
	busy = false
end)
closeButton.MouseButton1Click:Connect(function() codesWindow.Visible = false end)

-- TIME OF DAY preview: shows the morning / noon / afternoon / night look (only for you); AUTO = your real clock
do
	local Lighting = game:GetService("Lighting")
	local phaseLabel = label(12, Color3.fromRGB(255, 225, 150))
	order += 1
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundTransparency = 1
	row.Parent = frame
	local grid = Instance.new("UIListLayout", row)
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.Padding = UDim.new(0, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	row.Name = "PhaseRow"
	local PHASES = {
		{ "morning", "Morn", Color3.fromRGB(240, 170, 90) }, { "noon", "Noon", Color3.fromRGB(70, 160, 235) },
		{ "afternoon", "Aft", Color3.fromRGB(230, 120, 60) }, { "night", "Night", Color3.fromRGB(40, 45, 110) }, { nil, "Auto", Color3.fromRGB(90, 90, 110) },
	}
	local function refreshPhase()
		local p = Lighting:GetAttribute("PreviewPhase")
		phaseLabel.Text = "Time of day: " .. (p and string.upper(p) or ("AUTO (" .. string.upper(tostring(Lighting:GetAttribute("LocalPhase") or "?")) .. ")"))
	end
	for i, ph in ipairs(PHASES) do
		local b = Instance.new("TextButton")
		b.Name = "Phase" .. ph[2]
		b.LayoutOrder = i
		b.Size = UDim2.new(0.2, -4, 1, 0)
		b.BackgroundColor3 = ph[3]
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = ph[2]
		b.Parent = row
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(function() Lighting:SetAttribute("PreviewPhase", ph[1]) end)
	end
	Lighting:GetAttributeChangedSignal("PreviewPhase"):Connect(refreshPhase)
	Lighting:GetAttributeChangedSignal("LocalPhase"):Connect(refreshPhase)
	refreshPhase()
end

-- GAME PASSES (test): switch them on / off for yourself (this session only, nothing is bought or saved)
for _, ps in ipairs({ { "X2Coins", "x2 Coins", "OwnX2Coins" }, { "X2Eggs", "x2 Eggs", "OwnX2Eggs" }, { "AutoCollect", "Auto Collect", "OwnAutoCollect" },
	{ "AutoCoins", "Auto Coins", "OwnAutoCoins" }, { "AutoTransform", "Auto Transform", "OwnAutoTransform" }, { "BuyMax", "Buy Max", "OwnBuyMax" } }) do
	local b
	b = button("", Color3.fromRGB(70, 70, 85), function()
		local ok, msg = Remotes:WaitForChild("DevTogglePass"):InvokeServer(ps[1])
		show(tostring(msg), ok and "good" or "bad")
	end)
	local function paint()
		local on = player:GetAttribute(ps[3]) == true
		b.Text = "PASS " .. ps[2] .. ": " .. (on and "ON" or "OFF")
		b.BackgroundColor3 = on and Color3.fromRGB(40, 160, 70) or Color3.fromRGB(150, 45, 55)
	end
	player:GetAttributeChangedSignal(ps[3]):Connect(paint)
	paint()
end

-- FRIEND BOOSTS (test): fake 0..5 friends in the server (each press +1, after 5 back to 0)
do
	local fbtn
	fbtn = button("", Color3.fromRGB(130, 70, 190), function()
		local ok, msg = Remotes:WaitForChild("DevSetFriends"):InvokeServer()
		show(tostring(msg), ok and "good" or "bad")
	end)
	local function paintF() fbtn.Text = "FRIENDS IN SERVER: " .. (player:GetAttribute("FriendCount") or 0) .. " (+1)" end
	player:GetAttributeChangedSignal("FriendCount"):Connect(paintF)
	paintF()
end

button("CODES", Color3.fromRGB(90, 90, 110), function()
	codeMessage.Text = ""
	codesWindow.Visible = not codesWindow.Visible
end)

local function refresh()
	local coins = player:GetAttribute("Coins") or 0
	info.Text = string.format("Coins: %s\nDucks: %d / %d spots\nEggs in box: %d / %d  (%s coins)\nEggs carried: %d  (%s coins)\nProcessor: %d eggs  (ready: %s coins)\nGolden Feathers: %d",
		player:GetAttribute("InfiniteCoins") and "UNLIMITED (test code)" or Config.format(coins),
		player:GetAttribute("DuckCount") or 0, player:GetAttribute("UnlockedSlots") or 0,
		player:GetAttribute("StoredEggs") or 0, player:GetAttribute("BoxCapacity") or 0, Config.format(player:GetAttribute("StoredValue") or 0),
		player:GetAttribute("CarriedEggs") or 0, Config.format(player:GetAttribute("CarriedValue") or 0),
		player:GetAttribute("ProcQueue") or 0, Config.format(player:GetAttribute("ProcReady") or 0), player:GetAttribute("GoldenFeathers") or 0)

	local counts, parts = countByLevel(), {}
	for lvl = 1, Config.MAX_LEVEL do
		if counts[lvl] > 0 then table.insert(parts, Config.Levels[lvl].name .. " x" .. counts[lvl]) end
	end
	ducksInfo.Text = (#parts > 0) and table.concat(parts, "\n") or "No ducks yet"

end

for _, attr in ipairs({ "GoldenFeathers", "ProcQueue", "ProcReady", "ProcCapacity", "BoxCapacity", "InfiniteCoins", "Coins", "DuckCount", "UnlockedSlots", "StoredEggs", "StoredValue", "CarriedEggs", "CarriedValue", "Slots" }) do
	player:GetAttributeChangedSignal(attr):Connect(refresh)
end
refresh()

Remotes.Notify.OnClientEvent:Connect(function(text, kind)
	show(text, kind)
end)
