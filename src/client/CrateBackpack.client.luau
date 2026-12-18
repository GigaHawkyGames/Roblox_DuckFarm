-- CRATE BACKPACK + LAKE COUNTER (client, visual only; 12-12 c). Bottom left, just above "Rebirth" and the coins:
--   * LAKE COUNTER "Ducks 5/20": ducks in the lake / spots. When the lake is ready to TRANSFORM (12 ducks of the big
--     duck's tier: attribute TransformReady) it pulses slowly gold.
--   * BACKPACK button (next to it): opens a window with the stored crates (attribute CrateBag = JSON list of crate tiers,
--     BagCapacity = Crate Backpack upgrade). Only the crates are shown: clicking one puts it in your hand
--     (Remotes.CrateBag "hold", with its index AND tier so a stale window can't take the wrong one).
--     LOCKED until the first level of the Crate Backpack upgrade is bought (Upgrades menu).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DuckConfig"))
local CrateConfig = require(ReplicatedStorage.Shared:WaitForChild("CrateConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Crates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Crates")
local BAG = Remotes:WaitForChild("CrateBag")

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local ICONS2 = "rbxassetid://133273098529001"
local KIT = "rbxassetid://80802791043649" -- (18 = lock)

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
	new("UIStroke", t, { Thickness = stroke or 2.5, Color = rgb(30, 20, 40), LineJoinMode = Enum.LineJoinMode.Round })
	return t
end
local function corner(o, r) new("UICorner", o, { CornerRadius = UDim.new(0, r or 12) }) end
local function grad(o, a, b) new("UIGradient", o, { Rotation = 90, Color = ColorSequence.new(a, b) }) end

-- the window is above the HUD (DisplayOrder 8); the counter + button row is UNDER MainUI (5) so its windows cover it
local gui = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "CrateBackpack", ResetOnSpawn = false, DisplayOrder = 8, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local uiScale = new("UIScale", gui)
local rowGui = new("ScreenGui", player.PlayerGui, { Name = "LakeCounterRow", ResetOnSpawn = false, DisplayOrder = 4, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local rowScale = new("UIScale", rowGui)
local function fit() uiScale.Scale = Config.hudScale(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize); rowScale.Scale = uiScale.Scale end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local function decodeBag()
	local ok, t = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("CrateBag") or "[]")
	return (ok and type(t) == "table") and t or {}
end

-- a small 3D picture of a crate (ViewportFrame)
local function cratePic(parent, tier, props)
	local vf = new("ViewportFrame", parent, { BackgroundTransparency = 1, Ambient = rgb(200, 200, 200), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.7) })
	for k, v in pairs(props or {}) do vf[k] = v end
	local info = CrateConfig.byTier(tier)
	local src2 = info and Crates:FindFirstChild(info.model)
	if src2 then
		local m = src2:Clone()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Light") then d:Destroy()
			elseif d:IsA("BasePart") and d.Name:sub(1, 2) == "FX" then d:Destroy() end
		end
		-- (12-12 f) a nicer angle: the crate's front turned a little to the side, seen from just above (like the hatch
		-- animation), the whole crate inside the picture with some room around it, and a soft glow in its colour behind it
		local glow = src2:GetAttribute("ColorGlow") or rgb(255, 200, 60)
		local halo = new("Frame", parent, { BackgroundColor3 = glow, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(74, 74), ZIndex = (props and props.ZIndex or 13) - 1 })
		halo.Position = UDim2.new(0.5, 0, 0, ((props and props.Position and props.Position.Y.Offset) or 4) + 43)
		new("UICorner", halo, { CornerRadius = UDim.new(1, 0) })
		new("UIGradient", halo, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 1) }) })
		m:PivotTo(CFrame.Angles(0, math.rad(-28), 0))
		m.Parent = vf
		local cf, sz = m:GetBoundingBox()
		local cam = new("Camera", vf, { FieldOfView = 34 })
		local dist = (sz.Magnitude * 0.5) / math.tan(math.rad(17)) * 1.12
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0.42, 1).Unit * dist, cf.Position)
		vf.CurrentCamera = cam
	end
	return vf
end

------------------------------------------------------------
-- bottom-left row: LAKE COUNTER + BACKPACK button (above "Rebirth" / feathers / coins: MainUI Counters, 210 high)
------------------------------------------------------------
local ROW_BOTTOM = -12 - 210 - 8
local pill = new("Frame", rowGui, { Name = "LakeCounter", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, ROW_BOTTOM - 8), Size = UDim2.fromOffset(176, 48), BackgroundColor3 = rgb(30, 22, 48) })
corner(pill, 24)
local pillEdge = new("UIStroke", pill, { Thickness = 3, Color = rgb(150, 110, 230), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local pillText = label(pill, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -20, 1, -12), Text = "Ducks 0/20" }, 2.5)
local GOLD = rgb(255, 205, 40)
local function refreshLake()
	pillText.Text = "Ducks " .. tostring(player:GetAttribute("LakeDucks") or 0) .. "/" .. tostring(player:GetAttribute("LakeMax") or Config.LAKE_SLOTS)
end
for _, a in ipairs({ "LakeDucks", "LakeMax" }) do player:GetAttributeChangedSignal(a):Connect(refreshLake) end
refreshLake()
-- (12-14) GALAXY LAKE goal (only after the last Rebirth, with the Galaxy big duck): Galaxy Ducks in the lake / spots
local galaxy = new("Frame", rowGui, { Name = "GalaxyLake", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, ROW_BOTTOM - 8 - 56), Size = UDim2.fromOffset(250, 46),
	BackgroundColor3 = rgb(45, 20, 90), Visible = false })
corner(galaxy, 23)
new("UIStroke", galaxy, { Thickness = 3, Color = rgb(255, 205, 40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
new("UIGradient", galaxy, { Rotation = 0, Color = ColorSequence.new(rgb(120, 70, 220), rgb(40, 90, 200)) })
local galaxyText = label(galaxy, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -20, 1, -12), Text = "" }, 2.5)
local function refreshGalaxy()
	local goal = tonumber(player:GetAttribute("GalaxyGoal")) or 0
	local have = tonumber(player:GetAttribute("GalaxyDucks")) or 0
	galaxy.Visible = goal > 0
	if goal > 0 then
		galaxyText.Text = have >= goal and "\u{2B50} GALAXY LAKE COMPLETE! \u{2B50}" or ("\u{2B50} Galaxy Lake " .. have .. "/" .. goal)
		galaxyText.TextColor3 = have >= goal and GOLD or WHITE
	end
end
for _, a in ipairs({ "GalaxyDucks", "GalaxyGoal" }) do player:GetAttributeChangedSignal(a):Connect(refreshGalaxy) end
refreshGalaxy()
RunService.RenderStepped:Connect(function()
	if player:GetAttribute("TransformReady") == true then
		local k = 0.5 + 0.5 * math.sin(os.clock() * 2.4) -- (slow pulse, ~2.6 s)
		pillText.TextColor3 = WHITE:Lerp(GOLD, k)
		pillEdge.Color = rgb(150, 110, 230):Lerp(GOLD, k)
		pill.BackgroundColor3 = rgb(30, 22, 48):Lerp(rgb(95, 65, 10), k)
	elseif pillText.TextColor3 ~= WHITE then
		pillText.TextColor3 = WHITE
		pillEdge.Color = rgb(150, 110, 230)
		pill.BackgroundColor3 = rgb(30, 22, 48)
	end
end)

local openBtn = new("TextButton", rowGui, { Name = "BackpackButton", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16 + 176 + 10, 1, ROW_BOTTOM), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = WHITE })
corner(openBtn, 14)
grad(openBtn, rgb(255, 196, 90), rgb(205, 110, 35))
new("UIStroke", openBtn, { Thickness = 3, Color = rgb(70, 35, 15) })
local btnScale = new("UIScale", openBtn)
new("ImageLabel", openBtn, { BackgroundTransparency = 1, Image = ICONS2, ImageRectOffset = Vector2.new(192, 465), ImageRectSize = Vector2.new(152, 154), ScaleType = Enum.ScaleType.Fit,
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.72, 0.72), ZIndex = 2 })
local btnCount = label(openBtn, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -1), Size = UDim2.new(1, -6, 0, 20), Text = "0/0", ZIndex = 3 }, 2)
local lockCover = new("Frame", openBtn, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 0.45, ZIndex = 4, Visible = false })
corner(lockCover, 14)
new("ImageLabel", lockCover, { BackgroundTransparency = 1, Image = KIT, ImageRectSize = Vector2.new(128, 128), ImageRectOffset = Vector2.new((18 % 8) * 128, math.floor(18 / 8) * 128),
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.6, 0.6), ZIndex = 5 })

------------------------------------------------------------
-- the window: only the crates; click one = it goes to your hand
------------------------------------------------------------
local WIN_W, WIN_H = 520, 380
local win = new("Frame", gui, { Name = "BackpackWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(WIN_W, WIN_H), BackgroundColor3 = WHITE, Visible = false, ZIndex = 10 })
corner(win, 20)
grad(win, rgb(70, 55, 95), rgb(35, 25, 55))
new("UIStroke", win, { Thickness = 5, Color = rgb(255, 190, 70) })
local winScale = new("UIScale", win)
local head = new("Frame", win, { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = WHITE, ZIndex = 11 })
corner(head, 20)
grad(head, rgb(255, 200, 80), rgb(225, 125, 35))
local titleL = label(head, { Position = UDim2.fromOffset(20, 8), Size = UDim2.new(1, -110, 0, 46), Text = "BACKPACK", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 }, 3)
local closeB = new("TextButton", head, { Text = "X", FontFace = FONT, TextScaled = true, TextColor3 = WHITE, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = rgb(225, 50, 60), ZIndex = 13 })
corner(closeB, 12)
new("UIStroke", closeB, { Thickness = 3, Color = rgb(90, 15, 20), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local hint = label(win, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -40, 0, 22), Text = "Tap a crate to take it in your hand.", TextColor3 = rgb(220, 210, 240), ZIndex = 11 }, 2)
local list = new("ScrollingFrame", win, { Position = UDim2.fromOffset(16, 74), Size = UDim2.new(1, -32, 1, -116), BackgroundTransparency = 1, ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11 })
new("UIGridLayout", list, { CellSize = UDim2.fromOffset(110, 132), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
local empty = label(win, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -60, 0, 34), Text = "Your backpack is empty", TextColor3 = rgb(200, 190, 220), ZIndex = 12 })

local busy = false
local function hold(i, tier)
	if busy then return end
	busy = true
	task.spawn(function()
		pcall(BAG.InvokeServer, BAG, "hold", i, tier)
		busy = false
	end)
end

local function rebuild()
	local bag = decodeBag()
	local cap = player:GetAttribute("BagCapacity") or 0
	local locked = cap <= 0
	titleL.Text = locked and "BACKPACK (LOCKED)" or ("BACKPACK  " .. #bag .. "/" .. cap)
	btnCount.Text = locked and "" or (#bag .. "/" .. cap)
	lockCover.Visible = locked
	hint.Text = locked and "" or "Tap a crate to take it in your hand."
	for _, c in ipairs(list:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	empty.Text = locked and "Unlock the Crate Backpack in the UPGRADES menu!" or "Your backpack is empty"
	empty.Visible = locked or #bag == 0
	if not win.Visible or locked then return end
	for i, tier in ipairs(bag) do
		local info = CrateConfig.byTier(tier)
		local card = new("TextButton", list, { Text = "", AutoButtonColor = true, LayoutOrder = i, BackgroundColor3 = WHITE, ZIndex = 12 })
		corner(card, 12)
		grad(card, rgb(110, 90, 150), rgb(60, 45, 90))
		new("UIStroke", card, { Thickness = 2.5, Color = rgb(255, 205, 100), Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		cratePic(card, tier, { Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 86), ZIndex = 13 })
		label(card, { Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 20), Text = info and (info.name:gsub(" CRATE$", "")) or "?", ZIndex = 13 }, 2)
		label(card, { Position = UDim2.fromOffset(4, 112), Size = UDim2.new(1, -8, 0, 15), Text = "Tier " .. tier, TextColor3 = rgb(255, 225, 120), ZIndex = 13 }, 1.5)
		card.Activated:Connect(function() hold(i, tier) end)
	end
end

local function setOpen(on)
	if on == win.Visible then return end
	if on then
		win.Visible = true
		rebuild()
		winScale.Scale = 0.6
		TweenService:Create(winScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	else
		win.Visible = false
	end
end
openBtn.Activated:Connect(function()
	btnScale.Scale = 0.88
	TweenService:Create(btnScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	setOpen(not win.Visible)
end)
openBtn.MouseEnter:Connect(function() TweenService:Create(btnScale, TweenInfo.new(0.12), { Scale = 1.06 }):Play() end)
openBtn.MouseLeave:Connect(function() TweenService:Create(btnScale, TweenInfo.new(0.12), { Scale = 1 }):Play() end)
closeB.Activated:Connect(function() setOpen(false) end)

-- the backpack button stays hidden during the guide's first steps (like the other menus)
local function refresh()
	local step = player:GetAttribute("GuideStep")
	openBtn.Visible = step == nil or step >= Config.GUIDE_UI_STEP
	if not openBtn.Visible then setOpen(false) end
	rebuild()
end
for _, a in ipairs({ "CrateBag", "BagCapacity", "GuideStep" }) do player:GetAttributeChangedSignal(a):Connect(refresh) end
refresh()
