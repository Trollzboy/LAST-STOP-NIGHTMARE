--[[
	The crew's shared goals for one shift. Pure. See GoalConfig.

	A scaled goal is as big as the work there will be: it adds up the crew size over the night so far and
	assumes the current crew stays until sunrise. So it shrinks when someone leaves, grows when someone
	joins, and leaving for a moment changes almost nothing. A goal that is reached stays reached, and
	nobody leaving can break a limit: it never shrinks below what has already happened.
]]
local Goals = {}
Goals.__index = Goals

export type State = "Open" | "Done" | "Failed"
type Options = {
	length: number, -- of the shift, in seconds
	extraPerPlayer: number, -- how much more work each extra player brings, as a share of one player's
	hasAnomalies: boolean,
	avoid: { string }?, -- goals of the last shift
	random: () -> number,
}

local function choose(group: { any }, options: Options): any
	local possible, fresh = {}, {}
	for _, goal in group do
		if options.hasAnomalies or not goal.NeedsAnomalies then
			table.insert(possible, goal)
			if not table.find(options.avoid or {}, goal.Id) then
				table.insert(fresh, goal)
			end
		end
	end
	local pool = if #fresh > 0 then fresh else possible
	return pool[math.min(#pool, math.floor(options.random() * #pool) + 1)]
end

function Goals.new(config: any, options: Options)
	local self = setmetatable({
		_config = config,
		_options = options,
		_goals = {} :: { any },
		_players = 1,
		_work = 0, -- crew size added up over time, in one-player seconds
		_changedAt = 0,
	}, Goals)
	for _, group in config.Groups do
		table.insert(self._goals, { rule = choose(group, options), have = 0, need = 0, state = "Open" })
	end
	self:_resize()
	return self
end

function Goals:_factor(): number
	return 1 + self._options.extraPerPlayer * (math.max(self._players, 1) - 1)
end

function Goals:_resize()
	local left = math.max(0, self._options.length - self._changedAt)
	local nights = (self._work + self:_factor() * left) / self._config.FullNightSeconds
	for _, goal in self._goals do
		local rule = goal.rule
		local need = rule.Need
		if rule.Scales then
			need = math.max(if rule.TextNone then 0 else 1, math.round(need * nights))
		end
		if rule.Kind == "Limit" and goal.state == "Open" then
			need = math.max(need, goal.have)
		end
		goal.need = need
		self:_judge(goal)
	end
end

function Goals:_judge(goal: any)
	if goal.state ~= "Open" then
		return
	elseif goal.rule.Kind == "Reach" and goal.have >= goal.need then
		goal.state = "Done"
	elseif goal.rule.Kind == "Limit" and goal.have > goal.need then
		goal.state = "Failed"
	end
end

-- `now` is seconds since the shift began.
function Goals:setPlayers(count: number, now: number)
	if count == self._players then
		return
	end
	now = math.clamp(now, self._changedAt, self._options.length)
	self._work += self:_factor() * (now - self._changedAt)
	self._changedAt = now
	self._players = count
	self:_resize()
end

-- Something was done `amount` more times.
function Goals:add(id: string, amount: number)
	for _, goal in self._goals do
		if goal.rule.Id == id then
			goal.have += amount
			self:_judge(goal)
		end
	end
end

-- For things with a current value, such as reputation.
function Goals:set(id: string, value: number)
	for _, goal in self._goals do
		if goal.rule.Id == id then
			goal.have = value
		end
	end
end

-- Settles whatever is still open. Limits and levels count only if the crew made it to sunrise.
function Goals:finish(survived: boolean)
	for _, goal in self._goals do
		if goal.state == "Open" then
			local isMet = goal.rule.Kind == "Limit" or goal.rule.Kind == "Level" and goal.have >= goal.need
			goal.state = if survived and isMet then "Done" else "Failed"
		end
	end
end

function Goals:countDone(): number
	local count = 0
	for _, goal in self._goals do
		count += if goal.state == "Done" then 1 else 0
	end
	return count
end

function Goals:ids(): { string }
	local ids = {}
	for i, goal in self._goals do
		ids[i] = goal.rule.Id
	end
	return ids
end

-- What players are shown.
function Goals:list(): { { text: string, have: number, need: number, kind: string, state: State } }
	local list = {}
	for i, goal in self._goals do
		list[i] = {
			text = if goal.need == 0
				then goal.rule.TextNone
				else (goal.rule.Text:gsub("{n}", tostring(goal.need))),
			have = goal.have,
			need = goal.need,
			kind = goal.rule.Kind,
			state = goal.state,
		}
	end
	return list
end

return Goals
