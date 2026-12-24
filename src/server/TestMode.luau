-- Switches that only work in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ShiftConfig = require(ReplicatedStorage.Shared.Config.ShiftConfig)

local TestMode = {}

-- No anomalies and no events, for testing the station on its own.
function TestMode.isCalm(): boolean
	return RunService:IsStudio() and workspace:GetAttribute(ShiftConfig.CalmAttribute) == true
end

return TestMode
