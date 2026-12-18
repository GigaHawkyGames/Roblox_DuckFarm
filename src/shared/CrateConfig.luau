-- Duck Evolution - CRATE CONFIG (mystery crates, one per duck tier)
-- Data only: names, models and drop chances. Prices, opening, granting rewards and the incubator are
-- NOT here yet (they come later). Models: ReplicatedStorage.Assets.Crates.<model>.
--
-- Drops (12-12 b): a crate of tier T gives the duck of tier T or one of the 3 BELOW it, never a higher duck (crates
-- never give a duck above the big central duck; a crate above it hatches as the crate of the big duck's tier).
-- Base weights by position: own duck 50, one below 35, two below 12, three below 3 (= 100).
-- At the start of the duck list the missing entries are dropped and the remaining weights are
-- normalised: chance = weight / sum(available weights). Rubber: Rubber 58.82%, Original 41.18%.
-- Original: Original 100%. New ducks added to DuckConfig.Levels extend this automatically once their
-- crate is added to CRATES (in duck order).

local DuckConfig = require(script.Parent:WaitForChild("DuckConfig"))

local C = {}

C.DROP_WEIGHTS = { 50, 35, 12, 3 } -- own duck, -1, -2, -3 (12-12 b: was +1, +2, +3)

-- (12-12 e) CRATES COME ONLY FROM THE BIG CENTRAL DUCK (always the crate of its tier): every big egg has a
-- CENTRAL_EGG_CHANCE to be a crate instead (x the Crate Drops upgrade) = about one crate every 3-4 min, and if no
-- crate came for SPAWN_SECONDS one drops anyway (pity), also from the big duck.
-- (The old small-duck rules - EGG_CHANCE, layChance, tierChances, pickTier - were removed: git history has them.)
C.CENTRAL_EGG_CHANCE = 0.04
C.SPAWN_SECONDS = 300 -- 5 min without a crate -> one drops for sure
C.DROP_EGGS_MAX = 500 -- (still read by GameServer for the saved crateTarget; the egg-count drops themselves are gone)
C.MAX_IN_WORLD = 5    -- crates per lake (chutes + box); a new one only drops while there are fewer

-- INCUBATOR TIMES (the one place to change them; REWORK 12-12: faster, was 5 min + 5 min per tier, max 1 hour):
-- the closer the crate is to the duck tier the BUY buttons sell, the faster it hatches: INCUBATE_BASE at that tier or
-- below, + INCUBATE_STEP per tier above, at most INCUBATE_MAX (then / the Incubator Speed upgrade).
C.INCUBATE_BASE = 60
C.INCUBATE_STEP = 60
C.INCUBATE_MAX = 600
function C.incubateSeconds(crateTier, buyTier)
	local gap = math.max(0, crateTier - (buyTier or 1))
	return math.min(C.INCUBATE_MAX, C.INCUBATE_BASE + gap * C.INCUBATE_STEP)
end

-- in duck tier order: tier = position in this list = DuckConfig.Levels index
C.CRATES = {
	{ id = "Starter", name = "STARTER CRATE", duck = "Original Duck" },
	{ id = "BubbleBath", name = "BUBBLE BATH CRATE", duck = "Rubber Duck" },
	{ id = "MudPit", name = "MUD PIT CRATE", duck = "Mud Duck" },
	{ id = "Beehive", name = "BEEHIVE CRATE", duck = "Bee Duck" },
	{ id = "Toadstool", name = "TOADSTOOL CRATE", duck = "Mushroom Duck" },
	{ id = "Training", name = "TRAINING CRATE", duck = "Dummy Duck" },
	{ id = "Pond", name = "POND CRATE", duck = "Goose" },
	{ id = "Snack", name = "SNACK CRATE", duck = "Chubby Duck" },
	{ id = "SnowDay", name = "SNOW DAY CRATE", duck = "Snowman Duck" },
	{ id = "Shadow", name = "SHADOW CRATE", duck = "Ninja Duck" },
	{ id = "DeepMine", name = "DEEP MINE CRATE", duck = "Miner Duck" },
	{ id = "Arcane", name = "ARCANE CRATE", duck = "Wizard Duck" },
	{ id = "Champion", name = "CHAMPION CRATE", duck = "Football Duck" },
	{ id = "Desert", name = "DESERT CRATE", duck = "Cactus Duck" },
	{ id = "Treasure", name = "TREASURE CRATE", duck = "Pirate Duck" },
	{ id = "Boneyard", name = "BONEYARD CRATE", duck = "Skeleton Duck" },
	{ id = "Orbit", name = "ORBIT CRATE", duck = "Astronaut Duck" },
	{ id = "GoldenKitchen", name = "GOLDEN KITCHEN CRATE", duck = "Chef Duck" },
	{ id = "Mecha", name = "MECHA CRATE", duck = "Robot Duck" },
	{ id = "Frontier", name = "FRONTIER CRATE", duck = "Cowboy Duck" },
	{ id = "Royal", name = "ROYAL CRATE", duck = "King Duck" },
	{ id = "Harvest", name = "HARVEST CRATE", duck = "Farmer Duck" },
	{ id = "Rescue", name = "RESCUE CRATE", duck = "Firefighter Duck" },
	{ id = "Patrol", name = "PATROL CRATE", duck = "Police Duck" },
	{ id = "Medic", name = "MEDIC CRATE", duck = "Doctor Duck" },
	{ id = "Palette", name = "PALETTE CRATE", duck = "Painter Duck" },
	{ id = "Mystery", name = "MYSTERY CRATE", duck = "Detective Duck" },
	{ id = "Carnival", name = "CARNIVAL CRATE", duck = "Clown Duck" },
	{ id = "Postal", name = "POSTAL CRATE", duck = "Mailbox Duck" },
	{ id = "RockstarTour", name = "ROCKSTAR TOUR CRATE", duck = "Rockstar Duck" },
	{ id = "DeepSea", name = "DEEP SEA CRATE", duck = "Scuba Duck" },
	{ id = "Kraken", name = "KRAKEN CRATE", duck = "Octopus Duck" },
	{ id = "Viking", name = "VIKING CRATE", duck = "Viking Duck" },
	{ id = "Sakura", name = "SAKURA CRATE", duck = "Samurai Duck" },
	{ id = "KnightsKeep", name = "KNIGHT'S KEEP CRATE", duck = "Knight Duck" },
	{ id = "Heroic", name = "HEROIC CRATE", duck = "Superhero Duck" },
	{ id = "CrimsonNight", name = "CRIMSON NIGHT CRATE", duck = "Vampire Duck" },
	{ id = "UFO", name = "UFO CRATE", duck = "Alien Duck" },
	{ id = "Frostbound", name = "FROSTBOUND CRATE", duck = "Frost Duck" },
	{ id = "MoltenCore", name = "MOLTEN CORE CRATE", duck = "Lava Duck" },
	{ id = "Celestial", name = "CELESTIAL CRATE", duck = "Angel Duck" },
	{ id = "DragonsHoard", name = "DRAGON'S HOARD CRATE", duck = "Dragon Duck" },
	{ id = "Cosmic", name = "COSMIC CRATE", duck = "Galaxy Duck" },
}

-- percentages with 2 decimals that add up to exactly 100.00 (largest remainder)
local function displayPercents(chances)
	local cents, rest, total = {}, {}, 0
	for i, c in ipairs(chances) do
		local x = c * 10000 -- hundredths of a percent
		cents[i] = math.floor(x + 1e-9)
		rest[i] = { i = i, r = x - cents[i] }
		total += cents[i]
	end
	table.sort(rest, function(a, b) return a.r > b.r end)
	for k = 1, 10000 - total do cents[rest[k].i] += 1 end
	local out = {}
	for i, v in ipairs(cents) do out[i] = string.format("%.2f%%", v / 100) end
	return out, cents
end

-- rewards for a crate tier: { {tier, duck, weight, chance (0..1, full precision), display "50.00%"}, ... }
-- minTier (12-12 d): never a duck below this tier (the duck the shop sells in this Rebirth); if every reward is below
-- it (an old crate from before a Rebirth), the crate gives that tier for sure.
function C.rewards(tier, minTier)
	minTier = math.max(1, math.floor(tonumber(minTier) or 1))
	local list, sum = {}, 0
	for k, w in ipairs(C.DROP_WEIGHTS) do
		local t = tier - (k - 1)
		if DuckConfig.Levels[t] and t >= minTier then
			table.insert(list, { tier = t, duck = DuckConfig.Levels[t].name, weight = w })
			sum += w
		end
	end
	if #list == 0 then
		local t = math.min(minTier, #DuckConfig.Levels)
		list = { { tier = t, duck = DuckConfig.Levels[t].name, weight = 1 } }
		sum = 1
	end
	local chances = {}
	for i, r in ipairs(list) do r.chance = r.weight / sum; chances[i] = r.chance end
	local shown = displayPercents(chances)
	for i, r in ipairs(list) do r.display = shown[i] end
	return list
end

-- (12-12 f) WHAT A CRATE GIVES NOW: every duck from the WORST one (the tier the shop sells in this Rebirth) up to the
-- BEST one (the big central duck's tier), all of them. The worse the duck, the more likely, but the chances stay
-- close: each tier is RANGE_DECAY (0.85) times as likely as the one below it. Examples: 2 ducks 54 / 46 %,
-- 4 ducks 31 / 27 / 23 / 19 %, 6 ducks 25 / 21 / 18 / 15 / 13 / 11 %. Returned worst first:
-- { {tier, duck, weight, chance, display "31.32%"}, ... } (the displayed percents add up to exactly 100.00%).
C.RANGE_DECAY = 0.85
function C.rangeRewards(minTier, maxTier)
	local n = #DuckConfig.Levels
	minTier = math.clamp(math.floor(tonumber(minTier) or 1), 1, n)
	maxTier = math.clamp(math.floor(tonumber(maxTier) or minTier), minTier, n)
	local list, sum = {}, 0
	for t = minTier, maxTier do
		local w = C.RANGE_DECAY ^ (t - minTier)
		table.insert(list, { tier = t, duck = DuckConfig.Levels[t].name, weight = w })
		sum += w
	end
	local chances = {}
	for i, r in ipairs(list) do r.chance = r.weight / sum; chances[i] = r.chance end
	local shown = displayPercents(chances)
	for i, r in ipairs(list) do r.display = shown[i] end
	return list
end

-- fill in the derived fields (tier, model, rewards) and check the duck order
for tier, crate in ipairs(C.CRATES) do
	crate.tier = tier
	crate.model = crate.id .. "Crate"
	local lv = DuckConfig.Levels[tier]
	assert(lv and lv.name == crate.duck, "CrateConfig: crate " .. tier .. " (" .. crate.name .. ") must be for " .. tostring(lv and lv.name))
	crate.rewards = C.rewards(tier)
end

function C.byTier(tier) return C.CRATES[tier] end
function C.byId(id)
	for _, c in ipairs(C.CRATES) do if c.id == id then return c end end
	return nil
end

return C
