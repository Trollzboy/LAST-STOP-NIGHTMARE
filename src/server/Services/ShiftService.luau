--[[
	Runs one shift at a time: the clock, who is working, and how it ended.
	Other services use onShift() to set themselves up for each shift. Whatever they add to the
	cleanup object is undone when the shift ends, however it ends.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cleanup = require(Shared.Cleanup)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local ShiftSession = require(Shared.Logic.ShiftSession)
local SharedState = require(Shared.SharedState)
local Presence = require(script.Parent.Parent.Presence)
local EconomyService = require(script.Parent.EconomyService)

local ShiftService = {}

-- Everything created for a shift goes in here and is removed when it closes.
local cleanup = Cleanup.new()
local session = nil
local onFinished: ((any) -> ())? = nil
local starters: { (any) -> () } = {}
local dangers: { () -> string? } = {}
local summaries: { [string]: (any) -> any } = {}

-- `starter` runs at the start of every shift with that shift's cleanup object.
function ShiftService.onShift(starter: (any) -> ())
	table.insert(starters, starter)
end

-- `check` runs several times a second. If it returns a reason, the shift fails.
function ShiftService.failWhen(check: () -> string?)
	table.insert(dangers, check)
end

-- Adds the result of `getter` to the end-of-shift summary, under `key`. It is given the summary so far.
function ShiftService.addToSummary(key: string, getter: (any) -> any)
	summaries[key] = getter
end

-- How far through the shift we are, 0 to 1.
function ShiftService.progress(now: number): number
	return if session then math.clamp((now - session.startedAt) / session.length, 0, 1) else 0
end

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
	EconomyService.open()
	cleanup:add(EconomyService.close)
	for _, starter in starters do
		starter(cleanup)
	end
end

-- Removes the shift without a result, e.g. when everyone has left.
function ShiftService.close()
	session = nil
	onFinished = nil
	cleanup:clean()
end

--[[
	Only the first call counts. Call this only from update(): ending a shift cancels the threads
	of everything in it, and a thread cannot cancel itself.
]]
local function finish(outcome: ShiftSession.Outcome, now: number, reason: string?)
	if not session or not session:finish(outcome, now) then
		return
	end
	local summary = session:summary()
	summary.shiftNumber = SharedState.get("ShiftNumber")
	summary.reason = reason
	summary.station = EconomyService.summary(outcome == "Survived")
	for key, getter in summaries do
		summary[key] = getter(summary)
	end
	local callback = onFinished
	ShiftService.close()
	if callback then
		callback(summary)
	end
end

function ShiftService.update(now: number)
	if not session then
		return
	end
	for _, check in dangers do
		local reason = check()
		if reason then
			finish("Failed", now, reason)
			return
		end
	end
	if EconomyService.isRuined() then
		finish("Failed", now, "The station lost its reputation")
	elseif session:isTimeUp(now) then
		finish("Survived", now)
	end
end

function ShiftService.addPlayer(player: Player, now: number)
	if session then
		session:addWorker(player.UserId, player.DisplayName, now)
		if Presence.isAway(player) then
			session:removeWorker(player.UserId, now)
		end
	end
end

function ShiftService.removePlayer(player: Player, now: number)
	if session then
		session:removeWorker(player.UserId, now)
	end
end

return ShiftService
