--[[
	Where a walking body puts its feet. A foot that carries weight stays exactly where it is on the floor, so
	feet never slide; the other one swings to where the body will be. Steps follow the distance really walked,
	so any speed looks right. A body that turns or stops takes the small steps it needs to stand well again.

	Distances are in the world. `leg` is the length of a leg, and everything else is measured in it.
]]
local Gait = {}
Gait.__index = Gait

export type Foot = {
	side: number, -- -1 left, 1 right
	at: Vector3, -- the middle of the sole, in the world, as if it were flat on the floor
	yaw: number,
	swing: number?, -- 0 to 1 through a step; nil while it carries weight
	lift: number, -- studs above the floor
	pitch: number, -- above 0 the toes are up, below 0 the heel is
	from: Vector3,
	fromYaw: number,
	goal: Vector3,
	begun: number,
	part: number,
}
export type Mode = "Step" | "Stand" | "Slide"

local STARTS, STOPS = 1.1, 0.7 -- studs a second
local FRONT = 0.44 -- how much of a stride's ground contact is in front of the body
local LANDED = 0.25 -- of a stride. A foot this far into a new one has landed
local PITCH_SPEED = 16 -- radians a second
local LIFT_SPEED = 3 -- leg lengths a second
local TOE_UP, HEEL_UP = math.rad(20), math.rad(48)
local STEP_SECONDS = 0.3 -- of a small step while standing
local LIMP_LATE = 0.1 -- of a stride. So much later the right foot comes down, at the most
local LIMP_LOW = 0.75 -- and so much less the left one is lifted
local NEAR_YAW = math.rad(16) -- how far a foot may be turned from how it should stand

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function angleTo(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

-- style: Stride, StepHeight, Stance, Splay, Stagger, Near, Limp. See MotionConfig.
function Gait.new(leg: number, hipWidth: number, style: any)
	local limp = style.Limp or 0
	return setmetatable({
		leg = leg,
		half = hipWidth * style.Stance,
		style = style,
		speed = 0,
		heading = -Vector3.zAxis,
		isWalking = false,
		phase = 0,
		spot = nil :: Vector3?,
		yaw = 0,
		feet = {
			{ side = -1, lift = 0, pitch = 0, part = 0, begun = 0 } :: any,
			{ side = 1, lift = 0, pitch = 0, part = 0.5 + LIMP_LATE * limp, begun = 0 } :: any,
		} :: { Foot },
	}, Gait)
end

--[[
	Pure numbers, for tuning and tests: how long one full cycle of two steps is, and for how much of it each
	foot is on the floor. Below half of it, both feet are in the air for a moment: running.
]]
function Gait.stride(leg: number, speed: number, factor: number): (number, number)
	local size = math.sqrt(leg / 1.75) -- longer legs swing slower
	local cycles = (1.05 + 0.095 * speed / size) / size / factor
	local duty = 0.62 - 0.027 * math.max(speed / size - 4, 0)
	return speed / cycles, math.clamp(duty, 0.36, 0.62)
end

local function rightOf(yaw: number): Vector3
	return Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
end

function Gait:_neutral(foot: Foot): Vector3
	local right = rightOf(self.yaw)
	local forward = Vector3.new(-math.sin(self.yaw), 0, -math.cos(self.yaw))
	-- One foot a little in front: nobody stands with both toes on a line.
	return self.spot + right * (foot.side * self.half) + forward * (foot.side * self.style.Stagger * self.leg)
end

-- Puts both feet where they belong at once, for a body that has just appeared.
function Gait:place(spot: Vector3, yaw: number)
	self.spot, self.yaw, self.speed, self.isWalking = spot, yaw, 0, false
	for _, foot in self.feet do
		foot.at = self:_neutral(foot)
		foot.yaw = yaw - foot.side * self.style.Splay
		foot.swing, foot.lift, foot.pitch = nil, 0, 0
		foot.from, foot.fromYaw, foot.goal = foot.at, foot.yaw, foot.at
	end
end

-- Moves towards a value, but never faster than `most`.
local function towards(value: number, target: number, most: number): number
	return value + math.clamp(target - value, -most, most)
end

local function liftOff(foot: Foot, begun: number)
	foot.from, foot.fromYaw, foot.swing, foot.begun = foot.at, foot.yaw, 0, begun
end

-- The first step: the foot that is further behind goes, and the other is taken to be under the body.
function Gait:_start(duty: number)
	self.isWalking = true
	local left, right = self.feet[1], self.feet[2]
	local isRightBehind = (right.at - left.at):Dot(self.heading) < 0
	local first = if right.swing or (isRightBehind and not left.swing) then right else left
	-- In the middle of its time on the floor, the other foot is under the body.
	local under = duty * FRONT
	self.phase = (under - (if first == left then right.part else left.part)) % 1
	liftOff(first, math.clamp((((self.phase + first.part) % 1) - duty) / (1 - duty), 0, 0.9))
end

function Gait:_walk(moved: number, dt: number)
	local leg, style = self.leg, self.style
	local length, duty = Gait.stride(leg, self.speed, style.Stride)
	if not self.isWalking then
		self:_start(duty)
	end
	self.phase = (self.phase + moved / length) % 1
	local contact = duty * length -- how far the body goes over a foot
	local effort = math.clamp(contact / (1.25 * leg), 0, 1)
	local right = rightOf(self.yaw)
	for _, foot in self.feet do
		local part = (self.phase + foot.part) % 1
		local aside = right * (foot.side * self.half * style.WalkWidth)
		local pitch
		-- Slowing down makes the time on the floor longer. A foot that is already on its way still finishes.
		local isOnItsWay = foot.swing ~= nil and part > LANDED
		if part < duty and not isOnItsWay then
			if foot.swing then
				foot.at, foot.swing = foot.goal, nil
			elseif (self.spot - foot.at).Magnitude > 1.6 * leg then -- a whole step was missed
				foot.at = self.spot + self.heading * (FRONT * contact - part * length) + aside
			end
			foot.lift = 0
			local q = part / duty
			pitch = if q < 0.2
				then TOE_UP * effort * (1 - q / 0.2)
				elseif q > 0.5 then -HEEL_UP * effort * ((q - 0.5) / 0.5) ^ 1.4
				else 0
		else
			local through = (part - duty) / (1 - duty)
			if not foot.swing then
				liftOff(foot, through)
			end
			local t = math.clamp((through - foot.begun) / (1 - foot.begun), foot.swing, 1)
			foot.swing = t
			foot.goal = self.spot + self.heading * ((1 - part) * length + FRONT * contact) + aside
			foot.at = foot.from:Lerp(foot.goal, smooth(t))
			foot.yaw = foot.fromYaw
				+ angleTo(foot.fromYaw, self.yaw - foot.side * style.Splay) * smooth(math.min(t * 1.4, 1))
			local lift = style.StepHeight * leg * (0.55 + 0.45 * effort) * math.sin(math.pi * t ^ 0.8)
			if foot.side < 0 then
				lift *= 1 - LIMP_LOW * (style.Limp or 0) -- dragged along
			end
			foot.lift = towards(foot.lift, lift, LIFT_SPEED * leg * dt)
			pitch = if t < 0.3
				then -HEEL_UP * effort * (1 + 0.15 * t / 0.3)
				elseif t < 0.75 then -HEEL_UP * effort * 1.15 * (1 - smooth((t - 0.3) / 0.45))
				else TOE_UP * effort * smooth((t - 0.75) / 0.25)
		end
		foot.pitch = towards(foot.pitch, pitch, PITCH_SPEED * dt)
	end
end

-- Finishes the step it was in, then moves any foot that does not stand well, one at a time.
function Gait:_settle(dt: number)
	self.isWalking = false
	local swinging, worst, most = nil, nil, 1
	for _, foot in self.feet do
		if foot.swing then
			swinging = foot
		else
			local gap = (foot.at - self:_neutral(foot)).Magnitude / (self.style.Near * self.leg)
			local turn = math.abs(angleTo(foot.yaw, self.yaw - foot.side * self.style.Splay)) / NEAR_YAW
			if math.max(gap, turn) > most then
				worst, most = foot, math.max(gap, turn)
			end
			foot.lift = 0
			foot.pitch = towards(foot.pitch, 0, PITCH_SPEED * dt)
		end
	end
	if not swinging and worst then
		liftOff(worst, 0)
		swinging = worst
	end
	local foot = swinging
	if foot then
		local t = math.min(foot.swing + dt / STEP_SECONDS, 1)
		foot.goal = self:_neutral(foot)
		foot.at = foot.from:Lerp(foot.goal, smooth(t))
		foot.yaw = foot.fromYaw + angleTo(foot.fromYaw, self.yaw - foot.side * self.style.Splay) * smooth(t)
		-- Only as high as the step is long.
		local size = math.clamp((foot.goal - foot.from).Magnitude / self.leg + 0.25, 0, 1)
		local up = math.sin(math.pi * t)
		foot.lift =
			towards(foot.lift, 0.6 * self.style.StepHeight * self.leg * size * up, LIFT_SPEED * self.leg * dt)
		foot.pitch = towards(foot.pitch, -0.5 * size * up, PITCH_SPEED * dt)
		foot.swing = if t < 1 then t else nil
		if t >= 1 then
			foot.lift = 0
		end
	end
end

--[[
	spot   the floor under the middle of the body, yaw: which way it faces
	mode   "Step": it may walk. "Stand": it is not walking; if it is pushed along, its feet go with it.
	       "Slide": its legs never move at all
]]
function Gait:update(spot: Vector3, yaw: number, mode: Mode, dt: number)
	if not self.spot or mode == "Slide" then
		local speed = if self.spot then flat(spot - self.spot).Magnitude / dt else 0
		self:place(spot, yaw)
		self.speed = speed
		return
	end
	local change = spot - self.spot
	local way = flat(change)
	local moved = way.Magnitude
	self.spot, self.yaw = spot, yaw
	local speed = moved / dt
	self.speed += (speed - self.speed) * (1 - math.exp(-(if speed < 0.3 * self.speed then 32 else 14) * dt))
	for _, foot in self.feet do
		foot.at += Vector3.new(0, change.Y, 0)
		foot.from += Vector3.new(0, change.Y, 0)
	end
	if mode == "Step" and self.speed > (if self.isWalking then STOPS else STARTS) then
		if moved > 0.3 * dt then
			local blend = if self.isWalking then 1 - math.exp(-16 * dt) else 1
			local heading = self.heading:Lerp(way / moved, blend)
			self.heading = if heading.Magnitude > 0.1 then heading.Unit else way / moved
		end
		self:_walk(moved, dt)
		return
	end
	if mode == "Stand" and moved > 0 then
		for _, foot in self.feet do
			foot.at += way
			foot.from += way
		end
	end
	self:_settle(dt)
end

return Gait
