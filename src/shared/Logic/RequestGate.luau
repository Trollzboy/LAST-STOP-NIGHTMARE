--[[
	Decides whether a player's request may go ahead. Everything a client can ask for passes through here.
	Pure: the caller supplies the facts (state, distance, alive), which it must read on the server.
]]
local RequestGate = {}
RequestGate.__index = RequestGate

export type Rule = {
	args: { string }?, -- expected type of each argument; defaults to none
	states: { [string]: boolean }?, -- game states in which this is allowed; nil means any
	needsAlive: boolean?,
	maxDistance: number?,
	burst: number?, -- requests allowed at once
	perSecond: number?, -- how fast the allowance refills
}

export type Facts = { state: string, alive: boolean, distance: number? }

local DEFAULT_BURST = 4
local DEFAULT_PER_SECOND = 3

function RequestGate.new()
	return setmetatable({ _buckets = {} :: { [any]: { [string]: any } } }, RequestGate)
end

local function argsMatch(expected: { string }, args: { [any]: any }): boolean
	if args.n ~= #expected then
		return false
	end
	for i, kind in expected do
		local value = args[i]
		if type(value) ~= kind then
			return false
		end
		if kind == "number" and (value ~= value or math.abs(value) == math.huge) then
			return false
		end
	end
	return true
end

function RequestGate:_take(player: any, action: string, rule: Rule, now: number): boolean
	local buckets = self._buckets[player]
	if not buckets then
		buckets = {}
		self._buckets[player] = buckets
	end
	local burst = rule.burst or DEFAULT_BURST
	local bucket = buckets[action]
	if not bucket then
		bucket = { tokens = burst, at = now }
		buckets[action] = bucket
	end
	local refill = math.max(0, now - bucket.at) * (rule.perSecond or DEFAULT_PER_SECOND)
	bucket.tokens = math.min(burst, bucket.tokens + refill)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- `args` is the result of table.pack. Returns allowed, and the reason if refused.
function RequestGate:check(
	player: any,
	action: string,
	args: { [any]: any },
	rule: Rule,
	facts: Facts,
	now: number
): (boolean, string?)
	-- Rate first, so refused spam still uses up the allowance.
	if not self:_take(player, action, rule, now) then
		return false, "rate"
	end
	if not argsMatch(rule.args or {}, args) then
		return false, "args"
	end
	if rule.states and not rule.states[facts.state] then
		return false, "state"
	end
	if rule.needsAlive and not facts.alive then
		return false, "alive"
	end
	if rule.maxDistance and not (facts.distance and facts.distance <= rule.maxDistance) then
		return false, "distance"
	end
	return true, nil
end

function RequestGate:forget(player: any)
	self._buckets[player] = nil
end

return RequestGate
