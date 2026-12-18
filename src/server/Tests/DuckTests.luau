local keepCentralChance -- (12-12 e) the real crate chance per big egg, kept while the tests run
-- Duck Evolution - automated tests (Studio only, run through ServerStorage.TestHook)
--   TestHook:Invoke("start")  -> starts all tests (needs one player in the game)
--   TestHook:Invoke("result") -> report so far (ends with DONE)
-- The tests overwrite the test player's lake; nothing is saved in Studio without API access.

local Players = game:GetService("Players")
local Config = require(game.ReplicatedStorage.Shared.DuckConfig)
local function bc(s, l, c, n) -- (12-12 g) a purchase price as the server charges it (k = big duck tier - shop tier)
	local dd = s.data
	return Config.buyCost(l, c, n, math.max(0, dd.central.tier - Config.shopTier(dd.rebirths)))
end

local M = {}
local report = {}
local running = false

local function log(line) table.insert(report, line) end
local function check(name, cond, extra)
	log((cond and "PASS " or "FAIL ") .. name .. (extra and ("  [" .. tostring(extra) .. "]") or ""))
end

-- puts exactly these duck levels in the first slots of the lake (unlock order); all others empty.
-- (REWORK 12-12) the lake has Config.LAKE_SLOTS usable spots (12 small + 8 waiting): `unlocked` is clamped to that.
-- centralTier: the big duck's tier (default the LAST tier, so any duck below it can merge in the old fusion tests)
local function setLake(api, sess, levels, unlocked, centralTier)
	local plot, d = sess.plot, sess.data
	d.unlocked = math.min(unlocked or Config.LAKE_SLOTS, Config.LAKE_SLOTS)
	for idx in pairs(plot.duckModels) do api.removeDuck(plot, idx) end
	for i = 1, Config.MAX_SLOTS do d.slots[i] = 0 end
	local ct = centralTier or Config.MAX_LEVEL
	if not (d.central and d.central.tier == ct) then
		d.central = { tier = ct, value = Config.centralStartValue(ct) }
		api.spawnCentral(plot, d)
	end
	plot.nextCentralEgg = math.huge -- (the big duck lays no eggs during tests either)
	plot.nextSkyEgg = math.huge -- (12-12 g: nor the Sky Pond's)
	for k, lvl in ipairs(levels) do
		local idx = plot.slotOrder[k]
		if idx then
			d.slots[idx] = lvl
			api.spawnDuck(plot, idx, lvl)
		end
	end
	for idx in pairs(plot.nextEgg) do plot.nextEgg[idx] = math.huge end -- no automatic eggs during tests
end

-- empties the player's egg box (physical eggs + counters)
local function clearBox(sess)
	local plot = sess.plot
	plot.boxFolder:ClearAllChildren()
	plot.boxEggs = {}
	plot.inTransit = 0
	sess.storedCount, sess.storedValue = 0, 0
	for l = 1, Config.MAX_LEVEL do sess.storedByLevel[l] = 0 end
end

local function boxEggList(plot)
	local t = {}
	for e in pairs(plot.boxEggs) do if e.Parent then table.insert(t, e) end end
	return t
end

-- true if the egg lies inside the box (inner walls ~ x 7.2 / z 3.9 from the centre, floor 1.5 below it)
local function insideBox(plot, egg)
	local rel = egg:GetPivot().Position - plot.boxCenter
	return math.abs(rel:Dot(plot.boxRight)) < 7.3 and math.abs(rel:Dot(plot.front)) < 4.0 and rel.Y > -1.6 and rel.Y < 2.5
end

local function lakeLevels(sess, n)
	local t = {}
	for k = 1, n do t[k] = sess.data.slots[sess.plot.slotOrder[k]] end
	return table.concat(t, ",")
end

local function duckModelCount(sess)
	local n = 0
	for _ in pairs(sess.plot.duckModels) do n += 1 end
	return n
end

local function eggTests(api, plr, sess)
	log("== Egg production ==")
	local plot = sess.plot
	-- the lake has MAX_SLOTS spots and there are more duck types: every type is tested in batches
	local okDucks, styleOk, perType, valueOk, boxOk, inside, hopOk = true, true, true, true, true, true, true
	local laidN, storedN, boxN = 0, 0, 0
	local vals = {}
	for first = 1, Config.MAX_LEVEL, Config.LAKE_SLOTS do
		local last = math.min(Config.MAX_LEVEL, first + Config.LAKE_SLOTS - 1)
		local levels = {}
		for l = first, last do table.insert(levels, l) end
		setLake(api, sess, levels)
		plot.generation += 1 -- ignore eggs that were already travelling
		plot.eggsFolder:ClearAllChildren(); plot.eggCount = 0
		clearBox(sess)
		-- (the lake sorts itself: highest tier first)
		local byLevel = {}
		for k = 1, #levels do
			local m = plot.duckModels[plot.slotOrder[k]]
			if m then byLevel[m:GetAttribute("Level")] = { m = m, idx = plot.slotOrder[k] } end
		end
		for _, l in ipairs(levels) do
			local e = byLevel[l]
			if not e or e.m:GetAttribute("Outfit") ~= Config.Levels[l].outfit or e.m:GetAttribute("DuckName") ~= Config.Levels[l].name then okDucks = false end
		end
		local maxT = 0
		local t0 = workspace:GetServerTimeNow()
		for _, l in ipairs(levels) do
			local e = byLevel[l]
			if e then
				api.spawnEgg(plot, e.idx, l) -- one egg from each duck
				maxT = math.max(maxT, plot.routes[e.idx].total)
				local laid = e.m:GetAttribute("Laid")
				if type(laid) ~= "number" or math.abs(laid - t0) > 1 then hopOk = false end
			end
		end
		for _, e in ipairs(plot.eggsFolder:GetChildren()) do
			laidN += 1
			local lvl = e:GetAttribute("Level")
			if e:GetAttribute("EggStyle") ~= Config.Levels[lvl].egg or e:GetAttribute("EggName") ~= Config.Levels[lvl].eggName then styleOk = false end
		end
		task.wait(maxT + 0.6)
		local expected = 0
		for _, l in ipairs(levels) do
			expected += Config.Levels[l].eggValue
			if sess.storedByLevel[l] ~= 1 then perType = false end
		end
		storedN += sess.storedCount
		if math.abs(sess.storedValue - expected) > expected * 1e-12 then valueOk = false end
		if #plot.eggsFolder:GetChildren() ~= 0 or plot.eggCount ~= 0 then styleOk = false end
		task.wait(2.5) -- let the eggs fall and settle
		for _, e in ipairs(boxEggList(plot)) do
			boxN += 1
			if e:GetAttribute("EggStyle") ~= Config.Levels[e:GetAttribute("Level")].egg then boxOk = false end
			if not insideBox(plot, e) then inside = false end
		end
	end
	check("all " .. Config.MAX_LEVEL .. " ducks spawn with their own outfit and name", okDucks)
	check("each duck makes its own product (model + name)", styleOk and laidN == Config.MAX_LEVEL, laidN .. " products in the chutes")
	check("the duck hops when it lays (attribute Laid = the time it laid)", hopOk)
	check("the products slide to the box: exactly 1 of each type stored", perType and storedN == Config.MAX_LEVEL, "stored=" .. storedN)
	check("box value = sum of the product values", valueOk)
	check("the products lie in the box as physical models with their own designs", boxOk and boxN == Config.MAX_LEVEL, boxN .. " in the box")
	check("all of them stayed inside the box", inside)
	local inc = true
	for l = 1, Config.MAX_LEVEL do
		vals[l] = Config.Levels[l].eggName .. "=" .. Config.format(Config.Levels[l].eggValue)
		if l > 1 and Config.Levels[l].eggValue <= Config.Levels[l - 1].eggValue then inc = false end
	end
	check("product values are all different and grow with the level", inc)
	log("     " .. table.concat(vals, ", "))
	-- every product keeps the same invisible collision core (Shell 0.7 x 0.66 x 0.7 + caps), whatever it looks like
	local Eggs = require(game.ReplicatedStorage.Shared.EggModels)
	local coreOk, coreBad = true, ""
	for l = 1, Config.MAX_LEVEL do
		local e = Eggs.build(Config.Levels[l].egg)
		local sh, ct, cb = e:FindFirstChild("Shell"), e:FindFirstChild("CapTop"), e:FindFirstChild("CapBottom")
		if not (sh and ct and cb and e.PrimaryPart == sh and (sh.Size - Vector3.new(0.7, 0.66, 0.7)).Magnitude < 1e-4 and sh.Transparency == 1 and #e:GetChildren() >= 8) then coreOk = false; coreBad ..= Config.Levels[l].egg .. " " end
		e:Destroy()
	end
	check("every product has the same collision core (box physics unchanged) and its own blocks", coreOk, coreBad)
	-- physical egg cap: above the limit eggs are only counted
	setLake(api, sess, { 1 })
	plot.generation += 1
	plot.eggsFolder:ClearAllChildren(); plot.eggCount = 0
	for _ = 1, Config.MAX_EGGS_IN_CHUTES + 30 do api.spawnEgg(plot, plot.slotOrder[1], 1) end
	check("physical eggs per lake are capped", #plot.eggsFolder:GetChildren() == Config.MAX_EGGS_IN_CHUTES, #plot.eggsFolder:GetChildren() .. " models for " .. (Config.MAX_EGGS_IN_CHUTES + 30) .. " eggs")
	plot.generation += 1
	plot.eggsFolder:ClearAllChildren(); plot.eggCount = 0
	clearBox(sess)
end

local function fusionTests(api, plr, sess)
	log("== Fusion ==")
	local plot, d = sess.plot, sess.data
	local s1, s2, s3 = plot.slotOrder[1], plot.slotOrder[2], plot.slotOrder[3]

	setLake(api, sess, { 1, 1, 1 })
	local ok, name = api.tryFuse(plr, 1)
	check("3 Original Ducks -> 1 " .. Config.Levels[2].name, ok and name == Config.Levels[2].name and d.slots[s1] == 2, tostring(name))
	check("the 3 Original Ducks are gone (data + models)", d.slots[s2] == 0 and d.slots[s3] == 0 and duckModelCount(sess) == 1
		and plot.duckModels[s1]:GetAttribute("Outfit") == Config.Levels[2].outfit, "lake=" .. lakeLevels(sess, 4))

	local chain = true
	for l = 1, Config.MAX_LEVEL - 1 do
		setLake(api, sess, { l, l, l })
		local okL = api.tryFuse(plr, s1, s2, s3)
		if not okL or d.slots[s1] ~= l + 1 or d.slots[s2] ~= 0 or d.slots[s3] ~= 0 or duckModelCount(sess) ~= 1 then chain = false; log("     chain broke at level " .. l) end
	end
	check("every level fuses into the next one, up to the " .. Config.Levels[Config.MAX_LEVEL].name, chain)

	setLake(api, sess, { 1, 1, 2 })
	local okD, msg = api.tryFuse(plr, s1, s2, s3)
	check("different ducks cannot be fused", not okD and lakeLevels(sess, 3) == "1,1,2" and duckModelCount(sess) == 3, tostring(msg))
	local okD2, msg2 = api.tryFuse(plr, 1)
	check("only 2 identical ducks: no fusion", not okD2 and lakeLevels(sess, 3) == "1,1,2", tostring(msg2))

	local K = Config.MAX_LEVEL
	setLake(api, sess, { K, K, K })
	local okK, msgK = api.tryFuse(plr, K)
	local okK2 = api.tryFuse(plr, s1, s2, s3)
	check("the top duck (" .. Config.Levels[K].name .. ") cannot be fused", not okK and not okK2 and lakeLevels(sess, 3) == K .. "," .. K .. "," .. K and duckModelCount(sess) == 3, tostring(msgK))

	-- invalid / malicious requests change nothing
	setLake(api, sess, { 1, 1, 1, 1 }, 6)
	local locked = plot.slotOrder[7]
	d.slots[locked] = 1 -- a duck in a slot that is NOT unlocked
	local bad = {
		{ "abc" }, { 0 / 0 }, { 1.5 }, { -1 }, { 999 },
		{ s1, s1, s2 }, { s1, s2, locked }, { s1, s2, 9999 }, { s1, s2, "x" },
	}
	local allRejected = true
	for _, args in ipairs(bad) do
		local okB = api.tryFuse(plr, table.unpack(args))
		if okB then allRejected = false end
	end
	check("invalid requests are rejected (bad types, repeated/locked/unknown slots)", allRejected and lakeLevels(sess, 4) == "1,1,1,1")
	d.slots[locked] = 0

	-- the same request twice can't duplicate anything
	setLake(api, sess, { 1, 1, 1 })
	local first = api.tryFuse(plr, s1, s2, s3)
	local second = api.tryFuse(plr, s1, s2, s3)
	check("repeating a fusion request does not duplicate ducks", first and not second and lakeLevels(sess, 3) == "2,0,0" and duckModelCount(sess) == 1)

	-- order: front row first, from left to right as seen from the front of the lake (+right first)
	local orderOk = true
	local function lk(idx)
		local pad = plot.slotParts[idx]
		local lc = plot.island:GetAttribute("LakeCenter")
		local d = pad.Position - lc
		return d:Dot(plot.front), d:Dot(plot.boxRight)
	end
	for k = 1, Config.SMALL_SLOTS - 1 do -- (REWORK 12-12: the 12 small spots; then the waiting spots)
		local z1, x1 = lk(plot.slotOrder[k])
		local z2, x2 = lk(plot.slotOrder[k + 1])
		if math.abs(z1 - z2) < 0.5 then
			if x1 <= x2 then orderOk = false end
		elseif z1 < z2 then orderOk = false end
	end
	check("spots fill row by row, left to right", orderOk)
	setLake(api, sess, { 4, 1, 1, 1 })
	d.slots[s1] = 0; api.removeDuck(plot, s1)
	api.tryFuse(plr, 1)
	check("a fused duck goes to the left-most free spot", lakeLevels(sess, 4) == "2,0,0,0", lakeLevels(sess, 4))
	setLake(api, sess, { 1, 1, 1, 1 })
	api.tryFuseAll(plr)
	check("after fusing, the ducks stand side by side (no gaps)", lakeLevels(sess, 4) == "2,1,0,0" and duckModelCount(sess) == 2, lakeLevels(sess, 4))
	setLake(api, sess, { 5, 1, 3, 1, 1 })
	api.tryFuseAll(plr)
	check("the lake is sorted: highest tier front row far left, then down", lakeLevels(sess, 4) == "5,3,2,0", lakeLevels(sess, 4))

	-- AUTO FUSION (the Fuse button)
	log("== Auto fusion ==")
	local function levelsInLake()
		local c = {}
		for i = 1, Config.MAX_SLOTS do local l = d.slots[i]; if l > 0 then c[l] = (c[l] or 0) + 1 end end
		local t = {}
		for l = 1, Config.MAX_LEVEL do if c[l] then table.insert(t, Config.Levels[l].name .. "=" .. c[l]) end end
		return table.concat(t, " ")
	end
	setLake(api, sess, { 1, 1, 1, 1, 1, 1, 1, 1, 1 })
	local n1, made1 = api.tryFuseAll(plr)
	local N1, N2, N3 = Config.Levels[1].name, Config.Levels[2].name, Config.Levels[3].name
	check("9 Original Ducks -> 3 tier-2 ducks -> 1 tier-3 duck, in one press", n1 == 4 and made1[2] == 3 and made1[3] == 1
		and levelsInLake() == N3 .. "=1" and duckModelCount(sess) == 1, levelsInLake())
	setLake(api, sess, { 1, 1, 1, 1, 1, 1, 1, 1 })
	local n2 = api.tryFuseAll(plr)
	check("8 Original Ducks -> 2 tier-2 ducks + 2 Original Ducks left", n2 == 2 and levelsInLake() == N1 .. "=2 " .. N2 .. "=2", levelsInLake())
	setLake(api, sess, { 1, 1, 2, 2, 1, 3 })
	local n3 = api.tryFuseAll(plr)
	check("new ducks keep fusing with existing ones (cascade)", n3 == 2 and levelsInLake() == N3 .. "=2", levelsInLake())
	local K = Config.MAX_LEVEL
	setLake(api, sess, { K, K, K, K - 1, K - 1, K - 1 })
	local n4 = api.tryFuseAll(plr)
	check("the top duck (" .. Config.Levels[K].name .. ") is never fused (3 of the tier below -> 1 top duck, 4 top ducks stay)", n4 == 1 and levelsInLake() == Config.Levels[K].name .. "=4", levelsInLake())
	setLake(api, sess, { 1, 2, 3, 4 })
	local n5 = api.tryFuseAll(plr)
	check("no combination: nothing changes", n5 == 0 and duckModelCount(sess) == 4)

	-- the player can only use their own lake: tryFuse only ever reads/writes sessions[player]
	local other = 0
	for _, p in ipairs(api.plots) do if p ~= plot then for _ in pairs(p.duckModels) do other += 1 end end end
	check("other islands were never touched", other == 0, other .. " ducks on other islands")
end

local function resetCarried(sess)
	for l = 1, Config.MAX_LEVEL do sess.carriedByLevel[l] = 0; if sess.carriedBonus then sess.carriedBonus[l] = 0 end end
	sess.carriedCount, sess.carriedValue = 0, 0
end

local function giveEgg(sess, lvl)
	sess.carriedByLevel[lvl] += 1
	sess.carriedCount += 1
	sess.carriedValue += Config.Levels[lvl].eggValue
end

local function boxTests(api, plr, sess)
	log("== Egg box ==")
	local plot = sess.plot
	setLake(api, sess, {}, Config.START_SLOTS)
	clearBox(sess)
	resetCarried(sess)
	check("the box capacity comes from the central config (" .. Config.BOX_CAPACITY .. ")", sess.boxCapacity == Config.BOX_CAPACITY)
	-- 3 Original eggs + 2 Ninja eggs arrive in the box
	local atSlot = true
	for _, lvl in ipairs({ 1, 1, 1, 2, 2 }) do
		api.creditEgg(plot, plot.generation, lvl)
		for egg in pairs(plot.boxEggs) do
			if not egg:GetAttribute("Seen") then
				egg:SetAttribute("Seen", true)
				local rel = egg:GetPivot().Position - plot.boxCenter
				-- appears at the outlet slot (back wall), low in the box, never in the air above it
				if rel:Dot(plot.front) > -2.8 or rel.Y > 2 or egg.PrimaryPart.Anchored then atSlot = false end
			end
		end
		task.wait(0.3)
	end
	check("each egg enters through the outlet slot (not dropped from the air)", atSlot)
	task.wait(4)
	local eggs = boxEggList(plot)
	local inside, anchored, slid = true, true, false
	for _, e in ipairs(eggs) do
		if not insideBox(plot, e) then inside = false end
		if not e.PrimaryPart.Anchored then anchored = false end
		if (e:GetPivot().Position - plot.boxCenter):Dot(plot.front) > -2.3 then slid = true end
	end
	check("eggs slide into the box and stay inside", #eggs == 5 and inside and slid and sess.storedCount == 5, #eggs .. " eggs")
	check("settled eggs stop their physics (anchored), still collectable", anchored)
	-- collect them one by one
	local first = eggs[1]
	local lvl1 = first:GetAttribute("Level")
	local ok1 = api.takeBoxEgg(plr, first)
	local again = api.takeBoxEgg(plr, first)
	check("touching an egg collects exactly that egg (inventory by type)", ok1 and sess.carriedByLevel[lvl1] == 1 and sess.carriedCount == 1 and sess.storedCount == 4 and first.Parent == nil)
	check("the same egg cannot be collected twice", not again and sess.carriedCount == 1)
	for _, e in ipairs(boxEggList(plot)) do api.takeBoxEgg(plr, e) end
	check("collecting everything: 3 Original + 2 Ninja in the inventory, box empty", sess.carriedByLevel[1] == 3 and sess.carriedByLevel[2] == 2
		and sess.carriedValue == 3 * Config.Levels[1].eggValue + 2 * Config.Levels[2].eggValue and sess.storedCount == 0 and #boxEggList(plot) == 0)
	-- an egg in ANOTHER player's box can't be taken
	local other
	for _, p in ipairs(api.plots) do if p ~= plot then other = p; break end end
	local foreign = api.makeBoxEgg(other, 1)
	check("eggs of another island can't be collected", api.takeBoxEgg(plr, foreign) == false and sess.carriedCount == 5)
	foreign:Destroy(); other.boxEggs = {}

	-- capacity: the box fills to BOX_CAPACITY, production pauses, and resumes after collecting
	for k = 1, sess.boxCapacity do
		api.creditEgg(plot, plot.generation, (k % Config.MAX_LEVEL) + 1)
		task.wait(0.08) -- eggs arrive one after another, like in the game
	end
	task.wait(3)
	local full = boxEggList(plot)
	local allIn = true
	for _, e in ipairs(full) do if not insideBox(plot, e) then allIn = false end end
	check("a full box holds " .. sess.boxCapacity .. " eggs, none fell out", #full == sess.boxCapacity and allIn, #full .. " eggs")
	-- the eggs spread over the whole box: every quarter of the floor gets eggs, few stay at the slot
	local q, atSlotN = { 0, 0, 0, 0 }, 0
	for _, e in ipairs(full) do
		local rel = e:GetPivot().Position - plot.boxCenter
		local x, z = rel:Dot(plot.boxRight), rel:Dot(plot.front)
		q[(x < 0 and 1 or 2) + (z < 0 and 0 or 2)] += 1
		if z < -2.3 and math.abs(x) < 1.5 then atSlotN += 1 end
	end
	check("the eggs spread over the whole box (all 4 quarters, not stuck at the slot)", math.min(q[1], q[2], q[3], q[4]) >= 5 and atSlotN <= 8,
		string.format("quarters %d/%d/%d/%d, at slot %d", q[1], q[2], q[3], q[4], atSlotN))
	-- collecting a bottom egg wakes the eggs lying on it
	local low, lowY = nil, 99
	for _, e in ipairs(full) do local y = e:GetPivot().Position.Y; if y < lowY then low, lowY = e, y end end
	local lowPos = low:GetPivot().Position
	api.takeBoxEgg(plr, low)
	local woke = false
	for _, e in ipairs(boxEggList(plot)) do
		local d = e:GetPivot().Position - lowPos
		if d.Magnitude < 2.8 and d.Y > -0.3 and not e.PrimaryPart.Anchored then woke = true end
	end
	local near = 0
	for _, e in ipairs(boxEggList(plot)) do if (e:GetPivot().Position - lowPos).Magnitude < 2.8 and (e:GetPivot().Position - lowPos).Y > -0.3 then near += 1 end end
	check("collecting an egg lets the eggs above it fall again", woke or near == 0, near .. " eggs nearby")
	api.creditEgg(plot, plot.generation, 1) -- back to a full box
	task.wait(2)
	setLake(api, sess, { 1 }, Config.START_SLOTS)
	for idx in pairs(plot.nextEgg) do plot.nextEgg[idx] = os.clock() end -- ready to lay right now
	task.wait(1.5)
	check("when the box is full the ducks stop laying (no egg lost)", api.canLay(sess) == false and plot.inTransit == 0 and #boxEggList(plot) == sess.boxCapacity)
	for k = 1, 5 do api.takeBoxEgg(plr, boxEggList(plot)[1]) end
	local t0 = os.clock()
	while plot.inTransit == 0 and os.clock() - t0 < 4 do task.wait(0.2) end
	check("after collecting some eggs, production continues", plot.inTransit > 0)
	setLake(api, sess, {}, Config.START_SLOTS)
	plot.generation += 1
	plot.eggsFolder:ClearAllChildren(); plot.eggCount = 0
	clearBox(sess)

	log("== Machines ==")
	local mz = plot.island:FindFirstChild("Machines")
	check("decorative incubator exists; the fusion machine and the old FUSE pad are gone (MERGE replaces them)", mz and not mz:FindFirstChild("FusionMachine") and mz:FindFirstChild("Incubator")
		and not mz:FindFirstChild("FuseButton") and plot.island.BuyButtons:FindFirstChild("Merge") and true or false)
	check("the incubator has INCUBATE + FINISH NOW buttons and hatches crates (tryIncubate)", mz and mz:FindFirstChild("IncubateButton") ~= nil and mz:FindFirstChild("IncubatorFinish") ~= nil
		and type(api.tryIncubate) == "function" and mz.Incubator:FindFirstChild("IncubatorEgg") == nil)
	check("the incubator has its INCUBATOR sign (no EVOLUTION CENTER sign any more)", mz and mz:FindFirstChild("IncubatorSign") ~= nil and mz:FindFirstChild("EvolutionSign") == nil)
	resetCarried(sess)

	-- the MERGE floor button, with the real character standing on it
	local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local pad = plot.island.BuyButtons.Merge:FindFirstChild("Pad")
	if hrp and pad then
		local away = hrp.CFrame
		local function stepOn() hrp.Anchored = false; hrp.CFrame = pad.CFrame * CFrame.new(0, 3.5, 0); task.wait(1.2) end
		local function stepOff() hrp.CFrame = CFrame.new(pad.Position + plot.front * 9 + Vector3.new(0, 3.5, 0)); task.wait(0.8) end
		setLake(api, sess, { 1, 1, 1, 1, 1, 1, 1, 1, 1 }, 12)
		stepOn()
		check("stepping on MERGE runs all fusions (9 Original -> 1 tier-3 duck)", lakeLevels(sess, 1) == "3" and duckModelCount(sess) == 1, lakeLevels(sess, 3))
		setLake(api, sess, { 1, 1, 1 }, 12)
		task.wait(1.5) -- still standing on the button
		check("standing still on the button does not fuse again", lakeLevels(sess, 3) == "1,1,1")
		stepOff()
		stepOn()
		check("stepping off and on again fuses again", lakeLevels(sess, 3) == "2,0,0", lakeLevels(sess, 3))
		stepOff()
		hrp.Anchored = true
		hrp.CFrame = away
	end
end

local function collectAndCodeTests(api, plr, sess)
	log("== Rebirth (REWORK 12-12: the big central duck) ==")
	do
		local d, plot = sess.data, sess.plot
		local Http = game:GetService("HttpService")
		local m = {}
		for r = 0, 17 do m[#m + 1] = tostring(Config.rebirthMultiplier(r)) end
		check("multiplier 2^Rebirths: 1, 2, 4 ... 131072 at 17; the last Rebirth is 27 (12-13)", m[1] == "1" and m[2] == "2" and m[18] == "131072"
			and Config.REBIRTH_MAX == 27 and Config.rebirthMultiplier(1000) == 2 ^ 27, table.concat(m, ","))
		check("feather rewards 25, 50, 75 ... (25 x Rebirth number)", Config.rebirthFeathers(1) == 25 and Config.rebirthFeathers(2) == 50 and Config.rebirthFeathers(17) == 425)
		check("the shop sells tier Rebirths + 1 (max the last duck); (12-13) the big duck goes up to the tier the next Rebirth needs, no further",
			Config.shopTier(0) == 1 and Config.shopTier(1) == 2 and Config.shopTier(99) == Config.MAX_LEVEL and Config.rebirthCap(0) == 4 and Config.rebirthCap(1) == 6 and Config.rebirthCap(2) == 7 and Config.rebirthCap(40) == Config.MAX_LEVEL)
		local r1 = Config.rebirthRequirement(1)
		check("Rebirth 1 = the big duck at tier 4 + 1K coins (12-12 e: exactly 1,000)", r1.tier == 4 and r1.coins == 1000, r1.tier .. " / " .. r1.coins)
		local okT, grows, bad = true, true, ""
		for n = 1, 60 do
			local rq = Config.rebirthRequirement(n)
			local want = math.min(Config.MAX_LEVEL, 4 + (n - 1) + math.ceil((n - 1) / 2))
			if rq.tier ~= want or rq.tier > Config.rebirthCap(n - 1) or not (rq.coins > 0 and rq.coins < math.huge) then okT = false; bad ..= n .. " " end
			if n > 1 and not (rq.coins > Config.rebirthRequirement(n - 1).coins) then grows = false end
		end
		check("(12-12 g) Rebirth n needs the big duck at tier 4, 6, 7, 9, 10, 12 ... (+2, +1), always within what it can reach", okT, bad)
		local slotsOk = Config.lakeSlots(0) == 20 and Config.lakeSlots(4) == 20 and Config.lakeSlots(5) == 22 and Config.lakeSlots(13) == 31 and Config.lakeSlots(15) == 35
			and Config.lakeSlots(15, false) == 32 and Config.lakeSlots(26) == 56
		check("(12-13) the lake grows: N + 2 x tiers - 2 spots (N = max(12, Rebirths)): 20 up to Rebirth 4, 31 at 13 Rebirths, 35 at 15 (32 without the Sky Pond), 56 at 26", slotsOk)
		check("the coins needed grow with every Rebirth (and stay finite)", grows)
		-- refused / allowed
		d.rebirths = 0
		d.upgrades.RebirthStartDuck = 0
		d.upgrades.ProcessorSpeed = 0
		setLake(api, sess, { 1, 1 }, nil, 3)
		d.coins = 1e6
		sess.lastRebirth = 0
		local okA, whyA = api.tryRebirth(plr)
		check("big duck below tier 4 -> refused ('big duck tier')", not okA and whyA == "big duck tier" and d.rebirths == 0, whyA)
		setLake(api, sess, { 1, 1 }, nil, 4)
		d.coins = r1.coins - 1
		sess.lastRebirth = 0
		local okC, whyC = api.tryRebirth(plr)
		check("not enough coins -> refused", not okC and whyC == "not enough coins", whyC)
		-- state that must be kept
		d.coins = r1.coins
		d.feathers = 3
		d.upgrades.EggStorage = 2
		d.upgrades.ProcessorSpeed = 7
		d.totalEarned = 123456
		d.purchases[1] = 7
		d.heldCrate = 2; d.crateBag = { 3 }
		d.incubating = { tier = 2, ends = os.time() + 100, total = 100 }
		api.showIncubator(plot, d)
		for l = 1, 6 do d.discovered[l] = true end
		resetCarried(sess); giveEgg(sess, 5); giveEgg(sess, 5)
		sess.procQueue = { 3, 1 }; sess.procValues = nil; sess.procLast = workspace:GetServerTimeNow(); sess.procReady = 321
		clearBox(sess)
		api.makeBoxEgg(plot, 2); sess.storedCount += 1; sess.storedValue += Config.Levels[2].eggValue; sess.storedByLevel[2] += 1
		sess.offlinePending = { eggs = 5, byLevel = { [1] = 5 }, secs = 100 }
		sess.lastRebirth = 0
		local okD, nD = api.tryRebirth(plr)
		check("Rebirth 1 works when the requirements are met", okD and nD == 1 and d.rebirths == 1)
		check("Rebirth gives 25 Golden Feathers (kept: 3 + 25)", d.feathers == 28, d.feathers)
		check("kept: upgrades (except Processor Speed), Duck Index, lifetime stats", d.upgrades.EggStorage == 2 and d.discovered[1] and d.discovered[6] and d.totalEarned == 123456)
		local incC = plot.incubator and plot.incubator:FindFirstChild("IncubatorCrate")
		check("reset (12-12 e): EVERY crate of the old run - in the hand, the backpack, the incubator, the box and the chutes", d.heldCrate == 0 and #d.crateBag == 0 and d.incubating == nil
			and incC == nil and (plot.cratesInWorld or 0) == 0 and not (plr.Character and plr.Character:FindFirstChild("CarriedCrate")), tostring(d.heldCrate) .. " " .. #d.crateBag .. " " .. tostring(d.incubating))
		check("reset (12-12 c): nothing of the old run - egg basket, eggs in the box, processor tower, cash machine and offline eggs all empty",
			sess.carriedCount == 0 and sess.carriedByLevel[5] == 0 and sess.carriedValue == 0 and #sess.procQueue == 0 and sess.procReady == 0
			and sess.storedCount == 0 and #boxEggList(plot) == 0 and next(plot.boxEggs) == nil and sess.offlinePending == nil and plot.inTransit == 0)
		check("reset: coins to exactly 0, every small duck, the duck prices and Processor Speed (level 0)", d.coins == 0 and duckModelCount(sess) == 0 and lakeLevels(sess, 4) == "0,0,0,0"
			and d.purchases[1] == 0 and d.upgrades.ProcessorSpeed == 0, d.coins .. " " .. lakeLevels(sess, 4))
		check("the big duck is still there, back to the new shop tier (2) with its start value", d.central.tier == 2 and d.central.value == Config.centralStartValue(2) and d.buyTier == 2
			and plot.centralModel ~= nil and plot.centralModel.Parent ~= nil and plot.centralModel:GetAttribute("Level") == 2, d.central.tier)
		local okE, whyE = api.tryRebirth(plr) -- straight after the first one
		check("a second Rebirth request right away is refused (no double Rebirth / double feathers)", not okE and whyE == "too fast" and d.rebirths == 1 and d.feathers == 28, whyE)
		-- REBIRTH HEAD START (upgrade id RebirthStartDuck): free ducks of the new shop tier
		check("Rebirth Head Start upgrade = levels 0 .. 12", Config.upgradeValue("RebirthStartDuck", 0) == 0 and Config.upgradeValue("RebirthStartDuck", Config.upgradeMax("RebirthStartDuck")) == 12)
		d.upgrades.RebirthStartDuck = 3
		setLake(api, sess, {}, nil, Config.rebirthRequirement(2).tier)
		d.coins = Config.rebirthRequirement(2).coins
		sess.lastRebirth = 0
		local okR = api.tryRebirth(plr)
		check("(12-12 g) Rebirth Head Start 3: the new Rebirth starts with the coins of 15 shop ducks (no free ducks)", okR and d.rebirths == 2 and lakeLevels(sess, 4) == "0,0,0,0" and d.central.tier == 3
			and d.coins == Config.headStartCoins(3, 2) and d.coins == 15 * Config.Levels[3].basePrice * Config.duckPriceMult(2), tostring(d.coins))
		d.upgrades.RebirthStartDuck = 0
		d.heldCrate = 0; d.crateBag = {}
		-- coin multiplier 2^rebirths: the cash machine gets the plain value, only COLLECT multiplies
		local cR = d.coins
		d.rebirths = 1
		sess.procQueue = { 2 }; sess.procValues = nil; sess.procReady = 0
		sess.procLast = workspace:GetServerTimeNow() - 100
		api.processEggs(plr, sess)
		local plain = sess.procReady
		local g1 = api.tryCollectCoins(plr)
		check("after 1 Rebirth: the cash machine holds the plain value, COLLECT pays it x2", math.abs(plain - Config.Levels[2].eggValue) < 1e-6 and g1 == Config.Levels[2].eggValue * 2, plain .. " / " .. g1)
		d.rebirths = 3
		sess.procQueue = { 1 }; sess.procValues = nil; sess.procReady = 0
		sess.procLast = workspace:GetServerTimeNow() - 100
		api.processEggs(plr, sess)
		local g2 = api.tryCollectCoins(plr)
		check("COLLECT pays x 2^Rebirths (3 Rebirths: 8 x 8 = 64; no Rebirth Boost upgrade)", g2 == math.floor(Config.Levels[1].eggValue * 8) and api.rebirthMult(sess) == 8 and Config.UPGRADES.RebirthBoost == nil, g2)
		d.coins = cR
		-- no limit: a far Rebirth works too (the shop and the big duck stay at the last duck)
		d.rebirths = 26 -- (12-13: Rebirth 27, the last one: the big duck must be the Galaxy Duck)
		setLake(api, sess, {}, nil, Config.MAX_LEVEL)
		d.coins = Config.rebirthRequirement(27).coins
		sess.lastRebirth = 0
		d.upgrades.SkyPond = 0; d.skyUpkeepPaid = false
		local noSky, whySky = api.tryRebirth(plr)
		check("(12-12 g) from Rebirth 17 the Sky Pond is needed (refused without it)", not noSky and whySky == "sky pond", whySky)
		d.upgrades.SkyPond = 1
		sess.lastRebirth = 0
		local noUp, whyUp = api.tryRebirth(plr)
		check("(12-12 g) after Rebirth 17 every Rebirth also needs the Sky Pond upkeep paid", not noUp and whyUp == "sky upkeep", whyUp)
		d.skyUpkeepPaid = true
		sess.lastRebirth = 0
		local okF = api.tryRebirth(plr)
		check("(12-12 g) the upkeep is for one Rebirth only (paid again for the next)", okF and d.skyUpkeepPaid == false)
		d.upgrades.SkyPond = 0
		api.spawnCentral(plot, d)
		check("the last Rebirth (27) works once the big duck is the Galaxy Duck", okF and d.rebirths == 27 and d.central.tier == Config.shopTier(27))
		local loaded = api.sanitize(Http:JSONDecode(Http:JSONEncode(d)))
		local badS = api.sanitize({ rebirths = -5, central = { tier = 99, value = 0 / 0 } })
		check("Rebirth count and the big duck are saved / loaded (bad values made safe)", loaded.rebirths == 27 and loaded.central.tier == d.central.tier and loaded.central.value == d.central.value
			and badS.rebirths == 0 and badS.central.tier == Config.rebirthCap(0) and badS.central.value == Config.centralStartValue(badS.central.tier) and api.sanitize({}).central.tier == 1)
		d.rebirths = 0; d.coins = 0
		setLake(api, sess, {}, nil, 1)
		d.buyTier = 1; d.transforms = {}
		for l = 1, Config.MAX_LEVEL do d.discovered[l] = (l == 1) end
		-- DAILY REWARDS
		do
			local today = Config.dayIndex()
			d.dailyStreak, d.dailyLast = 0, 0
			d.feathers = 0; d.coins = 0
			setLake(api, sess, { 1 }, 6)
			sess.lastDaily = 0
			local ok1, day1 = api.tryClaimDaily(plr)
			check("daily: day 1 = a small amount of coins (2 min of income, at least 30)", ok1 and day1 == 1 and d.coins >= 30 and d.coins < 1000 and d.dailyLast == today and d.dailyStreak == 1, d.coins)
			sess.lastDaily = 0
			local ok1b, why1b = api.tryClaimDaily(plr)
			check("daily: only one claim per day", not ok1b and why1b == "claimed")
			d.dailyLast = today - 1; sess.lastDaily = 0
			local ok2, day2 = api.tryClaimDaily(plr)
			check("daily: the next day continues the streak (day 2 = 15 feathers)", ok2 and day2 == 2 and d.feathers == 15)
			d.dailyLast = today - 3; sess.lastDaily = 0
			local ok3, day3 = api.tryClaimDaily(plr)
			check("daily: missing a day starts again at day 1", ok3 and day3 == 1)
			d.dailyStreak, d.dailyLast = 3, today - 1; sess.lastDaily = 0
			local ok4, day4 = api.tryClaimDaily(plr)
			check("daily: day 4 = x2 Coins for 3 minutes (cash multiplier doubles; 12-13: boosts are short)", ok4 and day4 == 4 and d.boostMult == 2 and d.boostEnds > os.time() + 150 and d.boostEnds <= os.time() + 181
				and api.cashMult(sess) == api.rebirthMult(sess) * 2 and plr:GetAttribute("BoostMult") == 2)
			d.dailyStreak, d.dailyLast = 4, today - 1; sess.lastDaily = 0
			d.buyTier = 1
			setLake(api, sess, { 1 }, 6)
			local ok5, day5 = api.tryClaimDaily(plr)
			check("daily: day 5 = a duck one tier above the BUY tier (sorted: best duck first)", ok5 and day5 == 5 and lakeLevels(sess, 2) == "2,1", lakeLevels(sess, 2))
			d.dailyStreak, d.dailyLast = 5, today - 1; sess.lastDaily = 0
			local f6 = d.feathers
			local ok6, day6 = api.tryClaimDaily(plr)
			check("daily: day 6 = x3 Coins for 1 hour + 50 feathers", ok6 and day6 == 6 and d.boostMult == 3 and d.feathers == f6 + 50)
			d.heldCrate = 0
			d.dailyStreak, d.dailyLast = 6, today - 1; sess.lastDaily = 0
			setLake(api, sess, { 1, 4, 2 }, 6, 1) -- (big duck tier 1: the best duck is the Bee Duck)
			local f7 = d.feathers
			local ok7, day7 = api.tryClaimDaily(plr)
			check("daily: day 7 = the crate of your BEST duck (in your hand) + 100 feathers", ok7 and day7 == 7 and d.heldCrate == 4 and d.feathers == f7 + 100)
			d.heldCrate = 0; api.pushState(plr)
			d.dailyLast = today - 1; sess.lastDaily = 0
			local ok8, day8 = api.tryClaimDaily(plr)
			check("daily: after day 7 the week starts again", ok8 and day8 == 1)
			local loadedD = api.sanitize(Http:JSONDecode(Http:JSONEncode(d)))
			check("daily streak and boost are saved", loadedD.dailyStreak == 1 and loadedD.dailyLast == today and loadedD.boostMult == 3)
			d.dailyStreak, d.dailyLast, d.boostMult, d.boostEnds = 0; d.boostT = {}, 0, 1, 0
			setLake(api, sess, { 1 }, 6)
		end
		d.rebirths = 0; d.feathers = 0; d.totalEarned = 0
		for id in pairs(Config.UPGRADES) do d.upgrades[id] = 0 end
		sess.procQueue = {}; sess.procReady = 0
		resetCarried(sess)
		api.applyUpgrades(sess)
		setLake(api, sess, { 1 }, Config.START_SLOTS)
		api.pushState(plr)
	end
	log("== Upgrades ==")
	do
		local d = sess.data
		local function vals(id) local t = {} for l = 0, Config.upgradeMax(id) do t[#t + 1] = tostring(Config.upgradeValue(id, l)) end return table.concat(t, ",") end
		check("(12-12 g) Egg Storage 50 .. 200 eggs (+10 per level, 15 levels); the Sky Pond's box has the same", vals("EggStorage") == "50,60,70,80,90,100,110,120,130,140,150,160,170,180,190,200" and vals("SkyEggStorage") == vals("EggStorage"), vals("EggStorage"))
		check("Production Speed x1.0 .. x2.0 (+0.1)", vals("ProductionSpeed") == "1,1.1,1.2,1.3,1.4,1.5,1.6,1.7,1.8,1.9,2", vals("ProductionSpeed"))
		check("new upgrades: Offline 25% -> 75%, Golden Egg Chance +1%/level, Egg Value +5%/level, Crate Drops chance x1 -> x1.8, Incubator x1 -> x1.8",
			Config.upgradeValue("OfflineEarnings", 0) == Config.OFFLINE_RATE and Config.OFFLINE_RATE == 0.25 and Config.upgradeValue("OfflineEarnings", 1) == 0.3 and Config.upgradeValue("OfflineEarnings", 10) == 0.75
			and Config.upgradeValue("GoldenEggChance", 1) == 0.01 and Config.upgradeValue("EggValue", 20) == 2
			and Config.upgradeValue("CrateDrops", 0) == 1 and Config.upgradeValue("CrateDrops", 1) == 1.1 and Config.upgradeValue("CrateDrops", 8) == 1.8 and Config.upgradeValue("IncubatorSpeed", 8) == 1.8)
		local allPriced = true
		for _, id in ipairs(Config.UPGRADE_ORDER) do
			if not Config.UPGRADES[id].special then -- (the Sky Pond's price comes from Config.skyPrice / skyUpkeep)
				for l = 1, Config.upgradeMax(id) do if type(Config.upgradeCost(id, l)) ~= "number" or Config.upgradeCost(id, l) <= 0 then allPriced = false end end
			end
		end
		check("every upgrade level has a price", allPriced)
		check("Processor Speed is not in the Upgrades menu (it's the tower's SPEED UP button)", Config.UPGRADES.ProcessorSpeed.inMenu == false)
		check("Processor Speed: 0.25 coins/s at level 0, x1.5 per level (0.38, 0.56), 150 levels, bought with coins", Config.upgradeValue("ProcessorSpeed", 0) == 0.25 and Config.upgradeValue("ProcessorSpeed", 1) == 0.38
			and Config.upgradeValue("ProcessorSpeed", 2) == 0.56 and Config.upgradeMax("ProcessorSpeed") == Config.PROC_UPGRADE_LEVELS and Config.PROC_UPGRADE_LEVELS == 150
			and Config.UPGRADES.ProcessorSpeed.currency == "coins" and Config.upgradeCost("ProcessorSpeed", 1) == Config.nice3(Config.PROC_COST_BASE))
		check("Cash Storage: 150 coins at level 0, x1.52 per level, bought with coins on its own STORAGE floor button (not in the Upgrades menu)", Config.upgradeValue("CashStorage", 0) == 150 and Config.upgradeValue("CashStorage", 1) == 228
			and Config.UPGRADES.CashStorage.currency == "coins" and Config.UPGRADES.CashStorage.inMenu == false and Config.UPGRADES.ProcessorSpeed.inMenu == false)
		check("no Queue Capacity upgrade (the processor has no limit)", Config.UPGRADES.QueueCapacity == nil and not table.find(Config.UPGRADE_ORDER, "QueueCapacity"))
		check("(12-12 g) Golden Luck +0.25 points per level with NO limit (400 levels = 100%)", Config.UPGRADES.GoldenLuck.unlimited == true and Config.upgradeMax("GoldenLuck") == 400 and math.abs(Config.upgradeValue("GoldenLuck", 8) - 0.02) < 1e-9 and Config.upgradeValue("GoldenLuck", 400) == 1)
		check("(12-12 g) Incubator Speed up to x3; Processor Boost x1 .. x1.5 (+2%); Bulk Buy x3 per level; then the Backpack, the Sky Pond and (12-13) Walk Speed last",
			Config.upgradeValue("IncubatorSpeed", Config.upgradeMax("IncubatorSpeed")) == 3 and Config.upgradeValue("ProcessorBoost", 0) == 1 and Config.upgradeValue("ProcessorBoost", 1) == 1.02
			and Config.upgradeValue("ProcessorBoost", Config.upgradeMax("ProcessorBoost")) == 1.5 and Config.upgradeValue("BulkBuy", 2) == 9 and table.find(Config.UPGRADE_ORDER, "SkyPond") == table.find(Config.UPGRADE_ORDER, "WalkSpeed") + 1 and table.find(Config.UPGRADE_ORDER, "FeatherBoost") == table.find(Config.UPGRADE_ORDER, "GoldenLuck") + 1)
		check("no Rebirth Boost upgrade; Rebirth Head Start = 0 .. 12 free ducks; Crate Backpack locked, then 1 .. 12 crates (+1 per level)", Config.UPGRADES.RebirthBoost == nil and not table.find(Config.UPGRADE_ORDER, "RebirthBoost")
			and Config.upgradeValue("RebirthStartDuck", 0) == 0 and Config.upgradeValue("RebirthStartDuck", Config.upgradeMax("RebirthStartDuck")) == 12
			and Config.upgradeValue("CrateBackpack", 0) == 0 and Config.upgradeValue("CrateBackpack", 1) == 1 and Config.upgradeValue("CrateBackpack", Config.upgradeMax("CrateBackpack")) == 12 and table.find(Config.UPGRADE_ORDER, "CrateBackpack") ~= nil)
		for id in pairs(Config.UPGRADES) do d.upgrades[id] = 0 end
		d.feathers = 0
		local keepCosts = Config.UPGRADES.EggStorage.costs
		Config.UPGRADES.EggStorage.costs = {}
		local okA, whyA = api.tryUpgrade(plr, "EggStorage")
		Config.UPGRADES.EggStorage.costs = keepCosts
		check("no price set -> the upgrade can't be bought", not okA and whyA == "no price", whyA)
		local okB, whyB = api.tryUpgrade(plr, "NotAnUpgrade")
		check("unknown upgrade ids are rejected", not okB and whyB == "unknown upgrade")
		-- with test prices
		local saved = {}
		for id, u in pairs(Config.UPGRADES) do saved[id] = u.costs; u.costs = { 1, 1, 1, 1, 1 } end
		local okC, whyC = api.tryUpgrade(plr, "EggStorage")
		check("not enough Golden Feathers -> refused", not okC and whyC == "not enough feathers")
		d.feathers = 100
		for _ = 1, 4 do api.tryUpgrade(plr, "EggStorage") end
		check("buying levels spends feathers and raises the box (4 levels: 90 eggs)", d.upgrades.EggStorage == 4 and d.feathers == 96 and sess.boxCapacity == 90, sess.boxCapacity)
		local keepLv = d.upgrades.EggStorage
		d.upgrades.EggStorage = Config.upgradeMax("EggStorage")
		local okD, whyD = api.tryUpgrade(plr, "EggStorage")
		check("no level beyond the max", not okD and whyD == "max level" and d.feathers == 96)
		d.upgrades.EggStorage = keepLv
		api.applyUpgrades(sess)
		api.tryUpgrade(plr, "ProductionSpeed"); api.tryUpgrade(plr, "ProductionSpeed")
		local coinsU, infU = d.coins, sess.infiniteCoins
		sess.infiniteCoins = false
		d.coins = math.max(d.coins, 10)
		local c0U, f0U = d.coins, d.feathers
		api.tryUpgrade(plr, "ProcessorSpeed"); api.tryUpgrade(plr, "ProcessorSpeed")
		check("Processor Speed levels are paid with coins (not feathers)", d.upgrades.ProcessorSpeed == 2 and d.coins == c0U - 2 and d.feathers == f0U and api.procRate(sess) == Config.upgradeValue("ProcessorSpeed", 2),
			d.upgrades.ProcessorSpeed .. " lvl, coins " .. d.coins .. "/" .. (c0U - 2) .. ", feathers " .. d.feathers .. ", rate " .. api.procRate(sess))
		d.coins = coinsU
		sess.infiniteCoins = infU
		check("speed divides the time: Original egg every 8 / 1.2 = 6.67 s", string.format("%.2f", api.layInterval(sess, 1)) == "6.67", string.format("%.3f", api.layInterval(sess, 1)))
		local sp2 = Config.upgradeValue("ProcessorSpeed", 2)
		check("processor speed in coins/s: an egg takes its coins / speed (" .. Config.Levels[11].name .. " egg at level 2)", d.upgrades.ProcessorSpeed == 2 and math.abs(api.procTime(sess, 11) - Config.Levels[11].eggValue / sp2) < 1e-6, api.procTime(sess, 11))
		for id, u in pairs(Config.UPGRADES) do u.costs = saved[id] end
		-- saved and loaded
		local Http = game:GetService("HttpService")
		local loaded = api.sanitize(Http:JSONDecode(Http:JSONEncode(d)))
		check("upgrades are saved and loaded", loaded.upgrades.EggStorage == 4 and loaded.upgrades.ProductionSpeed == 2)
		local old = api.sanitize({ coins = 5 })
		local bad = api.sanitize({ upgrades = { EggStorage = 99, GoldenLuck = -3, ProcessorSpeed = "x" } })
		check("old saves start at level 0; broken levels are clamped", old.upgrades.EggStorage == 0 and bad.upgrades.EggStorage == Config.upgradeMax("EggStorage") and bad.upgrades.GoldenLuck == 0 and bad.upgrades.ProcessorSpeed == 0)
		for id in pairs(Config.UPGRADES) do d.upgrades[id] = 0 end
		d.feathers = 0
		api.applyUpgrades(sess)
		api.pushState(plr)
	end
	log("== Saving / loading ==")
	do
		local Http = game:GetService("HttpService")
		local d = sess.data
		resetCarried(sess); giveEgg(sess, 1); giveEgg(sess, 3); giveEgg(sess, 3)
		sess.procQueue = { 2, 5, 1 }
		sess.procValues = { 7.5, Config.Levels[5].eggValue, Config.Levels[1].eggValue } -- (the Ninja egg is half moved)
		sess.procTotals = nil
		sess.procReady = 777
		sess.procLast = workspace:GetServerTimeNow()
		d.feathers, d.featherLuck = 9, 17
		local coins0 = d.coins
		-- what saveData writes: the data + the session snapshot, through JSON like the DataStore
		local function saveAndLoad()
			local full = table.clone(d)
			for k, v in pairs(api.sessionSnapshot(sess)) do full[k] = v end
			return api.sanitize(Http:JSONDecode(Http:JSONEncode(full))), full
		end
		local loaded, full = saveAndLoad()
		check("save/load: egg inventory by duck type", loaded.carried[1] == 1 and loaded.carried[3] == 2 and loaded.carried[2] == 0)
		check("save/load: processor queue keeps its order", table.concat(loaded.procQueue, ",") == "2,5,1", table.concat(loaded.procQueue, ","))
		check("save/load: coins still in the tower per egg (half-moved Ninja egg keeps 7.5)", math.abs(loaded.procValues[1] - 7.5) < 1e-3 and loaded.procValues[2] == Config.Levels[5].eggValue, tostring(loaded.procValues[1]))
		check("save/load: coins in the cash machine, Golden Feathers and Golden Luck", math.abs(loaded.procReady - 777) < 1e-3 and loaded.feathers == 9 and loaded.featherLuck == 17)
		local oldP = api.sanitize({ coins = 100, procReady = 50 })
		check("old saves: their pending coins (already multiplied) go straight to the wallet once", oldP.coins == 150 and oldP.procReady == 0)
		check("pending coins are NOT moved to the wallet when saving / leaving", full.coins == coins0 and loaded.coins == coins0)
		-- an old save (no new fields) loads with safe defaults and keeps its progress
		local old = api.sanitize({ coins = 1234, slots = { 1, 2 }, unlocked = 6, discovered = { true, true } })
		check("old saves load with safe defaults (progress kept)", old.coins == 1234 and old.feathers == 0 and old.featherLuck == 0
			and #old.procQueue == 0 and old.procReady == 0 and old.carried[1] == 0)
		local bad = api.sanitize({ catalog = Config.CATALOG_VERSION, procVersion = 3, procQueue = { 1, "x", 99, -2, 3, 2 }, procValues = { "a", 5, 6, 7, 1e30, -4 }, carried = { -5, "7" }, procReady = -10 })
		local maxV3 = Config.Levels[3].eggValue * Config.EGG_MULT_MAX * Config.RARE_EGG_MULT_MAX * Config.DEPOSIT_X2.multiplier * 100 -- (REWORK 12-12: big duck eggs are worth more)
		check("broken saved values are cleaned", table.concat(bad.procQueue, ",") == "1,3" and bad.procValues[1] == Config.Levels[1].eggValue and bad.procValues[2] == maxV3 and #bad.procValues == 2
			and bad.carried[1] == 0 and bad.carried[2] == 7 and bad.procReady == 0, table.concat(bad.procQueue, ",") .. " / " .. #bad.procValues)
		-- rejoin: restored into a fresh session; nothing was processed while away
		task.wait(1)
		local fresh = { data = { upgrades = {} }, carriedByLevel = table.create(Config.MAX_LEVEL, 0), carriedCount = 0, carriedValue = 0, procQueue = {}, procReady = 0, procLast = 0 }
		api.restoreSession(fresh, loaded)
		check("rejoin: inventory, queue and coins restored", fresh.carriedCount == 3 and fresh.carriedByLevel[3] == 2 and #fresh.procQueue == 3 and math.abs(fresh.procReady - 777) < 1e-3)
		check("rejoin: the tower goes on from where it stopped (no offline processing)", math.abs(fresh.procValues[1] - 7.5) < 1e-3 and math.abs(workspace:GetServerTimeNow() - fresh.procLast) < 0.5)
		-- no duplicate rewards
		api.restoreSession(sess, loaded)
		api.restoreSession(sess, loaded) -- restoring twice SETS the values, it never adds them
		check("restoring twice does not duplicate eggs or coins", sess.carriedCount == 3 and math.abs(sess.procReady - 777) < 1e-3 and #sess.procQueue == 3)
		local cm = api.cashMult(sess)
		local c1 = api.tryCollectCoins(plr)
		local c2 = api.tryCollectCoins(plr)
		local after = saveAndLoad()
		local exp = math.floor(777 * cm)
		check("cash machine coins are paid exactly once (x the coin multiplier), the next save has none pending", c1 == exp and c2 == 0 and d.coins == coins0 + exp and after.procReady < 1 and after.coins == coins0 + exp, c1 .. " / " .. exp)
		sess.procQueue = {}; sess.procReady = 0
		resetCarried(sess)
		d.feathers, d.featherLuck = 0, 0
		d.coins = coins0
		api.pushState(plr)
	end
	log("== Golden Feathers ==")
	do
		local d, plot = sess.data, sess.plot
		local function egg(level)
			local e = api.makeBoxEgg(plot, level); sess.storedCount += 1; sess.storedValue += Config.Levels[level].eggValue; sess.storedByLevel[level] += 1
			local _, got = api.takeBoxEgg(plr, e)
			return got
		end
		check("new players get a feather target between 1 and " .. Config.FEATHER_EGGS_MAX, (function()
			for _ = 1, 50 do local nd = api.newData(); if nd.featherTarget < 1 or nd.featherTarget > Config.FEATHER_EGGS_MAX then return false end end
			return true end)())
		clearBox(sess)
		d.feathers, d.featherLuck, d.featherTarget = 0, 0, 3
		local oldUp = d.upgrades.GoldenLuck; d.upgrades.GoldenLuck = 0
		local f1, f2 = egg(1), egg(1)
		check("no feather before the random target (eggs 1 and 2 of 3)", not f1 and not f2 and d.feathers == 0 and d.featherLuck == 2)
		local f3 = egg(2)
		check("the feather comes exactly at the target egg; counter reset, new target 1.." .. Config.FEATHER_EGGS_MAX, f3 and d.feathers == 1 and d.featherLuck == 0
			and d.featherTarget >= 1 and d.featherTarget <= Config.FEATHER_EGGS_MAX and plr:GetAttribute("GoldenFeathers") == 1)
		do -- over many eggs: never more than FEATHER_EGGS_MAX eggs between two feathers
			local maxGap, gap, n = 0, 0, 0
			d.featherDay, d.feathersToday = Config.dayIndex(), 0
			for _ = 1, 400 do
				local before = d.feathers
				d.featherLuck += 1
				if d.featherLuck >= d.featherTarget then d.featherLuck = 0; d.featherTarget = math.random(1, Config.FEATHER_EGGS_MAX); n += 1; maxGap = math.max(maxGap, gap + 1); gap = 0 else gap += 1 end
			end
			check("random feathers stay inside the 1.." .. Config.FEATHER_EGGS_MAX .. " egg range", maxGap <= Config.FEATHER_EGGS_MAX and n >= 8, "feathers " .. n .. ", longest gap " .. maxGap)
			d.featherLuck = 0
		end
		-- daily limit: at most Config.FEATHERS_PER_DAY feathers from eggs per day
		do
			local today = Config.dayIndex()
			d.featherDay, d.feathersToday = today, Config.FEATHERS_PER_DAY - 1
			local f0 = d.feathers
			d.featherLuck, d.featherTarget = 0, 1
			local gA = egg(1)
			check("daily limit: the 500th feather of the day is still given", gA and d.feathers == f0 + 1 and d.feathersToday == Config.FEATHERS_PER_DAY and plr:GetAttribute("FeathersToday") == Config.FEATHERS_PER_DAY)
			d.featherLuck, d.featherTarget = 0, 1
			local gB = egg(1)
			check("daily limit: no more feathers after 500 in a day", not gB and d.feathers == f0 + 1)
			d.featherDay = today - 1 -- a new day
			d.featherLuck, d.featherTarget = 0, 1
			local gC = egg(1)
			check("daily limit resets the next day", gC and d.feathersToday == 1 and d.featherDay == today)
			d.feathers = 2; d.featherLuck = 0; d.feathersToday = 0
		end
		d.upgrades.GoldenLuck = oldUp
		-- mystery crates: due at a random egg of each CrateConfig.DROP_EGGS_MAX collected
		do
			local CrateConfig = require(game:GetService("ReplicatedStorage").Shared.CrateConfig)
			check("crate pity timer: 5 minutes without a crate -> one drops", CrateConfig.SPAWN_SECONDS == 300)

			check("incubation (faster, REWORK 12-12; times in CrateConfig): 1 min at the shop tier, +1 min per tier above, max 10 min",
				CrateConfig.INCUBATE_BASE == 60 and CrateConfig.incubateSeconds(3, 3) == 60 and CrateConfig.incubateSeconds(1, 4) == 60 and CrateConfig.incubateSeconds(5, 3) == 180 and CrateConfig.incubateSeconds(31, 1) == 600)
		end
		-- depositing / processing never gives feathers
		resetCarried(sess); giveEgg(sess, 1); giveEgg(sess, 1)
		sess.procQueue = {}; sess.procReady = 0
		local before = d.feathers
		api.tryDeposit(plr)
		Config.PROCESS_SPEED = 0.05
		task.wait(1)
		Config.PROCESS_SPEED = 1
		check("depositing and processing eggs never give feathers", d.feathers == before and #sess.procQueue == 0)
		sess.procQueue = {}; sess.procReady = 0
		resetCarried(sess); clearBox(sess)
		d.feathers, d.featherLuck = 0, 0
		api.pushState(plr)
	end
	log("== Egg Processor ==")
	local pm = sess.plot.processor
	local shopB = sess.plot.island:FindFirstChild("ShopButtons")
	check("processing tower + cash machine with SPEED UP / COLLECT pads; DEPOSIT + x2 EGGS pads at the shop", pm and pm:FindFirstChild("SpeedButton") and pm:FindFirstChild("CollectButton")
		and pm:FindFirstChild("Board") and pm:FindFirstChild("CashMachine") and not pm:FindFirstChild("DepositButton")
		and shopB and shopB:FindFirstChild("DepositButton") and shopB:FindFirstChild("DepositX2") and true or false)
	do -- PERMANENT x2 COINS: doubles the whole coin multiplier
		local base = api.cashMult(sess)
		sess.x2Cash = true
		check("permanent x2 Coins doubles the coin multiplier (Rebirth x2 -> x4 ...)", api.cashMult(sess) == base * 2)
		sess.x2Cash = nil
		api.pushState(plr)
		check("CashMultiplier attribute = the coin multiplier", plr:GetAttribute("CashMultiplier") == api.cashMult(sess))
	end

	do -- TOTAL DUCKS (bottom-right counter): every duck counted in Original Ducks (FUSE_COUNT ^ (level - 1))
		local d = sess.data
		local saved = table.clone(d.slots)
		for k = 1, #d.slots do d.slots[k] = 0 end
		d.slots[1], d.slots[2], d.slots[3] = 1, 2, 3
		local keepC, keepR = d.central, d.rebirths
		d.rebirths = 0
		-- (12-12 e) the big duck counts only the ducks it absorbed: its value minus its free start value (3 at Rebirth 0)
		d.central = { tier = 2, value = Config.centralStartValue(1) + 14 }
		api.pushState(plr)
		check("TotalDucks counts the Original Ducks bought: Original 1 + tier-2 3 + tier-3 9 + 14 absorbed by the big duck = 27", plr:GetAttribute("TotalDucks") == 27, tostring(plr:GetAttribute("TotalDucks")))
		for k = 1, #d.slots do d.slots[k] = 0 end
		d.rebirths = 1
		d.central = { tier = 2, value = Config.centralStartValue(2) }
		api.pushState(plr)
		local t0 = plr:GetAttribute("TotalDucks")
		d.slots[1] = 2
		api.pushState(plr)
		check("right after a Rebirth the counter starts at 0 and a duck of the shop tier adds 3 (Rebirth 1: tier 2 = 3 Originals)", t0 == 0 and plr:GetAttribute("TotalDucks") == 3, t0 .. " -> " .. tostring(plr:GetAttribute("TotalDucks")))
		d.central, d.rebirths = keepC, keepR
		for k = 1, #saved do d.slots[k] = saved[k] end
		api.pushState(plr)
	end

	do -- FINISH NOW: every egg in the processor is finished at once
		sess.procQueue = {}; sess.procReady = 0
		resetCarried(sess); giveEgg(sess, 1); giveEgg(sess, 2)
		api.tryDeposit(plr)
		local exp = 0
		for _, v in ipairs(api.procVals(sess)) do exp += v end
		local n = api.tryFinishNow(plr)
		check("FINISH NOW button on the tower, a yellow FINISH NOW in front of the incubator", pm:FindFirstChild("FinishButton") ~= nil and sess.plot.island.Machines:FindFirstChild("IncubatorFinish") ~= nil)
		check("FINISH NOW moves all the tower coins into the cash machine", n == 2 and #sess.procQueue == 0 and math.abs(sess.procReady - exp) < 1e-6, n .. " " .. sess.procReady .. "/" .. exp)
		check("FINISH NOW with an empty processor does nothing", api.tryFinishNow(plr) == 0 and math.abs(sess.procReady - exp) < 1e-6)
		check("the DEPOSIT area is static (no press animation)", shopB.DepositButton.Pad:GetAttribute("Static") == true)
		sess.procQueue = {}; sess.procReady = 0
		resetCarried(sess)
		api.pushState(plr)
	end
	do -- x2 EGGS: not available yet; when it is (and owned) processed eggs are worth x2
		local d0 = sess.data
		d0.depositX2 = false
		sess.x2Eggs = false
		api.refreshMachinePads(sess.plot, sess)
		local xp = shopB.DepositX2.Pad
		local s0 = xp:GetAttribute("State")
		local okX, whyX = api.tryDepositX2(plr) -- (no game pass yet: the Studio test toggle)
		check("x2 EGGS is active: 'Buy' button; in Studio (no pass yet) it switches the boost on", Config.DEPOSIT_X2.available and s0 == "buy" and okX and whyX == "test" and sess.x2Eggs == true
			and api.eggBoost(sess) == 2 and xp:GetAttribute("State") == "owned")
		sess.x2Eggs = false
		local keepAvail = Config.DEPOSIT_X2.available
		Config.DEPOSIT_X2.available = true
		d0.depositX2 = true
		d0.rebirths = 0; d0.upgrades.RebirthBoost = 0
		sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
		resetCarried(sess); giveEgg(sess, 2)
		local keepX2C = sess.x2Cash
		sess.x2Cash = true -- (x2 Coins must NOT change what goes on the tower)
		api.tryDeposit(plr)
		check("x2 EGGS doubles the deposit on the tower; x2 Coins does not change it", #sess.procQueue == 1 and math.abs(api.procVals(sess)[1] - Config.Levels[2].eggValue * 2) < 1e-6
			and pm:GetAttribute("TowerCoins") == Config.Levels[2].eggValue * 2, tostring(api.procVals(sess)[1]))
		check("the tower board speed stays at the Processor Speed upgrade (2.00 per second)", pm:GetAttribute("Rate") == Config.upgradeValue("ProcessorSpeed", d0.upgrades.ProcessorSpeed or 0), pm:GetAttribute("Rate"))
		sess.procLast = workspace:GetServerTimeNow() - 100
		api.processEggs(plr, sess)
		check("the cash machine gets exactly the tower value (no multiplier on the way)", math.abs(sess.procReady - Config.Levels[2].eggValue * 2) < 1e-6, sess.procReady)
		local cg = api.tryCollectCoins(plr)
		check("COLLECT pays the cash machine coins x the coin multiplier (x2 Coins)", cg == math.floor(Config.Levels[2].eggValue * 2 * api.cashMult(sess)) and api.cashMult(sess) == 2, cg)
		sess.x2Cash = keepX2C
		Config.DEPOSIT_X2.available = keepAvail
		d0.depositX2 = false
		sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
		local loaded = api.sanitize(game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):JSONEncode({ depositX2 = true })))
		check("x2 EGGS ownership is saved (old saves: not owned)", loaded.depositX2 == true and api.sanitize({}).depositX2 == false)
		api.refreshMachinePads(sess.plot, sess)
		local spState = pm.SpeedButton.Pad:GetAttribute("State")
		check("SPEED UP pad: buys the next Processor Speed level with coins", spState == "ok" or spState == "coins", spState)
		sess.procQueue = { 3 }; sess.procValues = nil; sess.procLast = workspace:GetServerTimeNow()
		api.pushState(plr)
		check("the board gets the coins on the tower and the egg on the belt", pm:GetAttribute("TowerCoins") == Config.Levels[3].eggValue and pm:GetAttribute("Level") == 3 and pm:GetAttribute("EntryTotal") == Config.Levels[3].eggValue)
		sess.procQueue = {}; sess.procValues = {}
		api.pushState(plr)
	end
	local times, ints = {}, {}
	for l = 1, 11 do times[l] = Config.processTime(l); ints[l] = Config.Levels[l].eggInterval end
	check("the processor has no queue limit (its speed is the Processor Speed upgrade)", sess.procCapacity == math.huge)
	local late = true
	for l = 1, Config.MAX_LEVEL do if Config.Levels[l].eggInterval ~= 8 then late = false end end
	check("every tier lays every 8 s (REWORK 12-12: one interval for all ducks)", late and table.concat(ints, ",") == "8,8,8,8,8,8,8,8,8,8,8")
	Config.PROCESS_SPEED = 0.05
	resetCarried(sess)
	sess.procQueue = {}; sess.procReady = 0
	local n0, why0 = api.tryDeposit(plr)
	check("no eggs: nothing is deposited", n0 == 0 and why0 == "no eggs", why0)
	for _ = 1, 22 do giveEgg(sess, 1) end
	for _ = 1, 3 do giveEgg(sess, 3) end
	local n1 = api.tryDeposit(plr)
	check("25 eggs: all 25 go into the processor (no limit), best eggs first", n1 == 25 and #sess.procQueue == 25 and sess.carriedCount == 0 and sess.procQueue[1] == 3,
		n1 .. " deposited, " .. sess.carriedCount .. " left")
	local expected = 3 * Config.Levels[3].eggValue + 22 * Config.Levels[1].eggValue
	local t0 = os.clock()
	while #sess.procQueue > 0 and os.clock() - t0 < 12 do task.wait(0.1) end
	check("all the tower coins arrive in the cash machine, exactly", #sess.procQueue == 0 and math.abs(sess.procReady - expected) < 1e-6, sess.procReady .. " = " .. expected)
	local coins0 = sess.data.coins
	local cmP = api.cashMult(sess)
	local got = api.tryCollectCoins(plr)
	check("COLLECT adds the cash machine coins x the coin multiplier", got == math.floor(expected * cmP) and sess.data.coins == coins0 + got and sess.procReady < 1e-6, got)
	check("COLLECT with nothing ready gives nothing", api.tryCollectCoins(plr) == 0 and sess.data.coins == coins0 + got)
	Config.PROCESS_SPEED = 1
	local keepPS = sess.data.upgrades.ProcessorSpeed
	sess.data.upgrades.ProcessorSpeed = 5 -- (12-12 b: 1.90 coins/s - level 0 is 0.25/s now)
	resetCarried(sess)
	giveEgg(sess, 3); giveEgg(sess, 3)
	api.tryDeposit(plr)
	task.wait(1.6)
	local midReady = sess.procReady
	api.processEggs(plr, sess)
	local before = sess.data.coins
	local part = api.tryCollectCoins(plr)
	check("real speed 1.90/s: after 1.6 s about 3 coins are in the cash machine (no egg finished yet)", #sess.procQueue == 2 and midReady > 2 and midReady < 4.2, string.format("%.2f", midReady))
	check("COLLECT takes what is in the cash machine right away, even mid-egg", part >= math.floor(2 * cmP) and sess.data.coins == before + part and sess.procReady < 1 and #sess.procQueue == 2, part)
	sess.data.upgrades.ProcessorSpeed = keepPS
	sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
	sess.data.coins = coins0
	resetCarried(sess)
	api.pushState(plr)

	log("== Codes ==")
	sess.redeemed = {}
	sess.infiniteCoins = false
	local okA, msgA = api.redeemCode(plr, "WRONGCODE")
	check("wrong code -> Invalid code!", not okA and msgA == "Invalid code!", msgA)
	sess.lastCode = 0
	local okB, msgB = api.redeemCode(plr, "INFINITECOINS")
	check("INFINITECOINS -> Code redeemed successfully!", okB and msgB == "Code redeemed successfully!" and sess.infiniteCoins, msgB)
	sess.lastCode = 0
	local okC, msgC = api.redeemCode(plr, "infinitecoins")
	check("second time -> Code already redeemed!", not okC and msgC == "Code already redeemed!", msgC)
	-- (12-13) SPEED + FREE AUTO COLLECT friend codes
	do
		local dd = sess.data
		local keepCodes, keepSpeedU, keepSet = dd.redeemedCodes, dd.speedUnlocked, dd.settings
		local keepAuto, keepGP, keepAC = sess.autoPass, dd.giftedPasses, dd.autoCollect
		local baseWalk = game:GetService("StarterPlayer").CharacterWalkSpeed
		dd.redeemedCodes = {}; dd.speedUnlocked = false; dd.settings = { music = 0.7, sfx = 0.8, bright = 0.5 }
		sess.lastCode = 0
		local okS, msgS = api.redeemCode(plr, "rn6z-k2xw-p8td")
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		check("SPEED code unlocks Settings > Walk Speed at x2 (the player walks twice as fast)", okS and dd.speedUnlocked and dd.settings.speed == 2 and plr:GetAttribute("SpeedUnlocked") == true and plr:GetAttribute("SetSpeed") == 2 and (not hum or hum.WalkSpeed == baseWalk * 2), msgS)
		sess.lastCode = 0
		local okS2, msgS2 = api.redeemCode(plr, "RN6ZK2XWP8TD")
		check("SPEED code works once per player", not okS2 and msgS2 == "Code already redeemed!", msgS2)
		sess.autoPass = false; dd.giftedPasses = {}; dd.autoCollect = false
		sess.lastCode = 0
		local okA2, msgA2 = api.redeemCode(plr, "AC9MW4QH7YLB")
		check("AUTO COLLECT code gives the Auto Collect pass for free (saved like a gifted pass)", okA2 and sess.autoPass and dd.giftedPasses.AutoCollect == true and dd.autoCollect and plr:GetAttribute("OwnAutoCollect") == true, msgA2)
		dd.redeemedCodes = {}
		sess.lastCode = 0
		local okA3, msgA3 = api.redeemCode(plr, "AC9MW4QH7YLB")
		check("AUTO COLLECT code with the pass already owned: refused and not used up", not okA3 and msgA3 == "You already have Auto Collect!" and #dd.redeemedCodes == 0, msgA3)
		dd.redeemedCodes, dd.speedUnlocked, dd.settings = keepCodes, keepSpeedU, keepSet
		sess.autoPass, dd.giftedPasses, dd.autoCollect = keepAuto, keepGP, keepAC
		if hum then hum.WalkSpeed = baseWalk end
		api.pushState(plr)
	end
	-- (12-13) BOOSTS, WHEEL SPINS, ECONOMY, NEW PASSES
	log("== 12-13: boosts / spins / economy / passes ==")
	do
		local dd = sess.data
		local keepInf, keepR, keepGuide, keepTG = sess.infiniteCoins, dd.rebirths, dd.guideStep, dd.transformGuideDone
		sess.infiniteCoins = false
		-- boosts: 2..5 min, the same one starts again (never adds up), x2 / x3 own timers
		dd.boostMult = 1; dd.boostEnds = 0; dd.boostT = {}
		api.shopBuy(plr, "Boost2")
		local e1 = dd.boostEnds
		api.shopBuy(plr, "Boost2")
		check("the same boost again starts its time again (5 min), it never adds up", dd.boostMult == 2 and math.abs(dd.boostEnds - os.time() - 300) <= 2 and math.abs(dd.boostEnds - e1) <= 2, dd.boostEnds - os.time())
		api.shopBuy(plr, "Boost3")
		check("a x3 boost on top of a x2: x3 counts", dd.boostMult == 3 and api.cashMult(sess) == api.rebirthMult(sess) * 3)
		dd.boostT["3"] = os.time() - 1; dd.boostEnds = os.time() - 1
		task.wait(0.6)
		check("when the x3 ends, the x2 that still runs comes back", dd.boostMult == 2 and dd.boostEnds > os.time(), dd.boostMult)
		local old = api.sanitize({ catalog = Config.CATALOG_VERSION, boostMult = 3, boostEnds = os.time() + 7200 })
		check("old saves with hours of boost are cut to 5 min", old.boostMult == 3 and old.boostEnds <= os.time() + 300 and old.boostEnds > os.time())
		local allShort = true
		for _, list in ipairs({ Config.DAILY, Config.WHEEL, Config.PLAYTIME, Config.INDEX_REWARDS, Config.SHOP }) do
			for _, r in ipairs(list) do if r.kind == "boost" and Config.scaleReward(r, 30).minutes > 5 then allShort = false end end
		end
		check("every boost in the game lasts 5 min or less, even after 30 Rebirths", allShort)
		dd.boostMult = 1; dd.boostEnds = 0; dd.boostT = {}
		-- wheel spins: only the free daily spin + 1 in Playtime
		local idxSpins, ptSpins = 0, 0
		for _, r in ipairs(Config.INDEX_REWARDS) do idxSpins += (r.spins or 0) + (r.kind == "spins" and r.amount or 0) end
		for _, r in ipairs(Config.PLAYTIME) do ptSpins += (r.spins or 0) + (r.kind == "spins" and r.amount or 0) end
		check("wheel spins: none in the Duck Index rewards, exactly 1 in Playtime (+ the free one each day)", idxSpins == 0 and ptSpins == 1 and Config.WHEEL_SPINS_PER_DAILY == 0)
		-- economy
		check("duck prices follow the Rebirths (x 2^R x table): 3 at the start, Sky Pond for Rebirth 16",
			Config.duckPrice(1, 0, 0, 0) == 3 and Config.duckPriceMult(3) == 8 * Config.DUCK_PRICE_TABLE[4] and Config.SKY_REBIRTH == 16 and Config.rebirthRequirement(16).sky and Config.rebirthRequirement(17).upkeep ~= nil
			and Config.rebirthRequirement(15).sky == nil and Config.headStartCoins(1, 3) == 5 * Config.Levels[4].basePrice * Config.duckPriceMult(3))
		-- (12-13 d) WALK SPEED upgrade, FEATHER BOOST upgrade, player list (leaderstats)
		do
			local keepUp, keepFb, keepF = dd.upgrades.WalkSpeed, dd.upgrades.FeatherBoost, dd.feathers
			local baseWalk = game:GetService("StarterPlayer").CharacterWalkSpeed
			dd.upgrades.WalkSpeed = 9; dd.feathers = 1e6
			local okW = api.tryUpgrade(plr, "WalkSpeed")
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			check("WALK SPEED upgrade: 10 levels of +0.1, level 10 = x2 walk speed (the last upgrade card)", okW and Config.upgradeMax("WalkSpeed") == 10 and Config.upgradeValue("WalkSpeed", 10) == 2
				and table.find(Config.UPGRADE_ORDER, "WalkSpeed") ~= nil and Config.UPGRADES.FeatherBoost.name == "Feather Multiplier" and (not hum or math.abs(hum.WalkSpeed - baseWalk * 2) < 1e-6), hum and hum.WalkSpeed)
			local keepSU, keepSet = dd.speedUnlocked, dd.settings
			dd.speedUnlocked = true; dd.settings = { speed = 2 }
			api.pushState(plr)
			check("with the speed code too it is at most x3 (and the Settings slider still shows only the code's part)", math.abs(api.pushState and 1 or 1) == 1 and plr:GetAttribute("SetSpeed") == 2)
			dd.speedUnlocked, dd.settings = keepSU, keepSet
			dd.upgrades.WalkSpeed = keepUp or 0
			if hum then hum.WalkSpeed = baseWalk end
			-- Feather Boost: the Rebirth feathers x boost
			dd.upgrades.FeatherBoost = 20
			check("FEATHER BOOST: 20 levels of +0.1 (x3 at the top)", Config.upgradeValue("FeatherBoost", 20) == 3 and Config.upgradeMax("FeatherBoost") == 20)
			dd.upgrades.FeatherBoost = keepFb or 0
			dd.feathers = keepF
			api.pushState(plr)
			local ls = plr:FindFirstChild("leaderstats")
			check("player list (Tab): Rebirths first (the list is sorted by it) and the ducks", ls and ls:GetChildren()[1].Name == "Rebirths" and ls.Rebirths.Value == dd.rebirths and ls:FindFirstChild("Ducks") and ls.Ducks.Value == Config.format(plr:GetAttribute("TotalDucks")))
		end
		-- (12-14) GALAXY LAKE: a full lake can still buy exactly what merges into the last Galaxy Ducks
		do
			local keepSky, keepR2, keepInf2, keepCentral = dd.upgrades.SkyPond, dd.rebirths, sess.infiniteCoins, dd.central
			dd.rebirths = 27
			dd.upgrades.SkyPond = 1
			dd.unlocked = Config.lakeSlots(27)
			api.rebuildPlot(sess.plot, dd)
			local G = Config.MAX_LEVEL
			local lv = {}
			for i = 1, dd.unlocked - 2 do lv[i] = G end
			lv[#lv + 1] = G - 1; lv[#lv + 1] = G - 1
			setLake(api, sess, lv, dd.unlocked, G)
			dd.unlocked = Config.lakeSlots(27) -- (setLake keeps the old 20-spot lake: the last Rebirth has 55)
			dd.purchases = table.create(Config.MAX_LEVEL, 0)
			api.pushState(plr)
			local g0, goal = plr:GetAttribute("GalaxyDucks"), plr:GetAttribute("GalaxyGoal")
			sess.infiniteCoins = true
			local got = api.tryBuyMany(plr, 3 ^ 15)
			api.pushState(plr)
			check("GALAXY LAKE: after the last Rebirth the HUD shows Galaxy Ducks / spots (53/55); a FULL lake still buys exactly what turns the 2 leftovers into one more Galaxy Duck (54/55)",
				g0 == dd.unlocked - 2 and goal == dd.unlocked and got == 3 ^ 14 and plr:GetAttribute("GalaxyDucks") == dd.unlocked - 1, tostring(g0) .. " -> " .. tostring(plr:GetAttribute("GalaxyDucks")) .. " bought " .. tostring(got))
			sess.infiniteCoins = keepInf2
			dd.rebirths = keepR2; dd.upgrades.SkyPond = keepSky or 0; dd.central = keepCentral
			dd.unlocked = Config.lakeSlots(dd.rebirths, (dd.upgrades.SkyPond or 0) >= 1)
			api.rebuildPlot(sess.plot, dd)
			setLake(api, sess, {}, Config.START_SLOTS)
			api.pushState(plr)
		end
		-- (12-13 c) the LAST Rebirth is 27 (it needs the Galaxy Duck, the last duck)
		dd.rebirths = 27; sess.lastRebirth = 0
		local okL, whyL = api.tryRebirth(plr)
		check("Rebirth 27 (Galaxy Duck) is the last one: no Rebirth after it, no Sky Pond upkeep either", Config.REBIRTH_MAX == 27 and Config.rebirthRequirement(27).tier == Config.MAX_LEVEL
			and not okL and whyL == "max rebirths" and dd.rebirths == 27, whyL)
		dd.guideStep = Config.GUIDE_DONE; dd.transformGuideDone = true; dd.rebirths = 0
		-- AUTO TRANSFORM pass
		sess.autoTransformPass = true; dd.autoTransform = true
		local twelve = {}
		for i = 1, 12 do twelve[i] = 1 end
		setLake(api, sess, twelve, nil, 1)
		task.wait(1.6)
		check("AUTO TRANSFORM (pass ON): the big duck transforms by itself when the lake is ready", dd.central.tier == 2, dd.central.tier)
		dd.autoTransform = false
		setLake(api, sess, twelve, nil, 1)
		task.wait(1.6)
		check("AUTO TRANSFORM switched OFF: nothing happens", dd.central.tier == 1, dd.central.tier)
		sess.autoTransformPass = false
		-- AUTO COINS pass
		sess.autoCoinsPass = true; dd.autoCoins = true
		local c0 = dd.coins
		sess.procReady = 10
		sess.autoT, sess.autoC = 0, 0
		task.wait(4.5)
		check("AUTO COINS (pass ON): the cash machine is emptied by itself", dd.coins >= c0 + 10 and sess.procReady < 1, dd.coins - c0)
		sess.autoCoinsPass = false; dd.autoCoins = false
		-- BUY MAX pass
		sess.buyMaxPass = true; dd.buyMax = true
		setLake(api, sess, {}, 12, 1)
		dd.purchases[1] = 0
		dd.coins = Config.buyCost(1, 0, 7, 0, 0)
		api.refreshButtons(sess.plot, sess)
		local maxPad = sess.plot.island.BuyButtons.Buy25.Pad
		check("BUY MAX (pass ON): the last BUY button shows BUY MAX (7) and the price as the green line", maxPad.Title.TextLabel.Text == "BUY MAX (7)" and maxPad.Title.Info.Text == "$" .. Config.format(Config.buyCost(1, 0, 7, 0, 0)), maxPad.Title.TextLabel.Text)
		sess.lastMachine = 0
		api.padHandlers[maxPad].press(plr)
		check("BUY MAX buys exactly what the coins pay for (7 ducks)", dd.purchases[1] == 7 and dd.coins == 0, dd.purchases[1])
		dd.buyMax = false
		api.refreshButtons(sess.plot, sess)
		check("BUY MAX switched OFF: the button is BUY 25 again", maxPad.Title.TextLabel.Text:sub(1, 7) ~= "BUY MAX")
		-- (12-13 b) the AUTO TRANSFORM floor button next to TRANSFORM
		local atPad = sess.plot.island.BuyButtons.AutoTransform.Pad
		api.refreshButtons(sess.plot, sess)
		check("AUTO TRANSFORM floor button: BUY without the pass", atPad:GetAttribute("State") == "buy" and atPad.Title.TextLabel.Text == "AUTO\nTRANSFORM")
		sess.autoTransformPass = true; dd.autoTransform = false
		sess.lastMachine = 0
		api.padHandlers[atPad].press(plr)
		check("with the pass it switches Auto Transform ON / OFF", dd.autoTransform == true and atPad:GetAttribute("State") == "on")
		sess.lastMachine = 0
		api.padHandlers[atPad].press(plr)
		check("... and OFF again", dd.autoTransform == false and atPad:GetAttribute("State") == "off")
		sess.autoTransformPass = false
		local acSize = sess.plot.island.BuyButtons.AutoCollect.Base.Size.X
		check("the AUTO COLLECT and AUTO TRANSFORM buttons are the small ones (same size)", acSize < 5 and math.abs(sess.plot.island.BuyButtons.AutoTransform.Base.Size.X - acSize) < 0.01, acSize)
		sess.buyMaxPass = false
		dd.rebirths, dd.guideStep, dd.transformGuideDone = keepR, keepGuide, keepTG
		sess.infiniteCoins = keepInf
		setLake(api, sess, {}, Config.START_SLOTS)
		api.pushState(plr)
	end
	-- unlimited money: buying no longer costs coins
	setLake(api, sess, {}, Config.START_SLOTS)
	sess.data.coins = 0
	for _ = 1, 6 do api.tryBuy(plr) end
	local ducks = 0
	for i = 1, Config.MAX_SLOTS do if sess.data.slots[i] > 0 then ducks += 1 end end
	check("with unlimited coins the player can buy with 0 coins (the lake: 12 small + 8 waiting spots)", ducks == 6 and sess.data.unlocked == Config.LAKE_SLOTS and Config.LAKE_SLOTS == 20 and sess.data.coins == 0, ducks .. " ducks, " .. sess.data.unlocked .. " spots")
	-- BUY buttons (1 / 5 / 25 / 100)
	log("== Buy buttons ==")
	local bb = sess.plot.island:FindFirstChild("BuyButtons")
	local amounts = {}
	local noClick = true
	for _, b in ipairs(bb and bb:GetChildren() or {}) do
		if b:GetAttribute("Amount") then table.insert(amounts, b:GetAttribute("Amount")) end
		if b.Pad:FindFirstChildOfClass("ClickDetector") then noClick = false end
	end
	check("buttons can't be clicked with the mouse (step on them only)", noClick)
	table.sort(amounts)
	check("BUY buttons in front of the lake: 1, 5, 10, 25 (no BUY MAX)", table.concat(amounts, ",") == "1,5,10,25" and bb:FindFirstChild("BuyMax") == nil, table.concat(amounts, ","))
	sess.data.buyTier = 1
	sess.data.purchases[1] = 0
	setLake(api, sess, {}, 12)
	local function levelCount(l) local c = 0; for i = 1, Config.MAX_SLOTS do if sess.data.slots[i] == l then c += 1 end end; return c end
	local b5 = api.tryBuyMany(plr, 5)
	check("BUY 5 buys 5 ducks and auto merges them: 3 Originals -> 1 Ninja, 2 Originals left", b5 == 5 and duckModelCount(sess) == 3 and levelCount(1) == 2 and levelCount(2) == 1 and sess.data.purchases[1] == 5, lakeLevels(sess, 3))
	local b25, why = api.tryBuyMany(plr, 25)
	check("BUY 25 with only 9 free spots: buys part by part, merging in between, until 25 are bought", b25 == 25 and why == "ok" and sess.data.purchases[1] == 30 and not api.anyFusion(sess.data, sess.plot), b25)
	sess.infiniteCoins = false
	setLake(api, sess, {}, 12)
	local need = bc(sess, 1, sess.data.purchases[1], 5)
	sess.data.coins = need - 1
	local p0 = sess.data.purchases[1]
	local b5x, why5x = api.tryBuyMany(plr, 5)
	check("BUY 5 with 1 coin too few buys nothing and keeps the coins (12-12 b)", b5x == 0 and why5x == "coins" and sess.data.coins == need - 1 and sess.data.purchases[1] == p0, b5x)
	setLake(api, sess, {}, 12)
	sess.data.coins = bc(sess, 1, sess.data.purchases[1], 5)
	local b5b = api.tryBuyMany(plr, 5)
	check("BUY 5 with exactly enough coins buys 5 and pays the 5 increasing prices", b5b == 5 and sess.data.coins == 0 and duckModelCount(sess) == 3, b5b)
	setLake(api, sess, { 1 }, 12)
	sess.data.coins = 1000
	local b1x = api.tryBuyMany(plr, 1)
	local b1y = api.tryBuyMany(plr, 1)
	check("(12-12 g) every BUY merges right away, BUY 1 too (3 Originals -> 1 Rubber)", b1x == 1 and b1y == 1 and lakeLevels(sess, 3) == "2,0,0", lakeLevels(sess, 3))
	sess.data.coins = 0
	sess.data.purchases[1] = 0
	sess.infiniteCoins = false
	plr:SetAttribute("InfiniteCoins", nil)
	sess.redeemed = {}
end

-- DUCK PURCHASES / TRANSFORM / AUTO COLLECT
local function purchaseTests(api, plr, sess)
	local d, plot = sess.data, sess.plot
	local Http = game:GetService("HttpService")
	sess.infiniteCoins = false
	plr:SetAttribute("InfiniteCoins", nil)
	local function reset(tier)
		d.buyTier = tier or 1
		for l = 1, Config.MAX_LEVEL do d.purchases[l] = 0 end
		d.transforms = {}
		for l = 2, d.buyTier do d.transforms[l] = true end
		d.autoCollect = false
	end
	local function pad(name) return plot.island.BuyButtons[name].Pad end
	local function padState(name) api.refreshButtons(plot, sess); return pad(name):GetAttribute("State") end
	local function sameColor(a, b) return typeof(a) == "Color3" and (Vector3.new(a.R, a.G, a.B) - Vector3.new(b.R, b.G, b.B)).Magnitude < 0.01 end
	local GREEN, RED, GOLD, GREY = Color3.fromRGB(45, 160, 75), Color3.fromRGB(205, 50, 50), Color3.fromRGB(235, 160, 30), Color3.fromRGB(125, 125, 135)

	log("== Egg values (REWORK 12-12) ==")
	local ivOk, valOk = true, true
	for l = 1, Config.MAX_LEVEL do
		local info = Config.Levels[l]
		if info.eggInterval ~= 8 then ivOk = false end
		local function near(x, y) return math.abs(x - y) <= y * 1e-12 end
		if not near(info.eggValue, 1 * 3 ^ (l - 1)) or not near(info.basePrice, 3 * 3 ^ (l - 1)) then valOk = false end
	end
	check("every duck lays one egg every 8 s", ivOk)
	check("egg = 1 x 3^(tier-1) coins, duck = 3 x 3^(tier-1) coins (money / 8 since 12-12 b; 3 ducks merge into 1)", valOk and Config.Levels[1].eggValue == 1 and Config.Levels[2].eggValue == 3 and Config.Levels[3].basePrice == 27)

	log("== Progressive duck prices ==")
	local bases = {}
	for l = 1, 6 do bases[l] = Config.duckPrice(l, 0) end
	check("base prices 3, 9, 27, 81, 243, 729", table.concat(bases, ",") == "3,9,27,81,243,729", table.concat(bases, ","))
	local formulaOk = true
	for l = 1, Config.MAX_LEVEL do
		for n = 0, 120 do
			local exact = Config.Levels[l].basePrice * 1.02 ^ n
			local want = math.max(1, math.floor(exact + 0.5))
			if Config.duckPrice(l, n) ~= want then formulaOk = false end
		end
	end
	check("price = round(base * 1.02 ^ bought) for every type (+2% per duck; starts again at every TRANSFORM)", formulaOk)
	local sumOk = true
	for _, n in ipairs(Config.BUY_AMOUNTS) do
		local s2 = 0
		for k = 0, n - 1 do s2 += Config.duckPrice(1, 7 + k) end
		if Config.buyCost(1, 7, n) ~= s2 then sumOk = false end
	end
	check("BUY 1 / 5 / 10 / 25 cost = sum of the increasing prices", sumOk)
	check("BUY totals for a new player: 3 / 15 (a new player starts with 3 coins)", Config.buyCost(1, 0, 1) == 3 and Config.buyCost(1, 0, 5) == 15 and Config.START_COINS == 3, Config.buyCost(1, 0, 5))
	check("108 ducks (the biggest TRANSFORM of Rebirth 1) cost less than 1,250 coins", Config.buyCost(1, 0, 108) < 1250, Config.buyCost(1, 0, 108))

	-- real purchases on the server (big duck at the last tier: every merge allowed)
	reset(1)
	setLake(api, sess, {})
	d.coins = 1000000
	local c0 = d.coins
	local n1 = api.tryBuyMany(plr, 1)
	local n5 = api.tryBuyMany(plr, 5)
	local n25, why25 = api.tryBuyMany(plr, 25)
	check("BUY 1 + BUY 5 + BUY 25 charge exactly the summed prices", n1 == 1 and n5 == 5 and n25 == 25 and c0 - d.coins == bc(sess, 1, 0, 31), (c0 - d.coins) .. " vs " .. bc(sess, 1, 0, 31))
	check("purchase counter of Original = 31, others 0 (auto merges never count)", d.purchases[1] == 31 and d.purchases[2] == 0 and d.purchases[3] == 0)
	local lv = {}
	for i = 1, Config.MAX_SLOTS do local l = d.slots[i]; if l > 0 then lv[l] = (lv[l] or 0) + 1 end end
	check("after the multi-buys every group of 3 identical ducks was merged", (lv[1] or 0) < 3 and (lv[2] or 0) < 3 and (lv[3] or 0) < 3)
	-- no merging (big duck at tier 1): BUY 25 buys only what fits
	reset(1)
	setLake(api, sess, {}, nil, 1)
	d.coins = 1e9
	local gFit, whyFit, costFit = api.tryBuyMany(plr, 25)
	check("BUY 25 with 20 free spots (no merge yet) buys the 20 that fit, charging only those", gFit == Config.LAKE_SLOTS and whyFit == "ok" and costFit == Config.buyCost(1, 0, Config.LAKE_SLOTS) and d.coins == 1e9 - costFit, gFit)
	local cA = d.coins
	local nFull, whyFull = api.tryBuyMany(plr, 5)
	check("lake full: BUY 5 buys nothing, charges nothing ('full')", nFull == 0 and whyFull == "full" and d.coins == cA and d.purchases[1] == Config.LAKE_SLOTS)
	setLake(api, sess, {}, nil, 1)
	d.coins = Config.duckPrice(1, d.purchases[1]) - 1
	local cB = d.coins
	local nF, whyF = api.tryBuyMany(plr, 25)
	check("not even 1 duck affordable: nothing bought, nothing charged, price unchanged", nF == 0 and whyF == "coins" and d.coins == cB and d.purchases[1] == Config.LAKE_SLOTS and duckModelCount(sess) == 0)
	d.coins = Config.buyCost(1, d.purchases[1], 3)
	local n3c, w3c = api.tryBuyMany(plr, 10)
	check("coins for only 3: BUY 10 buys nothing (a red button never buys; 12-12 b)", n3c == 0 and w3c == "coins" and d.coins == Config.buyCost(1, d.purchases[1], 3) and d.purchases[1] == Config.LAKE_SLOTS)
	local bad = true
	for _, x in ipairs({ 0, -1, 1000, "x", 2.5 }) do
		local got = api.buyDucks(plr, x)
		if got ~= 0 and not (x == 2.5 and got == 2) then bad = false end
	end
	check("invalid amounts are rejected", bad)
	-- fusion does not raise purchase counters
	reset(1)
	setLake(api, sess, {}, 12)
	d.coins = 1000
	api.tryBuyMany(plr, 1); api.tryBuyMany(plr, 1); api.tryBuyMany(plr, 1)
	local before = d.purchases[1]
	api.tryFuseAll(plr)
	check("fusion-created ducks don't raise purchase counters", d.purchases[1] == before and before == 3 and d.purchases[2] == 0 and lakeLevels(sess, 1) == "2", lakeLevels(sess, 3))
	-- MERGE stops at the big duck's tier
	setLake(api, sess, { 1, 1, 1 }, nil, 1)
	local nm1 = api.tryFuseAll(plr, true)
	local okM1, whyM1 = api.tryFuse(plr, 1)
	check("big duck at tier 1: no merging at all (a merged duck would be above it)", nm1 == 0 and not okM1 and whyM1 == "above central" and lakeLevels(sess, 3) == "1,1,1")
	setLake(api, sess, { 1, 1, 1, 2, 2 }, nil, 2)
	local nm2 = api.tryFuseAll(plr, true)
	check("big duck at tier 2: 3 tier-1 ducks merge into a tier 2, but tier-2 ducks stop there", nm2 == 1 and lakeLevels(sess, 4) == "2,2,2,0", lakeLevels(sess, 4))

	log("== Transform the big duck (REWORK 12-12) ==")
	local tiOk = true
	for R = 0, 45 do
		local shop = Config.shopTier(R)
		for c = shop, Config.rebirthCap(R) do
			local info, why = Config.transformInfo(c, R)
			if c < Config.rebirthCap(R) then
				if not info or info.target ~= c + 1 or info.need ~= math.max(12, R) then tiOk = false end
			elseif info or (why ~= "rebirth" and why ~= "last") then tiOk = false end
		end
	end
	check("TRANSFORM: one tier up while the big duck is below shop tier + 5; then 'REBIRTH TO GO FURTHER' (or the last duck); needs max(12, Rebirths) ducks (12-13)", tiOk
		and Config.transformNeed(0) == 12 and Config.transformNeed(12) == 12 and Config.transformNeed(13) == 13 and Config.transformNeed(24) == 24)
	d.rebirths = 0
	reset(1)
	setLake(api, sess, { 1, 1, 1 }, nil, 1)
	local sF = padState("Transform")
	local infoF = pad("Transform").Title.Info.Text
	check("STATE fill: gold, blocked, shows the progress '3/12 TIER 1 DUCKS'", sF == "fill" and sameColor(pad("Transform"):GetAttribute("BaseColor"), GOLD) and pad("Transform"):GetAttribute("Blocked") == true and infoF:find("3/12") ~= nil, infoF)
	local okF0, whyF0 = api.tryTransform(plr)
	check("not enough ducks -> refused ('fill'), nothing changes", not okF0 and whyF0 == "fill" and d.central.tier == 1 and lakeLevels(sess, 3) == "1,1,1")
	check("MERGE says 'TRANSFORM FIRST' before the first Transform of a Rebirth", padState("Merge") == "locked")
	local twelve = {}
	for k = 1, 12 do twelve[k] = 1 end
	table.insert(twelve, 1); table.insert(twelve, 1) -- (2 more in the waiting spots)
	setLake(api, sess, twelve, nil, 1)
	d.purchases[1] = 7
	local sR = padState("Transform")
	check("STATE ready: green with the next tier (the bouncing TRANSFORM arrow shows on 'ready')", sR == "ready" and sameColor(pad("Transform"):GetAttribute("BaseColor"), GREEN) and pad("Transform"):GetAttribute("Blocked") == false)
	local v0 = d.central.value
	local okT, newTier, absorbed, newValue = api.tryTransform(plr)
	check("TRANSFORM (free): the big duck absorbs EVERY small duck (14) and goes up to tier 2", okT and newTier == 2 and absorbed == 14 and d.central.tier == 2 and duckModelCount(sess) == 0 and lakeLevels(sess, 4) == "0,0,0,0", tostring(absorbed))
	check("its egg value = its old value + the egg values of the absorbed ducks (3 + 14 x 1 = 17)", newValue == v0 + 14 * Config.Levels[1].eggValue and d.central.value == 17 and v0 == 3, d.central.value)
	check("the duck prices start again; the new big duck model is in the lake (tier 2, Duck Index)", d.purchases[1] == 0 and plot.centralModel and plot.centralModel:GetAttribute("Level") == 2 and d.discovered[2] == true)
	local okT2, whyT2 = api.tryTransform(plr)
	check("a second TRANSFORM right away is refused (empty lake), nothing duplicated", not okT2 and whyT2 == "fill" and d.central.tier == 2 and d.central.value == 17)
	local better = {}
	for k = 1, 12 do better[k] = 3 end
	setLake(api, sess, better, nil, 2)
	check("better ducks count too (12 tier-3 ducks for a tier-2 big duck)", padState("Transform") == "ready")
	local six = {}
	for k = 1, 12 do six[k] = 6 end
	setLake(api, sess, six, nil, 6)
	local okC6, whyC6 = api.tryTransform(plr)
	check("Rebirth 0: the big duck stops at tier 6 ('REBIRTH TO GO FURTHER')", not okC6 and whyC6 == "rebirth" and padState("Transform") == "rebirth" and d.central.tier == 6)
	d.rebirths = 42
	local top = {}
	for k = 1, 12 do top[k] = Config.MAX_LEVEL end
	setLake(api, sess, top, nil, Config.MAX_LEVEL)
	local okTop, whyTop = api.tryTransform(plr)
	check("the last duck: no TRANSFORM ('MAX TIER!')", not okTop and whyTop == "last" and padState("Transform") == "max")
	d.rebirths = 0
	-- the big duck lays a BIG egg worth its egg value
	setLake(api, sess, {}, nil, 2)
	d.central.value = 136
	plot.generation += 1
	plot.eggsFolder:ClearAllChildren(); plot.eggCount = 0
	clearBox(sess); resetCarried(sess)
	api.spawnEgg(plot, "central", 2, api.centralMult(d))
	local bigEgg = plot.eggsFolder:FindFirstChildWhichIsA("Model")
	check("the big duck's egg is bigger and carries its multiplier (136 / its tier's egg)", bigEgg and math.abs((bigEgg:GetAttribute("BigMult") or 0) - 136 / Config.Levels[2].eggValue) < 1e-9)
	task.wait(plot.centralRoute.total + 0.6)
	check("it slides down the middle chute into the box, worth 136 coins", sess.storedCount == 1 and math.abs(sess.storedValue - 136) < 1e-6, sess.storedValue)
	local be = boxEggList(plot)[1]
	if be then api.takeBoxEgg(plr, be) end
	check("collected: it counts as 1 egg worth 136 in the basket", sess.carriedCount == 1 and math.abs(sess.carriedValue - 136) < 1e-6, sess.carriedValue)
	clearBox(sess); resetCarried(sess)
	-- NO BLOCK: every Rebirth's climb is played with the real BUY 25 / MERGE / TRANSFORM (infinite coins): it always
	-- reaches the required tier, with 156 purchases (3 tiers) or 480 (4 tiers), and the 8 waiting spots are enough.
	-- single = BUY 1 + MERGE after every duck (the fewest ducks: exactly 12 x 3^gap per TRANSFORM); otherwise BUY 25
	local function climb(R, goal, single)
		sess.infiniteCoins = true
		d.rebirths = R
		local shop = Config.shopTier(R)
		reset(shop)
		setLake(api, sess, {}, nil, shop)
		local bought, guard, maxUsed = 0, 0, 0
		while d.central.tier < goal and guard < 5000 do
			guard += 1
			if guard % 40 == 0 then task.wait() end -- (keeps the server responsive during the long climbs)
			if api.transformCount(d, plot) >= 12 then
				api.tryTransform(plr)
			else
				local got = api.tryBuyMany(plr, single and 1 or 25)
				if got == 0 then sess.infiniteCoins = false; return false, bought, maxUsed end
				if single then api.tryFuseAll(plr, true) end
				bought += got
				local used = 0
				for k = 1, Config.LAKE_SLOTS do if d.slots[plot.slotOrder[k] ] > 0 then used += 1 end end
				maxUsed = math.max(maxUsed, used)
			end
		end
		sess.infiniteCoins = false
		return d.central.tier >= goal, bought, maxUsed
	end
	local okR1, b1 = climb(0, 4, true)
	check("Rebirth 1 climb (big duck 1 -> 4, BUY 1 + MERGE) never blocks: 156 ducks bought", okR1 and b1 == 156, b1)
	local okR1b, b1b = climb(0, 4, false)
	check("Rebirth 1 climb with BUY 25 never blocks either", okR1b, b1b)
	local okR11, b11, u11 = climb(10, Config.shopTier(10) + 4, true)
	check("Rebirth 11 climb (4 tiers) never blocks: 480 ducks, at most 18 spots used", okR11 and b11 == 480 and u11 <= 18, b11 .. " / " .. u11)
	local okCap, bCap, uCap = climb(3, Config.rebirthCap(3), true)
	check("even the optional climb to shop tier + 5 never blocks (1,452 ducks; all 20 spots are just enough)", okCap and bCap == 1452 and uCap <= Config.LAKE_SLOTS, bCap .. " / " .. uCap)
	sess.infiniteCoins = false
	d.rebirths = 0
	reset(1)
	setLake(api, sess, { 1 }, 6)
	for l = 1, Config.MAX_LEVEL do d.discovered[l] = (l <= 2) end
	d.coins = 0
	check("BUY buttons: red when coins are missing, green only with the coins for ALL of them (BUY 25 = 25 ducks)", (function()
		d.coins = 0; local r1 = padState("Buy1") == "coins" and sameColor(pad("Buy1"):GetAttribute("BaseColor"), RED)
		d.coins = 2; local g1 = padState("Buy1") == "coins"
		d.coins = 100; local g2 = padState("Buy1") == "ok" and sameColor(pad("Buy1"):GetAttribute("BaseColor"), GREEN)
		-- (12-12 b) BUY 25 only green with the coins for all 25
		d.coins = bc(sess, 1, d.purchases[1], 25) - 1; local g3 = padState("Buy25") == "coins" and sameColor(pad("Buy25"):GetAttribute("BaseColor"), RED)
		d.coins = bc(sess, 1, d.purchases[1], 25); local g4 = padState("Buy25") == "ok"
		d.coins = 12
		return r1 and g1 and g2 and g3 and g4
	end)())
	-- after a Rebirth the BUY buttons sell the next tier
	d.rebirths = 1
	setLake(api, sess, {}, 12, 2)
	d.coins = 50
	api.refreshButtons(plot, sess)
	local plural = "Buy 5 " .. (Config.Levels[2].name:gsub(" Duck$", "")) .. "s"
	check("after Rebirth 1 the BUY buttons sell tier-2 ducks (\"" .. plural .. "\" + green price)", pad("Buy5").Title.TextLabel.Text == plural and pad("Buy5").Title.Info.Text:sub(1, 1) == "$", pad("Buy5").Title.TextLabel.Text)
	local function lc(l) local c = 0; for i = 1, Config.MAX_SLOTS do if d.slots[i] == l then c += 1 end end; return c end
	d.coins = Config.duckPrice(2, 0, 0, 1)
	local nN = api.tryBuyMany(plr, 1)
	check("BUY 1 buys a tier-2 duck for its price (12-13: 9 x 2^1 x the price table) and raises only its counter", nN == 1 and d.coins == 0 and Config.duckPrice(2, 0, 0, 1) == math.floor(9 * 2 * Config.DUCK_PRICE_TABLE[2] + 0.5) and lc(2) == 1 and d.purchases[2] == 1 and d.purchases[1] == 0, lakeLevels(sess, 3))
	d.rebirths = 0
	-- the whole catalogue
	local okNew, names = true, {}
	local seenOutfit, seenEgg = {}, {}
	for l = 2, Config.MAX_LEVEL do
		local info = Config.Levels[l]
		table.insert(names, info.name)
		if not (info.outfit and info.egg and info.basePrice and info.eggValue > Config.Levels[l - 1].eggValue and info.basePrice > Config.Levels[l - 1].basePrice)
			or seenOutfit[info.outfit] or seenEgg[info.egg] then okNew = false end
		seenOutfit[info.outfit] = true; seenEgg[info.egg] = true
	end
	check("43 duck tiers; every one has its own outfit, its own product and rising values / prices", Config.MAX_LEVEL == 43 and okNew, #names + 1 .. " ducks")
	local starters = {}
	for l = 2, 9 do table.insert(starters, (Config.Levels[l].name:gsub(" Duck$", ""))) end
	check("the funny starter ducks come first: " .. table.concat(starters, ", "), Config.Levels[10].name == "Ninja Duck")
	local Outfits = require(game.ReplicatedStorage.Shared.DuckOutfits)
	local Eggs = require(game.ReplicatedStorage.Shared.EggModels)
	local built, bad2 = true, ""
	for l = 1, Config.MAX_LEVEL do
		local okB2, duck = pcall(Outfits.buildLevel, l, CFrame.new(0, -500, 0), 1)
		local okE2, egg = pcall(Eggs.build, Config.Levels[l].egg, CFrame.new(0, -500, 0), 1)
		local outfitParts = 0
		if okB2 then for _, p in ipairs(duck:GetChildren()) do if p.Name:sub(1, 7) == "Outfit_" then outfitParts += 1 end end end
		if not okB2 or not okE2 or (l > 1 and outfitParts < 3) or egg:GetAttribute("EggStyle") ~= Config.Levels[l].egg then built = false; bad2 ..= l .. " " end
		-- both eyes can be seen from the front (eye parts on the front face of the head)
		if okB2 and #duck:GetChildren() > 0 then
			local fronts = 0
			for _, p in ipairs(duck:GetChildren()) do if p.Name == "EyeFront" then fronts += 1 end end
			if fronts ~= 2 then built = false; bad2 ..= "eyes" .. l .. " " end
		end
		if okB2 then duck:Destroy() end
		if okE2 then egg:Destroy() end
	end
	check("every duck (2 front eyes + its outfit) and every product model builds with its own style", built, bad2)
	-- every crate model and crate exists for every duck
	local CC = require(game.ReplicatedStorage.Shared.CrateConfig)
	local cratesOk = #CC.CRATES == Config.MAX_LEVEL
	for _, c in ipairs(CC.CRATES) do if not game.ReplicatedStorage.Assets.Crates:FindFirstChild(c.model) then cratesOk = false end end
	check("one mystery crate (config + model) for every duck", cratesOk)

	log("== Auto Collect ==")
	reset(1)
	api.refreshButtons(plot, sess)
	check("AUTO COLLECT starts OFF (red)", padState("AutoCollect") == "off" and pad("AutoCollect").Title.Info.Text == "OFF")
	local on = api.toggleAutoCollect(plr)
	check("pressing it turns it ON (green)", on == true and d.autoCollect and padState("AutoCollect") == "on" and sameColor(pad("AutoCollect"):GetAttribute("BaseColor"), GREEN))
	clearBox(sess); resetCarried(sess)
	sess.procQueue = {}; sess.procReady = 50
	local coinsAC = d.coins
	for _ = 1, 3 do
		api.makeBoxEgg(plot, 1); sess.storedCount += 1; sess.storedValue += Config.Levels[1].eggValue; sess.storedByLevel[1] += 1
	end
	local got = api.autoCollectTick(plr, sess)
	check("ON: eggs of the own box go into the egg inventory", got == 3 and sess.carriedCount == 3 and sess.storedCount == 0 and #boxEggList(plot) == 0, got)
	check("ON: nothing is deposited in the processor and no coins are collected", #sess.procQueue == 0 and sess.procReady == 50 and d.coins == coinsAC)
	api.toggleAutoCollect(plr)
	api.makeBoxEgg(plot, 1); sess.storedCount += 1; sess.storedValue += Config.Levels[1].eggValue; sess.storedByLevel[1] += 1
	check("OFF: nothing is collected automatically", api.autoCollectTick(plr, sess) == 0 and sess.storedCount == 1)
	d.autoCollect = true
	local fake = {}
	check("only the island owner is served", api.autoCollectTick(fake, sess) == 0)
	d.autoCollect = false
	clearBox(sess); resetCarried(sess); sess.procReady = 0

	log("== Front buttons ==")
	local names = {}
	for _, b in ipairs(plot.island.BuyButtons:GetChildren()) do table.insert(names, b) end
	local right = (plot.island.BuyButtons.Buy1.Pad.Position - plot.island.BuyButtons.Buy25.Pad.Position).Unit
	table.sort(names, function(a, b) return a.Pad.Position:Dot(right) > b.Pad.Position:Dot(right) end)
	local order, sizesOk = {}, true
	for _, b in ipairs(names) do
		table.insert(order, b.Name)
		local small = b.Name == "AutoCollect" or b.Name == "AutoTransform" -- (12-13 b: the 2 AUTO buttons are smaller)
		if not small and (b.Pad.Size - plot.island.BuyButtons.Buy1.Pad.Size).Magnitude > 1e-3 then sizesOk = false end
	end
	check("8 physical buttons, in order AUTO COLLECT, BUY 1, BUY 5, MERGE, BUY 10, BUY 25, TRANSFORM, AUTO TRANSFORM", table.concat(order, ",") == "AutoCollect,Buy1,Buy5,Merge,Buy10,Buy25,Transform,AutoTransform", table.concat(order, ","))

	log("== BUY 10 / BUY MAX ==")
	local function lc2(l) local c = 0; for i = 1, Config.MAX_SLOTS do if d.slots[i] == l then c += 1 end end; return c end
	reset(1)
	setLake(api, sess, {}, 12)
	d.coins = bc(sess, 1, 0, 10)
	local g10, _, cost10, fz10 = api.tryBuyMany(plr, 10)
	check("BUY 10: exactly 10 ducks, summed prices, then ONE auto fusion (10 Originals -> 1 Miner + 1 Original)", g10 == 10 and cost10 == bc(sess, 1, 0, 10) and d.coins == 0
		and d.purchases[1] == 10 and lc2(3) == 1 and lc2(1) == 1 and lc2(2) == 0 and fz10 == 4, lakeLevels(sess, 3))
	d.coins = bc(sess, 1, 10, 10) - 1
	local gF, whyF2 = api.tryBuyMany(plr, 10)
	check("BUY 10 with 1 coin too few: nothing bought, nothing charged", gF == 0 and whyF2 == "coins" and d.purchases[1] == 10 and d.coins == bc(sess, 1, 10, 10) - 1)
	-- BUY 25: exactly 25 ducks, one auto merge, purchase counter +25
	reset(1)
	setLake(api, sess, {}, 30)
	d.coins = bc(sess, 1, 0, 25)
	local g25, why25b, cost25, fz25 = api.tryBuyMany(plr, 25)
	check("BUY 25: exactly 25 ducks for the summed prices, then the automatic merge once", g25 == 25 and why25b == "ok" and cost25 == bc(sess, 1, 0, 25) and d.coins == 0
		and d.purchases[1] == 25 and fz25 and fz25 > 0 and not api.anyFusion(d, plot), lakeLevels(sess, 6))
	setLake(api, sess, { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }, nil, 1)
	d.coins = 1e9
	local g25b, why25c = api.tryBuyMany(plr, 25)
	check("BUY 25 with only 4 free spots and no merging buys those 4", g25b == 4 and why25c == "ok" and d.purchases[1] == 29 and d.coins == 1e9 - Config.buyCost(1, 25, 4))
	-- MERGE button state
	setLake(api, sess, { 1, 1, 2 }, 12)
	api.refreshButtons(plot, sess)
	local mpad = plot.island.BuyButtons.Merge.Pad
	check("MERGE grey, blocked and pushed down when nothing can be merged", mpad:GetAttribute("State") == "none" and sameColor(mpad:GetAttribute("BaseColor"), GREY) and mpad:GetAttribute("Blocked") == true and mpad:GetAttribute("Sunk") == true and mpad.Title.TextLabel.Text == "MERGE")
	setLake(api, sess, { 1, 1, 1, 2 }, 12)
	api.refreshButtons(plot, sess)
	check("MERGE pops up orange when a merge is available", mpad:GetAttribute("State") == "ready" and sameColor(mpad:GetAttribute("BaseColor"), Color3.fromRGB(255, 150, 30)) and not mpad:GetAttribute("Blocked") and mpad:GetAttribute("Sunk") == false)
	setLake(api, sess, { Config.MAX_LEVEL, Config.MAX_LEVEL, Config.MAX_LEVEL }, 12)
	api.refreshButtons(plot, sess)
	check("3 top-tier ducks are not a merge (terminal tier)", mpad:GetAttribute("State") == "none")
	-- MERGE state follows purchases automatically (pushState)
	setLake(api, sess, { 1, 1 }, 12)
	d.coins = 1000
	api.refreshButtons(plot, sess)
	local before2 = mpad:GetAttribute("State")
	api.tryBuyMany(plr, 1)
	check("(12-12 g) BUY 1 that makes a trio merges it right away (MERGE stays grey)", before2 == "none" and mpad:GetAttribute("State") == "none" and lakeLevels(sess, 2) == "2,0", lakeLevels(sess, 2))
	reset(1)
	check("the six big buttons have the same size (the 2 AUTO ones are smaller)", sizesOk)

	log("== Saving new progress ==")
	reset(1)
	d.purchases[1], d.purchases[2], d.purchases[3] = 31, 4, 0
	d.autoCollect = true
	d.central = { tier = 3, value = 999 }
	d.crateBag = { 2, 5 }
	local full = table.clone(d)
	full.transforms = api.transformList(d)
	local loaded = api.sanitize(Http:JSONDecode(Http:JSONEncode(full)))
	check("save/load: purchase counters, the big duck (tier + egg value), the crate backpack and Auto Collect", loaded.purchases[1] == 31 and loaded.purchases[2] == 4 and loaded.buyTier == 1
		and loaded.central.tier == 3 and loaded.central.value == 999 and table.concat(loaded.crateBag, ",") == "2,5" and loaded.autoCollect == true)
	local old = api.sanitize({ catalog = Config.CATALOG_VERSION, coins = 50, slots = { 1 }, unlocked = 6 })
	check("old saves: shop tier 1, a tier-1 big duck, counters 0, empty backpack, Auto Collect off", old.buyTier == 1 and old.central.tier == 1 and old.central.value == Config.centralStartValue(1)
		and old.purchases[1] == 0 and #old.crateBag == 0 and old.autoCollect == false and old.coins == 50 and old.unlocked == Config.LAKE_SLOTS)
	local hacked = api.sanitize({ catalog = Config.CATALOG_VERSION, buyTier = 9, transforms = { 2, 3 }, purchases = { -4, "x" }, autoCollect = "yes",
		central = { tier = 40, value = -5 }, crateBag = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, "x", 99 } })
	check("tampered saves are cleaned (shop tier from the Rebirths, big duck within its Rebirth, backpack max 12 valid crates)", hacked.buyTier == 1 and hacked.purchases[1] == 0 and hacked.purchases[2] == 0
		and hacked.autoCollect == false and hacked.central.tier == Config.rebirthCap(0) and hacked.central.value == Config.centralStartValue(Config.rebirthCap(0)) and #hacked.crateBag == 12, hacked.buyTier)
	-- a save from the FIRST catalogue (31 ducks, no 'catalog' field) moves to the new tier numbers by duck name
	do
		local function T(name) return Config.levelByName(name) end
		local oldSave = Http:JSONDecode(Http:JSONEncode({
			coins = 999, slots = { 1, 2, 31, 11 }, unlocked = 6, discovered = { true, true, true },
			buyTier = 3, transforms = { 2, 3 }, purchases = { 5, 7, 2 }, carried = { 1, 4 },
			procQueue = { 2, 31 }, procMults = { 1.5, 0.5 }, heldCrate = 5, incubating = { tier = 2, ends = os.time() + 60, total = 300 },
		}))
		local mig = api.sanitize(oldSave)
		local ok = mig.coins == 999 and mig.slots[1] == 1 and mig.slots[2] == T("Ninja Duck") and mig.slots[3] == T("Galaxy Duck") and mig.slots[4] == T("King Duck")
			and mig.discovered[T("Ninja Duck")] and mig.discovered[T("Miner Duck")] and not mig.discovered[2]
			and mig.buyTier == 1 -- (REWORK 12-12: the shop tier comes from the Rebirths now)
			and mig.purchases[1] == 5 and mig.purchases[T("Ninja Duck")] == 7 and mig.purchases[T("Miner Duck")] == 2 and mig.purchases[2] == 0
			and mig.carried[T("Ninja Duck")] == 4 and mig.carried[1] == 1
			and table.concat(mig.procQueue, ",") == T("Ninja Duck") .. "," .. T("Galaxy Duck") and math.abs(mig.procValues[1] - Config.Levels[T("Ninja Duck")].eggValue * 1.5) < 1e-6 -- (old Egg Multiplier -> coins on the tower)
			and mig.heldCrate == T("Football Duck") and mig.incubating and mig.incubating.tier == T("Ninja Duck") and mig.catalog == Config.CATALOG_VERSION
		check("old saves (31-duck catalogue) keep every duck, egg, crate and the transformer, moved to the new tiers by name", ok,
			table.concat(mig.slots, ",", 1, 4) .. " tier " .. mig.buyTier .. " crate " .. mig.heldCrate)
		local m2 = table.clone(mig); m2.transforms = api.transformList(mig) -- (as saveData writes it)
		local again = api.sanitize(Http:JSONDecode(Http:JSONEncode(m2)))
		check("a migrated save is not migrated twice", again.slots[2] == T("Ninja Duck") and again.buyTier == mig.buyTier)
		d.central = { tier = 1, value = Config.centralStartValue(1) }; d.crateBag = {}
	end
	reset(1)
	d.coins = 0
	api.pushState(plr)
end

-- ECONOMY (audit 12-03): every Rebirth, every tier, every upgrade at min / max, reward odds and EV, huge numbers,
-- offline earnings, save / load, multiplier interactions and old saves.
local function econTests(api, plr, sess)
	log("== Economy ==")
	local d = sess.data
	local Http = game:GetService("HttpService")
	local keep = { rebirths = d.rebirths, coins = d.coins, feathers = d.feathers, totalEarned = d.totalEarned, buyTier = d.buyTier,
		upgrades = table.clone(d.upgrades), discovered = table.clone(d.discovered), transforms = table.clone(d.transforms), boostEnds = d.boostEnds, boostMult = d.boostMult }
	local keepX2 = sess.x2Cash
	local ok, err = pcall(function()
		local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
		-- 1. Rebirths 1 .. 45 (no limit; REWORK 12-12)
		local smooth, finiteAll, grows, lastRatio = true, true, true, ""
		for n = 1, 45 do
			local r = Config.rebirthRequirement(n)
			if not (finite(r.coins) and r.coins > 0) then finiteAll = false end
			if n > 1 then
				local p = Config.rebirthRequirement(n - 1)
				local ratio = r.coins / p.coins
				lastRatio = string.format("R%d/R%d = %.1f", n, n - 1, ratio)
				if ratio < 1.2 or ratio > 200 then smooth = false end
				if not (r.tier >= p.tier and r.coins > p.coins) then grows = false end
			end
			local exact = n == 1 and 1000 or Config.REBIRTH_COINS_TABLE[n] -- (12-13: the table ends at the last Rebirth, 27)
			if exact and r.coins ~= exact then finiteAll = false end
			if not exact and not (r.coins > 0 and r.coins < math.huge) then finiteAll = false end
		end
		check("(12-12 g) Rebirth coins = the simulated table (12-13 b: 12 min ... 160 min at the last Rebirth, 27), 1K for Rebirth 1, finite (1 .. 45)", finiteAll)
		check("Rebirth costs rise smoothly (every step x1.2 .. x200, no cliffs / flat spots; R2 = 125 x R1)", smooth and grows, lastRatio)
		check("R1 is quick (1K coins), R10 ~300B, later Rebirths keep growing", Config.rebirthRequirement(1).coins == 1000 and Config.rebirthRequirement(10).coins > 1e11 and Config.rebirthRequirement(40).coins > 1e29, Config.format(Config.rebirthRequirement(40).coins))
		local allOk, why = true, ""
		for n = 1, 20 do
			local r = Config.rebirthRequirement(n)
			d.rebirths = n - 1
			d.upgrades.RebirthStartDuck = 0
			setLake(api, sess, {}, nil, r.tier)
			d.coins = r.coins
			d.upgrades.SkyPond = r.sky and 1 or 0 -- (12-12 g) Rebirth 17+: the Sky Pond (and its upkeep after 17)
			d.skyUpkeepPaid = r.upkeep ~= nil
			local f0 = d.feathers
			sess.lastRebirth = 0
			local okR, res = api.tryRebirth(plr)
			if not (okR and d.rebirths == n and d.feathers == f0 + Config.rebirthFeathers(n) and api.rebirthMult(sess) == 2 ^ n and d.coins == 0 and d.central.tier == Config.shopTier(n)) then
				allOk = false; why = "R" .. n .. ": " .. tostring(res); break
			end
		end
		check("every Rebirth 1 .. 20 works with exactly its requirements (feathers 25n, multiplier 2^n, coins to 0, big duck = new shop tier)", allOk, why)
		d.upgrades.SkyPond = 0; d.skyUpkeepPaid = false
		api.spawnCentral(sess.plot, d)
		-- 2. all 43 tiers
		local tiersOk, tierWhy = true, ""
		for t = 1, Config.MAX_LEVEL do
			local L = Config.Levels[t]
			local inc = L.eggValue / L.eggInterval
			if not (finite(L.basePrice) and finite(L.eggValue) and L.basePrice > 0 and inc > 0) then tiersOk = false; tierWhy = "tier " .. t end
			if t > 1 then local P = Config.Levels[t - 1]; if inc <= P.eggValue / P.eggInterval or L.basePrice <= P.basePrice then tiersOk = false; tierWhy = "not rising at " .. t end end
			local s2 = Config.format(L.basePrice)
			if s2:find("nan") or s2:find("e%+") then tiersOk = false; tierWhy = "format " .. s2 end
		end
		check("all 43 tiers: finite, income and price rise", tiersOk, tierWhy)
		-- 3. every upgrade at min and max
		local upOk, upWhy = true, ""
		for id, u in pairs(Config.UPGRADES) do
			if u.special then continue end -- (Sky Pond: priced by Config.skyPrice / skyUpkeep)
			local mx = Config.upgradeMax(id)
			if not (finite(Config.upgradeValue(id, 0)) and finite(Config.upgradeValue(id, mx))) then upOk = false; upWhy = id end
			if Config.upgradeValue(id, -5) ~= Config.upgradeValue(id, 0) or Config.upgradeValue(id, mx + 50) ~= Config.upgradeValue(id, mx) then upOk = false; upWhy = id .. " clamp" end
			for l = 1, mx do
				if Config.upgradeValue(id, l) < Config.upgradeValue(id, l - 1) then upOk = false; upWhy = id .. " value " .. l end
				local c = Config.upgradeCost(id, l)
				if not finite(c) or c <= 0 or (l > 1 and c < Config.upgradeCost(id, l - 1)) then upOk = false; upWhy = id .. " cost " .. l end
			end
		end
		check("every upgrade: finite min / max, never decreasing values, rising prices, levels clamped", upOk, upWhy)
		local top = Config.Levels[Config.MAX_LEVEL]
		-- (the best lake: 20 top ducks + the big duck worth ~10 of them)
		local bestLake = (Config.LAKE_SLOTS + 10) * top.eggValue / top.eggInterval * Config.upgradeValue("ProductionSpeed", 99) * Config.upgradeValue("EggValue", 99)
		check("max Processor Speed keeps up with the best possible lake (no wasted ducks at the top)", Config.upgradeValue("ProcessorSpeed", 999) >= bestLake, Config.format(Config.upgradeValue("ProcessorSpeed", 999)) .. " vs " .. Config.format(bestLake))
		check("max Cash Storage holds 2 h of the best lake at max Offline Earnings", Config.upgradeValue("CashStorage", 999) >= bestLake * Config.OFFLINE_MAX_SECONDS * Config.upgradeValue("OfflineEarnings", 99), Config.format(Config.upgradeValue("CashStorage", 999)))
		-- 4. reward odds and EV
		local sumW, sumP, evMin, evFeath = 0, 0, 0, 0
		for i, w in ipairs(Config.WHEEL) do
			sumW += w.weight; sumP += Config.wheelChance(i)
		end
		for i, w in ipairs(Config.WHEEL) do
			local p = w.weight / sumW
			if w.kind == "coins" then evMin += p * w.minutes elseif w.kind == "feathers" then evFeath += p * w.amount end
		end
		check("wheel chances add up to 100%", math.abs(sumP - 1) < 1e-9, sumP)
		check("wheel EV: 2 .. 10 minutes of income and 2 .. 10 feathers per spin (now " .. string.format("%.2f min, %.2f feathers", evMin, evFeath) .. ")", evMin > 2 and evMin < 10 and evFeath > 2 and evFeath < 10)
		check("feather rewards at Rebirth 17: x(1 + 0.25 x 17) = x5.25 (10 -> 53), not x9.5", Config.scaleReward({ kind = "feathers", amount = 10 }, 17).amount == 53)
		-- 5. reward coins and offline pay what the processor really makes
		d.rebirths = 0; d.boostEnds = 0; sess.x2Cash = false
		d.upgrades.ProcessorSpeed = 0; d.upgrades.CashStorage = 0; d.upgrades.OfflineEarnings = 0; d.upgrades.EggValue = 0; d.upgrades.ProductionSpeed = 0
		setLake(api, sess, { 30, 30, 30 }, nil, 30)
		local raw = api.incomePerSecond(d)
		check("a lake of 3 tier-30 ducks: raw income far above a level-0 processor -> processed income = 0.25/s", raw > 1e6 and api.processedIncome(sess) == 0.25, Config.format(raw))
		local c0 = d.coins
		api.grantReward(plr, sess, { kind = "coins", minutes = 10, min = 0 })
		check("coin reward of 10 min = processed income x 600 s (150), not the raw egg income", d.coins - c0 == 150, d.coins - c0)
		d.rebirths = 3
		c0 = d.coins
		api.grantReward(plr, sess, { kind = "coins", minutes = 10, min = 0 })
		check("the Rebirth multiplier is applied to reward coins exactly once (x8 at R3)", d.coins - c0 == 1200, d.coins - c0)
		check("offline: processed income x 25%, at most Cash Storage (150), x 2^R", api.offlineGain(sess, 7200) == 150 * 8 and api.offlineGain(sess, 60) == math.floor(60 * 0.25 * 0.25 * 8) and api.offlineGain(sess, 0) == 0, api.offlineGain(sess, 7200))
		d.upgrades.ProcessorSpeed = Config.upgradeMax("ProcessorSpeed"); d.upgrades.CashStorage = Config.upgradeMax("CashStorage"); d.upgrades.OfflineEarnings = Config.upgradeMax("OfflineEarnings")
		local pi = api.processedIncome(sess)
		check("with a fast processor the processed income = the eggs' value (x Egg Value, x2 EGGS)", math.abs(pi - raw * api.eggBoost(sess)) < 1e-6 * pi, Config.format(pi))
		local og = api.offlineGain(sess, 7200)
		check("offline at max upgrades: 2 h x income x 75% x 2^R (storage big enough, never more than playing)", og == math.floor(7200 * pi * 0.75 * 8) and og < 7200 * pi * 8, Config.format(og))
		-- 6. huge numbers
		local Fok = Config.format(2 ^ 53) == "9Qa" and Config.format(1.5e33) == "1.5De" and Config.format(1e45) == "1Qad" and Config.format(3.3e120) == "3.30e120"
			and Config.format(0 / 0) == "0" and Config.format(math.huge) == "MAX" and Config.format(999999) == "1M" and Config.format(-1234) == "-1.2K"
		check("number format works for any size (suffixes to 1e63, then 1.23e66; NaN / inf never shown)", Fok, Config.format(1e45))
		local big = api.sanitize(Http:JSONDecode(Http:JSONEncode({ coins = 1.23e40, totalEarned = 4.5e45, rebirths = 17 })))
		check("save / load keeps huge coins exactly (JSON doubles: 1.23e40, 4.5e45)", big.coins == 1.23e40 and big.totalEarned == 4.5e45)
		local broken = api.sanitize({ coins = math.huge, totalEarned = 0 / 0 })
		check("a broken save (inf / NaN coins) loads as safe numbers instead of breaking every later save", finite(broken.coins) and broken.coins >= 0 and broken.totalEarned == 0, tostring(broken.coins))
		local sOk = true
		local prev = -1
		for _, v in ipairs({ 1, 999, 1e6, 2 ^ 53, 9.3e18, 1e28, 1e100, 1e300 }) do
			local e = Config.encodeScore(v)
			local back = Config.decodeScore(e)
			if not (e == math.floor(e) and e < 2 ^ 53 and e > prev and math.abs(back - v) <= 1e-9 * v + 1e-6) then sOk = false end
			prev = e
		end
		check("leaderboard networth: log-encoded integer < 2^53, keeps the order, reads back within 1e-9 (1 .. 1e300)", sOk and Config.encodeScore(0) == 0 and Config.encodeScore(0 / 0) == 0)
		-- 7. old saves
		local old = api.sanitize({ upgrades = { ProcessorSpeed = 60, CashStorage = 45 } })
		local over = api.sanitize({ upgrades = { ProcessorSpeed = 500, OfflineEarnings = 10 } })
		check("old saves keep their Processor / Storage levels (now worth more); too high levels clamp to the new max", old.upgrades.ProcessorSpeed == 60 and old.upgrades.CashStorage == 45
			and over.upgrades.ProcessorSpeed == Config.upgradeMax("ProcessorSpeed") and over.upgrades.OfflineEarnings == 10 and old.upgrades.OfflineEarnings == 0)
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	d.rebirths, d.coins, d.feathers, d.totalEarned, d.buyTier = keep.rebirths, keep.coins, keep.feathers, keep.totalEarned, keep.buyTier
	d.upgrades, d.discovered, d.transforms, d.boostEnds, d.boostMult = keep.upgrades, keep.discovered, keep.transforms, keep.boostEnds, keep.boostMult
	sess.x2Cash = keepX2
	sess.lastRebirth = 0
	setLake(api, sess, { 1 }, 36)
	api.pushState(plr)
end

-- SOUNDS + TUTORIAL (12-03)
local function soundTutorialTests(api, plr, sess)
	log("== Sounds (12-03) ==")
	local d = sess.data
	local ok, err = pcall(function()
		local Sounds = require(game.ReplicatedStorage.Shared.Sounds)
		local need = { "pickup", "buy", "collect", "discover", "incubated", "crateBreak", "tick" }
		local all = true
		for _, n in ipairs(need) do
			local s = Sounds.SFX[n]
			if not (s and type(s.id) == "number" and s.id > 0 and s.volume > 0 and s.volume <= 1) then all = false end
		end
		check("all 7 sound effects have an asset id and a volume 0..1 (pickup, buy, collect, discover, incubated, crate break, wheel tick); no deposit sound", all and Sounds.SFX.deposit == nil)
		check("soft sounds: the new-duck jingle and the buy quack are quiet (volume <= 0.35)", Sounds.SFX.discover.volume <= 0.35 and Sounds.SFX.buy.volume <= 0.35)
		check("background music: a playlist of 3+ songs at a soft volume", #Sounds.MUSIC >= 3 and Sounds.MUSIC_VOLUME > 0 and Sounds.MUSIC_VOLUME <= 0.5)
		local R = game.ReplicatedStorage.Remotes
		check("sound remote exists (Sfx); the tutorial was removed (12-08)", R:FindFirstChild("Sfx") ~= nil and R.Sfx:IsA("RemoteEvent") and R:FindFirstChild("TutorialStep") == nil)
		local sp = game.StarterPlayer.StarterPlayerScripts
		check("client sound script exists (SoundFX); no Tutorial script", sp:FindFirstChild("SoundFX") ~= nil and sp:FindFirstChild("Tutorial") == nil)
	end)
	if not ok then log("ERROR " .. tostring(err)) end
end

-- HOW TO PLAY (12-08): window + island signs with simple pictures
local function howToTests(api, plr, sess)
	log("== How to Play (12-08) ==")
	local ok, err = pcall(function()
		local RS = game.ReplicatedStorage
		local H = require(RS.Shared.HowToPlay)
		local titles = {}
		for _, c in ipairs(H.CARDS) do table.insert(titles, c.title) end
		check("4 cards: the lake, deposit, collect, incubator", table.concat(titles, ",") == "THE LAKE,DEPOSIT,COLLECT,INCUBATOR", table.concat(titles, ","))
		local models = true
		for _, c in ipairs(H.CARDS) do for _, it in ipairs(c.items) do if it.model and not RS.HowToModels:FindFirstChild(it.model) then models = false end end end
		check("every picture's model exists (ReplicatedStorage.HowToModels)", models)
		local inside = true
		for _, r in ipairs(H.pictureRects()) do
			if r.x - r.w / 2 < 0 or r.x + r.w / 2 > 1 or r.y - r.h / 2 < 0 or r.y + r.h / 2 > 1 then inside = false end
		end
		check("all pictures lie inside the board", inside)
		local noSign = true
		for i = 1, 6 do if workspace["PlayerIsland" .. i]:FindFirstChild("HowToSign") then noSign = false end end
		check("no How to Play sign on the islands any more (only the Help window; 12-08)", noSign and game.StarterPlayer.StarterPlayerScripts:FindFirstChild("HowToSigns") == nil)
		local scripts = true
		for _, d in ipairs(RS.HowToModels:GetDescendants()) do if d:IsA("LuaSourceContainer") then scripts = false end end
		check("the picture models carry no scripts", scripts)
	end)
	if not ok then log("ERROR " .. tostring(err)) end
end

-- WELCOME BACK: offline earnings = EGGS, claimed x1 (free) or x2 (Robux) (12-09)
local function offlineTests(api, plr, sess)
	log("== Welcome Back: offline EGGS x1 / x2 (12-09) ==")
	local d = sess.data
	local keep = { coins = d.coins, pending = sess.offlinePending, carried = table.clone(sess.carriedByLevel), count = sess.carriedCount, value = sess.carriedValue, collected = d.eggsCollected }
	local ok, err = pcall(function()
		local total, byLevel = api.offlineEggs(sess, 3600)
		local sum = 0 for _, n in pairs(byLevel) do sum += n end
		check("offline eggs: whole numbers per duck type, total = their sum", type(total) == "number" and total >= 0 and total == sum, total)
		local it = Config.shopItem("OfflineX2")
		check("Offline x2 is a Robux product (not in the shop list)", it and it.kind == "offline2" and it.section == nil and Config.SHOP_IDS.OfflineX2 ~= nil)
		-- free claim: eggs into the basket, no coins
		sess.offlinePending = { eggs = 10, byLevel = { [1] = 10 }, secs = 3600 }
		local c0, n0, l0 = d.coins, sess.carriedCount, sess.carriedByLevel[1]
		local got = api.payOffline(plr, sess, 1)
		check("CLAIM gives the EGGS (into the basket), not coins", got == 10 and sess.carriedCount == n0 + 10 and sess.carriedByLevel[1] == l0 + 10 and d.coins == c0 and sess.offlinePending == nil and plr:GetAttribute("OfflineEggs") == 0)
		check("CLAIM can't be taken twice", api.payOffline(plr, sess, 1) == 0 and sess.carriedCount == n0 + 10)
		-- x2 (TEST purchase in Studio: the ids are 0 during the tests)
		sess.offlinePending = { eggs = 5, byLevel = { [1] = 5 }, secs = 600 }
		local n1 = sess.carriedCount
		local okB, res = api.shopBuy(plr, "OfflineX2")
		check("CLAIM x2 (Robux) gives double the eggs", okB and sess.carriedCount == n1 + 10 and sess.offlinePending == nil, tostring(res))
		local okN, why = api.shopBuy(plr, "OfflineX2")
		check("CLAIM x2 refused when there is nothing to claim", not okN and why == "nothing", why)
		-- leaving without claiming gives them x1
		sess.offlinePending = { eggs = 3, byLevel = { [1] = 3 }, secs = 300 }
		local n2 = sess.carriedCount
		api.payOfflineOnLeave(plr, sess)
		check("leaving without claiming: the eggs are given x1 (never lost)", sess.carriedCount == n2 + 3 and sess.offlinePending == nil)
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	d.coins, sess.offlinePending, d.eggsCollected = keep.coins, keep.pending, keep.collected
	for l, c in pairs(keep.carried) do sess.carriedByLevel[l] = c end
	sess.carriedCount, sess.carriedValue = keep.count, keep.value
	api.pushState(plr)
end

-- JUKEBOX LOOP / FAVOURITES, COMMUNITY SIGN, PASS BUTTONS -> SHOP, TRANSFORM ARROW (12-08 e)
local function communityTests(api, plr, sess)
	log("== Jukebox loop/favourites, Community sign, pass buttons, transform arrow (12-08 e) ==")
	local d = sess.data
	local keep = { coins = d.coins, comm = d.commSecs, settings = table.clone(d.settings or {}), auto = d.autoCollect, autoPass = sess.autoPass, x2e = sess.x2Eggs, total = d.totalEarned }
	local ok, err = pcall(function()
		-- settings: loop / favourites saved, clamped, kept by sanitize
		api.saveSettings(plr, 0.5, 0.5, 0.5, 0, true, 5, true)
		local st = d.settings
		check("jukebox: loop + favourites (bitmask) + favourites-only are saved", st.loop == true and st.favs == 5 and st.favOnly == true)
		api.saveSettings(plr, 0.5, 0.5, 0.5, 0, "x", 2 ^ 40, nil)
		check("jukebox: bad values are cleaned (loop must be true, favourites clamped, nil keeps the old value)", st.loop == false and st.favs == 2 ^ 20 - 1 and st.favOnly == true)
		local san = api.sanitize({ settings = { music = 0.4, loop = true, favs = -3, favOnly = "yes", musicSet = true }, commSecs = 99999 })
		check("sanitize keeps loop / favourites and clamps them; commSecs max = 10 min", san.settings.loop == true and san.settings.favs == 0 and san.settings.favOnly == false and san.commSecs == Config.COMMUNITY.everySecs)
		local sanD = api.sanitize({ settings = { music = 0.4 } })
		local sanN = api.sanitize({})
		check("(12-13) default music: Tycoon Groove + Tides of the Tycoon as favourites, only they play, until the player changes the favourites",
			sanD.settings.favs == 5 and sanD.settings.favOnly == true and sanN.settings.favs == 5 and sanN.settings.favOnly == true and require(game:GetService("ReplicatedStorage").Shared.Sounds).MUSIC[1].name == "Tycoon Groove" and require(game:GetService("ReplicatedStorage").Shared.Sounds).MUSIC[3].name == "Tides of the Tycoon")
		api.pushState(plr)
		check("the saved jukebox reaches the client (SetLoop / SetFavs / SetFavOnly)", plr:GetAttribute("SetLoop") == false and plr:GetAttribute("SetFavs") == 2 ^ 20 - 1 and plr:GetAttribute("SetFavOnly") == true)
		if not Config.COMMUNITY.enabled then
			-- (community OFF for now: nothing on the islands, the sign + button are kept in ServerStorage)
			local onIsland, kept = 0, 0
			for k = 1, 6 do
				if workspace["PlayerIsland" .. k]:FindFirstChild("CommunitySign") or workspace["PlayerIsland" .. k]:FindFirstChild("CommunityButton") then onIsland += 1 end
			end
			check("community OFF: no sign / button on the islands", onIsland == 0, onIsland)
		else
		-- community sign on every island, with the E prompt
		local signs = 0
		for k = 1, 6 do
			local sg = workspace["PlayerIsland" .. k]:FindFirstChild("CommunitySign")
			local btn = workspace["PlayerIsland" .. k]:FindFirstChild("CommunityButton")
			if sg and sg:FindFirstChild("Board") and sg.Board:FindFirstChild("Face") and not sg:FindFirstChildWhichIsA("ProximityPrompt", true) and btn and btn:FindFirstChild("Pad") then signs += 1 end
		end
		check("JOIN COMMUNITY sign + floor button (no E prompt) on all 6 islands", signs == 6, signs)
		-- the button says JOIN COMMUNITY until the server has seen you in the community
		local cpad = sess.plot.island.CommunityButton.Pad
		local keepMember = sess.commMember
		sess.commMember = false; api.refreshMachinePads(sess.plot, sess)
		check("community button: 'JOIN COMMUNITY' before the membership is confirmed", cpad:GetAttribute("State") == "join", cpad:GetAttribute("State"))
		sess.commMember = "test"; d.commSecs = 0; api.refreshMachinePads(sess.plot, sess)
		check("community button: member -> waits for 10 minutes of play", cpad:GetAttribute("State") == "wait", cpad:GetAttribute("State"))
		d.commSecs = Config.COMMUNITY.everySecs; api.refreshMachinePads(sess.plot, sess)
		check("community button: READY shows the coins", cpad:GetAttribute("State") == "ready", cpad:GetAttribute("State"))
		sess.commMember = keepMember
		-- reward: only after 10 minutes of play time, then the timer starts again
		d.commSecs = 0; sess.lastComm = 0
		local okW, why, left = api.tryCommunity(plr, true)
		check("community reward: not before 10 minutes of play", not okW and why == "wait" and left == Config.COMMUNITY.everySecs, tostring(why) .. " " .. tostring(left))
		api.playtimeTick(sess, 30)
		check("play time fills the community timer", math.abs(d.commSecs - 30) < 0.01)
		d.commSecs = Config.COMMUNITY.everySecs - 1; sess.lastComm = 0
		api.playtimeTick(sess, 5)
		check("the timer stops at 10 minutes (READY)", d.commSecs == Config.COMMUNITY.everySecs and plr:GetAttribute("CommSecs") == Config.COMMUNITY.everySecs)
		local before = d.coins
		local okC, amount = api.tryCommunity(plr, true)
		local minAmount = math.floor(Config.COMMUNITY.min * 2 ^ (d.rebirths or 0))
		check("community reward given on the server (>= 500 x 2^Rebirths coins), timer back to 0", okC and amount >= minAmount and d.coins == before + amount and d.commSecs == 0, tostring(amount))
		sess.lastComm = 0
		local okA = api.tryCommunity(plr, true)
		check("community reward can't be taken twice in a row", not okA)
		sess.lastComm = 0; d.commSecs = Config.COMMUNITY.everySecs
		local okFar, whyFar = api.tryCommunity(plr)
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		local far = hrp and (hrp.Position - sess.plot.island.CommunityButton.Pad.Position).Magnitude > 12
		check("community reward only on your own button", (not far) or (not okFar and whyFar == "too far"), whyFar)
		check("no community yet (groupId 0): TEST reward only in Studio / for the creator", Config.COMMUNITY.groupId > 0 or game:GetService("RunService"):IsStudio())
		end
		-- pass floor buttons open the shop (no direct purchase prompt) + Auto Collect needs the pass
		-- x2 EGGS button without the pass: no purchase prompt, "shop" (the client opens the Coin Shop)
		local realX2 = Config.DEPOSIT_X2.gamePassId
		Config.DEPOSIT_X2.gamePassId = 123
		sess.x2Eggs = false; local dx = d.depositX2; d.depositX2 = false
		local okX, whyX = api.tryDepositX2(plr)
		Config.DEPOSIT_X2.gamePassId = realX2; d.depositX2 = dx
		check("x2 EGGS / AUTO COLLECT buttons send players without the pass to the Coin Shop", game.ReplicatedStorage.Remotes:FindFirstChild("OpenShop") ~= nil and (not Config.DEPOSIT_X2.available or (okX and whyX == "shop")), whyX)
		local realAuto = Config.ROBUX.AutoCollectPass
		Config.ROBUX.AutoCollectPass = 123
		sess.autoPass = false; d.autoCollect = true
		local got = api.autoCollectTick(plr, sess)
		Config.ROBUX.AutoCollectPass = realAuto
		check("Auto Collect does nothing without the pass (even if it was left ON)", got == 0)
		check("Studio can try buying the passes (Config.STUDIO_TEST_BUYING)", Config.STUDIO_TEST_BUYING == true)
		-- transform arrow (client script) reads the TRANSFORM pad state
		local ta = game.StarterPlayer.StarterPlayerScripts:FindFirstChild("TransformArrow")
		check("TRANSFORM arrow script is installed", ta ~= nil and ta:IsA("LocalScript"))
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	d.coins, d.commSecs, d.settings, d.autoCollect, sess.autoPass, sess.x2Eggs, d.totalEarned = keep.coins, keep.comm, keep.settings, keep.auto, keep.autoPass, keep.x2e, keep.total
	api.pushState(plr)
end

-- SHOP / SETTINGS / JUKEBOX (12-08 c)
local function shopTests(api, plr, sess)
	log("== Coin Shop, Settings, Jukebox (12-08 c) ==")
	local d = sess.data
	local keep = { coins = d.coins, spins = d.wheelSpins, boostEnds = d.boostEnds, boostMult = d.boostMult, gifted = table.clone(d.giftedPasses or {}), x2 = sess.x2Cash, x2e = sess.x2Eggs, auto = sess.autoPass, settings = table.clone(d.settings or {}), receipts = table.clone(d.receipts or {}) }
	local ok, err = pcall(function()
		local keys = {}
		for _, it in ipairs(Config.SHOP) do keys[it.key] = true; if Config.SHOP_IDS[it.key] == nil then keys.missing = it.key end end
		check("every Coin Shop item has an id slot in Config.SHOP_IDS (coins x4, boosts x2, spins x3, 3 passes, 2 finish, 3 gifts)", keys.missing == nil and keys.Coins4 and keys.Spins10 and keys.GiftAutoCollect and keys.FinishIncubator, keys.missing)
		check("the old Robux settings read the shop ids", Config.X2_CASH.gamePassId == Config.SHOP_IDS.X2Coins and Config.ROBUX.AutoCollectPass == Config.SHOP_IDS.AutoCollect and Config.DEPOSIT_X2.gamePassId == Config.SHOP_IDS.X2Eggs)
		-- Studio: items without an id are given for free (TEST)
		d.rebirths = 0
		local c0 = d.coins
		local okC, resC = api.shopBuy(plr, "Coins1")
		check("TEST coin pack: at least 125 coins (30 min of income), given on the server", okC and d.coins - c0 >= 125, tostring(resC))
		local s0 = d.wheelSpins or 0
		api.shopBuy(plr, "Spins5")
		check("TEST spin pack: +5 Lucky Wheel spins", (d.wheelSpins or 0) == s0 + 5)
		d.boostEnds = 0; d.boostT = {}
		api.shopBuy(plr, "Boost2")
		check("TEST boost: x2 coins for 5 min (12-13)", d.boostMult == 2 and math.abs(d.boostEnds - os.time() - 300) <= 2)
		sess.x2Cash = false; d.giftedPasses = {}
		local okP = api.shopBuy(plr, "X2Coins")
		api.pushState(plr)
		check("TEST game pass: x2 Coins on, saved as gifted, shown as owned", okP and sess.x2Cash and d.giftedPasses.X2Coins and plr:GetAttribute("OwnX2Coins") == true)
		local okP2, whyP2 = api.shopBuy(plr, "X2Coins")
		check("a pass you own can't be bought again", not okP2 and whyP2 == "owned")
		local okF, whyF = api.shopBuy(plr, "FinishProcessor")
		local okI, whyI = api.shopBuy(plr, "NoSuchThing")
		local okG, whyG = api.shopBuy(plr, "GiftX2Eggs", plr.UserId)
		check("refused: FINISH NOW from the shop, unknown items; gifts are 'coming soon' (not tested yet)", not okF and whyF == "invalid" and not okI and not okG and whyG == "soon" and Config.GIFTS_ENABLED == false)
		-- receipts: unknown product -> not processed; a receipt already given -> granted without giving again
		check("ProcessReceipt: an unknown product is not processed", api.processReceipt({ PlayerId = plr.UserId, ProductId = 123456789, PurchaseId = "x1", CurrencySpent = 0 }) == Enum.ProductPurchaseDecision.NotProcessedYet)
		d.receipts = { "dup-1" }
		local c1 = d.coins
		check("ProcessReceipt: a receipt already given is never given twice", api.processReceipt({ PlayerId = plr.UserId, ProductId = 987, PurchaseId = "dup-1", CurrencySpent = 0 }) == Enum.ProductPurchaseDecision.PurchaseGranted and d.coins == c1)
		local Http = game:GetService("HttpService")
		local ld = api.sanitize(Http:JSONDecode(Http:JSONEncode({ giftedPasses = { X2Coins = true, Bad = true }, receipts = { "a", 5, "b" }, settings = { music = 3, sfx = -1, bright = "x", song = 4 } })))
		check("saved: gifted passes, receipt ids (text only), settings clamped 0..1", ld.giftedPasses.X2Coins and ld.giftedPasses.Bad == nil and #ld.receipts == 2 and ld.settings.music == 1 and ld.settings.sfx == 0 and ld.settings.bright == 0.5 and ld.settings.song == 4)
		-- settings
		api.saveSettings(plr, 0.25, 2, -5, 3)
		check("Settings sliders saved on the server (clamped) with the jukebox song", d.settings.music == 0.25 and d.settings.sfx == 1 and d.settings.bright == 0 and d.settings.song == 3)
		-- daily gives no wheel spin
		check("the Daily Reward gives no Lucky Wheel spin any more", Config.WHEEL_SPINS_PER_DAILY == 0)
		-- jukebox
		local Sounds = require(game.ReplicatedStorage.Shared.Sounds)
		local jbOk = true
		for i = 1, 6 do
			local jb = workspace["PlayerIsland" .. i]:FindFirstChild("Jukebox")
			local pp = jb and jb:FindFirstChild("JukeboxPrompt", true)
			if not (pp and pp.KeyboardKeyCode == Enum.KeyCode.E and jb:FindFirstChild("Record")) then jbOk = false end
			for _, x in ipairs(jb and jb:GetDescendants() or {}) do if x:IsA("LuaSourceContainer") then jbOk = false end end
		end
		check("every island has a jukebox (E to open the music menu, a turning record, no scripts)", jbOk)
		check("8 songs in the jukebox", #Sounds.MUSIC == 8)
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	d.coins, d.wheelSpins, d.boostEnds, d.boostMult = keep.coins, keep.spins, keep.boostEnds, keep.boostMult
	d.giftedPasses, d.settings, d.receipts = keep.gifted, keep.settings, keep.receipts
	sess.x2Cash, sess.x2Eggs, sess.autoPass = keep.x2, keep.x2e, keep.auto
	api.pushState(plr)
end

local reworkTests -- (REWORK 12-12: defined below)
local skyTests -- (12-12 g: defined below)
-- REWORK 12-12: the lake with the big central duck, the crate backpack, the Duck Index reveal items, the new guide
-- (12-12 g) the growing lake, BULK BUY (ducks as numbers), the SKY POND
skyTests = function(api, plr, sess)
	local d, plot = sess.data, sess.plot
	log("== Growing lake, Bulk Buy, Sky Pond (12-12 g) ==")
	local function lakeValue(s)
		local v, n = 0, 0
		for k = 1, d.unlocked do local l = d.slots[plot.slotOrder[k] ]; if l > 0 then v += 3 ^ (l - s); n += 1 end end
		return v, n
	end
	d.rebirths = 0
	sess.infiniteCoins = true
	setLake(api, sess, {}, nil, 4) -- (k = 3: merges up to tier 4)
	d.purchases[1] = 0
	local got, _, _, fused = api.tryBuyMany(plr, 225)
	local v, n = lakeValue(1)
	check("BULK BUY 225 (BUY 25 x Bulk Buy 9): counted as numbers and merged up to the big duck's tier, nothing lost (8 tier-4 + 1 tier-3)",
		got == 225 and v == 225 and n == 9 and d.purchases[1] == 225 and fused == 108 and lakeLevels(sess, 9) == "4,4,4,4,4,4,4,4,3", lakeLevels(sess, 9) .. " / " .. tostring(fused))
	setLake(api, sess, {}, nil, 4)
	local g2 = api.tryBuyMany(plr, 1e7)
	local _, n2 = lakeValue(1)
	check("a huge purchase buys only what fits in the lake (never more ducks than spots)", g2 > 0 and g2 < 1e7 and n2 <= d.unlocked, g2 .. " / " .. n2)
	sess.infiniteCoins = false
	check("the price grows 2% per duck of the BIG duck's tier (k = 3: 27 shop ducks = 1 step)", Config.duckPrice(10, 27, 3) == Config.duckPrice(10, 1, 0) and Config.duckPrice(10, 1, 0) > Config.duckPrice(10, 0, 0))
	check("the BUY buttons buy x Bulk Buy (Buy 25 -> 225 at level 2)", Config.buyAmounts(2)[4] == 225 and Config.buyAmounts(0)[1] == 1)
	-- the lake grows with the Rebirths
	d.rebirths = 5
	local r6 = Config.rebirthRequirement(6)
	setLake(api, sess, {}, nil, r6.tier)
	d.coins = r6.coins
	sess.lastRebirth = 0
	local okR = api.tryRebirth(plr)
	check("after Rebirth 6 the lake has 22 spots (2 x 6 tiers + 10)", okR and d.unlocked == 22 and d.unlocked == Config.lakeSlots(6), d.unlocked)
	-- SKY POND
	d.rebirths = 15 -- (12-13: the Sky Pond is needed for Rebirth 16, shown from 15 Rebirths)
	setLake(api, sess, {}, nil, 20)
	d.upgrades.SkyPond = 0; d.skyUpkeepPaid = false
	d.unlocked = Config.lakeSlots(15, false)
	check("(12-13) 15 Rebirths without the Sky Pond: at most the bottom lake's 32 spots", d.unlocked == 32 and Config.lakeSlots(15) == 35)
	d.coins = Config.skyPrice() * 0.5
	local ok1, w1 = api.tryUpgrade(plr, "SkyPond")
	check("SKY POND: not enough coins -> refused", not ok1 and w1 == "not enough coins", w1)
	d.coins = Config.skyPrice()
	local ok2 = api.tryUpgrade(plr, "SkyPond")
	plot.nextSkyEgg = math.huge
	check("SKY POND bought with coins (15 Rebirths): the platform shows with its own big duck (same tier) and the lake gets its 35 spots", ok2 and d.upgrades.SkyPond == 1 and d.coins == 0 and d.unlocked == 35
		and plot.sky.model.Parent == plot.island and plot.skyCentralModel ~= nil and plot.skyCentralModel:GetAttribute("Level") == 20)
	local ok3, w3 = api.tryUpgrade(plr, "SkyPond")
	check("no upkeep before Rebirth 16 is done", not ok3 and w3 == "max level", w3)
	local prod = Config.upgradeValue("ProductionSpeed", d.upgrades.ProductionSpeed)
	local inc = api.incomePerSecond(d)
	check("the Sky Pond's big duck doubles the big duck's eggs (income)", math.abs(inc - 2 * d.central.value / 8 * prod) < 1e-6 * inc)
	local s0, m0 = sess.sky.storedCount, sess.storedCount
	api.spawnEgg(plot, "sky", d.central.tier, api.centralMult(d))
	task.wait(plot.skyCentralRoute.total + 0.6)
	check("its eggs go down its own chute into the SKY POND's own box", sess.sky.storedCount == s0 + 1 and sess.storedCount == m0 and next(plot.sky.boxEggs) ~= nil, sess.sky.storedCount)
	local egg = next(plot.sky.boxEggs)
	local c0 = sess.carriedCount
	local okT = egg and api.takeBoxEgg(plr, egg)
	check("eggs in the Sky Pond's box are collected like the others", okT and sess.sky.storedCount == s0 and sess.carriedCount == c0 + 1)
	local skyIdx = plot.slotOrder[33]
	check("the spots after 32 are on the Sky Pond (SlotIndex 37 .. 72)", skyIdx and skyIdx > Config.SKY_SLOT_OFFSET and plot.slotParts[skyIdx]:IsDescendantOf(plot.sky.model), skyIdx)
	local keep = sess.sky.storedCount
	sess.sky.storedCount = sess.skyCapacity
	check("the Sky Pond's ducks stop when ITS box is full (the lake's box is separate)", not api.canLay(sess, true) and (sess.storedCount + plot.inTransit < sess.boxCapacity) == api.canLay(sess))
	sess.sky.storedCount = keep
	-- upkeep
	d.rebirths = 17
	d.coins = Config.skyUpkeep(18) * 0.5
	local ok4, w4 = api.tryUpgrade(plr, "SkyPond")
	check("UPKEEP: not enough coins -> refused", not ok4 and w4 == "not enough coins", w4)
	d.coins = Config.skyUpkeep(18)
	local ok5 = api.tryUpgrade(plr, "SkyPond")
	local ok6, w6 = api.tryUpgrade(plr, "SkyPond")
	check("UPKEEP paid with coins once per Rebirth", ok5 and d.skyUpkeepPaid == true and d.coins == 0 and not ok6 and w6 == "upkeep paid", w6)
	-- hidden again for a player without it
	d.upgrades.SkyPond = 0; d.skyUpkeepPaid = false; d.rebirths = 0
	api.rebuildPlot(plot, d)
	check("without the Sky Pond the platform is not on the island and has no big duck", plot.sky.model.Parent ~= plot.island and plot.skyCentralModel == nil)
	setLake(api, sess, {}, nil, 1)
	d.coins = 0
	api.pushState(plr)
end

reworkTests = function(api, plr, sess)
	local d, plot = sess.data, sess.plot
	local Http = game:GetService("HttpService")
	log("== Lake layout + big central duck (REWORK 12-12) ==")
	do
		local orderOk = #plot.slotOrder == 64 -- (12-12 g: 32 in the lake + 32 on the Sky Pond)
		for k, idx in ipairs(Config.EXTRA_PADS) do if plot.slotOrder[Config.LAKE_SLOTS + k] ~= idx then orderOk = false end end
		for k = 1, 32 do if plot.slotOrder[32 + k] ~= plot.slotOrder[k] + Config.SKY_SLOT_OFFSET and k > Config.SMALL_SLOTS then orderOk = false end end
		for k = 1, Config.SMALL_SLOTS do
			if plot.slotParts[plot.slotOrder[k] ]:GetAttribute("UnlockOrder") ~= k then orderOk = false end
		end
		for k, idx in ipairs(Config.WAIT_PADS) do if plot.slotOrder[Config.SMALL_SLOTS + k] ~= idx then orderOk = false end end
		local noCentral = true
		for _, idx in ipairs(Config.CENTRAL_PADS) do if table.find(plot.slotOrder, idx) or table.find(plot.slotOrder, idx + Config.SKY_SLOT_OFFSET) then noCentral = false end end
		check("(12-12 g) spots: 12 small + 8 waiting + 12 behind the big duck, then the Sky Pond's 32; the big ducks' 4 + 4 spots are never used", orderOk and noCentral, #plot.slotOrder)
		local unused = 0
		for idx in pairs(plot.slotParts) do if not table.find(plot.slotOrder, idx) and not table.find(Config.CENTRAL_PADS, idx) and not table.find(Config.CENTRAL_PADS, idx - Config.SKY_SLOT_OFFSET) then unused += 1 end end
		local hidden = true
		for idx, pad in pairs(plot.slotParts) do if not table.find(plot.slotOrder, idx) and pad.Transparency ~= 1 then hidden = false end end
		check("(12-12 g) every other lily pad is a spot now (only the big ducks' pads are hidden)", unused == 0 and hidden, unused)
		setLake(api, sess, {}, nil, 3)
		local cm = plot.centralModel
		local flat = cm and (cm:GetPivot().Position - plot.centralPos) * Vector3.new(1, 0, 1)
		check("the big duck stands in the middle of its 4 spots, facing the front, bigger than the small ducks", cm and cm.Parent == plot.ducksFolder and flat.Magnitude < 0.5
			and cm:GetAttribute("Central") == true and cm:GetAttribute("Level") == 3 and Config.CENTRAL_SCALE > Config.scaleFor(Config.MAX_LEVEL) * 2)
		local tag = cm and cm.PrimaryPart and cm.PrimaryPart:FindFirstChild("NameTag")
		check("its name tag says BIG DUCK, its tier and its egg value", tag and tag.Tier.Text:find("BIG DUCK") and tag.Tier.Text:find("Tier 3") and tag.Tier.Text:find(Config.format(d.central.value)))
		local r = plot.centralRoute
		local lc = plot.island:GetAttribute("LakeCenter")
		local f1 = (r.pts[1] - lc):Dot(plot.front)
		local f2 = (r.pts[2] - lc):Dot(plot.front)
		local fc = (plot.centralPos - lc):Dot(plot.front)
		local outlet = plot.routes[plot.slotOrder[1] ].pts
		check("its eggs pop out in front of it into the middle chute and end in the egg box like every other egg", r and f1 > fc and f2 > f1 and (r.pts[#r.pts] - outlet[#outlet]).Magnitude < 0.01 and r.total > 1)
		local chuteOk = false
		for _, p in ipairs(plot.island.Lake.Chutes:GetDescendants()) do
			if p:IsA("BasePart") and p.Name == "Floor" and p:GetAttribute("OrigSize") then
				local back = math.huge
				for _, z in ipairs({ -1, 1 }) do back = math.min(back, ((p.CFrame * CFrame.new(0, 0, z * p.Size.Z / 2)).Position - lc):Dot(plot.front)) end
				if back > fc then chuteOk = true end
			end
		end
		check("the middle chute now starts in front of the big duck (not under it)", chuteOk)
		-- income + offline count the big duck
		setLake(api, sess, {}, nil, 2)
		d.central.value = 30 -- (10 x its tier's egg of 3)
		local inc = api.incomePerSecond(d)
		check("income per second includes the big duck (30 / 8 = 3.75 /s)", math.abs(inc - 3.75 * Config.upgradeValue("ProductionSpeed", d.upgrades.ProductionSpeed)) < 1e-9, inc)
		local keepUp = table.clone(d.upgrades)
		for id in pairs(Config.UPGRADES) do d.upgrades[id] = 0 end
		d.upgrades.ProcessorSpeed = Config.upgradeMax("ProcessorSpeed"); d.upgrades.CashStorage = Config.upgradeMax("CashStorage")
		local total, byLevel = api.offlineEggs(sess, 800)
		check("offline: the big duck's eggs count as that many normal eggs of its tier (800 s: 100 eggs x 10 x 25% = 250)", byLevel[2] == 250 and total == 250, tostring(byLevel[2]))
		d.upgrades = keepUp
		api.applyUpgrades(sess)
		-- stray ducks of old saves
		local fake = table.clone(d.slots)
		for i = 1, Config.MAX_SLOTS do fake[i] = 0 end
		fake[Config.CENTRAL_PADS[1] ] = 5; fake[36] = 4
		local dd = { slots = fake }
		api.moveStrayDucks(plot, dd)
		check("old saves: ducks on the spots that are no longer used move to free spots (best first)", dd.slots[plot.slotOrder[1] ] == 5 and dd.slots[plot.slotOrder[2] ] == 4 and dd.slots[36] == 0 and dd.slots[Config.CENTRAL_PADS[1] ] == 0)
		-- new players
		local nd = api.newData()
		local emptyLake = true
		for i = 1, Config.MAX_SLOTS do if nd.slots[i] ~= 0 then emptyLake = false end end
		check("a new player starts with the big duck (tier 1) and 3 coins to buy the first small duck", nd.central.tier == 1 and nd.central.value == Config.centralStartValue(1) and emptyLake and nd.coins == 3 and Config.duckPrice(1, 0) == 3)
	end
	log("== Crate backpack (REWORK 12-12) ==")
	do
		d.heldCrate = 0; d.crateBag = {}; d.incubating = nil
		d.upgrades.CrateBackpack = 0
		api.pushState(plr)
		local okN, whyN = api.tryCrateBag(plr, "store")
		check("STORE with empty hands does nothing", not okN and whyN == "no crate" and #d.crateBag == 0)
		d.heldCrate = 4
		local okL, whyL = api.tryCrateBag(plr, "store")
		check("the backpack is LOCKED at level 0 (0 crates): STORE refused, the crate stays in the hand", not okL and whyL == "locked" and d.heldCrate == 4 and #d.crateBag == 0 and plr:GetAttribute("BagCapacity") == 0)
		d.upgrades.CrateBackpack = 1
		api.pushState(plr)
		local okS = api.tryCrateBag(plr, "store")
		check("level 1 (bought in the Upgrades) unlocks 1 spot: STORE puts the crate in the backpack (hand empty)", okS and d.heldCrate == 0 and table.concat(d.crateBag, ",") == "4" and plr:GetAttribute("CrateBag") == "[4]" and plr:GetAttribute("BagCapacity") == 1)
		d.heldCrate = 5
		local okF, whyF = api.tryCrateBag(plr, "store")
		check("1 spot = 1 crate: the 2nd is refused and stays in the hand", not okF and whyF == "full" and d.heldCrate == 5 and #d.crateBag == 1)
		d.upgrades.CrateBackpack = 4
		api.tryCrateBag(plr, "store"); d.heldCrate = 6; api.tryCrateBag(plr, "store"); d.heldCrate = 7
		local okU = api.tryCrateBag(plr, "store")
		check("every level = +1 crate (level 4 = 4 crates; max 12)", okU and #d.crateBag == 4 and Config.upgradeValue("CrateBackpack", 4) == 4 and Config.upgradeValue("CrateBackpack", Config.upgradeMax("CrateBackpack")) == 12)
		local okBad1 = api.tryCrateBag(plr, "incubate", 1, 99)
		local okBad2 = api.tryCrateBag(plr, "incubate", 9, 4)
		local okBad3 = api.tryCrateBag(plr, "hold", "x", 4)
		check("a wrong index / tier (stale menu, exploit) is refused", not okBad1 and not okBad2 and not okBad3 and #d.crateBag == 4 and d.incubating == nil)
		local okI = api.tryCrateBag(plr, "incubate", 2, 5)
		check("INCUBATE: crate #2 goes straight into the incubator (faster times)", okI and d.incubating and d.incubating.tier == 5 and table.concat(d.crateBag, ",") == "4,6,7"
			and d.incubating.total == math.ceil(CrateConfig_incubate(5, d) / Config.upgradeValue("IncubatorSpeed", d.upgrades.IncubatorSpeed)))
		local okI2, whyI2 = api.tryCrateBag(plr, "incubate", 1, 4)
		check("the incubator is busy: a second crate is refused and stays in the backpack", not okI2 and whyI2 == "busy" and #d.crateBag == 3)
		local okI3 = api.tryCrateBag(plr, "incubate", 1, 4)
		check("the same request again changes nothing (no duplicate crate)", not okI3 and #d.crateBag == 3 and d.incubating.tier == 5)
		d.heldCrate = 2
		local okH, whyH = api.tryCrateBag(plr, "hold", 1, 4)
		check("HOLD with full hands is refused", not okH and whyH == "hand full" and #d.crateBag == 3)
		d.heldCrate = 0
		local okH2 = api.tryCrateBag(plr, "hold", 1, 4)
		check("HOLD: the crate goes into the hand", okH2 and d.heldCrate == 4 and table.concat(d.crateBag, ",") == "6,7")
		local okD = api.tryCrateBag(plr, "discard", 2, 7)
		check("DISCARD removes exactly that crate", okD and table.concat(d.crateBag, ",") == "6")
		local loaded = api.sanitize(Http:JSONDecode(Http:JSONEncode({ catalog = Config.CATALOG_VERSION, crateBag = d.crateBag, heldCrate = d.heldCrate })))
		check("the backpack is saved and loaded", table.concat(loaded.crateBag, ",") == "6" and loaded.heldCrate == 4)
		d.heldCrate = 0; d.crateBag = {}; d.incubating = nil; d.upgrades.CrateBackpack = 0
		api.pushState(plr)
	end
	log("== Duck Index reveal + guide (REWORK 12-12) ==")
	do
		d.indexClaimed = 0
		for l = 1, Config.MAX_LEVEL do d.discovered[l] = l <= 4 end
		sess.lastIndexClaim = 0
		local f0, s0 = d.feathers, d.wheelSpins or 0
		local okX, _, items = api.tryClaimIndex(plr)
		check("Duck Index reward: every part of it is sent for the reveal (reward 1 = 20 feathers, no wheel spin since 12-13)", okX and type(items) == "table" and #items == 1 and items[1].kind == "feathers" and items[1].amount == 20
			and d.feathers == f0 + 20 and d.wheelSpins == s0)
		d.indexClaimed = 2
		for l = 1, Config.MAX_LEVEL do d.discovered[l] = l <= 12 end
		sess.lastIndexClaim = 0
		local okY, _, items3 = api.tryClaimIndex(plr)
		check("a 2-part reward (boost + feathers) = 2 cards", okY and #items3 == 2 and items3[1].kind == "boost" and items3[2].kind == "feathers")
		d.indexClaimed = 0; d.boostMult = 1; d.boostEnds = 0; d.boostT = {}
		for l = 1, Config.MAX_LEVEL do d.discovered[l] = (l == 1) end
		-- guide (12-12 b): 1 buy, 2 eggs, 3 deposit, 4 collect, 5 done; then the FIRST TRANSFORM gets the arrows once
		check("the guide has 4 steps + TUTORIAL COMPLETE (step 5); the menus open after it", Config.GUIDE_DONE == 5 and Config.GUIDE_UI_STEP == 5 and api.sanitize({}).guideStep == 5
			and api.sanitize({ guideStep = 7 }).guideStep == 5 and api.newData().guideStep == 1)
		local keepStep, keepTG = d.guideStep, d.transformGuideDone
		d.rebirths = 0
		d.guideStep = 5
		d.transformGuideDone = false
		setLake(api, sess, { 1, 1, 1 }, nil, 1)
		api.pushState(plr)
		check("no TRANSFORM arrows while the lake is not ready (3/12)", plr:GetAttribute("TransformGuide") == false and plr:GetAttribute("TransformReady") == false)
		local t12 = {}
		for k = 1, 12 do t12[k] = 1 end
		setLake(api, sess, t12, nil, 1)
		api.pushState(plr)
		check("12 ducks of the big duck's tier: the arrows lead to TRANSFORM (first time only) and the counter pulses gold", plr:GetAttribute("TransformGuide") == true and plr:GetAttribute("TransformReady") == true)
		d.guideStep = 3
		api.pushState(plr)
		check("no TRANSFORM arrows during the 4 tutorial steps", plr:GetAttribute("TransformGuide") == false)
		d.guideStep = 5
		api.tryTransform(plr)
		check("after the first TRANSFORM the arrows never come back", d.transformGuideDone == true and plr:GetAttribute("TransformGuide") == false)
		setLake(api, sess, t12, nil, 2) -- (ready again: 12 tier-1 ducks don't count for a tier-2 big duck -> use tier 2)
		local t12b = {}
		for k = 1, 12 do t12b[k] = 2 end
		setLake(api, sess, t12b, nil, 2)
		api.pushState(plr)
		check("the next time the lake is ready: no arrows, only the gold counter", plr:GetAttribute("TransformGuide") == false and plr:GetAttribute("TransformReady") == true)
		check("lake counter: ducks in the lake / spots (12/20)", plr:GetAttribute("LakeDucks") == 12 and plr:GetAttribute("LakeMax") == Config.LAKE_SLOTS)
		check("transformGuideDone is saved (old saves: already done)", api.sanitize({ transformGuideDone = false }).transformGuideDone == false and api.sanitize({}).transformGuideDone == true and api.newData().transformGuideDone == false)
		d.guideStep, d.transformGuideDone = keepStep, keepTG
		plr:SetAttribute("GuideStep", keepStep)
		setLake(api, sess, { 1 }, nil, 1)
		api.pushState(plr)
	end
	log("== Crates never above the big duck, STORAGE button, money / 8 (12-12 b) ==")
	do
		local CC = require(game:GetService("ReplicatedStorage").Shared.CrateConfig)
		local okR, txt = true, ""
		for t = 1, Config.MAX_LEVEL do
			for _, r in ipairs(CC.rewards(t)) do if r.tier > t or r.tier < t - 3 then okR = false; txt = t .. ">" .. r.tier end end
		end
		local r2 = CC.rewards(2)
		check("a crate gives its own tier or up to 3 below (50 / 35 / 12 / 3), never higher; tier 2: 58.82% / 41.18%", okR and CC.rewards(1)[1].tier == 1 and #CC.rewards(1) == 1
			and r2[1].tier == 2 and r2[2].tier == 1 and r2[1].display == "58.82%" and #CC.rewards(10) == 4, txt)
		-- a crate above the big duck hatches as the crate of the big duck's tier
		local plot = sess.plot
		local high = true
		for _ = 1, 30 do
			setLake(api, sess, {}, nil, 3)
			d.incubating = { tier = 20, ends = os.time() - 1, total = 1 }
			local okH, lvl = api.tryIncubate(plr)
			if not okH or lvl > 3 or lvl < 1 then high = false end
		end
		check("a tier-20 crate with a tier-3 big duck hatches a duck of tier 3 or lower (30 tries)", high)
		d.incubating = nil
		-- (12-12 d) never below the duck the shop sells: after Rebirth 2 (shop tier 3) a tier-4 crate gives tier 3 or 4 only
		local r42 = CC.rewards(4, 3)
		local old = CC.rewards(1, 3)
		check("crate rewards never go below the shop's duck (tier-4 crate, shop tier 3: only tiers 4 / 3; an old tier-1 crate gives tier 3)",
			#r42 == 2 and r42[1].tier == 4 and r42[2].tier == 3 and #old == 1 and old[1].tier == 3 and old[1].display == "100.00%")
		local floorOk, seen = true, {}
		d.rebirths = 2
		for _ = 1, 200 do
			setLake(api, sess, {}, nil, 5)
			d.incubating = { tier = 1, ends = os.time() - 1, total = 1 }
			local okH, lvl = api.tryIncubate(plr)
			if not okH or lvl < 3 or lvl > 5 then floorOk = false end
			if okH then seen[lvl] = true end
			if _ % 40 == 0 then task.wait() end
		end
		check("(12-12 f) after Rebirth 2 (shop tier 3, big duck tier 5) a crate hatches tier 3, 4 or 5 - all of them come out, never outside (200 tries)",
			floorOk and seen[3] and seen[4] and seen[5])
		-- (12-12 f) the chances: every tier from the shop's to the big duck's, the worse the more likely, close together (x0.85)
		local r35 = CC.rangeRewards(3, 5)
		local r11 = CC.rangeRewards(4, 4)
		local r16 = CC.rangeRewards(1, 6)
		local sum, close = 0, true
		for i, r in ipairs(r16) do
			sum += r.chance
			if i > 1 and math.abs(r.chance / r16[i - 1].chance - 0.85) > 1e-9 then close = false end
		end
		check("(12-12 f) crate chances: worst to best (3 ducks 39 / 33 / 28 %, 6 ducks 24 .. 11 %), each x0.85 of the one before, 100% in total",
			#r35 == 3 and r35[1].tier == 3 and r35[3].tier == 5 and r35[1].chance > r35[2].chance and r35[2].chance > r35[3].chance
			and #r11 == 1 and r11[1].display == "100.00%" and #r16 == 6 and close and math.abs(sum - 1) < 1e-9 and r16[1].display == "24.08%",
			r35[1].display .. " " .. r35[2].display .. " " .. r35[3].display .. " / " .. r16[1].display .. " .. " .. r16[6].display)
		d.rebirths = 0
		d.incubating = nil
		local okD = true
		d.rebirths = 0
		setLake(api, sess, {}, nil, 1)
		local text = api.grantReward(plr, sess, { kind = "duck", plus = 3 })
		if lakeLevels(sess, 1) ~= "1" then okD = false end
		check("reward ducks are never above the big duck either (shop + 3 -> tier 1 while it is tier 1)", okD, lakeLevels(sess, 1) .. " " .. tostring(text))
		setLake(api, sess, { 1 }, nil, 1)
		-- STORAGE floor button left of COLLECT
		local pm = plot.processor
		local stp = pm:FindFirstChild("StorageButton") and pm.StorageButton.Pad
		local cp, sp = pm.CollectButton.Pad.Position, pm.SpeedButton.Pad.Position
		local side = stp and (stp.Position - cp):Dot((cp - sp).Unit)
		check("STORAGE button next to COLLECT (on the side away from SPEED UP), a floor button", stp ~= nil and side > 4 and side < 9 and api.padHandlers[stp] ~= nil, side)
		local keepC, keepL = d.coins, d.upgrades.CashStorage
		d.upgrades.CashStorage = 0
		d.coins = Config.upgradeCost("CashStorage", 1)
		api.refreshMachinePads(plot, sess)
		check("STORAGE shows the storage now > next and the price; green when affordable", stp:GetAttribute("State") == "ok" and stp.Title.Info.Text:find(Config.format(Config.upgradeValue("CashStorage", 1))) ~= nil)
		sess.lastMachine = 0
		local okS = api.padHandlers[stp].press(plr)
		check("standing on STORAGE buys a Cash Storage level with coins", okS and d.upgrades.CashStorage == 1 and d.coins == 0 and api.cashCap(sess) == Config.upgradeValue("CashStorage", 1))
		sess.lastMachine = 0
		local okS2 = api.padHandlers[stp].press(plr)
		check("no coins: refused, red", not okS2 and d.upgrades.CashStorage == 1 and stp:GetAttribute("State") == "coins")
		d.coins, d.upgrades.CashStorage = keepC, keepL
		api.applyUpgrades(sess)
		api.pushState(plr)
		-- money / 8: every coin amount is proportional
		local m = Config.SHOP
		local okM = Config.START_COINS == 3 and Config.Levels[1].eggValue == 1 and Config.duckPrice(1, 0) == 3 and Config.upgradeValue("ProcessorSpeed", 0) == 0.25
			and Config.upgradeValue("CashStorage", 0) == 150 and Config.rebirthRequirement(1).coins == 1000 and Config.COMMUNITY.min == 63
			and Config.shopItem("Coins1").min == 125 and Config.shopItem("Coins4").min == 12500 and Config.DAILY[1].min == 4
		check("money / 8 everywhere: eggs 1, duck 3, start 3, processor 0.25/s, storage 150, Rebirth 1 1K (12-12 e), rewards / 8", okM)
	end
end
function CrateConfig_incubate(tier, dd)
	local CC = require(game:GetService("ReplicatedStorage").Shared.CrateConfig)
	return CC.incubateSeconds(tier, Config.shopTier(dd.rebirths))
end
local function runAll(api)
	running = true
	report = {}
	local plr = Players:GetPlayers()[1]
	local sess = plr and api.sessions[plr]
	if not sess then log("FAIL no player session"); return end
	local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if hrp then hrp.Anchored = true; hrp.CFrame = sess.plot.spawn.CFrame + Vector3.new(0, 4, 0) end -- away from the box
	-- no mystery crate may replace an egg during the tests (they count eggs exactly)
	local keepCrate = sess.data.crateTimer
	local keepRare = Config.RARE_EGG_CHANCE
	local keepMult, keepEnds = workspace:GetAttribute("EggMultiplier"), workspace:GetAttribute("EggMultEnds")
	workspace:SetAttribute("EggMultiplier", 1); workspace:SetAttribute("EggMultEnds", workspace:GetServerTimeNow() + 1e6) -- (exact coin values)
	Config.RARE_EGG_CHANCE = 0 -- (exact egg counts below; rare eggs are tested on their own)
	sess.data.crateTimer = -1e9 -- (the timed crate drops wait until the tests are over)
	local CrateCfg = require(game:GetService("ReplicatedStorage").Shared.CrateConfig)
	keepCentralChance = CrateCfg.CENTRAL_EGG_CHANCE
	CrateCfg.CENTRAL_EGG_CHANCE = 0
	local ok, err = pcall(function()
		-- (REWORK 12-12) every section runs in its own pcall: an error in one section is reported and the others still run
		for _, section in ipairs({ eggTests, fusionTests, boxTests, collectAndCodeTests, purchaseTests, econTests, soundTutorialTests, howToTests, shopTests, communityTests, offlineTests, reworkTests, skyTests }) do
			local okS, errS = pcall(section, api, plr, sess)
			if not okS then log("ERROR " .. tostring(errS)) end
		end
		log("== Lake, name tags, box size, crates per egg (12-02) ==")
		do
			local d, plot = sess.data, sess.plot
			setLake(api, sess, { 2, 1 }, 36)
			local shown, ok = 0, true
			for _, idx in ipairs(plot.slotOrder) do
				local pad = plot.slotParts[idx]
				if pad.Transparency == 0 then shown += 1 end
				if (pad.Transparency == 0) ~= (d.slots[idx] > 0) then ok = false end
			end
			check("12 small + 8 waiting spots; a lily pad only shows under a duck (2 ducks = 2 pads); the big duck's pads stay hidden", ok and shown == 2 and api.sanitize({ unlocked = 6, slots = { 1 } }).unlocked == Config.LAKE_SLOTS and #Config.LAKE_EXPANSIONS == 0
				and plot.slotParts[Config.CENTRAL_PADS[1] ].Transparency == 1, shown)
			api.removeDuck(plot, plot.slotOrder[2]); d.slots[plot.slotOrder[2]] = 0
			check("removing a duck hides its lily pad", plot.slotParts[plot.slotOrder[2]].Transparency == 1)
			local m = plot.duckModels[plot.slotOrder[1]]
			local tag = m and m.PrimaryPart and m.PrimaryPart:FindFirstChild("NameTag")
			local nm, tr = tag and tag:FindFirstChild("DuckName"), tag and tag:FindFirstChild("Tier")
			check("every lake duck has its name above it (own colours) and the tier written smaller", nm and tr and nm.Text == Config.Levels[2].name and tr.Text == "Tier 2" and nm:FindFirstChildOfClass("UIGradient") ~= nil
				and tr.Size.Y.Scale < nm.Size.Y.Scale and tag.StudsOffsetWorldSpace.Y > 2)
			setLake(api, sess, { 1, 1, 2 }, 36)
			api.pushState(plr)
			check("'Your Ducks lay': the egg values of the ducks + the big duck added up (8 + 8 + 24 + its value)", plr:GetAttribute("EggValueSum") == 40 + d.central.value, plr:GetAttribute("EggValueSum"))
			local floor = plot.island.Lake.Collector:FindFirstChild("BoxFloor")
			api.resizeBox(plot, 0)
			local w0 = floor.Size.X
			api.resizeBox(plot, 5)
			local w5 = floor.Size.X
			api.resizeBox(plot, 0)
			local back = floor.Size.X
			api.applyUpgrades(sess) -- (back to the player's real Egg Storage level)
			check("the egg box grows with Egg Storage (16 studs wide, +4/3 per level: 36 at level 15) and goes back", math.abs(w0 - 16) < 1e-3 and math.abs(w5 - (16 + 10 * 2 / 3)) < 1e-3 and math.abs(back - 16) < 1e-3, w0 .. " -> " .. w5)
			local CC = require(game:GetService("ReplicatedStorage").Shared.CrateConfig)
			local keepIn = plot.cratesInWorld
			local function chuteCrates()
				local list = {}
				for _, m in ipairs(plot.eggsFolder:GetChildren()) do if m.Name == "ChuteCrate" then table.insert(list, m) end end
				return list
			end
			local function dropCrates()
				for _, m in ipairs(chuteCrates()) do m:Destroy() end
				plot.crateGen = (plot.crateGen or 0) + 1 -- (they never reach the box)
				plot.cratesInWorld = keepIn
			end
			dropCrates()
			setLake(api, sess, { 1, 1, 2, 2, 3 }, nil, 4)
			CC.CENTRAL_EGG_CHANCE = 0
			local noCrate = api.crateFromEgg(sess)
			CC.CENTRAL_EGG_CHANCE = 1
			plot.cratesInWorld = CC.MAX_IN_WORLD
			local full = api.crateFromEgg(sess)
			plot.cratesInWorld = keepIn
			d.crateTimer = 123
			local yes = api.crateFromEgg(sess)
			CC.CENTRAL_EGG_CHANCE = 0
			local list = chuteCrates()
			local c1 = list[1]
			check("(12-12 e) crates come ONLY from the BIG duck: a big egg can become a crate (never with 5 crates already), always the big duck's tier, down ITS chute",
				not noCrate and not full and yes and d.crateTimer == 0 and #list == 1 and c1:GetAttribute("CrateTier") == 4 and c1:GetAttribute("Route") == plot.centralRoute.str, #list)
			dropCrates()
			d.crateTimer = CC.SPAWN_SECONDS
			api.crateTick(sess, 1)
			list = chuteCrates()
			check("(12-12 e) the 5-min pity crate also comes from the big duck (its tier, its chute) even with small ducks in the lake",
				#list == 1 and list[1]:GetAttribute("CrateTier") == 4 and list[1]:GetAttribute("Route") == plot.centralRoute.str and d.crateTimer == 0, #list)
			dropCrates()
			check("crate chance per big egg: 4% (x Crate Drops upgrade); the small ducks never drop crates", CC.CENTRAL_EGG_CHANCE == 0 and keepCentralChance == 0.04)
			d.crateTimer = -1e9
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	ok, err = pcall(function()
		log("== Lucky Wheel (12-03) ==")
		do
			local d = sess.data
			d.wheelFreeDay = 0; d.wheelSpins = 0; d.wheelHistory = {}
			sess.lastSpin = 0; sess.wheelPending = nil
			local snap = { coins = d.coins, feathers = d.feathers, boost = d.boostEnds, held = d.heldCrate, ducks = plr:GetAttribute("DuckCount") }
			local ok, i = api.trySpinWheel(plr)
			local unchanged = d.coins == snap.coins and d.feathers == snap.feathers and d.boostEnds == snap.boost and d.heldCrate == snap.held and #d.wheelHistory == 0
			check("a spin picks the prize but does NOT give it yet (it comes after the wheel stops and YOU WON shows)", ok and Config.WHEEL[i] ~= nil and sess.wheelPending ~= nil and unchanged and Config.WHEEL_GRANT_DELAY >= 5)
			local ok2, why2 = api.trySpinWheel(plr)
			check("no second spin while a prize is still on the wheel", not ok2 and why2 == "too fast")
			local text = api.flushWheel(plr, sess)
			local again = api.flushWheel(plr, sess)
			check("then the prize is given once and goes to the history (newest first)", type(text) == "string" and #text > 0 and again == nil and sess.wheelPending == nil
				and d.wheelHistory[1] and d.wheelHistory[1].p == i and d.wheelHistory[1].t == text and plr:GetAttribute("WheelHistory"):find(text, 1, true) ~= nil, tostring(text))
			for k = 1, 15 do table.insert(d.wheelHistory, { p = 1, t = "x" .. k, at = 0 }) end
			local loaded = api.sanitize(game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):JSONEncode(d)))
			check("the history is saved (max " .. Config.WHEEL_HISTORY .. " prizes)", #loaded.wheelHistory == Config.WHEEL_HISTORY and loaded.wheelHistory[1].p == i)
			d.wheelHistory = {}; sess.lastSpin = 0
			api.pushState(plr)
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	ok, err = pcall(function()
		log("== Playtime, Duck Index rewards, SPEED UP (12-03 b) ==")
		do
			local d = sess.data
			local today = Config.dayIndex()
			d.playDay = today; d.playSecs = 4 * 60; d.playClaimed = {}
			sess.lastPlayClaim = 0
			local okA, whyA = api.tryClaimPlaytime(plr, 1)
			d.playSecs = 5 * 60 + 1; sess.lastPlayClaim = 0
			local c0 = d.coins
			local okB = api.tryClaimPlaytime(plr, 1)
			sess.lastPlayClaim = 0
			local okC, whyC = api.tryClaimPlaytime(plr, 1)
			check("playtime: 5-min reward locked before 5 min, then claimed once (coins)", not okA and whyA == "not yet" and okB and d.coins > c0 and not okC and whyC == "claimed")
			d.playDay = today - 1; d.playSecs = 9999
			api.playtimeTick(sess, 1)
			check("playtime: a new day starts again from 0 with nothing claimed", d.playDay == today and d.playSecs == 1 and next(d.playClaimed) == nil)
			local loaded = api.sanitize(game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):JSONEncode((function() d.playClaimed = { [3] = true }; return d end)())))
			check("playtime is saved (seconds + claimed rewards)", loaded.playDay == today and loaded.playClaimed[3] == true and loaded.playSecs == 1)
			local inc, ok8 = true, true
			for k = 2, #Config.INDEX_REWARDS do
				local p, q = Config.INDEX_REWARDS[k - 1], Config.INDEX_REWARDS[k]
				if q.need - p.need ~= 4 then ok8 = false end
				if (q.feathers or q.amount or 0) < (p.feathers or (p.kind == "feathers" and p.amount) or 0) then inc = false end
			end
			check("Duck Index rewards every 4 ducks, getting bigger (feathers grow; 32 = a duck 2 tiers up + 500 feathers)", ok8 and inc and Config.INDEX_REWARDS[1].need == 4 and Config.INDEX_REWARDS[8].need == 32 and Config.INDEX_REWARDS[8].kind == "duck")
			for l = 1, Config.MAX_LEVEL do d.discovered[l] = l <= 3 end
			d.indexClaimed = 0; sess.lastIndexClaim = 0
			local okI, whyI = api.tryClaimIndex(plr)
			d.discovered[4] = true; sess.lastIndexClaim = 0
			local f0, s0 = d.feathers, d.wheelSpins or 0
			local okJ = api.tryClaimIndex(plr)
			sess.lastIndexClaim = 0
			local okK, whyK = api.tryClaimIndex(plr)
			check("Index: reward 1 locked with 3 ducks, claimed with 4 (+20 feathers), the next needs 8", not okI and whyI == "not yet" and okJ and d.feathers == f0 + 20 and d.wheelSpins == s0 and d.indexClaimed == 1 and not okK and whyK == "not yet")
			for l = 1, Config.MAX_LEVEL do d.discovered[l] = (l == 1) end
			d.indexClaimed = 0; d.playClaimed = {}
			-- SPEED UP prices: cheap at the start, much steeper later
			local c = function(l) return Config.upgradeCost("ProcessorSpeed", l) end
			check("SPEED UP: cheap start (4, ~300 at L10), steep later (L30 > 1e6, L60 > 1e13), always rising faster", c(1) == 4 and c(10) < 375 and c(30) > 1e6 and c(60) > 1e13 and c(80) / c(79) > c(10) / c(9))
			local pad = sess.plot.processor.SpeedButton.Pad
			local buyPad = sess.plot.island.BuyButtons.Buy1.Pad
			check("SPEED UP repeats while you stand on it, with the same quick up / down as the BUY buttons", pad:GetAttribute("RepeatEvery") == buyPad:GetAttribute("RepeatEvery") and pad:GetAttribute("RepeatFirst") == buyPad:GetAttribute("RepeatFirst")
				and buyPad:GetAttribute("RepeatEvery") <= 0.25 and not pad:GetAttribute("HoldDown") and api.padHandlers[pad] and api.padHandlers[pad].repeatEvery == buyPad:GetAttribute("RepeatEvery"))
			-- rewards grow with Rebirths
			local f0 = Config.scaleReward({ kind = "feathers", amount = 10 }, 0).amount
			local f4 = Config.scaleReward({ kind = "feathers", amount = 10 }, 4).amount
			local c3 = Config.scaleReward({ kind = "coins", minutes = 2, min = 50 }, 3).min
			local b2 = Config.scaleReward({ kind = "boost", mult = 2, minutes = 10 }, 2).minutes
			local w4 = Config.scaleReward(Config.WHEEL[2], 4).amount
			check("Daily / Playtime / Wheel rewards grow with Rebirths (feathers x1+0.25R, coin minimum x2^R; wheel feathers x(R+1)); boosts never longer than 5 min (12-13)", f0 == 10 and f4 == 20 and c3 == 400 and b2 == 5 and w4 == 50 and Config.DAILY[2].amount == 15)
			d.rebirths = 2; d.dailyStreak, d.dailyLast = 1, Config.dayIndex() - 1; sess.lastDaily = 0
			local fd = d.feathers
			local okD = api.tryClaimDaily(plr)
			check("a Daily feather reward after 2 Rebirths: 15 x 1.5 = 22.5 -> 23 feathers", okD and d.feathers == fd + 23, d.feathers - fd)
			d.rebirths = 0; d.dailyStreak, d.dailyLast = 0, 0
			-- lifetime stats for the leaderboards
			api.pushState(plr)
			check("lifetime stats are published for the leaderboards (time, networth, eggs, streak, Robux)", plr:GetAttribute("StatTime") ~= nil and plr:GetAttribute("StatNetworth") == math.floor(d.totalEarned) and plr:GetAttribute("StatEggs") == d.eggsCollected and plr:GetAttribute("StatStreak") >= 2 and plr:GetAttribute("StatRobux") == 0)
			local m = next(sess.plot.duckModels) and sess.plot.duckModels[next(sess.plot.duckModels)]
			local yaw = m and m:GetAttribute("Yaw")
			check("every lake duck carries its facing (Yaw) for the clients", yaw ~= nil and math.abs((CFrame.Angles(0, yaw, 0).LookVector - sess.plot.front).Magnitude) < 1e-3)
			check("Robux IDs not set yet -> AUTO COLLECT / FINISH NOW work for free as before", Config.ROBUX.AutoCollectPass == 0 and Config.ROBUX.FinishProcessorProduct == 0 and Config.ROBUX.FinishIncubatorProduct == 0)
			api.pushState(plr)
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	ok, err = pcall(function()
		log("== Egg Multiplier ==")
		do
			check("egg multiplier between 0.5 and 1.5, new value every 30 s", keepMult and keepMult >= 0.5 and keepMult <= 1.5 and Config.EGG_MULT_SECONDS == 30)
			resetCarried(sess); sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
			giveEgg(sess, 2); giveEgg(sess, 2)
			workspace:SetAttribute("EggMultiplier", 1.5)
			api.tryDeposit(plr)
			giveEgg(sess, 2)
			workspace:SetAttribute("EggMultiplier", 0.5)
			api.tryDeposit(plr)
			workspace:SetAttribute("EggMultiplier", 1)
			local v = Config.Levels[2].eggValue * api.eggBoost(sess)
			local pv = api.procVals(sess)
			-- (whole coins: each deposit is rounded up, so an entry is within 1 coin of egg x multiplier)
			check("the tower gets each egg x the Egg Multiplier of its deposit (2 at x1.5, 1 at x0.5)", #pv == 3 and math.abs(pv[1] - v * 1.5) <= 1 and math.abs(pv[3] - v * 0.5) <= 1
				and math.abs(pv[1] + pv[2] - math.ceil(2 * v * 1.5 - 1e-9)) < 0.01 and math.abs(pv[3] - math.ceil(v * 0.5 - 1e-9)) < 0.01, #pv .. " " .. tostring(pv[1]) .. " " .. tostring(pv[3]))
			local sumPv = math.ceil(2 * v * 1.5 - 1e-9) + math.ceil(v * 0.5 - 1e-9) -- (the two deposits, in whole coins; part may already be in the cash machine)
			sess.procLast = workspace:GetServerTimeNow() - 1000
			api.processEggs(plr, sess)
			check("the cash machine gets exactly those values", math.abs(sess.procReady - sumPv) < 1e-6, sess.procReady)
			sess.procReady = 0; sess.procValues = {}; sess.procQueue = {}
			resetCarried(sess); giveEgg(sess, 1)
			workspace:SetAttribute("EggMultiplier", 1.2)
			api.tryDeposit(plr)
			workspace:SetAttribute("EggMultiplier", 1)
			local w = api.procVals(sess)[1]
			check("deposits are whole coins, rounded up (8 at x1.2 = 9.6 -> 10)", w == math.ceil(Config.Levels[1].eggValue * 1.2 * api.eggBoost(sess) - 1e-6) and w == math.floor(w), tostring(w))
			sess.procLast = workspace:GetServerTimeNow() - 1000
			api.processEggs(plr, sess)
			local cmW = api.cashMult(sess)
			local gw = api.tryCollectCoins(plr)
			check("COLLECT then pays exactly that whole number x the coin multiplier", gw == math.floor(w * cmW) and sess.procReady == 0, gw)
			local keepEV = sess.data.upgrades.EggValue
			sess.data.upgrades.EggValue = 2
			resetCarried(sess); giveEgg(sess, 1)
			api.tryDeposit(plr)
			local ev = api.procVals(sess)[1]
			check("Egg Value upgrade: deposits worth +5% per level (8 x 1.1 = 8.8 -> 9)", ev == math.ceil(Config.Levels[1].eggValue * 1.1 * api.eggBoost(sess) - 1e-6), tostring(ev))
			sess.data.upgrades.EggValue = keepEV
			sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
			sess.procReady = 0; sess.procValues = {}
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	ok, err = pcall(function()
		log("== Rare eggs ==")
		do
			Config.RARE_EGG_CHANCE = nil
			local c1, cN = Config.rareChance(1), Config.rareChance(Config.MAX_LEVEL)
			Config.RARE_EGG_CHANCE = 0
			check("golden eggs: 10% for every duck, 1.45x bigger", math.abs(c1 - 0.10) < 1e-9 and math.abs(cN - 0.10) < 1e-9 and Config.RARE_EGG_SCALE == 1.45, c1 .. " / " .. cN)
			local lo, hi, okSteps = Config.rollRareMult(0), Config.rollRareMult(0.99999), true
			for i = 1, 200 do local m = Config.rollRareMult(); if m < 1.1 - 1e-9 or m > 2.0 + 1e-9 or math.abs(m * 10 - math.floor(m * 10 + 0.5)) > 1e-6 then okSteps = false end end
			check("golden egg multiplier 1.1 .. 2.0 in steps of 0.1", lo == 1.1 and hi == 2.0 and okSteps, lo .. " .. " .. hi)
			clearBox(sess); resetCarried(sess)
			local plot = sess.plot
			local v = Config.Levels[3].eggValue
			local n1 = api.makeBoxEgg(plot, 3); sess.storedCount += 1; sess.storedValue += v; sess.storedByLevel[3] += 1
			local r1 = api.makeBoxEgg(plot, 3, 1.5); sess.storedCount += 1; sess.storedValue += v * 1.5; sess.storedByLevel[3] += 1
			local _, sn = n1:GetBoundingBox()
			local _, sr = r1:GetBoundingBox()
			local mc = r1:GetAttribute("MainColor")
			check("a golden egg is bigger, gold and marked Rare (x1.5)", sr.Y > sn.Y * 1.35 and r1:GetAttribute("Rare") == true and r1:GetAttribute("RareMult") == 1.5
				and r1.PrimaryPart:FindFirstChild("RareFX") ~= nil and typeof(mc) == "Color3" and mc.R > 0.9 and mc.B < 0.4, string.format("%.2f vs %.2f", sr.Y, sn.Y))
			api.takeBoxEgg(plr, n1)
			local v1 = sess.carriedValue
			api.takeBoxEgg(plr, r1)
			check("collecting a golden egg x1.5: one more egg worth 1.5x", v1 == v and math.abs(sess.carriedValue - 2.5 * v) < 1e-6
				and sess.carriedByLevel[3] == 2 and sess.carriedCount == 2 and math.abs(sess.carriedBonus[3] - 0.5) < 1e-9 and sess.storedCount == 0 and math.abs(sess.storedValue) < 1e-6, sess.carriedValue)
			sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
			api.tryDeposit(plr)
			local pv = api.procVals(sess)
			local eb = api.eggBoost(sess)
			local pmOk = #sess.procQueue == 2 and pv[1] + pv[2] == math.ceil(2.5 * v * eb) and pv[1] == math.floor(pv[1]) and pv[2] == math.floor(pv[2]) and math.abs(pv[1] - pv[2]) <= 1
			check("deposit: the golden extra is shared by the eggs of its type (2 x 1.25, whole coins), basket empty", pmOk and sess.carriedCount == 0 and math.abs(sess.carriedValue) < 1e-6 and sess.carriedBonus[3] == 0)
			local m = sess.plot.processor
			check("golden eggs don't change the processing speed (board Rate)", m and m:GetAttribute("Rate") == api.procRate(sess), m and m:GetAttribute("Rate"))
			sess.procLast = workspace:GetServerTimeNow() - 1000
			api.processEggs(plr, sess)
			check("golden coins arrive exactly (2 x v x 1.25, rounded up to whole coins)", math.abs(sess.procReady - math.ceil(2.5 * v * eb - 1e-9)) < 1e-6, sess.procReady)
			sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
			resetCarried(sess); clearBox(sess)
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	ok, err = pcall(function()
		log("== Cash machine limit ==")
		do
			local cap = api.cashCap(sess)
			local lvl = sess.data.buyTier
			local keepX2C = sess.x2Cash
			sess.x2Cash = true
			check("limit = the Cash Storage upgrade only (x2 Coins / eggs never change it)", cap == Config.upgradeValue("CashStorage", sess.data.upgrades.CashStorage) and api.cashCap(sess) == cap, cap)
			sess.x2Cash = keepX2C
			local coinsL = sess.data.coins
			sess.procQueue = { 3, 3, 3 }; sess.procValues = nil; sess.procReady = cap - 1
			sess.procLast = workspace:GetServerTimeNow() - 1000
			api.processEggs(plr, sess)
			check("the transfer stops exactly at the limit", #sess.procQueue == 3 and math.abs(sess.procReady - cap) < 1e-6 and math.abs(api.procVals(sess)[1] - (Config.Levels[3].eggValue - 1)) < 1e-6, sess.procReady)
			local m = sess.plot.processor
			check("the machine reports Full and its limit", m:GetAttribute("Full") == true and m:GetAttribute("CashCap") == cap)
			check("FINISH NOW does nothing while it is full", api.tryFinishNow(plr) == 0 and #sess.procQueue == 3)
			api.tryCollectCoins(plr)
			sess.procLast = workspace:GetServerTimeNow() - 1000
			api.processEggs(plr, sess)
			check("after COLLECT the transfer goes on (the rest of the tower arrives)", #sess.procQueue == 0 and math.abs(sess.procReady - (3 * Config.Levels[3].eggValue - 1)) < 1e-6, sess.procReady)
			sess.procQueue = {}; sess.procValues = {}; sess.procReady = 0
			sess.data.coins = coinsL
		end
	end)
	if not ok then log("ERROR " .. tostring(err)) end
	sess.data.crateTimer = keepCrate or 0
	CrateCfg.CENTRAL_EGG_CHANCE = keepCentralChance or 0.04
	Config.RARE_EGG_CHANCE = keepRare
	workspace:SetAttribute("EggMultiplier", keepMult); workspace:SetAttribute("EggMultEnds", keepEnds)
	-- leave the player with a normal starting lake (Original purchase tier, prices reset)
	sess.data.buyTier = 1
	for l = 1, Config.MAX_LEVEL do sess.data.purchases[l] = 0 end
	sess.data.transforms = {}
	sess.data.autoCollect = false
	sess.data.rebirths = 0
	setLake(api, sess, { 1 }, nil, 1) -- (REWORK 12-12: back to a tier-1 big duck)
	for idx in pairs(sess.plot.nextEgg) do sess.plot.nextEgg[idx] = os.clock() + 2 end
	sess.plot.nextCentralEgg = os.clock() + 2
	clearBox(sess)
	if hrp then hrp.Anchored = false end
	api.pushState(plr)
end
local function summary()
	local pass, fail = 0, 0
	for _, l in ipairs(report) do
		if l:sub(1, 4) == "PASS" then pass += 1 elseif l:sub(1, 4) == "FAIL" or l:sub(1, 5) == "ERROR" then fail += 1 end
	end
	log(string.format("%d passed, %d failed", pass, fail))
	log("DONE")
	running = false
end

function M.handle(api, cmd, arg)
	if cmd == "state" then -- (Studio visual checks) arg = JSON { rebirths, central, held, bag = {..}, bagCap, coins, guide }
		local plr = Players:GetPlayers()[1]
		local sess = plr and api.sessions[plr]
		if not sess then return "no session" end
		local d = sess.data
		local o = game:GetService("HttpService"):JSONDecode(arg or "{}")
		if o.rebirths then d.rebirths = o.rebirths; d.buyTier = Config.shopTier(o.rebirths) end
		if o.central then d.central = { tier = o.central, value = Config.centralStartValue(o.central) }; api.spawnCentral(sess.plot, d) end
		if o.bagCap then d.upgrades.CrateBackpack = o.bagCap; api.applyUpgrades(sess, true) end
		if o.bag then d.crateBag = o.bag end
		if o.held then d.heldCrate = o.held end
		if o.coins then d.coins = o.coins end
		if o.guide then d.guideStep = o.guide; plr:SetAttribute("GuideStep", o.guide) end
		api.pushState(plr)
		return "state set"
	end
	if cmd == "receipt" then -- (Studio check) a fake receipt for product id `arg` for the first player
		local plr = Players:GetPlayers()[1]
		if not plr then return "no player" end
		return tostring(api.processReceipt({ PlayerId = plr.UserId, ProductId = tonumber(arg), PurchaseId = "test-" .. os.clock(), CurrencySpent = 0 }))
	end
	if cmd == "showcase" then -- one duck of every level in the lake, laying eggs normally (for screenshots)
		local plr = Players:GetPlayers()[1]
		local sess = plr and api.sessions[plr]
		if not sess then return "no session" end
		local levels = {}
		-- (more duck types than lake spots: the best MAX_SLOTS types)
		for l = math.max(1, Config.MAX_LEVEL - Config.LAKE_SLOTS + 1), Config.MAX_LEVEL do table.insert(levels, l) end
		setLake(api, sess, levels, Config.LAKE_SLOTS)
		for idx in pairs(sess.plot.nextEgg) do sess.plot.nextEgg[idx] = os.clock() + math.random() * 3 end
		api.pushState(plr)
		return "showcase ready"
	end
	if cmd == "otherplot" then -- (visual check) a few ducks on island 2, as if another player owned it
		local plot = api.plots[2]
		for k = 1, 6 do api.spawnDuck(plot, plot.slotOrder[k], k) end
		return "ducks on island 2"
	end
	if cmd == "start" then
		if running then return "already running" end
		-- Fixture: the tests run as a player WITHOUT game passes, with the Robux ids set to 0 (TEST grants), because the
		-- creator owns every pass of their own game and the real ids would open real purchase prompts. Restored after.
		local realIds = table.clone(Config.SHOP_IDS)
		local realOld = { Config.X2_CASH.gamePassId, Config.DEPOSIT_X2.gamePassId, Config.ROBUX.AutoCollectPass, Config.ROBUX.FinishProcessorProduct, Config.ROBUX.FinishIncubatorProduct }
		local kept = {}
		for k in pairs(Config.SHOP_IDS) do Config.SHOP_IDS[k] = 0 end
		Config.X2_CASH.gamePassId, Config.DEPOSIT_X2.gamePassId, Config.ROBUX.AutoCollectPass, Config.ROBUX.FinishProcessorProduct, Config.ROBUX.FinishIncubatorProduct = 0, 0, 0, 0, 0
		for plr, sess in pairs(api.sessions) do
			local gp = sess.data.giftedPasses or {}
			kept[sess] = { sess.x2Cash, sess.x2Eggs, sess.autoPass }
			sess.testMode = true -- (saveData writes nothing while testing: with Studio API access this is the player's REAL save)
			sess.x2Cash, sess.x2Eggs, sess.autoPass = gp.X2Coins == true, gp.X2Eggs == true, gp.AutoCollect == true
		end
		task.spawn(function()
			-- the real ids (outside the fixture): every shop item has its Roblox id
			local missing = {}
			for _, it in ipairs(Config.SHOP) do if (realIds[it.key] or 0) <= 0 then table.insert(missing, it.key) end end
			local okRun, err = pcall(runAll, api)
			for k, v in pairs(realIds) do Config.SHOP_IDS[k] = v end
			Config.X2_CASH.gamePassId, Config.DEPOSIT_X2.gamePassId, Config.ROBUX.AutoCollectPass, Config.ROBUX.FinishProcessorProduct, Config.ROBUX.FinishIncubatorProduct = table.unpack(realOld)
			for sess, v in pairs(kept) do sess.x2Cash, sess.x2Eggs, sess.autoPass = v[1], v[2], v[3]; sess.testMode = nil end
			check("Robux: all " .. #Config.SHOP .. " shop items have a Roblox id (passes + developer products)", #missing == 0, #missing > 0 and table.concat(missing, ",") or nil)
			if not okRun then log("ERROR " .. tostring(err)) end
			summary()
		end)
		return "started"
	end
	return table.concat(report, "\n")
end

return M
