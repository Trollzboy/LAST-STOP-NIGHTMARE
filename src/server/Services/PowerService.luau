--[[
	The station's power. While it is out the lights, register, pumps and cameras do not work.
	Clients switch the lights themselves when the shared "Power" value changes.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local Notify = require(script.Parent.Parent.Notify)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)

local RESET_SECONDS = 2.5

local PowerService = {}

local listeners: { () -> () } = {}

function PowerService.isOn(): boolean
	return SharedState.get("Power")
end

-- Calls back whenever the power goes out or returns.
function PowerService.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function PowerService.set(on: boolean)
	if PowerService.isOn() == on then
		return
	end
	SharedState.set("Power", on)
	for _, part in CollectionService:GetTagged(MapTags.Generator) do
		InteractionService.update(part, { Enabled = not on })
	end
	Notify.cue(if on then "PowerOn" else "PowerOff")
	for _, listener in listeners do
		listener()
	end
end

function PowerService.start()
	InteractionService.register("Generator", {
		states = { Shift = true },
		action = function(player)
			if not PowerService.isOn() then
				PowerService.set(true)
				TeamService.credit(player, "Fixed")
				Notify.everyone(`{player.DisplayName} got the power back on`, "Good")
			end
		end,
	})
	for _, part in CollectionService:GetTagged(MapTags.Generator) do
		InteractionService.attach(part, {
			Kind = "Generator",
			ActionText = "Reset",
			ObjectText = "Generator",
			HoldSeconds = RESET_SECONDS,
			Range = 9,
			Enabled = false,
		})
	end
	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			PowerService.set(true)
		end)
	end)
end

return PowerService
