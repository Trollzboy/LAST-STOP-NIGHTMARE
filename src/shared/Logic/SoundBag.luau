--[[
	Chooses which version of a sound to play, so that it does not become a pattern: every version is heard before
	any comes again, in a new order each time, and never the same one twice in a row. Pure.
]]
local SoundBag = {}
SoundBag.__index = SoundBag

-- `random` returns a number in [0, 1).
function SoundBag.new(count: number, random: () -> number)
	return setmetatable({
		_count = count,
		_random = random,
		_left = {} :: { number },
		_last = 0,
	}, SoundBag)
end

function SoundBag:next(): number
	local left = self._left
	if #left == 0 then
		for i = 1, self._count do
			left[i] = i
		end
	end
	local at = 1 + math.floor(self._random() * #left)
	if left[at] == self._last and #left > 1 then
		at = at % #left + 1
	end
	self._last = table.remove(left, at)
	return self._last
end

return SoundBag
