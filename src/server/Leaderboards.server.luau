-- Duck Evolution - LEADERBOARDS (central island) + BENCHES
-- 12-12: back to LIFETIME boards (they never reset, they only update every 10 min); the game creator is left out.
-- (old note) 12-10: WEEKLY boards. Each board counts only what was done THIS week (Monday 00:00 UTC -> next Monday; the stats
-- WeekTime / WeekEggs / WeekRobux / WeekNetworth are set by GameServer) and is saved in its own OrderedDataStore per
-- week ("LB_Eggs_W2918" ...), so every Monday the boards start empty again. The shared snapshot is rebuilt every
-- 10 minutes (one per week too). Each header shows "WEEKLY - resets in 3d 4h". (The text below is the old design.)
-- Every player's lifetime stats (player attributes Stat*, set by GameServer from the saved data) are written to
-- one OrderedDataStore per board (every few minutes and when the player leaves). The boards show the TOP 10 (#1 on
-- top) of a SNAPSHOT that is rebuilt only once every 24 hours and shared by every server (DataStore "LB_Snapshot"),
-- so all servers show the same tables and they update every 24 h. In Studio without DataStore access the boards
-- show the players in this server instead.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.DuckConfig)

local REFRESH = 10 * 60           -- the tables are rebuilt every 10 min (12-10: was once a day)
local WRITE_EVERY = 240           -- a player's scores are sent at most every 4 min (and when they leave)
local BOARDS = {
	{ model = "TopContributors", title = "TOP CONTRIBUTORS", stat = "StatRobux", store = "LB_Robux", fmt = function(v) return "\u{E002} " .. Config.format(v) end },
	{ model = "MostEggsCollected", title = "MOST EGGS COLLECTED", stat = "StatEggs", store = "LB_Eggs", fmt = function(v) return Config.format(v) end },
	{ model = "LongestLoginStreak", title = "LONGEST LOGIN STREAK", stat = "StatStreak", store = "LB_Streak", fmt = function(v) return v .. (v == 1 and " day" or " days") end }, -- (best streak of the players who played this week)
	{ model = "TimePlayed", title = "TIME PLAYED", stat = "StatTime", store = "LB_Time", fmt = function(v)
		local h = math.floor(v / 3600)
		return h >= 1 and (Config.format(h) .. "h " .. math.floor(v % 3600 / 60) .. "m") or (math.floor(v / 60) .. "m")
	end },
	{ model = "BestNetworth", title = "BEST NETWORTH", stat = "StatNetworth", store = "LB_NetworthLog", logScore = true, fmt = function(v) return "$" .. Config.format(v) end }, -- (log-encoded: see Config.encodeScore; the old LB_Networth could not hold > 9.2e18)
}

local online = true
local stores, snapStore = {}, nil
do
	local ok = pcall(function() snapStore = DataStoreService:GetDataStore("LB_Snapshot") end)
	if not ok then online = false end
end
-- this week's OrderedDataStore of a board (a new one every Monday = the board starts empty)
local function storeOf(b)
	-- (12-12: lifetime boards, they only update) (12-12 e) SAVE_VERSION 2 = new stores "LB_Eggs_S2" ...: everyone starts
	-- from zero once with the new economy (the old stores stay untouched)
	local v = Config.SAVE_VERSION or 1
	local name = b.store .. (v > 1 and ("_S" .. v) or "")
	if not stores[name] then
		local ok, s = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
		if not ok then return nil end
		stores[name] = s
	end
	return stores[name]
end
local function snapKey() local v = Config.SAVE_VERSION or 1; return v > 1 and ("top10_S" .. v) or "top10" end
-- "resets in 3d 4h" (or 5h 12m / 9m) until next Monday 00:00 UTC
local function resetText()
	local left = math.max(0, Config.weekEnds() - os.time())
	local dd, hh, mm = math.floor(left / 86400), math.floor(left % 86400 / 3600), math.floor(left % 3600 / 60)
	if dd > 0 then return "WEEKLY - resets in " .. dd .. "d " .. hh .. "h" end
	if hh > 0 then return "WEEKLY - resets in " .. hh .. "h " .. mm .. "m" end
	return "WEEKLY - resets in " .. math.max(1, mm) .. "m"
end

------------------------------------------------------------
-- drawing a board: the header title + 10 rows (#rank, name, value); medal colours for the top 3
------------------------------------------------------------
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local RANK_COL = { Color3.fromRGB(255, 205, 40), Color3.fromRGB(215, 220, 235), Color3.fromRGB(225, 140, 70) }
local function rowGui(row)
	local g = row:FindFirstChild("RowGui")
	if g and g:FindFirstChild("Avatar") then return g end
	if g then g:Destroy() end -- (an old row layout without the avatar)
	g = Instance.new("SurfaceGui")
	g.Name = "RowGui"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 50
	g.LightInfluence = 0
	local function lbl(name, x, w, align)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(x, 0.08)
		t.Size = UDim2.fromScale(w, 0.84)
		t.FontFace = FONT
		t.TextScaled = true
		t.TextXAlignment = align
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = ""
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.fromRGB(30, 22, 15)
		st.Parent = t
		t.Parent = g
		return t
	end
	lbl("RankL", 0.01, 0.1, Enum.TextXAlignment.Center)
	lbl("NameL", 0.195, 0.45, Enum.TextXAlignment.Left)
	-- (12-11) the player's avatar head next to the name (the 3 medal squares that covered the names are gone)
	local av = Instance.new("ImageLabel")
	av.Name = "Avatar"
	av.BackgroundColor3 = Color3.fromRGB(30, 22, 15)
	av.BackgroundTransparency = 0.4
	av.AnchorPoint = Vector2.new(0, 0.5)
	av.Position = UDim2.fromScale(0.12, 0.5)
	av.Size = UDim2.fromScale(1, 0.9)
	av.SizeConstraint = Enum.SizeConstraint.RelativeYY
	av.Image = ""
	av.Visible = false
	local ac = Instance.new("UICorner"); ac.CornerRadius = UDim.new(0.5, 0); ac.Parent = av
	av.Parent = g
	lbl("ValueL", 0.64, 0.35, Enum.TextXAlignment.Right)
	g.Parent = row
	return g
end
local function draw(b, list, note)
	local m = workspace.CentralIsland.Leaderboards:FindFirstChild(b.model)
	if not m then return end
	local header = m:FindFirstChild("Header")
	local tl = header and header:FindFirstChild("Title") and header.Title:FindFirstChildOfClass("TextLabel")
	if tl then
		tl.Text = b.title
		local sub = tl.Parent:FindFirstChild("WeeklyLabel"); if sub then sub:Destroy() end
	end
	local rows = m:FindFirstChild("Rows")
	if not rows then return end
	for k = 1, 10 do
		local row = rows:FindFirstChild("Row" .. k)
		if row then
			local g = rowGui(row)
			local e = list[k]
			g.RankL.Text = "#" .. k
			g.RankL.TextColor3 = RANK_COL[k] or Color3.new(1, 1, 1)
			g.NameL.Text = e and e.name or (k == 1 and (note or "-") or "-")
			g.NameL.TextColor3 = RANK_COL[k] and RANK_COL[k]:Lerp(Color3.new(1, 1, 1), 0.5) or Color3.new(1, 1, 1)
			g.ValueL.Text = e and b.fmt(e.value) or ""
			local av = g:FindFirstChild("Avatar")
			if av then
				av.Visible = e ~= nil and e.id ~= nil
				av.Image = (e and e.id) and ("rbxthumb://type=AvatarHeadShot&id=" .. e.id .. "&w=48&h=48") or ""
			end
		end
	end
end

------------------------------------------------------------
-- writing scores
------------------------------------------------------------
local lastWrite = {}
local function writeScores(player)
	if not online then return end
	if player.UserId == game.CreatorId then return end -- (12-12: the creator is not on the boards)
	for _, b in ipairs(BOARDS) do
		local v = math.floor(tonumber(player:GetAttribute(b.stat)) or 0)
		if b.logScore then v = Config.encodeScore(v) elseif v ~= v or v > 9e15 then v = 9e15 end -- (OrderedDataStore: integers only)
		local s = v > 0 and storeOf(b)
		if s then
			pcall(function() s:SetAsync(tostring(player.UserId), v) end)
		end
	end
	lastWrite[player] = os.clock()
end
Players.PlayerRemoving:Connect(function(player)
	if player:GetAttribute("StatTime") then writeScores(player) end
	lastWrite[player] = nil
end)

------------------------------------------------------------
-- the shared 24 h snapshot
------------------------------------------------------------
local names = {}
local function nameOf(id)
	if names[id] then return names[id] end
	local ok, n = pcall(Players.GetNameFromUserIdAsync, Players, id)
	names[id] = ok and n or ("Player " .. id)
	return names[id]
end
local function buildSnapshot()
	local snap = { at = os.time(), boards = {} }
	for _, b in ipairs(BOARDS) do
		local list = {}
		local s = storeOf(b)
		local ok, pages = pcall(function() return s:GetSortedAsync(false, 12) end)
		if ok and pages then
			for _, e in ipairs(pages:GetCurrentPage()) do
				local id = tonumber(e.key)
				if id and id ~= game.CreatorId and #list < 10 then table.insert(list, { id = id, name = nameOf(id), value = b.logScore and Config.decodeScore(e.value) or e.value }) end
			end
		end
		snap.boards[b.model] = list
	end
	return snap
end
local current
local function showSnapshot(snap)
	current = snap
	for _, b in ipairs(BOARDS) do
		local list = {}
		for _, e in ipairs(snap and snap.boards and snap.boards[b.model] or {}) do
			if e.id ~= game.CreatorId then table.insert(list, e) end -- (the creator is never shown)
		end
		draw(b, list, "No scores yet")
	end
end
-- reads the shared snapshot; when it is older than 24 h ONE server rebuilds it (UpdateAsync decides who)
local function refresh()
	if not online then return end
	local key = snapKey()
	local ok, snap = pcall(function() return snapStore:GetAsync(key) end)
	if not ok then
		if tostring(snap):find("Studio access") then online = false end
		return
	end
	if type(snap) ~= "table" or (os.time() - (tonumber(snap.at) or 0)) >= REFRESH then
		local fresh = buildSnapshot()
		pcall(function()
			snapStore:UpdateAsync(key, function(old)
				if type(old) == "table" and os.time() - (tonumber(old.at) or 0) < REFRESH then snap = old; return nil end
				snap = fresh
				return fresh
			end)
		end)
	end
	if type(snap) == "table" and (not current or current.at ~= snap.at) then showSnapshot(snap) end
	if current then showSnapshot(current) end -- (keeps the "resets in" countdowns up to date)
end

-- Studio / no DataStores: the players in this server, live
local function localBoards()
	for _, b in ipairs(BOARDS) do
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local v = math.floor(tonumber(p:GetAttribute(b.stat)) or 0)
			if v > 0 and p.UserId ~= game.CreatorId then table.insert(list, { id = p.UserId, name = p.Name, value = v }) end
		end
		table.sort(list, function(x, y) return x.value > y.value end)
		draw(b, list, "No scores yet")
	end
end

showSnapshot(nil)
task.spawn(function()
	task.wait(5)
	while true do
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("StatTime") and os.clock() - (lastWrite[p] or -1e9) >= WRITE_EVERY then writeScores(p) end
		end
		refresh()
		if not online then localBoards() end
		task.wait(online and 300 or 10)
	end
end)
game:BindToClose(function()
	if not online then return end
	for _, p in ipairs(Players:GetPlayers()) do if p:GetAttribute("StatTime") then writeScores(p) end end
end)

------------------------------------------------------------
-- BENCHES: walk close and press the prompt (E) to sit down (the seat also works by walking onto it)
------------------------------------------------------------
local function hookSeat(seat)
	if not seat:IsA("Seat") then return end
	local pp = seat:FindFirstChildOfClass("ProximityPrompt")
	if not pp then return end
	pp.Triggered:Connect(function(player)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not seat.Occupant and not hum.Sit then seat:Sit(hum) end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function() pp.Enabled = seat.Occupant == nil end)
end
for _, s in ipairs(CollectionService:GetTagged("BenchSeat")) do hookSeat(s) end
CollectionService:GetInstanceAddedSignal("BenchSeat"):Connect(hookSeat)
