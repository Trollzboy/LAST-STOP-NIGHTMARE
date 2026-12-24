-- Who has stopped playing without leaving. Pure: the caller says when someone did something.
local Presence = {}
Presence.__index = Presence

function Presence.new(afterSeconds: number)
	return setmetatable({ _after = afterSeconds, _lastAt = {} :: { [any]: number } }, Presence)
end

-- They moved, pressed something or just joined.
function Presence:note(key: any, now: number)
	self._lastAt[key] = now
end

function Presence:forget(key: any)
	self._lastAt[key] = nil
end

function Presence:isAway(key: any, now: number): boolean
	local lastAt = self._lastAt[key]
	return lastAt ~= nil and now - lastAt >= self._after
end

return Presence
