-- What each player did during a shift, the title they earned, and what they are paid. Pure.
local WorkLog = {}
WorkLog.__index = WorkLog

function WorkLog.new()
	return setmetatable({
		_done = {} :: { [any]: { [string]: number } },
		_rewards = {} :: { [any]: number },
	}, WorkLog)
end

function WorkLog:add(key: any, kind: string, amount: number)
	local mine = self._done[key] or {}
	self._done[key] = mine
	mine[kind] = (mine[kind] or 0) + amount
end

-- Points towards the bonus for work in the own job. See Logic/Trades.
function WorkLog:reward(key: any, points: number)
	self._rewards[key] = (self._rewards[key] or 0) + points
end

function WorkLog:rewards(key: any): number
	return self._rewards[key] or 0
end

function WorkLog:count(key: any, kind: string): number
	return (self._done[key] or {})[kind] or 0
end

-- Everything one player did, by kind.
function WorkLog:counts(key: any): { [string]: number }
	return table.clone(self._done[key] or {})
end

--[[
	Gives out titles: each goes to one player and each player gets at most one. A title goes first to
	whoever did the largest share of that work. Returns the text for each player who gets one.
]]
function WorkLog:titles(config: { any }): { [any]: string }
	local totals = {}
	for _, mine in self._done do
		for kind, amount in mine do
			totals[kind] = (totals[kind] or 0) + amount
		end
	end
	local claims = {}
	for key, mine in self._done do
		for i, title in config do
			local amount = mine[title.Kind] or 0
			if amount > 0 then
				local score = amount / totals[title.Kind] * title.Weight
				table.insert(claims, { key = key, index = i, amount = amount, score = score })
			end
		end
	end
	table.sort(claims, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		elseif a.index ~= b.index then
			return a.index < b.index
		end
		return tostring(a.key) < tostring(b.key)
	end)
	local given, taken = {}, {}
	for _, claim in claims do
		if not given[claim.key] and not taken[claim.index] then
			local title = config[claim.index]
			given[claim.key] = `{title.Title}: {title.Detail:gsub("{n}", tostring(claim.amount))}`
			taken[claim.index] = true
		end
	end
	return given
end

-- Coins for one player. `hours` is how long they were there; `night` is a whole night in the same unit.
function WorkLog.pay(config: any, hours: number, night: number, grade: string, goalsDone: number): number
	local share = math.clamp(hours / night, 0, 1)
	local wage = share * night * config.PerHour * config.Grades[grade]
	return math.floor(wage + share * goalsDone * config.PerGoal + 0.5)
end

return WorkLog
