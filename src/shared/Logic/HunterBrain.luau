--[[
	What the Attendant, or one of the creatures, is doing. Pure: the caller tells it who it notices, by whatever sense
	it has, and whether it can reach them.

	  Watching -> Hunting -> Noticing -> Chasing -> Resting (caught someone) or Searching (lost them)
	                 ^___________________________________|
	  Any of these ends in Leaving.

	A chase can only begin from Noticing, which always lasts NoticeSeconds. That is the promise to
	players that they are never caught without warning.
]]
local HunterBrain = {}
HunterBrain.__index = HunterBrain

export type State = "Watching" | "Hunting" | "Noticing" | "Chasing" | "Searching" | "Resting" | "Leaving"

-- It leaves after `catches` people.
function HunterBrain.new(config: any, now: number, catches: number)
	return setmetatable({
		state = "Watching" :: State,
		target = nil :: any,
		_config = config,
		_catchesLeft = math.max(1, catches),
		_since = now,
		_huntEndsAt = now + config.WatchSeconds + config.HuntSeconds,
		_seenAt = now,
	}, HunterBrain)
end

function HunterBrain:_enter(state: State, now: number)
	self.state = state
	self._since = now
	if state ~= "Noticing" and state ~= "Chasing" then
		self.target = nil
	end
end

-- It goes, whatever it was doing.
function HunterBrain:leave(now: number)
	self:_enter("Leaving", now)
end

--[[
	`seen` is the nearest player in sight, or the current target if it is still in sight.
	`inReach` is whether that player can be grabbed. Returns the player it catches, if any.
]]
function HunterBrain:update(now: number, seen: any, inReach: boolean): any
	local config = self._config
	local elapsed = now - self._since
	local state = self.state

	if state == "Watching" then
		if elapsed >= config.WatchSeconds then
			self:_enter("Hunting", now)
		end
	elseif state == "Hunting" or state == "Searching" then
		if now >= self._huntEndsAt then
			self:_enter("Leaving", now)
		elseif seen ~= nil then
			self:_enter("Noticing", now)
			self.target = seen
			self._seenAt = now
		elseif state == "Searching" and elapsed >= config.SearchSeconds then
			self:_enter("Hunting", now)
		end
	elseif state == "Noticing" then
		if seen == self.target then
			self._seenAt = now
		end
		if elapsed >= config.NoticeSeconds then
			self:_enter("Chasing", now)
		end
	elseif state == "Chasing" then
		if seen == self.target then
			self._seenAt = now
			if inReach then
				local caught = self.target
				self._catchesLeft -= 1
				self:_enter(if self._catchesLeft <= 0 then "Leaving" else "Resting", now)
				return caught
			end
		end
		if now - self._seenAt >= config.LoseSeconds or elapsed >= config.LongestChase then
			self:_enter("Searching", now)
		end
	elseif state == "Resting" then
		if elapsed >= config.RestSeconds then
			self:_enter("Hunting", now)
		end
	end
	return nil
end

return HunterBrain
