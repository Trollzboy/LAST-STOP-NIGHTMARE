-- Buying station upgrades, and what the crew's upgrades add up to. Pure.
local UpgradeConfig = require("../Config/UpgradeConfig")
local Progress = require("./Progress")

local Upgrades = {}

type Levels = { [string]: number }

local byId = {}
for _, upgrade in UpgradeConfig do
	byId[upgrade.Id] = upgrade
end

-- The best of what several players own.
function Upgrades.best(owned: { Levels }): Levels
	local best = {}
	for id, upgrade in byId do
		best[id] = 0
		for _, levels in owned do
			best[id] = math.clamp(levels[id] or 0, best[id], #upgrade.Levels)
		end
	end
	return best
end

-- The number the game should use.
function Upgrades.value(levels: Levels, id: string): number
	local upgrade = byId[id]
	local bought = upgrade.Levels[levels[id] or 0]
	return if bought then bought.Value else upgrade.Base
end

--[[
	Buys one level and takes the coins. `level` is the level the player saw on the button: a double press must
	not buy the next one too. Returns nil, or why not, in which case nothing changed.
]]
function Upgrades.buy(profile: any, id: string, level: number): string?
	local upgrade = byId[id]
	local owned = profile.upgrades[id] or 0
	local offer = upgrade and upgrade.Levels[owned + 1]
	if not offer or level ~= owned + 1 then
		return "That is not for sale"
	elseif Progress.level(profile.xp) < offer.FromLevel then
		return `You need to be level {offer.FromLevel}`
	elseif profile.coins < offer.Cost then
		return `You need {offer.Cost - profile.coins} more coins`
	end
	profile.coins -= offer.Cost
	profile.upgrades[id] = level
	return nil
end

-- How many different upgrades this player could buy a level of right now, with what they have.
function Upgrades.countAffordable(profile: any): number
	local level, count = Progress.level(profile.xp), 0
	for id, upgrade in byId do
		local offer = upgrade.Levels[(profile.upgrades[id] or 0) + 1]
		count += if offer and level >= offer.FromLevel and profile.coins >= offer.Cost then 1 else 0
	end
	return count
end

return Upgrades
