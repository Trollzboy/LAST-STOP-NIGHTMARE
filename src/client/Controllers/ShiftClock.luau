-- Works out the current in-game hour on the client from the server's start time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Clock = require(Shared.Logic.Clock)
local SharedState = require(Shared.SharedState)

local ShiftClock = {}

-- nil when no shift is running.
function ShiftClock.hour(): number?
	local startedAt = SharedState.get("ShiftStartedAt")
	local length = SharedState.get("ShiftLength")
	if not startedAt or not length then
		return nil
	end
	local elapsed = workspace:GetServerTimeNow() - startedAt
	return Clock.hourAt(elapsed, length, ShiftConfig.StartHour, ShiftConfig.EndHour)
end

return ShiftClock
