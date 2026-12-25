--[[
	The breath of one player for sprinting. Pure: the server keeps one to decide, and the player's own device
	keeps another so that the picture does not wait for the server.
]]
local Stamina = {}
Stamina.__index = Stamina

-- `slack` is how many seconds longer a sprint may last. Only the server gives any.
function Stamina.new(config: any, slack: number?)
	return setmetatable({
		left = 1, -- of a full breath
		isEmpty = false, -- since it ran out, until enough is back
		_config = config,
		_slack = slack or 0,
		_over = 0, -- seconds sprinted on an empty breath
		_rest = 0,
	}, Stamina)
end

function Stamina:canSprint(): boolean
	return not self.isEmpty
end

-- Returns whether the sprint may go on.
function Stamina:update(dt: number, isSprinting: boolean): boolean
	local config = self._config
	if isSprinting and not self.isEmpty then
		self._rest = 0
		self.left = math.max(0, self.left - dt / config.SprintSeconds)
		if self.left == 0 then
			self._over += dt
			self.isEmpty = self._over >= self._slack
		end
		return not self.isEmpty
	end
	self._over = 0
	self._rest += dt
	if self._rest >= config.RecoverWait then
		self.left = math.min(1, self.left + dt / config.RecoverSeconds)
	end
	if self.left >= config.Again then
		self.isEmpty = false
	end
	return false
end

return Stamina
