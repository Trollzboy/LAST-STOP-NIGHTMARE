--[[
	Paces the night. It saves up a budget, picks an event in advance, and starts it once it can be
	afforded and is fair. Pure: the caller runs the events and says when they are over.

	Fair means: not before its hour, not with something it conflicts with, not too many at once,
	never straight after another, and nothing new just before dawn.

	A night can have only some of the events, with changes: Events and Budget in NightConfig.
]]
local Director = {}
Director.__index = Director

type Facts = {
	hour: number,
	players: number,
	threat: number,
	canRun: ((name: string) -> boolean)?, -- e.g. a car needs a free pump
}

type Night = { Events: { [string]: any }?, Budget: number? }

function Director.new(config: any, random: () -> number, night: Night?)
	local only = night and night.Events
	local self = setmetatable({
		budget = 0,
		plan = nil :: string?,
		active = {} :: { [string]: boolean },
		_events = table.clone(config.Events),
		_config = config.Director,
		_random = random,
		_budget = night and night.Budget or 1,
		_names = {} :: { string }, -- what may happen by itself. Any event can still be started by hand
		_quietUntil = -math.huge,
		_happened = {} :: { [string]: number },
		_last = nil :: string?,
		_plannedAt = 0,
		_hour = 0,
	}, Director)
	for name, event in config.Events do
		local changes = if only then only[name] else {}
		if changes then
			local changed = table.clone(event)
			for key, value in changes do
				changed[key] = value
			end
			self._events[name] = changed
			table.insert(self._names, name)
		end
	end
	table.sort(self._names) -- so the same random numbers always give the same night
	return self
end

-- Budget earned per in-game hour.
function Director.rate(config: any, hour: number, players: number, threat: number): number
	local base = config.BudgetPerHourAtStart
		+ (config.BudgetPerHourAtEnd - config.BudgetPerHourAtStart) * math.clamp(hour / 6, 0, 1)
	return base
		* (1 + config.ExtraPerPlayer * (math.max(players, 1) - 1))
		* (1 + config.ExtraPerThreat * threat)
end

function Director:_isFair(name: string, now: number, hour: number): boolean
	local event = self._events[name]
	if hour < event.FromHour or hour >= self._config.LastHour or now < self._quietUntil then
		return false
	end
	local count = 0
	for other in self.active do
		count += 1
		if
			other == name
			or table.find(event.Conflicts, other)
			or table.find(self._events[other].Conflicts, name)
		then
			return false
		end
	end
	return count < self._config.MostAtOnce
end

function Director:_isUsedUp(name: string): boolean
	return (self._happened[name] or 0) >= (self._events[name].MostTimes or math.huge)
end

-- An event that has to happen tonight and is running late.
function Director:_overdue(hour: number): string?
	for _, name in self._names do
		local by = self._events[name].MustHappenBy
		local happened = self._happened[name] or 0
		if type(by) == "table" then
			by = by[happened + 1]
		elseif happened > 0 then
			by = nil
		end
		if by and hour >= by then
			return name
		end
	end
	return nil
end

function Director:_choose(hour: number, except: string?): string?
	local total, options = 0, {}
	for _, name in self._names do
		-- Not the same thing twice in a row.
		local isNew = name ~= self._last and name ~= except and not self:_isUsedUp(name)
		if isNew and hour >= self._events[name].FromHour then
			table.insert(options, name)
			total += self._events[name].Weight
		end
	end
	local roll = self._random() * total
	for _, name in options do
		roll -= self._events[name].Weight
		if roll < 0 then
			return name
		end
	end
	return options[#options]
end

-- Call about once a second. Returns the name of an event to start now, or nil.
function Director:update(now: number, facts: Facts): string?
	local hours = math.max(0, facts.hour - self._hour)
	self._hour = facts.hour
	self.budget += hours * self._budget * Director.rate(self._config, facts.hour, facts.players, facts.threat)

	-- An overdue event goes next even if there is not enough budget. The debt makes it quiet afterwards.
	local overdue = self:_overdue(facts.hour)
	if overdue or not self.plan then
		self.plan = overdue or self:_choose(facts.hour)
		self._plannedAt = now
	end
	local plan = self.plan
	if not plan or (not overdue and self.budget < self._events[plan].Cost) then
		self._plannedAt = now
		return nil
	end
	if not self:_isFair(plan, now, facts.hour) or (facts.canRun and not facts.canRun(plan)) then
		if now - self._plannedAt > self._config.ReplanSeconds then
			self.plan = self:_choose(facts.hour, plan)
			self._plannedAt = now
		end
		return nil
	end
	self.plan = nil
	self.budget -= self._events[plan].Cost
	self:began(plan)
	return plan
end

-- Marks an event as running. update() does this itself; call it for events started by hand.
function Director:began(name: string)
	self.active[name] = true
	self._happened[name] = (self._happened[name] or 0) + 1
	self._last = name
end

function Director:finished(name: string, now: number)
	if self.active[name] then
		self.active[name] = nil
		local gap = if self._events[name].Major then self._config.MajorGapSeconds else self._config.GapSeconds
		self._quietUntil = math.max(self._quietUntil, now + gap)
	end
end

return Director
