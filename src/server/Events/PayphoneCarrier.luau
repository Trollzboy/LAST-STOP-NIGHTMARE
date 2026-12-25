-- See server/Creatures/PayphoneCarrier.
local Creature = require(script.Parent.Parent.Entities.Creature)

return {
	canRun = function()
		return Creature.isReady("PayphoneCarrier")
	end,
	run = function(cleanup)
		Creature.run("PayphoneCarrier", cleanup)
	end,
}
