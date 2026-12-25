--[[
	The way of a creature, as this screen draws it. The server tells one straight piece after another, each a moment
	before it begins (see server/Entities/Creature), so what is drawn here never waits for the network in between.

	The body stands on the floor of this device, not on the height the server says, and it turns slowly: all of it is
	heavier than a person.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Residents = require(ReplicatedStorage.Shared.Logic.Residents)

local FLAT = Vector3.new(1, 0, 1)
local TURNS_STANDING, TURNS_WALKING = math.rad(105), math.rad(260) -- a second
local CATCHES_UP = 7 -- how quickly a jump in what the server says is evened out
local ELSEWHERE = 9 -- studs. Further than this it really was put somewhere else
local ABOVE, BELOW = 3, 5 -- studs, where the floor is looked for
local LEVELS = 11 -- how quickly the body goes up or down a step

type Leg = { from: Vector3, to: Vector3, at: number, seconds: number }

local Way = {}
Way.__index = Way

function Way.new(model: Model): any
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Map") or workspace }
	params.RespectCanCollide = true
	local self = setmetatable({
		_model = model,
		_legs = {} :: { Leg },
		_floor = params,
		_isNew = false, -- the server has just changed its mind
		_shown = nil :: Vector3?,
		_gap = Vector3.zero, -- from where it should be to where it is drawn
		_yaw = nil :: number?,
		_height = 0,
		_connection = nil :: RBXScriptConnection?,
	}, Way)
	self._connection = model:GetAttributeChangedSignal("WalkAt"):Connect(function()
		self:_hear()
	end)
	self:_hear()
	return self
end

function Way:_hear()
	local model, legs = self._model, self._legs
	local at = model:GetAttribute("WalkAt")
	if not at then
		table.clear(legs)
		self._isNew = true
		return
	end
	local leg: Leg = {
		from = model:GetAttribute("WalkFrom"),
		to = model:GetAttribute("WalkTo"),
		at = at,
		seconds = model:GetAttribute("WalkSeconds"),
	}
	local last = legs[#legs]
	if last and last.at == leg.at and last.to == leg.to then
		return
	end
	-- One that begins before the last has ended takes the place of all of them.
	if not last or leg.at < last.at + last.seconds - 0.02 then
		table.clear(legs)
		self._isNew = true
	end
	table.insert(legs, leg)
end

local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

-- Where its feet are drawn now, and which way it looks.
function Way:update(dt: number): CFrame
	local now, legs = workspace:GetServerTimeNow(), self._legs
	while legs[2] and now >= legs[2].at do
		table.remove(legs, 1)
	end
	local leg: Leg? = legs[1]
	local at, look
	if leg then
		at = leg.from:Lerp(leg.to, Residents.along(leg.at, leg.seconds, now))
		look = (leg.to - leg.from) * FLAT
	else
		local stands = self._model:GetAttribute("At") :: CFrame
		at, look = stands.Position, stands.LookVector * FLAT
	end

	if self._isNew then
		self._isNew = false
		local gap = if self._shown then (self._shown - at) * FLAT else Vector3.zero
		self._gap = if gap.Magnitude < ELSEWHERE then gap else Vector3.zero
	end
	self._gap *= math.exp(-CATCHES_UP * dt)
	local place = at + self._gap

	local hit =
		workspace:Raycast(place + Vector3.new(0, ABOVE, 0), Vector3.new(0, -ABOVE - BELOW, 0), self._floor)
	local floor = if hit then hit.Position.Y else at.Y
	if not self._shown or math.abs(floor - self._height) > ABOVE then
		self._height = floor
	end
	self._height += (floor - self._height) * (1 - math.exp(-LEVELS * dt))
	place = Vector3.new(place.X, self._height, place.Z)
	self._shown = place

	if look.Magnitude > 1e-3 then
		local goal = yawOf(look)
		local yaw = self._yaw or goal
		local rest = (goal - yaw + math.pi) % (2 * math.pi) - math.pi
		local most = (if leg then TURNS_WALKING else TURNS_STANDING) * dt
		self._yaw = yaw + math.clamp(rest, -most, most)
	end
	return CFrame.new(place) * CFrame.Angles(0, self._yaw or 0, 0)
end

function Way:destroy()
	if self._connection then
		self._connection:Disconnect()
	end
end

return Way
