-- Duck Evolution - LOCAL TIME OF DAY: morning, noon, afternoon and night follow the player's OWN clock and
-- time zone (os.date on the client). Every player can see a different time. Changes are smooth (tweens).
--   morning 06:00-11:00, noon 11:00-15:00, afternoon 15:00-19:00, night 19:00-06:00
-- Lamps / glow (the same things the server DayNight script handles) are switched here, locally, at night.
-- Lighting.TestPhase (DAY / NIGHT test button) forces a phase.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
-- a colour grade per phase (created here, on this client only): warm sunrise / neutral noon / orange sunset / cool night
local tint = Lighting:FindFirstChild("PhaseTint") or Instance.new("ColorCorrectionEffect")
tint.Name = "PhaseTint"
tint.Parent = Lighting
local BASE = { Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	ExposureCompensation = Lighting.ExposureCompensation }
local ATMO = atmosphere and { Color = atmosphere.Color, Decay = atmosphere.Decay, Glare = atmosphere.Glare, Haze = atmosphere.Haze, Density = atmosphere.Density, Offset = atmosphere.Offset }
local rgb = Color3.fromRGB
-- the whole game is a little brighter than before (ambient + exposure), without washing the colours out
-- 12-08: the look of the user's reference video (Lighting in Studio = noon: Ambient 225,170,240 lavender, Brightness 2,
-- ColorShift_Top 235,202,162, OutdoorAmbient 97,76,107, EnvSpecular 0.3, LightingStyle Soft, Cartoon Sky, ColorCorrection
-- brightness 0.05 / contrast 0.1 / saturation 0.2). Morning / afternoon / night are variations of that same palette.
local PRESET = {
	-- MORNING: low sun, pink-lilac light
	morning = { ClockTime = 7.4, Brightness = BASE.Brightness * 0.72, Ambient = rgb(178, 148, 198), OutdoorAmbient = rgb(92, 74, 104),
		EnvironmentDiffuseScale = BASE.EnvironmentDiffuseScale * 0.85, EnvironmentSpecularScale = BASE.EnvironmentSpecularScale, ExposureCompensation = -0.12 }, -- (12-08 b: a bit darker)
	-- NOON: exactly the Studio settings (the video)
	noon = { ClockTime = 14, Brightness = BASE.Brightness, Ambient = BASE.Ambient, OutdoorAmbient = BASE.OutdoorAmbient,
		EnvironmentDiffuseScale = BASE.EnvironmentDiffuseScale, EnvironmentSpecularScale = BASE.EnvironmentSpecularScale, ExposureCompensation = BASE.ExposureCompensation },
	-- AFTERNOON: the sun is setting - warm pink / orange
	afternoon = { ClockTime = 17.6, Brightness = BASE.Brightness * 0.85, Ambient = rgb(238, 168, 185), OutdoorAmbient = rgb(128, 82, 92),
		EnvironmentDiffuseScale = BASE.EnvironmentDiffuseScale, EnvironmentSpecularScale = BASE.EnvironmentSpecularScale, ExposureCompensation = 0 },
	-- NIGHT: dark lilac-blue but readable; the string lights and the lake glow do the rest
	night = { ClockTime = 22.5, Brightness = 1.1, Ambient = rgb(98, 88, 145), OutdoorAmbient = rgb(72, 72, 122),
		EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.3, ExposureCompensation = 0 },
}
local ATMO_PHASE = ATMO and {
	morning = { Color = rgb(255, 214, 220), Decay = rgb(160, 175, 235), Glare = 0.25, Haze = 1.2, Density = 0.3, Offset = 0.22 },
	noon = ATMO,
	afternoon = { Color = rgb(255, 175, 130), Decay = rgb(215, 110, 120), Glare = 1.4, Haze = 2, Density = 0.34, Offset = 0.2 },
	night = { Color = rgb(85, 90, 145), Decay = rgb(35, 36, 75), Glare = 0, Haze = 1, Density = ATMO.Density, Offset = ATMO.Offset },
}
-- (the main grade is Lighting.ColorCorrection; this only adds a light tint for the time of day)
local TINT = {
	morning = { TintColor = rgb(255, 245, 245), Saturation = 0, Brightness = 0 },
	noon = { TintColor = rgb(255, 255, 255), Saturation = 0, Brightness = 0 },
	afternoon = { TintColor = rgb(255, 232, 215), Saturation = 0.03, Brightness = 0 },
	night = { TintColor = rgb(225, 228, 255), Saturation = -0.05, Brightness = 0.01 },
}

local function phaseFromClock()
	local t = os.date("*t") -- (local time of THIS player's device)
	local h = t.hour + t.min / 60
	if h >= 6 and h < 11 then return "morning" end
	if h >= 11 and h < 15 then return "noon" end
	if h >= 15 and h < 19 then return "afternoon" end
	return "night"
end

-- lamps at night (local copy of the server rule)
local GLASS_OFF = rgb(215, 212, 200)
local isNight = false
local function onCharacter(o)
	for _, p in ipairs(Players:GetPlayers()) do if p.Character and o:IsDescendantOf(p.Character) then return true end end
	return false
end
local function apply(o)
	if o:IsA("Highlight") and o.Name == "NightGlow" then
		o.Enabled = isNight
	elseif o:IsA("BasePart") and o.Name == "GlowTile" then
		o.Transparency = isNight and 0.8 or 1 -- (the lake glows blue at night)
	elseif (o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("SurfaceLight")) and not onCharacter(o) then
		o.Enabled = isNight
	elseif o:IsA("BasePart") and o.Name == "Light" then
		local model = o:FindFirstAncestorOfClass("Model")
		if model and (model.Name == "Lamp" or model.Name == "Lantern" or model.Name == "ShopLantern") then
			local nightColor = o:GetAttribute("NightColor")
			if isNight then
				o.Material = Enum.Material.Neon
				if nightColor then o.Color = nightColor end
			else
				o.Material = Enum.Material.SmoothPlastic
				o.Color = GLASS_OFF
			end
		end
	end
end
workspace.DescendantAdded:Connect(function(o) task.defer(apply, o) end)

local current
local function setPhase(p, instant)
	if p == current then return end
	current = p
	Lighting:SetAttribute("LocalPhase", p)
	local info = TweenInfo.new(instant and 0 or 4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	-- ClockTime always moves forward (night 22.5 -> morning 8.2 goes through 24)
	local want = PRESET[p]
	local props = table.clone(want)
	props.ClockTime = nil
	TweenService:Create(Lighting, info, props):Play()
	local from, to = Lighting.ClockTime, want.ClockTime
	if instant then
		Lighting.ClockTime = to
	else
		if to < from then to += 24 end
		local nv = Instance.new("NumberValue"); nv.Value = from
		nv.Changed:Connect(function(v) Lighting.ClockTime = v % 24 end)
		local tw = TweenService:Create(nv, info, { Value = to })
		tw.Completed:Connect(function() nv:Destroy() end)
		tw:Play()
	end
	TweenService:Create(tint, info, TINT[p]):Play()
	if atmosphere and ATMO_PHASE then TweenService:Create(atmosphere, info, ATMO_PHASE[p]):Play() end
	local night = p == "night"
	if night ~= isNight then
		isNight = night
		task.delay(instant and 0 or 2, function() for _, o in ipairs(workspace:GetDescendants()) do apply(o) end end)
	end
end

local function update(instant)
	-- PreviewPhase: set locally by the test panel's phase buttons (only this player sees it); TestPhase: the server test
	-- PlayerPhase (12-11): the player's own choice in Settings (nil = their own clock / time zone, the default)
	setPhase(Lighting:GetAttribute("PreviewPhase") or Lighting:GetAttribute("TestPhase") or Lighting:GetAttribute("PlayerPhase") or phaseFromClock(), instant)
end
task.wait(1)
for _, o in ipairs(workspace:GetDescendants()) do apply(o) end
update(true)
Lighting:GetAttributeChangedSignal("TestPhase"):Connect(function() update(false) end)
Lighting:GetAttributeChangedSignal("PreviewPhase"):Connect(function() update(false) end)
Lighting:GetAttributeChangedSignal("PlayerPhase"):Connect(function() update(false) end)
while true do
	task.wait(30)
	update(false)
end
