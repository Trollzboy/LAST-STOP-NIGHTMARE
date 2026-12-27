--[[
	The way of a creature, of a customer or of the Attendant, as this screen draws it. The server tells it before it
	begins (see Logic/Legs), so what is drawn here never waits for the network in between.

	The body stands on the floor of this device, not on the height the server says. A creature turns slowly: all of it
	is heavier than a person. A person walks round a corner and does not turn on the spot.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Legs = require(ReplicatedStorage.Shared.Logic.Legs)

local FLAT = Vector3.new(1, 0, 1)
local TURNS = { -- a second
	Creature = { Standing = math.rad(105), Walking = math.rad(260) },
	Person = { Standing = math.rad(210), Walking = math.rad(400) },
}
local CATCHES_UP = 7 -- how quickly a jump in what the server says is evened out
local ELSEWHERE = 9 -- studs. Further than this it really was put somewhere else
local ABOVE, BELOW = 3, 5 -- studs, where the floor is looked for
local SLOWEST = 0.1 -- studs in the time a corner takes. Slower than this it does not turn to where it goes
local LEVELS = 11 -- how quickly the body goes up or down a step

local Way = {}
Way.__index = Way

function Way.new(model: Model, isPerson: boolean?): any
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Map") or workspace }
	params.RespectCanCollide = true
	local self = setmetatable({
		_model = model,
		_legs = {} :: { Legs.Leg },
		_isPerson = isPerson == true,
		_turns = if isPerson then TURNS.Person else TURNS.Creature,
		_floor = params,
		_isNew = false, -- the server has just changed its mind
		_shown = nil :: Vector3?,
		_gap = Vector3.zero, -- from where it should be to where it is drawn
		_yaw = nil :: number?,
		_height = 0,
		_connection = nil :: RBXScriptConnection?,
	}, Way)
	self._connection = model:GetAttributeChangedSignal("Legs"):Connect(function()
		self:_hear()
	end)
	self:_hear()
	return self
end

function Way:_hear()
	local now = workspace:GetServerTimeNow()
	local legs = Legs.read(self._model:GetAttribute("Legs"))
	-- More of the same way, or another one: then it begins where the body is drawn.
	local goesOn = false
	for _, old in self._legs do
		if now <= old.at + old.seconds + Legs.Soft then
			for _, leg in legs do
				goesOn = goesOn or math.abs(leg.at - old.at) < 0.01 and (leg.to - old.to).Magnitude < 0.05
			end
			break
		end
	end
	self._isNew = self._isNew or not goesOn
	self._legs = legs
end

local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

-- Where its feet are drawn now, and which way it looks.
function Way:update(dt: number): CFrame
	local legs = self._legs
	local at, look
	if legs[1] then
		local now = workspace:GetServerTimeNow()
		if self._isPerson then
			at, look = Legs.soft(legs, now)
		else
			while legs[2] and now >= legs[2].at do
				table.remove(legs, 1)
			end
			at, look = Legs.place(legs, now), (legs[1].to - legs[1].from) * FLAT
		end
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

	-- On the way onto a stool the only floor there is would be its seat.
	local hit = if self._model:GetAttribute("Perched")
		then nil
		else workspace:Raycast(
			place + Vector3.new(0, ABOVE, 0),
			Vector3.new(0, -ABOVE - BELOW, 0),
			self._floor
		)
	local floor = if hit then hit.Position.Y else at.Y
	if not self._shown or math.abs(floor - self._height) > ABOVE then
		self._height = floor
	end
	self._height += (floor - self._height) * (1 - math.exp(-LEVELS * dt))
	place = Vector3.new(place.X, self._height, place.Z)
	self._shown = place

	if look.Magnitude > SLOWEST then
		local goal = yawOf(look)
		local yaw = self._yaw or goal
		local rest = (goal - yaw + math.pi) % (2 * math.pi) - math.pi
		local most = (if legs[1] then self._turns.Walking else self._turns.Standing) * dt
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
