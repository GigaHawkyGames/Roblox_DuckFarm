-- Duck Evolution - shared configuration (server + client)
-- Tweak game balance here.

local Config = {}

-- MONEY (12-12 b): every coin amount of the game was divided by 8 (an Original egg is worth 1 coin) - same speed, smaller numbers
Config.START_COINS = 3             -- coins for a brand-new player (the first duck)
Config.DUCK_PRICE = 25             -- (legacy) base price of an Original Duck; real prices: Config.duckPrice
Config.FUSE_COUNT = 3              -- identical ducks needed to fuse
-- Egg box ---------------------------------------------------------------
Config.BOX_CAPACITY = 50           -- eggs the box can hold (per player; upgrades can raise sess.boxCapacity later)
Config.BOX_EGG_SCALE = 1.86        -- size of the physical eggs inside the box (chute eggs use EGG_SCALE)
-- Egg Processor (turns eggs into coins) -----------------------------------
-- UPGRADES (Upgrades menu: 2 columns, scrolls) -------------------------------------------------------
-- values[1] = no upgrade (level 0), values[k + 1] = value at level k (the last entry = max level).
-- costs[k] = price of level k (Golden Feathers, or coins when currency = "coins"); nil = can't be bought.
-- Upgrades are permanent: saved and NOT reset by Rebirth. Speed upgrades DIVIDE a time (10 s at x1.2 -> 8.33 s).
-- inMenu = false: not shown in the Upgrades menu (Processor Speed is the SPEED UP button on the tower).
local function series(first, step, n, digits) -- first, first + step ... (n + 1 values), rounded
	local t, m = {}, 10 ^ (digits or 4)
	for k = 0, n do t[k + 1] = math.floor((first + step * k) * m + 0.5) / m end
	return t
end
local function prices(base, growth, n) -- base x growth ^ (k - 1), rounded to "nice" numbers
	local t = {}
	for k = 1, n do
		local v = base * growth ^ (k - 1)
		local r = v < 100 and 1 or (v < 1000 and 5 or 50)
		t[k] = math.floor(v / r + 0.5) * r
	end
	return t
end
Config.UPGRADES = {
	-- egg box size: kept at 100 eggs max (every egg in the box is a physical model)
	-- (12-12 g) up to 200 eggs (15 levels); the box gets wider with it (BOX_GROW_PER_LEVEL in GameServer)
	EggStorage      = { name = "Egg Storage",       values = series(50, 10, 15),       costs = prices(15, 1.32, 15), color = "orange" },
	-- (12-12 g) the SKY POND's own egg box (only shown once the Sky Pond is bought)
	SkyEggStorage   = { name = "Sky Egg Storage",   values = series(50, 10, 15),       costs = prices(15, 1.32, 15), color = "orange", needsSky = true },
	ProductionSpeed = { name = "Production Speed",  values = series(1, 0.1, 10),       costs = prices(20, 1.4, 10), color = "green" },  -- ducks lay faster
	ProcessorSpeed  = { name = "Processor Speed",   values = {}, costs = {}, currency = "coins", inMenu = false },                    -- (tower SPEED UP button)
	CashStorage     = { name = "Cash Storage",      values = {}, costs = {}, currency = "coins", inMenu = false, color = "teal" }, -- (12-12 b: STORAGE floor button next to COLLECT)                    -- (filled in below)
	OfflineEarnings = { name = "Offline Earnings",  values = series(0.25, 0.05, 10),   costs = prices(25, 1.4, 10), color = "red" },    -- share of the income while away (25% .. 75%; ECON 12-03: was 50% .. 150%)
	-- (12-12 g) NO LIMIT: +0.25% per level for ever (400 levels = 100%); the price grows x1.3 per level
	GoldenLuck      = { name = "Golden Luck",       values = series(0, 0.0025, 400),   costs = prices(30, 1.3, 400), color = "gold", unlimited = true }, -- + chance of a Golden Feather per egg
	GoldenEggChance = { name = "Golden Egg Chance", values = series(0, 0.01, 10),      costs = prices(20, 1.4, 10), color = "yellow" }, -- + chance of a golden egg
	EggValue        = { name = "Egg Value",         values = series(1, 0.05, 20),      costs = prices(30, 1.3, 20), color = "pink" },   -- eggs deposited are worth more
	CrateDrops      = { name = "Crate Drops",       values = series(1, 0.1, 8),        costs = prices(40, 1.45, 8), color = "brown" },  -- x the chance of a crate per egg (1x .. 1.8x)
	IncubatorSpeed  = { name = "Incubator Speed",   values = series(1, 0.1, 20),       costs = prices(35, 1.3, 20), color = "cyan" },   -- crates hatch faster (12-12 g: up to x3)
	-- (12-12 g) PROCESSOR BOOST: a small permanent multiplier on the processor speed (+2% per level, x1.5 at the top)
	ProcessorBoost  = { name = "Processor Boost",   values = series(1, 0.02, 25),      costs = prices(40, 1.35, 25), color = "teal" },
	-- (12-12 g) BULK BUY: every BUY button buys x3 more ducks per level (Buy 25 -> 75 -> 225 ...); one level per tier
	BulkBuy         = { name = "Bulk Buy",          values = { 1, 3, 9, 27, 81, 243, 729, 2187, 6561, 19683, 59049, 177147, 531441, 1594323 }, costs = prices(20, 1.45, 13), color = "blue" }, -- (12-13: cheaper, was prices(40, 1.6, 13))
	-- (12-12 g) THE SKY POND: a second lake on a wooden platform above the first one (needed from Rebirth 17). Bought
	-- once with coins (Config.skyPrice), then every Rebirth after it needs its UPKEEP paid (Config.skyUpkeep).
	SkyPond         = { name = "Sky Pond",          values = { 0, 1 }, costs = {}, currency = "coins", special = "sky", color = "green" },
	-- REBIRTH HEAD START (id RebirthStartDuck; 12-12 g): every level = you start each Rebirth with the coins of
	-- HEAD_START_DUCKS ducks of the new shop tier (Config.headStartCoins).
	-- CRATE BACKPACK: how many crates can be stored (STORE button of the crate menu). Locked until its first level is bought.
	RebirthStartDuck = { name = "Rebirth Head Start", values = series(0, 1, 12, 0),    costs = prices(50, 1.6, 12), color = "green" }, -- start coins at every Rebirth
	-- (12-13) WALK SPEED: x1 .. x2 in 10 levels (+0.1 each); FEATHER BOOST: every Golden Feather drop from eggs and the
	-- Rebirth feathers x1 .. x3 (+0.1 per level)
	WalkSpeed       = { name = "Walk Speed",        values = series(1, 0.1, 10),       costs = prices(30, 1.5, 10), color = "cyan" },
	FeatherBoost    = { name = "Feather Multiplier",     values = series(1, 0.1, 20),       costs = prices(40, 1.35, 20), color = "gold" },
	CrateBackpack   = { name = "Crate Backpack",    values = series(0, 1, 12, 0),    costs = prices(30, 1.5, 12), color = "brown" },  -- (12-12 c) LOCKED at level 0; every level = +1 crate (1 .. 12)
}
-- (12-14) grouped so similar upgrades sit side by side (2 columns): eggs | eggs, money | money, feathers | feathers,
-- crates | crates, buying | Rebirth, backpack | walk speed, and the Sky Pond pair last (shown later in the game).
-- (Cash Storage and Processor Speed are not cards: they are floor buttons.)
Config.UPGRADE_ORDER = { "ProductionSpeed", "EggValue", "GoldenEggChance", "EggStorage", "ProcessorBoost", "OfflineEarnings",
	"GoldenLuck", "FeatherBoost", "CrateDrops", "IncubatorSpeed", "BulkBuy", "RebirthStartDuck", "CrateBackpack", "WalkSpeed",
	"SkyPond", "SkyEggStorage", "CashStorage", "ProcessorSpeed" } -- (12-12 g: the backpack, then the Sky Pond are the last cards)
Config.HEAD_START_DUCKS = 5
function Config.headStartCoins(level, rebirths) -- coins a Rebirth starts with (Head Start level, the NEW Rebirth count)
	local lv = Config.Levels[Config.shopTier(rebirths)]
	return math.max(0, math.floor(tonumber(level) or 0)) * Config.HEAD_START_DUCKS * lv.basePrice * Config.duckPriceMult(rebirths)
end
function Config.upgradeMax(id)
	return #Config.UPGRADES[id].values - 1
end
function Config.upgradeValue(id, level)
	local u = Config.UPGRADES[id]
	level = math.clamp(math.floor(tonumber(level) or 0), 0, #u.values - 1)
	return u.values[level + 1]
end
function Config.upgradeCost(id, level) -- price of buying `level` (nil = not priced yet)
	return Config.UPGRADES[id].costs[level]
end

-- Rebirth (REWORK 12-12) ------------------------------------------------------
-- THE LAKE: 12 small spots (the first 2 rows) + the BIG CENTRAL DUCK (2 x 2 spots in the middle, with its own chute) +
-- 8 WAITING spots next to it (room for the merges of the last duck). The other spots stay empty (kept for later).
-- SHOP: the BUY buttons sell the tier of the Rebirth: shopTier(R) = R + 1 (tier 1 at the start, 2 after Rebirth 1 ...).
-- CENTRAL DUCK: starts every Rebirth at the shop tier. TRANSFORM (free) needs the 12 small spots filled with ducks of
-- the central tier (or better): it absorbs EVERY small duck and goes up one tier; its egg value grows by the egg values
-- of the absorbed ducks (it starts at CENTRAL_START_MULT x its tier's egg). MERGE (3 -> 1) only makes ducks up to the
-- central tier, so there is no merging before the first Transform of each Rebirth.
-- The central duck can go up to CENTRAL_MAX_ABOVE tiers above the shop (the 8 waiting spots are enough for that).
-- To do Rebirth n: the central duck at shopTier + REBIRTH_TIERS(n) (3 tiers for Rebirths 1-10, 4 from Rebirth 11) and
-- rebirthCoins(n) coins. A Rebirth resets: coins to 0, the small ducks, the central duck (back to the new shop tier),
-- the duck prices and the Processor Speed upgrade. Kept: Golden Feathers, every other upgrade, Duck Index, crates,
-- eggs (basket + processor). Reward: coin multiplier x2 (2^Rebirths) + Golden Feathers 25 x n. No Rebirth limit.
Config.SMALL_SLOTS = 12
-- GUIDE (new players): 1 buy a duck, 2 pick up eggs, 3 deposit, 4 collect the coins, 5 done ("TUTORIAL COMPLETE").
-- The menus open after step 4 (Config.GUIDE_UI_STEP). The FIRST time the lake is ready to TRANSFORM, arrows on the
-- ground lead the player to the TRANSFORM button (once: data.transformGuideDone).
Config.GUIDE_DONE = 5
Config.GUIDE_UI_STEP = 5
Config.WAIT_PADS = { 15, 16, 21, 22, 17, 18, 23, 24 } -- waiting spots (lily pad SlotIndex), nearest to the big duck first
Config.CENTRAL_PADS = { 13, 14, 19, 20 }             -- the 2 x 2 spots under the big duck (hidden)
-- (12-12 g) the 12 spots BEHIND the big duck (used when the lake grows): outer columns first (their eggs go down the side
-- chutes; the 4 inner ones were re-routed to the side chutes too)
Config.EXTRA_PADS = { 29, 27, 28, 30, 35, 33, 34, 36, 25, 26, 31, 32 }
Config.LAKE_SLOTS = Config.SMALL_SLOTS + #Config.WAIT_PADS -- spots a duck can use (20)
Config.TRANSFORM_NEED = 12
-- (12-13) TRANSFORM needs as many ducks as the player's Rebirths, from Rebirth 12 on (13 Rebirths = 13 ducks ...)
function Config.transformNeed(rebirths)
	return math.max(Config.TRANSFORM_NEED, math.max(0, math.floor(tonumber(rebirths) or 0)))
end
Config.CENTRAL_START_MULT = 3
Config.CENTRAL_MAX_ABOVE = 5
Config.CENTRAL_SCALE = 4.6      -- size of the big duck (small ducks: Config.scaleFor ~1.7)
Config.BIG_EGG_SCALE = 1.35     -- the big duck's eggs are bigger
Config.REBIRTH_MAX = 27 -- (12-13) the LAST Rebirth: Rebirth 27 needs the last duck (Galaxy Duck, tier 43); no Rebirth after it
Config.REBIRTH_FEATHERS_PER = 25
Config.REBIRTH_COINS_BASE = 750 -- (12-12 b: was 6000)
Config.REBIRTH_COINS_GROWTH = 1.05
Config.REBIRTH_FIRST_COINS = 1000 -- (12-12 e) the first Rebirth costs exactly 1K coins (the formula below gives 750)
local function nice3(v) -- rounds to 3 significant digits (prices / requirements stay readable)
	if v ~= v or v == math.huge then return v end
	if v < 1000 then return math.floor(v + 0.5) end
	local m = 10 ^ (math.floor(math.log10(v)) - 2)
	return math.floor(v / m + 0.5) * m
end
Config.nice3 = nice3
Config.REBIRTH_REQUIREMENTS = {} -- (optional overrides per Rebirth number: { tier =, coins = })
Config.REBIRTH_RESET = { coins = true, ducks = true }

-- STUDIO FRESH START (12-10): true = every playtest IN STUDIO starts as a brand-new player (starter duck, start coins,
-- the guide arrows) and NOTHING is saved, so the real save is never touched. false = Studio loads / saves the real save.
-- (Has no effect in the published game.)
Config.STUDIO_FRESH_START = true
-- SAVE VERSION (12-12 e): the player saves (DataStore "DuckEvolution_v<n>") and the leaderboards (their stores get
-- "_S<n>") belong to this version. 2 = everyone starts again from zero with the new economy (the v1 data stays stored
-- untouched, so going back to 1 would bring it back).
Config.SAVE_VERSION = 2
local function R0(r) return math.max(0, math.floor(tonumber(r) or 0)) end
function Config.rebirthMultiplier(rebirths)
	return 2 ^ math.min(R0(rebirths), Config.REBIRTH_MAX)
end
function Config.rebirthFeathers(n) -- feathers for doing Rebirth number n (1-based)
	return Config.REBIRTH_FEATHERS_PER * n
end
function Config.shopTier(rebirths) -- the duck tier the BUY buttons sell with this many Rebirths
	return math.min(#Config.Levels, R0(rebirths) + 1)
end
-- (12-12 g) REBIRTH n needs the big duck at tier 4, 6, 7, 9, 10, 12, 13 ... (+2, +1, +2, +1 ...; at most the last duck).
-- The shop stays at Rebirths + 1, so every Rebirth needs a few more TRANSFORMs than the one before.
function Config.rebirthTargetTier(n)
	n = math.max(1, math.floor(tonumber(n) or 1))
	return math.min(#Config.Levels, 4 + (n - 1) + math.ceil((n - 1) / 2))
end
-- THE LAKE GROWS (12-12 g; 12-13): to make N ducks (Config.transformNeed) that are g tiers above the shop, the merges
-- need N + 2 x (g - 1) spots, so the usable spots are max(20, N + 2g - 2) for the Rebirth being played
-- (g = the next Rebirth's tier - the shop tier). Without the Sky Pond: at most the bottom lake's 32.
-- Bottom lake: 32 spots (12 small + 8 waiting + 12 behind the big duck); more than 32 = the SKY POND (Rebirth 17+).
Config.BOTTOM_SLOTS = 32
function Config.lakeGap(rebirths)
	local r = R0(rebirths)
	return math.max(0, Config.rebirthTargetTier(r + 1) - Config.shopTier(r))
end
function Config.lakeSlots(rebirths, skyOwned)
	local v = math.clamp(Config.transformNeed(rebirths) + 2 * Config.lakeGap(rebirths) - 2, Config.LAKE_SLOTS, 64)
	if skyOwned == false then v = math.min(v, Config.BOTTOM_SLOTS) end
	return v
end
function Config.rebirthCap(rebirths) -- the highest tier the central duck can reach in this Rebirth
	-- (12-13) exactly the tier the next Rebirth needs: no TRANSFORM after that (after the last Rebirth: the last duck)
	return math.min(#Config.Levels, math.max(Config.shopTier(rebirths), Config.rebirthTargetTier(R0(rebirths) + 1)))
end
-- SKY POND (12-12 g): Rebirth SKY_REBIRTH needs it bought; every Rebirth after that needs its upkeep paid.
-- (12-13: 16, was 17 - with the bigger TRANSFORMs the lake of Rebirth 15 needs 35 spots, more than the bottom 32)
Config.SKY_REBIRTH = 16
Config.SKY_SLOT_OFFSET = 36 -- sky lily pads are SlotIndex 37 .. 72
function Config.skyPrice() return nice3(Config.rebirthCoins(Config.SKY_REBIRTH) * 2 / 3) end
function Config.skyUpkeep(n) -- upkeep to pay before Rebirth n (n > SKY_REBIRTH), 1/4 of its coins
	return nice3(Config.rebirthCoins(n) / 4)
end
function Config.skyShown(rebirths) return R0(rebirths) >= Config.SKY_REBIRTH - 1 end -- (the card appears one Rebirth before)
function Config.centralStartValue(tier)
	return Config.CENTRAL_START_MULT * Config.Levels[tier].eggValue
end
function Config.rebirthRequirement(n)
	n = math.floor(tonumber(n) or 0)
	if n < 1 then return nil end
	if Config.REBIRTH_REQUIREMENTS[n] then return Config.REBIRTH_REQUIREMENTS[n] end
	return { tier = Config.rebirthTargetTier(n), coins = Config.rebirthCoins(n),
		sky = n >= Config.SKY_REBIRTH or nil, upkeep = n > Config.SKY_REBIRTH and Config.skyUpkeep(n) or nil }
end
-- (12-12 g) coins needed for Rebirth n, from a simulation of the new rules (lake that grows, Bulk Buy, the Sky Pond's
-- second big duck from Rebirth 17) so that Rebirth n takes about 12 + 2 x (n - 1) minutes (12, 14, 16 ... min);
-- Rebirth 1 stays 1K. After Rebirth 45: x2 per Rebirth (the coin multiplier) x the longer time.
-- (12-13 b) new simulation: TRANSFORM needs max(12, Rebirths) ducks, Sky Pond at Rebirth 16, duck prices x
-- Config.duckPriceMult. Rebirth n takes about 12 + 2(n-1) + 0.142(n-1)^2 minutes (12 min ... 56 at Rebirth 13 ... 160 at
-- Rebirth 27, ~32 h in all without passes). The part spent EVOLVING (collecting eggs to buy ducks + TRANSFORM) goes
-- from 70% (Rebirth 1) to 25% (Rebirth 27): from about Rebirth 13 collecting eggs for these coins takes longer than
-- evolving, and the last Rebirths need about 2 h of it.
Config.REBIRTH_COINS_TABLE = { 1e3, 6.12e4, 4.76e5, 1.11e7, 7.9e7, 1.74e9, 1.23e10, 2.64e11, 1.85e12, 3.87e13, 2.68e14, 5.55e15, 3.8e16, 8.41e17,
	6.14e18, 7.98e19, 1.53e21, 3.26e22, 2.3e23, 4.85e24, 3.38e25, 7.03e26, 4.85e27, 1e29, 6.82e29, 1.39e31, 9.44e31 }
-- (12-13) DUCK PRICES follow the coin multiplier: price x 2^Rebirths x DUCK_PRICE_TABLE[Rebirths + 1], so buying ducks
-- always needs eggs collected first (before, ducks got 2x cheaper compared to the income with every Rebirth).
Config.DUCK_PRICE_TABLE = { 1, 1.79, 2.5, 2.46, 3.06, 2.97, 3.42, 3.3, 3.67, 3.55, 3.86, 3.73, 3.99, 3.78, 3.93, 3.73, 5.93, 5.61, 5.72, 5.4, 5.46,
	5.14, 5.15, 4.82, 4.78, 4.45, 4.36 }
function Config.duckPriceMult(rebirths)
	if rebirths == nil then return 1 end
	local r = math.max(0, math.floor(tonumber(rebirths) or 0))
	local t = Config.DUCK_PRICE_TABLE
	return Config.rebirthMultiplier(r) * (t[r + 1] or t[#t])
end
function Config.rebirthCoins(n)
	n = math.max(1, math.floor(tonumber(n) or 1))
	if n == 1 and Config.REBIRTH_FIRST_COINS then return Config.REBIRTH_FIRST_COINS end
	local t = Config.REBIRTH_COINS_TABLE
	if t[n] then return t[n] end
	local last = #t
	local function mins(k) return 12 + 2 * (k - 1) end
	return nice3(t[last] * 2 ^ (n - last) * mins(n) / mins(last))
end
-- (old name kept) the duck a Rebirth starts with = the shop tier
function Config.rebirthStartTier(_upgradeLevel, rebirths)
	return Config.shopTier(rebirths)
end
-- TRANSFORM of the central duck: nil when it can't go higher in this Rebirth (or it is the last duck)
function Config.transformInfo(centralTier, rebirths)
	centralTier = math.floor(tonumber(centralTier) or 1)
	local target = centralTier + 1
	if not Config.Levels[target] then return nil, "last" end
	if target > Config.rebirthCap(rebirths) then return nil, "rebirth" end
	return { from = centralTier, target = target, need = Config.transformNeed(rebirths) }
end

-- DAILY REWARDS: 7 days in a row, from worse to better (missing a day starts again at day 1; after day 7
-- the week starts again). One claim per UTC day (Config.dayIndex).
--   coins: minutes of the player's current income (min = floor)    feathers: Golden Feathers
--   boost: coin multiplier for a while                             crate: the crate of the player's best duck
--   duck : a duck one tier above the BUY tier (to the first free lily pad)
Config.DAILY = {
	{ kind = "coins", minutes = 2, min = 4 },              -- small: must not skip the start of the game
	{ kind = "feathers", amount = 15 },
	{ kind = "coins", minutes = 8, min = 13 },
	{ kind = "boost", mult = 2, minutes = 3 },             -- (12-13: boosts are rare and short, 2..5 min)
	{ kind = "duck" },
	{ kind = "boost", mult = 3, minutes = 5, feathers = 50 },
	{ kind = "crate", feathers = 100 },                     -- the crate of the best duck you have + feathers
}
Config.DAILY_FALLBACK_FEATHERS = 50 -- given instead of a crate / duck when there is no room for it
-- LUCKY WHEEL: one FREE spin per day (UTC) + spins earned (Playtime / Duck Index rewards, spin packs). The Daily Reward gives none (12-08).
-- 8 prizes, clockwise from the top; the better the prize, the smaller its weight (chance = weight / total).
Config.WHEEL_SPINS_PER_DAILY = 0
Config.WHEEL_GRANT_DELAY = 5.6 -- seconds after a spin before the prize is given (the wheel turns 5 s, then YOU WON)
Config.WHEEL_HISTORY = 10 -- prizes kept in the wheel's history
Config.WHEEL = {
	{ kind = "coins", minutes = 2, min = 6, label = "Coins", weight = 34, color = Color3.fromRGB(255, 196, 40) },
	-- (12-13) feathers: amount x (Rebirths + 1), so they stay worth it (perRebirth; see Config.scaleReward)
	{ kind = "feathers", amount = 10, perRebirth = true, label = "+10", weight = 24, color = Color3.fromRGB(70, 200, 255) },
	{ kind = "coins", minutes = 10, min = 25, label = "Coins+", weight = 16, color = Color3.fromRGB(110, 215, 70) },
	{ kind = "boost", mult = 2, minutes = 3, label = "Boost", weight = 6, color = Color3.fromRGB(255, 110, 190) },
	{ kind = "feathers", amount = 50, perRebirth = true, label = "+50", weight = 8, color = Color3.fromRGB(165, 95, 245) },
	{ kind = "crate", label = "Crate", weight = 7, color = Color3.fromRGB(255, 145, 40) },
	{ kind = "coins", minutes = 60, min = 125, label = "Jackpot", weight = 4, color = Color3.fromRGB(60, 205, 175) },
	{ kind = "duck", label = "Duck!", weight = 1, color = Color3.fromRGB(240, 70, 80) },
}
-- PLAYTIME REWARDS: minutes played TODAY (UTC day, online time; it adds up over every visit that day).
-- Each reward is claimed once per day in the Playtime window. at = minutes needed. Extra fields: feathers / spins.
Config.PLAYTIME = {
	{ at = 5, kind = "coins", minutes = 3, min = 6 },
	{ at = 10, kind = "feathers", amount = 10 },
	{ at = 15, kind = "feathers", amount = 15 },              -- (12-13: was a wheel spin)
	{ at = 20, kind = "coins", minutes = 5, min = 10 },       -- (12-13: was a boost)
	{ at = 30, kind = "feathers", amount = 25, spins = 1 },   -- (12-13: the ONLY wheel spin of Playtime)
	{ at = 45, kind = "crate" },
	{ at = 60, kind = "coins", minutes = 30, min = 125 },
	{ at = 90, kind = "feathers", amount = 60 },
}
-- DUCK INDEX REWARDS: one every 4 ducks discovered, claimed in order in the Duck Index. Small at first, big later.
-- duck: a duck `plus` tiers above the BUY tier (to the lake). Extra fields: feathers / spins.
Config.INDEX_REWARDS = {
	{ need = 4, kind = "feathers", amount = 20 },  -- (12-13: no wheel spins in the Index rewards any more)
	{ need = 8, kind = "coins", minutes = 15, min = 63, feathers = 30 },
	{ need = 12, kind = "boost", mult = 2, minutes = 5, feathers = 50 },
	{ need = 16, kind = "feathers", amount = 100 },
	{ need = 20, kind = "crate", feathers = 150 },
	{ need = 24, kind = "coins", minutes = 60, min = 625, feathers = 200 },
	{ need = 28, kind = "boost", mult = 3, minutes = 5, feathers = 300 },
	{ need = 32, kind = "duck", plus = 2, feathers = 500 },
	{ need = 36, kind = "boost", mult = 3, minutes = 5, feathers = 800 },
	{ need = 40, kind = "duck", plus = 3, feathers = 1500 },
}
-- REWARDS GROW WITH REBIRTHS (Daily, Playtime, Lucky Wheel), so they stay worth it all game long:
--   Golden Feathers x (1 + 0.25 x Rebirths)     coin minimums x 2^Rebirths (the coin amounts themselves are minutes of
--   income, which already grows)              boosts last (1 + 0.25 x Rebirths) x longer
-- Config.scaleReward(r, rebirths) -> a scaled copy of the reward (crates / ducks / spins are not changed)
-- (12-13) BOOSTS are rare and short: every boost lasts 2..5 min; getting the same boost again starts its time again
-- (it never adds up); x2 and x3 have their own timers and the stronger running one counts.
Config.BOOST_MIN_MINUTES = 2
Config.BOOST_MAX_MINUTES = 5
function Config.boostMinutes(m) return math.clamp(math.floor((tonumber(m) or 0) + 0.5), Config.BOOST_MIN_MINUTES, Config.BOOST_MAX_MINUTES) end
Config.REWARD_FEATHERS_PER_REBIRTH = 0.25 -- ECON 12-03: was 0.5 (x9.5 at R17 made rewards ~75% of all feathers)
function Config.rewardScale(rebirths)
	local R = math.max(0, math.floor(tonumber(rebirths) or 0))
	return { feathers = 1 + Config.REWARD_FEATHERS_PER_REBIRTH * R, coinsMin = 2 ^ R, boostMinutes = 1, R = R } -- (12-13: boosts no longer grow)
end
function Config.scaleReward(r, rebirths)
	local k = Config.rewardScale(rebirths)
	local s = table.clone(r)
	if s.kind == "feathers" and s.amount then
		if s.perRebirth then s.amount = s.amount * (k.R + 1) else s.amount = math.floor(s.amount * k.feathers + 0.5) end
	end
	if s.feathers then s.feathers = math.floor(s.feathers * k.feathers + 0.5) end
	if s.kind == "coins" and s.min then s.min = math.floor(s.min * k.coinsMin + 0.5) end
	if s.kind == "boost" and s.minutes then s.minutes = Config.boostMinutes(s.minutes * k.boostMinutes) end
	return s
end
-- ROBUX (game passes / developer products). 0 = not created yet: the button keeps working as now (free / test).
-- Create them on the Creator Dashboard (game > Monetization) and paste the IDs here:
Config.ROBUX = {
	AutoCollectPass = 0,          -- game pass: AUTO COLLECT button (0 = free for everybody)
	FinishProcessorProduct = 0,   -- developer product: FINISH NOW at the egg tower (0 = free)
	FinishIncubatorProduct = 0,   -- developer product: FINISH NOW at the incubator (0 = free)
}
-- COIN SHOP (Robux). id = the game pass / developer product id on Roblox (0 = not created yet: in Studio it is given
-- for free to test, in a live server the button says "Soon"). price = the price to set on Roblox (shown until the real
-- price is read from Roblox). Every purchase is checked and given on the SERVER (MarketplaceService.ProcessReceipt).
--   kind: pass (permanent) / coins (minutes of your income, at least `min`) / boost (x mult coins for `minutes`) /
--         spins (Lucky Wheel spins) / finish (FINISH NOW) / gift (a pass bought for another player in the server)
Config.SHOP = {
	{ key = "X2Coins",     section = "Game Passes", kind = "pass",  name = "x2 Coins",     text = "Double coins forever", icon = "i2_coin",  price = 50 },
	{ key = "X2Eggs",      section = "Game Passes", kind = "pass",  name = "x2 Eggs",      text = "Eggs worth double forever", icon = "egg_golden", price = 50 },
	{ key = "AutoCollect", section = "Game Passes", kind = "pass",  name = "Auto Collect", text = "Eggs go to your basket by themselves", icon = "magnet", price = 30 },
	-- (12-13) 3 more passes, each with an ON / OFF switch in this shop once owned (Config.PASS_TOGGLES)
	{ key = "AutoCoins",     section = "Game Passes", kind = "pass", name = "Auto Coins",     text = "Coins are collected by themselves", icon = "i2_coin", price = 30 },
	{ key = "AutoTransform", section = "Game Passes", kind = "pass", name = "Auto Transform", text = "The big duck transforms by itself", icon = "duck_up", price = 30 }, -- (duck_up: a duck + an up arrow)
	{ key = "BuyMax",        section = "Game Passes", kind = "pass", name = "Buy Max",        text = "Last BUY button buys the most you can", icon = "i2_arrow", price = 10 },
	{ key = "Coins1", section = "Coins", kind = "coins", minutes = 30,   min = 125,    name = "Pile of Coins",  text = "30 min of income", icon = "i2_coin", price = 10 },
	{ key = "Coins2", section = "Coins", kind = "coins", minutes = 120,  min = 625,    name = "Bag of Coins",   text = "2 h of income",   icon = "i2_coin", price = 20 },
	{ key = "Coins3", section = "Coins", kind = "coins", minutes = 480,  min = 3125,   name = "Chest of Coins", text = "8 h of income",   icon = "i2_coin", price = 35 },
	{ key = "Coins4", section = "Coins", kind = "coins", minutes = 1440, min = 12500,  name = "Vault of Coins", text = "24 h of income",  icon = "i2_coin", price = 50 },
	{ key = "Boost2", section = "Boosts", kind = "boost", mult = 2, minutes = 5, name = "x2 Coins",  text = "5 minutes", icon = "potion_purple", price = 10 },
	{ key = "Boost3", section = "Boosts", kind = "boost", mult = 3, minutes = 5, name = "x3 Coins",  text = "5 minutes",     icon = "potion_purple", price = 25 },
	{ key = "Spins2",  section = "Wheel Spins", kind = "spins", amount = 2,  name = "+2 Spins",  text = "Lucky Wheel", icon = "i2_wheel", price = 10 },
	{ key = "Spins5",  section = "Wheel Spins", kind = "spins", amount = 5,  name = "+5 Spins",  text = "Lucky Wheel", icon = "i2_wheel", price = 20 },
	{ key = "Spins10", section = "Wheel Spins", kind = "spins", amount = 10, name = "+10 Spins", text = "Lucky Wheel", icon = "i2_wheel", price = 35 },
	{ key = "FinishProcessor", kind = "finish", name = "Finish Now (tower)",     price = 10 },
	{ key = "FinishIncubator", kind = "finish", name = "Finish Now (incubator)", price = 10 },
	{ key = "GiftX2Coins",     kind = "gift", gives = "X2Coins",     name = "Gift: x2 Coins",     price = 50 },
	{ key = "GiftX2Eggs",      kind = "gift", gives = "X2Eggs",      name = "Gift: x2 Eggs",      price = 50 },
	{ key = "GiftAutoCollect", kind = "gift", gives = "AutoCollect", name = "Gift: Auto Collect", price = 30 },
	{ key = "GiftAutoCoins",     kind = "gift", gives = "AutoCoins",     name = "Gift: Auto Coins",     price = 30 },
	{ key = "GiftAutoTransform", kind = "gift", gives = "AutoTransform", name = "Gift: Auto Transform", price = 30 },
	{ key = "GiftBuyMax",        kind = "gift", gives = "BuyMax",        name = "Gift: Buy Max",        price = 10 },
	-- WELCOME BACK window: the EGGS laid while away, claimed x1 for free or x2 for Robux (only in that window)
	{ key = "OfflineX2",       kind = "offline2", name = "Offline Earnings x2", price = 15 },
	-- FRIEND PRICE (12-11): a friend code makes every game pass cost 2 Robux for that player (developer products that
	-- give the pass; the shop shows these instead of the game passes once the code is redeemed)
	{ key = "FriendX2Coins",     kind = "friendpass", gives = "X2Coins",     name = "Friend Price: x2 Coins",     price = 2 },
	{ key = "FriendX2Eggs",      kind = "friendpass", gives = "X2Eggs",      name = "Friend Price: x2 Eggs",      price = 2 },
	{ key = "FriendAutoCollect", kind = "friendpass", gives = "AutoCollect", name = "Friend Price: Auto Collect", price = 2 },
	{ key = "FriendAutoCoins",     kind = "friendpass", gives = "AutoCoins",     name = "Friend Price: Auto Coins",     price = 2 },
	{ key = "FriendAutoTransform", kind = "friendpass", gives = "AutoTransform", name = "Friend Price: Auto Transform", price = 2 },
	{ key = "FriendBuyMax",        kind = "friendpass", gives = "BuyMax",        name = "Friend Price: Buy Max",        price = 2 },
}
-- the ids, filled in when the passes / products are created on Roblox (Creator Dashboard > Monetization)
Config.SHOP_IDS = { -- (created 12-08 on Roblox: game passes for "pass", developer products for the rest)
	X2Coins = 2114627097, X2Eggs = 2114249182, AutoCollect = 2113269194,
	Coins1 = 3741755620, Coins2 = 3741755624, Coins3 = 3741755632, Coins4 = 3741755644,
	Boost2 = 3741755654, Boost3 = 3741755673,
	Spins2 = 3741755679, Spins5 = 3741755686, Spins10 = 3741755692,
	FinishProcessor = 3741755707, FinishIncubator = 3741755719,
	GiftX2Coins = 3741755729, GiftX2Eggs = 3741755737, GiftAutoCollect = 3741755742,
	OfflineX2 = 3742059606,
	FriendX2Coins = 3743452877, FriendX2Eggs = 3743452983, FriendAutoCollect = 3743453002, -- (12-11: 2 Robux each)
	-- (12-13) created on Roblox: 3 game passes + their friend price (2 Robux) and gift products
	AutoCoins = 2121641058, AutoTransform = 2120356865, BuyMax = 2120830805,
	FriendAutoCoins = 3744570681, FriendAutoTransform = 3744570706, FriendBuyMax = 3744570739,
	GiftAutoCoins = 3744570769, GiftAutoTransform = 3744570794, GiftBuyMax = 3744570819,
}
-- (12-13) the passes with an ON / OFF switch in the Coin Shop: pass key -> the saved switch (data[field])
Config.PASS_TOGGLES = { AutoCoins = "autoCoins", AutoTransform = "autoTransform", BuyMax = "buyMax" }
Config.ALL_PASSES = { "X2Coins", "X2Eggs", "AutoCollect", "AutoCoins", "AutoTransform", "BuyMax" }
Config.SHOP_SECTIONS = { "Coins", "Boosts", "Wheel Spins", "Game Passes" }
-- Studio only: ignore the game passes the creator owns (the owner of a game always owns its passes), so buying
-- them can be tried in Studio (test purchases, no Robux). Live servers are never affected.
Config.STUDIO_TEST_BUYING = true
-- JOIN COMMUNITY sign (next to the incubator): members of the Roblox community collect a coin reward after every
-- `everySecs` of play time (counted only while online). groupId = 0: no community yet ("coming soon"; TEST in Studio).
Config.COMMUNITY = { groupId = 0, everySecs = 600, minutes = 3, min = 63 }
-- 12-09: the community is OFF for now (creating one costs 100 Robux). The sign + button of every island are kept in
-- ServerStorage.Community_disabled (PlayerIsland1..6). To turn it on: create the community, put its id in groupId,
-- set enabled = true and move each CommunitySign / CommunityButton back into its PlayerIsland.
Config.COMMUNITY.enabled = false
function Config.communityReward(rebirths, income, cashMult)
	local c = Config.COMMUNITY
	return math.max(math.floor(c.min * 2 ^ (rebirths or 0)), math.floor((income or 0) * (cashMult or 1) * c.minutes * 60))
end
Config.GIFTS_ENABLED = false -- (Gifts window: "coming soon" until gifting has been tested with real purchases)
function Config.shopItem(key) for _, it in ipairs(Config.SHOP) do if it.key == key then return it end end end
function Config.shopId(key) return Config.SHOP_IDS[key] or 0 end

function Config.wheelChance(i)
	local total = 0
	for _, p in ipairs(Config.WHEEL) do total += p.weight end
	return Config.WHEEL[i].weight / total
end

-- Golden Feathers --------------------------------------------------------
-- Collecting an egg from the box (by touching it) can give Golden Feathers. Chance per egg type:
-- Original 1%, +0.4% per level ... King 5%. Golden Luck: after GOLDEN_LUCK_EGGS eggs in a row without a
-- feather, the next collected egg always gives one (the counter resets after every reward).
Config.FEATHER_CHANCE_BASE = 0.01
Config.FEATHER_CHANCE_STEP = 0.004
Config.FEATHERS_PER_REWARD = 1
Config.GOLDEN_LUCK_EGGS = 40
-- Golden Feathers now: one feather every FEATHER_EGGS_MAX collected eggs at most, at a random moment
-- (a new random target 1..FEATHER_EGGS_MAX after each feather); the Golden Luck upgrade adds a chance per egg.
Config.FEATHER_EGGS_MAX = 50
-- Daily limit: a player can collect at most FEATHERS_PER_DAY Golden Feathers from eggs per day (UTC day).
-- (Rebirth rewards do not count.) The HUD shows "Collected N / 500".
Config.FEATHERS_PER_DAY = 500
-- PERMANENT x2 COINS (game pass): doubles every coin multiplier forever (x1 -> x2, Rebirth x2 -> x4 ...).
-- gamePassId = 0 -> not on sale yet (the HUD button says "coming soon").
Config.X2_CASH = { gamePassId = 0, multiplier = 2 }
-- HUD SCALE (12-11): one rule for every screen GUI (MainUI, crate menu, toasts, guide...). Up to 1080p it is the old rule
-- (design size 1300 x 780, max x1.25 at 1920 x 1080). Bigger PC screens (1440p, 4K, ultrawide, portrait monitors) keep
-- growing in proportion from 1080p (x1.67 at 2560 x 1440, x2.5 at 4K) instead of staying at x1.25 = tiny on big screens.
function Config.hudScale(vp)
	vp = vp or Vector2.new(1280, 800)
	local s = math.min(vp.Y / 780, vp.X / 1300)
	if s > 1.25 then s = math.max(1.25, math.min(vp.Y / 864, vp.X / 1536)) end
	return math.floor(math.clamp(s, 0.5, 3) * 100 + 0.5) / 100
end
function Config.dayIndex(t) return math.floor((t or os.time()) / 86400) end
-- WEEKLY LEADERBOARDS (12-10): a week starts every MONDAY 00:00 UTC (1970-01-05 was the first Monday after the epoch)
Config.WEEK_SECONDS = 7 * 86400
Config.WEEK_OFFSET = 4 * 86400
function Config.weekIndex(t) return math.floor(((t or os.time()) - Config.WEEK_OFFSET) / Config.WEEK_SECONDS) end
function Config.weekEnds(t) return (Config.weekIndex(t) + 1) * Config.WEEK_SECONDS + Config.WEEK_OFFSET end -- (os.time() of the next reset)
function Config.featherChance(level)
	return Config.FEATHER_CHANCE_BASE + (level - 1) * Config.FEATHER_CHANCE_STEP
end

-- each egg type takes its own time to process: Config.Levels[level].processSeconds (4 .. 24 s).
Config.PROCESS_SPEED = 1           -- multiplier on every processing time (an upgrade can lower this later)
function Config.processTime(level)
	local info = Config.Levels[level]
	return (info and info.processSeconds or 4) * Config.PROCESS_SPEED
end
-- x2 EGGS boost (shop button next to DEPOSIT): doubles the coins of processed eggs. Not sold yet.
Config.DEPOSIT_X2 = { available = true, multiplier = 2, gamePassId = 0 } -- game pass (0 = not created yet: Studio test toggle)
-- EGG MULTIPLIER (central island, above the duck fountain): a new value every EGG_MULT_SECONDS, random from
-- EGG_MULT_MIN to EGG_MULT_MAX in steps of 0.1. Eggs deposited at the shop keep the value of that moment.
Config.EGG_MULT_SECONDS = 30
Config.EGG_MULT_MIN = 0.5
Config.EGG_MULT_MAX = 1.5
-- FRIEND BOOSTS (12-11): every Roblox friend in the same server adds +FRIEND_STEP (x1.1, x1.2 ... x1.5 with 5 friends).
-- 1 friend: Production Speed; 2 friends: + Deposit (egg value); 3 or more: + Coins (collected coins).
Config.FRIEND_STEP = 0.1
Config.FRIEND_MAX = 5
Config.FRIEND_NEED = { production = 1, deposit = 2, coins = 3 }
function Config.friendMult(friends, kind)
	local n = math.clamp(math.floor(tonumber(friends) or 0), 0, Config.FRIEND_MAX)
	if n < (Config.FRIEND_NEED[kind] or math.huge) then return 1 end
	return math.floor((1 + Config.FRIEND_STEP * n) * 100 + 0.5) / 100
end
Config.EGG_MULT_GOOD_CHANCE = 0.7 -- (12-11) chance of x1.0 .. x1.5; otherwise x0.5 .. x0.9. Never the same value twice in a row.
Config.PROCESSOR_CAPACITY = math.huge -- no limit: every carried egg can be deposited
-- Incubator -------------------------------------------------------------
Config.INCUBATE_SECONDS = 5        -- time for an egg to hatch in the incubator
Config.MAX_EGGS_IN_CHUTES = 90     -- physical eggs travelling per lake; above this, eggs are only counted (no model)
Config.OFFLINE_MAX_SECONDS = 2 * 60 * 60

Config.OFFLINE_RATE = 0.25 -- (level 0 of Offline Earnings; ECON 12-03: was 0.5)
Config.AUTOSAVE_SECONDS = 120

-- Lake slots ------------------------------------------------------------
-- Every player lake has MAX_SLOTS lily-pad slots: 6 columns of 6 ducks, each column next to a
-- vertical egg chute; all chutes join one horizontal chute that feeds the collector box.
-- Slots unlock and fill in their "UnlockOrder": the front row (next to the collector) first, each row
-- from left to right as seen from the front of the lake. Bought and fused ducks take the first free one.
Config.MAX_SLOTS = 72 -- (12-12 g) 36 lily pads in the lake + 36 on the SKY POND (SlotIndex 37 .. 72)
Config.START_SLOTS = 36 -- every spot is open from the start (no lake expansions); a lily pad only shows under a duck
Config.LAKE_EXPANSIONS = {} -- (removed: the whole lake is open)

-- Duck levels (evolution order) -------------------------------------------
-- THE place to balance the game. To add a new duck: add a row here (in evolution order),
-- an outfit function in Shared.DuckOutfits (key = outfit) and an egg style in Shared.EggModels
-- (key = egg). Nothing else needs to change. The last row can never be fused.
--   name        duck name                  outfit   DuckOutfits key (nil = plain duck)
--   egg         EggModels key              eggName  name of the egg it lays
--   primary/secondary/head  body colours (most ducks keep the classic yellow)
--   (12-12 e) eggValue, eggInterval, processSeconds and basePrice are NOT written here any more: they are computed
--   for every tier by the loop right after this table (egg 1 x 3^(t-1), price 3 x 3^(t-1), one egg every 8 s).
local YELLOW, YELLOW_DARK = Color3.fromRGB(255, 205, 40), Color3.fromRGB(240, 170, 20)
-- 43 ducks (catalogue v2, 2026-11-30), in tier order. Every tier's egg is worth 3x the previous one and every duck costs
-- 3x the previous one, so merging 3 ducks keeps the income in 1 lake spot.
-- eggName = the PRODUCT the duck makes (an egg, a football, a roast chicken ...); its model is Shared.EggModels[egg].
Config.Levels = {
	{ name = "Original Duck", outfit = nil, egg = "Original", eggName = "Egg" }, -- 1
	{ name = "Rubber Duck", outfit = "Rubber", egg = "Rubber", eggName = "Soap Bar", primary = Color3.fromRGB(255, 215, 30), secondary = Color3.fromRGB(255, 185, 20) }, -- 2
	{ name = "Mud Duck", outfit = "Mud", egg = "Mud", eggName = "Mud Pie", primary = Color3.fromRGB(190, 150, 95), secondary = Color3.fromRGB(160, 120, 75) }, -- 3
	{ name = "Bee Duck", outfit = "Bee", egg = "Bee", eggName = "Honey Pot" }, -- 4
	{ name = "Mushroom Duck", outfit = "Mushroom", egg = "Mushroom", eggName = "Mushroom", primary = Color3.fromRGB(250, 245, 232), secondary = Color3.fromRGB(225, 215, 200) }, -- 5
	{ name = "Dummy Duck", outfit = "Dummy", egg = "Dummy", eggName = "Hay Bale", primary = Color3.fromRGB(210, 175, 120), secondary = Color3.fromRGB(185, 150, 100) }, -- 6
	{ name = "Goose", outfit = "Goose", egg = "Goose", eggName = "Bread Loaf", primary = Color3.fromRGB(245, 245, 245), secondary = Color3.fromRGB(215, 215, 222) }, -- 7
	{ name = "Chubby Duck", outfit = "Chubby", egg = "Chubby", eggName = "Burger" }, -- 8
	{ name = "Snowman Duck", outfit = "Snowman", egg = "Snowman", eggName = "Snowball", primary = Color3.fromRGB(250, 252, 255), secondary = Color3.fromRGB(220, 232, 245) }, -- 9
	{ name = "Ninja Duck", outfit = "Ninja", egg = "Ninja", eggName = "Rice Ball" }, -- 10
	{ name = "Miner Duck", outfit = "Miner", egg = "Miner", eggName = "Gold Ore" }, -- 11
	{ name = "Wizard Duck", outfit = "Wizard", egg = "Wizard", eggName = "Potion" }, -- 12
	{ name = "Football Duck", outfit = "Football", egg = "Football", eggName = "Football" }, -- 13
	{ name = "Cactus Duck", outfit = "Cactus", egg = "Cactus", eggName = "Cactus Pot", primary = Color3.fromRGB(95, 175, 75), secondary = Color3.fromRGB(65, 140, 55) }, -- 14
	{ name = "Pirate Duck", outfit = "Pirate", egg = "Pirate", eggName = "Treasure Chest" }, -- 15
	{ name = "Skeleton Duck", outfit = "Skeleton", egg = "Skeleton", eggName = "Skull", primary = Color3.fromRGB(236, 232, 218), secondary = Color3.fromRGB(205, 200, 185) }, -- 16
	{ name = "Astronaut Duck", outfit = "Astronaut", egg = "Astronaut", eggName = "Moon Rock" }, -- 17
	{ name = "Chef Duck", outfit = "Chef", egg = "Chef", eggName = "Roast Chicken" }, -- 18
	{ name = "Robot Duck", outfit = "Robot", egg = "Robot", eggName = "Battery", primary = Color3.fromRGB(175, 180, 190), secondary = Color3.fromRGB(120, 125, 135) }, -- 19
	{ name = "Cowboy Duck", outfit = "Cowboy", egg = "Cowboy", eggName = "Cowboy Boot" }, -- 20
	{ name = "King Duck", outfit = "King", egg = "King", eggName = "Crown", secondary = Color3.fromRGB(255, 200, 40) }, -- 21
	{ name = "Farmer Duck", outfit = "Farmer", egg = "Farmer", eggName = "Pumpkin" }, -- 22
	{ name = "Firefighter Duck", outfit = "Firefighter", egg = "Firefighter", eggName = "Fire Hydrant" }, -- 23
	{ name = "Police Duck", outfit = "Police", egg = "Police", eggName = "Donut" }, -- 24
	{ name = "Doctor Duck", outfit = "Doctor", egg = "Doctor", eggName = "Medkit" }, -- 25
	{ name = "Painter Duck", outfit = "Painter", egg = "Painter", eggName = "Paint Bucket" }, -- 26
	{ name = "Detective Duck", outfit = "Detective", egg = "Detective", eggName = "Briefcase" }, -- 27
	{ name = "Clown Duck", outfit = "Clown", egg = "Clown", eggName = "Cream Pie" }, -- 28
	{ name = "Mailbox Duck", outfit = "Mailbox", egg = "Mailbox", eggName = "Parcel", primary = Color3.fromRGB(45, 100, 210), secondary = Color3.fromRGB(30, 75, 170) }, -- 29
	{ name = "Rockstar Duck", outfit = "Rockstar", egg = "Rockstar", eggName = "Speaker" }, -- 30
	{ name = "Scuba Duck", outfit = "Scuba", egg = "Scuba", eggName = "Pearl Clam" }, -- 31
	{ name = "Octopus Duck", outfit = "Octopus", egg = "Octopus", eggName = "Ink Bottle", primary = Color3.fromRGB(220, 95, 165), secondary = Color3.fromRGB(180, 65, 135) }, -- 32
	{ name = "Viking Duck", outfit = "Viking", egg = "Viking", eggName = "Viking Helmet" }, -- 33
	{ name = "Samurai Duck", outfit = "Samurai", egg = "Samurai", eggName = "Sushi" }, -- 34
	{ name = "Knight Duck", outfit = "Knight", egg = "Knight", eggName = "Castle Tower" }, -- 35
	{ name = "Superhero Duck", outfit = "Superhero", egg = "Superhero", eggName = "Power Crystal" }, -- 36
	{ name = "Vampire Duck", outfit = "Vampire", egg = "Vampire", eggName = "Coffin", primary = Color3.fromRGB(225, 225, 235), secondary = Color3.fromRGB(185, 185, 200) }, -- 37
	{ name = "Alien Duck", outfit = "Alien", egg = "Alien", eggName = "UFO", primary = Color3.fromRGB(120, 225, 90), secondary = Color3.fromRGB(75, 170, 55) }, -- 38
	{ name = "Frost Duck", outfit = "Frost", egg = "Frost", eggName = "Ice Crystal", primary = Color3.fromRGB(175, 225, 255), secondary = Color3.fromRGB(120, 190, 240) }, -- 39
	{ name = "Lava Duck", outfit = "Lava", egg = "Lava", eggName = "Magma Rock", primary = Color3.fromRGB(70, 55, 55), secondary = Color3.fromRGB(45, 35, 35) }, -- 40
	{ name = "Angel Duck", outfit = "Angel", egg = "Angel", eggName = "Cloud", primary = Color3.fromRGB(250, 250, 250), secondary = Color3.fromRGB(225, 228, 240) }, -- 41
	{ name = "Dragon Duck", outfit = "Dragon", egg = "Dragon", eggName = "Dragon Egg", primary = Color3.fromRGB(200, 50, 40), secondary = Color3.fromRGB(145, 30, 25) }, -- 42
	{ name = "Galaxy Duck", outfit = "Galaxy", egg = "Galaxy", eggName = "Planet", primary = Color3.fromRGB(70, 35, 140), secondary = Color3.fromRGB(40, 22, 90) }, -- 43
}
-- REWORK 12-12 (central duck): EVERY duck lays one egg every DUCK_EGG_INTERVAL seconds (8 s). Egg value and price grow x3 per
-- tier (3 ducks merge into 1 of the next tier, so merging never loses income): egg = 1 x 3^(t-1), price = 3 x 3^(t-1).
Config.DUCK_EGG_INTERVAL = 8
Config.EGG_VALUE_BASE, Config.EGG_VALUE_STEP = 1, 3 -- (12-12 b: was 8)
Config.DUCK_PRICE_BASE, Config.DUCK_PRICE_STEP = 3, 3 -- (12-12 b: was 25)
for i, info in ipairs(Config.Levels) do
	info.level = i
	info.primary = info.primary or YELLOW
	info.secondary = info.secondary or YELLOW_DARK
	info.eggInterval = Config.DUCK_EGG_INTERVAL
	info.eggValue = Config.EGG_VALUE_BASE * Config.EGG_VALUE_STEP ^ (i - 1)
	info.basePrice = Config.DUCK_PRICE_BASE * Config.DUCK_PRICE_STEP ^ (i - 1)
	info.processSeconds = 4
end
Config.MAX_LEVEL = #Config.Levels

-- SAVE CATALOGUE: saves store ducks / eggs by tier number. CATALOG_VERSION 2 = these 43 ducks. Saves from the
-- first catalogue (31 ducks, no "catalog" field) are moved to the new tier numbers by duck name on load
-- (GameServer migrateCatalog), so nobody loses a duck when tiers are inserted.
Config.CATALOG_VERSION = 2
Config.LEGACY_CATALOG = {
	[1] = { "Original Duck", "Ninja Duck", "Miner Duck", "Wizard Duck", "Football Duck", "Pirate Duck", "Astronaut Duck", "Chef Duck",
		"Robot Duck", "Cowboy Duck", "King Duck", "Farmer Duck", "Firefighter Duck", "Police Duck", "Doctor Duck", "Painter Duck",
		"Detective Duck", "Clown Duck", "Rockstar Duck", "Scuba Duck", "Viking Duck", "Samurai Duck", "Knight Duck", "Superhero Duck",
		"Vampire Duck", "Alien Duck", "Frost Duck", "Lava Duck", "Angel Duck", "Dragon Duck", "Galaxy Duck" },
}
function Config.levelByName(name)
	for i, info in ipairs(Config.Levels) do if info.name == name then return i end end
	return nil
end

-- Duck purchases ------------------------------------------------------------
-- Every duck type has its own price. It grows after every duck of that type BOUGHT (ducks made by
-- fusion don't count):  price = ceil(basePrice * PRICE_GROWTH ^ purchasedCount)
-- BUY 5 / 10 / 25 cost the SUM of the individual (increasing) prices.
Config.PRICE_GROWTH = 1.02 -- (REWORK 12-12: was 1.10; the counters start again at every TRANSFORM and every Rebirth)
Config.BUY_AMOUNTS = { 1, 5, 10, 25 }
-- (12-12 g) k = how many tiers the big duck is above the shop: the price grows PRICE_GROWTH per duck of the BIG DUCK's
-- tier bought (3^k shop ducks), so +2% per duck at the start of a Rebirth, +2% per 3 ducks after one TRANSFORM ...
-- (with the lake growing, a Rebirth needs thousands of ducks: a plain +2% per duck would make them unpayable)
function Config.priceRatio(k)
	return Config.PRICE_GROWTH ^ (1 / 3 ^ math.max(0, math.floor(tonumber(k) or 0)))
end
function Config.duckPrice(level, count, k, rebirths) -- (12-13: rebirths = x Config.duckPriceMult; nil = x1)
	local info = Config.Levels[level]
	if not info or not info.basePrice then return nil end
	count = math.max(0, math.floor(tonumber(count) or 0))
	-- (12-12 b) ROUNDED (not up): with a 3-coin duck, rounding up made the 2nd duck cost 4 (+33%) instead of +2%
	return math.max(1, math.floor(info.basePrice * Config.duckPriceMult(rebirths) * Config.priceRatio(k) ^ count + 0.5))
end
function Config.buyCost(level, count, n, k, rebirths) -- total price of the next n ducks of this type
	count = math.max(0, math.floor(tonumber(count) or 0))
	n = math.max(0, math.floor(tonumber(n) or 0))
	if n <= 200 then
		local total = 0
		for i = 0, n - 1 do total += Config.duckPrice(level, count + i, k, rebirths) end
		return total
	end
	-- (big Bulk Buy amounts) the same sum in one formula: base x r^count x (r^n - 1) / (r - 1)
	local base, r = Config.Levels[level].basePrice * Config.duckPriceMult(rebirths), Config.priceRatio(k)
	local total = r > 1 and base * r ^ count * (r ^ n - 1) / (r - 1) or base * n
	return math.max(1, math.floor(total + 0.5))
end
function Config.buyAmounts(bulkLevel) -- (12-12 g) the BUY buttons' amounts with the Bulk Buy upgrade
	local m = Config.upgradeValue("BulkBuy", bulkLevel)
	local out = {}
	for i, a in ipairs(Config.BUY_AMOUNTS) do out[i] = a * m end
	return out
end

-- (the old purchase-tier transformer was replaced by the central duck's TRANSFORM: Config.transformInfo above)

-- level number of an outfit key ("Ninja" -> 2); nil for unknown keys
function Config.levelOfOutfit(key)
	for i, info in ipairs(Config.Levels) do
		if info.outfit == key then return i end
	end
	return nil
end

-- true if 3 ducks of this level may be fused (the last level cannot)
function Config.canFuseLevel(level)
	return type(level) == "number" and level == math.floor(level) and level >= 1 and level < Config.MAX_LEVEL
end

function Config.scaleFor(level)
	-- (2026-12-10) every tier has almost the same size in the lake: 1.72 at tier 1, growing very slowly to 1.86 at the
	-- last tier (the outfits and legs already make the high tiers look bigger)
	local n = math.max(2, #Config.Levels)
	return 1.72 + (math.clamp(level, 1, n) - 1) * (0.14 / (n - 1))
end

Config.EGG_SCALE = 2.1 -- size of the eggs laid in the lake (the chutes were widened for this size + rare eggs)
-- RARE (GOLDEN) EGGS: each egg a duck lays has rareChance(tier) to be golden: 10% for every duck.
-- A golden egg is RARE_EGG_SCALE x bigger, all gold, with a sparkle,
-- and gets a random multiplier RARE_EGG_MULT_MIN .. RARE_EGG_MULT_MAX (steps of 0.1): it is worth
-- eggValue x that multiplier (it still counts as ONE egg; the extra value is kept per egg type).
Config.RARE_EGG_CHANCE = nil -- (a number here forces one chance for every duck, e.g. 0 in the tests)
Config.RARE_EGG_BASE_CHANCE = 0.10
Config.RARE_EGG_SCALE = 1.45
Config.RARE_EGG_MULT_MIN = 1.1
Config.RARE_EGG_MULT_MAX = 2.0
function Config.rareChance(level)
	return Config.RARE_EGG_CHANCE or Config.RARE_EGG_BASE_CHANCE
end
function Config.rollRareMult(r) -- r in [0, 1) (math.random() when nil) -> 1.1, 1.2 ... 2.0
	r = r or math.random()
	local steps = math.floor((Config.RARE_EGG_MULT_MAX - Config.RARE_EGG_MULT_MIN) * 10 + 0.5)
	local k = math.clamp(math.floor(r * (steps + 1)), 0, steps)
	return math.floor((Config.RARE_EGG_MULT_MIN + k / 10) * 10 + 0.5) / 10
end

-- CASH MACHINE STORAGE: the coins waiting in the cash machine (ready to COLLECT) are limited to the Cash
-- Storage upgrade value (x the coin multipliers). When it is full the processor waits until the player
-- collects. The machine's glass box fills with coins as the cash comes in (5 fill states).

-- main shell colour of a level's egg (used for the egg pile and simple decorative eggs)
local EGG_SHELL = {
	Original = Color3.fromRGB(255, 248, 225), Ninja = Color3.fromRGB(35, 35, 42), Miner = Color3.fromRGB(125, 85, 50),
	Wizard = Color3.fromRGB(120, 60, 200), Football = Color3.fromRGB(248, 248, 248), Pirate = Color3.fromRGB(150, 35, 35),
	Astronaut = Color3.fromRGB(235, 238, 245), Chef = Color3.fromRGB(255, 255, 255), Robot = Color3.fromRGB(165, 172, 185),
	Cowboy = Color3.fromRGB(205, 150, 90), King = Color3.fromRGB(255, 200, 40),
	Farmer = Color3.fromRGB(225, 195, 110), Firefighter = Color3.fromRGB(210, 40, 35), Police = Color3.fromRGB(35, 50, 100),
	Doctor = Color3.fromRGB(250, 250, 250), Painter = Color3.fromRGB(245, 245, 240), Detective = Color3.fromRGB(190, 160, 110),
	Clown = Color3.fromRGB(140, 80, 210), Rockstar = Color3.fromRGB(35, 35, 42), Scuba = Color3.fromRGB(30, 45, 80),
	Viking = Color3.fromRGB(150, 155, 165), Samurai = Color3.fromRGB(175, 30, 35), Knight = Color3.fromRGB(190, 195, 205),
	Superhero = Color3.fromRGB(35, 85, 205), Vampire = Color3.fromRGB(25, 22, 30), Alien = Color3.fromRGB(110, 220, 80),
	Frost = Color3.fromRGB(175, 225, 255), Lava = Color3.fromRGB(60, 45, 45), Angel = Color3.fromRGB(255, 255, 255),
	Dragon = Color3.fromRGB(195, 45, 35), Galaxy = Color3.fromRGB(65, 30, 130),
	Rubber = Color3.fromRGB(255, 170, 205), Mud = Color3.fromRGB(110, 75, 45), Bee = Color3.fromRGB(215, 140, 55),
	Mushroom = Color3.fromRGB(220, 40, 45), Dummy = Color3.fromRGB(225, 190, 90), Goose = Color3.fromRGB(210, 150, 80),
	Chubby = Color3.fromRGB(200, 140, 70), Snowman = Color3.fromRGB(245, 250, 255), Cactus = Color3.fromRGB(95, 170, 70),
	Skeleton = Color3.fromRGB(236, 232, 218), Mailbox = Color3.fromRGB(205, 165, 110), Octopus = Color3.fromRGB(35, 40, 90),
}
function Config.eggColor(level)
	local info = Config.Levels[math.clamp(level, 1, Config.MAX_LEVEL)]
	return EGG_SHELL[info.egg] or Color3.new(1, 1, 1)
end

-- NAME TAG COLOURS (the name floating above every lake duck): 2 or 3 colours per duck, matching its look,
-- drawn as a gradient. Config.nameColors(level) -> ColorSequence
local NAME_COLORS = {
	{ {255,238,90}, {255,165,35} }, { {255,240,80}, {255,130,190} }, { {215,165,105}, {135,90,50} }, { {255,225,40}, {255,145,0} },
	{ {255,85,85}, {255,240,230} }, { {240,205,145}, {195,140,80} }, { {255,255,255}, {255,170,60} }, { {255,205,120}, {255,115,60} },
	{ {225,248,255}, {125,195,255} }, { {150,150,175}, {230,45,70} }, { {255,215,60}, {165,110,60} }, { {175,110,255}, {90,195,255} },
	{ {255,255,255}, {110,215,85} }, { {150,235,95}, {55,165,65} }, { {255,85,70}, {255,210,80} }, { {245,240,225}, {165,165,180} },
	{ {205,232,255}, {115,120,255} }, { {255,255,255}, {255,120,80} }, { {205,215,230}, {80,215,255} }, { {230,165,90}, {255,225,145} },
	{ {255,232,90}, {205,70,255} }, { {255,175,50}, {115,210,80} }, { {255,75,40}, {255,215,40} }, { {95,145,255}, {255,85,85} },
	{ {255,255,255}, {80,220,200} }, { {255,90,165}, {255,230,80}, {90,200,255} }, { {215,185,135}, {150,115,80} }, { {255,80,80}, {255,230,80}, {90,180,255} },
	{ {85,145,255}, {255,85,85} }, { {255,65,200}, {150,65,255} }, { {65,205,255}, {255,205,65} }, { {255,125,205}, {155,85,225} },
	{ {205,215,230}, {255,180,60} }, { {255,75,85}, {255,232,232} }, { {225,230,245}, {125,155,255} }, { {70,135,255}, {255,65,65}, {255,220,60} },
	{ {255,85,105}, {175,65,255} }, { {145,255,105}, {60,230,205} }, { {215,248,255}, {95,180,255} }, { {255,222,60}, {255,95,20}, {225,35,35} },
	{ {255,255,255}, {255,228,140} }, { {255,95,40}, {255,205,45}, {205,35,35} }, { {255,125,232}, {145,95,255}, {95,222,255} },
}
function Config.nameColors(level)
	local list = NAME_COLORS[math.clamp(math.floor(level or 1), 1, #NAME_COLORS)]
	local keys = {}
	for i, c in ipairs(list) do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#list - 1), Color3.fromRGB(c[1], c[2], c[3])))
	end
	return ColorSequence.new(keys)
end

-- 1500 -> "1.5K"
-- LEADERBOARD SCORES: an OrderedDataStore only takes whole numbers up to ~9.2e18, but networth goes far past that
-- (1e28+ in the late game). Big stats are saved as log10(1 + v) x 1e13 (an exact integer below 2^53, order kept,
-- relative error ~2e-12) and read back with decodeScore.
Config.SCORE_LOG_SCALE = 1e13
function Config.encodeScore(v)
	v = tonumber(v) or 0
	if v ~= v or v <= 0 then return 0 end
	if v == math.huge then v = 1.7e308 end
	return math.floor(math.log10(1 + v) * Config.SCORE_LOG_SCALE + 0.5)
end
function Config.decodeScore(x)
	x = tonumber(x) or 0
	if x <= 0 then return 0 end
	return 10 ^ (x / Config.SCORE_LOG_SCALE) - 1
end
-- Works for ANY number: suffixes up to 1e63 (Vg), then scientific "1.23e66"; NaN / inf never crash or show "nan".
function Config.format(n)
	n = tonumber(n) or 0
	if n ~= n then return "0" end
	if n == math.huge then return "MAX" elseif n == -math.huge then return "-MAX" end
	n = math.floor(n)
	if math.abs(n) >= 1e66 then
		local e = math.floor(math.log10(math.abs(n)))
		local m = n / 10 ^ e
		if math.abs(m) >= 9.995 then m /= 10; e += 1 end
		return string.format("%.2fe%d", m, e)
	end
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "De", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg" }
	local i, v = 1, n
	while math.abs(v) >= 1000 and i < #suffixes do
		v /= 1000
		i += 1
	end
	if i == 1 then return string.format("%d", n) end
	if math.abs(v) >= 999.95 and i < #suffixes then v /= 1000; i += 1 end -- (999.96K -> 1M, not "1000K")
	return (string.format("%.1f", v):gsub("%.0$", "")) .. suffixes[i]
end

-- Paints a DuckTemplate clone with the colours of a level (call BEFORE ScaleTo)
function Config.paintDuck(model, level)
	local info = Config.Levels[level]
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "Primary" then p.Color = info.primary
			elseif role == "Secondary" then p.Color = info.secondary
			elseif role == "Head" then p.Color = info.head or info.primary
			end
		end
	end
end
-- (the clothes of each level are added by Shared.DuckOutfits.dress)

-- EGG PROCESSOR SPEED and CASH STORAGE: ONLY their upgrade level changes them (nothing else: no eggs, no
-- multipliers). Bought with COINS (SPEED UP button on the tower / Upgrades menu).
--   speed   (coins per second moved from the tower to the cash machine): PROC_SPEED_BASE x PROC_SPEED_STEP ^ level
--   storage (most coins the cash machine holds):                         STORAGE_BASE x STORAGE_STEP ^ level
--   price of level L: PROC_COST_BASE x PROC_COST_STEP ^ (L - 1) / STORAGE_COST_BASE x STORAGE_COST_STEP ^ (L - 1)
-- ECON 12-03: duck income grows ~x2.9 per tier (1e18/s at the top) but the processor stopped at 1.1e5/s (60 levels of
-- x1.2): from ~tier 12 every better duck was wasted and only reward / offline coins (which skipped the processor) grew.
-- Now 110 levels of x1.5 (2 .. ~4e19/s) so the processor follows the ducks the whole game.
Config.PROC_UPGRADE_LEVELS = 150 -- (REWORK 12-12: was 110; egg values now grow x3 per tier up to ~1e21)
Config.PROC_SPEED_BASE, Config.PROC_SPEED_STEP = 0.25, 1.5 -- (12-12 b: was 2)
-- SPEED UP price: cheap at the start, then every level costs relatively more (x1.62 per level, and that step
-- itself grows by PROC_COST_CURVE per level): L1 30, L10 ~2.4K, L30 ~5e7, L60 ~3e14, L110 ~4e24 (3 significant digits)
Config.PROC_COST_BASE, Config.PROC_COST_STEP, Config.PROC_COST_CURVE = 3.75, 1.62, 1.0002 -- (12-12 b: base was 30) -- (curve was 1.0004)
-- Cash Storage: 1200 at level 0 (10 min of the level-0 speed), x1.52 per level (max ~1.2e23 = 2 h away with the
-- best lake); price 15 x 1.75^(L-1). It is also the most a player earns while away (the cash machine fills up), so
-- more storage = longer offline earnings.
Config.STORAGE_BASE, Config.STORAGE_STEP = 150, 1.52 -- (12-12 b: was 1200)
Config.STORAGE_COST_BASE, Config.STORAGE_COST_STEP = 1.875, 1.75 -- (12-12 b: was 15)
do
	local sp, st = Config.UPGRADES.ProcessorSpeed, Config.UPGRADES.CashStorage
	for l = 0, Config.PROC_UPGRADE_LEVELS do
		sp.values[l + 1] = math.floor(Config.PROC_SPEED_BASE * Config.PROC_SPEED_STEP ^ l * 100 + 0.5) / 100
		st.values[l + 1] = math.floor(Config.STORAGE_BASE * Config.STORAGE_STEP ^ l + 0.5)
		if l >= 1 then
			sp.costs[l] = nice3(Config.PROC_COST_BASE * Config.PROC_COST_STEP ^ (l - 1) * Config.PROC_COST_CURVE ^ ((l - 1) ^ 2))
			st.costs[l] = nice3(Config.STORAGE_COST_BASE * Config.STORAGE_COST_STEP ^ (l - 1))
		end
	end
end

-- one place for every Robux id: the old settings read Config.SHOP_IDS
Config.X2_CASH.gamePassId = Config.SHOP_IDS.X2Coins
Config.DEPOSIT_X2.gamePassId = Config.SHOP_IDS.X2Eggs
Config.ROBUX.AutoCollectPass = Config.SHOP_IDS.AutoCollect
Config.ROBUX.FinishProcessorProduct = Config.SHOP_IDS.FinishProcessor
Config.ROBUX.FinishIncubatorProduct = Config.SHOP_IDS.FinishIncubator

return Config
