-- Duck Evolution - SOUNDS (music + sound effects). Only Roblox-licensed audio (APM Music / Pro Sound Effects /
-- DistroKid Official), so every sound plays in any experience. To change a sound: put a new id here.
-- Client only: Sounds.play("buy"). Settings: SoundService attributes SfxOn / MusicOn (Settings window).
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local Sounds = {}

Sounds.MUSIC = { -- the songs of the game (Jukebox at every island entrance); "Shuffle" plays them all, one after the other
	-- (12-08 c: only light "tycoon" songs, like Tycoon Groove / Soft Tycoon Loop / Tides of the Tycoon)
	{ id = 100396566937849, name = "Tycoon Groove" },
	{ id = 131478093847075, name = "Soft Tycoon Loop" },
	{ id = 121246250536450, name = "Tides of the Tycoon" },
	{ id = 111262634889871, name = "Tycoon" },
	{ id = 122528481065996, name = "The Autumn Tycoon" },
	{ id = 100991449241821, name = "Pizza Place Tycoon" },
	{ id = 93790553679365,  name = "Money Maker" },
	{ id = 139894341150948, name = "Day's Work" },
}
Sounds.MUSIC_VOLUME = 0.25

-- volume, speed (PlaybackSpeed), jitter (random +/- speed so repeats don't sound the same), gap (min seconds between plays)
Sounds.SFX = {
	-- eq = { high, mid, low } dB (EqualizerSoundEffect): a negative "high" takes the sharp edge off
	pickup     = { id = 17669542615, volume = 0.3, speed = 1.0, jitter = 0.08, gap = 0.06, eq = { -7, 0, 2 } }, -- egg into the basket (soft dry pop; 12-08 b)
	buy        = { id = 9068554227, volume = 0.35, speed = 1.05, jitter = 0.06, gap = 0.25, eq = { -4, 0, 0 } }, -- BUY ducks (a duck quack; 12-08 b)
	collect    = { id = 9113849492, volume = 0.6,  speed = 1.0,  jitter = 0.05, gap = 0.2 },  -- COLLECT coins (coins jingle)
	discover   = { id = 9116395089, volume = 0.28, speed = 1.0,  jitter = 0,    gap = 1 },    -- a NEW duck in the Duck Index (soft magic chime; 12-08)
	tick       = { id = 136108770017536, volume = 0.28, speed = 1.0, jitter = 0.04, gap = 0.03 }, -- Lucky Wheel: one tick per slice that passes (slows down with the wheel)
	incubated  = { id = 9116394545, volume = 0.6,  speed = 1.0,  jitter = 0,    gap = 1 },    -- the incubator finished (magic chime)
	crateBreak = { id = 112635317970990, volume = 0.5, speed = 0.9, jitter = 0.03, gap = 0.3, eq = { -5, 0, 2 } }, -- the crate bursts open (soft long pop; 12-08 b)
}

if RunService:IsClient() then
	local folder = SoundService:FindFirstChild("DuckSfx") or Instance.new("Folder")
	folder.Name = "DuckSfx"
	folder.Parent = SoundService
	local cache, last, hold = {}, {}, {}
	local function sound(name)
		local def = Sounds.SFX[name]
		if not def then return nil end
		local s = cache[name]
		if not s then
			s = Instance.new("Sound")
			s.Name = name
			s.SoundId = "rbxassetid://" .. def.id
			s.Volume = def.volume
			if def.eq then
				local e = Instance.new("EqualizerSoundEffect")
				e.HighGain, e.MidGain, e.LowGain = def.eq[1], def.eq[2], def.eq[3]
				e.Parent = s
			end
			s.Parent = folder
			cache[name] = s
		end
		return s, def
	end
	for name in pairs(Sounds.SFX) do sound(name) end -- (created at once so they are loaded before the first play)
	-- Settings > Sound Effects slider (SoundService.SfxVol 0..1; 0.8 = normal volume)
	function Sounds.volume() return (tonumber(SoundService:GetAttribute("SfxVol")) or 0.8) / 0.8 end
	function Sounds.enabled() return SoundService:GetAttribute("SfxOn") ~= false and Sounds.volume() > 0 end
	-- hold(name, secs): don't play this sound for a while (the hatch animation plays "discover" itself)
	function Sounds.hold(name, secs) hold[name] = os.clock() + secs end
	function Sounds.play(name, force)
		if not Sounds.enabled() then return end
		local s, def = sound(name)
		if not s then return end
		local now = os.clock()
		if not force and hold[name] and now < hold[name] then return end
		if now - (last[name] or -1e9) < (def.gap or 0) then return end
		last[name] = now
		local c = s:Clone() -- (a copy, so quick repeats overlap instead of cutting each other)
		c.Volume = def.volume * Sounds.volume()
		c.PlaybackSpeed = (def.speed or 1) + (math.random() * 2 - 1) * (def.jitter or 0)
		c.Parent = folder
		c:Play()
		c.Ended:Once(function() c:Destroy() end)
		if def.cut then -- (only the start of the sound, with a short fade)
			task.delay(def.cut, function()
				if c.Parent then game:GetService("TweenService"):Create(c, TweenInfo.new(0.15), { Volume = 0 }):Play() end
				task.wait(0.16)
				if c.Parent then c:Destroy() end
			end)
		end
		task.delay(8, function() if c.Parent then c:Destroy() end end)
	end
end

return Sounds
