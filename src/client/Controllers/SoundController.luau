-- Plays the sounds in SoundConfig. A sound with no id yet is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local SoundConfig = require(Shared.Config.SoundConfig)
local Net = require(Shared.Net)

local SoundController = {}

local sounds: { [string]: Sound } = {}

local function get(name: string): Sound?
	local config = SoundConfig[name]
	if not config or config.Id == "" then
		return nil
	end
	if not sounds[name] then
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = config.Id
		sound.Volume = config.Volume
		sound.PlaybackSpeed = config.Speed
		sound.Parent = SoundService
		sounds[name] = sound
	end
	return sounds[name]
end

function SoundController.play(name: string)
	local sound = get(name)
	if sound then
		sound:Play()
	end
end

-- Starts, changes the speed of, or stops a sound that repeats.
function SoundController.loop(name: string, isOn: boolean, speed: number?)
	local sound = get(name)
	if not sound then
		return
	end
	sound.Looped = true
	sound.PlaybackSpeed = SoundConfig[name].Speed * (speed or 1)
	if isOn and not sound.IsPlaying then
		sound:Play()
	elseif not isOn and sound.IsPlaying then
		sound:Stop()
	end
end

function SoundController.start()
	Net.remote(Net.Names.Cue).OnClientEvent:Connect(SoundController.play)
end

return SoundController
