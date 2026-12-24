--[[
	One shift from start to finish: elapsed time, who worked which hours, and the outcome.
	Pure: no Roblox APIs. A session can finish only once.
]]
local Clock = require("./Clock")

local ShiftSession = {}
ShiftSession.__index = ShiftSession

export type Outcome = "Survived" | "Failed"

type Options = { startedAt: number, length: number, startHour: number, endHour: number }

function ShiftSession.new(options: Options)
	return setmetatable({
		startedAt = options.startedAt,
		length = options.length,
		outcome = nil :: Outcome?,
		_options = options,
		_endedAt = nil :: number?,
		_order = {} :: { any },
		_workers = {} :: { [any]: { name: string, seconds: number, joinedAt: number? } },
	}, ShiftSession)
end

function ShiftSession:hour(now: number): number
	local o = self._options
	return Clock.hourAt(now - self.startedAt, self.length, o.startHour, o.endHour)
end

function ShiftSession:addWorker(key: any, name: string, now: number)
	local worker = self._workers[key]
	if worker then
		-- Rejoined the same shift: keep the time already worked.
		worker.joinedAt = worker.joinedAt or now
		return
	end
	table.insert(self._order, key)
	self._workers[key] = { name = name, seconds = 0, joinedAt = now }
end

local function clockOut(worker, now: number)
	if worker.joinedAt then
		worker.seconds += math.max(0, now - worker.joinedAt)
		worker.joinedAt = nil
	end
end

-- They left, or are away from the keyboard. addWorker starts their clock again.
function ShiftSession:removeWorker(key: any, now: number)
	local worker = self._workers[key]
	if worker then
		clockOut(worker, now)
	end
end

-- Moves the clock forward, as if this much time had been worked.
function ShiftSession:skip(seconds: number)
	self.startedAt -= seconds
	for _, worker in self._workers do
		worker.joinedAt = worker.joinedAt and worker.joinedAt - seconds
	end
end

function ShiftSession:isTimeUp(now: number): boolean
	return Clock.isOver(now - self.startedAt, self.length)
end

-- Returns true the first time only.
function ShiftSession:finish(outcome: Outcome, now: number): boolean
	if self.outcome then
		return false
	end
	self.outcome = outcome
	-- A late update must not credit time after sunrise.
	self._endedAt = math.min(now, self.startedAt + self.length)
	for _, worker in self._workers do
		clockOut(worker, self._endedAt)
	end
	return true
end

function ShiftSession:summary()
	local crew = {}
	local o = self._options
	for _, key in self._order do
		local worker = self._workers[key]
		table.insert(crew, {
			key = key,
			name = worker.name,
			hours = Clock.hourAt(worker.seconds, self.length, 0, o.endHour - o.startHour),
		})
	end
	return {
		outcome = self.outcome,
		endedHour = self:hour(self._endedAt or self.startedAt),
		crew = crew,
	}
end

return ShiftSession
