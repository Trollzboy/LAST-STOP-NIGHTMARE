--[[
	The answer of the room the player is in: a short, bright one in the shop, a hard one in the back, hardly any
	outside. SoundConfig.Rooms has the numbers. Only the groups in RoomGroups get it: screens, warnings and the
	player's own breath are not somewhere in the room.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local Focus = require(script.Parent.Parent.UI.Focus)
local Ear = require(script.Parent.Ear)

local LOOK_AGAIN = 0.15 -- seconds
local QUICK = 5
local ENOUGH = { Level = 0.1, Decay = 0.01, Density = 0.01 } -- smaller changes nobody hears

local Echo = {}

local effects: { any } = {}
local now = table.clone(SoundConfig.Rooms.Outside)

local function wanted(name: string): number
	if Players.LocalPlayer:GetAttribute("Hiding") then
		return SoundConfig.Rooms.Hidden[name]
	end
	local sum, all = 0, 0
	for place, weight in Ear.weights() do
		local room = SoundConfig.Rooms[place]
		if room then
			sum += room[name] * weight
			all += weight
		end
	end
	return sum + SoundConfig.Rooms.Outside[name] * math.max(1 - all, 0)
end

-- Makes an effect follow the room: a ReverbSoundEffect, or an AudioReverb for what Roblox plays in the new way.
function Echo.add(effect: any)
	effect.Name = "Room"
	effect.DryLevel = 0
	effect.WetLevel = now.Level
	effect.DecayTime, effect.Density = now.Decay, now.Density
	effect.Diffusion = 1
	table.insert(effects, effect)
end

function Echo.start(groups: { [string]: SoundGroup })
	for _, name in SoundConfig.RoomGroups do
		local effect = Instance.new("ReverbSoundEffect")
		Echo.add(effect)
		effect.Parent = groups[name]
	end
	local waited = 0
	RunService.RenderStepped:Connect(function(dt: number)
		waited += dt
		if waited < LOOK_AGAIN or Focus.has("Menu") then
			return
		end
		local share = 1 - math.exp(-QUICK * waited)
		waited = 0
		for name, enough in ENOUGH do
			local goal = wanted(name)
			if math.abs(goal - now[name]) > enough then
				now[name] += (goal - now[name]) * share
			end
		end
		for _, effect in effects do
			if effect.WetLevel ~= now.Level then
				effect.WetLevel = now.Level
			end
			if effect.DecayTime ~= now.Decay then
				effect.DecayTime, effect.Density = now.Decay, now.Density
			end
		end
	end)
end

return Echo
