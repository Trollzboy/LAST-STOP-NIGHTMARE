--[[
	Decides what each arriving customer really is. Pure.
	Tells come from a shuffled bag, so all of them turn up before any repeats.
]]
local CastList = {}
CastList.__index = CastList

-- wrong: for the results, instead of what the rule says
export type Case = {
	category: "Normal" | "Suspicious" | "Anomalous",
	tell: string?,
	habit: any?,
	wrong: string?,
}

function CastList.new(config: any, random: () -> number)
	return setmetatable({
		_config = config,
		_random = random,
		_dealt = 0,
		_inARow = 0,
		_quiet = 0,
		_bag = {} :: { any },
		_anyAnomaly = false,
		_forced = nil :: string?,
	}, CastList)
end

function CastList:_nextTell(): string
	if #self._bag == 0 then
		self._bag = table.clone(self._config.Rules)
		for i = #self._bag, 2, -1 do
			local j = math.floor(self._random() * i) + 1
			self._bag[i], self._bag[j] = self._bag[j], self._bag[i]
		end
	end
	-- Taken from the end. The first of a shift must be one players can see in person.
	local index = #self._bag
	while not self._anyAnomaly and self._bag[index].CameraOnly do
		index -= 1
	end
	return table.remove(self._bag, index).Id
end

-- Makes the next customer an anomaly with this tell. For testing in Studio.
function CastList:force(tell: string)
	self._forced = tell
end

-- The customer asked for with force(), once.
function CastList:takeForced(): Case?
	local tell = self._forced
	self._forced = nil
	return if tell then { category = "Anomalous", tell = tell } else nil
end

-- `progress` is how far through the shift we are, 0 to 1.
function CastList:deal(progress: number): Case
	local casting = self._config.Casting
	self._dealt += 1
	local forced = self:takeForced()
	if forced then
		return forced
	end

	local chance = casting.AnomalousAtStart
		+ (casting.AnomalousAtEnd - casting.AnomalousAtStart) * math.clamp(progress, 0, 1)
	local roll = self._random()
	local isAnomalous = self._dealt > casting.OpeningNormals
		and self._inARow < casting.MostInARow
		and (roll < chance or self._quiet >= casting.LongestQuiet)
	if isAnomalous then
		self._inARow += 1
		self._quiet = 0
		local tell = self:_nextTell()
		self._anyAnomaly = true
		return { category = "Anomalous", tell = tell }
	end
	self._inARow = 0
	self._quiet += 1
	if self._dealt > 1 and self._random() < casting.Suspicious then
		local habits = self._config.Habits
		return { category = "Suspicious", habit = habits[math.floor(self._random() * #habits) + 1] }
	end
	return { category = "Normal" }
end

return CastList
