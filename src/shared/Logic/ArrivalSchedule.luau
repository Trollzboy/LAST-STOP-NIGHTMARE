--[[
	Decides when the next customer comes and what kind. Pure.
	If there is no room for one kind, the other comes; if there is no room at all, the arrival waits.
]]
local ArrivalSchedule = {}
ArrivalSchedule.__index = ArrivalSchedule

export type Kind = "Shopper" | "Driver" | "Diner" | "Lodger" | "Breakdown"
type Room = {
	players: number,
	shoppers: number, -- everybody on foot, wherever they go
	freePumps: number,
	stools: number?, -- how many more may sit down at the coffee counter
	coffeeShare: number?, -- how many of the shoppers go there instead
	hasRoom: boolean?, -- whether somebody can come to the motel desk
	motelShare: number?, -- how many of the shoppers go there instead
	repairShare: number?, -- how many of the cars are broken. nil or 0 if none can be
}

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
function ArrivalSchedule:poll(now: number, progress: number, room: Room): Kind?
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
	if kind == "Driver" then
		local broken = room.repairShare or 0
		return if broken > 0 and self._random() < broken then "Breakdown" else kind
	end
	local coffee = if (room.stools or 0) > 0 then room.coffeeShare or 0 else 0
	local motel = if room.hasRoom then room.motelShare or 0 else 0
	if coffee + motel > 0 then
		local roll = self._random()
		return if roll < coffee then "Diner" elseif roll < coffee + motel then "Lodger" else kind
	end
	return kind
end

return ArrivalSchedule
