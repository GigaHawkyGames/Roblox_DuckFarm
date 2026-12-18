-- Duck Evolution - client (visual only)
--  * ducks idling on their lily pads
--  * eggs hopping into the chutes and sliding down to the collector box
--  * small decorative animations (bobbing decorative ducks)
-- No UI and no sounds yet: those systems will be added later.

local RunService = game:GetService("RunService")

local LocalPlayer = game:GetService("Players").LocalPlayer
-- the island of the local player (other players' islands show no numbers / prices / eggs)
local function myIsland()
	local idx = LocalPlayer:GetAttribute("Plot")
	return idx and workspace:FindFirstChild("PlayerIsland" .. idx) or nil
end
local function onMyIsland(inst)
	local isl = myIsland()
	return isl ~= nil and inst:IsDescendantOf(isl)
end
local duckStates = {}
local eggStates = {}
local spinners = {}
local bobbers = {}

------------------------------------------------------------
-- Ducks
------------------------------------------------------------
local function pickTarget(st)
	local r = math.sqrt(math.random()) * st.wander
	local a = math.random() * math.pi * 2
	st.target = st.home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	st.wantHeading = st.baseHeading -- ducks always keep facing the front of the island
	st.pause = 1 + math.random() * 3
end

local function trackDuck(m)
	if duckStates[m] or not m:IsA("Model") or not m:GetAttribute("IsDuck") then return end
	local home = m:GetAttribute("Home")
	local wander = m:GetAttribute("Wander")
	if typeof(home) ~= "Vector3" or type(wander) ~= "number" then return end
	local yaw = m:GetAttribute("Yaw")
	if type(yaw) ~= "number" then local _, y = m:GetPivot():ToOrientation(); yaw = y end -- (streamed models may arrive without their parts)
	local st = { home = home, wander = wander, pos = home, heading = yaw, baseHeading = yaw, phase = math.random() * 10 }
	pickTarget(st)
	duckStates[m] = st
end

------------------------------------------------------------
-- Eggs travelling along their route
------------------------------------------------------------
local function parseRoute(str)
	local pts = {}
	for chunk in string.gmatch(str or "", "[^;]+") do
		local x, y, z = chunk:match("([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
		table.insert(pts, Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
	end
	return pts
end

local function trackEgg(p)
	-- eggs are Models (EggModels) named "Egg" carrying their route in attributes
	-- (mystery crates dropped by a duck travel the same way: Models named "ChuteCrate")
	if not ((p:IsA("Model") or p:IsA("BasePart")) and (p.Name == "Egg" or p.Name == "ChuteCrate")) then return end
	local route, times, start = p:GetAttribute("Route"), p:GetAttribute("Times"), p:GetAttribute("Start")
	if type(route) ~= "string" or type(times) ~= "string" or type(start) ~= "number" then return end
	local ts, kinds = {}, {}
	for v in string.gmatch(times, "[^,]+") do table.insert(ts, tonumber(v)) end
	for v in string.gmatch(p:GetAttribute("Kinds") or "", "[^,]+") do table.insert(kinds, v) end
	eggStates[p] = { pts = parseRoute(route), times = ts, kinds = kinds, start = start, spin = math.random() * 6,
		crate = p.Name == "ChuteCrate", lift = p:GetAttribute("Lift") or 0, island = p:FindFirstAncestorWhichIsA("Model") and p:FindFirstAncestor("Runtime") and p:FindFirstAncestor("Runtime").Parent }
end

local function eggPosition(st, t)
	local pts, times = st.pts, st.times
	for k = 1, #times do
		if t <= times[k] or k == #times then
			local a = math.clamp(t / times[k], 0, 1)
			local kind = st.kinds[k] or "slide"
			local p = pts[k]:Lerp(pts[k + 1], a)
			if kind == "hop" then
				p += Vector3.new(0, math.sin(a * math.pi) * 1.2, 0) -- hop out of the duck into the chute
			elseif kind == "drop" then
				p = pts[k]:Lerp(pts[k + 1], a * a)              -- falling: accelerate
			end
			return p, kind
		end
		t -= times[k]
	end
	return pts[#pts], #times
end

------------------------------------------------------------
-- Decorative animations
------------------------------------------------------------
local function trackDeco(m)
	if not m:IsA("Model") then return end
	-- (12-11: only numeric speeds - the incubator crate uses Spin = true/false for its own turning, CrateMenu)
	if type(m:GetAttribute("Spin")) == "number" then
		spinners[m] = { base = m:GetPivot(), speed = m:GetAttribute("Spin"), t0 = math.random() * 10 }
	end
	if type(m:GetAttribute("DecoBob")) == "number" then
		bobbers[m] = { base = m:GetPivot(), speed = m:GetAttribute("DecoBob"), phase = math.random() * 10 }
	end
end

local function track(d)
	if d:IsA("Model") then
		trackDuck(d)
		trackDeco(d)
	end
	trackEgg(d)
end

------------------------------------------------------------
-- "+1 egg" popup when the player collects an egg from the box
------------------------------------------------------------
local TweenService = game:GetService("TweenService")
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
------------------------------------------------------------
-- Short on-screen message (red for problems, e.g. "No Ducks Ready to Fuse!"): one line of big
-- text near the top of the screen, no window; it fades out by itself after a few seconds.
------------------------------------------------------------
do
	local gui = Instance.new("ScreenGui")
	gui.Name = "Toasts"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	do -- (12-11) the same scale as the HUD on every screen (big PC monitors too)
		local sc = Instance.new("UIScale")
		sc.Parent = gui
		local SC = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DuckConfig"))
		local function fitT() sc.Scale = SC.hudScale(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) end
		fitT()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitT)
	end
	local current
	Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text, kind)
		if current then current:Destroy() end
		local t = Instance.new("TextLabel")
		t.Name = "Toast"
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.fromScale(0.5, 0.27) -- below the HUD's Home button / production line
		t.Size = UDim2.new(0.7, 0, 0, 46)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = tostring(text)
		t.TextColor3 = (kind == "bad") and Color3.fromRGB(255, 55, 55) or Color3.fromRGB(110, 255, 130)
		local st = Instance.new("UIStroke")
		st.Thickness = 2.5
		st.Color = (kind == "bad") and Color3.fromRGB(60, 0, 0) or Color3.fromRGB(0, 50, 10)
		st.Parent = t
		if kind == "deposit" then -- light yellow text with a faint yellow glow
			t.TextColor3 = Color3.fromRGB(255, 248, 175)
			-- shown right on top of the egg basket's "Eggs" title: it lives INSIDE the basket frame, so it
			-- follows the HUD's scale on every screen size (phone / tablet / PC)
			t.AnchorPoint = Vector2.new(0.5, 1)
			t.Position = UDim2.new(0.5, 0, 0, -34)
			local twoLines = string.find(t.Text, "\n", 1, true) ~= nil -- (2nd line: the multipliers used)
			t.Size = twoLines and UDim2.fromOffset(400, 60) or UDim2.fromOffset(340, 34)
			if twoLines then -- 2nd line in gold
				local a, b = string.match(t.Text, "^(.-)\n(.*)$")
				t.RichText = true
				t.Text = a .. "\n<font color=\"#FFC83C\">" .. b .. "</font>"
			end
			t.ZIndex = 8
			st.Color = Color3.fromRGB(120, 85, 0)
			local glow = Instance.new("ImageLabel")
			glow.Name = "Glow"
			glow.BackgroundTransparency = 1
			glow.Image = "rbxassetid://4509687978"
			glow.ImageColor3 = Color3.fromRGB(255, 240, 140)
			glow.ImageTransparency = 0.6
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.Position = UDim2.fromScale(0.5, 0.5)
			glow.Size = UDim2.new(0.8, 0, 2.2, 0)
			glow.ZIndex = 0
			glow.Parent = t
			TweenService:Create(glow, TweenInfo.new(2.6), { ImageTransparency = 1 }):Play()
		end
		local lim = Instance.new("UITextSizeConstraint"); lim.MaxTextSize = 38; lim.Parent = t
		local mainUI = gui.Parent:FindFirstChild("MainUI")
		local basket = kind == "deposit" and mainUI and mainUI:FindFirstChild("EggBasket")
		if kind == "deposit" and not basket then t.Position = UDim2.new(0.5, 0, 1, -230) end -- (HUD not built yet)
		t.Parent = basket or gui
		current = t
		task.delay(2.6, function()
			if not t.Parent then return end
			local info = TweenInfo.new(0.6)
			TweenService:Create(t, info, { TextTransparency = 1 }):Play()
			TweenService:Create(st, info, { Transparency = 1 }):Play()
			game:GetService("Debris"):AddItem(t, 0.7)
		end)
	end)
end

------------------------------------------------------------
-- Instant egg pick-up: every 0.05 s the eggs of the player's OWN box that touch the character
-- are hidden right away and requested from the server (which validates and collects them).
------------------------------------------------------------
do
	local player = game:GetService("Players").LocalPlayer
	local collect = Remotes:WaitForChild("CollectEgg")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local asked = {} -- [egg] = time it was requested
	local function setHidden(egg, hidden)
		for _, p in ipairs(egg:GetDescendants()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = hidden and 1 or 0 end
		end
	end
	-- (12-13) SMOOTH PICK-UP: the eggs of your own box don't push your character around (only here, on this client:
	-- the server still simulates them), and a collected egg flies into you and shrinks instead of just vanishing
	local RS2 = game:GetService("RunService")
	local watched = {}
	local function noBump(egg)
		for _, p in ipairs(egg:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
	end
	local function watch(f)
		if not f or watched[f] then return end
		watched[f] = true
		for _, e in ipairs(f:GetChildren()) do noBump(e) end
		f.ChildAdded:Connect(function(e) task.defer(noBump, e) end)
	end
	local function flyIn(egg, root)
		local ok, clone = pcall(function() return egg:Clone() end)
		if not ok or not clone then return end
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.LocalTransparencyModifier = 0
			elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("BaseScript") then
				d:Destroy()
			end
		end
		local start = clone:GetPivot()
		local s0 = clone:IsA("Model") and clone:GetScale() or 1
		clone.Parent = workspace
		local t0, DUR = os.clock(), 0.3
		local conn
		conn = RS2.RenderStepped:Connect(function()
			local a = math.clamp((os.clock() - t0) / DUR, 0, 1)
			local e = a * a * (3 - 2 * a)
			local target = (root.Parent and root.Position or start.Position) + Vector3.new(0, 0.8, 0)
			local p = start.Position:Lerp(target, e) + Vector3.new(0, math.sin(a * math.pi) * 1.6, 0)
			pcall(function()
				clone:PivotTo(CFrame.new(p) * start.Rotation * CFrame.Angles(0, a * 4, 0))
				if clone:IsA("Model") then clone:ScaleTo(s0 * math.max(0.08, 1 - 0.9 * e)) end
			end)
			if a >= 1 then conn:Disconnect(); clone:Destroy() end
		end)
	end
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.05 then return end
		acc = 0
		local plot = player:GetAttribute("Plot")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local island = plot and workspace:FindFirstChild("PlayerIsland" .. plot)
		local folder = island and island:FindFirstChild("Runtime") and island.Runtime:FindFirstChild("BoxEggs")
		local skyFolder = island and island:FindFirstChild("Runtime") and island.Runtime:FindFirstChild("SkyBoxEggs") -- (12-12 g: the Sky Pond's box)
		if not root or not folder then return end
		watch(folder); watch(skyFolder)
		local now = os.clock()
		for egg, t in pairs(asked) do
			if not egg.Parent then asked[egg] = nil
			elseif now - t > 1.5 then asked[egg] = nil; setHidden(egg, false) end -- refused: show it again
		end
		params.FilterDescendantsInstances = skyFolder and { folder, skyFolder } or { folder }
		for _, part in ipairs(workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(4.5, 7, 4.5), params)) do
			local egg = part.Parent
			while egg and egg.Parent ~= folder and egg.Parent ~= skyFolder do egg = egg.Parent end
			if egg and not asked[egg] then
				asked[egg] = now
				flyIn(egg, root)
				setHidden(egg, true)
				collect:FireServer(egg)
			end
		end
	end)
end

------------------------------------------------------------
-- EGG PROCESSOR: status screen (queue, progress bar, time left, coins ready) and the egg riding
-- the conveyor belt into the processing house. Everything is drawn locally from the machine's
-- attributes (Queue, Capacity, Ready, Start, Seconds, Level), which the server keeps up to date.
------------------------------------------------------------
do
	local RS = game:GetService("ReplicatedStorage")
	local PConfig = require(RS:WaitForChild("Shared"):WaitForChild("DuckConfig"))
	local PEggs = require(RS.Shared:WaitForChild("EggModels"))
	local procs = {}
	-- money with 2 decimals (12.47 / 1.25K / 3.40M ...) so the board visibly counts up
	local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "De" }
	local function money(n)
		local i = 1
		while n >= 1000 and i < #SUFFIX do n /= 1000; i += 1 end
		return string.format("%.2f", n) .. SUFFIX[i]
	end
	local function hideAll(model, hidden)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = hidden and 1 or 0 end
		end
	end
	local function setup(m)
		local st = { slats = {}, offset = 0 }
		local S = m:GetAttribute("Scale") or 1
		local a, b, top = m:GetAttribute("BeltStart"), m:GetAttribute("BeltEnd"), m:GetAttribute("BeltTop")
		if not (a and b and top) then return end
		st.S, st.a, st.b, st.top = S, a, b, top
		st.dir = ((b - a) * Vector3.new(1, 0, 1)).Unit
		st.len = (m:GetAttribute("BeltLength") or 4.8) * S
		local beltWidth = (m:GetAttribute("BeltWidth") or 2.0) * S
		-- moving slats on the belt (client only), one every ~0.8 studs of belt
		for k = 1, math.max(6, math.floor(st.len / 0.8)) do
			local p = Instance.new("Part")
			p.Name = "BeltSlat"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Size = Vector3.new(0.25 * S, 0.04, beltWidth)
			p.Color = Color3.fromRGB(80, 85, 95)
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = m
			st.slats[k] = p
		end
		procs[m] = st
	end
	for i = 1, 6 do
		task.spawn(function()
			local isl = workspace:WaitForChild("PlayerIsland" .. i, 60)
			local m = isl and isl:WaitForChild("Processor", 60)
			if m then setup(m) end
		end)
	end
	RunService.RenderStepped:Connect(function(dt)
		local now = workspace:GetServerTimeNow()
		for m, st in pairs(procs) do
			if not m.Parent then procs[m] = nil; continue end
			-- snapshot from the server (SyncTime); since then the tower has moved Rate coins per second into the
			-- cash machine, until the tower is empty or the cash machine is full
			local q = m:GetAttribute("Queue") or 0
			local lvl = m:GetAttribute("Level") or 0
			local rate = m:GetAttribute("Rate") or 0
			local tower = m:GetAttribute("TowerCoins") or 0
			local ready = m:GetAttribute("Ready") or 0
			local capC = m:GetAttribute("CashCap") or 0
			local sync = m:GetAttribute("SyncTime") or now
			local moved = 0
			if q > 0 then moved = math.max(0, math.min(rate * math.max(0, now - sync), tower, capC - ready)) end
			local towerLive, readyLive = math.max(0, tower - moved), ready + moved
			local full = q > 0 and readyLive >= capC - 1e-6
			local eLeft, eTot = m:GetAttribute("EntryLeft") or 0, m:GetAttribute("EntryTotal") or 0
			local p = (q > 0 and eTot > 0) and math.clamp(1 - (eLeft - moved) / eTot, 0, 1) or 0
			-- TOWER BOARD: exactly the coins deposited (Egg Multiplier and x2 EGGS included, nothing else), going
			-- down as they move to the cash machine, and the speed (only the SPEED UP upgrade changes it)
			local mine = onMyIsland(m)
			local board = m:FindFirstChild("Board")
			local sg = board and board:FindFirstChild("Status")
			if sg and sg.Enabled ~= mine then sg.Enabled = mine end
			if sg then
				local boost = m:GetAttribute("Boost") or 1
				sg.Title.Text = full and "Cash machine full!" or ((q > 0) and string.format("Processing %d %s...", q, q == 1 and "egg" or "eggs") or "No eggs...")
				sg.Sub.Text = (boost > 1) and string.format("(x%s Eggs Boost)", tostring(boost)) or "(No Boost)"
				sg.Amount.Text = money(towerLive)
				-- (12-12 h) 3 decimals under 10, so every Processor Boost level shows (0.255 -> 0.260)
				sg.Rate.Text = (rate < 10 and string.format("%.3f", rate) or money(rate)) .. " per second"
			end
			-- CASH MACHINE screen: coins inside / Cash Storage limit, and the coin multiplier COLLECT applies
			local cs = m:FindFirstChild("CashScreen")
			local cb = cs and cs:FindFirstChild("CashBoard")
			if cb and cb.Enabled ~= mine then cb.Enabled = mine end -- (others only see the coins in the glass box)
			local bgf = cb and cb:FindFirstChildOfClass("Frame")
			if bgf then
				bgf.Amount.Text = "$" .. money(readyLive) .. ((capC > 0) and (" / " .. money(capC)) or "")
				bgf.Amount.TextColor3 = full and Color3.fromRGB(255, 120, 100) or Color3.fromRGB(120, 255, 140)
				local mult = m:GetAttribute("Mult") or 1
				bgf.Mult.Text = "x" .. (mult == math.floor(mult) and tostring(mult) or string.format("%.1f", mult)) .. " Coins"
			end
			-- GLASS BOX: empty with no cash, 4 even levels of coins from the bottom up, full to the top at the limit
			local cm = m:FindFirstChild("CashMachine")
			local states = cm and cm:FindFirstChild("CoinStates")
			if states then
				local frac = capC > 0 and readyLive / capC or 0
				local want = 0
				if readyLive >= 1 then want = (frac >= 1 - 1e-6) and 5 or math.clamp(math.ceil(frac * 4), 1, 4) end
				if want ~= st.coinState then
					st.coinState = want
					for _, sm in ipairs(states:GetChildren()) do
						local on = sm.Name == ("State" .. want)
						for _, d in ipairs(sm:GetDescendants()) do
							if d:IsA("BasePart") then d.Transparency = on and 0 or 1
							elseif d:IsA("SurfaceGui") then d.Enabled = on end
						end
					end
				end
			end
			-- the egg being turned into cash: drops from the hopper onto the belt and rides into the cash machine
			local key = (mine and q > 0 and PConfig.Levels[lvl]) and (tostring(m:GetAttribute("EntryId") or 0) .. ":" .. lvl) or nil
			if key ~= st.key then
				if st.egg then st.egg:Destroy(); st.egg = nil end
				st.key = key
				st.hidden = nil
				if key then
					st.egg = PEggs.build(PConfig.Levels[lvl].egg, CFrame.new(st.a), PConfig.EGG_SCALE)
					for _, d in ipairs(st.egg:GetDescendants()) do
						if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
					end
					st.egg.Parent = m
				end
			end
			if st.egg then
				local hop = m:GetAttribute("HopperTop")
				local pos
				if p < 0.15 then
					local t = p / 0.15
					pos = hop:Lerp(st.a, t * t)
				else
					pos = st.a:Lerp(st.b, math.min((p - 0.15) / 0.8, 1))
				end
				st.egg:PivotTo(CFrame.lookAt(pos, pos + st.dir) * CFrame.Angles(0, 0, math.sin(now * 12) * 0.05))
				local hidden = p >= 0.95
				if hidden ~= st.hidden then st.hidden = hidden; hideAll(st.egg, hidden) end
			end
			-- belt slats move while coins are being moved
			if q > 0 and not full then st.offset = (st.offset + dt * st.len / 3.2) % st.len end
			local n = #st.slats
			for k, slat in ipairs(st.slats) do
				local d = (st.offset + (k - 1) * st.len / n) % st.len - st.len / 2
				local c = st.top + st.dir * d + Vector3.new(0, 0.02, 0)
				slat.CFrame = CFrame.lookAt(c, c + st.dir) * CFrame.Angles(0, math.rad(90), 0)
			end
		end
	end)
end

------------------------------------------------------------
-- FLOOR BUTTONS (tag "FloorButton"): checked every frame, so they react instantly. When the local
-- character steps on / off a button the server is told right away (Remotes.PadPress); the pressed
-- look (button down + green) is drawn here for every player standing on a button.
------------------------------------------------------------
do
	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local padRemote = Remotes:WaitForChild("PadPress")
	local ACTIVE = Color3.fromRGB(90, 255, 120)
	local OTHER_GREY = Color3.fromRGB(128, 128, 136)
	local pads = {}
	local function add(pad)
		if pad:IsA("BasePart") then
			pads[pad] = { up = pad.CFrame, color = pad.Color, mat = pad.Material, down = false, mine = false }
		end
	end
	for _, p in ipairs(CollectionService:GetTagged("FloorButton")) do add(p) end
	CollectionService:GetInstanceAddedSignal("FloorButton"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("FloorButton"):Connect(function(p) pads[p] = nil end)
	-- The server sets the colour of the front buttons (BUY / AUTO COLLECT / TRANSFORM) in the pad
	-- attribute BaseColor (red = can't buy, gold = not enough coins, grey = disabled ...). Blocked = the
	-- press can't succeed (no green flash); Disabled = not interactive (the button doesn't go down).
	local function baseColor(pad, st)
		local c = pad:GetAttribute("BaseColor")
		return typeof(c) == "Color3" and c or st.color
	end
	local function onPad(st, pad, pos)
		local rel = st.up:PointToObjectSpace(pos)
		return math.abs(rel.X) < pad.Size.X / 2 + 0.8 and math.abs(rel.Z) < pad.Size.Z / 2 + 0.8 and rel.Y > -1 and rel.Y < 5
	end
	RunService.Heartbeat:Connect(function()
		local char = Players.LocalPlayer.Character
		local me = char and char:FindFirstChild("HumanoidRootPart")
		local alive = me and char:FindFirstChildOfClass("Humanoid") and char:FindFirstChildOfClass("Humanoid").Health > 0
		for pad, st in pairs(pads) do
			if not pad.Parent then pads[pad] = nil; continue end
			local mine = (alive and onPad(st, pad, me.Position)) and true or false
			if mine ~= st.mine then
				st.mine = mine
				st.sent = os.clock()
				st.since = os.clock() -- (repeating buttons: rhythm of the up / down movement)
				padRemote:FireServer(pad, mine)
			elseif mine and os.clock() - (st.sent or 0) > 0.5 then
				-- still on it: repeat (the server acts only once per step-on; this covers a press it rejected
				-- because it still saw the character away, e.g. right after a teleport)
				st.sent = os.clock()
				padRemote:FireServer(pad, true)
			end
			local any = mine
			if not any then
				for _, pl in ipairs(Players:GetPlayers()) do
					local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if r and onPad(st, pad, r.Position) then any = true; break end
				end
			end
			local static = pad:GetAttribute("Static")
			local sunk = pad:GetAttribute("Sunk") -- stays pushed down (e.g. MERGE while nothing can be merged)
			if pad:GetAttribute("Disabled") or static then any = false end
			local down = any or sunk == true
			-- repeating buttons (BUY): while the local player keeps standing on one and it can still buy,
			-- it goes up and down in the server's rhythm (first press, a pause, then every RepeatEvery s)
			local every, first = pad:GetAttribute("RepeatEvery"), pad:GetAttribute("RepeatFirst")
			if mine and every and first and not pad:GetAttribute("Blocked") and not pad:GetAttribute("Disabled") then
				local t = os.clock() - (st.since or os.clock())
				if t < first then
					down = t < first * 0.45
				else
					down = ((t - first) % every) < every * 0.5
				end
			end
			if down ~= st.down or any ~= st.lit then
				st.down, st.lit = down, any
				pad.CFrame = down and (st.up - Vector3.new(0, pad.Size.Y * 0.75, 0)) or st.up
				pad.Material = any and Enum.Material.Neon or st.mat
			end
			local base = baseColor(pad, st)
			local want = static and st.color or ((any and not pad:GetAttribute("Blocked")) and ACTIVE or base)
			local mineB = onMyIsland(pad)
			if not mineB then want = OTHER_GREY end -- another player's button: grey, no text
			if st.mineB ~= mineB then
				st.mineB = mineB
				for _, g in ipairs(pad:GetChildren()) do
					if (g:IsA("BillboardGui") or g:IsA("SurfaceGui")) and g.Name ~= "DepositAura" then g.Enabled = mineB end
				end
			end
			if pad.Color ~= want then pad.Color = want end
		end
	end)
end

-- DEPOSIT EGGS aura: the player's OWN mat glows (fading in and out, a few sparkles) while they carry eggs,
-- to show where to go. Built by SceneBuilder.depositAura (Pad.DepositAura + Pad.DepositSparkles, off by default).
do
	local lp = game:GetService("Players").LocalPlayer
	local lastPad
	local EDGE_DIM, EDGE_BRIGHT = Color3.fromRGB(255, 215, 70), Color3.fromRGB(255, 252, 200)
	RunService.Heartbeat:Connect(function()
		local idx = lp:GetAttribute("Plot")
		local isl = idx and workspace:FindFirstChild("PlayerIsland" .. idx)
		local sb = isl and isl:FindFirstChild("ShopButtons")
		local db = sb and sb:FindFirstChild("DepositButton")
		local pad = db and db:FindFirstChild("Pad")
		if lastPad and lastPad ~= pad then
			local a, s = lastPad:FindFirstChild("DepositAura"), lastPad:FindFirstChild("DepositSparkles")
			if a then a.Enabled = false end
			if s then s.Enabled = false end
		 end
		lastPad = pad
		if not pad then return end
		local aura, sparks = pad:FindFirstChild("DepositAura"), pad:FindFirstChild("DepositSparkles")
		local on = (lp:GetAttribute("CarriedEggs") or 0) > 0
		if aura and aura.Enabled then aura.Enabled = false end -- (the glow is on the outer edge now)
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3.2)
		for _, e in ipairs(db:GetChildren()) do
			if e:IsA("BasePart") and e.Name == "Edge" then
				if not e:GetAttribute("BaseColor0") then e:SetAttribute("BaseColor0", e.Color) end
				if on then
					e.Material = Enum.Material.Neon
					e.Color = EDGE_DIM:Lerp(EDGE_BRIGHT, pulse)
				elseif e.Material == Enum.Material.Neon then
					e.Material = Enum.Material.Plastic
					e.Color = e:GetAttribute("BaseColor0")
				end
			end
		end
		if sparks and sparks.Enabled ~= on then sparks.Enabled = on end
	end)
end

-- (the "+value" popup of a collected egg rises from the egg basket: MainUI)
local OLD_WORLD_POPUP = false
Remotes:WaitForChild("EggCollected").OnClientEvent:Connect(function(eggName, total, pos)
	if not OLD_WORLD_POPUP then return end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 46)
	bb.AlwaysOnTop = true
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 235, 120)
	t.Text = "+1 " .. tostring(eggName) .. "  (x" .. tostring(total) .. ")"
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(70, 45, 10); st.Parent = t
	t.Parent = bb
	bb.Parent = holder
	holder.Parent = workspace
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, info, { CFrame = holder.CFrame + Vector3.new(0, 2.5, 0) }):Play()
	TweenService:Create(t, info, { TextTransparency = 1 }):Play()
	TweenService:Create(st, info, { Transparency = 1 }):Play()
	game:GetService("Debris"):AddItem(holder, 1.2)
end)

for _, d in ipairs(workspace:GetDescendants()) do track(d) end
workspace.DescendantAdded:Connect(function(d)
	task.defer(track, d)
end)

local HOP_TIME, HOP_HEIGHT = 0.38, 0.9 -- duck hop when it lays an egg
local FAR_EGG_DIST, FAR_EGG_EVERY = 160, 6 -- eggs further than this from the camera are moved every 6th frame
local frameNo = 0

local function lerpAngle(a, b, t)
	local diff = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + diff * t
end

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local serverNow = workspace:GetServerTimeNow()

	for m, st in pairs(duckStates) do
		if not m.Parent then
			duckStates[m] = nil
		else
			st.pause -= dt
			if st.pause <= 0 then pickTarget(st) end
			st.pos = st.pos:Lerp(st.target, math.min(1, dt * 0.8))
			st.heading = lerpAngle(st.heading, st.wantHeading, math.min(1, dt * 2))
			local bob = (math.sin(t * 3 + st.phase) + 1) * 0.04 -- only upwards: never sinks into the pad
			local tilt = math.sin(t * 2 + st.phase) * 0.05
			-- LAY HOP: a quick little jump (with a small forward nod) when the duck lays an egg (attribute Laid)
			local laid = m:GetAttribute("Laid")
			local nod = 0
			if laid then
				local a = (serverNow - laid) / HOP_TIME
				if a >= 0 and a < 1 then
					bob += math.sin(a * math.pi) * HOP_HEIGHT
					nod = math.sin(a * math.pi * 2) * 0.12
				end
			end
			m:PivotTo(CFrame.new(st.pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, st.heading, 0) * CFrame.Angles(nod, 0, tilt))
		end
	end

	-- (products are 10-30 blocks each: eggs far from the camera, e.g. on other islands, move only every few frames)
	frameNo += 1
	local camPos = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
	for p, st in pairs(eggStates) do
		if not p.Parent then
			eggStates[p] = nil
		elseif st.island and st.island ~= myIsland() then
			-- another player's island: its eggs are not shown (hidden by the island view below)
		elseif st.lastPos and (st.lastPos - camPos).Magnitude > FAR_EGG_DIST and (frameNo + (st.slot or 0)) % FAR_EGG_EVERY ~= 0 then
			-- far away: skip this frame
		else
			st.slot = st.slot or math.random(0, FAR_EGG_EVERY - 1)
			local pos, kind = eggPosition(st, serverNow - st.start)
			st.lastPos = pos
			if st.crate then
				-- a crate slides flat on its bottom, turned towards where it is going
				local flat = (pos - (st.last or pos)) * Vector3.new(1, 0, 1)
				if flat.Magnitude > 0.01 then st.yaw = math.atan2(-flat.X, -flat.Z) end
				st.last = pos
				p:PivotTo(CFrame.new(pos - Vector3.new(0, st.lift, 0)) * CFrame.Angles(0, st.yaw or 0, 0))
			else
				-- eggs slide upright with a little wobble (a full roll would make the big eggs dip into the chute floor)
				st.spin += dt * ((kind == "slide") and 7 or 3)
				p:PivotTo(CFrame.new(pos - Vector3.new(0, st.lift, 0)) * CFrame.Angles(math.sin(st.spin) * 0.18, st.spin * 0.15, math.sin(st.spin * 0.7) * 0.1))
			end
		end
	end

	for m, s in pairs(spinners) do
		if not m.Parent then
			spinners[m] = nil
		else
			local yaw = math.sin((t + s.t0) * 0.35) * 1.8 * s.speed / 0.5 -- swings like a weathervane in the wind
			m:PivotTo(s.base * CFrame.Angles(0, yaw, 0))
		end
	end

	for m, b in pairs(bobbers) do
		if not m.Parent then
			bobbers[m] = nil
		else
			local up = (math.sin(t * 4 * b.speed + b.phase) + 1) * 0.05
			local wiggle = math.sin(t * 2 * b.speed + b.phase) * 0.08
			m:PivotTo(b.base * CFrame.new(0, up, 0) * CFrame.Angles(0, wiggle, 0))
		end
	end
end)

------------------------------------------------------------
-- OTHER PLAYERS' ISLANDS: only their ducks, the coins in their cash machine (empty / half / full, no number) and
-- the crate in their incubator are shown. Their eggs (chutes + box), box crates, timers and screens are hidden here.
------------------------------------------------------------
do
	local function hideThing(d, hide)
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hide and 1 or 0
			-- (12-13) the hidden things of other islands (eggs, crates ...) can't be bumped into either (this client only)
			if hide then
				if d:GetAttribute("OrigCollide") == nil then d:SetAttribute("OrigCollide", d.CanCollide) end
				d.CanCollide = false
			elseif d:GetAttribute("OrigCollide") ~= nil then
				d.CanCollide = d:GetAttribute("OrigCollide")
				d:SetAttribute("OrigCollide", nil)
			end
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then d.Enabled = not hide
		elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then d.Enabled = not hide end
	end
	local function runtimeOf(i) local isl = workspace:FindFirstChild("PlayerIsland" .. i); return isl and isl:FindFirstChild("Runtime") end
	local conns = {}
	local function apply()
		local me = myIsland()
		for i = 1, 6 do
			local rt = runtimeOf(i)
			if rt then
				local hide = rt.Parent ~= me
				for _, f in ipairs(rt:GetChildren()) do
					if f.Name ~= "Ducks" then
						for _, d in ipairs(f:GetDescendants()) do hideThing(d, hide) end
					end
				end
				if conns[i] then conns[i]:Disconnect() end
				conns[i] = rt.DescendantAdded:Connect(function(d)
					if rt.Parent ~= myIsland() and not d:FindFirstAncestor("Ducks") then task.defer(hideThing, d, true) end
				end)
			end
			-- incubator countdown sign
			local isl = workspace:FindFirstChild("PlayerIsland" .. i)
			local anchor = isl and isl:FindFirstChild("Machines") and isl.Machines:FindFirstChild("Incubator") and isl.Machines.Incubator:FindFirstChild("StatusAnchor")
			local st = anchor and anchor:FindFirstChild("Status")
			if st then st.Enabled = isl == me end
		end
	end
	LocalPlayer:GetAttributeChangedSignal("Plot"):Connect(apply)
	task.spawn(function()
		while true do apply(); task.wait(5) end -- (streamed-in islands, new eggs folders)
	end)
end

------------------------------------------------------------
------------------------------------------------------------
-- EYES THAT FOLLOW YOU: the big duck on the central fountain and the duck statue of every island don't turn,
-- only their pupils move inside the eye whites towards the local player (each player sees them looking at them)
------------------------------------------------------------
do
	local eyes = {} -- { pupil, model, base (pupil CFrame in model space), maxY, maxZ, center (in model space) }
	local tracked = {} -- [pupil] = true
	local function addDuck(m)
		if not m or not m:IsA("Model") then return end
		local pv = m:GetPivot()
		local whites = {}
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") and p.Name == "EyeWhite" then table.insert(whites, p) end end
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.Name == "Eye" and not tracked[p] then
				local best, bd
				for _, w in ipairs(whites) do
					local d = (w.Position - p.Position).Magnitude
					if not bd or d < bd then best, bd = w, d end
				end
				if best then
					tracked[p] = true
					local rel = pv:ToObjectSpace(p.CFrame)
					-- which way the duck looks (beak side), so the pupils can go further BACK when you are behind it
					local beak = m:FindFirstChild("BeakTop", true)
					local fwd = beak and (pv:PointToObjectSpace(beak.Position).Z >= 0 and 1 or -1) or 1
					table.insert(eyes, { pupil = p, model = m, base = rel, center = pv:PointToObjectSpace(best.Position),
						maxY = math.max(0, (best.Size.Y - p.Size.Y) / 2), maxZ = math.max(0, (best.Size.Z - p.Size.Z) / 2), y = 0, z = 0,
						fwd = fwd, backZ = math.max(0, (best.Size.Z - p.Size.Z) / 2) + p.Size.Z * 0.35 })
				end
			end
		end
	end
	-- (streaming: the ducks' parts can arrive later, so this looks again every few seconds)
	task.spawn(function()
		while true do
			local central = workspace:FindFirstChild("CentralIsland")
			local f = central and central:FindFirstChild("Fountain")
			addDuck(f and f:FindFirstChild("Duck"))
			for i = 1, 6 do
				local isl = workspace:FindFirstChild("PlayerIsland" .. i)
				local d = isl and isl:FindFirstChild("Decor")
				addDuck(d and d:FindFirstChild("DuckStatue"))
			end
			task.wait(3)
		end
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc < 1 / 30 then return end
		local step = acc
		acc = 0
		local char = LocalPlayer.Character
		local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
		local target = head and head.Position or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position)
		if not target then return end
		for k = #eyes, 1, -1 do
			local e = eyes[k]
			if not e.pupil.Parent then
				table.remove(eyes, k)
			else
				local pv = e.model:GetPivot()
				local v = pv:PointToObjectSpace(target) - e.center
				if v.Magnitude > 0.1 and v.Magnitude < 160 then
					local u = v.Unit
					local wy = math.clamp(u.Y * 1.6, -1, 1) * e.maxY
					local k = math.clamp(u.Z * 1.8, -1, 1)
					local behind = (k * e.fwd) < 0
					local wz = k * (behind and e.backZ or e.maxZ) -- (behind the duck: the pupils go further back)
					local a = math.min(1, step * 10)
					e.y += (wy - e.y) * a
					e.z += (wz - e.z) * a
					e.pupil.CFrame = pv * (CFrame.new(0, e.y, e.z) * e.base)
				end
			end
		end
	end)
end
