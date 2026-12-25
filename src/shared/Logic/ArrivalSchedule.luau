--[[
	Decides when the next customer comes and what kind. Pure.
	If there is no room for one kind, the other comes; if there is no room at all, the arrival waits.
]]
local ArrivalSchedule = {}
ArrivalSchedule.__index = ArrivalSchedule

type Room = { players: number, shoppers: number, freePumps: number }

function ArrivalSchedule.new(config: any, now: number, random: () -> number)
	return setmetatable({
		_config = config,
		_random = random,
		_nextAt = now + config.FirstAfter,
	}, ArrivalSchedule)
end

-- The average gap between arrivals, in seconds.
function ArrivalSchedule.interval(config: any, progress: number, players: number): number
	local base = config.IntervalAtStart
		+ (config.IntervalAtEnd - config.IntervalAtStart) * math.clamp(progress, 0, 1)
	return base / (1 + config.ExtraPerPlayer * (math.max(players, 1) - 1))
end

function ArrivalSchedule.maxShoppers(config: any, players: number): number
	return math.min(
		config.MaxShoppers,
		config.ShoppersForOne + config.ShoppersPerExtra * (math.max(players, 1) - 1)
	)
end

-- Somebody who is not in the schedule comes in place of the next one, so that there is not more to do than planned.
function ArrivalSchedule:giveWay(progress: number, players: number)
	self._nextAt += ArrivalSchedule.interval(self._config, progress, players)
end

-- Call regularly. `progress` is how far through the shift we are, 0 to 1.
function ArrivalSchedule:poll(now: number, progress: number, room: Room): ("Shopper" | "Driver")?
	local config = self._config
	if progress >= config.LastCall or now < self._nextAt then
		return nil
	end
	local fits = {
		Driver = room.freePumps > 0,
		Shopper = room.shoppers < ArrivalSchedule.maxShoppers(config, room.players),
	}
	local kind = if self._random() < config.DriverChance then "Driver" else "Shopper"
	if not fits[kind] then
		kind = if kind == "Driver" then "Shopper" else "Driver"
		if not fits[kind] then
			return nil
		end
	end
	local jitter = 1 + (self._random() * 2 - 1) * config.Jitter
	self._nextAt = now + ArrivalSchedule.interval(config, progress, room.players) * jitter
	return kind
end

return ArrivalSchedule
