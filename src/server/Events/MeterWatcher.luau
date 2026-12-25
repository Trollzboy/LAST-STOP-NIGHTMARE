-- See server/Creatures/MeterWatcher. If it gets to the end of the meter, the power stays out like in a blackout.
local Server = script.Parent.Parent
local Creature = require(Server.Entities.Creature)
local PowerService = require(Server.Services.PowerService)
local Blackout = require(script.Parent.Blackout)

return {
	canRun = function()
		return Creature.isReady("MeterWatcher") and PowerService.isOn()
	end,
	run = function(cleanup)
		cleanup:add(function()
			PowerService.set(true)
		end)
		Creature.run("MeterWatcher", cleanup)
		if not PowerService.isOn() then
			Blackout.run(cleanup)
		end
	end,
}
