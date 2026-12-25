--[[
	Which weather a night has at which minute. Pure: it comes only from the night, when its shift began and the
	server's clock, so every player sees the same without any traffic.
]]
local Keyframes = require("./Keyframes")
local WeatherConfig = require("../Config/WeatherConfig")

local Weather = {}

export type Now = { Rain: number, Fog: number, Wind: number, Wet: number }

local NAMES = { "Rain", "Fog", "Wind", "Wet" }
local HOURS = 6
local FOG_BREATHES = 0.14 -- how much the fog comes and goes by itself
local RAIN_WAVES = 0.3 -- the share of the rain that comes in waves

-- A repeatable number from 0 to 1. Whole numbers only, so every device gets the same answer.
local function pick(seed: number, salt: number): number
	local n = (math.floor(seed) % 65521 * 40503 + salt * 30011) % 65521
	n = n * (n + salt * 7 + 1) % 65521
	return n / 65521
end

-- The name of the plan for a night, and how many hours it is early or late.
function Weather.plan(night: number, seed: number): (string, number)
	local names = WeatherConfig.Nights[math.clamp(night, 1, #WeatherConfig.Nights)]
	local name = names[1 + math.floor(pick(seed, 1) * #names)]
	return name, (pick(seed, 2) * 2 - 1) * WeatherConfig.EarlierOrLater
end

-- The plan alone. `late` moves everything between midnight and 6, but not those two.
function Weather.at(name: string, late: number, hour: number): Now
	local slack = math.clamp(math.min(hour, HOURS - hour) / 1.5, 0, 1)
	local from, to, alpha = Keyframes.at(WeatherConfig.Plans[name] :: any, hour - late * slack)
	local now: any = {}
	for _, value in NAMES do
		now[value] = from[value] + (to[value] - from[value]) * alpha
	end
	return now
end

--[[
	How hard it blows right now, from 0 to 1: slow gusts that never come at the same distance. `later` is
	how many seconds the gust takes to get to where one looks.
]]
function Weather.gust(clock: number, later: number?): number
	local t = clock - (later or 0)
	local sum = math.sin(t * 0.37) + 0.7 * math.sin(t * 0.83 + 1.3) + 0.5 * math.sin(t * 0.171 + 4.1)
	return math.clamp(0.5 + sum / 3.6, 0, 1)
end

-- Rain comes in waves with the wind, and fog comes and goes over a minute or two.
function Weather.breathe(now: Now, clock: number): Now
	local wave = 1 - RAIN_WAVES * now.Wind * (1 - Weather.gust(clock))
	local breath = math.sin(clock * 0.057) * 0.6 + math.sin(clock * 0.023 + 2) * 0.4
	return {
		Rain = now.Rain * wave,
		Fog = math.clamp(now.Fog + FOG_BREATHES * breath * math.min(1, now.Fog * 3), 0, 1),
		Wind = now.Wind,
		Wet = now.Wet,
	}
end

-- Moves what is shown towards what should be. Returns whether anything changed.
function Weather.approach(shown: Now, goal: Now, most: number): boolean
	local hasChanged = false
	for _, value in NAMES do
		local step = math.clamp((goal :: any)[value] - (shown :: any)[value], -most, most)
		if step ~= 0 then
			(shown :: any)[value] += step
			hasChanged = true
		end
	end
	return hasChanged
end

return Weather
