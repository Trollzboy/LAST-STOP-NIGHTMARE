--[[
	What is heard when something happens to the night, to the crew or to the player: the cues of the server, the
	clock, the end of a shift, the heart, and the captions. Places and things are in the other sound controllers.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local SoundConfig = require(Shared.Config.SoundConfig)
local Progress = require(Shared.Logic.Progress)
local Pulse = require(Shared.Logic.Pulse)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local ProgressView = require(Client.ProgressView)
local Ear = require(Client.Audio.Ear)
local Sounds = require(Client.Audio.Sounds)
local NoticeController = require(script.Parent.NoticeController)
local ShiftClock = require(script.Parent.ShiftClock)

local CLOCK_SECONDS = 0.25
local STROKES = 1.5 -- seconds from one stroke of the clock to the next
local LAST_SECONDS = 5 -- of the countdown are counted aloud
local NOT_ABOUT_US = { Seen = -8, Caught = -9 } -- dB, when it happens to somebody else
local END_WAITS = 0.7 -- seconds: the curtain and the results come first
local REWARD_WAITS = 2.2
local CAPTION_AGAIN = 5 -- seconds before the same caption is shown again
local BESIDE = math.rad(40)
local HERE = 6 -- studs

local SoundController = {}

local function onCue(name: string)
	local spec = SoundConfig.Sounds[name]
	if not spec then
		return
	end
	local player = Players.LocalPlayer
	local isAboutUs = player:GetAttribute("Hunted") or player:GetAttribute("Downed")
	Sounds.play(name, { level = if isAboutUs then 0 else NOT_ABOUT_US[name] })
end

-- The clock strikes on the hour, once for every hour, and the countdown is heard.
local function watchClock()
	local lastHour, lastCount = nil, nil
	while true do
		task.wait(CLOCK_SECONDS)
		local hour = ShiftClock.hour()
		local whole = hour and math.floor(hour)
		if whole and lastHour and whole > lastHour and SharedState.get("State") == "Shift" then
			for i = 0, whole - 1 do
				task.delay(i * STROKES, function()
					if not SharedState.get("Danger") and SharedState.get("State") == "Shift" then
						Sounds.play("Hour")
					end
				end)
			end
		end
		lastHour = whole

		local endsAt = SharedState.get("StateEndsAt")
		local left = nil
		if endsAt and SharedState.get("State") == "Intermission" then
			left = math.ceil(endsAt - workspace:GetServerTimeNow())
			if left ~= lastCount and left >= 1 and left <= LAST_SECONDS then
				Sounds.play("Count")
			end
		end
		lastCount = left
	end
end

local function watchShift()
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") == "Shift" then
			Sounds.play("NightBegins")
		end
	end)
	Net.remote(Net.Names.ShiftResults).OnClientEvent:Connect(function(summary)
		task.delay(END_WAITS, Sounds.play, if summary.outcome == "Survived" then "Survived" else "Failed")
	end)
end

-- A new level or achievement, and something bought.
local function watchProgress()
	local level, achievements, upgrades = nil, 0, 0
	local function count(list: { [any]: any }): number
		local sum = 0
		for _, value in list do
			sum += if type(value) == "number" then value else 1
		end
		return sum
	end
	ProgressView.onChanged(function()
		if not ProgressView.isLoaded() then
			return
		end
		local profile = ProgressView.profile()
		local newLevel = Progress.level(profile.xp)
		local newAchievements, newUpgrades = count(profile.achievements), count(profile.upgrades)
		if level then
			if newUpgrades > upgrades then
				Sounds.play("Buy")
			elseif newLevel > level or newAchievements > achievements then
				task.delay(REWARD_WAITS, Sounds.play, "Reward")
			end
		end
		level, achievements, upgrades = newLevel, newAchievements, newUpgrades
	end)
end

local function startHeart()
	local player, pulse = Players.LocalPlayer, Pulse.new()
	RunService.RenderStepped:Connect(function(dt: number)
		local isDown = player:GetAttribute("Downed") ~= nil
		local danger = if isDown then nil else SharedState.get("Danger")
		local level = pulse:update(dt, danger, not isDown and player:GetAttribute("Hunted") == true)
		if level and not isDown then
			Sounds.play("Heartbeat", { level = level })
		end
	end)
end

---------------------------------------------------------------- captions

-- "on the left", as the player hears it.
local function directionOf(at: Vector3?): string
	if not at then
		return ""
	end
	local gap = Ear.at():PointToObjectSpace(at)
	if gap.Magnitude < HERE then
		return ", here"
	end
	local angle = math.atan2(gap.X, -gap.Z) -- 0 is ahead, right is above 0
	if math.abs(angle) < BESIDE then
		return ", ahead"
	elseif math.abs(angle) > math.pi - BESIDE then
		return ", behind you"
	end
	return if angle > 0 then ", on the right" else ", on the left"
end

local function startCaptions()
	local shownAt: { [string]: number } = {}
	Sounds.onHeard(function(name: string, at: Vector3?)
		if not Sounds.wantsCaptions() or os.clock() - (shownAt[name] or -math.huge) < CAPTION_AGAIN then
			return
		end
		shownAt[name] = os.clock()
		NoticeController.show(SoundConfig.Sounds[name].Caption .. directionOf(at), "Sound")
	end)
end

function SoundController.start()
	if not Sounds.isReady() then
		return
	end
	Net.remote(Net.Names.Cue).OnClientEvent:Connect(onCue)
	watchShift()
	watchProgress()
	startHeart()
	startCaptions()
	task.spawn(watchClock)
end

return SoundController
