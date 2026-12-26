--[[
	One broken car: Broken -> Known -> Fixed. Somebody has to look before anything can be fitted, and only the right
	part fits. Pure.
]]
local RepairJob = {}
RepairJob.__index = RepairJob

export type State = "Broken" | "Known" | "Fixed"

-- What is wrong with the next car, by weight.
function RepairJob.pick(config: any, random: () -> number): string
	local names, total = {}, 0
	for name, fault in config.Faults do
		table.insert(names, name)
		total += fault.Weight
	end
	table.sort(names)
	local roll = random() * total
	for _, name in names do
		roll -= config.Faults[name].Weight
		if roll < 0 then
			return name
		end
	end
	return names[#names]
end

function RepairJob.new(config: any, fault: string)
	return setmetatable({
		state = "Broken" :: State,
		fault = config.Faults[fault],
		_isPaid = false,
	}, RepairJob)
end

-- Returns whether this is news.
function RepairJob:look(): boolean
	if self.state ~= "Broken" then
		return false
	end
	self.state = "Known"
	return true
end

-- Returns whether it fits. A car is repaired only once.
function RepairJob:fit(part: string?): boolean
	if self.state ~= "Known" or part ~= self.fault.Needs then
		return false
	end
	self.state = "Fixed"
	return true
end

-- The price once, then nil.
function RepairJob:settle(): number?
	if self.state ~= "Fixed" or self._isPaid then
		return nil
	end
	self._isPaid = true
	return self.fault.Price
end

function RepairJob.crew(config: any, players: number): any
	return config.Crew[math.clamp(players, 1, #config.Crew)]
end

return RepairJob
