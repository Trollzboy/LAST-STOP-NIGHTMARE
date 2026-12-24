--[[
	One car at one pump: Waiting -> Fueling -> Payment -> Done.
	Fueling stops by itself at the requested amount. Pure.
]]
local FuelJob = {}
FuelJob.__index = FuelJob

export type Phase = "Waiting" | "Fueling" | "Payment" | "Done"

function FuelJob.new(gallons: number, gallonsPerSecond: number, pricePerGallon: number)
	return setmetatable({
		phase = "Waiting" :: Phase,
		gallons = gallons,
		price = gallons * pricePerGallon,
		duration = gallons / gallonsPerSecond,
		startedAt = nil :: number?,
	}, FuelJob)
end

function FuelJob:start(now: number): boolean
	if self.phase ~= "Waiting" then
		return false
	end
	self.phase = "Fueling"
	self.startedAt = now
	return true
end

function FuelJob:pumped(now: number): number
	if not self.startedAt then
		return 0
	end
	return math.clamp((now - self.startedAt) / self.duration, 0, 1) * self.gallons
end

-- Returns true on the update in which the tank becomes full.
function FuelJob:update(now: number): boolean
	if self.phase == "Fueling" and now - self.startedAt >= self.duration then
		self.phase = "Payment"
		return true
	end
	return false
end

-- Returns the price once, then nil.
function FuelJob:collect(): number?
	if self.phase ~= "Payment" then
		return nil
	end
	self.phase = "Done"
	return self.price
end

return FuelJob
