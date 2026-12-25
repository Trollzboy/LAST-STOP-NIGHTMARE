-- So many times in so many seconds and never more, wherever those seconds begin. Pure.
local Allowance = {}
Allowance.__index = Allowance

function Allowance.new(most: number, seconds: number)
	return setmetatable({ _most = most, _seconds = seconds, _taken = {} :: { number } }, Allowance)
end

function Allowance:left(now: number): number
	local taken = self._taken
	while taken[1] and now - taken[1] >= self._seconds do
		table.remove(taken, 1)
	end
	return self._most - #taken
end

function Allowance:take(now: number): boolean
	if self:left(now) <= 0 then
		return false
	end
	table.insert(self._taken, now)
	return true
end

return Allowance
