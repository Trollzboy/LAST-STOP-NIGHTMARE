--[[
	The match state machine: Lobby -> Intermission -> Shift -> Results -> Lobby.
	A shift starts when everyone is ready. Players who are away are not waited for, but come along.
	Pure: players are opaque keys and the time is passed in, so it is testable outside Roblox.
]]
local GameFlow = {}
GameFlow.__index = GameFlow

export type State = "Lobby" | "Intermission" | "Shift" | "Results"

type Config = { CountdownSeconds: number, ResultsSeconds: number }

function GameFlow.new(config: Config, onChanged: (State, State) -> ())
	return setmetatable({
		state = "Lobby" :: State,
		endsAt = nil :: number?,
		_config = config,
		_onChanged = onChanged,
		_ready = {} :: { [any]: boolean },
		_away = {} :: { [any]: boolean },
	}, GameFlow)
end

function GameFlow:_enter(state: State, endsAt: number?)
	local previous = self.state
	self.state = state
	self.endsAt = endsAt
	if state == "Shift" or state == "Lobby" and previous ~= "Intermission" then
		self:clearReady()
	end
	self._onChanged(state, previous)
end

function GameFlow:addPlayer(key: any)
	self._ready[key] = false
end

function GameFlow:removePlayer(key: any)
	self._ready[key] = nil
	self._away[key] = nil
end

function GameFlow:setAway(key: any, isAway: boolean)
	self._away[key] = if isAway then true else nil
end

-- Returns whether the change was accepted.
function GameFlow:setReady(key: any, ready: boolean): boolean
	if self._ready[key] == nil then
		return false
	end
	if self.state ~= "Lobby" and self.state ~= "Intermission" then
		return false
	end
	self._ready[key] = ready
	return true
end

-- What everyone agreed to has changed, so they are asked again.
function GameFlow:clearReady()
	for key in self._ready do
		self._ready[key] = false
	end
end

function GameFlow:isReady(key: any): boolean
	return self._ready[key] == true
end

function GameFlow:_everyoneReady(): boolean
	local someoneReady = false
	for key, ready in self._ready do
		if not ready and not self._away[key] then
			return false
		end
		someoneReady = someoneReady or ready
	end
	return someoneReady
end

-- Call regularly. Makes at most one transition per call.
function GameFlow:update(now: number)
	local empty = next(self._ready) == nil

	if self.state == "Lobby" then
		if self:_everyoneReady() then
			self:_enter("Intermission", now + self._config.CountdownSeconds)
		end
	elseif self.state == "Intermission" then
		if not self:_everyoneReady() then
			self:_enter("Lobby")
		elseif now >= self.endsAt then
			self:_enter("Shift")
		end
	elseif self.state == "Shift" then
		if empty then
			self:_enter("Lobby")
		end
	elseif self.state == "Results" then
		if empty or now >= self.endsAt then
			self:_enter("Lobby")
		end
	end
end

-- `seconds` is how long the results stay, if not as long as usual.
function GameFlow:finishShift(now: number, seconds: number?)
	if self.state == "Shift" then
		self:_enter("Results", now + (seconds or self._config.ResultsSeconds))
	end
end

return GameFlow
