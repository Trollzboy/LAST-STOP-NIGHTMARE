--[[
	Runs the night's events. Logic/Director decides what and when; server/Events has one module per event:
	  canRun()       optional: whether it is possible right now
	  run(cleanup)   yields until it is over. Whatever it adds to `cleanup` is undone however it ends.
	The warning from EventConfig is always shown first.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cleanup = require(Shared.Cleanup)
local EventConfig = require(Shared.Config.EventConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Director = require(Shared.Logic.Director)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Presence = require(Server.Presence)
local TestMode = require(Server.TestMode)
local Threat = require(Server.Threat)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 1

local NightDirectorService = {}

local events = {}
local director = nil
local running: { [string]: { cleanup: any, thread: thread? } } = {}

local function canRun(name: string): boolean
	local event = events[name]
	return not event.canRun or event.canRun()
end

local function run(name: string)
	local entry = { cleanup = Cleanup.new(), thread = nil }
	running[name] = entry
	entry.thread = task.spawn(function()
		local warning = EventConfig.Events[name].Warning
		Notify.everyone(warning.Text, "Warning")
		Notify.cue(warning.Sound)
		task.wait(warning.Seconds)
		-- One event going wrong must not stop the shift.
		local ok, message = pcall(events[name].run, entry.cleanup)
		if not ok then
			warn(`[NightDirectorService] {name} ended early because of an error: {message}`)
		end
		running[name] = nil
		entry.cleanup:clean()
		director:finished(name, workspace:GetServerTimeNow())
	end)
end

-- Starts an event now. Returns false if it cannot run with what is already happening. For Studio.
function NightDirectorService.force(name: string): boolean
	if not director or not events[name] or running[name] or not canRun(name) then
		return false
	end
	for other in running do
		if
			table.find(EventConfig.Events[name].Conflicts, other)
			or table.find(EventConfig.Events[other].Conflicts, name)
		then
			return false
		end
	end
	director:began(name)
	run(name)
	return true
end

-- Ends everything that is happening now. The shift goes on, and new events may still start before LastHour.
function NightDirectorService.stopAll()
	for _, entry in table.clone(running) do
		if entry.thread and coroutine.status(entry.thread) ~= "dead" then
			task.cancel(entry.thread)
		end
		entry.cleanup:clean()
	end
	table.clear(running)
end

function NightDirectorService.start()
	for name in EventConfig.Events do
		events[name] = require(Server.Events[name])
	end

	ShiftService.onShift(function(cleanup)
		director = Director.new(EventConfig, math.random, NightService.current())
		cleanup:add(function()
			NightDirectorService.stopAll()
			director = nil
		end)
		if TestMode.isCalm() then
			return
		end
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				local now = workspace:GetServerTimeNow()
				local hours = ShiftConfig.EndHour - ShiftConfig.StartHour
				local name = director:update(now, {
					hour = ShiftConfig.StartHour + ShiftService.progress(now) * hours,
					players = Presence.activeCount(),
					threat = Threat.get(),
					canRun = canRun,
				})
				if name then
					run(name)
				end
			end
		end))
	end)
end

return NightDirectorService
