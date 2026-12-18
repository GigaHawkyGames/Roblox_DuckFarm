-- Duck Evolution - shop side doors
-- Every stall has a SideDoor with a DoorLeaf model whose pivot is the hinge line.
-- The door opens (turning on the hinge, outwards) when a player comes close and closes again
-- when nobody is near. All doors start closed. Runs on the server so everyone sees the same door.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- the door must be fully open BEFORE a player reaches it, otherwise the swinging leaf pushes them
local OPEN_DISTANCE = 12     -- studs from the doorway centre
local SPEED = math.rad(320)  -- degrees per second while moving (90 degrees in ~0.3 s)

local doors = {}

local function addDoor(door)
	local leaf = door:FindFirstChild("DoorLeaf")
	if not leaf or doors[leaf] then return end
	local closed = leaf:GetPivot()
	local openAngle = leaf:GetAttribute("OpenAngle") or math.rad(90)
	-- doorway centre = middle of the closed leaf
	local cf, size = leaf:GetBoundingBox()
	doors[leaf] = { closed = closed, openAngle = openAngle, angle = 0, centre = cf.Position }
end

for _, d in ipairs(workspace:GetDescendants()) do
	if d.Name == "SideDoor" and d:IsA("Model") then addDoor(d) end
end
workspace.DescendantAdded:Connect(function(d)
	if d.Name == "SideDoor" and d:IsA("Model") then task.defer(addDoor, d) end
end)

local function someoneNear(pos)
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - pos).Magnitude <= OPEN_DISTANCE then return true end
	end
	return false
end

local checkTimer = 0
RunService.Heartbeat:Connect(function(dt)
	checkTimer += dt
	local check = checkTimer >= 0.15
	if check then checkTimer = 0 end
	for leaf, st in pairs(doors) do
		if not leaf.Parent then
			doors[leaf] = nil
		else
			if check then st.target = someoneNear(st.centre) and st.openAngle or 0 end
			local target = st.target or 0
			if st.angle ~= target then
				local step = SPEED * dt
				if math.abs(target - st.angle) <= step then
					st.angle = target
				else
					st.angle += (target > st.angle) and step or -step
				end
				leaf:PivotTo(st.closed * CFrame.Angles(0, st.angle, 0))
			end
		end
	end
end)
