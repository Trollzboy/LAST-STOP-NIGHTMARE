-- Money is always whole cents. Pure.
local Money = {}

function Money.format(cents: number): string
	return string.format("$%d.%02d", cents // 100, cents % 100)
end

return Money
