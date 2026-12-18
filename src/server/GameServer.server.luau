-- Duck Evolution - main server script
-- Plots, lake slots, ducks, egg chutes + collector, fusing, lake expansion, saving, offline earnings.
-- There is intentionally no UI yet: state is exposed through player attributes and
-- RemoteEvents (BuyDuck, FuseDuck, ExpandLake, Notify) so a UI can be plugged in later.
-- EGG PROCESSOR (next to the egg box): the player deposits the eggs they carry (DEPOSIT button);
-- the machine processes the eggs one by one (each type has its own time, Config.processTime) and adds its value to the coins ready
-- to collect (COLLECT button). Queue capacity Config.PROCESSOR_CAPACITY; extra eggs stay in the inventory.
--
-- Egg flow: a duck lays an egg -> it hops into the vertical chute next to its column -> slides
-- into the horizontal chute -> slides to the centre -> outlet chute -> collector box at the front
-- of the lake, where it drops as a PHYSICAL egg. The owner jumps into the box and touches eggs to
-- collect them one by one (they are then carried until sold). New eggs come in through the outlet
-- slot and slide onto the pile; an egg that has stopped moving is anchored (no physics cost).
-- EVOLUTION CENTER (own path + yard behind the lake side): FUSE button (auto fusion) + a decorative
-- INCUBATOR (no function yet: it will be used for Mystery Boxes later).
-- Every slot's route (points, times, kinds) is stored on its lily pad by the map builder.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.DuckConfig)
local DuckOutfits = require(ReplicatedStorage.Shared.DuckOutfits)
local EggModels = require(ReplicatedStorage.Shared.EggModels)
local CrateConfig = require(ReplicatedStorage.Shared.CrateConfig)
local DuckFX = require(ReplicatedStorage.Shared.DuckFX) -- particles / light on ducks and eggs from tier 10
local Remotes = ReplicatedStorage.Remotes
local DuckTemplate = ReplicatedStorage.Assets.DuckTemplate
-- (REWORK 12-12) new remotes: BigDuckFX (transform / rebirth effect), CrateBag (crate backpack), IndexReward (Duck Index reveal)
for name, class in pairs({ BigDuckFX = "RemoteEvent", CrateBag = "RemoteFunction", IndexReward = "RemoteEvent" }) do
	if not Remotes:FindFirstChild(name) then
		local r = Instance.new(class)
		r.Name = name
		r.Parent = Remotes
	end
end

local NUM_LEVELS = #Config.Levels
local eggBoost -- (defined below)
local grantReward -- (defined below: Daily Rewards + Lucky Wheel)
local flushWheel -- (defined below: gives a Lucky Wheel prize after the spin)
local tryDepositX2 -- (defined below)
local communityPad, communityAmount -- (defined below) the JOIN COMMUNITY floor button
local paidRandomRestricted -- (defined below) Roblox paid-random-items policy (wheel spin packs)
local offlineEggs, pushOffline, payOfflineOnLeave -- (defined below) WELCOME BACK window
local MAX_SLOTS = Config.MAX_SLOTS
-- (12-12 g) helpers of the growing lake, Bulk Buy and the SKY POND (one table: the script is close to Luau's local limit)
local Lake = {}
-- (12-13) SPEED CODE: walk speed x1..x2 (Settings > Walk Speed, only after the code). Base = StarterPlayer.CharacterWalkSpeed.
Lake.BASE_WALK = game:GetService("StarterPlayer").CharacterWalkSpeed
function Lake.codeSpeed(d) -- the speed code's Settings slider (x1 .. x2; x1 without the code)
	if not (d and d.speedUnlocked) then return 1 end
	local v = tonumber(d.settings and d.settings.speed) or 1
	if v ~= v then return 1 end
	return math.clamp(v, 1, 2)
end
function Lake.walkMult(d) -- (12-13) x the Walk Speed upgrade (x1 .. x2); both together at most x3
	if type(d) ~= "table" then return 1 end
	local up = Config.upgradeValue("WalkSpeed", type(d.upgrades) == "table" and d.upgrades.WalkSpeed or 0) or 1
	return math.min(3, up * Lake.codeSpeed(d))
end
-- (12-13) BOOSTS: x2 and x3 each have their own end time (d.boostT["2"] / ["3"]); the stronger running one is the
-- active boost (d.boostMult / d.boostEnds, read everywhere else). Getting the same boost again starts its time again
-- (never adds up); every boost lasts Config.BOOST_MIN_MINUTES .. BOOST_MAX_MINUTES.
function Lake.syncBoost(d)
	local now = os.time()
	d.boostT = type(d.boostT) == "table" and d.boostT or {}
	local bm, be = 1, 0
	for k, ends in pairs(d.boostT) do
		local m = tonumber(k)
		if not m or type(ends) ~= "number" or ends <= now then d.boostT[k] = nil
		elseif m > bm then bm, be = m, ends end
	end
	d.boostMult, d.boostEnds = bm, be
end
function Lake.giveBoost(d, mult, minutes)
	minutes = Config.boostMinutes(minutes)
	d.boostT = type(d.boostT) == "table" and d.boostT or {}
	local key = tostring(math.floor(mult))
	d.boostT[key] = math.max(d.boostT[key] or 0, os.time() + minutes * 60)
	Lake.syncBoost(d)
	return minutes
end
-- (12-13) the 3 newer game passes: pass key -> session flag (owned); the ON / OFF switch is data[Config.PASS_TOGGLES[key]]
Lake.NEW_PASS_FLAG = { AutoCoins = "autoCoinsPass", AutoTransform = "autoTransformPass", BuyMax = "buyMaxPass" }
function Lake.buyMaxOn(sess) return sess ~= nil and sess.buyMaxPass == true and sess.data.buyMax == true end
-- (12-13) the default favourite songs (Sounds.MUSIC bitmask): song 1 Tycoon Groove + song 3 Tides of the Tycoon
Lake.DEFAULT_FAVS = 2 ^ 0 + 2 ^ 2
function Lake.applySpeed(player, d)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = Lake.BASE_WALK * Lake.walkMult(d) end
end
Lake.skyOwned = function(d) return type(d) == "table" and type(d.upgrades) == "table" and (d.upgrades.SkyPond or 0) >= 1 end
Lake.bulk = function(sess) return Config.upgradeValue("BulkBuy", sess and sess.data.upgrades.BulkBuy) end
-- (12-12 g) SKY POND: shown (in the island) only for an owner who bought it; its box emptied when hidden / at Rebirth
Lake.clearSkyPlot = function(plot)
	local box = plot.sky
	if not box then return end
	box.boxFolder:ClearAllChildren()
	box.boxEggs = {}
	box.inTransit, box.eggCount = 0, 0
end
Lake.clearSkyBox = function(sess)
	Lake.clearSkyPlot(sess.plot)
	sess.sky = { storedCount = 0, storedValue = 0, storedByLevel = table.create(NUM_LEVELS, 0) }
end
Lake.showSky = function(plot, data)
	local box = plot.sky
	if not box then return end
	local on = data ~= nil and Lake.skyOwned(data)
	local parent = on and plot.island or game:GetService("ServerStorage"):FindFirstChild("SkyPonds")
	if box.model.Parent ~= parent then box.model.Parent = parent end
	if not on then Lake.clearSkyPlot(plot) end
end

-- UPGRADES (permanent, bought with Golden Feathers; levels in sess.data.upgrades[id])
local function upValue(sess, id)
	return Config.upgradeValue(id, sess.data.upgrades and sess.data.upgrades[id])
end
-- EGG PROCESSOR (v3): the tower holds the coins DEPOSITED (eggs x Egg Multiplier x the x2 EGGS button, nothing
-- else) and moves them into the cash machine at a fixed speed: procRate = Processor Speed upgrade (2.00 coins/s at
-- level 0, x1.2 per level). Nothing else changes that speed. The cash machine holds at most the Cash Storage
-- upgrade (coins); COLLECT takes whatever is in it at that moment, x the coin multipliers (Rebirth, x2 Coins, boosts).
local function procRate(sess) return upValue(sess, "ProcessorSpeed") / Config.PROCESS_SPEED * upValue(sess, "ProcessorBoost") end -- (12-12 g: x Processor Boost)
local function procTime(sess, level) return Config.Levels[level].eggValue / procRate(sess) end -- (one plain egg)
-- FRIEND BOOSTS (12-11): sess.friends = Roblox friends in this server (counted below)
local function friendMult(sess, kind) return Config.friendMult(sess.friends or 0, kind) end
local function layInterval(sess, level) return Config.Levels[level].eggInterval / (upValue(sess, "ProductionSpeed") * friendMult(sess, "production")) end
-- REBIRTH: coin multiplier for collected coins = 2^Rebirths
-- x2 EGGS boost (shop button next to DEPOSIT): multiplies the coins of processed eggs when owned
eggBoost = function(sess)
	return ((sess.x2Eggs or sess.data.depositX2) and Config.DEPOSIT_X2.available) and Config.DEPOSIT_X2.multiplier or 1
end
local function rebirthMult(sess)
	return Config.rebirthMultiplier(sess.data.rebirths)
end
-- every coin multiplier together: Rebirth x permanent x2 Coins pass x temporary boost
local function cashMult(sess)
	local d = sess.data
	local boost = (d.boostEnds and d.boostEnds > os.time() and d.boostMult) or 1 -- Daily Reward boost (temporary)
	return rebirthMult(sess) * (sess.x2Cash and Config.X2_CASH.multiplier or 1) * boost * friendMult(sess, "coins")
end
-- CASH MACHINE limit: only the Cash Storage upgrade (coins, before the coin multipliers of COLLECT)
local function cashCap(sess)
	return upValue(sess, "CashStorage")
end
-- EGG BOX SIZE: every Egg Storage level makes the collector box BOX_GROW_PER_LEVEL studs wider on each side
-- (16 studs wide at level 0 .. 36 at level 10). Parts spanning the box get longer, the side walls / posts move
-- out, the front wall pieces grow towards the sides (the opening in the middle stays). The original layout is
-- kept on each part (attributes BaseCF / BaseSize, relative to Collector.Center), so this can run any time.
local BOX_GROW_PER_LEVEL = 2 / 3 -- (12-12 g: 15 levels now, the box ends as wide as before: 36 studs)
local function resizeBox(plot, level, animate)
	local col = plot and (plot.collector or (plot.island and plot.island.Lake:FindFirstChild("Collector"))) -- (12-12 g: or the Sky Pond's box)
	local center = col and col:FindFirstChild("Center")
	if not center then return end
	local e = math.max(0, math.floor(tonumber(level) or 0)) * BOX_GROW_PER_LEVEL
	if plot.boxExtra == e then return end
	plot.boxExtra = e
	local W = plot.boxRight
	for _, p in ipairs(col:GetChildren()) do
		if p:IsA("BasePart") and p ~= center then
			if not p:GetAttribute("BaseCF") then
				p:SetAttribute("BaseCF", center.CFrame:ToObjectSpace(p.CFrame))
				p:SetAttribute("BaseSize", p.Size)
			end
			local baseCF = center.CFrame * p:GetAttribute("BaseCF")
			local size = p:GetAttribute("BaseSize")
			local w = (baseCF.Position - center.Position):Dot(W)
			-- which of the part's own axes lies along the box width
			local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
			local vecs = { baseCF.RightVector, baseCF.UpVector, -baseCF.LookVector }
			local k = 1
			for i = 2, 3 do if math.abs(vecs[i]:Dot(W)) > math.abs(vecs[k]:Dot(W)) then k = i end end
			local along = size[({ "X", "Y", "Z" })[k]]
			local newSize, shift = size, 0
			if along >= 10 then
				newSize = size + axes[k] * 2 * e                      -- spans the whole box: longer
			elseif math.abs(w) >= 6.5 then
				shift = (w > 0 and 1 or -1) * e                       -- side walls / posts / bands: move out
			elseif math.abs(w) >= 1 and along >= 4 then
				newSize = size + axes[k] * e                          -- front wall pieces: grow to the side
				shift = (w > 0 and 1 or -1) * e / 2
			end
			local goalCF = baseCF + W * shift
			plot.boxTweens = plot.boxTweens or {}
			local old = plot.boxTweens[p]
			if old then old:Cancel(); plot.boxTweens[p] = nil end -- (a newer size always wins)
			if animate then
				local tw = TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = newSize, CFrame = goalCF })
				plot.boxTweens[p] = tw
				tw:Play()
			else
				p.Size = newSize
				p.CFrame = goalCF
			end
		end
	end
end
local function applyUpgrades(sess, animate)
	sess.boxCapacity = upValue(sess, "EggStorage")
	if sess.plot then resizeBox(sess.plot, sess.data.upgrades and sess.data.upgrades.EggStorage, animate) end
	sess.skyCapacity = upValue(sess, "SkyEggStorage") -- (12-12 g) the Sky Pond's own box
	if sess.plot and sess.plot.sky then resizeBox(sess.plot.sky, sess.data.upgrades and sess.data.upgrades.SkyEggStorage, animate) end
	sess.procCapacity = Config.PROCESSOR_CAPACITY -- (no limit)
end

-- Developer test codes (session only, never saved). Remove or edit entries freely.
-- (12-11) FRIEND CODES (here on the server only, so nobody can read them from the game files). Each works once per
-- player. Rewards grow with the player's Rebirths and best duck tier in the lake.
local function codeBestTier(d)
	local best = 1
	for _, lvl in ipairs(d.slots or {}) do if type(lvl) == "number" and lvl > best then best = lvl end end
	return best
end
local FRIEND_CODES = {
	-- every game pass costs 2 Robux (x2 Coins, x2 Eggs, Auto Collect)
	["DKF7QX92PZ4R"] = function(player, sess)
		sess.data.friendPrice = true
		return "Friend price unlocked: every game pass costs 2 Robux in the shop!"
	end,
	-- coins: 5 x the price of your best duck x your Rebirth multiplier (at least 63)
	["CN8VW3TJHM6Y"] = function(player, sess)
		local d = sess.data
		local tier = codeBestTier(d)
		local amount = math.max(63, math.floor(Config.Levels[tier].basePrice * 5 * Config.rebirthMultiplier(d.rebirths))) -- (12-12 b: min was 500, money / 8)
		d.coins += amount
		d.totalEarned += amount
		return "Code redeemed: +" .. Config.format(amount) .. " Coins!"
	end,
	-- Golden Feathers: 25 + 5 per tier of your best duck, +50% per Rebirth
	["FT5BR9KDZX2Q"] = function(player, sess)
		local d = sess.data
		local tier = codeBestTier(d)
		local amount = math.floor((25 + 5 * tier) * (1 + 0.5 * (d.rebirths or 0)))
		d.feathers += amount
		return "Code redeemed: +" .. Config.format(amount) .. " Golden Feathers!"
	end,
	-- (12-13) SPEED: unlocks the Walk Speed slider in Settings (x1..x2); starts at x2
	["RN6ZK2XWP8TD"] = function(player, sess)
		local d = sess.data
		d.speedUnlocked = true
		d.settings = d.settings or {}
		d.settings.speed = 2
		Lake.applySpeed(player, d)
		return "Speed x2 unlocked! Change your walk speed in Settings."
	end,
	-- (12-13) FREE AUTO COLLECT: the Auto Collect game pass for free (saved like a gifted pass)
	["AC9MW4QH7YLB"] = function(player, sess)
		if sess.autoPass then return "You already have Auto Collect!", true end -- (refused: the code is not used up)
		local d = sess.data
		d.giftedPasses = d.giftedPasses or {}
		d.giftedPasses.AutoCollect = true
		sess.autoPass = true
		d.autoCollect = true
		return "Auto Collect unlocked for free!"
	end,
}
local DEV_CODES = {
	INFINITECOINS = function(player, sess) -- (dev only: see redeemCode)
		sess.infiniteCoins = true -- purchases no longer cost coins for this session
		player:SetAttribute("InfiniteCoins", true)
	end,
}

------------------------------------------------------------
-- DataStore (in Studio this needs "Enable Studio Access to API Services")
------------------------------------------------------------
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("DuckEvolution_v" .. (Config.SAVE_VERSION or 1)) -- (12-12 e: v2 = everyone starts again)
	end)
	if ok then store = result else warn("[DuckEvolution] DataStore unavailable:", result) end
end

local function newData()
	local discovered = table.create(NUM_LEVELS, false)
	discovered[1] = true
	return {
		version = 2,
		catalog = Config.CATALOG_VERSION,    -- which duck list the tier numbers below refer to
		coins = Config.START_COINS,
		slots = table.create(MAX_SLOTS, 0),  -- slots[slotIndex] = duck level (0 = empty)
		unlocked = Config.lakeSlots(0),      -- spots a duck can use (grows with the Rebirths: Config.lakeSlots; pads only show under a duck)
		skyUpkeepPaid = false,               -- (12-12 g) SKY POND upkeep paid for the current Rebirth (Sky Pond owned = upgrades.SkyPond 1)
		central = { tier = 1, value = Config.centralStartValue(1) }, -- (REWORK 12-12) the BIG central duck: tier + coins per egg
		crateBag = {},                       -- (REWORK 12-12) CRATE BACKPACK: stored crate tiers (max = Crate Backpack upgrade)
		discovered = discovered,
		totalEarned = 0,
		lastSeen = nil,
		starterDuck = true,                  -- give one duck once the plot is known
		feathers = 0,                        -- Golden Feathers balance
		featherLuck = 0,                     -- eggs collected since the last feather
		featherTarget = math.random(1, Config.FEATHER_EGGS_MAX), -- the feather comes when featherLuck reaches this
		featherDay = 0,                      -- day (Config.dayIndex) of feathersToday
		feathersToday = 0,                   -- feathers collected from eggs that day (max Config.FEATHERS_PER_DAY)
		carried = table.create(NUM_LEVELS, 0), -- egg inventory: carried[level] = eggs of that type
		carriedBonus = table.create(NUM_LEVELS, 0), -- extra eggs' worth from golden eggs, per type (sum of mult - 1)
		procQueue = {},                      -- Egg Processor queue (egg levels in order; [1] = being processed)
		procValues = {},                     -- coins still in the tower for each queue entry (parallel to procQueue)
		procReady = 0,                       -- coins in the cash machine waiting for COLLECT (before the coin multipliers)
		upgrades = {},                       -- upgrade levels (permanent, survive Rebirth)
		rebirths = 0,                        -- Rebirths done (0 .. Config.REBIRTH_MAX)
		receipts = {},                       -- Robux purchase ids already given (no double grant)
		giftedPasses = {},                   -- game passes received as a gift (X2Coins / X2Eggs / AutoCollect = true)
		settings = { music = 0.7, sfx = 0.8, bright = 0.5, favs = Lake.DEFAULT_FAVS, favOnly = true }, -- Settings sliders (0..1), saved per player (12-13: default favourite songs)
		purchases = table.create(NUM_LEVELS, 0), -- ducks BOUGHT per type (sets that type's price; fusions don't count)
		buyTier = 1,                         -- duck type the BUY buttons sell (raised by TRANSFORM, one-way)
		transforms = {},                     -- [level] = true: transformations bought
		autoCollect = false,                 -- AUTO COLLECT button (box -> egg inventory)
		depositX2 = false,                   -- x2 EGGS boost owned (not sold yet: Config.DEPOSIT_X2.available)
		heldCrate = 0,                       -- mystery crate carried in the hand (crate tier, 0 = none)
		crateEggs = 0,                       -- eggs collected since the last crate
		crateTarget = math.random(1, CrateConfig.DROP_EGGS_MAX), -- a crate is due when crateEggs reaches this
		cratePending = false,                -- the next egg laid becomes a crate
		incubating = nil,                    -- { tier = crate tier, ends = os.time() when it hatches }
		crateTimer = 0,                      -- seconds played since the last crate drop (CrateConfig.SPAWN_SECONDS)
		crateWorstStreak = 0,                -- worst-duck crates in a row (pity for the better ones)
		dailyStreak = 0,                     -- last Daily Reward day claimed (1..7)
		dailyLast = 0,                       -- Config.dayIndex() of that claim
		wheelSpins = 0,                      -- Lucky Wheel spins earned (the free daily spin is extra)
		wheelFreeDay = 0,                    -- Config.dayIndex() of the last free spin used
		playDay = 0,                         -- Config.dayIndex() of playSecs (playtime rewards are per day)
		playSecs = 0,                        -- seconds played that day
		commSecs = 0,                        -- play time towards the next JOIN COMMUNITY reward (max Config.COMMUNITY.everySecs)
		playClaimed = {},                    -- [i] = true: Config.PLAYTIME[i] claimed that day
		indexClaimed = 0,                    -- Duck Index rewards claimed (Config.INDEX_REWARDS, in order)
		timePlayed = 0,                      -- LIFETIME stats (leaderboards): seconds played,
		eggsCollected = 0,                   -- eggs collected from the box,
		bestStreak = 0,                      -- best LOGIN streak (days in a row claiming the Daily Reward, no cap),
		loginStreak = 0,                     -- current login streak (days in a row; the Daily Reward itself cycles 1..7)
		weekId = -1,                         -- WEEKLY boards: the week (Config.weekIndex) weekBase belongs to ...
		weekBase = {},                       -- ... and the lifetime stats at the start of that week (time, eggs, robux, earned)
		robuxSpent = 0,                      -- Robux spent in the game
		wheelHistory = {},                   -- last Lucky Wheel prizes { {p = prize index, t = text, at = os.time()} ... } (newest first)
		boostMult = 1,                       -- temporary coin multiplier (Daily Rewards) ...
		boostEnds = 0,                       -- ... active until this os.time()
		boostT = {},                         -- (12-13) end time of each boost: ["2"] / ["3"] (Lake.syncBoost)
		guideStep = 1,                       -- GUIDE ARROWS step: 1 buy a duck, 2 pick up eggs, 3 deposit, 4 collect, 5 done
		transformGuideDone = false,          -- (12-12 b) the first TRANSFORM was shown with arrows (only once)
		crateGuideDone = false,              -- the crate guide (arrows to the incubator) was shown and finished
		redeemedCodes = {},                  -- (12-11) friend codes already used (each works once per player)
		friendPrice = false,                 -- (12-11) friend code: every game pass costs 2 Robux for this player
		speedUnlocked = false,               -- (12-13) speed code: Settings > Walk Speed x1..x2 (settings.speed)
		autoCoins = false, autoTransform = false, buyMax = false, -- (12-13) ON / OFF switches of those passes (Coin Shop)
	}
end

-- WEEKLY LEADERBOARDS (12-10): the boards show what was done THIS week (Monday 00:00 UTC to Monday). When a new week
-- starts, the lifetime stats of that moment are kept as weekBase; the weekly score = lifetime stat - weekBase.
local function rollWeek(d)
	local w = Config.weekIndex()
	if d.weekId ~= w or type(d.weekBase) ~= "table" then
		d.weekId = w
		d.weekBase = { time = d.timePlayed or 0, eggs = d.eggsCollected or 0, robux = d.robuxSpent or 0, earned = d.totalEarned or 0 }
	end
	return d.weekBase
end
local function weekStat(d, key, total)
	local b = rollWeek(d)
	return math.max(0, math.floor((total or 0) - (tonumber(b[key]) or 0)))
end

-- CATALOGUE MIGRATION: saves keep ducks / eggs / crates by tier NUMBER. When tiers are inserted into
-- Config.Levels, an old save is moved to the new numbers by duck NAME (Config.LEGACY_CATALOG[n] = the duck
-- list of catalogue n, in its tier order). Returns a copy; unknown tiers are dropped. The transformer keeps the
-- duck it sold (every transformation up to it counts as bought).
local function migrateCatalog(d)
	if type(d) ~= "table" then return d end
	local from = tonumber(d.catalog) or 1
	if from == Config.CATALOG_VERSION then return d end
	local oldNames = Config.LEGACY_CATALOG[from]
	if not oldNames then return d end
	local map = {}
	for i, name in ipairs(oldNames) do map[i] = Config.levelByName(name) end
	local function m(l) l = math.floor(tonumber(l) or 0); return map[l] end
	local function byLevel(t) -- { [oldLevel] = n } -> { [newLevel] = n }
		if type(t) ~= "table" then return t end
		local out = {}
		for k, v in pairs(t) do local nk = m(k); if nk then out[nk] = v end end
		return out
	end
	local n = table.clone(d)
	n.catalog = Config.CATALOG_VERSION
	if type(d.slots) == "table" then
		n.slots = {}
		for i = 1, MAX_SLOTS do n.slots[i] = m(d.slots[i]) or 0 end
	end
	if type(d.discovered) == "table" then
		n.discovered = {}
		for k, v in pairs(d.discovered) do local nk = m(k); if nk and v == true then n.discovered[nk] = true end end
	end
	n.carried = byLevel(d.carried)
	n.carriedBonus = byLevel(d.carriedBonus)
	n.purchases = byLevel(d.purchases)
	n.ducks = byLevel(d.ducks)
	if type(d.procQueue) == "table" then
		n.procQueue, n.procMults, n.procValues = {}, {}, {}
		for i, l in ipairs(d.procQueue) do
			local nl = m(l)
			if nl then
				table.insert(n.procQueue, nl)
				if type(d.procMults) == "table" then table.insert(n.procMults, d.procMults[i]) end
				if type(d.procValues) == "table" then table.insert(n.procValues, d.procValues[i]) end
			end
		end
		if #n.procValues == 0 then n.procValues = nil end
	end
	n.heldCrate = m(d.heldCrate) or 0
	if type(d.crateBag) == "table" then -- (REWORK 12-12: the crate backpack moves with the catalogue too)
		n.crateBag = {}
		for _, t in ipairs(d.crateBag) do local nt = m(t); if nt then table.insert(n.crateBag, nt) end end
	end
	if type(d.incubating) == "table" then
		n.incubating = table.clone(d.incubating)
		n.incubating.tier = m(d.incubating.tier)
		if not n.incubating.tier then n.incubating = nil end
	end
	local oldTier = math.floor(tonumber(d.buyTier) or 1)
	local okTier = 1
	local oldTransforms = {}
	if type(d.transforms) == "table" then for _, l in pairs(d.transforms) do oldTransforms[math.floor(tonumber(l) or 0)] = true end end
	while okTier < oldTier and oldTransforms[okTier + 1] do okTier += 1 end -- (the old chain, as the old sanitize checked it)
	local newTier = m(okTier) or 1
	n.buyTier = newTier
	n.transforms = {}
	for l = 2, newTier do table.insert(n.transforms, l) end
	return n
end

local function sanitize(d)
	local base = newData()
	if type(d) ~= "table" then return base end
	d = migrateCatalog(d)
	base.starterDuck = false
	base.guideStep = math.clamp(math.floor(tonumber(d.guideStep) or Config.GUIDE_DONE), 1, Config.GUIDE_DONE) -- (old saves: the guide is already done)
	base.crateGuideDone = d.crateGuideDone ~= false -- (old saves: they already know the crates)
	base.transformGuideDone = d.transformGuideDone ~= false -- (12-12 b; old saves: already shown)
	-- (numbers are doubles: exact to 2^53, fine up to 1e308; a NaN / inf in a save would break JSON saving forever)
	local function finite(v, def) v = tonumber(v); if v == nil or v ~= v or v == math.huge or v == -math.huge then return def end return v end
	base.coins = math.max(0, finite(d.coins, base.coins))
	base.totalEarned = math.max(0, finite(d.totalEarned, 0))
	base.lastSeen = tonumber(d.lastSeen)
	base.feathers = math.max(0, math.floor(tonumber(d.feathers) or 0))
	base.featherLuck = math.clamp(math.floor(tonumber(d.featherLuck) or 0), 0, Config.FEATHER_EGGS_MAX)
	local ft = math.floor(tonumber(d.featherTarget) or 0)
	if ft >= 1 and ft <= Config.FEATHER_EGGS_MAX then base.featherTarget = ft end
	base.featherDay = math.floor(tonumber(d.featherDay) or 0)
	base.feathersToday = math.clamp(math.floor(tonumber(d.feathersToday) or 0), 0, Config.FEATHERS_PER_DAY)
	-- inventory + Egg Processor (missing in old saves -> empty / 0)
	if type(d.carried) == "table" then
		for l = 1, NUM_LEVELS do base.carried[l] = math.max(0, math.floor(tonumber(d.carried[l]) or 0)) end
	end
	if type(d.carriedBonus) == "table" then -- (at most RARE_EGG_MULT_MAX - 1 per egg carried)
		for l = 1, NUM_LEVELS do
			-- (golden eggs add up to RARE_EGG_MULT_MAX - 1 per egg, the big duck's eggs ~5x more: a generous ceiling)
			base.carriedBonus[l] = math.clamp(tonumber(d.carriedBonus[l]) or 0, 0, base.carried[l] * 100)
		end
	end
	-- processor v3: procValues = coins still in the tower per entry (old saves: egg value x its Egg Multiplier)
	if type(d.procQueue) == "table" then
		local vals = type(d.procValues) == "table" and d.procValues or nil
		local mults = type(d.procMults) == "table" and d.procMults or nil
		for i, lvl in ipairs(d.procQueue) do
			lvl = math.floor(tonumber(lvl) or 0)
			if lvl >= 1 and lvl <= NUM_LEVELS and #base.procQueue < Config.PROCESSOR_CAPACITY then
				local ev = Config.Levels[lvl].eggValue
				local maxV = ev * Config.EGG_MULT_MAX * Config.RARE_EGG_MULT_MAX * Config.DEPOSIT_X2.multiplier * 100 -- (big duck eggs, Egg Value, friends)
				local v = vals and tonumber(vals[i])
				if not v or v ~= v then v = ev * math.clamp(mults and tonumber(mults[i]) or 1, Config.EGG_MULT_MIN, Config.EGG_MULT_MAX) end
				if v > 0 then
					table.insert(base.procQueue, lvl)
					table.insert(base.procValues, math.clamp(v, 0, maxV))
				end
			end
		end
	end
	local ready = tonumber(d.procReady) or 0
	if ready ~= ready or ready == math.huge then ready = 0 end
	ready = math.max(0, ready)
	if tonumber(d.procVersion) == 3 then
		base.procReady = ready
	else
		base.coins += math.floor(ready) -- (old saves: those coins already had the multipliers - paid out once)
	end
	base.rebirths = math.clamp(math.floor(tonumber(d.rebirths) or 0), 0, Config.REBIRTH_MAX)
	-- (REWORK 12-12) the central duck: between the shop tier and this Rebirth's cap; its egg value at least its start value
	do
		local shop = Config.shopTier(base.rebirths)
		local c = type(d.central) == "table" and d.central or {}
		local tier = math.clamp(math.floor(tonumber(c.tier) or shop), shop, Config.rebirthCap(base.rebirths))
		local v = finite(c.value, 0)
		base.central = { tier = tier, value = math.max(Config.centralStartValue(tier), v) }
		base.buyTier = shop
		local cap = Config.upgradeValue("CrateBackpack", Config.upgradeMax("CrateBackpack"))
		if type(d.crateBag) == "table" then
			for _, t in ipairs(d.crateBag) do
				t = math.floor(tonumber(t) or 0)
				if t >= 1 and t <= NUM_LEVELS and #base.crateBag < cap then table.insert(base.crateBag, t) end
			end
		end
	end
	-- upgrades (missing -> level 0)
	local ups = type(d.upgrades) == "table" and d.upgrades or {}
	for id in pairs(Config.UPGRADES) do
		base.upgrades[id] = math.clamp(math.floor(tonumber(ups[id]) or 0), 0, Config.upgradeMax(id))
	end
	-- duck purchases / transformations / auto collect (missing in old saves -> safe defaults)
	if type(d.purchases) == "table" then
		for l = 1, NUM_LEVELS do base.purchases[l] = math.max(0, math.floor(tonumber(d.purchases[l]) or 0)) end
	end
	if type(d.transforms) == "table" then
		for _, l in pairs(d.transforms) do
			l = math.floor(tonumber(l) or 0)
			if l >= 2 and l <= NUM_LEVELS then base.transforms[l] = true end
		end
	end
	-- (REWORK 12-12) the shop tier comes from the Rebirths (set above); the old transformations are not used any more
	base.transforms = {}
	base.autoCollect = d.autoCollect == true
	base.autoCoins, base.autoTransform, base.buyMax = d.autoCoins == true, d.autoTransform == true, d.buyMax == true -- (12-13)
	base.depositX2 = d.depositX2 == true
	local hc = math.floor(tonumber(d.heldCrate) or 0)
	base.heldCrate = (hc >= 1 and hc <= NUM_LEVELS) and hc or 0
	base.crateEggs = math.max(0, math.floor(tonumber(d.crateEggs) or 0))
	local ct = math.floor(tonumber(d.crateTarget) or 0)
	if ct >= 1 and ct <= CrateConfig.DROP_EGGS_MAX then base.crateTarget = ct end
	base.cratePending = d.cratePending == true
	base.crateTimer = math.clamp(tonumber(d.crateTimer) or 0, 0, CrateConfig.SPAWN_SECONDS)
	base.crateWorstStreak = math.clamp(math.floor(tonumber(d.crateWorstStreak) or 0), 0, 99)
	base.dailyStreak = math.clamp(math.floor(tonumber(d.dailyStreak) or 0), 0, #Config.DAILY)
	base.dailyLast = math.max(0, math.floor(tonumber(d.dailyLast) or 0))
	base.wheelSpins = math.clamp(math.floor(tonumber(d.wheelSpins) or 0), 0, 9999)
	base.wheelFreeDay = math.max(0, math.floor(tonumber(d.wheelFreeDay) or 0))
	base.playDay = math.max(0, math.floor(tonumber(d.playDay) or 0))
	base.playSecs = math.clamp(tonumber(d.playSecs) or 0, 0, 86400)
	base.commSecs = math.clamp(tonumber(d.commSecs) or 0, 0, Config.COMMUNITY.everySecs)
	if type(d.playClaimed) == "table" then
		for k, v in pairs(d.playClaimed) do
			local i = math.floor(tonumber(k) or 0)
			if v == true and Config.PLAYTIME[i] then base.playClaimed[i] = true end
		end
	end
	base.timePlayed = math.max(0, tonumber(d.timePlayed) or 0)
	base.eggsCollected = math.max(0, math.floor(tonumber(d.eggsCollected) or 0))
	base.bestStreak = math.max(0, math.floor(tonumber(d.bestStreak) or 0))
	base.loginStreak = math.max(0, math.floor(tonumber(d.loginStreak) or tonumber(d.dailyStreak) or 0))
	if type(d.redeemedCodes) == "table" then
		for _, c in ipairs(d.redeemedCodes) do if type(c) == "string" and #c <= 40 and #base.redeemedCodes < 100 then table.insert(base.redeemedCodes, c) end end
	end
	base.friendPrice = d.friendPrice == true
	base.speedUnlocked = d.speedUnlocked == true
	base.weekId = math.floor(tonumber(d.weekId) or -1)
	if type(d.weekBase) == "table" then
		for _, k in ipairs({ "time", "eggs", "robux", "earned" }) do base.weekBase[k] = math.max(0, tonumber(d.weekBase[k]) or 0) end
	end
	base.robuxSpent = math.max(0, math.floor(tonumber(d.robuxSpent) or 0))
	base.indexClaimed = math.clamp(math.floor(tonumber(d.indexClaimed) or 0), 0, #Config.INDEX_REWARDS)
	if type(d.wheelHistory) == "table" then
		for _, h in ipairs(d.wheelHistory) do
			local p = type(h) == "table" and math.floor(tonumber(h.p) or 0)
			if p and Config.WHEEL[p] and #base.wheelHistory < Config.WHEEL_HISTORY then
				table.insert(base.wheelHistory, { p = p, t = string.sub(tostring(h.t or ""), 1, 80), at = math.floor(tonumber(h.at) or 0) })
			end
		end
	end
	local bm, be = tonumber(d.boostMult) or 1, tonumber(d.boostEnds) or 0
	-- (12-13) boosts last at most Config.BOOST_MAX_MINUTES (old saves could have hours stored: cut)
	local maxEnd = os.time() + Config.BOOST_MAX_MINUTES * 60
	base.boostT = {}
	if type(d.boostT) == "table" then
		for _, k in ipairs({ "2", "3" }) do
			local e = tonumber(d.boostT[k])
			if e and e == e and e > os.time() then base.boostT[k] = math.min(e, maxEnd) end
		end
	elseif bm > 1 and bm <= 10 and be > os.time() then
		base.boostT[tostring(bm >= 3 and 3 or 2)] = math.min(be, maxEnd)
	end
	Lake.syncBoost(base)
	if type(d.incubating) == "table" then
		local it, ie = math.floor(tonumber(d.incubating.tier) or 0), tonumber(d.incubating.ends)
		if it >= 1 and it <= NUM_LEVELS and ie then
			base.incubating = { tier = it, ends = math.min(ie, os.time() + 3600), total = math.clamp(tonumber(d.incubating.total) or 3600, 1, 3600) }
		end
	end
	-- Robux: receipts already given + gifted passes
	if type(d.receipts) == "table" then
		for _, r in ipairs(d.receipts) do if type(r) == "string" and #r < 100 and #base.receipts < 100 then table.insert(base.receipts, r) end end
	end
	if type(d.giftedPasses) == "table" then
		for _, k in ipairs(Config.ALL_PASSES) do if d.giftedPasses[k] == true then base.giftedPasses[k] = true end end
	end
	-- Settings sliders (old saves: defaults)
	if type(d.settings) == "table" then
		local function v01(x, def) x = tonumber(x); if not x or x ~= x then return def end return math.clamp(x, 0, 1) end
		base.settings = { music = v01(d.settings.music, 0.7), sfx = v01(d.settings.sfx, 0.8), bright = v01(d.settings.bright, 0.5), song = math.clamp(math.floor(tonumber(d.settings.song) or 0), 0, 99),
			loop = d.settings.loop == true, favOnly = d.settings.favOnly == true, favs = math.clamp(math.floor(tonumber(d.settings.favs) or 0), 0, 2 ^ 20 - 1),
			time = math.clamp(math.floor(tonumber(d.settings.time) or 0), 0, 4) } -- (time of day: 0 = the player's own time zone, 1..4 morning / day / sunset / night)
		do local s = tonumber(d.settings.speed) or 1; base.settings.speed = (s == s) and math.clamp(s, 1, 2) or 1 end -- (12-13 walk speed)
		-- (12-13) MUSIC: until the player changes the favourites themselves, the favourites are Tycoon Groove + Tides of
		-- the Tycoon and only they play (one after the other, in a loop)
		base.settings.musicSet = d.settings.musicSet == true
		if not base.settings.musicSet then base.settings.favs = Lake.DEFAULT_FAVS; base.settings.favOnly = true end
	end
	base.unlocked = Config.lakeSlots(base.rebirths, Lake.skyOwned(base)) -- (12-13: at most the bottom 32 without the Sky Pond) (12-12 g: the lake grows with the Rebirths; ducks on other spots are moved on join)
	base.skyUpkeepPaid = d.skyUpkeepPaid == true
	if type(d.slots) == "table" then
		for i = 1, MAX_SLOTS do
			local lvl = math.floor(tonumber(d.slots[i]) or 0)
			base.slots[i] = (lvl >= 1 and lvl <= NUM_LEVELS) and lvl or 0
		end
	elseif type(d.ducks) == "table" then
		base.legacyDucks = d.ducks -- old format (counts per level): placed into slots once the plot is known
	end
	for i = 1, NUM_LEVELS do
		if type(d.discovered) == "table" then base.discovered[i] = d.discovered[i] == true end
	end
	base.discovered[1] = true
	return base
end

local function loadData(player)
	if RunService:IsStudio() and Config.STUDIO_FRESH_START then
		warn("[DuckEvolution] STUDIO_FRESH_START is on: starting as a new player, nothing will be saved.")
		return newData(), false, true
	end
	if not store then return newData(), true end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok then return sanitize(result), true end
		if RunService:IsStudio() and tostring(result):find("Studio access to APIs") then
			warn("[DuckEvolution] Studio has no DataStore access - progress will NOT be saved in this test.")
			store = nil
			return newData(), true
		end
		warn("[DuckEvolution] Failed to load data (attempt " .. attempt .. "):", result)
		task.wait(1.5)
	end
	-- could not read: play with fresh data but never overwrite the saved data
	return newData(), false
end

------------------------------------------------------------
-- Plots
------------------------------------------------------------
local plots = {}     -- [i] = plot
local sessions = {}  -- [player] = session
local transformList  -- (defined below)
local refreshButtons -- (defined below) labels / colours of the BUY, AUTO COLLECT and TRANSFORM buttons
local refreshMachinePads -- (defined below) shop DEPOSIT / x2 EGGS and processor SPEED UP / COLLECT
-- GUIDE ARROWS (new players, 12-10): 1 = buy a duck, 2 = pick up eggs in the box, 3 = deposit them, 4 = collect the
-- cash, 5 = done. Saved as guideStep; the client (GuideArrows) draws moving arrows on the ground to the next step.
local function guideAdvance(player, fromStep)
	local sess = sessions[player]
	if not sess or sess.data.guideStep ~= fromStep then return end
	sess.data.guideStep = fromStep + 1
	player:SetAttribute("GuideStep", sess.data.guideStep)
end

local function parseRoute(str)
	local pts = {}
	for chunk in string.gmatch(str or "", "[^;]+") do
		local x, y, z = chunk:match("([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
		table.insert(pts, Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
	end
	return pts
end

local function routeTotal(timesStr)
	local total = 0
	for v in string.gmatch(timesStr or "", "[^,]+") do total += tonumber(v) or 0 end
	return total
end

for i = 1, 6 do
	local island = workspace:FindFirstChild("PlayerIsland" .. i)
	if island then
		local runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = island
		local ducksFolder = Instance.new("Folder"); ducksFolder.Name = "Ducks"; ducksFolder.Parent = runtime
		local eggsFolder = Instance.new("Folder"); eggsFolder.Name = "Eggs"; eggsFolder.Parent = runtime

		local slotParts, ordered, routes = {}, {}, {}
		for _, pad in ipairs(island.Lake.Slots:GetChildren()) do
			local idx = pad:GetAttribute("SlotIndex")
			slotParts[idx] = pad
			local pts = parseRoute(pad:GetAttribute("EggRoute"))
			routes[idx] = {
				pts = pts,
				str = pad:GetAttribute("EggRoute"),
				times = pad:GetAttribute("EggTimes"),
				kinds = pad:GetAttribute("EggKinds"),
				total = routeTotal(pad:GetAttribute("EggTimes")),
			}
			table.insert(ordered, pad)
		end
		table.sort(ordered, function(a, b) return a:GetAttribute("UnlockOrder") < b:GetAttribute("UnlockOrder") end)
		-- REWORK 12-12: the spots a duck can use = the 12 small spots (first 2 rows, fill order) + the 8 waiting spots next
		-- to the big central duck. The other lily pads are kept but never used (their ducks would sit under the big duck).
		local slotOrder = {}
		for k = 1, Config.SMALL_SLOTS do slotOrder[k] = ordered[k]:GetAttribute("SlotIndex") end
		for _, idx in ipairs(Config.WAIT_PADS) do table.insert(slotOrder, idx) end
		-- (12-12 g) THE LAKE GROWS: then the 12 spots behind the big duck, then the SKY POND's spots (SlotIndex + 36)
		for _, idx in ipairs(Config.EXTRA_PADS) do table.insert(slotOrder, idx) end
		local skyModel = island:FindFirstChild("SkyPond")
		local OFF = Config.SKY_SLOT_OFFSET
		if skyModel then
			local skyOrdered = {}
			for _, pad in ipairs(skyModel.SkyLake.Slots:GetChildren()) do
				local idx = pad:GetAttribute("SlotIndex")
				slotParts[idx] = pad
				routes[idx] = { pts = parseRoute(pad:GetAttribute("EggRoute")), str = pad:GetAttribute("EggRoute"), times = pad:GetAttribute("EggTimes"),
					kinds = pad:GetAttribute("EggKinds"), total = routeTotal(pad:GetAttribute("EggTimes")) }
				table.insert(skyOrdered, pad)
			end
			table.sort(skyOrdered, function(a, b) return a:GetAttribute("UnlockOrder") < b:GetAttribute("UnlockOrder") end)
			for k = 1, Config.SMALL_SLOTS do table.insert(slotOrder, skyOrdered[k]:GetAttribute("SlotIndex")) end
			for _, idx in ipairs(Config.WAIT_PADS) do table.insert(slotOrder, idx + OFF) end
			for _, idx in ipairs(Config.EXTRA_PADS) do table.insert(slotOrder, idx + OFF) end
		end
		-- the big duck: centre of its 2 x 2 spots; its eggs pop out in front of it into the (shortened) middle chute
		local function bigDuckRoute(off)
		local cpos = Vector3.zero
		for _, idx in ipairs(Config.CENTRAL_PADS) do cpos += slotParts[idx + off].Position end
		cpos /= #Config.CENTRAL_PADS
		local centralRoute
		do
			local r13 = routes[Config.CENTRAL_PADS[1] + off]
			local lc = island:GetAttribute("LakeCenter")
			local fwd = ((island.Markers.PlayerSpawn.Position - lc) * Vector3.new(1, 0, 1)).Unit
			local pts = table.clone(r13.pts)
			-- pts[2] = where the egg lands in the middle chute; the chute now starts just in front of the big duck
			local chuteStart = pts[2] + fwd * (0.4 - (pts[2] - lc):Dot(fwd)) -- (the middle chute starts at -0.6 in front of the lake centre)
			local from = Vector3.new(cpos.X, pts[1].Y + 1.4, cpos.Z) + fwd * 4.4
			pts[1] = from
			pts[2] = chuteStart
			local times, kinds = {}, {}
			for v in string.gmatch(r13.times or "", "[^,]+") do table.insert(times, tonumber(v)) end
			for v in string.gmatch(r13.kinds or "", "[^,]+") do table.insert(kinds, v) end
			-- the slide from the chute start to the front is shorter than slot 13's
			local oldLen = (r13.pts[3] - r13.pts[2]).Magnitude
			local newLen = (pts[3] - pts[2]).Magnitude
			times[2] = times[2] * newLen / math.max(0.1, oldLen)
			local strs, tstr = {}, {}
			for _, p in ipairs(pts) do table.insert(strs, string.format("%.3f,%.3f,%.3f", p.X, p.Y, p.Z)) end
			for _, t in ipairs(times) do table.insert(tstr, string.format("%.3f", t)) end
			local total = 0
			for _, t in ipairs(times) do total += t end
			centralRoute = { pts = pts, str = table.concat(strs, ";"), times = table.concat(tstr, ","), kinds = table.concat(kinds, ","), total = total }
		end
		return cpos, centralRoute
		end
		local cpos, centralRoute = bigDuckRoute(0)
		local skyPos, skyRoute
		if skyModel then skyPos, skyRoute = bigDuckRoute(OFF) end
		-- (12-12 c) every lily pad that is NOT a usable spot (under the big duck, behind it) is hidden; the pads stay in the
		-- map for later. Usable spots only show a pad under a duck (showPad).
		do
			local usable = {}
			for _, idx in ipairs(slotOrder) do usable[idx] = true end
			for idx, pad in pairs(slotParts) do
				if not usable[idx] then pad.Transparency = 1; pad.CanCollide = false; pad:SetAttribute("Unused", true) end
			end
		end

		local collector = island.Lake.Collector
		local boxFolder = Instance.new("Folder"); boxFolder.Name = "BoxEggs"; boxFolder.Parent = runtime
		local machines = island:FindFirstChild("Machines")

		-- "front" of the island = from the lake towards the entrance (bridge side); ducks face it
		local lakeCenter = island:GetAttribute("LakeCenter")
		local toFront = (island.Markers.PlayerSpawn.Position - lakeCenter) * Vector3.new(1, 0, 1)

		plots[i] = {
			index = i,
			front = toFront.Unit,
			island = island,
			owner = nil,
			slotParts = slotParts,
			slotOrder = slotOrder,
			routes = routes,
			centralPos = cpos,          -- centre of the big duck's spot (on the water)
			centralRoute = centralRoute, -- its egg route (middle chute)
			centralModel = nil,
			nextCentralEgg = nil,
			duckModels = {},   -- [slotIndex] = Model
			nextEgg = {},      -- [slotIndex] = os.clock() time
			ducksFolder = ducksFolder,
			eggsFolder = eggsFolder,
			boxCenter = collector.Center.Position, -- box frame: boxRight / front, floor 1.5 below the centre
			boxRight = toFront.Unit:Cross(Vector3.yAxis),
			boxFolder = boxFolder,
			boxEggs = {},      -- [egg model] = true: physical eggs lying in the box
			inTransit = 0,     -- eggs still sliding down the chutes (they count against the box capacity)
			incubator = machines and machines:FindFirstChild("Incubator"),
			fusionMachine = machines and machines:FindFirstChild("FusionMachine"),
			processor = island:FindFirstChild("Processor"),
			spawn = island.Markers.PlayerSpawn,
			generation = 0,    -- bumps whenever the plot changes owner, so old eggs are ignored
		}
		-- (12-12 g) THE SKY POND: its own egg box (a "box" table with the same fields the egg / box code uses; everything
		-- else - owner, generation, folders - comes from the plot). Parked in ServerStorage until its owner buys it.
		if skyModel then
			local skyBox = Instance.new("Folder"); skyBox.Name = "SkyBoxEggs"; skyBox.Parent = runtime
			local col = skyModel.SkyLake.Collector
			plots[i].sky = setmetatable({
				isSky = true,
				model = skyModel,
				collector = col,
				boxCenter = col.Center.Position,
				boxFolder = skyBox,
				boxEggs = {},
				inTransit = 0,
				eggCount = 0,
			}, { __index = plots[i] })
			plots[i].skyCentralPos = skyPos
			plots[i].skyCentralRoute = skyRoute
			local park = game:GetService("ServerStorage"):FindFirstChild("SkyPonds") or Instance.new("Folder")
			park.Name = "SkyPonds"
			park.Parent = game:GetService("ServerStorage")
			skyModel.Parent = park
		end
	end
end

-- LILY PADS: every spot is open, but a lily pad only shows where a duck sits (spawnDuck / removeDuck)
local function showPad(plot, idx, on)
	local pad = plot.slotParts[idx]
	if not pad then return end
	pad.Transparency = on and 0 or 1
	pad:SetAttribute("Unlocked", true)
	pad:SetAttribute("HasDuck", on)
end
local function refreshSlotVisuals(plot, _unlocked)
	for _, idx in ipairs(plot.slotOrder) do showPad(plot, idx, plot.duckModels[idx] ~= nil) end
end

local function newCounts()
	return table.create(NUM_LEVELS, 0)
end

------------------------------------------------------------
-- Ducks and eggs
------------------------------------------------------------
local function removeDuck(plot, idx)
	local m = plot.duckModels[idx]
	if m then m:Destroy() end
	plot.duckModels[idx] = nil
	plot.nextEgg[idx] = nil
	showPad(plot, idx, false)
end

-- NAME TAG above a lake duck: its name in its own colours (Config.nameColors) and the tier, smaller, below
local TAG_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local function nameTag(m, level, bigValue) -- bigValue: the central duck (bigger tag + its egg value)
	local root = m.PrimaryPart
	if not root then return end
	local cf, sz = m:GetBoundingBox()
	local top = (cf.Position.Y + sz.Y / 2) - root.Position.Y
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	bb.Size = bigValue and UDim2.new(11, 0, 3.3, 0) or UDim2.new(7, 0, 2.1, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, top + (bigValue and 2 or 1.1), 0)
	bb.MaxDistance = bigValue and 140 or 75
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	local nm = Instance.new("TextLabel")
	nm.Name = "DuckName"
	nm.BackgroundTransparency = 1
	nm.Size = UDim2.fromScale(1, 0.64)
	nm.FontFace = TAG_FONT
	nm.TextScaled = true
	nm.TextColor3 = Color3.new(1, 1, 1)
	nm.Text = Config.Levels[level].name
	local g = Instance.new("UIGradient")
	g.Color = Config.nameColors(level)
	g.Rotation = 0
	g.Parent = nm
	local st = Instance.new("UIStroke")
	st.Thickness = 2.5
	st.Color = Color3.fromRGB(25, 18, 35)
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = nm
	nm.Parent = bb
	local tier = Instance.new("TextLabel")
	tier.Name = "Tier"
	tier.BackgroundTransparency = 1
	tier.AnchorPoint = Vector2.new(0.5, 0)
	tier.Position = UDim2.fromScale(0.5, 0.64)
	tier.Size = UDim2.fromScale(0.6, 0.34)
	tier.FontFace = TAG_FONT
	tier.TextScaled = true
	tier.TextColor3 = Color3.fromRGB(255, 255, 255)
	tier.Text = bigValue and ("BIG DUCK - Tier " .. level .. "  |  $" .. Config.format(bigValue) .. " per egg") or ("Tier " .. level)
	if bigValue then tier.Size = UDim2.fromScale(1, 0.3); tier.TextColor3 = Color3.fromRGB(255, 225, 90) end
	local st2 = st:Clone(); st2.Thickness = 2; st2.Parent = tier
	tier.Parent = bb
	bb.Parent = root
end

local function spawnDuck(plot, idx, level)
	removeDuck(plot, idx)
	local pad = plot.slotParts[idx]
	local m = DuckTemplate:Clone()
	m.Name = "Duck_Slot" .. idx
	-- (12-11) ATOMIC: the whole duck streams to the client in one piece. With the default mode its parts could arrive a
	-- few at a time; the client moves the duck (wander / hop) with PivotTo, so parts that arrived later stayed behind
	-- at the old spot = a "broken" duck with eyes / clothes out of place (mostly right after buying a duck)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Config.paintDuck(m, level)
	DuckOutfits.dress(m, Config.Levels[level].outfit) -- the same outfits as the gallery ducks
	m:ScaleTo(Config.scaleFor(level))
	DuckFX.applyDuck(m, level)
	local home = Vector3.new(pad.Position.X, pad.Position.Y + pad.Size.X / 2, pad.Position.Z)
	-- every duck faces the front of the island (entrance / viewing side), all exactly aligned
	m:PivotTo(CFrame.lookAt(home, home + plot.front))
	m:SetAttribute("IsDuck", true)
	m:SetAttribute("Level", level)
	m:SetAttribute("DuckName", Config.Levels[level].name)
	m:SetAttribute("SlotIndex", idx)
	m:SetAttribute("Home", home)
	m:SetAttribute("Wander", 0.35) -- (how far a duck may drift from its slot centre: client animation)
	m:SetAttribute("Yaw", math.atan2(-plot.front.X, -plot.front.Z)) -- (the client turns the duck with this)
	nameTag(m, level)
	m.Parent = plot.ducksFolder
	plot.duckModels[idx] = m
	showPad(plot, idx, true)
	plot.nextEgg[idx] = os.clock() + math.random() * Config.Levels[level].eggInterval
	return m
end

-- THE BIG CENTRAL DUCK (REWORK 12-12): one per lake, always there (data.central). It stands on the 2 x 2 spots in the
-- middle and lays BIG eggs (worth data.central.value coins each, every 8 s) into the middle chute in front of it.
local function spawnCentral(plot, data, sky)
	-- (12-12 g) sky = the SKY POND's big duck: same tier and value as the main one, on the platform above
	local key = sky and "skyCentralModel" or "centralModel"
	if plot[key] then plot[key]:Destroy() end
	plot[key] = nil
	if sky then plot.nextSkyEgg = nil else plot.nextCentralEgg = nil end
	if not sky and plot.sky then spawnCentral(plot, (data and Lake.skyOwned(data)) and data or nil, true) end
	if not data or type(data.central) ~= "table" then return nil end
	local level = data.central.tier
	local m = DuckTemplate:Clone()
	m.Name = sky and "SkyCentralDuck" or "CentralDuck"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Config.paintDuck(m, level)
	DuckOutfits.dress(m, Config.Levels[level].outfit)
	m:ScaleTo(Config.CENTRAL_SCALE)
	DuckFX.applyDuck(m, level)
	local pad = plot.slotParts[Config.CENTRAL_PADS[1] + (sky and Config.SKY_SLOT_OFFSET or 0)]
	local cp = sky and plot.skyCentralPos or plot.centralPos
	local home = Vector3.new(cp.X, pad.Position.Y + pad.Size.X / 2, cp.Z)
	m:PivotTo(CFrame.lookAt(home, home + plot.front))
	m:SetAttribute("IsDuck", true)
	m:SetAttribute("Central", true)
	m:SetAttribute("Level", level)
	m:SetAttribute("DuckName", Config.Levels[level].name)
	m:SetAttribute("SlotIndex", 0)
	m:SetAttribute("Home", home)
	m:SetAttribute("Wander", 0.12)
	m:SetAttribute("Yaw", math.atan2(-plot.front.X, -plot.front.Z))
	nameTag(m, level, data.central.value)
	m.Parent = plot.ducksFolder
	plot[key] = m
	if sky then plot.nextSkyEgg = os.clock() + 1 + math.random() else plot.nextCentralEgg = os.clock() + 1 + math.random() end
	return m
end

local pushState -- forward declarations
local procVals -- (coins still in the tower for every queue entry; defined below)
local notify
local trySpawnCrate, clearCrates, attachCrateBack -- mystery crate drops (defined below)
local refreshIncubator, showIncubator -- incubator (defined below)

------------------------------------------------------------
-- Physical eggs in the box
------------------------------------------------------------
local BOX_LIMIT_X, BOX_LIMIT_Z = 7.7, 4.4 -- an egg found outside this is put back into the box
-- low friction (and a high friction weight so the egg's value wins against the wooden floor): eggs
-- slide across the whole box and push each other around instead of sticking at the slot
local EGG_PHYSICS = PhysicalProperties.new(0.8, 0.12, 0.08, 50, 1)
local EGG_DECEL = 0.13 * workspace.Gravity -- how fast a sliding egg slows down (studs/s^2)
local ENTRY_BACK = 3.3   -- the outlet slot is in the back wall: entry point 3.3 behind the box centre
local EGG_REST = -0.66   -- egg centre height on the box floor (floor is 1.5 below the box centre)
-- box eggs collide with the invisible egg guards on the low box walls (players don't)
local PhysicsService = game:GetService("PhysicsService")
for _, g in ipairs({ "BoxEgg", "EggGuard" }) do
	if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end
end
PhysicsService:CollisionGroupSetCollidable("EggGuard", "Default", false)
PhysicsService:CollisionGroupSetCollidable("EggGuard", "EggGuard", false)
PhysicsService:CollisionGroupSetCollidable("EggGuard", "BoxEgg", true)
local BOX_IN_X, BOX_IN_Z = 6.3, 3.3 -- where an egg may come to rest (inner walls ~ x 7.2, z 3.9)
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Include

local function wake(egg, push)
	local shell = egg.PrimaryPart
	if not shell then return end
	shell.Anchored = false
	egg:SetAttribute("Still", 0)
	pcall(function() shell:SetNetworkOwner(nil) end)
	if push then shell.AssemblyLinearVelocity = push end
end

-- an egg that rests on top of a collected one must fall again: wake the eggs around/above a position
local function wakeEggsNear(plot, pos)
	for e in pairs(plot.boxEggs) do
		local shell = e.Parent and e.PrimaryPart
		if shell and shell.Anchored then
			local d = e:GetPivot().Position - pos
			if d.Magnitude < 2.8 and d.Y > -0.3 then wake(e) end
		end
	end
end

-- Eggs lying near the slot are pushed forwards (they make room for the new egg) and the eggs
-- around them are woken up too, so they can be pushed further. Only eggs near the slot move.
local function makeRoomAtSlot(plot, entry)
	for e in pairs(plot.boxEggs) do
		local shell = e.Parent and e.PrimaryPart
		if shell then
			local d = (e:GetPivot().Position - entry) * Vector3.new(1, 0, 1)
			if d.Magnitude < 2.6 then
				local side = plot.boxRight * (d:Dot(plot.boxRight) + (math.random() - 0.5) * 1.5)
				wake(e, plot.front * (3 + math.random() * 2.5) + side * 1.5)
			elseif d.Magnitude < 6 and shell.Anchored then
				wake(e)
			end
		end
	end
end

-- the entry point just inside the outlet slot; if eggs still lie there, the egg comes in a bit higher
-- (on top of them) and slides down off them
local function entrySpot(plot)
	boxParams.FilterDescendantsInstances = { plot.boxFolder }
	local base = plot.boxCenter - plot.front * ENTRY_BACK + Vector3.new(0, EGG_REST, 0)
	local pos = base
	for k = 0, 2 do
		pos = base + Vector3.new(0, k * 1.45, 0) + plot.boxRight * (math.random() - 0.5) * 0.8
		if #workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(1.3, 1.55, 1.3), boxParams) == 0 then break end
	end
	return pos
end

-- The egg comes out of the outlet slot and slides into the box towards a random spot (anywhere in
-- the box), with a small variation of speed and spin; from then on only gravity and collisions act,
-- so it bumps into the other eggs and pushes them.
local function dropInBox(plot, egg)
	local shell = egg.PrimaryPart
	local entry = plot.boxCenter - plot.front * ENTRY_BACK + Vector3.new(0, EGG_REST, 0)
	makeRoomAtSlot(plot, entry)
	local pos = entrySpot(plot)
	-- a golden egg is bigger: its centre must start higher or its bottom would be inside the box floor
	if egg:GetAttribute("Rare") then pos += Vector3.new(0, (-1.5 - EGG_REST) * (Config.RARE_EGG_SCALE - 1) * -1 + 0.08, 0) end
	local target = plot.boxCenter + plot.boxRight * ((math.random() * 2 - 1) * (BOX_IN_X + (plot.boxExtra or 0)))
		+ plot.front * (-1.6 + math.random() * (BOX_IN_Z + 1.6))
	local flat = (target - pos) * Vector3.new(1, 0, 1)
	local dir = flat.Magnitude > 0.1 and flat.Unit or plot.front
	local speed = math.clamp(math.sqrt(2 * EGG_DECEL * flat.Magnitude) * (0.9 + math.random() * 0.25), 4, 22)
	shell.Anchored = false
	egg:PivotTo(CFrame.lookAt(pos, pos + dir) * CFrame.Angles((math.random() - 0.5) * 0.3, (math.random() - 0.5) * 0.8, (math.random() - 0.5) * 0.3))
	shell.AssemblyLinearVelocity = dir * speed + Vector3.new(0, 1 + math.random() * 1.5, 0)
	shell.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
	egg:SetAttribute("Still", 0)
	pcall(function() shell:SetNetworkOwner(nil) end)
end

-- Collects ONE egg of the player's own box into their inventory (per egg type). Runs without yielding
-- and marks the egg first, so the same egg can never be collected twice.
local function takeBoxEgg(player, egg)
	local sess = sessions[player]
	if not sess or not egg.Parent or egg:GetAttribute("Collected") then return false end
	-- only eggs of this player's own box (12-12 g: or of their Sky Pond's box)
	local plot = (sess.plot.boxEggs[egg] and sess.plot) or (sess.plot.sky and sess.plot.sky.boxEggs[egg] and sess.plot.sky) or nil
	if not plot then return false end
	egg:SetAttribute("Collected", true)
	plot.boxEggs[egg] = nil
	sess.data.eggsCollected = (sess.data.eggsCollected or 0) + 1
	local lvl = egg:GetAttribute("Level")
	local rare = egg:GetAttribute("Rare") == true
	-- golden egg multiplier x the BIG duck's egg multiplier (its egg value / the normal egg of its tier)
	local mult = (rare and (tonumber(egg:GetAttribute("RareMult")) or 2) or 1) * (tonumber(egg:GetAttribute("BigMult")) or 1)
	local pos = egg:GetPivot().Position
	local color = egg:GetAttribute("MainColor")
	egg:Destroy()
	wakeEggsNear(plot, pos)
	-- a golden egg counts as ONE egg; its extra value (mult - 1) is kept per egg type in carriedBonus
	local value = Config.Levels[lvl].eggValue * mult
	local st = plot.isSky and sess.sky or sess
	st.storedCount -= 1
	st.storedValue -= value
	st.storedByLevel[lvl] -= 1
	sess.carriedCount += 1
	sess.carriedValue += value
	sess.carriedByLevel[lvl] += 1
	sess.carriedBonus = sess.carriedBonus or newCounts()
	sess.carriedBonus[lvl] += mult - 1
	guideAdvance(player, 2)
	-- GOLDEN FEATHERS: rolled here on the server only (the client never decides or reports a reward)
	local d = sess.data
	local gotFeather
	local today = Config.dayIndex()
	if d.featherDay ~= today then d.featherDay = today; d.feathersToday = 0 end
	if d.feathersToday >= Config.FEATHERS_PER_DAY then
		-- daily limit reached: no feathers (and no Golden Luck progress) until tomorrow
	else
		-- one feather every FEATHER_EGGS_MAX eggs at most, at a random egg of that range (+ Golden Luck upgrade chance)
		d.featherLuck += 1
		if d.featherLuck >= (d.featherTarget or Config.FEATHER_EGGS_MAX) or math.random() < upValue(sess, "GoldenLuck") then
			local add = math.min(Config.FEATHERS_PER_REWARD, Config.FEATHERS_PER_DAY - d.feathersToday)
			-- (12-13) FEATHER BOOST: x1 .. x3 per drop (the fraction as a chance: x1.4 = 1 feather, 40% of the time 2);
			-- the daily limit counts the drops, before the boost
			local fb = upValue(sess, "FeatherBoost") or 1
			local got = add * math.floor(fb) + ((math.random() < fb - math.floor(fb)) and add or 0)
			d.feathers += got
			d.feathersToday += add
			d.featherLuck = 0
			d.featherTarget = math.random(1, Config.FEATHER_EGGS_MAX)
			gotFeather = true
		end
	end

	pushState(player)
	-- the client shows "+value" rising from the egg basket, in the egg's colour (gold + multiplier for a golden egg)
	Remotes.EggCollected:FireClient(player, (rare and "GOLDEN " or "") .. (egg:GetAttribute("BigMult") and "BIG " or "") .. Config.Levels[lvl].eggName, sess.carriedByLevel[lvl], pos, value, mult, typeof(color) == "Color3" and color or nil)
	if gotFeather then notify(player, "+" .. Config.FEATHERS_PER_REWARD .. " Golden Feather!", "good") end
	return true, gotFeather
end

-- a character touched an egg in the box
local function onBoxEggTouched(plot, egg, hit)
	if egg:GetAttribute("Collected") or not egg.Parent then return end
	local char = hit and hit.Parent
	local player = char and (Players:GetPlayerFromCharacter(char) or Players:GetPlayerFromCharacter(char.Parent))
	local sess = player and sessions[player]
	if not sess then return end
	if plot.owner ~= player then return end -- (12-13: no message; the client shows "This is not your island!" once)
	takeBoxEgg(player, egg)
end

-- The client detects its own character touching eggs instantly (no server touch delay, even on a
-- big pile) and asks for them here. The server checks everything: only eggs of the player's own
-- box, and only when the character is really next to the egg.
Remotes.CollectEgg.OnServerEvent:Connect(function(player, egg)
	local sess = sessions[player]
	if not sess or typeof(egg) ~= "Instance" or not (sess.plot.boxEggs[egg] or (sess.plot.sky and sess.plot.sky.boxEggs[egg])) then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - egg:GetPivot().Position).Magnitude > 7 then return end
	takeBoxEgg(player, egg)
end)

-- builds a physical egg (one welded assembly; only shell + caps collide) and drops it into the box
-- golden sparkle on a rare egg (chute or box)
local function rareFX(egg)
	local shell = egg.PrimaryPart
	if not shell then return end
	local e = Instance.new("ParticleEmitter")
	e.Name = "RareFX"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 190, 40))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.5, 0)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 10
	e.Parent = shell
end

-- the egg's own colour (its biggest visible part), for the "+value" popup
local function mainColor(egg)
	local best, vol = nil, -1
	for _, p in ipairs(egg:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.5 then
			local v = p.Size.X * p.Size.Y * p.Size.Z
			if v > vol then best, vol = p.Color, v end
		end
	end
	return best
end
-- GOLDEN EGG: every visible part turns gold (dark parts dark gold, light parts light gold: the design stays readable)
local function goldify(egg)
	local GOLD_DARK, GOLD_LIGHT = Color3.fromRGB(185, 115, 10), Color3.fromRGB(255, 232, 110)
	for _, p in ipairs(egg:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local c = p.Color
			local l = math.clamp(0.3 * c.R + 0.59 * c.G + 0.11 * c.B, 0, 1)
			p.Color = GOLD_DARK:Lerp(GOLD_LIGHT, 0.25 + 0.75 * l)
			if p.Material == Enum.Material.Neon then p.Material = Enum.Material.SmoothPlastic end
			p.Reflectance = 0.12
		end
	end
	egg:SetAttribute("MainColor", Color3.fromRGB(255, 205, 40))
end
-- rare = nil / false (normal egg), true (old callers: x2) or the golden egg's multiplier
-- bigMult = nil or the BIG central duck's egg multiplier (a bigger egg, worth that many normal eggs)
local function makeBoxEgg(plot, level, rare, bigMult)
	local mult = (rare == true and 2) or tonumber(rare)
	rare = mult ~= nil
	local egg = EggModels.build(Config.Levels[level].egg, nil, Config.BOX_EGG_SCALE * (rare and Config.RARE_EGG_SCALE or 1) * (bigMult and 1.2 or 1))
	egg.Name = "BoxEgg"
	egg:SetAttribute("Level", level)
	egg:SetAttribute("MainColor", mainColor(egg))
	if rare then egg:SetAttribute("Rare", true); egg:SetAttribute("RareMult", mult); rareFX(egg) end
	if bigMult then egg:SetAttribute("BigMult", bigMult) end
	egg:SetAttribute("EggName", Config.Levels[level].eggName)
	local shell = egg.PrimaryPart
	for _, p in ipairs(egg:GetDescendants()) do
		if p:IsA("BasePart") then
			local solid = p.Name == "Shell" or p.Name == "CapTop" or p.Name == "CapBottom"
			p.Anchored = false
			p.CollisionGroup = "BoxEgg"
			p.CanCollide = solid
			p.CanTouch = solid
			p.CanQuery = solid
			p.Massless = not solid
			if solid then
				p.CustomPhysicalProperties = EGG_PHYSICS
				p.Touched:Connect(function(hit) onBoxEggTouched(plot, egg, hit) end)
			end
			if p ~= shell then
				local w = Instance.new("WeldConstraint"); w.Part0 = shell; w.Part1 = p; w.Parent = p
			end
		end
	end
	DuckFX.applyEgg(egg, level)
	if rare then goldify(egg) end
	egg.Parent = plot.boxFolder
	dropInBox(plot, egg) -- simulated by the server (network owner nil): stable for everyone
	plot.boxEggs[egg] = true
	return egg
end

-- Runs every 0.5 s: an egg that has been still for 1.5 s is anchored (no more physics cost; it can
-- still be collected by touching it). An egg that somehow left the box is put back in through the slot.
local function keepEggsInBox(plot)
	for egg in pairs(plot.boxEggs) do
		local shell = egg.Parent and egg.PrimaryPart
		if not shell then
			plot.boxEggs[egg] = nil
		elseif not shell.Anchored then
			local rel = egg:GetPivot().Position - plot.boxCenter
			if math.abs(rel:Dot(plot.boxRight)) > BOX_LIMIT_X + (plot.boxExtra or 0) or math.abs(rel:Dot(plot.front)) > BOX_LIMIT_Z or rel.Y < -2.5 or rel.Y > 6 then
				dropInBox(plot, egg)
			elseif shell.AssemblyLinearVelocity.Magnitude < 0.25 and shell.AssemblyAngularVelocity.Magnitude < 0.6 then
				local still = (egg:GetAttribute("Still") or 0) + 1
				egg:SetAttribute("Still", still)
				if still >= 3 then shell.Anchored = true end
			else
				egg:SetAttribute("Still", 0)
			end
		end
	end
end

-- ducks only lay while the box has room (eggs on their way count too)
local function canLay(sess, sky)
	if sky then -- (12-12 g) the Sky Pond's ducks fill the Sky Pond's own box
		local box = sess.plot.sky
		return box ~= nil and sess.sky.storedCount + box.inTransit < (sess.skyCapacity or Config.BOX_CAPACITY)
	end
	return sess.storedCount + sess.plot.inTransit < sess.boxCapacity
end

-- Every egg is credited exactly once, to the plot owner at the moment it was laid (generation check),
-- and appears in the box as a physical egg.
local function creditEgg(plot, gen, level, rare, bigMult) -- rare = nil or the golden egg's multiplier; bigMult = the big duck's
	if plot.generation ~= gen or not plot.owner then return end
	local sess = sessions[plot.owner]
	if not sess then return end
	local st = plot.isSky and sess.sky or sess -- (12-12 g: the Sky Pond's box)
	st.storedCount += 1
	st.storedValue += Config.Levels[level].eggValue * ((rare == true and 2) or tonumber(rare) or 1) * (bigMult or 1)
	st.storedByLevel[level] += 1
	makeBoxEgg(plot, level, rare, bigMult)
	pushState(plot.owner)
end

------------------------------------------------------------
-- Incubator visuals
------------------------------------------------------------

local function setIncubatorStatus(plot, text)
	local inc = plot.incubator
	if not inc then return end
	local bb = inc.StatusAnchor:FindFirstChild("Status")
	bb.Enabled = text ~= nil
	if text then bb.TextLabel.Text = text end
end

-- (the incubator is decorative for now: its glass chamber stays empty)
local function resetIncubator(plot)
	local inc = plot.incubator
	if not inc then return end
	local old = inc:FindFirstChild("IncubatorEgg")
	if old then old:Destroy() end
	setIncubatorStatus(plot, nil)
end

-- A duck lays one egg of its own type. Physical eggs are limited per lake: above
-- Config.MAX_EGGS_IN_CHUTES the egg is only counted (it arrives in the box after the same time).
local function spawnEgg(plot, idx, level, bigMult) -- idx "central" = the big duck (bigMult = its egg multiplier), "sky" = the Sky Pond's
	local route = (idx == "central" and plot.centralRoute) or (idx == "sky" and plot.skyCentralRoute) or plot.routes[idx]
	if not route or #route.pts < 2 then return end
	local gen = plot.generation
	-- (12-12 g) eggs of the Sky Pond go to its own box
	local box = (idx == "sky" or (type(idx) == "number" and idx > Config.SKY_SLOT_OFFSET)) and plot.sky or plot
	box.inTransit += 1
	-- the duck does a little hop as the egg pops out (drawn by the client from this time stamp)
	local dm = (idx == "central" and plot.centralModel) or (idx == "sky" and plot.skyCentralModel) or plot.duckModels[idx]
	if dm then dm:SetAttribute("Laid", workspace:GetServerTimeNow()) end
	-- GOLDEN EGG: Config.rareChance (10 %) + the Golden Egg Chance upgrade, with its own multiplier 1.1 .. 2.0
	local ownerSess = plot.owner and sessions[plot.owner]
	local chance = Config.rareChance(level) + (ownerSess and Config.RARE_EGG_CHANCE == nil and upValue(ownerSess, "GoldenEggChance") or 0)
	local rare = (math.random() < chance) and Config.rollRareMult() or nil
	local egg
	if box.eggCount < Config.MAX_EGGS_IN_CHUTES then
		egg = EggModels.build(Config.Levels[level].egg, CFrame.new(route.pts[1]), Config.EGG_SCALE * (rare and Config.RARE_EGG_SCALE or 1) * (bigMult and Config.BIG_EGG_SCALE or 1))
		if bigMult then egg:SetAttribute("BigMult", bigMult); egg:SetAttribute("Lift", rare and -0.9 or -0.4) end
		if rare then
			egg:SetAttribute("Rare", true)
			egg:SetAttribute("RareMult", rare)
			if not bigMult then egg:SetAttribute("Lift", -0.5) end -- (bigger egg: its centre sits higher on the chute floor)
			rareFX(egg)
		end
		egg:SetAttribute("Level", level)
		egg:SetAttribute("EggName", Config.Levels[level].eggName)
		DuckFX.applyEgg(egg, level)
		if rare then goldify(egg) end
		egg:SetAttribute("Route", route.str)
		egg:SetAttribute("Times", route.times)
		egg:SetAttribute("Kinds", route.kinds)
		egg:SetAttribute("Start", workspace:GetServerTimeNow())
		egg.Parent = plot.eggsFolder
		box.eggCount += 1
	end
	task.delay(route.total, function()
		if egg then
			-- eggs already removed by a lake reset (Parent == nil) were already taken off the count
			if egg.Parent then box.eggCount = math.max(0, box.eggCount - 1) end
			egg:Destroy()
		end
		if plot.generation == gen then box.inTransit = math.max(0, box.inTransit - 1) end
		creditEgg(box, gen, level, rare, bigMult)
	end)
end

local function rebuildPlot(plot, data)
	for idx in pairs(plot.duckModels) do removeDuck(plot, idx) end
	plot.eggsFolder:ClearAllChildren()
	plot.eggCount = 0
	plot.inTransit = 0
	plot.boxFolder:ClearAllChildren()
	plot.boxEggs = {}
	if clearCrates then clearCrates(plot) end
	if showIncubator then showIncubator(plot, data) end
	resetIncubator(plot)
	Lake.showSky(plot, data) -- (12-12 g) the Sky Pond only shows for an owner who bought it
	spawnCentral(plot, data) -- (nil data: removes it)
	if not data then
		resizeBox(plot, 0)
		refreshSlotVisuals(plot, Config.START_SLOTS)
		refreshButtons(plot, nil)
		refreshMachinePads(plot, nil)
		return
	end
	refreshSlotVisuals(plot, data.unlocked)
	for idx = 1, MAX_SLOTS do
		if data.slots[idx] > 0 then spawnDuck(plot, idx, data.slots[idx]) end
	end
end

-- (REWORK 12-12) the usable spots as a set; ducks saved on any other spot (old saves) are moved to free usable spots
local function moveStrayDucks(plot, data)
	local set = {}
	local open = math.min(#plot.slotOrder, data.unlocked or Config.lakeSlots(data.rebirths))
	for k = 1, open do set[plot.slotOrder[k]] = true end
	local strays = {}
	for idx = 1, MAX_SLOTS do
		if not set[idx] and data.slots[idx] > 0 then table.insert(strays, data.slots[idx]); data.slots[idx] = 0 end
	end
	table.sort(strays, function(a, b) return a > b end)
	for _, lvl in ipairs(strays) do
		for k = 1, open do
			local idx = plot.slotOrder[k]
			if data.slots[idx] == 0 then data.slots[idx] = lvl; break end
		end
	end
end

-- first empty unlocked slot, in unlock order
local function firstFreeSlot(plot, data)
	for k = 1, data.unlocked do
		local idx = plot.slotOrder[k]
		if idx and data.slots[idx] == 0 then return idx end
	end
	return nil
end

-- Closes the gaps and SORTS the lake: all ducks move to the first spots in fill order (front row,
-- left to right), the highest tier first, so the best duck is always front row, far left and ducks
-- of the same tier stand side by side. Called after every new duck (crate, buy, daily, fusion).
-- Only ducks that change spot are moved.
local function compactLake(plot, data)
	local levels = {}
	for k = 1, data.unlocked do
		local lvl = data.slots[plot.slotOrder[k]]
		if lvl > 0 then table.insert(levels, lvl) end
	end
	table.sort(levels, function(a, b) return a > b end)
	for k = 1, data.unlocked do
		local idx = plot.slotOrder[k]
		local want = levels[k] or 0
		if data.slots[idx] ~= want then
			data.slots[idx] = want
			if want > 0 then spawnDuck(plot, idx, want) else removeDuck(plot, idx) end
		end
	end
end

------------------------------------------------------------
-- Player state -> attributes (for a future UI)
------------------------------------------------------------
local function duckCount(data)
	local n = 0
	for i = 1, MAX_SLOTS do if data.slots[i] > 0 then n += 1 end end
	return n
end

local function incomePerSecond(data)
	local s = 0
	local prod = Config.upgradeValue("ProductionSpeed", data.upgrades and data.upgrades.ProductionSpeed)
	for i = 1, MAX_SLOTS do
		local lvl = data.slots[i]
		if lvl > 0 then s += Config.Levels[lvl].eggValue / Config.Levels[lvl].eggInterval * prod end
	end
	if type(data.central) == "table" then s += data.central.value / Config.DUCK_EGG_INTERVAL * prod * (Lake.skyOwned(data) and 2 or 1) end -- (the big duck; 12-12 g: x2 with the Sky Pond's)
	return s
end
-- (REWORK 12-12) the big duck's egg multiplier: its egg value / the normal egg of its tier
local function centralMult(data)
	local c = data.central
	return c.value / Config.Levels[c.tier].eggValue
end
-- ECON 12-03: what the island REALLY turns into coins per second (before the coin multipliers): the eggs' value
-- (x Egg Value, x2 EGGS) but never more than the Egg Processor moves. Reward coins and offline earnings use this, so
-- they can't skip the processor any more (before: raw egg income, 1e18/s against a 1e5/s processor).
local function processedIncome(sess)
	local d = sess.data
	return math.min(incomePerSecond(d) * upValue(sess, "EggValue") * eggBoost(sess), procRate(sess))
end
-- OFFLINE EARNINGS for `secs` seconds away (already clamped to OFFLINE_MAX_SECONDS): the cash machine keeps filling
-- while you are away - processed income x Offline Earnings (25% .. 75%), at most the Cash Storage, then x the Rebirth
-- multiplier. (ECON 12-03, before: raw egg income x 50% .. 150%, no processor, no storage: away paid more than playing.)
local function offlineGain(sess, secs)
	local d = sess.data
	return math.floor(math.min(secs * processedIncome(sess) * Config.upgradeValue("OfflineEarnings", d.upgrades.OfflineEarnings), cashCap(sess)) * rebirthMult(sess))
end
-- eggs the ducks laid while away (the same share / storage limit as the coins), for the WELCOME BACK window
-- OFFLINE EGGS (12-09: away you get EGGS, not coins): what each duck laid while away x Offline Earnings (25% .. 75%),
-- limited like before by the Cash Storage (the value of the eggs), max OFFLINE_MAX_SECONDS. Returns total, byLevel.
offlineEggs = function(sess, secs)
	local d = sess.data
	local rate = Config.upgradeValue("OfflineEarnings", d.upgrades.OfflineEarnings)
	local raw = secs * processedIncome(sess) * rate
	local share = raw > 0 and math.min(1, cashCap(sess) / raw) or 0
	local byLevel, total = {}, 0
	for i = 1, MAX_SLOTS do
		local lvl = d.slots[i]
		if lvl > 0 then byLevel[lvl] = (byLevel[lvl] or 0) + secs / layInterval(sess, lvl) * rate * share end
	end
	-- the big duck: its eggs count as that many normal eggs of its tier (same worth)
	if type(d.central) == "table" then
		local ct = d.central.tier
		byLevel[ct] = (byLevel[ct] or 0) + secs / layInterval(sess, ct) * rate * share * centralMult(d) * (Lake.skyOwned(d) and 2 or 1) -- (12-12 g: + the Sky Pond's)
	end
	for lvl, n in pairs(byLevel) do
		byLevel[lvl] = math.floor(n)
		total += byLevel[lvl]
		if byLevel[lvl] <= 0 then byLevel[lvl] = nil end
	end
	return total, byLevel
end

-- Egg Processor state -> attributes on the island's machine (its screen and conveyor animation are
-- drawn by the clients from these). sess nil = nobody owns the island.
local function procSync(plot, sess)
	local m = plot.processor
	if not m then return end
	-- The client draws everything from this snapshot taken at SyncTime: from then on the tower loses Rate
	-- coins per second and the cash machine gains them (until the tower is empty or the cash machine full).
	local q = sess and sess.procQueue or {}
	local vals = sess and procVals(sess) or {}
	local tower = 0
	for k = 1, #vals do tower += vals[k] end
	m:SetAttribute("Queue", #q)
	m:SetAttribute("Capacity", sess and sess.procCapacity or Config.PROCESSOR_CAPACITY)
	m:SetAttribute("TowerCoins", tower)                              -- coins still on the tower board
	m:SetAttribute("Ready", sess and sess.procReady or 0)            -- coins in the cash machine
	m:SetAttribute("Rate", sess and procRate(sess) or 0)             -- coins per second (Processor Speed upgrade only)
	m:SetAttribute("SyncTime", sess and sess.procLast or 0)
	m:SetAttribute("Level", q[1] or 0)                               -- egg riding the belt
	m:SetAttribute("EntryLeft", vals[1] or 0)
	m:SetAttribute("EntryTotal", sess and q[1] and math.max(vals[1], tonumber(sess.procTotals and sess.procTotals[1]) or 0) or 0)
	m:SetAttribute("EntryId", sess and sess.procEntryId or 0)
	m:SetAttribute("Boost", sess and eggBoost(sess) or 1)            -- x2 EGGS (applied when depositing)
	m:SetAttribute("Mult", sess and cashMult(sess) or 1)             -- coin multiplier (applied by COLLECT)
	local cap = sess and cashCap(sess) or 0
	m:SetAttribute("CashCap", cap)
	m:SetAttribute("Full", sess ~= nil and #q > 0 and sess.procReady >= cap - 1e-6)
end

-- FRONT BUTTONS (BUY x N / AUTO COLLECT / TRANSFORM): the server writes each pad's text and its colour
-- (attribute BaseColor; Blocked = the press can't succeed; Disabled = not interactive; State for tests).
-- The client only draws the pressed look on top of that colour.
local BTN_GREEN, BTN_RED = Color3.fromRGB(45, 160, 75), Color3.fromRGB(205, 50, 50)
local BTN_GOLD, BTN_GREY = Color3.fromRGB(235, 160, 30), Color3.fromRGB(125, 125, 135)
-- ROBUX prices of the game passes / products (Config.ROBUX + the x2 EGGS pass), fetched once; robuxTag(key) -> "<robux icon> 49"
local robuxPrice = {}
local ROBUX_IDS = {
	AutoCollectPass = { Config.ROBUX.AutoCollectPass, Enum.InfoType.GamePass },
	FinishProcessorProduct = { Config.ROBUX.FinishProcessorProduct, Enum.InfoType.Product },
	FinishIncubatorProduct = { Config.ROBUX.FinishIncubatorProduct, Enum.InfoType.Product },
	X2EggsPass = { Config.DEPOSIT_X2.gamePassId, Enum.InfoType.GamePass },
	X2CashPass = { Config.X2_CASH.gamePassId, Enum.InfoType.GamePass },
	AutoCoinsPass = { Config.shopId("AutoCoins"), Enum.InfoType.GamePass },         -- (12-13)
	AutoTransformPass = { Config.shopId("AutoTransform"), Enum.InfoType.GamePass },
	BuyMaxPass = { Config.shopId("BuyMax"), Enum.InfoType.GamePass },
}
for key, v in pairs(ROBUX_IDS) do
	if v[1] > 0 then
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, v[1], v[2])
			if ok and info and info.PriceInRobux then robuxPrice[key] = info.PriceInRobux end
		end)
	end
end
local function robuxTag(key)
	local p = robuxPrice[key]
	return p and ("\u{E002} " .. p) or nil
end
local function shortName(level) return string.upper((Config.Levels[level].name:gsub(" Duck$", ""))) end
-- The text of every floor button floats ABOVE it (like the shop's "Deposit Eggs" sign), not on it:
-- a button that still has its old SurfaceGui gets a sign in the same style instead.
local SIGN_TEXT, SIGN_EDGE = Color3.fromRGB(255, 240, 215), Color3.fromRGB(70, 45, 25)
local function padSign(pad)
	local old
	for _, c in ipairs(pad:GetChildren()) do
		if c:IsA("SurfaceGui") and c.Name ~= "DepositAura" then old = c; break end -- (the Deposit Eggs glow is not a sign)
	end
	if not old then return end
	old:Destroy()
	local bb = Instance.new("BillboardGui")
	bb.Name = "Title"
	bb.Size = UDim2.new(math.max(3.9, pad.Size.X * 1.05), 0, 3.4, 0) -- (no wider than the button: neighbours stand 5.9 studs apart)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	bb.MaxDistance = 90
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	t.TextColor3 = SIGN_TEXT
	t.TextScaled = true
	t.Text = ""
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = SIGN_EDGE
	st.Parent = t
	t.Parent = bb
	bb.Parent = pad
end
local function padLabels(pad)
	padSign(pad)
	local sg = pad:FindFirstChildOfClass("BillboardGui")
	if not sg then
		for _, c in ipairs(pad:GetChildren()) do if c:IsA("SurfaceGui") and c.Name ~= "DepositAura" then sg = c; break end end
	end
	local title = sg and sg:FindFirstChild("TextLabel")
	if not title then return nil end
	local info = sg:FindFirstChild("Info")
	if not info then
		info = title:Clone()
		info.Name = "Info"
		info.TextWrapped = true
		info.Parent = sg
		title.Size = UDim2.fromScale(1, 0.48)
		title.Position = UDim2.fromScale(0, 0.02)
		title.TextYAlignment = Enum.TextYAlignment.Bottom
		info.Size = UDim2.fromScale(1, 0.5)
		info.Position = UDim2.fromScale(0, 0.5)
		info.TextYAlignment = Enum.TextYAlignment.Top
		if sg:IsA("BillboardGui") then title.TextScaled = true; info.TextScaled = true end
	end
	return title, info
end
-- (REWORK 12-12) MERGE makes ducks up to the central duck's tier only: 3 ducks of a tier BELOW it can merge
local function canMergeLevel(d, lvl)
	return Config.canFuseLevel(lvl) and lvl < (d.central and d.central.tier or 1)
end
-- ducks in the lake that count for the TRANSFORM (the central tier or better)
local function transformCount(d, plot)
	local n = 0
	for k = 1, d.unlocked do
		local lvl = d.slots[plot.slotOrder[k] ]
		if lvl > 0 and lvl >= d.central.tier then n += 1 end
	end
	return n
end
-- true when the lake has 3 identical ducks that can be fused (MERGE button state + batch purchases)
local function anyFusion(d, plot)
	local counts = {}
	for k = 1, d.unlocked do
		local lvl = d.slots[plot.slotOrder[k] ]
		if lvl > 0 and canMergeLevel(d, lvl) then
			counts[lvl] = (counts[lvl] or 0) + 1
			if counts[lvl] >= Config.FUSE_COUNT then return true end
		end
	end
	return false
end

local function setPad(pad, titleText, titleSize, infoText, infoSize, color, blocked, disabled, state)
	if not pad then return end
	local title, info = padLabels(pad)
	if title then
		if title.Text ~= titleText then title.Text = titleText end
		if title.TextSize ~= titleSize then title.TextSize = titleSize end
		if info.Text ~= infoText then info.Text = infoText end
		if info.TextSize ~= infoSize then info.TextSize = infoSize end
		local sg = title.Parent
		if sg and sg:IsA("BillboardGui") then
			-- floating sign: a price ("$...") is the big green line under a smaller description (like "Buy 5 Ninjas / $155");
			-- without a second line the title uses the whole sign
			local price = infoText:sub(1, 1) == "$"
			if infoText == "" then
				title.Size = UDim2.fromScale(1, 0.8); title.Position = UDim2.fromScale(0, 0.1)
			elseif price then
				title.Size = UDim2.fromScale(1, 0.34); title.Position = UDim2.fromScale(0, 0.04)
				info.Size = UDim2.fromScale(1, 0.56); info.Position = UDim2.fromScale(0, 0.4)
			elseif titleText:find("\n", 1, true) then -- (12-13) a 2-line title (AUTO / COLLECT): more room for it
				title.Size = UDim2.fromScale(1, 0.6); title.Position = UDim2.fromScale(0, 0.02)
				info.Size = UDim2.fromScale(1, 0.36); info.Position = UDim2.fromScale(0, 0.63)
			else
				title.Size = UDim2.fromScale(1, 0.46); title.Position = UDim2.fromScale(0, 0.02)
				info.Size = UDim2.fromScale(1, 0.5); info.Position = UDim2.fromScale(0, 0.5)
			end
			info.TextColor3 = price and Color3.fromRGB(130, 255, 90) or SIGN_TEXT
			local st = info:FindFirstChildOfClass("UIStroke")
			if st then st.Color = price and Color3.fromRGB(20, 70, 15) or SIGN_EDGE end
			title.TextColor3 = price and Color3.fromRGB(255, 215, 245) or SIGN_TEXT
		end
	end
	if pad:GetAttribute("BaseColor") ~= color then
		pad:SetAttribute("BaseColor", color)
		-- flat shop mats: outline and inner rim follow the fill colour
		local rim, base = pad.Parent:FindFirstChild("Rim"), pad.Parent:FindFirstChild("Base")
		if rim and base and pad.Parent.Parent and pad.Parent.Parent.Name == "ShopButtons" then
			rim.Color = color:Lerp(Color3.new(1, 1, 1), 0.4)
			base.Color = color:Lerp(Color3.fromRGB(60, 40, 15), 0.5)
		end
	end
	if pad:GetAttribute("Blocked") ~= blocked then pad:SetAttribute("Blocked", blocked) end
	if pad:GetAttribute("Disabled") ~= disabled then pad:SetAttribute("Disabled", disabled) end
	if pad:GetAttribute("State") ~= state then pad:SetAttribute("State", state) end
end
refreshButtons = function(plot, sess)
	local bb = plot.island:FindFirstChild("BuyButtons")
	if not bb then return end
	local d = sess and sess.data
	local tier = d and Config.shopTier(d.rebirths) or 1
	local count = d and d.purchases[tier] or 0
	local coins = d and d.coins or 0
	local infinite = sess and sess.infiniteCoins
	local free = 0
	if d then
		for k = 1, d.unlocked do
			if d.slots[plot.slotOrder[k] ] == 0 then free += 1 end
		end
	end
	for _, b in ipairs(bb:GetChildren()) do
		local pad = b:FindFirstChild("Pad")
		local amount = b:GetAttribute("Amount")
		if pad and amount then
			-- (12-12 g) x the Bulk Buy upgrade; the price is the one of what fits in the lake (merged as numbers)
			local total = amount * Lake.bulk(sess)
			local st = d and Lake.band(d, plot)
			local isMax = d and Lake.buyMaxOn(sess) and amount == Config.BUY_AMOUNTS[#Config.BUY_AMOUNTS] -- (12-13 Buy Max pass)
			if isMax then total = math.max(1, (Lake.maxBuy(sess))) end
			local fits = st and Lake.fit(st, total) or total
			local cost = Config.buyCost(tier, count, math.max(1, fits), st and st.k or 0, d and d.rebirths)
			-- (12-12 b) green only with the coins for ALL of them
			local state = not d and "idle" or (fits < 1 and "full") or ((infinite or coins >= cost) and "ok" or "coins")
			local good = state == "ok" or state == "idle"
			local nm = (Config.Levels[tier].name:gsub(" Duck$", ""))
			if isMax then
				setPad(pad, "BUY MAX (" .. Config.format(fits) .. ")", 26, state == "full" and "LAKE FULL" or ("$" .. Config.format(cost)), 16, good and BTN_GREEN or BTN_RED, not good, false, state)
			else
				-- (12-13) less room in the lake than the button's amount: it says how many really fit (that is what it buys
				-- and what the price is for), so BUY 10 and BUY 25 don't look the same for no reason
				local title = (fits >= 1 and fits < total) and ("Room for " .. Config.format(fits) .. " " .. nm .. (fits > 1 and "s" or ""))
					or ("Buy " .. Config.format(total) .. " " .. nm .. (total > 1 and "s" or ""))
				setPad(pad, title, 26, state == "full" and "LAKE FULL" or ("$" .. Config.format(cost)), 16, good and BTN_GREEN or BTN_RED, not good, false, state)
			end
		elseif pad and b.Name == "Merge" then
			-- grey and pushed down while nothing can be merged; pops up orange when a merge is possible
			if d and anyFusion(d, plot) then
				setPad(pad, "MERGE", 26, "READY!", 16, Color3.fromRGB(255, 150, 30), false, false, "ready")
				if pad:GetAttribute("Sunk") ~= false then pad:SetAttribute("Sunk", false) end
			elseif d and d.central.tier <= Config.shopTier(d.rebirths) then
				-- (no merging before the first TRANSFORM of a Rebirth: a merged duck would be above the big duck)
				setPad(pad, "MERGE", 26, "TRANSFORM FIRST", 12, BTN_GREY, true, true, "locked")
				if pad:GetAttribute("Sunk") ~= true then pad:SetAttribute("Sunk", true) end
			else
				setPad(pad, "MERGE", 26, "", 13, BTN_GREY, true, true, "none")
				if pad:GetAttribute("Sunk") ~= true then pad:SetAttribute("Sunk", true) end
			end
		elseif pad and b.Name == "AutoTransform" then -- (12-13) the Auto Transform pass: BUY (opens the shop) or ON / OFF
			if not (sess and sess.autoTransformPass) then
				setPad(pad, "AUTO\nTRANSFORM", 13, robuxTag("AutoTransformPass") or "BUY", 22, Color3.fromRGB(185, 55, 145), false, false, "buy")
			else
				local on = d.autoTransform == true
				setPad(pad, "AUTO\nTRANSFORM", 13, on and "ON" or "OFF", 26, on and BTN_GREEN or BTN_RED, false, false, on and "on" or "off")
			end
		elseif pad and b.Name == "AutoCollect" then
			local on = d and d.autoCollect or false
			local locked = Config.ROBUX.AutoCollectPass > 0 and not (sess and sess.autoPass)
			if locked then
				setPad(pad, "AUTO\nCOLLECT", 15, robuxTag("AutoCollectPass") or "BUY", 24, Color3.fromRGB(185, 55, 145), false, false, "buy")
			else
				setPad(pad, "AUTO\nCOLLECT", 15, on and "ON" or "OFF", 28, on and BTN_GREEN or BTN_RED, false, false, on and "on" or "off")
			end
		elseif pad and b.Name == "Transform" then
			-- (REWORK 12-12) TRANSFORM the big duck: free; needs the 12 small spots filled with ducks of its tier (or better)
			local ct = d and d.central.tier or 1
			local info, why = Config.transformInfo(ct, d and d.rebirths or 0)
			if not info and why == "last" then
				setPad(pad, "TRANSFORM", 20, "MAX TIER!", 14, BTN_GREY, true, true, "max")
			elseif not info then
				setPad(pad, "TRANSFORM", 20, "REBIRTH TO\nGO FURTHER!", 13, Color3.fromRGB(170, 70, 220), true, false, "rebirth")
			elseif not d then
				setPad(pad, "TRANSFORM", 20, "", 13, BTN_GREY, true, false, "idle")
			else
				local have = math.min(info.need, transformCount(d, plot))
				if have >= info.need then
					setPad(pad, "TRANSFORM", 20, "BIG DUCK > TIER " .. info.target .. "\n" .. shortName(info.target) .. "!", 13, BTN_GREEN, false, false, "ready")
				else
					setPad(pad, "TRANSFORM", 20, "FILL THE LAKE\n" .. have .. "/" .. info.need .. " TIER " .. ct .. " DUCKS", 12, BTN_GOLD, true, false, "fill")
				end
			end
		end
	end
end

-- shop DEPOSIT / x2 EGGS and the processor SPEED UP / COLLECT pads
refreshMachinePads = function(plot, sess)
	local d = sess and sess.data
	local shop = plot.island:FindFirstChild("ShopButtons")
	if shop then
		local dp = shop:FindFirstChild("DepositButton") and shop.DepositButton:FindFirstChild("Pad")
		if dp then
			local n = sess and sess.carriedCount or 0
			setPad(dp, "Deposit Eggs", 36, "", 22, Color3.fromRGB(255, 240, 120), d ~= nil and n == 0, false, (d and n > 0) and "ok" or "empty")
		end
		local xp = shop:FindFirstChild("DepositX2") and shop.DepositX2:FindFirstChild("Pad")
		if xp then
			if not Config.DEPOSIT_X2.available then
				setPad(xp, "x2 Eggs", 20, "Coming soon", 12, Color3.fromRGB(125, 110, 135), true, true, "soon")
			elseif d and (d.depositX2 or sess.x2Eggs) then
				setPad(xp, "x2 Eggs", 20, "Active!", 14, BTN_GREEN, true, false, "owned")
			else
				setPad(xp, "x2 Eggs", 20, robuxTag("X2EggsPass") or "Buy", 14, Color3.fromRGB(185, 55, 145), false, false, "buy")
			end
		end
	end
	-- JOIN COMMUNITY button: "JOIN COMMUNITY" until the server has seen you in the community, then the reward
	local cb = plot.island:FindFirstChild("CommunityButton")
	local cp = cb and cb:FindFirstChild("Pad")
	if cp then
		local every = Config.COMMUNITY.everySecs
		if not (d and sess.commMember) then
			local soon = Config.COMMUNITY.groupId <= 0 and not RunService:IsStudio()
			setPad(cp, "JOIN COMMUNITY", 16, soon and "COMING SOON" or "", 13, Color3.fromRGB(150, 80, 245), false, false, "join")
		elseif (d.commSecs or 0) >= every then
			setPad(cp, "COMMUNITY REWARD", 14, "$" .. Config.format(communityAmount(sess)), 16, BTN_GREEN, false, false, "ready")
		else
			setPad(cp, "COMMUNITY REWARD", 14, "READY IN " .. math.ceil((every - (d.commSecs or 0)) / 60) .. " MIN", 13, Color3.fromRGB(120, 105, 160), true, false, "wait")
		end
	end
	local pm = plot.processor
	local sp = pm and pm:FindFirstChild("SpeedButton") and pm.SpeedButton:FindFirstChild("Pad")
	if sp then
		local lvl = d and d.upgrades.ProcessorSpeed or 0
		local max = Config.upgradeMax("ProcessorSpeed")
		local cost = Config.upgradeCost("ProcessorSpeed", lvl + 1)
		-- (12-12 h) x the Processor Boost upgrade too (the real speed)
		local boostV = d and upValue(sess, "ProcessorBoost") or 1
		local function rate(l) local v = Config.upgradeValue("ProcessorSpeed", l) * boostV; return v < 10 and string.format("%.3f", v) or (v < 100 and string.format("%.2f", v) or Config.format(v)) end
		if lvl >= max then
			setPad(sp, "SPEED UP", 22, "MAX $" .. rate(lvl) .. "/s", 15, BTN_GREEN, true, false, "max")
		elseif not cost then
			setPad(sp, "SPEED UP", 22, "Lv " .. lvl .. "/" .. max .. "\nCOMING SOON", 13, BTN_GREY, true, false, "soon")
		else
			local ok = d and (sess.infiniteCoins or d.coins >= cost)
			setPad(sp, "SPEED UP", 22, "$" .. rate(lvl) .. "/s > $" .. rate(lvl + 1) .. "/s\n" .. Config.format(cost) .. " COINS", 12, ok and Color3.fromRGB(140, 80, 230) or BTN_RED, not ok, false, ok and "ok" or "coins")
		end
	end
	-- (12-12 b) STORAGE: the Cash Storage upgrade (coins), its own floor button left of COLLECT
	local stp = pm and pm:FindFirstChild("StorageButton") and pm.StorageButton:FindFirstChild("Pad")
	if stp then
		local lvl = d and d.upgrades.CashStorage or 0
		local max = Config.upgradeMax("CashStorage")
		local cost = Config.upgradeCost("CashStorage", lvl + 1)
		local function cap(l) return "$" .. Config.format(Config.upgradeValue("CashStorage", l)) end
		if lvl >= max then
			setPad(stp, "STORAGE", 20, "MAX " .. cap(lvl), 14, BTN_GREEN, true, false, "max")
		elseif not cost then
			setPad(stp, "STORAGE", 20, "COMING SOON", 13, BTN_GREY, true, false, "soon")
		else
			local ok = d and (sess.infiniteCoins or d.coins >= cost)
			setPad(stp, "STORAGE", 20, cap(lvl) .. " > " .. cap(lvl + 1) .. "\n" .. Config.format(cost) .. " COINS", 12, ok and Color3.fromRGB(40, 170, 190) or BTN_RED, not ok, false, ok and "ok" or "coins")
		end
	end
	local fp = pm and pm:FindFirstChild("FinishButton") and pm.FinishButton:FindFirstChild("Pad")
	if fp then
		local n = sess and #sess.procQueue or 0
		local tag = robuxTag("FinishProcessorProduct")
		setPad(fp, "FINISH NOW", 28, (n > 0 and (n .. (n == 1 and " Egg" or " Eggs")) or "") .. (tag and ("\n" .. tag) or ""), 14, Color3.fromRGB(230, 185, 0), d ~= nil and n == 0, false, n > 0 and "ok" or "empty")
	end
	local cp = pm and pm:FindFirstChild("CollectButton") and pm.CollectButton:FindFirstChild("Pad")
	if cp then
		local ready = sess and sess.procReady or 0
		local full = sess ~= nil and ready >= cashCap(sess) - 1e-6
		local busy = sess ~= nil and #sess.procQueue > 0 -- (coins keep arriving: COLLECT is never blocked while processing)
		setPad(cp, "COLLECT", 24, full and "FULL!" or "", 16, BTN_GREEN, d ~= nil and ready < 1 and not busy, false, (ready >= 1 or busy) and "ok" or "empty")
	end
	if refreshIncubator then refreshIncubator(plot, sess) end
end

pushState = function(player)
	local sess = sessions[player]
	if not sess then return end
	local d = sess.data
	player:SetAttribute("Coins", d.coins)
	-- total ducks counted in Original Ducks: a duck of level L is worth FUSE_COUNT^(L-1) originals (3 originals = 1 Ninja ...)
	do
		local total = 0
		for _, lvl in ipairs(d.slots) do
			if lvl > 0 then total += Config.FUSE_COUNT ^ (lvl - 1) end
		end
		-- (REWORK 12-12) + the ducks the big duck absorbed, counted by their worth (egg value / an Original egg). (12-12 e)
		-- its free starting value is not counted: right after a Rebirth the counter is 0 and grows with what is bought
		local free = Config.centralStartValue(Config.shopTier(d.rebirths))
		total += math.max(0, math.floor((d.central.value - free) / Config.Levels[1].eggValue + 1e-6))
		player:SetAttribute("TotalDucks", total)
		-- (12-13) PLAYER LIST (Tab): Rebirths (first column: the list is sorted by it, most Rebirths on top) + Ducks
		local ls = player:FindFirstChild("leaderstats")
		if not ls then
			ls = Instance.new("Folder"); ls.Name = "leaderstats"
			local r = Instance.new("IntValue"); r.Name = "Rebirths"; r.Parent = ls
			local du = Instance.new("StringValue"); du.Name = "Ducks"; du.Parent = ls
			ls.Parent = player
		end
		if ls.Rebirths.Value ~= d.rebirths then ls.Rebirths.Value = d.rebirths end
		local dt = Config.format(total)
		if ls.Ducks.Value ~= dt then ls.Ducks.Value = dt end
	end
	player:SetAttribute("GoldenFeathers", d.feathers)
	player:SetAttribute("GoldenLuck", d.featherLuck) -- (display only: eggs since the last feather)
	player:SetAttribute("FeathersToday", d.featherDay == Config.dayIndex() and d.feathersToday or 0) -- daily limit display
	player:SetAttribute("Upgrades", HttpService:JSONEncode(d.upgrades))
	player:SetAttribute("Rebirths", d.rebirths)
	player:SetAttribute("RebirthMultiplier", rebirthMult(sess))
	player:SetAttribute("CashMultiplier", cashMult(sess)) -- shown next to the coins
	player:SetAttribute("X2Cash", sess.x2Cash == true)
	player:SetAttribute("StoredEggs", sess.storedCount)
	player:SetAttribute("BoxCapacity", sess.boxCapacity)
	player:SetAttribute("StoredValue", sess.storedValue)
	player:SetAttribute("CarriedEggs", sess.carriedCount)
	player:SetAttribute("CarriedValue", sess.carriedValue)
	player:SetAttribute("StoredByType", HttpService:JSONEncode(sess.storedByLevel))
	player:SetAttribute("CarriedByType", HttpService:JSONEncode(sess.carriedByLevel))
	player:SetAttribute("DuckCount", duckCount(d))
	player:SetAttribute("UnlockedSlots", d.unlocked)
	player:SetAttribute("MaxSlots", MAX_SLOTS)
	player:SetAttribute("Slots", HttpService:JSONEncode(d.slots))
	player:SetAttribute("Discovered", HttpService:JSONEncode(d.discovered))
	player:SetAttribute("IncomePerSec", incomePerSecond(d))
	player:SetAttribute("RewardIncome", processedIncome(sess)) -- (coins / s a coin reward pays per minute, before multipliers)
	do -- "Your Ducks lay $X / sec": the egg value of every duck in the lake, added up
		local sum = 0
		for i = 1, MAX_SLOTS do local lvl = d.slots[i]; if lvl > 0 then sum += Config.Levels[lvl].eggValue end end
		sum += d.central.value -- (the big duck)
		player:SetAttribute("EggValueSum", sum)
	end
	-- (REWORK 12-12) the big central duck, the TRANSFORM progress and the crate backpack
	player:SetAttribute("CentralTier", d.central.tier)
	player:SetAttribute("CentralValue", d.central.value)
	player:SetAttribute("ShopTier", Config.shopTier(d.rebirths))
	local tHave = transformCount(d, sess.plot)
	player:SetAttribute("TransformHave", tHave)
	player:SetAttribute("CrateBag", HttpService:JSONEncode(d.crateBag or {}))
	-- (12-12 g) SKY POND
	player:SetAttribute("SkyOwned", Lake.skyOwned(d))
	player:SetAttribute("SkyUpkeepPaid", d.skyUpkeepPaid == true)
	player:SetAttribute("SkyStored", sess.sky and sess.sky.storedCount or 0)
	player:SetAttribute("SkyCapacity", sess.skyCapacity or Config.BOX_CAPACITY)
	player:SetAttribute("BulkBuy", Lake.bulk(sess))
	player:SetAttribute("BagCapacity", upValue(sess, "CrateBackpack"))
	-- (12-12 b) lake counter above the Rebirth button (ducks / spots) + TRANSFORM ready (it pulses gold), and the
	-- one-time TRANSFORM guide (arrows on the ground) the first time the lake is ready after the tutorial
	local tInfo = Config.transformInfo(d.central.tier, d.rebirths)
	local tReady = tInfo ~= nil and tHave >= tInfo.need
	player:SetAttribute("TransformNeed", Config.transformNeed(d.rebirths)) -- (12-13: max(12, Rebirths))
	-- (12-14) GALAXY LAKE: after the last Rebirth, with the Galaxy big duck, the goal is a lake full of Galaxy Ducks
	do
		local final = d.rebirths >= Config.REBIRTH_MAX and d.central.tier >= NUM_LEVELS
		local g = 0
		if final then for k = 1, d.unlocked do if d.slots[sess.plot.slotOrder[k]] == NUM_LEVELS then g += 1 end end end
		player:SetAttribute("GalaxyDucks", g)
		player:SetAttribute("GalaxyGoal", final and d.unlocked or 0)
	end
	player:SetAttribute("LakeDucks", duckCount(d))
	player:SetAttribute("LakeMax", d.unlocked)
	player:SetAttribute("TransformReady", tReady)
	player:SetAttribute("TransformGuide", tReady and not d.transformGuideDone and (d.guideStep or Config.GUIDE_DONE) >= Config.GUIDE_DONE)
	-- what the ducks really lay per second on average (HUD text): golden eggs (chance x average extra) and the
	-- Egg Value upgrade included
	local gold = Config.rareChance(1) + (Config.RARE_EGG_CHANCE == nil and upValue(sess, "GoldenEggChance") or 0)
	local avgExtra = (Config.RARE_EGG_MULT_MIN + Config.RARE_EGG_MULT_MAX) / 2 - 1
	-- (12-12 h) + the friend boosts (Production with 1+ friends, Deposit with 2+), so "Your Ducks lay $X / sec" shows them
	player:SetAttribute("EggsPerSec", incomePerSecond(d) * (1 + gold * avgExtra) * upValue(sess, "EggValue") * friendMult(sess, "production") * friendMult(sess, "deposit"))
	player:SetAttribute("ProcQueue", #sess.procQueue)
	player:SetAttribute("ProcCapacity", sess.procCapacity)
	player:SetAttribute("ProcReady", sess.procReady)
	player:SetAttribute("CashCap", cashCap(sess))
	d.buyTier = Config.shopTier(d.rebirths)
	player:SetAttribute("BuyTier", d.buyTier)
	player:SetAttribute("Purchases", HttpService:JSONEncode(d.purchases))
	player:SetAttribute("AutoCollect", d.autoCollect)
	player:SetAttribute("HeldCrate", d.heldCrate or 0) -- crate menu (client)
	player:SetAttribute("DailyStreak", d.dailyStreak or 0)
	player:SetAttribute("DailyLast", d.dailyLast or 0)
	player:SetAttribute("WheelSpins", d.wheelSpins or 0)
	player:SetAttribute("WheelFreeDay", d.wheelFreeDay or 0)
	player:SetAttribute("WheelHistory", HttpService:JSONEncode(d.wheelHistory or {}))
	do -- playtime today (the client counts on from PlayBase at server time PlayAt) + claimed rewards
		local claimed = {}
		for i in pairs(d.playClaimed or {}) do table.insert(claimed, i) end
		player:SetAttribute("PlayDay", d.playDay or 0)
		player:SetAttribute("PlayBase", d.playSecs or 0)
		player:SetAttribute("PlayAt", workspace:GetServerTimeNow())
		player:SetAttribute("PlayClaimed", HttpService:JSONEncode(claimed))
		player:SetAttribute("IndexClaimed", d.indexClaimed or 0)
		-- lifetime stats (the Leaderboards script reads these)
		player:SetAttribute("StatTime", math.floor(d.timePlayed or 0))
		player:SetAttribute("StatNetworth", math.floor(d.totalEarned or 0))
		player:SetAttribute("StatEggs", d.eggsCollected or 0)
		player:SetAttribute("StatStreak", d.bestStreak or 0)
		player:SetAttribute("StatRobux", d.robuxSpent or 0)
		-- this week's stats (the WEEKLY Leaderboards read these)
		player:SetAttribute("WeekTime", weekStat(d, "time", d.timePlayed))
		player:SetAttribute("WeekEggs", weekStat(d, "eggs", d.eggsCollected))
		player:SetAttribute("WeekRobux", weekStat(d, "robux", d.robuxSpent))
		player:SetAttribute("WeekNetworth", weekStat(d, "earned", d.totalEarned))
		player:SetAttribute("LoginStreak", d.loginStreak or 0)
	end
	local st = d.settings or {}
	player:SetAttribute("OwnX2Coins", sess.x2Cash == true)
	player:SetAttribute("OwnX2Eggs", sess.x2Eggs == true)
	player:SetAttribute("OwnAutoCollect", sess.autoPass == true)
	for key, flag in pairs(Lake.NEW_PASS_FLAG) do -- (12-13) OwnAutoCoins / AutoCoinsOn ...
		player:SetAttribute("Own" .. key, sess[flag] == true)
		player:SetAttribute(key .. "On", d[Config.PASS_TOGGLES[key]] == true)
	end
	player:SetAttribute("CrateGuide", (d.heldCrate or 0) > 0 and not d.crateGuideDone) -- first crate: arrows to the incubator
	player:SetAttribute("SetMusic", st.music or 0.7)
	player:SetAttribute("SetSfx", st.sfx or 0.8)
	player:SetAttribute("SetBright", st.bright or 0.5)
	player:SetAttribute("SetSong", st.song or 0)
	player:SetAttribute("SetLoop", st.loop == true)
	player:SetAttribute("SetFavOnly", st.favOnly == true)
	player:SetAttribute("SetFavs", st.favs or 0)
	player:SetAttribute("SetTime", st.time or 0)
	player:SetAttribute("FriendPrice", d.friendPrice == true)
	player:SetAttribute("SpeedUnlocked", d.speedUnlocked == true)
	player:SetAttribute("SetSpeed", Lake.codeSpeed(d))
	player:SetAttribute("CommSecs", math.floor(d.commSecs or 0))
	local boostOn = (d.boostEnds or 0) > os.time()
	player:SetAttribute("BoostMult", boostOn and d.boostMult or 1)
	player:SetAttribute("BoostEnds", boostOn and d.boostEnds or 0)
	procSync(sess.plot, sess)
	refreshButtons(sess.plot, sess)
	refreshMachinePads(sess.plot, sess)
end

-- Messages for the UI
notify = function(player, text, kind)
	Remotes.Notify:FireClient(player, text, kind or "info")
end


------------------------------------------------------------
-- Saving
------------------------------------------------------------
-- Session state that is saved with the player data: inventory, Egg Processor queue (order kept),
-- time left for the egg being processed and the coins ready to collect.
local function sessionSnapshot(sess)
	local carried, bonus = table.create(NUM_LEVELS, 0), table.create(NUM_LEVELS, 0)
	for l = 1, NUM_LEVELS do carried[l] = sess.carriedByLevel[l]; bonus[l] = sess.carriedBonus and sess.carriedBonus[l] or 0 end
	return { carried = carried, carriedBonus = bonus, procQueue = table.clone(sess.procQueue), procValues = table.clone(procVals(sess)), procReady = sess.procReady, procVersion = 3 }
end

-- Puts saved state back into a session (SETS the values, never adds to them). The egg being processed
-- continues from where it stopped: no processing happens while the player is away.
local function restoreSession(sess, d)
	sess.carriedCount, sess.carriedValue = 0, 0
	sess.carriedBonus = sess.carriedBonus or newCounts()
	for l = 1, NUM_LEVELS do
		local c = d.carried and d.carried[l] or 0
		local b = d.carriedBonus and tonumber(d.carriedBonus[l]) or 0
		sess.carriedByLevel[l] = c
		sess.carriedBonus[l] = b
		sess.carriedCount += c
		sess.carriedValue += (c + b) * Config.Levels[l].eggValue
	end
	sess.procQueue = table.clone(d.procQueue or {})
	sess.procValues = table.clone(d.procValues or {}) -- (procVals() rebuilds them if they don't match)
	sess.procTotals = table.clone(sess.procValues)
	sess.procReady = d.procReady or 0
	sess.procLast = workspace:GetServerTimeNow() -- (nothing is processed while the player is away)
end

-- transformations as a plain list of levels (safe for the DataStore's JSON)
transformList = function(d)
	local list = {}
	for l = 2, NUM_LEVELS do if d.transforms[l] then table.insert(list, l) end end
	return list
end

local function saveData(player)
	local sess = sessions[player]
	if sess and sess.testMode then return true end -- (Studio tests running: the real save is never touched)
	if not sess or not store or not sess.canSave then return end
	sess.data.lastSeen = os.time()
	local d = sess.data
	local payload = {
		version = 2,
		catalog = Config.CATALOG_VERSION,
		coins = d.coins,
		slots = d.slots,
		unlocked = d.unlocked,
		discovered = d.discovered,
		totalEarned = d.totalEarned,
		lastSeen = d.lastSeen,
		feathers = d.feathers,
		featherLuck = d.featherLuck,
		featherDay = d.featherDay,
		feathersToday = d.feathersToday,
		upgrades = d.upgrades,
		rebirths = d.rebirths,
		purchases = d.purchases,
		buyTier = d.buyTier,
		transforms = transformList(d),
		autoCollect = d.autoCollect,
		autoCoins = d.autoCoins, autoTransform = d.autoTransform, buyMax = d.buyMax,
		depositX2 = d.depositX2,
		heldCrate = d.heldCrate,
		featherTarget = d.featherTarget,
		crateEggs = d.crateEggs,
		crateTarget = d.crateTarget,
		cratePending = d.cratePending,
		incubating = d.incubating,
		crateTimer = d.crateTimer,
		crateWorstStreak = d.crateWorstStreak,
		dailyStreak = d.dailyStreak,
		dailyLast = d.dailyLast,
		wheelSpins = d.wheelSpins,
		wheelFreeDay = d.wheelFreeDay,
		wheelHistory = d.wheelHistory,
		playDay = d.playDay,
		playSecs = d.playSecs,
		playClaimed = (function() local t = {} for i in pairs(d.playClaimed or {}) do t[tostring(i)] = true end return t end)(),
		indexClaimed = d.indexClaimed,
		timePlayed = d.timePlayed, eggsCollected = d.eggsCollected, bestStreak = d.bestStreak, robuxSpent = d.robuxSpent,
		loginStreak = d.loginStreak, weekId = d.weekId, weekBase = d.weekBase,
		redeemedCodes = d.redeemedCodes, friendPrice = d.friendPrice, speedUnlocked = d.speedUnlocked,
		boostMult = d.boostMult,
		boostEnds = d.boostEnds,
		boostT = d.boostT,
		-- (12-09: these were read by sanitize() but never written)
		settings = d.settings,
		receipts = d.receipts,
		giftedPasses = d.giftedPasses,
		commSecs = d.commSecs,
		guideStep = d.guideStep,
		crateGuideDone = d.crateGuideDone,
		central = d.central,   -- (REWORK 12-12)
		transformGuideDone = d.transformGuideDone,
		crateBag = d.crateBag,
		skyUpkeepPaid = d.skyUpkeepPaid, -- (12-12 g)
	}
	payload.version = 4
	for k, v in pairs(sessionSnapshot(sess)) do payload[k] = v end
	local ok, err = pcall(function()
		store:SetAsync("p_" .. player.UserId, payload)
	end)
	if not ok then warn("[DuckEvolution] Failed to save:", err) end
	return ok
end

------------------------------------------------------------
-- MYSTERY CRATE DROPS
-- Sometimes (CrateConfig.DROP_CHANCE per egg) a duck lays the crate of its own tier instead of an egg.
-- At most CrateConfig.MAX_IN_WORLD crates per lake (in the chutes + in the box): a new one only drops
-- while there are fewer. The crate slides down the chute like an egg (the client animates it), lands in
-- the box and waits there. The owner walks into it to pick it up: it goes on their back (one at a time,
-- saved as data.heldCrate) and the client shows the crate menu. Remotes.DiscardCrate throws it away.
------------------------------------------------------------
local CrateAssets = ReplicatedStorage.Assets.Crates
local CrateTags = game:GetService("CollectionService")
local CRATE_SCALE = { chute = 0.42, box = 0.75, hand = 0.65, incubator = 0.7 }
local CRATE_CHUTE_LIFT = 1.0 -- the route points are egg centres; a crate's pivot is its bottom
local BOX_FLOOR_DROP = 1.5    -- the box floor is 1.5 below Collector.Center
local CRATE_SPOTS = { { -4.9, 1.9 }, { 4.9, 1.9 }, { 0, 1.9 }, { -4.9, -1.9 }, { 4.9, -1.9 } } -- (right, front) offsets in the box

-- a visual copy of a crate: no ring / outline glow / CrateFX tag (they move), anchored, nothing collides
local function crateCopy(tier, scale)
	local info = CrateConfig.byTier(tier)
	local src = info and CrateAssets:FindFirstChild(info.model)
	if not src then return nil end
	local m = src:Clone()
	CrateTags:RemoveTag(m, "CrateFX")
	for _, n in ipairs({ "FXRing", "FXGlow", "FXShell", "FXShellOuter" }) do
		local x = m:FindFirstChild(n)
		if x then x:Destroy() end
	end
	m:ScaleTo(scale)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
		end
	end
	m:SetAttribute("CrateTier", tier)
	return m
end

local function crateFolder(plot)
	if not plot.crateFolder then
		local f = Instance.new("Folder")
		f.Name = "Crates"
		f.Parent = plot.eggsFolder.Parent
		plot.crateFolder = f
	end
	return plot.crateFolder
end

clearCrates = function(plot)
	if plot.crateFolder then plot.crateFolder:ClearAllChildren() end
	plot.boxCrates = {}
	plot.cratesInWorld = 0
	plot.crateGen = (plot.crateGen or 0) + 1 -- crates still in the chutes are dropped
end

local takeCrate -- (below)

-- puts a crate in the box: it jumps in from the outlet slot to a free resting spot
local function placeInBox(plot, tier)
	plot.boxCrates = plot.boxCrates or {}
	local used = {}
	for _, k in pairs(plot.boxCrates) do used[k] = true end
	local spotIndex
	for k = 1, #CRATE_SPOTS do if not used[k] then spotIndex = k; break end end
	local m = spotIndex and crateCopy(tier, CRATE_SCALE.box)
	if not m then plot.cratesInWorld = math.max(0, (plot.cratesInWorld or 1) - 1); return end
	m.Name = "BoxCrate"
	local cx = CRATE_SPOTS[spotIndex][1]
	cx += math.sign(cx) * (plot.boxExtra or 0) * 0.6 -- (a wider box: the side crates rest further out)
	local spot = plot.boxCenter - Vector3.new(0, BOX_FLOOR_DROP, 0) + plot.boxRight * cx + plot.front * CRATE_SPOTS[spotIndex][2]
	local face = CFrame.lookAt(spot, spot + plot.front)
	local core = m.PrimaryPart
	core.CanCollide = true
	core.CanTouch = true
	core.CollisionGroup = "BoxEgg" -- the eggs bump into it
	core.Touched:Connect(function(hit) takeCrate(plot, m, hit) end)
	local from = plot.boxCenter - plot.front * ENTRY_BACK + Vector3.new(0, 0.5, 0)
	m:PivotTo(CFrame.new(from) * face.Rotation)
	m.Parent = crateFolder(plot)
	plot.boxCrates[m] = spotIndex
	task.spawn(function()
		local t0 = os.clock()
		while m.Parent and os.clock() - t0 < 0.5 do
			local a = (os.clock() - t0) / 0.5
			m:PivotTo(CFrame.new(from:Lerp(spot, a) + Vector3.new(0, math.sin(a * math.pi) * 1.4, 0)) * face.Rotation)
			task.wait()
		end
		if m.Parent then m:PivotTo(face) end
	end)
end

-- a duck of the lake (slot idx) drops its crate down its chute (returns true when it did)
trySpawnCrate = function(plot, idx, level, route)
	if not plot.owner or not CrateConfig.byTier(level) then return false end
	if (plot.cratesInWorld or 0) >= CrateConfig.MAX_IN_WORLD then return false end
	plot.cratesInWorld = (plot.cratesInWorld or 0) + 1
	local dm = idx == "central" and plot.centralModel or plot.duckModels[idx]
	if dm then dm:SetAttribute("Laid", workspace:GetServerTimeNow()) end -- (the duck hops, like for an egg)
	local gen, cgen = plot.generation, plot.crateGen
	local m = crateCopy(level, CRATE_SCALE.chute)
	if m then
		m.Name = "ChuteCrate" -- moved along the route by the client (GameClient), like the eggs
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (streams in one piece: the client moves it)
		m:SetAttribute("Route", route.str)
		m:SetAttribute("Times", route.times)
		m:SetAttribute("Kinds", route.kinds)
		m:SetAttribute("Start", workspace:GetServerTimeNow())
		m:SetAttribute("Lift", CRATE_CHUTE_LIFT)
		m:PivotTo(CFrame.new(route.pts[1] - Vector3.new(0, CRATE_CHUTE_LIFT, 0)))
		m.Parent = plot.eggsFolder
	end
	task.delay(route.total, function()
		if m then m:Destroy() end
		if plot.generation ~= gen or plot.crateGen ~= cgen then return end
		placeInBox(plot, level)
	end)
	return true
end

-- CRATES (12-12 e): crates come ONLY from the BIG central duck, always the crate of its tier. Every big egg has a small
-- chance to be a crate instead (CrateConfig.CENTRAL_EGG_CHANCE x Crate Drops upgrade) and, if no crate came for
-- CrateConfig.SPAWN_SECONDS of play, the big duck drops one anyway (pity). It goes down the big duck's chute.
local function crateFromEgg(sess)
	local d, plot = sess.data, sess.plot
	local lvl = d.central and d.central.tier or 0
	if not plot.owner or not CrateConfig.byTier(lvl) or not plot.centralRoute or not plot.centralModel then return false end
	if (plot.cratesInWorld or 0) >= CrateConfig.MAX_IN_WORLD then return false end
	if math.random() >= CrateConfig.CENTRAL_EGG_CHANCE * upValue(sess, "CrateDrops") then return false end
	if trySpawnCrate(plot, "central", lvl, plot.centralRoute) then
		d.crateTimer = 0
		return true
	end
	return false
end
local function crateTick(sess, dt)
	local d, plot = sess.data, sess.plot
	if not plot.owner then return end
	local every = CrateConfig.SPAWN_SECONDS -- (5 min without any crate)
	d.crateTimer = math.min(every, (d.crateTimer or 0) + dt)
	if d.crateTimer < every then return end
	if (plot.cratesInWorld or 0) >= CrateConfig.MAX_IN_WORLD then return end -- waits until there is room
	local lvl = d.central and d.central.tier or 0
	if not CrateConfig.byTier(lvl) or not plot.centralRoute or not plot.centralModel then return end
	if trySpawnCrate(plot, "central", lvl, plot.centralRoute) then
		d.crateTimer = 0
		d.crateWorstStreak = 0
	end
end

-- the crate in the player's RIGHT HAND (or none): rebuilt from data.heldCrate. It rests on the palm of the
-- arm held forward (the client plays the "holding" arm pose while a crate is carried).
attachCrateBack = function(player)
	local char = player.Character
	if not char then return end
	local old = char:FindFirstChild("CarriedCrate")
	if old then old:Destroy() end
	local sess = sessions[player]
	local tier = sess and sess.data.heldCrate or 0
	if tier <= 0 then return end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand then return end
	local m = crateCopy(tier, CRATE_SCALE.hand)
	if not m then return end
	m.Name = "CarriedCrate"
	local core = m.PrimaryPart
	local half = core.Size.Y / 2
	-- arm held forward: the hand's -Y points forwards and its -Z points up. EVERY part gets its own Weld to
	-- the hand (WeldConstraints to the core let the details fall off: only the plain core box stayed)
	local along = hand.Name == "RightHand" and 0.35 or 1.1 -- (R6: the hand is at the end of the arm)
	local coreC0 = CFrame.new(0, -along, -(half + 0.15)) * CFrame.Angles(math.rad(-90), 0, 0)
	local coreCF = core.CFrame
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			local w = Instance.new("Weld")
			w.Name = "HandWeld"
			w.Part0 = hand
			w.Part1 = p
			w.C0 = coreC0 * coreCF:ToObjectSpace(p.CFrame)
			w.Parent = p
		end
	end
	m.Parent = char
end

-- walking into a crate in the box picks it up (owner only, one crate at a time)
takeCrate = function(plot, m, hit)
	if not m.Parent or m:GetAttribute("Taken") then return end
	local char = hit and hit.Parent
	local player = char and (Players:GetPlayerFromCharacter(char) or Players:GetPlayerFromCharacter(char.Parent))
	local sess = player and sessions[player]
	if not sess then return end
	local function say(text)
		if os.clock() - (sess.lastCrateMsg or 0) > 3 then
			sess.lastCrateMsg = os.clock()
			notify(player, text, "bad")
		end
	end
	if plot.owner ~= player then return end -- (12-13: no message, see above)
	if (sess.data.heldCrate or 0) > 0 then
		-- (REWORK 12-12) hands full: the crate goes into the CRATE BACKPACK if it has room
		local bag = sess.data.crateBag
		if bag and #bag < upValue(sess, "CrateBackpack") then
			m:SetAttribute("Taken", true)
			table.insert(bag, m:GetAttribute("CrateTier"))
			plot.boxCrates[m] = nil
			plot.cratesInWorld = math.max(0, (plot.cratesInWorld or 1) - 1)
			m:Destroy()
			pushState(player)
			notify(player, "Crate stored in your backpack (" .. #bag .. "/" .. upValue(sess, "CrateBackpack") .. ")", "good")
			return
		end
		say(upValue(sess, "CrateBackpack") > 0 and "You are already carrying a crate and your backpack is full!" or "You are already carrying a crate!")
		return
	end
	m:SetAttribute("Taken", true)
	sess.data.heldCrate = m:GetAttribute("CrateTier")
	plot.boxCrates[m] = nil
	plot.cratesInWorld = math.max(0, (plot.cratesInWorld or 1) - 1)
	m:Destroy()
	attachCrateBack(player)
	pushState(player)
end

Remotes.DiscardCrate.OnServerEvent:Connect(function(player)
	local sess = sessions[player]
	if not sess or (sess.data.heldCrate or 0) <= 0 then return end
	sess.data.heldCrate = 0
	attachCrateBack(player) -- (removes it)
	pushState(player)
end)

------------------------------------------------------------
-- INCUBATOR: stand on INCUBATE with a crate in the hand -> the crate goes into the incubator and hatches
-- after CrateConfig.incubateSeconds (saved as data.incubating; the time keeps running while offline).
-- Then the button turns green: COLLECT -> one of the crate's ducks (by its chances) goes to the first free
-- lily pad and the client plays the hatch animation (Remotes.CrateHatch). One crate at a time.
-- The button is grey and pushed down while there is nothing to do.
------------------------------------------------------------
local INC_ORANGE, INC_BUSY = Color3.fromRGB(255, 140, 40), Color3.fromRGB(120, 95, 175)
local function clockText(sec)
	sec = math.max(0, math.floor(sec))
	local h, m, s2 = sec // 3600, (sec % 3600) // 60, sec % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s2) end
	return string.format("%d:%02d", m, s2)
end

local function incubatorCrate(plot, tier)
	local inc = plot.incubator
	if not inc then return nil end
	local old = inc:FindFirstChild("IncubatorCrate")
	if old then old:Destroy() end
	if not tier then return nil end
	local m = crateCopy(tier, CRATE_SCALE.incubator)
	if not m then return nil end
	m.Name = "IncubatorCrate"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (12-11: streams in one piece; the client turns it)
	local hp = inc:FindFirstChild("HeatPlate")
	local top = hp and (hp.Position + Vector3.new(0, hp.Size.Y / 2, 0)) or inc.EggSpot.Position
	m:PivotTo(CFrame.lookAt(top, top + plot.front))
	m:SetAttribute("Base", m:GetPivot()) -- the client turns it slowly around this while it hatches
	m.Parent = inc
	return m
end

showIncubator = function(plot, data)
	incubatorCrate(plot, data and data.incubating and data.incubating.tier)
	if not (data and data.incubating) then setIncubatorStatus(plot, nil) end
end

-- incubator look: light inside the chamber, heat sparkles rising, steam from the chimney, coloured heat
-- plate / bulb / control lamp, and a progress bar under the timer. state: "idle" / "busy" / "ready"
local INC_LOOK = {
	idle = { plate = Color3.fromRGB(190, 120, 70), lamp = Color3.fromRGB(255, 80, 60), light = Color3.fromRGB(255, 160, 80), bright = 0.4, spark = false, steam = false },
	busy = { plate = Color3.fromRGB(255, 130, 40), lamp = Color3.fromRGB(255, 215, 40), light = Color3.fromRGB(255, 150, 60), bright = 2.2, spark = Color3.fromRGB(255, 170, 60), steam = true },
	ready = { plate = Color3.fromRGB(90, 255, 130), lamp = Color3.fromRGB(90, 255, 130), light = Color3.fromRGB(110, 255, 140), bright = 2.6, spark = Color3.fromRGB(140, 255, 150), steam = false },
}
local function incFX(inc)
	local hp, cap = inc:FindFirstChild("HeatPlate"), inc:FindFirstChild("ChimneyCap")
	if not hp then return nil end
	local fx = hp:FindFirstChild("IncLight") and { light = hp.IncLight, spark = hp.IncSparkAt.IncSpark, steam = cap and cap:FindFirstChild("IncSteamAt") and cap.IncSteamAt.IncSteam }
	if fx then return fx end
	local l = Instance.new("PointLight")
	l.Name = "IncLight"; l.Range = 12; l.Shadows = false; l.Parent = hp
	local a = Instance.new("Attachment")
	a.Name = "IncSparkAt"; a.Position = Vector3.new(0, hp.Size.Y / 2, 0); a.Parent = hp
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "IncSpark"; sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"; sp.LightEmission = 1
	sp.Size = NumberSequence.new(0.35, 0); sp.Lifetime = NumberRange.new(1.2, 1.8); sp.Speed = NumberRange.new(1.5, 2.5)
	sp.SpreadAngle = Vector2.new(35, 35); sp.Rate = 8; sp.Enabled = false
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sp.Parent = a
	local st
	if cap then
		local a2 = Instance.new("Attachment")
		a2.Name = "IncSteamAt"; a2.Position = Vector3.new(0, cap.Size.Y / 2, 0); a2.Parent = cap
		st = Instance.new("ParticleEmitter")
		st.Name = "IncSteam"; st.Texture = "rbxasset://textures/particles/smoke_main.dds"; st.Color = ColorSequence.new(Color3.fromRGB(245, 245, 245))
		st.Size = NumberSequence.new(0.6, 2.2); st.Lifetime = NumberRange.new(1.6, 2.4); st.Speed = NumberRange.new(2, 3)
		st.SpreadAngle = Vector2.new(12, 12); st.Rate = 5; st.Acceleration = Vector3.new(0.6, 0.4, 0); st.Enabled = false
		st.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		st.Parent = a2
	end
	-- progress bar under the timer
	local bb = inc:FindFirstChild("StatusAnchor") and inc.StatusAnchor:FindFirstChild("Status")
	if bb and not bb:FindFirstChild("Bar") then
		bb.Size = UDim2.new(9.6, 0, 3.2, 0)
		local txt = bb:FindFirstChildOfClass("TextLabel")
		if txt then txt.Size = UDim2.fromScale(1, 0.66) end
		local bar = Instance.new("Frame")
		bar.Name = "Bar"; bar.AnchorPoint = Vector2.new(0.5, 0); bar.Position = UDim2.fromScale(0.5, 0.72); bar.Size = UDim2.fromScale(0.7, 0.2)
		bar.BackgroundColor3 = Color3.fromRGB(45, 30, 25); bar.Visible = false; bar.Parent = bb
		Instance.new("UICorner", bar).CornerRadius = UDim.new(0.5, 0)
		local edge = Instance.new("UIStroke"); edge.Thickness = 2; edge.Color = Color3.fromRGB(255, 230, 170); edge.Parent = bar
		local fill = Instance.new("Frame")
		fill.Name = "Fill"; fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = Color3.fromRGB(255, 170, 50); fill.Parent = bar
		Instance.new("UICorner", fill).CornerRadius = UDim.new(0.5, 0)
	end
	return { light = l, spark = sp, steam = st }
end
local function setIncLook(plot, state, progress)
	local inc = plot.incubator
	if not inc then return end
	local fx = incFX(inc)
	if not fx then return end
	local bb = inc:FindFirstChild("StatusAnchor") and inc.StatusAnchor:FindFirstChild("Status")
	local bar = bb and bb:FindFirstChild("Bar")
	if bar then
		bar.Visible = state == "busy"
		bar.Fill.Size = UDim2.fromScale(math.clamp(progress or 0, 0, 1), 1)
	end
	if inc:GetAttribute("IncState") == state then return end
	inc:SetAttribute("IncState", state)
	local look = INC_LOOK[state]
	fx.light.Color = look.light
	fx.light.Brightness = look.bright
	fx.light:SetAttribute("Base", look.bright) -- (the client makes it breathe while hatching)
	fx.spark.Enabled = look.spark ~= false
	if look.spark then fx.spark.Color = ColorSequence.new(look.spark) end
	if fx.steam then fx.steam.Enabled = look.steam end
	for _, n in ipairs({ "HeatPlate", "HeatBulb" }) do
		local p = inc:FindFirstChild(n)
		if p then p.Color = look.plate end
	end
	local dec = inc:FindFirstChild("IncDecor")
	if dec then for _, p in ipairs(dec:GetChildren()) do if p.Name == "IncRing" then p.Color = look.plate end end end
	local lamp = inc:FindFirstChild("Lamp")
	if lamp then lamp.Color = look.lamp end
end

refreshIncubator = function(plot, sess)
	local mz = plot.island:FindFirstChild("Machines")
	local btn = mz and mz:FindFirstChild("IncubateButton")
	local pad = btn and btn:FindFirstChild("Pad")
	if not pad then return end
	local d = sess and sess.data
	local sunk
	local ic = plot.incubator and plot.incubator:FindFirstChild("IncubatorCrate")
	if ic then
		local spin = d ~= nil and d.incubating ~= nil and d.incubating.ends > os.time() -- turns slowly while hatching (client)
		if ic:GetAttribute("Spin") ~= spin then ic:SetAttribute("Spin", spin) end
	end
	if d and d.incubating then
		local left = d.incubating.ends - os.time()
		if left > 0 then
			setPad(pad, "INCUBATING", 20, clockText(left), 24, INC_BUSY, true, true, "busy")
			setIncubatorStatus(plot, clockText(left))
			setIncLook(plot, "busy", 1 - left / math.max(1, d.incubating.total or left))
			sunk = true
		else
			setPad(pad, "COLLECT", 26, "READY!", 18, BTN_GREEN, false, false, "ready")
			setIncubatorStatus(plot, "READY!")
			setIncLook(plot, "ready")
			sunk = false
		end
	elseif d and (d.heldCrate or 0) > 0 then
		setPad(pad, "INCUBATE", 24, clockText(math.ceil(CrateConfig.incubateSeconds(d.heldCrate, d.buyTier) / Config.upgradeValue("IncubatorSpeed", d.upgrades.IncubatorSpeed))), 18, INC_ORANGE, false, false, "ok")
		setIncLook(plot, "idle")
		sunk = false
	else
		setPad(pad, "INCUBATE", 24, "", 13, BTN_GREY, true, true, "none")
		setIncLook(plot, "idle")
		sunk = true
	end
	if pad:GetAttribute("Sunk") ~= sunk then pad:SetAttribute("Sunk", sunk) end
	-- FINISH NOW (next to it): active only while a crate is still hatching
	local fb = mz:FindFirstChild("IncubatorFinish")
	local fpad = fb and fb:FindFirstChild("Pad")
	if fpad then
		local busy = d and d.incubating and d.incubating.ends > os.time()
		if busy then
			setPad(fpad, "FINISH NOW", 22, robuxTag("FinishIncubatorProduct") or "", 13, Color3.fromRGB(230, 185, 0), false, false, "ok")
		else
			setPad(fpad, "FINISH NOW", 22, "", 13, BTN_GREY, true, true, "none")
		end
		if fpad:GetAttribute("Sunk") ~= not busy then fpad:SetAttribute("Sunk", not busy) end
	end
end

-- FINISH NOW: the crate in the incubator is ready at once (free for now, like the processor's FINISH NOW)
local function tryFinishIncubator(player)
	local sess = sessions[player]
	if not sess then return false end
	local d = sess.data
	if not d.incubating or d.incubating.ends <= os.time() then return false end
	d.incubating.ends = os.time()
	pushState(player)
	notify(player, "Your crate is ready! Step on COLLECT.", "good")
	return true
end

-- the duck a crate gives, by its chances
local function rollCrate(minTier, maxTier) -- (12-12 f) any duck from the shop's tier up to the big duck's tier
	local rewards = CrateConfig.rangeRewards(minTier, maxTier)
	local r, acc = math.random(), 0
	for _, rw in ipairs(rewards) do
		acc += rw.chance
		if r < acc then return rw.tier end
	end
	return rewards[#rewards].tier
end

local function tryIncubate(player)
	local sess = sessions[player]
	if not sess then return false end
	local d, plot = sess.data, sess.plot
	if d.incubating then
		if os.time() < d.incubating.ends then return false end
		local idx = firstFreeSlot(plot, d)
		if not idx then
			notify(player, "Your lake is full! Make room for the new duck.", "bad")
			return false
		end
		local crateTier = d.incubating.tier
		-- (12-12 f) every duck from the one the shop sells (worst, most likely) up to the big duck's tier (best)
		local lvl = rollCrate(Config.shopTier(d.rebirths), d.central.tier)
		local isNew = not d.discovered[lvl]
		d.incubating = nil
		d.slots[idx] = lvl
		d.discovered[lvl] = true
		spawnDuck(plot, idx, lvl)
		compactLake(plot, d) -- the new duck goes to its tier's place
		local m = plot.incubator and plot.incubator:FindFirstChild("IncubatorCrate")
		if m then m:Destroy() end -- (the hatch animation plays in the middle of the screen)
		setIncubatorStatus(plot, nil)
		Remotes.CrateHatch:FireClient(player, crateTier, lvl, isNew)
		pushState(player)
		return true, lvl
	elseif (d.heldCrate or 0) > 0 then
		local tier = d.heldCrate
		d.heldCrate = 0
		local secs = math.ceil(CrateConfig.incubateSeconds(tier, Config.shopTier(d.rebirths)) / upValue(sess, "IncubatorSpeed")) -- (Incubator Speed upgrade)
		d.incubating = { tier = tier, ends = os.time() + secs, total = secs }
		attachCrateBack(player) -- (removes the crate from the hand)
		incubatorCrate(plot, tier)
		d.crateGuideDone = true
		pushState(player)
		return true
	end
	return false
end

-- CRATE BACKPACK (REWORK 12-12): Remotes.CrateBag(action, index, tier) -> ok, reason
--   "store"    the crate in the hand goes into the backpack (max = Crate Backpack upgrade: 3 .. 12)
--   "incubate" backpack crate #index goes straight into the incubator (when it is free)
--   "hold"     backpack crate #index goes into the hand (when the hand is free)
--   "discard"  backpack crate #index is thrown away
-- index AND tier must match what the server has (a stale menu can't take the wrong crate); every action runs without
-- yielding, so a crate can never be used twice.
local function tryCrateBag(player, action, i, tier)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastBag or 0) < 0.2 then return false, "too fast" end
	sess.lastBag = os.clock()
	local d, plot = sess.data, sess.plot
	d.crateBag = d.crateBag or {}
	local bag = d.crateBag
	local cap = upValue(sess, "CrateBackpack")
	if action == "store" then
		local held = d.heldCrate or 0
		if held <= 0 then return false, "no crate" end
		if cap <= 0 then
			notify(player, "Unlock the Crate Backpack in the Upgrades first!", "bad")
			return false, "locked"
		end
		if #bag >= cap then
			notify(player, "Your crate backpack is full (" .. #bag .. "/" .. cap .. ")! Upgrade it with Golden Feathers.", "bad")
			return false, "full"
		end
		table.insert(bag, held)
		d.heldCrate = 0
		attachCrateBack(player)
		pushState(player)
		notify(player, "Crate stored in your backpack (" .. #bag .. "/" .. cap .. ")", "good")
		return true, "stored"
	end
	i = math.floor(tonumber(i) or 0)
	tier = math.floor(tonumber(tier) or 0)
	if bag[i] == nil or bag[i] ~= tier then return false, "changed" end
	if action == "incubate" then
		if d.incubating then
			notify(player, "The incubator is busy! Collect its crate first.", "bad")
			return false, "busy"
		end
		table.remove(bag, i)
		local secs = math.ceil(CrateConfig.incubateSeconds(tier, Config.shopTier(d.rebirths)) / upValue(sess, "IncubatorSpeed"))
		d.incubating = { tier = tier, ends = os.time() + secs, total = secs }
		incubatorCrate(plot, tier)
		d.crateGuideDone = true
		pushState(player)
		notify(player, CrateConfig.byTier(tier).name .. " is in the incubator!", "good")
		return true, "incubating"
	elseif action == "hold" then
		if (d.heldCrate or 0) > 0 then
			notify(player, "Your hands are full!", "bad")
			return false, "hand full"
		end
		table.remove(bag, i)
		d.heldCrate = tier
		attachCrateBack(player)
		pushState(player)
		return true, "holding"
	elseif action == "discard" then
		table.remove(bag, i)
		pushState(player)
		return true, "discarded"
	end
	return false, "unknown"
end
Remotes.CrateBag.OnServerInvoke = function(player, action, i, tier) return tryCrateBag(player, action, i, tier) end

------------------------------------------------------------
-- DAILY REWARDS (Config.DAILY, 7 days from worse to better). One claim per UTC day; claiming on the day
-- after the last claim continues the streak, otherwise it starts again at day 1 (after day 7 too).
-- Remotes.ClaimDaily (RemoteFunction) -> ok, day / reason, text.
------------------------------------------------------------
local function dailyNext(d)
	local today = Config.dayIndex()
	if d.dailyLast == today then return nil end
	if d.dailyLast == today - 1 and d.dailyStreak < #Config.DAILY then return d.dailyStreak + 1 end
	return 1
end

local function bestDuck(d)
	local best = 1
	for _, lvl in ipairs(d.slots) do if lvl > best then best = lvl end end
	return best
end

local function giveBoost(d, mult, minutes)
	local now = os.time()
	return Lake.giveBoost(d, mult, minutes) -- (12-13: own timer per boost, never adds up; 2..5 min)
end

local function tryClaimDaily(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastDaily or 0) < 1 then return false, "too fast" end
	local d, plot = sess.data, sess.plot
	local day = dailyNext(d)
	if not day then return false, "claimed" end
	sess.lastDaily = os.clock()
	local r = Config.scaleReward(Config.DAILY[day], d.rebirths) -- (better with every Rebirth)
	local text = grantReward(player, sess, r)
	if r.feathers then
		d.feathers += r.feathers
		text ..= "  +" .. r.feathers .. " Golden Feathers"
	end
	if Config.WHEEL_SPINS_PER_DAILY > 0 then -- (12-08: 0 = the Daily Reward gives no wheel spin any more)
		d.wheelSpins = (d.wheelSpins or 0) + Config.WHEEL_SPINS_PER_DAILY
		text ..= "  +" .. Config.WHEEL_SPINS_PER_DAILY .. " Wheel Spin"
	end
	d.dailyStreak = day
	-- LOGIN STREAK: days in a row (no cap; the reward days cycle 1..7 but the streak keeps counting)
	d.loginStreak = (d.dailyLast == Config.dayIndex() - 1) and ((d.loginStreak or 0) + 1) or 1
	d.bestStreak = math.max(d.bestStreak or 0, d.loginStreak)
	d.dailyLast = Config.dayIndex()
	pushState(player)
	notify(player, "Day " .. day .. " reward: " .. text, "good")
	return true, day, text
end
-- gives one reward ({ kind = coins / feathers / boost / crate / duck, ... }) and returns its text
-- (REWORK 12-12) 2nd return value: { kind, amount, tier } of what was given (the Duck Index reward reveal shows it)
grantReward = function(player, sess, r)
	local d, plot = sess.data, sess.plot
	local text = ""
	local info = { kind = r.kind }
	if r.kind == "coins" then
		local amount = math.max(r.min or 0, math.floor(processedIncome(sess) * cashMult(sess) * r.minutes * 60))
		d.coins += amount
		d.totalEarned += amount
		text = "+" .. Config.format(amount) .. " Coins"
		info.amount = amount
	elseif r.kind == "feathers" then
		d.feathers += r.amount
		text = "+" .. r.amount .. " Golden Feathers"
		info.amount = r.amount
	elseif r.kind == "boost" then
		local mins = giveBoost(d, r.mult, r.minutes)
		text = "x" .. r.mult .. " Coins for " .. mins .. " min"
		info.amount = r.mult; info.minutes = r.minutes
	elseif r.kind == "crate" then
		local tier = math.max(bestDuck(d), d.central and d.central.tier or 1)
		local name = CrateConfig.byTier(tier).name
		info.tier = tier
		if (d.heldCrate or 0) == 0 then
			d.heldCrate = tier
			attachCrateBack(player)
			text = name .. " (in your hand)"
		elseif (plot.cratesInWorld or 0) < CrateConfig.MAX_IN_WORLD then
			plot.cratesInWorld = (plot.cratesInWorld or 0) + 1
			placeInBox(plot, tier)
			text = name .. " (in your egg box)"
		else
			d.feathers += Config.DAILY_FALLBACK_FEATHERS
			text = "+" .. Config.DAILY_FALLBACK_FEATHERS .. " Golden Feathers (no room for a crate)"
		end
	elseif r.kind == "spins" then
		d.wheelSpins = (d.wheelSpins or 0) + r.amount
		text = "+" .. r.amount .. (r.amount == 1 and " Wheel Spin" or " Wheel Spins")
		info.amount = r.amount
	elseif r.kind == "duck" then
		local lvl = math.min(NUM_LEVELS, Config.shopTier(d.rebirths) + (r.plus or 1), d.central.tier) -- (never above the big duck)
		local idx = firstFreeSlot(plot, d)
		if idx then
			d.slots[idx] = lvl
			d.discovered[lvl] = true
			spawnDuck(plot, idx, lvl)
			compactLake(plot, d)
			text = "a " .. Config.Levels[lvl].name .. "!"
			info.tier = lvl
		else
			d.feathers += Config.DAILY_FALLBACK_FEATHERS
			text = "+" .. Config.DAILY_FALLBACK_FEATHERS .. " Golden Feathers (your lake is full)"
			info = { kind = "feathers", amount = Config.DAILY_FALLBACK_FEATHERS }
		end
	end
	return text, info
end
Remotes.ClaimDaily.OnServerInvoke = function(player) return tryClaimDaily(player) end

-- SETTINGS (music / sound effects / brightness sliders 0..1, and the jukebox song): only numbers are kept, clamped;
-- nothing in the game depends on them, so they can't be abused. A few saves per second at most.
local function saveSettings(player, music, sfx, bright, song, loop, favs, favOnly)
	local sess = sessions[player]
	if not sess then return false end
	if os.clock() - (sess.lastSettings or 0) < 0.25 then return false end
	sess.lastSettings = os.clock()
	local function v01(x, def) x = tonumber(x); if not x or x ~= x then return def end return math.clamp(x, 0, 1) end
	local st = sess.data.settings or {}
	st.music, st.sfx, st.bright = v01(music, st.music or 0.7), v01(sfx, st.sfx or 0.8), v01(bright, st.bright or 0.5)
	if song ~= nil then st.song = math.clamp(math.floor(tonumber(song) or 0), 0, 99) end
	if loop ~= nil then st.loop = loop == true end
	local oldFavs, oldFavOnly = st.favs, st.favOnly
	if favOnly ~= nil then st.favOnly = favOnly == true end
	if favs ~= nil then local f = tonumber(favs); if f and f == f then st.favs = math.clamp(math.floor(f), 0, 2 ^ 20 - 1) end end
	if st.favs ~= oldFavs or st.favOnly ~= oldFavOnly then st.musicSet = true end -- (12-13: their own choice from now on)
	sess.data.settings = st
	return true
end
Remotes.SaveSettings.OnServerEvent:Connect(saveSettings)
-- (12-11) TIME OF DAY setting (Settings window): 0 = follow the player's own clock / time zone (default), 1 morning,
-- 2 day, 3 sunset, 4 night. Saved with the settings; the client (LocalDayNight) applies it locally.
do
	local r = Remotes:FindFirstChild("SaveTimeMode") or Instance.new("RemoteEvent")
	r.Name = "SaveTimeMode"
	r.Parent = Remotes
	r.OnServerEvent:Connect(function(player, mode)
		local sess = sessions[player]
		if not sess then return end
		mode = tonumber(mode)
		if not mode or mode ~= mode then return end
		sess.data.settings = sess.data.settings or {}
		sess.data.settings.time = math.clamp(math.floor(mode), 0, 4)
		player:SetAttribute("SetTime", sess.data.settings.time)
	end)
end
-- (12-13) WALK SPEED setting (Settings window, only after the speed code): x1..x2 in steps of 0.1
do
	local r = Remotes:FindFirstChild("SaveWalkSpeed") or Instance.new("RemoteEvent")
	r.Name = "SaveWalkSpeed"
	r.Parent = Remotes
	r.OnServerEvent:Connect(function(player, v)
		local sess = sessions[player]
		if not sess or not sess.data.speedUnlocked then return end
		if os.clock() - (sess.lastSpeed or 0) < 0.2 then return end
		sess.lastSpeed = os.clock()
		v = tonumber(v)
		if not v or v ~= v then return end
		sess.data.settings = sess.data.settings or {}
		sess.data.settings.speed = math.clamp(math.floor(v * 10 + 0.5) / 10, 1, 2)
		Lake.applySpeed(player, sess.data)
		player:SetAttribute("SetSpeed", sess.data.settings.speed)
	end)
end


-- LUCKY WHEEL: the free spin of the day first, then the earned spins. The prize is picked HERE (weighted,
-- Config.WHEEL) and given at once; the client only animates the wheel to that segment.
-- Returns ok, segment index / reason, text.
-- a reward + its extra Golden Feathers / wheel spins (Playtime and Duck Index rewards)
local function grantWithExtras(player, sess, r)
	local d = sess.data
	local text, info = grantReward(player, sess, r)
	local items = { info } -- (REWORK 12-12) every part of the reward, for the reveal animation
	if r.feathers then
		d.feathers += r.feathers; text ..= "  +" .. r.feathers .. " Golden Feathers"
		table.insert(items, { kind = "feathers", amount = r.feathers })
	end
	if r.spins then
		d.wheelSpins = (d.wheelSpins or 0) + r.spins; text ..= "  +" .. r.spins .. (r.spins == 1 and " Wheel Spin" or " Wheel Spins")
		table.insert(items, { kind = "spins", amount = r.spins })
	end
	return text, items
end
-- PLAYTIME: seconds played today (UTC day); counted in the main loop while the player is online
local function playtimeTick(sess, dt)
	local d = sess.data
	local today = Config.dayIndex()
	if d.playDay ~= today then
		d.playDay = today; d.playSecs = 0; d.playClaimed = {}
		if sess.plot.owner then pushState(sess.plot.owner) end
	end
	d.playSecs = math.min(86400, (d.playSecs or 0) + dt)
	local every = Config.COMMUNITY.everySecs
	if (d.commSecs or 0) < every then
		d.commSecs = math.min(every, (d.commSecs or 0) + dt)
		if d.commSecs >= every and sess.plot.owner then sess.plot.owner:SetAttribute("CommSecs", every) end -- (READY on the sign)
		local mins = math.ceil((every - d.commSecs) / 60)
		if sess.commMins ~= mins and sess.plot.owner then sess.commMins = mins; refreshMachinePads(sess.plot, sess) end
	end
	d.timePlayed = (d.timePlayed or 0) + dt
	sess.statTick = (sess.statTick or 0) + dt
	if sess.statTick >= 30 and sess.plot.owner then -- (the Time Played board reads this)
		sess.statTick = 0
		sess.plot.owner:SetAttribute("StatTime", math.floor(d.timePlayed))
		sess.plot.owner:SetAttribute("WeekTime", weekStat(d, "time", d.timePlayed))
	end
end
local function tryClaimPlaytime(player, i)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	i = math.floor(tonumber(i) or 0)
	local r = Config.PLAYTIME[i]
	if not r then return false, "unknown" end
	if os.clock() - (sess.lastPlayClaim or 0) < 0.4 then return false, "too fast" end
	local d = sess.data
	playtimeTick(sess, 0)
	if d.playClaimed[i] then return false, "claimed" end
	if (d.playSecs or 0) < r.at * 60 then return false, "not yet" end
	sess.lastPlayClaim = os.clock()
	d.playClaimed[i] = true
	local text = grantWithExtras(player, sess, Config.scaleReward(r, d.rebirths)) -- (better with every Rebirth)
	pushState(player)
	notify(player, "Playtime reward: " .. text, "good")
	return true, text
end
local function discoveredTotal(d)
	local c = 0
	for l = 1, NUM_LEVELS do if d.discovered[l] then c += 1 end end
	return c
end
-- DUCK INDEX REWARDS: the next one (in order) once enough ducks are discovered
local function tryClaimIndex(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastIndexClaim or 0) < 0.4 then return false, "too fast" end
	local d = sess.data
	local r = Config.INDEX_REWARDS[(d.indexClaimed or 0) + 1]
	if not r then return false, "all claimed" end
	if discoveredTotal(d) < r.need then return false, "not yet" end
	sess.lastIndexClaim = os.clock()
	d.indexClaimed = (d.indexClaimed or 0) + 1
	local text, items = grantWithExtras(player, sess, r)
	pushState(player)
	-- (REWORK 12-12) the client shows the rewards like a crate opening (1 in the middle, 2 left / right, more in a row)
	Remotes.IndexReward:FireClient(player, d.indexClaimed, items)
	return true, text, items
end
for name, fn in pairs({ ClaimPlaytime = tryClaimPlaytime, ClaimIndex = tryClaimIndex }) do
	local rf = Remotes:FindFirstChild(name) or Instance.new("RemoteFunction")
	rf.Name = name
	rf.Parent = Remotes
	rf.OnServerInvoke = function(player, a1) return fn(player, a1) end
end

local wheelPrizeRemote = Remotes:FindFirstChild("WheelPrize") or Instance.new("RemoteEvent")
wheelPrizeRemote.Name = "WheelPrize"
wheelPrizeRemote.Parent = Remotes
local function pickWheel()
	local total = 0
	for _, p in ipairs(Config.WHEEL) do total += p.weight end
	local r = math.random() * total
	for i, p in ipairs(Config.WHEEL) do
		r -= p.weight
		if r < 0 then return i end
	end
	return 1
end
local function trySpinWheel(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if sess.wheelPending or os.clock() - (sess.lastSpin or 0) < Config.WHEEL_GRANT_DELAY + 0.5 then return false, "too fast" end -- (one spin at a time)
	local d = sess.data
	local today = Config.dayIndex()
	if d.wheelFreeDay ~= today then
		d.wheelFreeDay = today
	elseif (d.wheelSpins or 0) > 0 then
		d.wheelSpins -= 1
	else
		return false, "no spins"
	end
	sess.lastSpin = os.clock()
	local i = pickWheel()
	-- the prize is only GIVEN after the wheel has stopped and "YOU WON" is on the screen (Config.WHEEL_GRANT_DELAY);
	-- then the client gets its exact text (Remotes.WheelPrize). Leaving earlier still gives it (onPlayerRemoving).
	local pending = { i = i }
	sess.wheelPending = pending
	pushState(player) -- (the spin is used now)
	task.delay(Config.WHEEL_GRANT_DELAY, function() flushWheel(player, sess, pending) end)
	return true, i
end
-- gives the pending Lucky Wheel prize (once) and adds it to the history
flushWheel = function(player, sess, pending)
	if not pending or pending.done or sess.wheelPending ~= pending then return nil end
	pending.done = true
	sess.wheelPending = nil
	local text = grantReward(player, sess, Config.scaleReward(Config.WHEEL[pending.i], sess.data.rebirths)) -- (better with every Rebirth)
	local h = sess.data.wheelHistory or {}
	table.insert(h, 1, { p = pending.i, t = text, at = os.time() })
	while #h > Config.WHEEL_HISTORY do table.remove(h) end
	sess.data.wheelHistory = h
	if player.Parent then
		pushState(player)
		wheelPrizeRemote:FireClient(player, pending.i, text)
	end
	return text
end
local spinRemote = Remotes:FindFirstChild("SpinWheel") or Instance.new("RemoteFunction")
spinRemote.Name = "SpinWheel"
spinRemote.Parent = Remotes
spinRemote.OnServerInvoke = function(player, action, n)
	if action == "buy" then
		-- spin packs (Robux) are not on sale yet; in Studio / for the creator they add spins to test the wheel
		local sess = sessions[player]
		if sess and (RunService:IsStudio() or player.UserId == game.CreatorId) and (n == 2 or n == 5 or n == 10) then
			sess.data.wheelSpins = (sess.data.wheelSpins or 0) + n
			pushState(player)
			return true, "test"
		end
		return false, "soon"
	end
	return trySpinWheel(player)
end

-- Studio only: ServerStorage.CrateDebug:Invoke(player, "drop" | "box", tier?) to test without waiting
if RunService:IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "CrateDebug"
	dbg.OnInvoke = function(player, what, tier)
		local sess = sessions[player]
		if not sess then return "no session" end
		local plot = sess.plot
		if what == "box" then
			if (plot.cratesInWorld or 0) >= CrateConfig.MAX_IN_WORLD then return "full" end
			plot.cratesInWorld = (plot.cratesInWorld or 0) + 1
			placeInBox(plot, tier or 1)
			return "ok"
		elseif what == "drop" then
			for idx, lvl in pairs(sess.data.slots) do
				if lvl > 0 then
					local ok = trySpawnCrate(plot, idx, lvl, plot.routes[idx])
					return ok and "ok" or "full"
				end
			end
			return "no ducks"
		end
		if what == "duck" then -- a duck of this tier on the first free lily pad (and its eggs come with it)
			local idx = firstFreeSlot(plot, sess.data)
			if not idx then return "full" end
			sess.data.slots[idx] = tier or 1
			sess.data.discovered[tier or 1] = true
			spawnDuck(plot, idx, tier or 1)
			compactLake(plot, sess.data)
			pushState(player)
			return "ok"
		end
		if what == "timer" then -- the next timed crate drops within a second
			sess.data.crateTimer = CrateConfig.SPAWN_SECONDS - 0.5
			return "timer"
		end
		if what == "ready" and sess.data.incubating then
			sess.data.incubating.ends = os.time()
			return "ready"
		end
		return (plot.cratesInWorld or 0) .. " in world"
	end
	dbg.Parent = game:GetService("ServerStorage")
end

------------------------------------------------------------
-- Join / leave
------------------------------------------------------------
local function teleportToPlot(player)
	local sess = sessions[player]
	local char = player.Character
	if not sess or not char then return end
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not root then return end
	-- standing up first: a seated player would drag the seat (and its bench parts) along with the teleport
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local seat = hum.SeatPart
		if seat then
			local w = seat:FindFirstChild("SeatWeld")
			if w then w:Destroy() end
		end
		hum.Sit = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	local target = sess.plot.spawn.CFrame + Vector3.new(0, 3, 0)
	char:PivotTo(target)
	root.AssemblyLinearVelocity = Vector3.zero
	-- SPAWN EFFECT: a burst of sparkles and a ring of light where the player arrives
	local fx = Instance.new("Part")
	fx.Name = "SpawnFX"
	fx.Anchored = true; fx.CanCollide = false; fx.CanQuery = false; fx.CanTouch = false
	fx.Transparency = 1
	fx.Size = Vector3.new(1, 1, 1)
	fx.CFrame = CFrame.new(sess.plot.spawn.Position + Vector3.new(0, 0.5, 0))
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140), Color3.fromRGB(120, 220, 255))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.6, 1.1)
	pe.Speed = NumberRange.new(8, 14)
	pe.SpreadAngle = Vector2.new(180, 30)
	pe.Acceleration = Vector3.new(0, 6, 0)
	pe.Enabled = false
	pe.Parent = fx
	local ring = Instance.new("Part")
	ring.Name = "SpawnRing"
	ring.Anchored = true; ring.CanCollide = false; ring.CanQuery = false; ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 230, 120)
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.15, 1, 1)
	ring.CFrame = CFrame.new(sess.plot.spawn.Position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = fx
	fx.Parent = workspace
	pe:Emit(45)
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.15, 9, 9), Transparency = 1 }):Play()
	Debris:AddItem(fx, 1.5)
end

local function onPlayerAdded(player)
	local plot
	for _, p in ipairs(plots) do
		if not p.owner then plot = p; break end
	end
	if not plot then
		player:Kick("This server is full (all 6 farms are taken). Please try another server!")
		return
	end
	plot.owner = player
	plot.generation += 1

	local data, canSave, freshStart = loadData(player)
	if not player.Parent then plot.owner = nil; return end

	-- (REWORK 12-12) a new player starts with the big central duck only (data.central): the first small duck is bought
	-- in the guide (step 1). Ducks saved on spots that are not used any more are moved to free spots.
	data.starterDuck = nil
	moveStrayDucks(plot, data)
	if data.legacyDucks then
		for lvl = NUM_LEVELS, 1, -1 do
			for _ = 1, math.floor(tonumber(data.legacyDucks[lvl]) or 0) do
				local idx = firstFreeSlot(plot, data)
				if idx then
					data.slots[idx] = lvl
					data.discovered[lvl] = true
				end
			end
		end
		data.legacyDucks = nil
	end

	local sess = {
		plot = plot, data = data, canSave = canSave,
		storedCount = 0, storedValue = 0,     -- eggs waiting in the collector bin
		storedByLevel = newCounts(),          -- [level] = eggs of that type in the bin
		boxCapacity = Config.BOX_CAPACITY,    -- eggs the box can hold (an upgrade can raise this later)
		sky = { storedCount = 0, storedValue = 0, storedByLevel = newCounts() }, -- (12-12 g) the Sky Pond's box
		skyCapacity = Config.BOX_CAPACITY,
		carriedCount = 0, carriedValue = 0,   -- eggs the player picked up (sold later)
		carriedByLevel = newCounts(),
		carriedBonus = newCounts(),           -- extra worth of the golden eggs carried, per type (sum of mult - 1)
		procQueue = {},                       -- egg levels waiting in the Egg Processor (first = being processed)
		procValues = {},                      -- coins still in the tower per entry (parallel to procQueue)
		procTotals = {},                      -- each entry's coins when deposited (belt animation only)
		procLast = 0,                         -- server time the tower -> cash machine transfer was last counted
		procEntryId = 0,                      -- +1 every time the front entry changes (belt animation)
		procReady = 0,                        -- coins in the cash machine (before the coin multipliers)
		procCapacity = Config.PROCESSOR_CAPACITY, -- (an upgrade can raise this later)
		lastBuy = 0, lastFuse = 0, lastCollect = 0, lastCode = 0, lastMachine = 0,
		infiniteCoins = false,               -- set by the INFINITECOINS dev code (this session only)
		redeemed = {},                       -- codes redeemed this session
	}
	sessions[player] = sess
	-- Studio + Config.STUDIO_TEST_BUYING: the passes you own (as the creator) are ignored, so buying can be tried
	local ignoreOwned = RunService:IsStudio() and Config.STUDIO_TEST_BUYING == true
	-- permanent x2 Coins game pass (checked on the server; never trusted from the client)
	if Config.X2_CASH.gamePassId > 0 and not ignoreOwned then
		task.spawn(function()
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.X2_CASH.gamePassId)
			if ok and owns and sessions[player] == sess then sess.x2Cash = true; pushState(player) end
		end)
	end
	if Config.ROBUX.AutoCollectPass > 0 and not ignoreOwned then
		task.spawn(function()
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.ROBUX.AutoCollectPass)
			if ok and owns and sessions[player] == sess then sess.autoPass = true; pushState(player) end
		end)
	end
	if Config.DEPOSIT_X2.gamePassId > 0 and not ignoreOwned then
		task.spawn(function()
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.DEPOSIT_X2.gamePassId)
			if ok and owns and sessions[player] == sess then sess.x2Eggs = true; pushState(player) end
		end)
	end
	-- passes received as a gift (Coin Shop gifts / Studio tests)
	local gp = ignoreOwned and {} or (data.giftedPasses or {})
	if gp.X2Coins then sess.x2Cash = true end
	if gp.X2Eggs then sess.x2Eggs = true end
	if gp.AutoCollect then sess.autoPass = true end
	for key, flag in pairs(Lake.NEW_PASS_FLAG) do -- (12-13) Auto Coins / Auto Transform / Buy Max
		if gp[key] then sess[flag] = true end
		local id = Config.shopId(key)
		if id > 0 and not ignoreOwned then
			task.spawn(function()
				local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
				if ok and owns and sessions[player] == sess then sess[flag] = true; pushState(player) end
			end)
		end
	end
	applyUpgrades(sess)        -- box / queue capacity from the upgrades
	restoreSession(sess, data) -- inventory + Egg Processor from the save (resumes now that the player is back)
	player:SetAttribute("Plot", plot.index)
	player:SetAttribute("GuideStep", data.guideStep or 5)

	-- OFFLINE EARNINGS: kept as PENDING; the WELCOME BACK window shows them (time away, eggs laid, coins) with
	-- CLAIM (free) or CLAIM x2 (Robux product OfflineX2). Leaving without claiming pays them x1 (never lost).
	if data.lastSeen then
		local secs = math.clamp(os.time() - data.lastSeen, 0, Config.OFFLINE_MAX_SECONDS)
		local eggs, byLevel = offlineEggs(sess, secs)
		if eggs > 0 and secs >= 60 then
			sess.offlinePending = { eggs = eggs, byLevel = byLevel, secs = secs }
			if pushOffline then pushOffline(player, sess) end
		end
	end

	rebuildPlot(plot, data)
	compactLake(plot, data) -- old saves may have gaps
	pushState(player)

	player.CharacterAdded:Connect(function()
		task.wait(0.1)
		teleportToPlot(player)
		attachCrateBack(player)
		if sessions[player] then Lake.applySpeed(player, sessions[player].data) end -- (12-13 speed code)
	end)
	if player.Character then task.spawn(function() teleportToPlot(player); attachCrateBack(player); if sessions[player] then Lake.applySpeed(player, sessions[player].data) end end) end
	if freshStart then
		notify(player, "STUDIO: fresh start (nothing is saved)", "info")
	elseif not canSave then
		notify(player, "Your progress could not be loaded. Rejoin later so you don't lose data.", "bad")
	end
end

local function onPlayerRemoving(player)
	local sess = sessions[player]
	if not sess then return end
	-- the processed coins stay pending (saved as procReady): they are only paid by COLLECT
	if sess.wheelPending then flushWheel(player, sess, sess.wheelPending) end -- (a prize still on the wheel is given)
	if payOfflineOnLeave then pcall(payOfflineOnLeave, player, sess) end -- (offline coins not claimed: paid x1, never lost)
	saveData(player)
	local plot = sess.plot
	procSync(plot, nil)
	plot.owner = nil
	plot.generation += 1
	rebuildPlot(plot, nil)
	sessions[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, plot in ipairs(plots) do rebuildPlot(plot, nil) end
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

game:BindToClose(function()
	local pending = 0
	for player in pairs(sessions) do
		pending += 1
		task.spawn(function() pcall(saveData, player); pending -= 1 end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < (RunService:IsStudio() and 2 or 25) do task.wait(0.1) end
end)

task.spawn(function()
	while true do
		task.wait(Config.AUTOSAVE_SECONDS)
		for player in pairs(sessions) do task.spawn(saveData, player) end
	end
end)

------------------------------------------------------------
-- Actions (called by RemoteEvents; a UI will use them later)
------------------------------------------------------------
-- DUCK PURCHASES (BUY 1 / 5 / 25 / 100 buttons + BuyDuck remote): buys exactly n ducks of the player's
-- purchase tier, or nothing. The total is the SUM of the n individual increasing prices
-- (Config.buyCost); the free lake spots and the coins for ALL of them are checked first, so a failed
-- purchase never charges anything. Runs without yielding (no duplicate purchases). Every duck bought
-- raises that type's purchase counter (fusions never do). Returns bought, reason, cost.
local function buyDucks(player, n, quiet)
	local sess = sessions[player]
	if not sess then return 0, "no session" end
	n = math.floor(tonumber(n) or 0)
	if n < 1 or n > 100 then return 0, "bad amount" end
	local d, plot = sess.data, sess.plot
	local tier = Config.shopTier(d.rebirths) -- (REWORK 12-12: the shop sells the Rebirth's tier)
	d.buyTier = tier
	local name = Config.Levels[tier].name
	local free = 0
	for k = 1, d.unlocked do
		if d.slots[plot.slotOrder[k] ] == 0 then free += 1 end
	end
	if free < n then
		if quiet then return 0, "full" end
		notify(player, "Not enough room in your lake for " .. n .. (n == 1 and " duck" or " ducks") .. " (" .. free .. " free spots)! MERGE or TRANSFORM first.", "bad")
		return 0, "full"
	end
	local cost = Config.buyCost(tier, d.purchases[tier], n, math.max(0, d.central.tier - tier), d.rebirths)
	if not sess.infiniteCoins and d.coins < cost then
		if not quiet then notify(player, "You need " .. Config.format(cost) .. " coins to buy " .. n .. "x " .. name .. "!", "bad") end
		return 0, "coins", cost
	end
	if not sess.infiniteCoins then d.coins -= cost end
	d.purchases[tier] += n
	for _ = 1, n do
		local idx = firstFreeSlot(plot, d)
		d.slots[idx] = tier
		spawnDuck(plot, idx, tier)
	end
	compactLake(plot, d)
	d.discovered[tier] = true
	pushState(player)
	if not quiet then notify(player, "Bought " .. n .. "x " .. name .. "!", "good") end
	Remotes.Sfx:FireClient(player, "buy") -- (sound on this player's client only)
	guideAdvance(player, 1)
	return n, "ok", cost
end

local function tryBuy(player)
	return buyDucks(player, 1)
end

-- EGG PROCESSOR: puts the carried eggs in the queue (most valuable first) up to the free room;
-- the rest stays in the inventory. Runs without yielding: an egg can never be deposited twice.
-- Returns the number of eggs deposited and a reason (used by the Studio tests).
-- coins still in the tower for every queue entry (parallel to procQueue; rebuilt from the egg values if broken)
procVals = function(sess)
	local pv = sess.procValues
	if type(pv) ~= "table" or #pv ~= #sess.procQueue then
		pv = {}
		for k, lvl in ipairs(sess.procQueue) do pv[k] = Config.Levels[lvl].eggValue end
		sess.procValues = pv
	end
	if type(sess.procTotals) ~= "table" or #sess.procTotals ~= #pv then sess.procTotals = table.clone(pv) end
	return pv
end
local function popEntry(sess)
	table.remove(sess.procQueue, 1)
	table.remove(sess.procValues, 1)
	table.remove(sess.procTotals, 1)
	sess.procEntryId = (sess.procEntryId or 0) + 1
end
-- moves up to `budget` coins from the tower into the cash machine (front entry first), never above the
-- Cash Storage limit. Returns the coins moved and how many entries were finished.
local function moveCoins(sess, budget)
	local pv = procVals(sess)
	local room = cashCap(sess) - sess.procReady
	local amount = math.min(budget, math.max(0, room))
	local moved, finished = 0, 0
	while amount > 0 and #pv > 0 do
		local take = math.min(amount, pv[1])
		pv[1] -= take
		sess.procReady += take
		moved += take
		amount -= take
		if pv[1] <= 1e-9 then popEntry(sess); finished += 1 end
	end
	while #pv > 0 and pv[1] <= 1e-9 do popEntry(sess); finished += 1 end -- (empty entries)
	return moved, finished
end
-- counts the transfer since the last call (procRate coins per second of server time)
local function drain(sess, now)
	now = now or workspace:GetServerTimeNow()
	local dt = math.max(0, now - (sess.procLast or now))
	sess.procLast = now
	if #sess.procQueue == 0 then return 0, 0 end
	return moveCoins(sess, procRate(sess) * dt)
end
local function eggMultNow()
	return workspace:GetAttribute("EggMultiplier") or 1
end

local function tryDeposit(player)
	local sess = sessions[player]
	if not sess then return 0, "no session" end
	local q = sess.procQueue
	if sess.carriedCount <= 0 then
		notify(player, "You have no eggs! Collect eggs from your egg box first.", "bad")
		return 0, "no eggs"
	end
	local room = sess.procCapacity - #q
	if room <= 0 then
		notify(player, "The Egg Processor is full! Wait for it to process some eggs.", "bad")
		return 0, "full"
	end
	drain(sess) -- (what was processed so far is counted before the queue changes)
	local added = 0
	local pv = procVals(sess)
	local mult = eggMultNow()
	local boost = eggBoost(sess) * upValue(sess, "EggValue") * friendMult(sess, "deposit") -- x2 EGGS button, the Egg Value upgrade, friends
	local value = sess.carriedValue -- (the number shown in the egg basket)
	local deposited = 0
	local baseSum = 0 -- the deposited eggs' own worth (golden bonus included), before any multiplier
	local first = #q + 1 -- (first new entry)
	sess.carriedBonus = sess.carriedBonus or newCounts()
	for lvl = NUM_LEVELS, 1, -1 do
		-- the golden eggs' extra worth of this type is shared out over its eggs (each entry keeps its part)
		local per = sess.carriedByLevel[lvl] > 0 and sess.carriedBonus[lvl] / sess.carriedByLevel[lvl] or 0
		while sess.carriedByLevel[lvl] > 0 and added < room do
			sess.carriedByLevel[lvl] -= 1
			sess.carriedCount -= 1
			sess.carriedBonus[lvl] = math.max(0, sess.carriedBonus[lvl] - per)
			local v = Config.Levels[lvl].eggValue * (1 + per) * mult * boost
			baseSum += Config.Levels[lvl].eggValue * (1 + per)
			table.insert(q, lvl)
			table.insert(pv, v)
			table.insert(sess.procTotals, v)
			deposited += v
			added += 1
		end
		if sess.carriedByLevel[lvl] == 0 then sess.carriedBonus[lvl] = 0 end
	end
	-- WHOLE COINS: the deposit is always a whole number, rounded UP (8 eggs' worth at x1.2 = 9.6 -> 10). Every
	-- entry gets a whole number too: their floors, +1 on the first ones until the sum is that total.
	local function clean(x) return math.floor(x * 1e6 + 0.5) / 1e6 end -- (float noise: 10 x 1.1 is 11, not 11.000001)
	local total = math.ceil(clean(deposited))
	local sum = 0
	for k = first, #q do
		pv[k] = math.floor(clean(pv[k]))
		sum += pv[k]
	end
	local k = first
	while sum < total and k <= #q do pv[k] += 1; sum += 1; k += 1 end
	for j = first, #q do sess.procTotals[j] = pv[j] end
	deposited = total
	sess.carriedValue = 0 -- (recounted: no rounding drift)
	for l = 1, NUM_LEVELS do sess.carriedValue += (sess.carriedByLevel[l] + sess.carriedBonus[l]) * Config.Levels[l].eggValue end
	pushState(player)
	-- e.g. "Deposited 50 → 132 Eggs" + a 2nd line with the multipliers used: "x2 EGGS!  x1.2 Island  x1.1 Egg Value".
	-- Only the eggs that really went in are counted (a full processor leaves the rest in the basket).
	local function mx(m) local s = string.format("%.2f", m):gsub("0+$", ""):gsub("%.$", ""); return "x" .. s end
	local tags = {}
	if eggBoost(sess) > 1 then table.insert(tags, mx(eggBoost(sess)) .. " EGGS!") end
	if math.abs(mult - 1) > 1e-6 then table.insert(tags, mx(mult) .. " Island") end
	local ev = upValue(sess, "EggValue")
	if ev > 1 + 1e-6 then table.insert(tags, mx(ev) .. " Egg Value") end
	local fm = friendMult(sess, "deposit")
	if fm > 1 + 1e-6 then table.insert(tags, mx(fm) .. " Friends") end
	local base = math.floor(baseSum + 0.5)
	local msg
	if #tags == 0 then
		msg = "Deposited " .. Config.format(deposited) .. " Eggs"
	else
		msg = "Deposited " .. Config.format(base) .. " → " .. Config.format(deposited) .. " Eggs\n" .. table.concat(tags, "   ")
	end
	notify(player, msg, "deposit")
	Remotes.PadFX:FireClient(player, "deposit", added) -- eggs burst around the player and fly back in
	guideAdvance(player, 3)
	return added, "ok"
end

-- x2 EGGS (shop): a boost that doubles the coins of processed eggs. Not sold yet (Config.DEPOSIT_X2.available),
-- so the button only says so. Returns ok, reason.
tryDepositX2 = function(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if not Config.DEPOSIT_X2.available then
		notify(player, "x2 Eggs is coming soon!", "info")
		return false, "unavailable"
	end
	if Config.DEPOSIT_X2.gamePassId > 0 then
		if sess.x2Eggs or sess.data.depositX2 then return false, "owned" end
		Remotes.OpenShop:FireClient(player, "X2Eggs") -- (passes are bought in the Coin Shop)
		return true, "shop"
	end
	-- no game pass yet: in Studio (or for the creator) the button switches the boost on / off to test it
	if RunService:IsStudio() or player.UserId == game.CreatorId then
		sess.x2Eggs = not sess.x2Eggs
		pushState(player)
		notify(player, sess.x2Eggs and "TEST: x2 Eggs ON" or "TEST: x2 Eggs OFF", "good")
		return true, "test"
	end
	notify(player, "x2 Eggs is coming soon!", "info")
	return false, "not for sale"
end

-- runs every step: the tower keeps moving procRate coins per second into the cash machine (the clients draw
-- it smoothly from the last sync; a sync is sent when an entry finishes or the cash machine gets full)
local function processEggs(player, sess)
	if #sess.procQueue == 0 then sess.procLast = workspace:GetServerTimeNow(); return end
	local _, finished = drain(sess)
	local full = #sess.procQueue > 0 and sess.procReady >= cashCap(sess) - 1e-6
	local changed = finished > 0
	if full ~= (sess.procFull == true) then sess.procFull = full; changed = true end
	if changed then pushState(player) end
end

-- FINISH NOW (tower): every egg still in the processor is finished at once; its coins are ready to COLLECT
local function tryFinishNow(player)
	local sess = sessions[player]
	if not sess then return 0 end
	local q = sess.procQueue
	if #q == 0 then
		notify(player, "Nothing to finish. Deposit eggs first!", "bad")
		return 0
	end
	drain(sess)
	if sess.procReady >= cashCap(sess) - 1e-6 then
		notify(player, "The cash machine is full! Collect your cash first.", "bad")
		return 0
	end
	local _, n = moveCoins(sess, math.huge) -- (everything that fits in the cash machine)
	pushState(player)
	if #q > 0 then
		notify(player, "Finished " .. n .. (n == 1 and " egg" or " eggs") .. " - the cash machine is full! Collect your cash.", "good")
	else
		notify(player, "Finished " .. n .. (n == 1 and " egg" or " eggs") .. "! Collect your cash.", "good")
	end
	return n
end

-- COLLECT: the processed coins go to the player's coins
local function tryCollectCoins(player, quiet) -- (quiet: the Auto Coins pass - no message, no burst)
	local sess = sessions[player]
	if not sess then return 0 end
	drain(sess) -- (everything moved into the cash machine up to now can be collected, finished egg or not)
	local whole = math.floor(sess.procReady + 1e-9)
	if whole <= 0 then
		if quiet then return 0 end
		notify(player, #sess.procQueue > 0 and "No coins in the cash machine yet - wait a moment!" or "No coins to collect. Deposit eggs first!", "bad")
		return 0
	end
	sess.procReady = math.max(0, sess.procReady - whole) -- (a part of a coin stays for next time)
	local gain = math.floor(whole * cashMult(sess)) -- the coin multipliers count only here
	sess.data.coins += gain
	sess.data.totalEarned += gain
	pushState(player)
	if quiet then return gain end
	notify(player, "+" .. Config.format(gain) .. " coins!", "good")
	Remotes.Sfx:FireClient(player, "collect")
	Remotes.PadFX:FireClient(player, "collect", gain) -- coins burst around the player and fly back in
	guideAdvance(player, 4)
	return gain
end

-- Fusion: FUSE_COUNT identical ducks (same level) of the player's OWN lake -> 1 duck of the next level.
-- Called with either a level ("fuse any 3 of this level") or exact slot indices (slotA, slotB, slotC).
-- Everything is validated on the server and runs without yielding, so it can't be duplicated by
-- spamming the remote: the 3 ducks are removed and the new duck is created in the same step.
-- Returns ok, message (used by the Studio tests).
local function tryFuse(player, a, b, c)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	local d, plot = sess.data, sess.plot
	local function isInt(v) return type(v) == "number" and v == v and v == math.floor(v) end

	-- unlocked slots of this player's lake (a set, for validating slot indices)
	local open = {}
	for k = 1, d.unlocked do open[plot.slotOrder[k]] = k end

	local picked, level = {}, nil
	if b == nil and c == nil then
		-- mode 1: a = level
		level = tonumber(a)
		if not isInt(level) or level < 1 or level > NUM_LEVELS then return false, "invalid level" end
		for k = 1, d.unlocked do
			local idx = plot.slotOrder[k]
			if d.slots[idx] == level then
				table.insert(picked, idx)
				if #picked == Config.FUSE_COUNT then break end
			end
		end
	else
		-- mode 2: exact slots, all different, all unlocked, all holding the same duck
		local seen = {}
		for _, v in ipairs({ a, b, c }) do
			v = tonumber(v)
			if not isInt(v) or not open[v] or seen[v] then return false, "invalid slots" end
			seen[v] = true
			table.insert(picked, v)
		end
		table.sort(picked, function(x, y) return open[x] < open[y] end)
		level = d.slots[picked[1]]
		if level == 0 then return false, "empty slot" end
		for _, idx in ipairs(picked) do
			if d.slots[idx] ~= level then
				notify(player, "Only identical ducks can be fused.", "bad")
				return false, "different ducks"
			end
		end
	end

	if not Config.canFuseLevel(level) then
		notify(player, "The " .. Config.Levels[level].name .. " is the top duck and cannot be fused.", "bad")
		return false, "max level"
	end
	if not canMergeLevel(d, level) then
		notify(player, "Merging stops at your big duck's tier (Tier " .. d.central.tier .. "). TRANSFORM it first!", "bad")
		return false, "above central"
	end
	if #picked < Config.FUSE_COUNT then
		notify(player, "You need " .. Config.FUSE_COUNT .. " identical ducks to fuse.", "bad")
		return false, "not enough ducks"
	end

	for _, idx in ipairs(picked) do
		d.slots[idx] = 0
		removeDuck(plot, idx)
	end
	local newLevel = level + 1
	local target = firstFreeSlot(plot, d) -- the new duck takes the left-most free spot (front row first)
	d.slots[target] = newLevel
	spawnDuck(plot, target, newLevel)
	compactLake(plot, d)
	local isNew = not d.discovered[newLevel]
	d.discovered[newLevel] = true
	pushState(player)
	local name = Config.Levels[newLevel].name
	notify(player, (isNew and "NEW DUCK DISCOVERED: " or "You fused 3 ducks into a ") .. name .. "!", isNew and "new" or "good")
	return true, name, target
end

-- AUTO FUSION: fuses every group of FUSE_COUNT identical ducks in the player's own lake, then keeps
-- going with the new ducks (cascade) until no combination is left. Levels are never mixed and the
-- last level (King Duck) is never fused. Runs without yielding, so it can't be duplicated.
-- Returns the number of fusions and a table [newLevel] = how many were created.
local function tryFuseAll(player, silent)
	local sess = sessions[player]
	if not sess then return 0, {} end
	local d, plot = sess.data, sess.plot
	local made = newCounts()
	local total = 0
	local changed = true
	while changed do
		changed = false
		for level = 1, NUM_LEVELS do
			if canMergeLevel(d, level) then
				local picked = {}
				for k = 1, d.unlocked do
					local idx = plot.slotOrder[k]
					if d.slots[idx] == level then table.insert(picked, idx) end
				end
				local i = 1
				while #picked - i + 1 >= Config.FUSE_COUNT do
					local group = { table.unpack(picked, i, i + Config.FUSE_COUNT - 1) }
					i += Config.FUSE_COUNT
					for _, idx in ipairs(group) do
						d.slots[idx] = 0
						removeDuck(plot, idx)
					end
					local target = firstFreeSlot(plot, d) -- left-most free spot (front row first)
					d.slots[target] = level + 1
					spawnDuck(plot, target, level + 1)
					d.discovered[level + 1] = true
					made[level + 1] += 1
					total += 1
					changed = true
				end
			end
		end
	end
	if total > 0 then compactLake(plot, d) end
	pushState(player)
	if silent then
		-- (MERGE button: no messages, the button itself shows the state)
	elseif total == 0 then
		notify(player, "No Ducks Ready to Fuse!", "bad")
	else
		local parts = {}
		for lvl = 1, NUM_LEVELS do
			if made[lvl] > 0 then table.insert(parts, made[lvl] .. "x " .. Config.Levels[lvl].name) end
		end
		notify(player, "Fusion complete! " .. total .. (total == 1 and " fusion: " or " fusions: ") .. table.concat(parts, ", "), "good")
	end
	return total, made
end

-- (lake expansions were removed: every spot is open. Kept so old clients / tests get a clear answer.)
local function tryExpandLake(player)
	local sess = sessions[player]
	if not sess then return end
	local d = sess.data
	local step
	for _, s in ipairs(Config.LAKE_EXPANSIONS or {}) do
		if s.slots > d.unlocked then step = s; break end
	end
	if not step then
		notify(player, "Your lake is already at its maximum size.", "bad")
		return
	end
	if not sess.infiniteCoins then
		if d.coins < step.cost then
			notify(player, "You need " .. Config.format(step.cost) .. " coins to expand your lake.", "bad")
			return
		end
		d.coins -= step.cost
	end
	d.unlocked = math.min(step.slots, MAX_SLOTS)
	refreshSlotVisuals(sess.plot, d.unlocked)
	pushState(player)
	notify(player, "Lake expanded! You now have " .. d.unlocked .. " duck spots.", "good")
end

-- UPGRADES: buys the next level of an upgrade with Golden Feathers. Server only (no menu yet).
-- Returns ok, reason/newLevel.
local function tryUpgrade(player, id)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if type(id) ~= "string" or not Config.UPGRADES[id] then return false, "unknown upgrade" end
	local d = sess.data
	if id == "SkyPond" then return Lake.buySky(player, sess) end
	if Config.UPGRADES[id].needsSky and (d.upgrades.SkyPond or 0) < 1 then return false, "no sky pond" end
	local level = d.upgrades[id] or 0
	if level >= Config.upgradeMax(id) then return false, "max level" end
	local cost = Config.upgradeCost(id, level + 1)
	if type(cost) ~= "number" or cost < 0 then return false, "no price" end
	if Config.UPGRADES[id].currency == "coins" then -- (Processor Speed / Cash Storage: bought with coins)
		if not sess.infiniteCoins then
			if d.coins < cost then return false, "not enough coins" end
			d.coins -= cost
		end
	else
		if d.feathers < cost then return false, "not enough feathers" end
		d.feathers -= cost
	end
	d.upgrades[id] = level + 1
	applyUpgrades(sess, true)
	if id == "WalkSpeed" then Lake.applySpeed(player, d) end -- (12-13)
	pushState(player)
	notify(player, Config.UPGRADES[id].name .. " upgraded to level " .. (level + 1) .. "!", "good")
	return true, level + 1
end

-- REBIRTH: validated on the server. Needs the configured requirements (coins + duck types discovered).
-- Resets coins, the lake ducks and the lake size (Config.REBIRTH_RESET); keeps Golden Feathers, upgrades,
-- Duck Index, Rebirth count, lifetime stats, egg inventory, processor queue and pending coins.
-- Gives Config.rebirthFeathers(n) Golden Feathers. Returns ok, reason/newCount.
local function tryRebirth(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastRebirth or 0) < 1 then return false, "too fast" end
	local d, plot = sess.data, sess.plot
	if d.rebirths >= Config.REBIRTH_MAX then return false, "max rebirths" end
	local nextN = d.rebirths + 1
	local req = Config.rebirthRequirement(nextN)
	if type(req) ~= "table" then return false, "requirements not set" end
	-- (REWORK 12-12) the BIG central duck must reach the tier and the player must have the coins
	if req.tier and d.central.tier < req.tier then return false, "big duck tier" end
	if req.coins and not sess.infiniteCoins and d.coins < req.coins then return false, "not enough coins" end
	-- (12-12 g) the SKY POND: bought for Rebirth 17, its upkeep paid for every Rebirth after that
	if req.sky and (d.upgrades.SkyPond or 0) < 1 then return false, "sky pond" end
	if req.upkeep and not d.skyUpkeepPaid then return false, "sky upkeep" end
	sess.lastRebirth = os.clock()
	-- RESET: coins to exactly 0, every small duck, the duck prices, the big duck (back to the new shop tier), the
	-- Processor Speed upgrade, EVERY egg / coin of the run (basket, box, chutes, processor, cash machine) and (12-12 e)
	-- EVERY crate (hand, backpack, incubator, box, chutes). Kept: feathers, the other upgrades, Duck Index, stats.
	d.coins = 0
	for idx = 1, MAX_SLOTS do
		if d.slots[idx] > 0 then d.slots[idx] = 0; removeDuck(plot, idx) end
	end
	-- (12-12 c) NOTHING of the previous run is kept in eggs or coins: the egg basket, the eggs in the box and in the
	-- chutes, the processor (tower + cash machine) and unclaimed offline eggs are all emptied
	sess.carriedCount, sess.carriedValue = 0, 0
	for l = 1, NUM_LEVELS do sess.carriedByLevel[l] = 0 end
	sess.carriedBonus = newCounts()
	sess.storedCount, sess.storedValue = 0, 0
	for l = 1, NUM_LEVELS do sess.storedByLevel[l] = 0 end
	plot.generation += 1 -- (eggs still sliding down a chute are never credited)
	for _, e in ipairs(plot.eggsFolder:GetChildren()) do e:Destroy() end
	plot.eggCount, plot.inTransit = 0, 0
	plot.boxFolder:ClearAllChildren()
	plot.boxEggs = {}
	Lake.clearSkyBox(sess) -- (12-12 g) the Sky Pond's box too
	d.skyUpkeepPaid = false -- (12-12 g) the next Rebirth needs its own upkeep
	-- (12-12 e) no crate of the previous run is kept: box + chutes, the hand, the backpack and the incubator
	clearCrates(plot)
	d.heldCrate = 0
	d.crateBag = {}
	d.incubating = nil
	d.crateTimer, d.crateWorstStreak = 0, 0
	attachCrateBack(player)
	showIncubator(plot, d)
	sess.procQueue, sess.procValues, sess.procTotals = {}, {}, {}
	sess.procReady = 0
	sess.procEntryId = (sess.procEntryId or 0) + 1
	sess.procLast = workspace:GetServerTimeNow()
	sess.offlinePending = nil
	for idx in pairs(plot.nextEgg) do plot.nextEgg[idx] = nil end
	d.purchases = table.create(NUM_LEVELS, 0)
	d.transforms = {}
	d.rebirths = nextN
	local shop = Config.shopTier(nextN)
	d.buyTier = shop
	d.central = { tier = shop, value = Config.centralStartValue(shop) }
	d.discovered[shop] = true
	d.upgrades.ProcessorSpeed = 0
	d.unlocked = Config.lakeSlots(nextN, Lake.skyOwned(d)) -- (12-12 g) the lake grows for the next Rebirth
	-- REBIRTH HEAD START upgrade (12-12 g): the new Rebirth starts with some coins
	d.coins = Config.headStartCoins(upValue(sess, "RebirthStartDuck"), nextN)
	spawnCentral(plot, d)
	refreshSlotVisuals(plot, d.unlocked)
	-- reward
	local feathers = math.floor(Config.rebirthFeathers(nextN) * (upValue(sess, "FeatherBoost") or 1) + 0.5) -- (12-13 x Feather Boost)
	d.feathers += feathers
	pushState(player)
	notify(player, "REBIRTH " .. nextN .. "! Coins x" .. Config.format(rebirthMult(sess)) .. "  +" .. feathers .. " Golden Feathers  - the shop now sells the " .. Config.Levels[shop].name .. "!", "good")
	if Remotes:FindFirstChild("BigDuckFX") then Remotes.BigDuckFX:FireClient(player, "rebirth", shop) end
	return true, nextN
end
Remotes.Rebirth.OnServerInvoke = function(player) return tryRebirth(player) end

-- HOME button: back to the player's own island (short cooldown)
Remotes.GoHome.OnServerEvent:Connect(function(player)
	local sess = sessions[player]
	if not sess or os.clock() - (sess.lastHome or 0) < 2 then return end
	sess.lastHome = os.clock()
	teleportToPlot(player)
end)
-- upgrade menu: buys the next level (all checks in tryUpgrade); short spam guard
Remotes.BuyUpgrade.OnServerInvoke = function(player, id)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastUpgrade or 0) < 0.3 then return false, "too fast" end
	sess.lastUpgrade = os.clock()
	return tryUpgrade(player, id)
end

-- BUY buttons in front of the lake (same rules as buyDucks). BUY 1 never fuses; a batch (BUY 5 / 10 / MAX)
-- runs the existing automatic fusion (tryFuseAll, the FUSE button) ONCE after the whole purchase succeeded.
-- Returns bought, reason, cost, fusions.
-- (REWORK 12-12) BUY 5 / 10 / 25 buy AS MANY AS FIT (up to n): a part, then the automatic MERGE frees spots, then the
-- next part ... until n ducks are bought, the lake is full or the coins run out. Each part is a normal buyDucks
-- (checked, nothing charged when it fails). BUY 1 is a single purchase (no merge).
local function tryBuyMany(player, n)
	n = math.floor(tonumber(n) or 0)
	local sess = sessions[player]
	if not sess then return 0, "no session" end
	if n < 1 then return 0, "bad amount", 0, 0 end
	-- (12-12 g) BULK: the ducks are counted, merged and placed as NUMBERS (thousands of ducks in one step): the lake's
	-- ducks between the shop tier and the big duck's tier are a number of shop ducks V; buying N adds N and every
	-- 3 of a tier merge into 1 of the next, up to the big duck's tier. Only the spots that change get a new duck model.
	local d, plot = sess.data, sess.plot
	local st = Lake.band(d, plot)
	local s, c, k = st.s, st.c, st.k
	d.buyTier = s
	local name = Config.Levels[s].name
	n = Lake.fit(st, n) -- (what can fit in the lake)
	if n <= 0 then
		notify(player, "Your lake is full! MERGE or TRANSFORM first.", "bad")
		return 0, "full", 0, 0
	end
	-- (12-12 b) the coins for ALL of them are needed (a red button buys nothing)
	local cost = Config.buyCost(s, d.purchases[s], n, k, d.rebirths)
	if not sess.infiniteCoins and d.coins < cost then
		notify(player, "You need " .. Config.format(cost) .. " coins to buy " .. Config.format(n) .. "x " .. name .. "!", "bad")
		return 0, "coins", cost, 0
	end
	if not sess.infiniteCoins then d.coins -= cost end
	d.purchases[s] += n
	-- the band after the purchase: x shop ducks -> base 3 digits (s .. c - 1) + the ducks that reach the big duck's tier
	local want = {}
	local x = st.V + n
	if k == 0 then
		want[s] = x
	else
		for t = s, c - 1 do want[t] = x % 3; x = x // 3 end
		want[c] = x
	end
	local bandBefore, bandAfter = 0, 0
	for t = s, c - 1 do bandBefore += st.have[t] or 0 end
	for _, v in pairs(want) do bandAfter += v end
	-- every duck of the lake (the others stay as they are), best first, into the spots in fill order
	local list = {}
	for t, cnt in pairs(st.have) do
		if not (t >= s and t < c) then for _ = 1, cnt do table.insert(list, t) end end
	end
	local newTiers = {}
	for t, cnt in pairs(want) do
		for _ = 1, cnt do table.insert(list, t) end
		if cnt > 0 and not d.discovered[t] then d.discovered[t] = true; table.insert(newTiers, t) end
	end
	table.sort(list, function(p, q) return p > q end)
	for kk = 1, d.unlocked do
		local idx = plot.slotOrder[kk]
		local lvl = list[kk] or 0
		if idx and d.slots[idx] ~= lvl then
			d.slots[idx] = lvl
			if lvl > 0 then spawnDuck(plot, idx, lvl) else removeDuck(plot, idx) end
		end
	end
	local fused = math.max(0, math.floor((bandBefore + (k == 0 and 0 or n) - (k == 0 and 0 or bandAfter)) / 2 + 0.5))
	pushState(player)
	Remotes.Sfx:FireClient(player, "buy")
	guideAdvance(player, 1)
	notify(player, "Bought " .. Config.format(n) .. "x " .. name .. "!" .. (fused > 0 and ("  (" .. Config.format(fused) .. (fused == 1 and " merge)" or " merges)")) or ""), "good")
	for _, t in ipairs(newTiers) do
		if t ~= s then notify(player, "NEW DUCK DISCOVERED: " .. Config.Levels[t].name .. "!", "new") end
	end
	return n, "ok", cost, fused
end
-- the lake as numbers for the purchases above (and the BUY buttons' prices): s = shop tier, c = big duck tier,
-- k = c - s, V = the ducks of tiers s .. c - 1 counted in shop ducks, have = ducks per tier, room = spots for that band
Lake.band = function(d, plot)
	local s = Config.shopTier(d.rebirths)
	local c = math.max(s, d.central and d.central.tier or s)
	local st = { s = s, c = c, k = c - s, V = 0, fixed = 0, have = {} }
	for kk = 1, d.unlocked do
		local idx = plot.slotOrder[kk]
		local lvl = idx and d.slots[idx] or 0
		if lvl > 0 then
			st.have[lvl] = (st.have[lvl] or 0) + 1
			if lvl >= s and lvl < c then st.V += 3 ^ (lvl - s) else st.fixed += 1 end
		end
	end
	st.room = d.unlocked - st.fixed
	return st
end
Lake.used = function(st, v) -- spots the band needs for v shop ducks once merged
	if st.k == 0 then return v end
	local spots, x = 0, v
	for _ = 1, st.k do spots += x % 3; x = x // 3 end
	return spots + x
end
Lake.fit = function(st, n) -- n, or the most that surely fits (merged ducks of the big duck's tier + at most 2 per tier below)
	if Lake.used(st, st.V + n) <= st.room then return n end
	if st.k == 0 then return math.max(0, math.min(n, st.room - st.V)) end
	local best = math.max(0, math.min(n, (st.room - 2 * st.k + 1) * 3 ^ st.k - 1 - st.V))
	-- (12-14) a FULL lake can still take the exact number that completes merges: e.g. buying just enough for the ducks
	-- below to merge into one more duck of the big duck's tier frees their spots (the last Galaxy Ducks of a full lake)
	for j = 1, st.k do
		local c = math.floor((st.V + n) / 3 ^ j) * 3 ^ j
		if c > st.V and Lake.used(st, c) <= st.room then best = math.max(best, c - st.V); break end
	end
	return best
end
-- Upgrades card SKY POND: BUY it (coins, once) or pay the UPKEEP for the next Rebirth (Rebirth 18 and later)
Lake.buySky = function(player, sess)
	local d = sess.data
	if not Config.skyShown(d.rebirths) then return false, "not yet" end
	local owned = Lake.skyOwned(d)
	local cost
	if not owned then
		cost = Config.skyPrice()
	elseif d.rebirths < Config.SKY_REBIRTH or d.rebirths >= Config.REBIRTH_MAX then -- (12-13: no upkeep after the last Rebirth)
		return false, "max level"
	elseif d.skyUpkeepPaid then
		return false, "upkeep paid"
	else
		cost = Config.skyUpkeep(d.rebirths + 1)
	end
	if not sess.infiniteCoins then
		if d.coins < cost then return false, "not enough coins" end
		d.coins -= cost
	end
	if not owned then
		d.upgrades.SkyPond = 1
		d.unlocked = Config.lakeSlots(d.rebirths, true) -- (12-13) the Sky Pond's spots can be used now
		refreshSlotVisuals(sess.plot, d.unlocked)
		Lake.showSky(sess.plot, d)
		spawnCentral(sess.plot, d)
		applyUpgrades(sess, true)
		notify(player, "SKY POND unlocked! A second lake with its own big duck - take the stairs up!", "good")
	else
		d.skyUpkeepPaid = true
		notify(player, "Sky Pond upkeep paid! You can REBIRTH when the rest is ready.", "good")
	end
	pushState(player)
	return true, 1
end

-- TRANSFORM (REWORK 12-12, free): when the 12 small spots hold ducks of the big duck's tier (or better), EVERY small duck
-- (small + waiting spots) is absorbed by the big duck: it goes up one tier and its egg value grows by the egg values of
-- all the absorbed ducks. The duck prices start again. Runs without yielding (can't be duplicated).
-- Returns ok, newTier / reason, absorbed count, new egg value.
local function tryTransform(player)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	local d, plot = sess.data, sess.plot
	local info, why = Config.transformInfo(d.central.tier, d.rebirths)
	if not info then
		if why == "rebirth" then
			notify(player, "Your big duck is at the top for this Rebirth. REBIRTH to go further!", "bad")
		else
			notify(player, "Your big duck is the last duck!", "bad")
		end
		return false, why or "none"
	end
	local have = transformCount(d, plot)
	if have < info.need then
		notify(player, "Fill the lake first: " .. have .. "/" .. info.need .. " ducks of Tier " .. d.central.tier .. " (or better)!", "bad")
		return false, "fill", have
	end
	local absorbed, gain = 0, 0
	for k = 1, d.unlocked do
		local idx = plot.slotOrder[k]
		local lvl = d.slots[idx]
		if lvl > 0 then
			gain += Config.Levels[lvl].eggValue
			absorbed += 1
			d.slots[idx] = 0
			removeDuck(plot, idx)
		end
	end
	d.central.tier = info.target
	d.central.value += gain
	local isNew = not d.discovered[info.target]
	d.discovered[info.target] = true
	d.purchases = table.create(NUM_LEVELS, 0) -- (duck prices start again)
	spawnCentral(plot, d)
	d.transformGuideDone = true -- (the TRANSFORM arrows were for the first one only)
	pushState(player)
	notify(player, "TRANSFORMED! Your big duck absorbed " .. absorbed .. " ducks and is now a " .. Config.Levels[info.target].name .. " (Tier " .. info.target .. ")! $" .. Config.format(d.central.value) .. " per egg", isNew and "new" or "good")
	if Remotes:FindFirstChild("BigDuckFX") then Remotes.BigDuckFX:FireClient(player, "transform", info.target, absorbed) end
	return true, info.target, absorbed, d.central.value
end

-- AUTO COLLECT button: on/off. While on, the eggs in the player's OWN box go into their egg inventory
-- automatically (the Egg Processor and the coins are never touched).
local function toggleAutoCollect(player)
	local sess = sessions[player]
	if not sess then return nil end
	if Config.ROBUX.AutoCollectPass > 0 and not sess.autoPass then -- (a game pass: bought in the Coin Shop)
		Remotes.OpenShop:FireClient(player, "AutoCollect")
		return nil
	end
	sess.data.autoCollect = not sess.data.autoCollect
	pushState(player)
	notify(player, "Auto Collect " .. (sess.data.autoCollect and "ON" or "OFF"), sess.data.autoCollect and "good" or "info")
	return sess.data.autoCollect
end
local AUTO_COLLECT_PER_TICK = 6
-- (12-13) AUTO TRANSFORM (when the lake is ready; after the first TRANSFORM, which the guide shows) and AUTO COINS
-- (the cash machine is emptied every 3 s, quietly) - only with the pass AND its switch ON (Coin Shop)
Lake.autoTick = function(player, sess, dt)
	local d = sess.data
	if (d.guideStep or Config.GUIDE_DONE) < Config.GUIDE_DONE then return end
	sess.autoT = (sess.autoT or 0) + dt
	if sess.autoT < 1 then return end
	sess.autoT = 0
	if sess.autoTransformPass and d.autoTransform and d.transformGuideDone then
		local info = Config.transformInfo(d.central.tier, d.rebirths)
		if info and transformCount(d, sess.plot) >= info.need then tryTransform(player) end
	end
	if sess.autoCoinsPass and d.autoCoins then
		sess.autoC = (sess.autoC or 0) + 1
		if sess.autoC >= 3 then
			sess.autoC = 0
			tryCollectCoins(player, true)
		end
	end
end
-- (12-13) the ON / OFF switch of a pass (Coin Shop card, once owned)
do
	local r = Remotes:FindFirstChild("PassToggle") or Instance.new("RemoteFunction")
	r.Name = "PassToggle"
	r.Parent = Remotes
	r.OnServerInvoke = function(player, key)
		local sess = sessions[player]
		if not sess or type(key) ~= "string" then return false end
		local field, flag = Config.PASS_TOGGLES[key], Lake.NEW_PASS_FLAG[key]
		if not field or not sess[flag] then return false end
		if os.clock() - (sess.lastToggle or 0) < 0.3 then return false end
		sess.lastToggle = os.clock()
		sess.data[field] = not sess.data[field]
		pushState(player)
		refreshButtons(sess.plot, sess)
		return true, sess.data[field]
	end
end
-- (12-13) BUY MAX: the most shop ducks the coins pay for that also fit in the lake (merged as numbers)
Lake.maxBuy = function(sess)
	local d, plot = sess.data, sess.plot
	local st = Lake.band(d, plot)
	local s, k = st.s, st.k
	local count = d.purchases[s] or 0
	local base = Config.duckPrice(s, count, k, d.rebirths)
	local r = Config.priceRatio(k)
	local n
	if sess.infiniteCoins then n = 1e15
	elseif d.coins < base then n = 0
	elseif r > 1 then n = math.floor(math.log(d.coins * (r - 1) / base + 1) / math.log(r))
	else n = math.floor(d.coins / base) end
	if not sess.infiniteCoins and n < 200 then -- (small amounts: the exact sum of the rounded prices, one more while it pays)
		local up = 0
		while n < 200 and up < 200 and Config.buyCost(s, count, n + 1, k, d.rebirths) <= d.coins do n += 1; up += 1 end
	end
	n = Lake.fit(st, math.max(0, math.min(n, 1e15)))
	local tries = 0 -- (each price is rounded: step down until it really is affordable)
	while n > 0 and not sess.infiniteCoins and Config.buyCost(s, count, n, k, d.rebirths) > d.coins and tries < 80 do
		n = n <= 200 and n - 1 or math.floor(n * 0.995)
		tries += 1
	end
	return math.max(0, n), st
end
local function autoCollectTick(player, sess)
	if not sess.data.autoCollect or sess.plot.owner ~= player then return 0 end
	if Config.ROBUX.AutoCollectPass > 0 and not sess.autoPass then return 0 end -- (only with the pass)
	local got = 0
	for egg in pairs(sess.plot.boxEggs) do
		if got >= AUTO_COLLECT_PER_TICK then break end
		if takeBoxEgg(player, egg) then got += 1 end
	end
	if sess.plot.sky then -- (12-12 g) and the Sky Pond's box
		for egg in pairs(sess.plot.sky.boxEggs) do
			if got >= AUTO_COLLECT_PER_TICK then break end
			if takeBoxEgg(player, egg) then got += 1 end
		end
	end
	return got
end

Remotes.BuyDuck.OnServerEvent:Connect(function(player)
	local sess = sessions[player]
	if not sess or os.clock() - sess.lastBuy < 0.25 then return end
	sess.lastBuy = os.clock()
	tryBuy(player)
end)
-- fusion machine: energy burst when the FUSE button fused something
local function fusionBurst(plot)
	local core = plot.fusionMachine and plot.fusionMachine:FindFirstChild("Core")
	local sp = core and core:FindFirstChild("CoreSparkles")
	if sp then sp:Emit(40) end
end

-- FLOOR BUTTONS (FUSE, DEPOSIT, COLLECT, BUY x N). Each player's own client detects standing on a
-- button every frame (instant) and tells the server with Remotes.PadPress (pad, true/false); the
-- client also draws the pressed look (down + green) for everyone standing on it. The server checks
-- that the player is really there, fires the action ONCE per step-on, and re-arms it when the player
-- steps off. Owner only. ClickDetectors still work.
local padHandlers = {} -- [pad] = { plot, press, standing }
local CollectionService = game:GetService("CollectionService")
local BUTTON_FIRST_REPEAT = 1.0 -- pause after the first press (one step = one purchase unless the player stays)
local BUY_FIRST, BUY_REPEAT = 0.45, 0.22 -- BUY and SPEED UP buttons: quick up / down while you stand on them
-- repeatEvery (optional): while the player keeps standing on the button the action runs again every
-- repeatEvery seconds, until it fails (e.g. BUY: no coins / lake full) or the player steps off.
local function connectButton(plot, pad, action, repeatEvery, firstRepeat, holdDown)
	if not pad then return end
	local h = { plot = plot, standing = {}, repeatEvery = repeatEvery, first = firstRepeat or BUTTON_FIRST_REPEAT }
	if repeatEvery then
		pad:SetAttribute("RepeatEvery", repeatEvery) -- the client moves the button up and down in this rhythm
		pad:SetAttribute("RepeatFirst", h.first)
		pad:SetAttribute("HoldDown", holdDown == true) -- (or it just stays pressed down while it repeats)
	end
	h.press = function(player, again)
		local sess = sessions[player]
		if not sess then return false end
		if not again and os.clock() - sess.lastMachine < 0.3 then return "guard" end -- spam guard (12-13: tried again, see PadPress)
		sess.lastMachine = os.clock()
		if plot.owner ~= player then return false end -- (12-13: no message; the client shows "This is not your island!" once for 5 s)
		return action(player)
	end
	padHandlers[pad] = h
	pad.CanTouch = false
	CollectionService:AddTag(pad, "FloorButton")
	-- buttons work only by standing on them (no mouse clicks)
	local cd = pad:FindFirstChildOfClass("ClickDetector")
	if cd then cd:Destroy() end
end

-- The server sees a walking character a bit behind where it really is (network delay), so the check
-- is generous: the player must be within ~10 studs of the button.
local function nearPad(player, pad)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local rel = pad.CFrame:PointToObjectSpace(root.Position)
	return math.abs(rel.X) < pad.Size.X / 2 + 10 and math.abs(rel.Z) < pad.Size.Z / 2 + 10 and rel.Y > -4 and rel.Y < 12
end

Remotes.PadPress.OnServerEvent:Connect(function(player, pad, down)
	local h = typeof(pad) == "Instance" and padHandlers[pad]
	if not h then return end
	if down == true then
		-- (12-13) still standing on it but the press was not done yet (blocked by the quick spam guard, e.g. right
		-- after another button): the client's repeated "down" tries again, instead of waiting for a step off / on
		local cur = h.standing[player]
		if (cur and not cur.retry) or not nearPad(player, pad) then return end
		local token = cur or {}
		h.standing[player] = token
		local ok = h.press(player)
		token.retry = ok == "guard"
		if token.retry then return end
		if h.repeatEvery and ok then
			task.spawn(function()
				task.wait(h.first)
				while h.standing[player] == token and player.Parent and nearPad(player, pad) do
					if not h.press(player, true) then break end
					task.wait(h.repeatEvery)
				end
			end)
		end
	else
		h.standing[player] = nil
	end
end)

-- safety: a player who left the button without the release message (e.g. reset) is re-armed
task.spawn(function()
	while true do
		task.wait(1)
		for pad, h in pairs(padHandlers) do
			for player in pairs(h.standing) do
				if not player.Parent or not nearPad(player, pad) then h.standing[player] = nil end
			end
		end
	end
end)

for _, plot in ipairs(plots) do
	local mz = plot.island:FindFirstChild("Machines")
	if mz then
		local fb = mz:FindFirstChild("FuseButton")
		connectButton(plot, fb and fb:FindFirstChild("Pad"), function(player)
			if tryFuseAll(player) > 0 then fusionBurst(plot) end -- the existing auto fusion
		end)
		-- INCUBATE / COLLECT (mystery crates)
		local ib = mz:FindFirstChild("IncubateButton")
		connectButton(plot, ib and ib:FindFirstChild("Pad"), function(player) tryIncubate(player) end)
		local ifb = mz:FindFirstChild("IncubatorFinish")
		connectButton(plot, ifb and ifb:FindFirstChild("Pad"), function(player)
			local id = Config.ROBUX.FinishIncubatorProduct
			local sess = sessions[player]
			if id > 0 and sess and sess.data.incubating and sess.data.incubating.ends > os.time() then
				Lake.finishOffer(player, "FinishIncubator") -- (12-13: Robux, or now and then a free video ad)
			elseif id <= 0 then
				tryFinishIncubator(player)
			end
		end)
	end
	local pm = plot.processor
	if pm then
		local cb, sb = pm:FindFirstChild("CollectButton"), pm:FindFirstChild("SpeedButton")
		connectButton(plot, cb and cb:FindFirstChild("Pad"), function(player) tryCollectCoins(player) end)
		local fb2 = pm:FindFirstChild("FinishButton")
		connectButton(plot, fb2 and fb2:FindFirstChild("Pad"), function(player)
			local id = Config.ROBUX.FinishProcessorProduct
			if id > 0 then
				local sess = sessions[player]
				if not sess or #sess.procQueue == 0 then notify(player, "Nothing to finish. Deposit eggs first!", "bad") return end
				Lake.finishOffer(player, "FinishProcessor") -- (12-13: Robux, or now and then a free video ad)
			else
				tryFinishNow(player)
			end
		end)
		-- SPEED UP: the Processor Speed upgrade (coins). Keep standing on it to keep buying levels (the button stays
		-- down): first level at once, then one every 0.25 s until the coins run out or it is maxed.
		connectButton(plot, sb and sb:FindFirstChild("Pad"), function(player)
			local ok, res = tryUpgrade(player, "ProcessorSpeed")
			if not ok then
				local msg = { ["no price"] = "Processor upgrades are coming soon!", ["max level"] = "The processor is already at max speed!", ["not enough feathers"] = "You need more Golden Feathers!", ["not enough coins"] = "You need more Coins!" }
				notify(player, msg[res] or tostring(res), "bad")
			end
			return ok
		end, BUY_REPEAT, BUY_FIRST)
		-- STORAGE (12-12 b): the Cash Storage upgrade (coins); keep standing on it to keep buying levels
		local stb = pm:FindFirstChild("StorageButton")
		connectButton(plot, stb and stb:FindFirstChild("Pad"), function(player)
			local ok, res = tryUpgrade(player, "CashStorage")
			if not ok then
				local msg = { ["no price"] = "Storage upgrades are coming soon!", ["max level"] = "Your cash storage is already at max!", ["not enough coins"] = "You need more Coins!" }
				notify(player, msg[res] or tostring(res), "bad")
			end
			return ok
		end, BUY_REPEAT, BUY_FIRST)
		procSync(plot, nil)
	end
	-- shop: DEPOSIT (eggs -> processing tower) and x2 EGGS
	local shopB = plot.island:FindFirstChild("ShopButtons")
	if shopB then
		local dbtn, xbtn = shopB:FindFirstChild("DepositButton"), shopB:FindFirstChild("DepositX2")
		connectButton(plot, dbtn and dbtn:FindFirstChild("Pad"), function(player) tryDeposit(player) end)
		connectButton(plot, xbtn and xbtn:FindFirstChild("Pad"), function(player) tryDepositX2(player) end)
	end
	local cbtn = plot.island:FindFirstChild("CommunityButton")
	connectButton(plot, cbtn and cbtn:FindFirstChild("Pad"), function(player) communityPad(player) end)
	local buy = plot.island:FindFirstChild("BuyButtons")
	if buy then
		for _, b in ipairs(buy:GetChildren()) do
			local amount = b:GetAttribute("Amount")
			if amount then
				-- standing on a BUY button keeps buying until the player steps off or can't buy more
				connectButton(plot, b:FindFirstChild("Pad"), function(player)
					local s2 = sessions[player]
					local want = amount * Lake.bulk(s2) -- (12-12 g: x Bulk Buy)
					if Lake.buyMaxOn(s2) and amount == Config.BUY_AMOUNTS[#Config.BUY_AMOUNTS] then -- (12-13 Buy Max pass)
						want = math.max(1, (Lake.maxBuy(s2)))
					end
					local got, _, _, fused = tryBuyMany(player, want)
					if fused and fused > 0 then fusionBurst(plot) end
					return (got or 0) > 0
				end, BUY_REPEAT, BUY_FIRST)
			elseif b.Name == "Merge" then
				-- MERGE: the existing automatic fusion (tryFuseAll), only when something can be merged
				connectButton(plot, b:FindFirstChild("Pad"), function(player)
					local sess = sessions[player]
					if not sess or not anyFusion(sess.data, sess.plot) then return end
					if tryFuseAll(player, true) > 0 then fusionBurst(plot) end
				end)
			elseif b.Name == "AutoCollect" then
				connectButton(plot, b:FindFirstChild("Pad"), function(player) toggleAutoCollect(player) end)
			elseif b.Name == "AutoTransform" then -- (12-13) no pass yet: the shop opens on that pass; with it: ON / OFF
				connectButton(plot, b:FindFirstChild("Pad"), function(player)
					local sess = sessions[player]
					if not sess then return end
					if not sess.autoTransformPass then Remotes.OpenShop:FireClient(player, "AutoTransform") return end
					sess.data.autoTransform = not sess.data.autoTransform
					pushState(player)
					refreshButtons(plot, sess)
					notify(player, "Auto Transform " .. (sess.data.autoTransform and "ON" or "OFF"), sess.data.autoTransform and "good" or "info")
				end)
			elseif b.Name == "Transform" then
				connectButton(plot, b:FindFirstChild("Pad"), function(player) tryTransform(player) end)
			end
		end
	end
end

-- Developer codes (RemoteFunction): returns ok, message
local function redeemCode(player, code)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if os.clock() - sess.lastCode < 0.5 then return false, "Please wait a moment and try again." end
	sess.lastCode = os.clock()
	if type(code) ~= "string" or #code > 40 then return false, "Invalid code!" end
	code = code:gsub("[%s%-]+", ""):upper() -- (spaces and dashes are ignored: "DKF7-QX92-PZ4R" = "DKF7QX92PZ4R")
	-- (12-11) FRIEND CODES: work for everybody, once per player (saved in data.redeemedCodes)
	local fc = FRIEND_CODES[code]
	if fc then
		local d = sess.data
		d.redeemedCodes = d.redeemedCodes or {}
		if table.find(d.redeemedCodes, code) then return false, "Code already redeemed!" end
		local msg, refused = fc(player, sess)
		if refused then return false, msg end
		table.insert(d.redeemedCodes, code)
		pushState(player)
		return true, msg
	end
	local reward = DEV_CODES[code]
	-- dev codes only work in Studio or for the game's creator (like the SetCoins test tool)
	if reward and not (RunService:IsStudio() or player.UserId == game.CreatorId) then reward = nil end
	if not reward then return false, "Invalid code!" end
	if sess.redeemed[code] then return false, "Code already redeemed!" end
	sess.redeemed[code] = true
	reward(player, sess)
	pushState(player)
	return true, "Code redeemed successfully!"
end
Remotes.RedeemCode.OnServerInvoke = redeemCode

-- the permanent x2 Coins pass bought during the session
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if purchased and sessions[player] then -- (Robux spent: TOP CONTRIBUTORS board)
		for key, v in pairs(ROBUX_IDS) do
			if v[1] == passId and v[1] > 0 then sessions[player].data.robuxSpent = (sessions[player].data.robuxSpent or 0) + (robuxPrice[key] or 0) end
		end
	end
	if purchased and passId > 0 and sessions[player] then -- (12-13) the 3 newer passes: owned + switched ON
		for key, flag in pairs(Lake.NEW_PASS_FLAG) do
			if passId == Config.shopId(key) then
				local s = sessions[player]
				s[flag] = true
				s.data[Config.PASS_TOGGLES[key]] = true
				pushState(player)
				notify(player, Config.shopItem(key).name .. " unlocked! (ON / OFF in the Coin Shop)", "good")
				return
			end
		end
	end
	if purchased and passId == Config.ROBUX.AutoCollectPass and passId > 0 and sessions[player] then
		sessions[player].autoPass = true
		sessions[player].data.autoCollect = true
		pushState(player)
		notify(player, "Auto Collect unlocked!", "good")
		return
	end
	if purchased and passId == Config.DEPOSIT_X2.gamePassId and passId > 0 and sessions[player] then
		sessions[player].x2Eggs = true
		pushState(player)
		notify(player, "x2 Eggs unlocked!", "good")
		return
	end
	if not purchased or passId ~= Config.X2_CASH.gamePassId or Config.X2_CASH.gamePassId <= 0 then return end
	local sess = sessions[player]
	if not sess then return end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if ok and owns then
		sess.x2Cash = true
		pushState(player)
		notify(player, "Permanent x2 Coins unlocked!", "good")
	end
end)

-- COIN SHOP / ROBUX (Config.SHOP + Config.SHOP_IDS). Everything is decided here on the server:
--   Remotes.ShopBuy(key, targetUserId?) -> checks the item (and the gift target), then asks Roblox for the purchase.
--   ProcessReceipt gives developer products ONCE per receipt (receipt ids are kept in the save: data.receipts), even
--   if the player rejoins another server. Game passes are given by PromptGamePassPurchaseFinished / the join check.
--   Gifts: a gift product gives a game pass to another player in this server (data.giftedPasses, saved).
--   An id of 0 = not created on Roblox yet: in Studio / for the creator the item is given for free (TEST), else "Soon".
-- Roblox policy: in some countries paid random items (the Lucky Wheel spin packs: a random prize) can't be sold.
-- PolicyService is asked once per player (cached); if it can't answer, they are treated as restricted.
local PolicyService = game:GetService("PolicyService")
local policyCache = {}
paidRandomRestricted = function(player)
	local v = policyCache[player]
	if v == nil then
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		v = not (ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false)
		if ok then policyCache[player] = v end
	end
	return v
end
Players.PlayerRemoving:Connect(function(p) policyCache[p] = nil end)
-- WELCOME BACK (offline earnings): attributes for the window; claim x1 here, x2 through the Robux product
pushOffline = function(player, sess)
	local p = sess.offlinePending
	player:SetAttribute("OfflineEggs", p and p.eggs or 0)
	player:SetAttribute("OfflineSecs", p and p.secs or 0)
end
-- the eggs go into the player's egg basket (like collected eggs: DEPOSIT them in the shop)
local function giveEggs(player, sess, byLevel, mult)
	local n = 0
	for lvl, c in pairs(byLevel) do
		local add = c * mult
		sess.carriedByLevel[lvl] += add
		sess.carriedCount += add
		sess.carriedValue += add * Config.Levels[lvl].eggValue
		n += add
	end
	sess.data.eggsCollected = (sess.data.eggsCollected or 0) + n
	return n
end
local function payOffline(player, sess, mult)
	local p = sess.offlinePending
	if not p then return 0 end
	sess.offlinePending = nil
	local n = giveEggs(player, sess, p.byLevel, mult)
	sess.offlineLast = p.byLevel -- (a x2 receipt that arrives after a free claim still gives the extra x1)
	pushOffline(player, sess)
	pushState(player)
	refreshMachinePads(sess.plot, sess) -- (DEPOSIT lights up)
	return n
end
local offlineRemote = Remotes:FindFirstChild("OfflineClaim") or Instance.new("RemoteFunction")
offlineRemote.Name = "OfflineClaim"
offlineRemote.Parent = Remotes
offlineRemote.OnServerInvoke = function(player)
	local sess = sessions[player]
	if not sess then return false end
	local amount = payOffline(player, sess, 1)
	if amount <= 0 then return false end
	pcall(function() Remotes.Sfx:FireClient(player, "collect") end)
	return true, amount
end
payOfflineOnLeave = function(player, sess) if sess.offlinePending then payOffline(player, sess, 1) end end
local SHOP_BY_ID = {}
for key, id in pairs(Config.SHOP_IDS) do if id > 0 then SHOP_BY_ID[id] = key end end
local PASS_FLAG = { X2Coins = "x2Cash", X2Eggs = "x2Eggs", AutoCollect = "autoPass", AutoCoins = "autoCoinsPass", AutoTransform = "autoTransformPass", BuyMax = "buyMaxPass" }
local function ownsPass(sess, key) return sess[PASS_FLAG[key]] == true end
local function givePass(player, sess, key) -- (gifted / test: saved in data.giftedPasses)
	sess.data.giftedPasses = sess.data.giftedPasses or {}
	sess.data.giftedPasses[key] = true
	sess[PASS_FLAG[key]] = true
	if key == "AutoCollect" then sess.data.autoCollect = true end
	if Config.PASS_TOGGLES[key] then sess.data[Config.PASS_TOGGLES[key]] = true end -- (12-13: switched ON)
	pushState(player)
end
-- gives one shop item to `sess` (the buyer, or the gift target); returns the text shown to the player
local function grantShopItem(player, sess, it)
	local d = sess.data
	if it.kind == "coins" then
		local amount = math.max(math.floor(it.min * rebirthMult(sess)), math.floor(processedIncome(sess) * cashMult(sess) * it.minutes * 60))
		d.coins += amount
		d.totalEarned += amount
		return "+" .. Config.format(amount) .. " Coins"
	elseif it.kind == "boost" then
		giveBoost(d, it.mult, it.minutes)
		return "x" .. it.mult .. " Coins for " .. (it.minutes >= 60 and (it.minutes // 60 .. " h") or (it.minutes .. " min"))
	elseif it.kind == "spins" then
		d.wheelSpins = (d.wheelSpins or 0) + it.amount
		return "+" .. it.amount .. " Lucky Wheel Spins"
	elseif it.kind == "finish" then
		if it.key == "FinishProcessor" then tryFinishNow(player) else tryFinishIncubator(player) end
		return "Finished!"
	elseif it.kind == "pass" then
		givePass(player, sess, it.key)
		return it.name .. " unlocked!"
	elseif it.kind == "friendpass" then -- (12-11) friend price: the pass for 2 Robux
		if ownsPass(sess, it.gives) then return grantShopItem(player, sess, Config.shopItem("Coins2")) end
		givePass(player, sess, it.gives)
		return Config.shopItem(it.gives).name .. " unlocked (friend price)!"
	elseif it.kind == "offline2" then
		local n = payOffline(player, sess, 2)
		if n <= 0 and sess.offlineLast then -- (already claimed x1 meanwhile: the extra x1 now)
			n = giveEggs(player, sess, sess.offlineLast, 1)
			sess.offlineLast = nil
			pushState(player)
		end
		if n <= 0 then return grantShopItem(player, sess, Config.shopItem("Coins2")) end -- (nothing left to double: a coin pack)
		return "+" .. Config.format(n) .. " Eggs (x2)!"
	end
	return ""
end
local function giftTarget(player, userId)
	userId = tonumber(userId)
	local target = userId and Players:GetPlayerByUserId(userId)
	if not target or target == player then return nil end
	return target, sessions[target]
end
local shopRemote = Remotes:FindFirstChild("ShopBuy") or Instance.new("RemoteFunction")
shopRemote.Name = "ShopBuy"
shopRemote.Parent = Remotes
local function shopBuy(player, key, targetUserId)
	local sess = sessions[player]
	if not sess then return false, "wait" end
	if os.clock() - (sess.lastShop or 0) < 0.4 then return false, "wait" end
	sess.lastShop = os.clock()
	local it = type(key) == "string" and Config.shopItem(key)
	if not it or it.kind == "finish" then return false, "invalid" end -- (FINISH NOW is bought on its floor button)
	if it.kind == "spins" and paidRandomRestricted(player) then return false, "restricted" end -- (Roblox policy: paid random items)
	if it.kind == "offline2" and not sess.offlinePending then return false, "nothing" end
	local id = Config.shopId(key)
	local target, tsess
	if it.kind == "gift" then
		if not Config.GIFTS_ENABLED then return false, "soon" end
		target, tsess = giftTarget(player, targetUserId)
		if not tsess then return false, "no player" end
		if ownsPass(tsess, it.gives) then return false, "owned" end
		sess.pendingGift = { key = key, target = target.UserId, at = os.clock() }
	elseif it.kind == "pass" and ownsPass(sess, key) then
		return false, "owned"
	elseif it.kind == "friendpass" then
		if not sess.data.friendPrice then return false, "invalid" end
		if ownsPass(sess, it.gives) then return false, "owned" end
	end
	-- (12-11) friend code: the game passes are sold as the 2-Robux friend products instead
	if it.kind == "pass" and sess.data.friendPrice then
		local fkey = "Friend" .. key
		local fit = Config.shopItem(fkey)
		if fit and Config.shopId(fkey) > 0 then it, key, id = fit, fkey, Config.shopId(fkey) end
	end
	if id <= 0 then
		if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "soon" end
		-- TEST purchase (not on sale yet): given straight away, nothing is charged
		local text
		if it.kind == "gift" then
			givePass(target, tsess, it.gives)
			notify(target, player.Name .. " gifted you " .. Config.shopItem(it.gives).name .. "!", "good")
			text = "Gift sent to " .. target.Name .. "!"
		else
			text = grantShopItem(player, sess, it)
		end
		pushState(player)
		return true, "TEST: " .. text
	end
	if it.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		MarketplaceService:PromptProductPurchase(player, id)
	end
	return true, "prompt"
end
shopRemote.OnServerInvoke = shopBuy

-- (12-13) DELAYED SERVER RESTART (Creator Hub > Server management > Restart Servers > "Delay server restart"): every
-- player sees a banner with the time left (workspace attributes RestartAt / RestartMsg, read by MainUI). The optional
-- custom payload {"message": "..."} is the text shown. Everyone's progress is saved at once too.
pcall(function()
	game.ServerRestartScheduled:Connect(function(restartTime, _source, attributes)
		local msg = type(attributes) == "table" and type(attributes.message) == "string" and attributes.message ~= "" and attributes.message:sub(1, 150) or nil
		local at = typeof(restartTime) == "DateTime" and restartTime.UnixTimestamp or (os.time() + 300)
		workspace:SetAttribute("RestartMsg", msg or "New update! This server restarts soon - your progress is saved.")
		workspace:SetAttribute("RestartAt", at)
		for p in pairs(sessions) do task.spawn(function() pcall(saveData, p) end) end
	end)
end)

-- (12-13) FINISH NOW with a REWARDED VIDEO AD (Roblox AdService), now and then: at most one ad every AD_COOLDOWN
-- seconds per player. The client is asked first (Remotes.FinishOffer): it checks if an ad can play for this player
-- (AdService:GetAdAvailabilityNowAsync) and shows "WATCH AD (free) / Robux"; without an ad it goes straight to the
-- Robux purchase. The ad's reward is the same developer product (FinishProcessor / FinishIncubator), given by
-- ProcessReceipt like a purchase (0 Robux spent, so the Robux board is not changed). In Studio the ad is simulated.
Lake.AD_COOLDOWN = 600
do
	local AdService = game:GetService("AdService")
	local offer = Remotes:FindFirstChild("FinishOffer") or Instance.new("RemoteEvent")
	offer.Name = "FinishOffer"
	offer.Parent = Remotes
	local choice = Remotes:FindFirstChild("FinishChoice") or Instance.new("RemoteFunction")
	choice.Name = "FinishChoice"
	choice.Parent = Remotes
	local function somethingToFinish(sess, key)
		if key == "FinishProcessor" then return #sess.procQueue > 0 end
		return sess.data.incubating ~= nil and sess.data.incubating.ends > os.time()
	end
	Lake.adReady = function(sess) return os.time() - (sess.lastAdAt or 0) >= Lake.AD_COOLDOWN end
	Lake.finishOffer = function(player, key)
		local sess = sessions[player]
		if not sess then return end
		if Lake.adReady(sess) then
			offer:FireClient(player, key)
		else
			MarketplaceService:PromptProductPurchase(player, Config.shopId(key))
		end
	end
	choice.OnServerInvoke = function(player, key, how)
		local sess = sessions[player]
		if not sess or (key ~= "FinishProcessor" and key ~= "FinishIncubator") then return false, "invalid" end
		if os.clock() - (sess.lastFinishChoice or 0) < 1 then return false, "too fast" end
		sess.lastFinishChoice = os.clock()
		if not somethingToFinish(sess, key) then return false, "nothing" end
		local id = Config.shopId(key)
		if how == "robux" then
			MarketplaceService:PromptProductPurchase(player, id)
			return true, "prompt"
		end
		if how ~= "ad" or not Lake.adReady(sess) then return false, "wait" end
		sess.lastAdAt = os.time()
		if RunService:IsStudio() then -- (no real ads in Studio: the reward is given straight away)
			if key == "FinishProcessor" then tryFinishNow(player) else tryFinishIncubator(player) end
			return true, "test"
		end
		local ok, res = pcall(function()
			return AdService:ShowRewardedVideoAdAsync(player, AdService:CreateAdRewardFromDevProductId(id))
		end)
		if not ok or res == Enum.ShowAdResult.AdNotReady then sess.lastAdAt = nil end -- (no ad played: try again later)
		return ok, tostring(res)
	end
end

-- JOIN COMMUNITY (Island.CommunitySign + the CommunityButton floor button in front of it). Stepping on the button:
--   * not seen in the community yet -> the client shows Roblox's join prompt (Remotes.CommunityJoin); after joining it
--     asks again (Remotes.CommunityClaim) and the server checks the membership itself (GroupService)
--   * a member -> coins after every 10 minutes of play time (data.commSecs, counted in playtimeTick)
-- groupId 0 = no community yet: "coming soon" (TEST member in Studio / for the creator).
local GroupService = game:GetService("GroupService")
local function inCommunity(player)
	local gid = Config.COMMUNITY.groupId
	if gid <= 0 then return (RunService:IsStudio() or player.UserId == game.CreatorId) and "test" or false end
	local ok, groups = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId) -- (fresh: joined a moment ago counts)
	if ok and type(groups) == "table" then
		for _, g in ipairs(groups) do if g.Id == gid then return "member" end end
		return false
	end
	local ok2, isIn = pcall(player.IsInGroup, player, gid)
	return (ok2 and isIn) and "member" or false
end
communityAmount = function(sess)
	return math.max(math.floor(Config.COMMUNITY.min * rebirthMult(sess)), math.floor(processedIncome(sess) * cashMult(sess) * Config.COMMUNITY.minutes * 60))
end
-- checks the membership again (at most every 3 s per player); updates the button
local function checkMember(player, sess)
	if os.clock() - (sess.commChecked or -99) < 3 then return sess.commMember end
	sess.commChecked = os.clock()
	local was = sess.commMember
	sess.commMember = inCommunity(player)
	if was ~= sess.commMember then refreshMachinePads(sess.plot, sess) end
	return sess.commMember
end
local function tryCommunity(player, skipDistance)
	local sess = sessions[player]
	if not sess then return false, "no session" end
	if os.clock() - (sess.lastComm or 0) < 0.5 then return false, "too fast" end
	sess.lastComm = os.clock()
	local btn = sess.plot.island:FindFirstChild("CommunityButton")
	local pad = btn and btn:FindFirstChild("Pad")
	if not pad then return false, "no button" end
	if not skipDistance then
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not hrp or (hrp.Position - pad.Position).Magnitude > 12 then return false, "too far" end
	end
	local who = sess.commMember or checkMember(player, sess)
	if not who then return false, Config.COMMUNITY.groupId > 0 and "join" or "soon" end
	local d = sess.data
	local every = Config.COMMUNITY.everySecs
	if (d.commSecs or 0) < every then return false, "wait", math.ceil(every - (d.commSecs or 0)) end
	local amount = communityAmount(sess)
	d.coins += amount
	d.totalEarned += amount
	d.commSecs = 0
	sess.commMins = nil
	pushState(player)
	pcall(function() Remotes.Sfx:FireClient(player, "collect") end)
	notify(player, (who == "test" and "TEST: " or "") .. "Community reward: +" .. Config.format(amount) .. " Coins! Come back in 10 minutes.", "good")
	return true, amount
end
local function communityMessage(player, ok, why, secs)
	if ok then return end
	if why == "join" then Remotes.CommunityJoin:FireClient(player)
	elseif why == "soon" then notify(player, "The Duck Farm community is coming soon!", "info")
	elseif why == "wait" then notify(player, string.format("Next community reward in %d:%02d (play time)", secs // 60, secs % 60), "info") end
end
-- the floor button (connectButton: only the island's owner, by stepping on it)
communityPad = function(player)
	communityMessage(player, tryCommunity(player, true))
end
-- after Roblox's join prompt: the server checks the membership itself
Remotes.CommunityClaim.OnServerInvoke = function(player)
	local sess = sessions[player]
	if not sess then return false end
	sess.commChecked = nil
	local who = checkMember(player, sess)
	if who then notify(player, "Thanks for joining the community! Step on the button every 10 minutes for free coins.", "good") end
	return who and true or false
end
-- the membership is checked once when a player arrives (then again on the button / after joining)
task.spawn(function()
	while true do
		for player, sess in pairs(sessions) do
			if sess.commMember == nil and not sess.commChecking then
				sess.commChecking = true
				task.spawn(function() checkMember(player, sess) end)
			end
		end
		task.wait(2)
	end
end)

-- DEVELOPER PRODUCTS: given here once per receipt (FINISH NOW, coins, boosts, spins, gifts)
local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local sess = player and sessions[player]
	if not sess then return Enum.ProductPurchaseDecision.NotProcessedYet end
	-- (12-12) STUDIO FRESH START never saves (canSave = false): test purchases there are still given, otherwise
	-- FINISH NOW etc. did nothing in Studio tests. In a live server a save that could not be loaded still waits.
	local noSaveTest = RunService:IsStudio() and Config.STUDIO_FRESH_START
	if store and not sess.canSave and not noSaveTest then return Enum.ProductPurchaseDecision.NotProcessedYet end -- (the save could not be loaded: Roblox retries later)
	local d = sess.data
	d.receipts = d.receipts or {}
	if table.find(d.receipts, receipt.PurchaseId) then
		-- already given in this session: only confirm once it is saved
		if noSaveTest then return Enum.ProductPurchaseDecision.PurchaseGranted end
		if store and not saveData(player) then return Enum.ProductPurchaseDecision.NotProcessedYet end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local key = SHOP_BY_ID[receipt.ProductId]
	local it = key and Config.shopItem(key)
	if not it then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local text
	if it.kind == "gift" then
		local pg = sess.pendingGift
		local target, tsess
		if pg and pg.key == key then target, tsess = giftTarget(player, pg.target) end
		sess.pendingGift = nil
		if tsess and not ownsPass(tsess, it.gives) then
			givePass(target, tsess, it.gives)
			notify(target, player.Name .. " gifted you " .. Config.shopItem(it.gives).name .. "!", "good")
			text = "Gift sent to " .. target.Name .. "!"
		else
			-- the friend left (or got it meanwhile): the buyer keeps the pass instead, or gets a coin pack
			if not ownsPass(sess, it.gives) then givePass(player, sess, it.gives); text = "Your friend left - you got " .. Config.shopItem(it.gives).name .. "!"
			else text = grantShopItem(player, sess, Config.shopItem("Coins3")) end
		end
	else
		text = grantShopItem(player, sess, it)
	end
	table.insert(d.receipts, receipt.PurchaseId)
	while #d.receipts > 100 do table.remove(d.receipts, 1) end
	d.robuxSpent = (d.robuxSpent or 0) + (receipt.CurrencySpent or 0)
	pushState(player)
	notify(player, text, "good")
	-- saved at once (the receipt id is in the save); if saving fails Roblox asks again and the receipt id above
	-- prevents giving it twice
	if noSaveTest then return Enum.ProductPurchaseDecision.PurchaseGranted end
	local okSave, saved = pcall(saveData, player)
	if store and not (okSave and saved) then return Enum.ProductPurchaseDecision.NotProcessedYet end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
MarketplaceService.ProcessReceipt = processReceipt

-- TEST TOOL (test panel "Set coins"): sets the player's coins to an exact amount. Only works inside
-- Roblox Studio or for the game's creator, so normal players can never use it.
Remotes.SetCoins.OnServerInvoke = function(player, amount)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "Test tool only." end
	amount = tonumber(amount)
	if not amount or amount ~= amount or amount < 0 or amount > 1e300 then return false, "Invalid amount!" end -- (12-12 g: Rebirth tests need huge numbers)
	amount = math.floor(amount)
	sess.infiniteCoins = false
	player:SetAttribute("InfiniteCoins", nil)
	sess.data.coins = amount
	pushState(player)
	return true, "Coins set to " .. Config.format(amount) .. "!"
end

-- TEST TOOL (test panel "Set feathers"): sets the player's Golden Feathers. Studio / game creator only.
local setFeathersRemote = Remotes:FindFirstChild("SetFeathers") or Instance.new("RemoteFunction")
setFeathersRemote.Name = "SetFeathers"
setFeathersRemote.Parent = Remotes
setFeathersRemote.OnServerInvoke = function(player, amount)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "Test tool only." end
	amount = tonumber(amount)
	if not amount or amount ~= amount or amount < 0 or amount > 1e12 then return false, "Invalid amount!" end
	sess.data.feathers = math.floor(amount)
	pushState(player)
	return true, "Golden Feathers set to " .. Config.format(sess.data.feathers) .. "!"
end

-- TEST TOOL (test panel "Crate in hand"): puts the crate of a tier (1..31) in the player's hand,
-- replacing the one they carry. Only inside Roblox Studio or for the game's creator.
-- TEST TOOL (12-12 g, test panel REBIRTH TEST): Studio / game creator only.
--   "jump", n  : start Rebirth number n from zero (shop tier n + 1, the big duck at it, the lake size of that Rebirth,
--                no ducks / coins / crates / eggs in the boxes; the Sky Pond is owned from Rebirth 17, removed below 16)
--   "ready"    : the big duck at the next Rebirth's tier + exactly its coins (+ the Sky Pond price or upkeep if needed:
--                buy / pay them in Upgrades yourself, then press REBIRTH)
--   "now"      : everything done for you, the next Rebirth happens at once
local devRebirth = Remotes:FindFirstChild("DevRebirth") or Instance.new("RemoteFunction")
devRebirth.Name = "DevRebirth"
devRebirth.Parent = Remotes
devRebirth.OnServerInvoke = function(player, action, n)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "Test tool only." end
	local d, plot = sess.data, sess.plot
	sess.infiniteCoins = false
	player:SetAttribute("InfiniteCoins", nil)
	if action == "jump" then
		n = math.clamp(math.floor(tonumber(n) or 0), 0, Config.REBIRTH_MAX - 1)
		d.rebirths = n
		local shop = Config.shopTier(n)
		d.buyTier = shop
		d.central = { tier = shop, value = Config.centralStartValue(shop) }
		d.discovered[shop] = true
		for i = 1, MAX_SLOTS do d.slots[i] = 0 end
		d.unlocked = Config.lakeSlots(n)
		d.purchases = table.create(NUM_LEVELS, 0)
		d.coins = 0
		d.upgrades.ProcessorSpeed = 0
		if n >= Config.SKY_REBIRTH then d.upgrades.SkyPond = 1 elseif n < Config.SKY_REBIRTH - 1 then d.upgrades.SkyPond = 0 end
		d.unlocked = Config.lakeSlots(n, Lake.skyOwned(d))
		d.skyUpkeepPaid = false
		d.heldCrate = 0; d.crateBag = {}; d.incubating = nil
		attachCrateBack(player)
		sess.storedCount, sess.storedValue = 0, 0
		for l = 1, NUM_LEVELS do sess.storedByLevel[l] = 0 end
		Lake.clearSkyBox(sess)
		plot.generation += 1
		rebuildPlot(plot, d)
		applyUpgrades(sess)
		refreshButtons(plot, sess)
		refreshMachinePads(plot, sess)
		pushState(player)
		return true, "TEST: Rebirth " .. n .. " started (shop tier " .. shop .. ", lake " .. d.unlocked .. " spots" .. (Lake.skyOwned(d) and ", Sky Pond owned" or "") .. ")"
	end
	local req = Config.rebirthRequirement(d.rebirths + 1)
	if not req then return false, "No next Rebirth." end
	if d.central.tier < req.tier then
		d.central = { tier = req.tier, value = math.max(d.central.value, Config.centralStartValue(req.tier)) }
		d.discovered[req.tier] = true
		spawnCentral(plot, d)
	end
	if action == "ready" then
		local extra = 0
		if req.sky and not Lake.skyOwned(d) then extra = Config.skyPrice()
		elseif req.upkeep and not d.skyUpkeepPaid then extra = req.upkeep end
		d.coins = req.coins + extra
		refreshButtons(plot, sess)
		pushState(player)
		return true, "TEST: ready for Rebirth " .. (d.rebirths + 1) .. (extra > 0 and " (buy / pay the Sky Pond in Upgrades first)" or " - press REBIRTH")
	elseif action == "now" then
		d.coins = req.coins
		if req.sky and not Lake.skyOwned(d) then
			d.upgrades.SkyPond = 1
			Lake.showSky(plot, d)
			spawnCentral(plot, d)
			applyUpgrades(sess)
		end
		if req.upkeep then d.skyUpkeepPaid = true end
		sess.lastRebirth = 0
		local ok, res = tryRebirth(player)
		return ok, ok and ("TEST: Rebirth " .. tostring(res) .. " done!") or ("Rebirth failed: " .. tostring(res))
	end
	return false, "Unknown test action."
end

Remotes.DevGiveCrate.OnServerInvoke = function(player, tier)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "Test tool only." end
	tier = math.floor(tonumber(tier) or 0)
	local info = CrateConfig.byTier(tier)
	if not info then return false, "Crate number must be 1 to " .. #CrateConfig.CRATES .. "!" end
	sess.data.heldCrate = tier
	attachCrateBack(player)
	pushState(player)
	return true, info.name .. " in your hand!"
end

-- TEST TOOL (the x2 Coins button while the game pass doesn't exist yet): switches the permanent x2 Coins
-- on / off for this session. Only inside Roblox Studio or for the game's creator.
Remotes.DevToggleX2.OnServerInvoke = function(player)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not (RunService:IsStudio() or player.UserId == game.CreatorId) then return false, "Test tool only." end
	if Config.X2_CASH.gamePassId > 0 then return false, "Buy the game pass to test it." end
	sess.x2Cash = not sess.x2Cash
	pushState(player)
	return true, sess.x2Cash and "TEST: x2 Coins ON" or "TEST: x2 Coins OFF"
end
-- TEST PANEL (Studio only): switch the game passes on / off for yourself (not saved, this session only)
local DEV_PASSES = { X2Coins = "x2Cash", X2Eggs = "x2Eggs", AutoCollect = "autoPass", AutoCoins = "autoCoinsPass", AutoTransform = "autoTransformPass", BuyMax = "buyMaxPass" }
Remotes.DevTogglePass.OnServerInvoke = function(player, pass)
	local sess = sessions[player]
	if not sess then return false, "Please wait a moment and try again." end
	if not RunService:IsStudio() then return false, "Test tool only." end
	local key = DEV_PASSES[pass]
	if not key then return false, "Unknown pass." end
	sess[key] = not sess[key]
	if sess[key] and Config.PASS_TOGGLES[pass] then sess.data[Config.PASS_TOGGLES[pass]] = true end -- (12-13: switched ON too)
	pushState(player)
	refreshButtons(sess.plot, sess)
	return true, "TEST: " .. pass .. (sess[key] and " ON" or " OFF")
end

Remotes.FuseDuck.OnServerEvent:Connect(function(player, a, b, c)
	local sess = sessions[player]
	if not sess or os.clock() - sess.lastFuse < 0.3 then return end
	sess.lastFuse = os.clock()
	if a == "all" then
		tryFuseAll(player) -- the Fuse button: automatic, continuous fusion
	else
		tryFuse(player, a, b, c)
	end
end)
Remotes.ExpandLake.OnServerEvent:Connect(tryExpandLake)

-- Test hook, only inside Roblox Studio (never in a live server):
-- game.ServerStorage.TestHook:Invoke("start", "all") then :Invoke("result") -> report text
if RunService:IsStudio() then
	local api = {
		sessions = sessions, plots = plots, tryFuse = tryFuse, tryBuy = tryBuy, tryFuseAll = tryFuseAll, takeBoxEgg = takeBoxEgg, makeBoxEgg = makeBoxEgg, creditEgg = creditEgg,
		canLay = canLay, resetIncubator = resetIncubator, tryDeposit = tryDeposit, sanitize = sanitize, migrateCatalog = migrateCatalog, tryUpgrade = tryUpgrade, tryRebirth = tryRebirth, rebirthMult = rebirthMult, procTime = procTime, layInterval = layInterval, applyUpgrades = applyUpgrades, sessionSnapshot = sessionSnapshot, restoreSession = restoreSession, tryCollectCoins = tryCollectCoins, tryBuyMany = tryBuyMany, processEggs = processEggs, redeemCode = redeemCode, tryExpandLake = tryExpandLake,
		tryClaimDaily = tryClaimDaily, tryIncubate = tryIncubate, spawnDuck = spawnDuck, spawnEgg = spawnEgg, removeDuck = removeDuck, pushState = pushState,
		buyDucks = buyDucks, anyFusion = anyFusion, crateFromEgg = crateFromEgg, crateTick = crateTick, showIncubator = showIncubator, resizeBox = resizeBox, tryCommunity = tryCommunity, payOffline = payOffline, offlineEggs = offlineEggs, payOfflineOnLeave = function(p, s) return payOfflineOnLeave(p, s) end, tryClaimPlaytime = tryClaimPlaytime, tryClaimIndex = tryClaimIndex, playtimeTick = playtimeTick, padHandlers = padHandlers, flushWheel = function(p, s) return flushWheel(p, s, s.wheelPending) end, tryDepositX2 = tryDepositX2, tryFinishNow = tryFinishNow, cashCap = cashCap, trySpinWheel = trySpinWheel, procRate = procRate, drain = drain, moveCoins = moveCoins, procVals = function(s) return procVals(s) end, cashMult = cashMult, eggBoost = eggBoost, refreshMachinePads = refreshMachinePads, tryTransform = tryTransform, toggleAutoCollect = toggleAutoCollect, autoCollectTick = autoCollectTick, refreshButtons = refreshButtons, saveData = saveData, newData = newData, transformList = transformList,
		grantReward = grantReward, processedIncome = processedIncome, saveSettings = function(p, ...) local x = sessions[p]; if x then x.lastSettings = 0 end; return saveSettings(p, ...) end,
		shopBuy = function(p, ...) local x = sessions[p]; if x then x.lastShop = 0 end; return shopBuy(p, ...) end, processReceipt = function(r) return processReceipt(r) end, offlineGain = offlineGain, incomePerSecond = incomePerSecond,
		-- (REWORK 12-12)
		spawnCentral = spawnCentral, transformCount = transformCount, centralMult = centralMult, moveStrayDucks = moveStrayDucks, canMergeLevel = canMergeLevel,
		tryCrateBag = function(p, ...) local x = sessions[p]; if x then x.lastBag = 0 end; return tryCrateBag(p, ...) end, compactLake = compactLake, firstFreeSlot = firstFreeSlot, rebuildPlot = rebuildPlot,
	}
	local tests = script.Parent:FindFirstChild("Tests") and script.Parent.Tests:FindFirstChild("DuckTests")
	if tests then
		local hook = Instance.new("BindableFunction")
		hook.Name = "TestHook"
		hook.OnInvoke = function(cmd, arg) return require(tests).handle(api, cmd, arg) end
		hook.Parent = game:GetService("ServerStorage")
	end
end

------------------------------------------------------------
-- Main loop: egg laying + collecting at the bin
------------------------------------------------------------
-- FRIEND BOOSTS (12-11): every few seconds each player's number of Roblox friends in this server is counted
-- (Player:IsFriendsWith, cached per pair). Player attribute FriendCount (the HUD shows the boosts above the duck counter).
-- Studio test: the Test Panel's FRIENDS button sets a fake count (attribute DevFriends, Studio only).
do
	-- (12-12 h) FIX: the answer was cached for ever, so two players who became friends while in the same server (or
	-- who rejoined that server) never got the boost. Now "not friends" is asked again every FRIEND_RECHECK s and
	-- "friends" every 5 min, and a player's pairs are forgotten when they join / leave.
	local FRIEND_RECHECK = 15
	local pairCache = {} -- ["lowId:highId"] = { v = true / false, t = os.clock() }
	local function areFriends(a, b)
		local lo, hi = math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId)
		local k = lo .. ":" .. hi
		local c = pairCache[k]
		if not c or os.clock() - c.t > (c.v and 300 or FRIEND_RECHECK) then
			local ok, res = pcall(a.IsFriendsWith, a, b.UserId)
			if not ok then return c ~= nil and c.v or false end -- (try again next time)
			c = { v = res == true, t = os.clock() }
			pairCache[k] = c
		end
		return c.v
	end
	local function forget(player)
		local id = tostring(player.UserId)
		for k in pairs(pairCache) do
			local lo, hi = k:match("^(%d+):(%d+)$")
			if lo == id or hi == id then pairCache[k] = nil end
		end
	end
	local function countFriends()
		local list = Players:GetPlayers()
		for _, p in ipairs(list) do
			local sess = sessions[p]
			if sess then
				local n = 0
				for _, q in ipairs(list) do
					if q ~= p and q.Parent and areFriends(p, q) then n += 1 end
				end
				local dev = RunService:IsStudio() and tonumber(p:GetAttribute("DevFriends")) or nil
				if dev then n = dev end
				n = math.clamp(n, 0, Config.FRIEND_MAX)
				if sess.friends ~= n then
					sess.friends = n
					p:SetAttribute("FriendCount", n)
					pushState(p)
				end
			end
		end
	end
	Players.PlayerAdded:Connect(function(p) forget(p); task.delay(3, countFriends) end)
	Players.PlayerRemoving:Connect(function(p) forget(p); task.defer(countFriends) end)
	task.spawn(function() while true do task.wait(5); pcall(countFriends) end end)
	local dr = Remotes:FindFirstChild("DevSetFriends") or Instance.new("RemoteFunction")
	dr.Name = "DevSetFriends"
	dr.Parent = Remotes
	dr.OnServerInvoke = function(player)
		if not RunService:IsStudio() then return false, "Test tool only." end
		local n = ((tonumber(player:GetAttribute("DevFriends")) or 0) + 1) % (Config.FRIEND_MAX + 1)
		player:SetAttribute("DevFriends", n)
		countFriends()
		return true, "TEST: " .. n .. (n == 1 and " friend" or " friends") .. " in the server"
	end
end

-- EGG MULTIPLIER: a new random value every Config.EGG_MULT_SECONDS (shown above the central fountain)
-- (12-11) 70% of the time x1.0 .. x1.5 (good), 30% x0.5 .. x0.9 (bad); never the same value twice in a row
local function newEggMult()
	local last = workspace:GetAttribute("EggMultiplier")
	local v
	for _ = 1, 20 do
		if math.random() < (Config.EGG_MULT_GOOD_CHANCE or 0.7) then
			v = 1 + math.random(0, math.floor((Config.EGG_MULT_MAX - 1) * 10 + 0.5)) / 10
		else
			v = Config.EGG_MULT_MIN + math.random(0, math.floor((1 - Config.EGG_MULT_MIN) * 10 + 0.5) - 1) / 10
		end
		v = math.floor(v * 10 + 0.5) / 10
		if not last or math.abs(v - last) > 1e-6 then break end
	end
	workspace:SetAttribute("EggMultiplier", v)
	workspace:SetAttribute("EggMultEnds", workspace:GetServerTimeNow() + Config.EGG_MULT_SECONDS)
end
newEggMult()
task.spawn(function()
	while true do
		task.wait(1)
		if workspace:GetServerTimeNow() >= (workspace:GetAttribute("EggMultEnds") or 0) then newEggMult() end
	end
end)

local lastEggTick = os.clock()
while true do
	task.wait(0.2)
	local now = os.clock()

	if now - lastEggTick >= 0.5 then
		local stepDt = math.min(5, now - lastEggTick)
		lastEggTick = now
		for _, sess in pairs(sessions) do
			local plot, d = sess.plot, sess.data
			-- the BIG central duck lays its big egg (worth data.central.value) every 8 s (/ Production Speed)
			local ct = plot.nextCentralEgg
			if ct and plot.centralModel and now >= ct then
				if canLay(sess) then
					plot.nextCentralEgg = math.max(ct + layInterval(sess, d.central.tier), now + 0.05)
					if not crateFromEgg(sess) then spawnEgg(plot, "central", d.central.tier, centralMult(d)) end -- (rarely a crate instead)
				else
					plot.nextCentralEgg = now + 1 + math.random()
				end
			end
			-- (12-12 g) the SKY POND's big duck: same eggs, into the Sky Pond's own box
			local sk = plot.nextSkyEgg
			if sk and plot.skyCentralModel and now >= sk then
				if canLay(sess, true) then
					plot.nextSkyEgg = math.max(sk + layInterval(sess, d.central.tier), now + 0.05)
					spawnEgg(plot, "sky", d.central.tier, centralMult(d))
				else
					plot.nextSkyEgg = now + 1 + math.random()
				end
			end
			for idx, t in pairs(plot.nextEgg) do
				if now >= t then
					local lvl = d.slots[idx]
					if lvl > 0 then
						if canLay(sess, idx > Config.SKY_SLOT_OFFSET) then
							-- exactly one egg per interval (Production Speed divides it), counted from when it was due
							-- (not from this 0.5 s check), so the real rate is the one shown in the HUD
							plot.nextEgg[idx] = math.max(t + layInterval(sess, lvl), now + 0.05)
							spawnEgg(plot, idx, lvl) -- (12-12 e: crates only come from the big duck)
						else
							-- box full: production waits (no egg is lost) and resumes once eggs are collected
							plot.nextEgg[idx] = now + 1 + math.random()
						end
					end
				end
			end
			keepEggsInBox(plot)
			if plot.sky and next(plot.sky.boxEggs) then keepEggsInBox(plot.sky) end
			refreshIncubator(plot, sess) -- countdown on the INCUBATE button
			crateTick(sess, stepDt) -- timed crate drops
			if plot.owner then playtimeTick(sess, stepDt) end -- playtime rewards
			if d.boostMult ~= 1 and (d.boostEnds or 0) <= os.time() then Lake.syncBoost(d); pushState(plot.owner) end -- boost over (12-13: then the other one, if it still runs)
			if d.autoCollect and plot.owner then autoCollectTick(plot.owner, sess) end
			if plot.owner then Lake.autoTick(plot.owner, sess, stepDt) end -- (12-13 Auto Coins / Auto Transform passes)
		end
	end
	for player, sess in pairs(sessions) do processEggs(player, sess) end
end
