--[[
	The small movements of the player's own eyes: steps, landing, breathing, reaching for something, a start.
	Pure: it knows no camera. It returns what to add to where Roblox puts the camera, in the space of a body that
	faces where the player looks: x to the right, y up, z back.

	None of it may build up: when nothing happens, the eyes always come back to where they were.
]]
local Spring = require("./Spring")

local EyeMotion = {}
EyeMotion.__index = EyeMotion

local ZERO = Vector3.zero
local LONGEST_FRAME = 0.1
local SLOWEST_STEP, QUICKEST_STEP = 0.9, 0.18 -- seconds from one foot to the other
local SETTLE = 9 -- how quickly walking fades in and out
local SMOOTH = 20 -- takes the edge off a step that comes early or late
local MOST_KICK = 5 -- degrees. Several things at once never add up to more

export type Input = {
	velocity: Vector3, -- in the space of the body, studs a second
	isOnFloor: boolean,
	pace: string, -- "Walk", "Sprint" or "Crouch"
	pitch: number, -- radians up
	chest: number, -- studs from the middle of the body to the front of the chest
	crouch: number?, -- how far the hands' work bends the knees, in studs
	bend: number?, -- how far it leans the chest forward, in radians
	winded: number, -- 0 to 1
	amount: number, -- of everything under Comfort, 0 to 1
}

function EyeMotion.new(config: any, move: any)
	return setmetatable({
		_config = config,
		_move = move,
		_time = 0,
		_since = 1, -- seconds since the last step
		_every = 0.36, -- from one step to the next, as they come
		_side = 1,
		_walking = 0,
		_bob = ZERO, -- side, up, roll
		_bobSpeed = ZERO,
		_low = 0, -- crouching
		_lowSpeed = 0,
		_drop = 0, -- landing
		_dropSpeed = 0,
		_falling = 0,
		_slow = ZERO, -- follows the velocity
		_slowSpeed = ZERO,
		_kick = ZERO, -- up, tilt, view
		_kickSpeed = ZERO,
		_view = 0, -- sprinting
		_viewSpeed = 0,
		_breath = 0, -- through one breath
	}, EyeMotion)
end

-- One of the own feet has just come down. Steps and what is heard of them are always together.
function EyeMotion:step()
	self._every += (math.clamp(self._since, QUICKEST_STEP, SLOWEST_STEP) - self._every) * 0.5
	self._since = 0
	self._side = -self._side
end

-- A short reaction. `turn` is up and tilt in degrees, `view` how many degrees the view gets wider.
function EyeMotion:kick(turn: { number }, view: number, strength: number)
	-- A spring that is pushed with speed v goes as far as v / (speed * e).
	local push = self._config.KickSpeed * math.exp(1) * strength
	local most = MOST_KICK * self._config.KickSpeed * math.exp(1)
	local speed = self._kickSpeed + Vector3.new(turn[1], turn[2], view) * push
	self._kickSpeed = Vector3.new(
		math.clamp(speed.X, -most, most),
		math.clamp(speed.Y, -most, most),
		math.clamp(speed.Z, -most, most)
	)
end

function EyeMotion:_steps(comfort: any, input: Input, dt: number): Vector3
	local flat = Vector3.new(input.velocity.X, 0, input.velocity.Z).Magnitude
	local isWalking = input.isOnFloor and flat > 1.5
	self._walking += ((if isWalking then math.min(flat / 7, 1) else 0) - self._walking) * (1 - math.exp(
		-SETTLE * dt
	))
	self._since += dt
	local size = comfort[input.pace] or comfort.Walk
	-- 0 as a foot lands, 1 as the next one does. Slightly late or early steps never make it jump.
	local through = math.min(self._since / self._every, 1)
	local goal = Vector3.new(
		self._side * size.Side * math.cos(math.pi * through),
		-size.Up * math.cos(2 * math.pi * through),
		self._side * size.Roll * math.cos(math.pi * through)
	) * self._walking
	self._bob, self._bobSpeed = Spring.step(self._bob, self._bobSpeed, goal, SMOOTH, dt)
	return self._bob
end

--[[
	Returns where the eyes are from Roblox's camera (studs), how they are turned (up, left, tilt, in degrees),
	and how many degrees the view is wider.
]]
function EyeMotion:update(dt: number, input: Input): (Vector3, Vector3, number)
	dt = math.clamp(dt, 1e-3, LONGEST_FRAME)
	self._time += dt
	local config = self._config
	local comfort, amount = config.Comfort, input.amount

	-- What belongs to the body, and stays without any comfort movement
	local low = (if input.pace == "Crouch" then self._move.CrouchEyes else 0) + (input.crouch or 0)
	self._low, self._lowSpeed = Spring.step(self._low, self._lowSpeed, low, config.CrouchSpeed, dt)
	local down = (-math.deg(input.pitch) - config.LeanFrom) / (config.LeanTo - config.LeanFrom)
	down = math.clamp(down, 0, 1)
	local ahead = (input.chest + config.Ahead) * down * down * (3 - 2 * down)

	local bob = self:_steps(comfort, input, dt)

	-- Landing
	if not input.isOnFloor then
		self._falling = math.max(self._falling, -input.velocity.Y)
	elseif self._falling > 0 then
		self._dropSpeed += math.min(self._falling / comfort.HardFall, 1) * 10 * math.exp(1)
		self._falling = 0
	end
	self._drop, self._dropSpeed = Spring.step(self._drop, self._dropSpeed, 0, 10, dt)

	-- Setting off, stopping and stepping aside
	local flat = Vector3.new(input.velocity.X, 0, input.velocity.Z)
	self._slow, self._slowSpeed = Spring.step(self._slow, self._slowSpeed, flat, 6, dt)
	local walk = self._move.Speeds.Walk
	local push = math.clamp((flat.Z - self._slow.Z) / walk, -1, 1)
	local strafe = math.clamp(self._slow.X / walk, -1, 1)

	-- Breathing, which steps cover up
	local winded = math.clamp(input.winded, 0, 1)
	local seconds = comfort.BreathSeconds + (comfort.WindedSeconds - comfort.BreathSeconds) * winded
	self._breath = (self._breath + dt / seconds) % 1
	local breath = math.sin(2 * math.pi * self._breath) * (1 - 0.75 * self._walking)
	local breathUp = comfort.BreathUp + (comfort.WindedUp - comfort.BreathUp) * winded
	local breathPitch = comfort.BreathPitch + (comfort.WindedPitch - comfort.BreathPitch) * winded

	self._kick, self._kickSpeed = Spring.step(self._kick, self._kickSpeed, ZERO, config.KickSpeed, dt)
	local isSprinting = input.pace == "Sprint" and flat.Magnitude > walk * 0.5
	self._view, self._viewSpeed =
		Spring.step(self._view, self._viewSpeed, if isSprinting then config.SprintView else 0, 5, dt)

	local bend = input.bend or 0
	local offset = Vector3.new(
		bob.X * amount,
		-self._low + (bob.Y - self._drop * comfort.LandDrop + breath * breathUp) * amount,
		-ahead - math.sin(bend) * comfort.ReachAhead * amount
	)
	local turn = Vector3.new(
		push * comfort.StartPitch
			- self._drop * comfort.LandPitch
			+ breath * breathPitch
			- math.deg(bend) * comfort.ReachPitch
			+ self._kick.X,
		0,
		bob.Z - strafe * comfort.StrafeRoll + self._kick.Y
	) * amount
	return offset, turn, (self._view + self._kick.Z) * amount
end

return EyeMotion
