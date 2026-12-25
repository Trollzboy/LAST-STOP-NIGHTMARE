--[[
	Who is up, who is down, and whether the shift is lost. Pure.
	  Downed players wake by themselves after a while, or sooner if a teammate helps them up.
	  Everyone down at once loses the shift. Once per shift there is a second chance instead: for someone
	  working alone, or when the last one standing leaves the game.
	  A mild catch, by one of the creatures, never ends the shift of someone working alone, and leaves them their second
	  chance. The Attendant comes back, a creature does not.
	Someone who leaves and comes back is as they were: leaving is not a way to get up.
]]
local CrewStatus = {}
CrewStatus.__index = CrewStatus

type Member = { isHere: boolean, wakesAt: number?, safeUntil: number, onChance: boolean, isMild: boolean }
type Config = { WakeSeconds: number, SoloWakeSeconds: number, GraceSeconds: number }

function CrewStatus.new(config: Config)
	return setmetatable({
		isLost = false,
		_config = config,
		_members = {} :: { [any]: Member },
		_chanceUsed = false,
		_deserted = false, -- the last one standing left
	}, CrewStatus)
end

function CrewStatus:add(key: any)
	local member = self._members[key]
		or { isHere = true, wakesAt = nil, safeUntil = -math.huge, onChance = false, isMild = false }
	member.isHere = true
	self._members[key] = member
end

function CrewStatus:_someoneUp(): boolean
	for _, member in self._members do
		if member.isHere and not member.wakesAt then
			return true
		end
	end
	return false
end

function CrewStatus:remove(key: any)
	local member = self._members[key]
	if member then
		member.isHere = false
		self._deserted = not member.wakesAt and not self:_someoneUp()
	end
end

function CrewStatus:isDown(key: any): boolean
	local member = self._members[key]
	return member ~= nil and member.wakesAt ~= nil
end

function CrewStatus:wakesAt(key: any): number?
	local member = self._members[key]
	return member and member.wakesAt
end

-- Just got up, so cannot be hunted yet.
function CrewStatus:isSafe(key: any, now: number): boolean
	local member = self._members[key]
	return member ~= nil and now < member.safeUntil
end

function CrewStatus:down(key: any, now: number, isMild: boolean?): boolean
	local member = self._members[key]
	if not member or not member.isHere or member.wakesAt or now < member.safeUntil then
		return false
	end
	member.wakesAt = now + self._config.WakeSeconds
	member.isMild = isMild == true
	self._deserted = false
	return true
end

-- Returns whether they were down.
function CrewStatus:revive(key: any, now: number): boolean
	local member = self._members[key]
	if not member or not member.wakesAt then
		return false
	end
	member.wakesAt = nil
	member.onChance = false
	member.safeUntil = now + self._config.GraceSeconds
	return true
end

-- Call regularly. Returns whoever woke up by themselves. Sets isLost when the shift is lost.
function CrewStatus:update(now: number): { any }
	local down = {}
	for key, member in self._members do
		if member.isHere and member.wakesAt then
			down[key] = member
		end
	end
	if next(down) and not self:_someoneUp() then
		local first, only = next(down)
		local isAlone = next(down, first) == nil
		local onChance = false
		for _, member in down do
			onChance = onChance or member.onChance
		end
		if isAlone and only.isMild and not onChance then
			only.onChance = true
			only.wakesAt = math.min(only.wakesAt, now + self._config.SoloWakeSeconds)
		elseif not self._chanceUsed and not onChance and (isAlone or self._deserted) then
			self._chanceUsed = true
			for _, member in down do
				member.onChance = true
				member.wakesAt = math.min(member.wakesAt, now + self._config.SoloWakeSeconds)
			end
		elseif not onChance then
			self.isLost = true
		end
	end

	local woken = {}
	if not self.isLost then
		for key, member in down do
			if now >= member.wakesAt then
				self:revive(key, now)
				table.insert(woken, key)
			end
		end
	end
	return woken
end

return CrewStatus
