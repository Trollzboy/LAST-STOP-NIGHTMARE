-- The power is out until someone resets the generator.
local PowerService = require(script.Parent.Parent.Services.PowerService)

local Blackout = {}

function Blackout.run(cleanup)
	cleanup:add(function()
		PowerService.set(true)
	end)
	PowerService.set(false)
	while not PowerService.isOn() do
		task.wait(0.5)
	end
end

return Blackout
