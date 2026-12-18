-- Duck Evolution - background music + sound effects (client). Sound list: ReplicatedStorage.Shared.Sounds
--   * music: the playlist in a loop, fading between songs (Settings > Music turns it off)
--   * buy / deposit / collect: Remotes.Sfx from the server (only after the action really happened)
--   * discover: the Duck Index gained a duck (Discovered attribute)       * incubated: your incubator is READY
--   (egg pickup: MainUI on Remotes.EggCollected; crate break: CrateMenu during the hatch animation)
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sounds = require(ReplicatedStorage.Shared:WaitForChild("Sounds"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

if SoundService:GetAttribute("SfxOn") == nil then SoundService:SetAttribute("SfxOn", true) end
if SoundService:GetAttribute("MusicOn") == nil then SoundService:SetAttribute("MusicOn", true) end

-- MUSIC -------------------------------------------------------------------------------------------
local music = Instance.new("Sound")
music.Name = "DuckMusic"
music.Volume = 0
music.Parent = SoundService
-- JUKEBOX (SoundService attributes; the Jukebox window changes them, the server keeps them in the save):
--   MusicLoop (bool): the song repeats    MusicFavs (bitmask): favourite songs    MusicFavOnly (bool): only favourites
--   MusicPlay = "n:nonce": play song n now    MusicTrack: the song playing now (shown in the window)
-- Every join starts with the FIRST song of the list (the first favourite when "favourites only" is on).
local function isFav(n) local m = tonumber(SoundService:GetAttribute("MusicFavs")) or 0; return math.floor(m / 2 ^ (n - 1)) % 2 == 1 end
local function playlist()
	local list = {}
	if SoundService:GetAttribute("MusicFavOnly") then
		for n = 1, #Sounds.MUSIC do if isFav(n) then table.insert(list, n) end end
	end
	if #list == 0 then for n = 1, #Sounds.MUSIC do table.insert(list, n) end end
	return list
end
local track = 1
local function nextTrack()
	if SoundService:GetAttribute("MusicLoop") then return track end
	local list = playlist()
	for _, n in ipairs(list) do if n > track then return n end end -- (the next song of the list after this one)
	return list[1]
end
local function musicOn() return SoundService:GetAttribute("MusicOn") ~= false end
-- Settings > Music slider (SoundService.MusicVol 0..1; 0.7 = the normal volume)
local function musicVolume() return Sounds.MUSIC_VOLUME * (tonumber(SoundService:GetAttribute("MusicVol")) or 0.7) / 0.7 end
local function fadeTo(v, t)
	TweenService:Create(music, TweenInfo.new(t or 1.5), { Volume = v }):Play()
end
local function playTrack()
	local tr = Sounds.MUSIC[track]
	SoundService:SetAttribute("MusicTrack", track)
	music.SoundId = "rbxassetid://" .. tr.id
	music.TimePosition = 0
	music.Volume = 0
	music:Play()
	if musicOn() then fadeTo(musicVolume(), 2) end
end
music.Ended:Connect(function()
	track = nextTrack()
	playTrack()
end)
SoundService:GetAttributeChangedSignal("MusicPlay"):Connect(function()
	local n = tonumber((tostring(SoundService:GetAttribute("MusicPlay") or "")):match("^(%d+)"))
	if not n or not Sounds.MUSIC[n] then return end
	track = n
	fadeTo(0, 0.4) -- (short fade out, then the chosen song)
	task.delay(0.45, playTrack)
end)
-- the saved loop / favourites (set by the server with the other settings)
local loadedJuke = false
local function loadJuke()
	if loadedJuke or player:GetAttribute("SetFavs") == nil then return end
	loadedJuke = true
	SoundService:SetAttribute("MusicLoop", player:GetAttribute("SetLoop") == true)
	SoundService:SetAttribute("MusicFavOnly", player:GetAttribute("SetFavOnly") == true)
	SoundService:SetAttribute("MusicFavs", tonumber(player:GetAttribute("SetFavs")) or 0)
end
player:GetAttributeChangedSignal("SetFavs"):Connect(loadJuke)
loadJuke()
-- the records on the jukeboxes turn while the music plays
local RunService = game:GetService("RunService")
local ang = 0
RunService.Heartbeat:Connect(function(dt)
	if not music.IsPlaying then return end
	ang = (ang + dt * 3.4) % (math.pi * 2)
	for i = 1, 6 do
		local isl = workspace:FindFirstChild("PlayerIsland" .. i)
		local jb = isl and isl:FindFirstChild("Jukebox")
		local rec = jb and jb:FindFirstChild("Record")
		local cam = workspace.CurrentCamera
		if rec and rec.PrimaryPart and cam and (rec.PrimaryPart.Position - cam.CFrame.Position).Magnitude < 160 then -- (only the ones you can see)
			local base = rec:GetAttribute("Base")
			if typeof(base) ~= "CFrame" then base = rec:GetPivot(); rec:SetAttribute("Base", base) end
			rec:PivotTo(base * CFrame.Angles(0, ang * 0.35, 0)) -- (the record trophy turns slowly around its upright axis)
		end
	end
end)
local function refreshVolume() fadeTo(musicOn() and musicVolume() or 0, 0.3) end
SoundService:GetAttributeChangedSignal("MusicOn"):Connect(refreshVolume)
SoundService:GetAttributeChangedSignal("MusicVol"):Connect(refreshVolume)
task.delay(2, function()
	for _ = 1, 30 do if loadedJuke then break end task.wait(0.2) end -- (wait a moment for the saved favourites)
	track = playlist()[1] -- (always the first song when you join)
	playTrack()
end)

-- SERVER EVENTS -----------------------------------------------------------------------------------
local ALLOWED = { buy = true, collect = true } -- (no deposit sound: removed 12-08)
Remotes:WaitForChild("Sfx").OnClientEvent:Connect(function(name)
	if ALLOWED[name] then Sounds.play(name) end
end)

-- NEW DUCK in the Duck Index ----------------------------------------------------------------------
local function discoveredCount()
	local ok, t = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Discovered") or "[]")
	local n = 0
	if ok and type(t) == "table" then for _, v in pairs(t) do if v == true then n += 1 end end end
	return n
end
local known
task.delay(3, function() known = discoveredCount() end) -- (the first value is the save, not a new duck)
player:GetAttributeChangedSignal("Discovered"):Connect(function()
	local n = discoveredCount()
	if known and n > known then Sounds.play("discover") end
	if known then known = math.max(known, n) end
end)
player:GetAttributeChangedSignal("Rebirths"):Connect(function() known = discoveredCount() end)

-- INCUBATOR READY (your own island) -------------------------------------------------------------------
local watched, conn
local function watchIncubator()
	local i = player:GetAttribute("Plot")
	local isl = i and workspace:FindFirstChild("PlayerIsland" .. i)
	local inc = isl and isl:FindFirstChild("Machines") and isl.Machines:FindFirstChild("Incubator")
	if inc == watched then return end
	if conn then conn:Disconnect(); conn = nil end
	watched = inc
	if not inc then return end
	local state = inc:GetAttribute("IncState")
	conn = inc:GetAttributeChangedSignal("IncState"):Connect(function()
		local s = inc:GetAttribute("IncState")
		if s == "ready" and state == "busy" then Sounds.play("incubated") end
		state = s
	end)
end
player:GetAttributeChangedSignal("Plot"):Connect(watchIncubator)
task.spawn(function()
	while true do watchIncubator(); task.wait(3) end -- (streaming: the island can arrive later)
end)
