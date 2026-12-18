-- Duck Evolution - overlap / z-fighting checker (edit-time tool)
-- local zf, ov, n = require(game.ServerStorage.Tools.OverlapChecker).run(workspace)
--
-- Reports:
--  * ZFIGHT: two parts share a face plane facing the same way and the faces overlap
--  * OVERLAP: two parts interpenetrate (ignored inside one "unit" such as a duck or a tree,
--             where the pieces are meant to be glued together)

local M = {}

-- invisible collision-only parts that may cross other geometry (e.g. the solid ocean surface)
M.IGNORE_NAMES = { OceanSurface = true, FXShell = true, FXShellOuter = true }

local UNIT_NAMES = {
	MiniDuck = true, Duck = true, DuckVendor = true, Tree = true, PineTree = true, Bush = true,
	Rocks = true, Lamp = true, Lantern = true, Mushroom = true, GrassTuft = true, EggNest = true,
	DuckStatue = true, GiantEgg = true, Bench = true, Signpost = true, Weathervane = true,
	DuckTemplate = true, Egg = true, DuckCrate = true, FusionMachine = true, Incubator = true,
}

local function unitOf(p)
	local node = p.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and (UNIT_NAMES[node.Name] or node:GetAttribute("IsDuck")) then return node end
		node = node.Parent
	end
	return nil
end

local function isBlock(p)
	return p.ClassName == "Part" and p.Shape == Enum.PartType.Block
end

local function axisAligned(rel)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = rel:GetComponents()
	for _, v in ipairs({ r00, r01, r02, r10, r11, r12, r20, r21, r22 }) do
		local a = math.abs(v)
		if a > 1e-3 and math.abs(a - 1) > 1e-3 then return false end
	end
	return true
end

local function boxInA(a, b)
	local rel = a.CFrame:ToObjectSpace(b.CFrame)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = rel:GetComponents()
	local h = b.Size / 2
	local ex = math.abs(r00) * h.X + math.abs(r01) * h.Y + math.abs(r02) * h.Z
	local ey = math.abs(r10) * h.X + math.abs(r11) * h.Y + math.abs(r12) * h.Z
	local ez = math.abs(r20) * h.X + math.abs(r21) * h.Y + math.abs(r22) * h.Z
	local c = rel.Position
	return Vector3.new(c.X - ex, c.Y - ey, c.Z - ez), Vector3.new(c.X + ex, c.Y + ey, c.Z + ez)
end

function M.run(root, opts)
	opts = opts or {}
	local skip = opts.skip or function(d) return M.IGNORE_NAMES[d.Name] == true end -- (see/glow-through parts on purpose)
	local parts = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsA("Terrain") and d.Transparency < 1 and not skip(d) then
			table.insert(parts, d)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { root }

	local seen = {}
	local zf, ov = {}, {}
	local id = {}
	for i, p in ipairs(parts) do id[p] = i end
	for n, a in ipairs(parts) do
		for _, b in ipairs(workspace:GetPartBoundsInBox(a.CFrame, a.Size + Vector3.new(0.02, 0.02, 0.02), params)) do
			local ib = id[b]
			if ib and ib > n then
				local key = n .. ":" .. ib
				if not seen[key] then
					seen[key] = true
					local rel = a.CFrame:ToObjectSpace(b.CFrame)
					if axisAligned(rel) then
						local aMin, aMax = -a.Size / 2, a.Size / 2
						local bMin, bMax = boxInA(a, b)
						local o = {
							math.min(aMax.X, bMax.X) - math.max(aMin.X, bMin.X),
							math.min(aMax.Y, bMax.Y) - math.max(aMin.Y, bMin.Y),
							math.min(aMax.Z, bMax.Z) - math.max(aMin.Z, bMin.Z),
						}
						local A0 = { aMin.X, aMin.Y, aMin.Z }
						local A1 = { aMax.X, aMax.Y, aMax.Z }
						local B0 = { bMin.X, bMin.Y, bMin.Z }
						local B1 = { bMax.X, bMax.Y, bMax.Z }
						-- coplanar same-facing faces with overlapping area (flat block faces only)
						if isBlock(a) and isBlock(b) then
							for ax = 1, 3 do
								local o1, o2 = o[ax % 3 + 1], o[(ax + 1) % 3 + 1]
								if o1 > 0.01 and o2 > 0.01 and (math.abs(A1[ax] - B1[ax]) < 0.004 or math.abs(A0[ax] - B0[ax]) < 0.004) then
									table.insert(zf, a:GetFullName() .. "  <->  " .. b:GetFullName())
									break
								end
							end
						end
						-- (only blocks: a wedge's bounding box is not its shape)
						if isBlock(a) and isBlock(b) and o[1] > 0.02 and o[2] > 0.02 and o[3] > 0.02 then
							local ua, ub = unitOf(a), unitOf(b)
							if not (ua and ua == ub) then
								table.insert(ov, a:GetFullName() .. "  <->  " .. b:GetFullName())
							end
						end
					end
				end
			end
		end
		if n % 400 == 0 then task.wait() end
	end
	return zf, ov, #parts
end

-- Exact geometry test for every pair of parts (any rotation, wedges included).
-- Pairs inside the same decorative unit are ignored.
function M.intersections(root)
	local parts = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsA("Terrain") and d.Transparency < 1 then table.insert(parts, d) end
	end
	local params = OverlapParams.new()
	local hits, seen = {}, {}
	for n, a in ipairs(parts) do
		for _, b in ipairs(workspace:GetPartsInPart(a, params)) do
			if b ~= a and not b:IsA("Terrain") and b.Transparency < 1 then
				local ua, ub = unitOf(a), unitOf(b)
				if not (ua and ua == ub) then
					local ia, ib = a:GetDebugId(), b:GetDebugId()
					local key = ia < ib and ia .. ib or ib .. ia
					if not seen[key] then
						seen[key] = true
						table.insert(hits, a:GetFullName() .. "  <->  " .. b:GetFullName())
					end
				end
			end
		end
		if n % 500 == 0 then task.wait() end
	end
	return hits
end

-- Groups "A.B.C.Name <-> X.Y.Name" lines by their last two path segments so the report stays short
function M.summarize(list, maxLines)
	local groups, order = {}, {}
	for _, line in ipairs(list) do
		local l, r = line:match("^(.-)  <%->  (.-)$")
		local function short(path)
			local parts = string.split(path, ".")
			return (parts[#parts - 1] or "") .. "." .. parts[#parts]
		end
		local k = short(l) .. " <-> " .. short(r)
		if not groups[k] then groups[k] = { n = 0, example = line }; table.insert(order, k) end
		groups[k].n += 1
	end
	table.sort(order, function(x, y) return groups[x].n > groups[y].n end)
	local out = {}
	for i = 1, math.min(#order, maxLines or 40) do
		local g = groups[order[i]]
		table.insert(out, g.n .. "x  " .. order[i] .. "   e.g. " .. g.example)
	end
	return table.concat(out, "\n")
end

return M
