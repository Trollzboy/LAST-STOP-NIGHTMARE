-- How much danger the station is in. Hidden from players; the Night Director reads it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnomalyConfig = require(ReplicatedStorage.Shared.Config.AnomalyConfig)

local Threat = {}

local level = 0

-- `reason` is an entry in AnomalyConfig.Threat.
function Threat.add(reason: string)
	local change = AnomalyConfig.Threat[reason]
	assert(change, `Unknown threat {reason}`)
	level = math.clamp(level + change, 0, AnomalyConfig.Threat.Max)
end

function Threat.get(): number
	return level
end

function Threat.reset()
	level = 0
end

return Threat
