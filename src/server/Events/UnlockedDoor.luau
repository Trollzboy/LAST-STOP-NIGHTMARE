-- The rear exit opens by itself. Leaving it open makes the night more dangerous.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Threat = require(Server.Threat)
local DoorService = require(Server.Services.DoorService)
local UpgradeService = require(Server.Services.UpgradeService)

local TIME_TO_CLOSE = 35

local UnlockedDoor = {}

local function rearDoor(): BasePart
	return CollectionService:GetTagged(MapTags.RearDoor)[1]
end

function UnlockedDoor.canRun(): boolean
	return not DoorService.isOpen(rearDoor())
end

function UnlockedDoor.run()
	local door = rearDoor()
	DoorService.open(door)
	Notify.cue("DoorOpens")
	Notify.everyone("The rear exit is open. Close it", "Bad")
	local endsAt = os.clock() + TIME_TO_CLOSE
	local shutsAt = os.clock() + UpgradeService.value("RearExit")
	while DoorService.isOpen(door) do
		if os.clock() >= shutsAt then
			DoorService.shut(door)
		end
		if os.clock() >= endsAt then
			Threat.add("OpenDoorIgnored")
			Notify.everyone("The rear exit stayed open too long. Something noticed", "Bad")
			return
		end
		task.wait(0.3)
	end
	Notify.everyone("The rear exit is closed", "Good")
end

return UnlockedDoor
