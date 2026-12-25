--[[
	The coffee machine at work: steam and a sound while it brews, and a click when the pot is ready. Everything it
	shows is also in the words of the prompt. See server/Services/CoffeeService.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local EffectsController = require(script.Parent.EffectsController)

local CoffeeController = {}

local function add(machine: BasePart)
	-- While the power is off it stands still: still Brewing, but without a ReadyAt.
	local function isRunning(): boolean
		return machine:GetAttribute("ReadyAt") ~= nil
	end
	local refreshSteam = EffectsController.add("Steam", machine, isRunning)
	local flow = Sounds.from("Brew", machine)
	local cups = machine:GetAttribute("Cups")

	local function refresh()
		refreshSteam()
		flow:set(if isRunning() then 1 else 0)
	end
	machine:GetAttributeChangedSignal("ReadyAt"):Connect(refresh)
	machine:GetAttributeChangedSignal("Cups"):Connect(function()
		local now = machine:GetAttribute("Cups")
		if SharedState.get("State") == "Shift" and cups and now then
			if now > cups then
				Sounds.play("PotReady", { at = machine.Position })
			elseif now < cups then
				Sounds.play("Pour", { at = machine.Position })
			end
		end
		cups = now
	end)
	refresh()
end

function CoffeeController.start()
	CollectionService:GetInstanceAddedSignal(MapTags.CoffeeMachine):Connect(add)
	for _, machine in CollectionService:GetTagged(MapTags.CoffeeMachine) do
		add(machine)
	end
end

return CoffeeController
