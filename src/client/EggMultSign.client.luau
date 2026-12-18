-- Duck Evolution - EGG MULTIPLIER sign above the central fountain (client, visual only)
-- The sign (BillboardGui "EggMultSign" on Fountain.EggMultAnchor, fixed pixel size so it reads the same from
-- near and far) is in the map; this script fills it from the workspace attributes EggMultiplier
-- (x0.5 .. x1.5, a new value every 30 s from the server) and EggMultEnds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared:WaitForChild("DuckConfig"))
local anchor = workspace:WaitForChild("CentralIsland"):WaitForChild("Fountain"):WaitForChild("EggMultAnchor")
local bb = anchor:WaitForChild("EggMultSign")
local title, bar, sub = bb:WaitForChild("Title"), bb:WaitForChild("Bar"), bb:WaitForChild("Sub")
local fill, inBar = bar:WaitForChild("Fill"), bar:WaitForChild("InBar")
local shown = 0.5
RunService.Heartbeat:Connect(function(dt)
	local v = workspace:GetAttribute("EggMultiplier") or 1
	local ends = workspace:GetAttribute("EggMultEnds") or 0
	local k = math.clamp((v - Config.EGG_MULT_MIN) / (Config.EGG_MULT_MAX - Config.EGG_MULT_MIN), 0, 1)
	shown += (k - shown) * math.min(1, dt * 5)
	fill.Size = UDim2.fromScale(math.max(0.06, shown), 1)
	local vt = (v == math.floor(v)) and tostring(v) or string.format("%.1f", v)
	title.Text = "Egg Multiplier: " .. vt .. "x" .. (v >= Config.EGG_MULT_MAX and " MAX" or "")
	inBar.Text = v > 1 and "DEPOSIT EGGS NOW!" or (v < 1 and "WAIT TO DEPOSIT..." or "NORMAL")
	sub.Text = "Changes in " .. math.max(0, math.ceil(ends - workspace:GetServerTimeNow())) .. "s"
end)
