--[[
	Adds up the look of the picture: the hour, the places the camera is in and what is going on. Pure.
	A look is { Lighting = { property = value }, Atmosphere = {}, Grade = {}, Glow = {}, Focus = {} }.
]]
local Keyframes = require("./Keyframes")

local Look = {}

export type Look = { [string]: { [string]: any } }
export type Box = { place: string, at: CFrame, half: Vector3 }

local WHITE = Color3.new(1, 1, 1)
local CLEARLY = 0.6

Look.Outside = "Outside"

-- How much of what is here belongs to none of these places: 1 is the open night.
function Look.open(weights: { [string]: number }): number
	local rest = 1
	for _, weight in weights do
		rest -= weight
	end
	return math.max(rest, 0)
end

-- How bright it is where these places meet. See LookConfig.Eyes.
function Look.bright(weights: { [string]: number }, bright: { [string]: number }): number
	local sum = Look.open(weights) * bright.Outside
	for place, weight in weights do
		sum += (bright[place] or bright.Outside) * weight
	end
	return sum
end

-- Lets the eyes follow the light. Returns what they are used to now, and how much that changes the exposure.
function Look.adapt(usedTo: number, bright: number, eyes: any, seconds: number): (number, number)
	local takes = if bright > usedTo then eyes.ToBright else eyes.ToDark
	usedTo = bright + (usedTo - bright) * math.exp(-seconds / takes)
	if math.abs(usedTo - bright) < 0.01 then
		usedTo = bright
	end
	local gap = bright - usedTo
	return usedTo, gap * (if gap > 0 then eyes.Glare else eyes.Dark)
end

-- The hour alone, from keys like those in MoodConfig.
function Look.at(keys: { any }, hour: number): Look
	local from, to, alpha = Keyframes.at(keys, hour)
	local look = {}
	for group, values in from do
		if type(values) ~= "table" then
			continue -- Hour
		end
		look[group] = {}
		for property, start in values do
			local goal = to[group][property]
			look[group][property] = if typeof(start) == "Color3"
				then start:Lerp(goal, alpha)
				else start + (goal - start) * alpha
		end
	end
	return look
end

-- Changes a look by part of a change from LookConfig: 0 is nothing, 1 is all of it.
function Look.add(look: Look, change: any, weight: number)
	if weight <= 0 then
		return
	end
	for group, values in change do
		if type(values) ~= "table" then
			continue -- In, Out
		end
		local target = look[group]
		if not target then
			target = {}
			look[group] = target
		end
		for property, value in values do
			local old = target[property]
			if typeof(value) == "Color3" then
				local by = WHITE:Lerp(value, weight)
				old = old or WHITE
				target[property] = Color3.new(
					math.clamp(old.R * by.R, 0, 1),
					math.clamp(old.G * by.G, 0, 1),
					math.clamp(old.B * by.B, 0, 1)
				)
			else
				target[property] = (old or 0) + value * weight
			end
		end
	end
end

local function outside(box: Box, position: Vector3): number
	local at = box.at:PointToObjectSpace(position)
	return Vector3.new(
		math.max(math.abs(at.X) - box.half.X, 0),
		math.max(math.abs(at.Y) - box.half.Y, 0),
		math.max(math.abs(at.Z) - box.half.Z, 0)
	).Magnitude
end

--[[
	How much of each place a position is in: 1 inside a box, fading to 0 at `softEdge` studs from it.
	Together never more than 1, so places that touch share the space between them.
]]
function Look.places(boxes: { Box }, position: Vector3, softEdge: number): { [string]: number }
	local weights, sum = {}, 0
	for _, box in boxes do
		local weight = math.clamp(1 - outside(box, position) / softEdge, 0, 1)
		if weight > (weights[box.place] or 0) then
			sum += weight - (weights[box.place] or 0)
			weights[box.place] = weight
		end
	end
	if sum > 1 then
		for place, weight in weights do
			weights[place] = weight / sum
		end
	end
	return weights
end

-- The one place to count as "here", for things that cannot blend. `Outside` is outside all boxes.
-- It changes only when another place has clearly won, so standing in a doorway does not switch to and fro.
function Look.main(weights: { [string]: number }, current: string): string
	local open = 1
	for place, weight in weights do
		open -= weight
		if weight > CLEARLY then
			return place
		end
	end
	return if open > CLEARLY then Look.Outside else current
end

-- Moves how strongly an event is felt towards on or off, by its own speed.
function Look.approach(weight: number, isOn: boolean, change: any, seconds: number): number
	local takes = if isOn then change.In else change.Out
	local step = if takes > 0 then seconds / takes else 1
	return if isOn then math.min(1, weight + step) else math.max(0, weight - step)
end

return Look
