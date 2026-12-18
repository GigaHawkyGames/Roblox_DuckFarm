-- Duck Evolution - DAY / NIGHT (the only lighting system of the game)
--  * Lights: while Lighting.ClockTime is between DAY_START and DAY_END every PointLight, SpotLight and
--    SurfaceLight of the map is off; at night they are on. Light objects and lamps are never removed.
--  * Toggle (Remotes.ToggleDayNight, DAY / NIGHT test button): smoothly tweens the whole environment
--    (ClockTime, brightness, ambient colours, atmosphere) between the day and the night presets.
--    The lamps switch on/off by themselves when the clock passes sunset/sunrise during the tween.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local DAY_START, DAY_END = 6.5, 17.5

local function isLight(o)
	return o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("SurfaceLight")
end

-- lights carried by player avatars are left alone
local function onCharacter(o)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and o:IsDescendantOf(p.Character) then return true end
	end
	return false
end

local function isDay()
	local t = Lighting.ClockTime
	return t >= DAY_START and t < DAY_END
end

local day = isDay()

-- the glowing "bulb" part of every lamp post / lantern: Neon + warm colour at night,
-- plain glass (no glow at all) during the day
local GLASS_OFF = Color3.fromRGB(215, 212, 200)
local function isBulb(o)
	if not (o:IsA("BasePart") and o.Name == "Light") then return false end
	local model = o:FindFirstAncestorOfClass("Model")
	return model ~= nil and (model.Name == "Lamp" or model.Name == "Lantern" or model.Name == "ShopLantern")
end

local function apply(o)
	if o:IsA("Highlight") and o.Name == "NightGlow" then
		o.Enabled = not day -- the giant fountain duck glows softly only at night
	elseif o:IsA("BasePart") and o.Name == "GlowTile" then
		-- blue glow discs on the lakes: faint at night, completely invisible during the day
		o.Transparency = day and 1 or 0.9
	elseif isLight(o) and not onCharacter(o) then
		o.Enabled = not day
	elseif isBulb(o) then
		if o:GetAttribute("NightColor") == nil then o:SetAttribute("NightColor", o.Color) end
		if day then
			o.Material = Enum.Material.SmoothPlastic
			o.Color = GLASS_OFF
		else
			o.Material = Enum.Material.Neon
			o.Color = o:GetAttribute("NightColor")
		end
	end
end

for _, o in ipairs(workspace:GetDescendants()) do apply(o) end
workspace.DescendantAdded:Connect(apply) -- new lights (ducks with lamps, rebuilt plots...)

local function update()
	local now = isDay()
	if now ~= day then
		day = now
		for _, o in ipairs(workspace:GetDescendants()) do apply(o) end
	end
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)

------------------------------------------------------------
-- Day / night toggle
------------------------------------------------------------
local TweenService = game:GetService("TweenService")
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

-- the day preset is whatever the place is set to now
local DAY_PRESET = {
	ClockTime = (isDay() and Lighting.ClockTime) or 14.5,
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	ExposureCompensation = Lighting.ExposureCompensation,
}
local NIGHT_PRESET = {
	ClockTime = 22.5,
	Brightness = 1,
	Ambient = Color3.fromRGB(35, 40, 62),
	OutdoorAmbient = Color3.fromRGB(60, 68, 110),
	EnvironmentDiffuseScale = 0.35,
	EnvironmentSpecularScale = 0.35,
	ExposureCompensation = -0.2,
}
local ATMO_DAY = atmosphere and { Color = atmosphere.Color, Decay = atmosphere.Decay, Glare = atmosphere.Glare, Haze = atmosphere.Haze }
local ATMO_NIGHT = { Color = Color3.fromRGB(70, 80, 120), Decay = Color3.fromRGB(20, 24, 45), Glare = 0, Haze = 1 }

local TRANSITION = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local night = not isDay()
local busyUntil = 0
Lighting:SetAttribute("IsNight", night)

local function setNight(wantNight)
	night = wantNight
	Lighting:SetAttribute("IsNight", night)
	TweenService:Create(Lighting, TRANSITION, night and NIGHT_PRESET or DAY_PRESET):Play()
	if atmosphere and ATMO_DAY then
		TweenService:Create(atmosphere, TRANSITION, night and ATMO_NIGHT or ATMO_DAY):Play()
	end
end

-- The time of day is now LOCAL to every player (StarterPlayerScripts.LocalDayNight: morning / noon /
-- afternoon / night from the player's own clock and time zone). The DAY / NIGHT test button only sets
-- Lighting.TestPhase (cycles morning > noon > afternoon > night > real time); the clients follow it.
local PHASES = { "morning", "noon", "afternoon", "night" }
Remotes.ToggleDayNight.OnServerEvent:Connect(function(player)
	-- (test button: it changes the sky for EVERYONE, so only in Studio / for the game's creator)
	if not (game:GetService("RunService"):IsStudio() or player.UserId == game.CreatorId) then return end
	if os.clock() < busyUntil then return end
	busyUntil = os.clock() + 1
	local cur = Lighting:GetAttribute("TestPhase")
	local idx = table.find(PHASES, cur)
	Lighting:SetAttribute("TestPhase", (idx == nil and PHASES[1]) or PHASES[idx + 1]) -- (after night: nil = real time)
end)
