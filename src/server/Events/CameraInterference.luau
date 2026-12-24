-- The security cameras show nothing until someone resets them, or it passes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Services = script.Parent.Parent.Services
local CCTVService = require(Services.CCTVService)
local UpgradeService = require(Services.UpgradeService)

local CameraInterference = {}

function CameraInterference.run(cleanup)
	cleanup:add(function()
		CCTVService.setInterference(false)
	end)
	CCTVService.setInterference(true)
	local endsAt = os.clock() + UpgradeService.value("Cameras")
	while SharedState.get("CamerasDown") and os.clock() < endsAt do
		task.wait(0.5)
	end
end

return CameraInterference
