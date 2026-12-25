-- See server/Creatures/Keykeeper.
local Creature = require(script.Parent.Parent.Entities.Creature)

return {
	canRun = function()
		return Creature.isReady("Keykeeper")
	end,
	run = function(cleanup)
		Creature.run("Keykeeper", cleanup)
	end,
}
