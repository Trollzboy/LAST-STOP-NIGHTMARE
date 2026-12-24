--[[
	Closes the curtain just before the server moves everyone between the lobby and the station, and opens it
	when they are there. The time is known in advance, so the jump is never seen.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Curtain = require(script.Parent.Parent.UI.Curtain)

local EARLY = 0.1 -- seconds that it is closed before the time
local TITLE_SECONDS = 1.4 -- the name of the night stands on the closed curtain for this long
local AT_STATION = { Shift = true, Results = true }
local MOVES_NEXT = { Intermission = true, Results = true } -- after these, everyone is moved

local TransitionController = {}

function TransitionController.start()
	local waiting: thread? = nil
	local isClosing = false
	local wasAtStation = AT_STATION[SharedState.get("State")] == true

	local function onState()
		local state = SharedState.get("State")
		local atStation = AT_STATION[state] == true
		if waiting then
			task.cancel(waiting)
			waiting = nil
		end
		if atStation ~= wasAtStation then
			Curtain.cut() -- if it is not closed already
			Curtain.open(if atStation then TITLE_SECONDS else 0.2)
		elseif isClosing then
			Curtain.open() -- someone was not ready after all
		end
		isClosing = false
		wasAtStation = atStation

		local endsAt = SharedState.get("StateEndsAt")
		if MOVES_NEXT[state] and endsAt then
			local left = endsAt - workspace:GetServerTimeNow() - Curtain.CloseSeconds - EARLY
			waiting = task.delay(math.max(0, left), function()
				waiting = nil
				isClosing = true
				Curtain.close()
			end)
		end
	end
	SharedState.changed("State"):Connect(onState)
	onState()
end

return TransitionController
