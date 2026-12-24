--[[
	Who is up, who is down, and whether the shift is lost. Pure.
	  Downed players wake by themselves after a while, or sooner if a teammate helps them up.
	  Everyone down at once loses the shift. Someone working alone gets one second chance per shift.
]]
local CrewStatus = {}
CrewStatus.__index = CrewStatus

type Config = { WakeSeconds: number, SoloWakeSeconds: number, GraceSeconds: number }

function CrewStatus.new(config: Config)
	return setmetatable({
		isLost = false,
		_config = config,
		_members = {} :: { [any]: { wakesAt: number?, safeUntil: number, onChance: boolean } },
		_chanceUsed = false,
	}, CrewStatus)
end

function CrewStatus:add(key: any)
	self._members[key] = self._members[key] or { wakesAt = nil, safeUntil = -math.huge, onChance = false }
end

function CrewStatus:remove(key: any)
	self._members[key] = nil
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

function CrewStatus:down(key: any, now: number): boolean
	local member = self._members[key]
	if not member or member.wakesAt or now < member.safeUntil then
		return false
	end
	member.wakesAt = now + self._config.WakeSeconds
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
	local count, someoneUp, last = 0, false, nil
	for _, member in self._members do
		count += 1
		last = member
		someoneUp = someoneUp or member.wakesAt == nil
	end
	if count > 0 and not someoneUp then
		if count == 1 and not self._chanceUsed then
			self._chanceUsed = true
			last.onChance = true
			last.wakesAt = math.min(last.wakesAt, now + self._config.SoloWakeSeconds)
		elseif count > 1 or not last.onChance then
			self.isLost = true
		end
	end

	local woken = {}
	if not self.isLost then
		for key, member in self._members do
			if member.wakesAt and now >= member.wakesAt then
				self:revive(key, now)
				table.insert(woken, key)
			end
		end
	end
	return woken
end

return CrewStatus
