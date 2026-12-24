-- Runs one shift at a time: the clock, who is working, and how it ended.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cleanup = require(Shared.Cleanup)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local ShiftSession = require(Shared.Logic.ShiftSession)
local SharedState = require(Shared.SharedState)

local ShiftService = {}

-- Everything created for a shift goes in here and is removed when it closes.
local cleanup = Cleanup.new()
local session = nil
local onFinished: ((any) -> ())? = nil

local function shiftLength(): number
	if RunService:IsStudio() then
		local test = workspace:GetAttribute(ShiftConfig.TestLengthAttribute)
		if type(test) == "number" and test > 0 then
			return test
		end
	end
	return ShiftConfig.LengthSeconds
end

function ShiftService.begin(players: { Player }, now: number, finished: (any) -> ())
	assert(not session, "A shift is already running")
	local length = shiftLength()
	session = ShiftSession.new({
		startedAt = now,
		length = length,
		startHour = ShiftConfig.StartHour,
		endHour = ShiftConfig.EndHour,
	})
	onFinished = finished
	for _, player in players do
		ShiftService.addPlayer(player, now)
	end

	SharedState.set("ShiftNumber", SharedState.get("ShiftNumber") + 1)
	SharedState.set("ShiftLength", length)
	SharedState.set("ShiftStartedAt", now)
	cleanup:add(function()
		SharedState.set("ShiftStartedAt", nil)
		SharedState.set("ShiftLength", nil)
	end)
end

-- Removes the shift without a result, e.g. when everyone has left.
function ShiftService.close()
	session = nil
	onFinished = nil
	cleanup:clean()
end

-- Later phases call this with "Failed". Only the first call counts.
function ShiftService.finish(outcome: ShiftSession.Outcome, now: number)
	if not session or not session:finish(outcome, now) then
		return
	end
	local summary = session:summary()
	summary.shiftNumber = SharedState.get("ShiftNumber")
	local callback = onFinished
	ShiftService.close()
	if callback then
		callback(summary)
	end
end

function ShiftService.update(now: number)
	if session and session:isTimeUp(now) then
		ShiftService.finish("Survived", now)
	end
end

function ShiftService.addPlayer(player: Player, now: number)
	if session then
		session:addWorker(player.UserId, player.DisplayName, now)
	end
end

function ShiftService.removePlayer(player: Player, now: number)
	if session then
		session:removeWorker(player.UserId, now)
	end
end

return ShiftService
