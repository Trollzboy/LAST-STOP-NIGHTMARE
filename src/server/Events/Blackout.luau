-- The power is out until someone resets the generator, or it is good enough to restart itself.
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local PowerService = require(Server.Services.PowerService)
local UpgradeService = require(Server.Services.UpgradeService)

local Blackout = {}

function Blackout.run(cleanup)
	cleanup:add(function()
		PowerService.set(true)
	end)
	PowerService.set(false)
	local endsAt = os.clock() + UpgradeService.value("Generator")
	while not PowerService.isOn() do
		if os.clock() >= endsAt then
			PowerService.set(true)
			Notify.everyone("The generator restarted itself", "Good")
			return
		end
		task.wait(0.5)
	end
end

return Blackout
