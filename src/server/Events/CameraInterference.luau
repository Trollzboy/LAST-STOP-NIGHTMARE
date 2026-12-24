-- The security cameras show nothing until someone resets them, or it passes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local CCTVService = require(script.Parent.Parent.Services.CCTVService)

local LASTS = 60

local CameraInterference = {}

function CameraInterference.run(cleanup)
	cleanup:add(function()
		CCTVService.setInterference(false)
	end)
	CCTVService.setInterference(true)
	local endsAt = os.clock() + LASTS
	while SharedState.get("CamerasDown") and os.clock() < endsAt do
		task.wait(0.5)
	end
end

return CameraInterference
