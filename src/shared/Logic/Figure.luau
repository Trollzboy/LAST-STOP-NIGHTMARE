--[[
	Works out the pose of a whole body: how much every joint is turned. It knows nothing about instances, so it
	can be tested and drawn by itself. client/Motion reads the joints of real bodies and writes the pose to them.

	  Figure:walk()   the whole pose, for customers and the Attendant
	  Figure:wear()   what is added on top of the animation of a player's own avatar

	Spaces: "body" is the space of the HumanoidRootPart where it is drawn. A joint's turn is relative to the
	bone it hangs on, and with every turn at zero the body stands straight with its arms down.
]]
local Gait = require("./Gait")
local Glide = require("./Glide")
local Layers = require("./Layers")
local Limb = require("./Limb")
local Spring = require("./Spring")

local Figure = {}
Figure.__index = Figure

export type Skeleton = {
	bones: { [string]: Vector3 }, -- from the joint before it
	ground: number, -- where the floor is, in the space of the root part
	sole: number, -- how high the ankle is above the floor
	foot: number, -- from the ankle to the ball of the foot
	palm: number, -- from the wrist to the middle of the hand
}
export type Pose = { [string]: CFrame }
export type Input = {
	mode: Gait.Mode?,
	look: Vector3?, -- what it would like to look at, in the world
	mustLook: boolean?,
	isWaiting: boolean?,
	patience: number?,
	isBusy: boolean?, -- its hands have something to do, so no resting poses
	seat: number?, -- it sits: how high the seat is over the floor
	tips: boolean?, -- what it should hold upright is at a slant
	isFrozen: boolean?, -- it stops in the middle of whatever it does, and does not breathe
	-- A carried box: its middle in the space of the root, half its width, and where on its sides the hands are
	box: { at: Vector3, half: number, grip: Vector3? }?,
	-- For players only
	isOnFloor: boolean?,
	isHunted: boolean?,
	isCalm: boolean?, -- asked for less motion: no leaning, no bending when landing
	isDown: boolean?,
	crouch: number?, -- 0 to 1
	-- The player's own body, seen through its own eyes: where the eyes are and look, in the space of the body.
	eye: CFrame?,
	chest: number?, -- with `eye`: half as deep as the chest
	stand: number?, -- and how high the eyes are while standing
}

local SIDES = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }
local LONGEST_FRAME = 0.1
local IMPATIENT = 0.35
local SIT_SECONDS = 0.6
local ANGLES = CFrame.fromOrientation
-- For the own eyes
local OWN_CHEST = 0.25 -- so much of the leaning is left, or the chest would come into view
local OWN_BENT = 0.25 -- studs
local OWN_HIPS = 0.35 -- the same for the animation of the avatar
local OWN_FRONT = 0.1 -- studs. The chest stays behind this line in front of the eyes, or it would fill the view
local HAND_UP, HAND_DOWN = -0.4, -0.62 -- a hand at work stays between these, in the lower part of the view
local HAND_ASIDE = 0.36 -- arms come from the sides and leave the middle free
local HAND_NEAR, HAND_FAR = 0.8, 0.98 -- arm lengths. The farther, the less a hand hides
local GRIP = Vector3.new(0, -0.25, 0.1)
local SLANT = math.rad(-38) -- a cup that is not level
local MOST_BENT = math.rad(55) -- a wrist that keeps a cup level

local function turnOf(cframe: CFrame): CFrame
	return cframe - cframe.Position
end

-- How a wrist has to be bent so that what stands in the fist, from the little finger to the thumb, stands upright.
local function levelWrist(lowerArm: CFrame): CFrame
	local thumb = -lowerArm.ZVector
	local axis = thumb:Cross(Vector3.yAxis)
	if axis.Magnitude < 1e-3 then
		return CFrame.identity
	end
	local angle = math.min(math.atan2(axis.Magnitude, thumb.Y), MOST_BENT)
	return lowerArm:Inverse() * CFrame.fromAxisAngle(axis.Unit, angle) * lowerArm
end

function Figure.new(skeleton: Skeleton, style: any, config: any, seed: number)
	local bones = skeleton.bones
	local self = setmetatable({
		skeleton = skeleton,
		style = style,
		config = config,
		layers = Layers.new(config.Poses),
		glide = Glide.new(),
		upperLeg = -bones.LeftKnee.Y,
		lowerLeg = -bones.LeftAnkle.Y,
		upperArm = -bones.LeftElbow.Y,
		lowerArm = -bones.LeftWrist.Y + skeleton.palm,
		pose = {} :: Pose,
		_seed = math.floor(seed) % 2147483646 + 1,
		_isNew = true,
		_sat = 0,
		_time = 0,
		_drop = 0, -- how far the hips are below where they are when standing straight
		_dropSpeed = 0,
		_aside = 0,
		_asideSpeed = 0,
		_swing = 0,
		_swingSpeed = 0,
		_breath = 0, -- how many breaths it has taken
		_holdAt = 0, -- when it holds its breath next, and until when
		_holdTill = 0,
		_turned = 0, -- how far the chest has turned along with the head
		_turnedSpeed = 0,
		_moving = 0,
		_running = 0,
		_slow = 0,
		_slowSpeed = 0,
		_side = 1,
		_shiftAt = 0,
		_look = Vector3.zero, -- up, left
		_lookSpeed = Vector3.zero,
		_glance = Vector3.zero,
		_glanceAt = 0,
		_isLooking = false,
		_ticked = Vector3.zero, -- where a head that turns in ticks has got to
		_tickAt = 0,
		ticks = 0, -- how often it has turned so. For what is heard of it
		paws = nil :: any,
		_still = 0,
		_rest = nil :: string?,
		_restAt = 0,
		_fidgetAt = 0,
		_talked = 0,
		_velocity = Vector3.zero,
		_lean = Vector3.zero,
		_leanSpeed = Vector3.zero,
		_yaw = 0,
		_falling = 0,
		_lying = 0,
		_windedUntil = 0,
		_low = 0,
		_lowSpeed = 0,
		effort = { crouch = 0, bend = 0 }, -- what the hands' work does to the body, for the own eyes
	}, Figure)
	self.leg = self.upperLeg + self.lowerLeg
	self.arm = self.upperArm + self.lowerArm
	self.gait = Gait.new(self.leg, math.abs(bones.RightHip.X), style)
	if style.Paws then
		-- Its hands walk as well, each with the foot of the other side.
		self.paws = Gait.new(self.leg, math.abs(bones.RightShoulder.X), style.Paws)
		self.paws.feet[1].part, self.paws.feet[2].part = 0.5, 0
	end
	return self
end

-- A number from 0 to 1. The same for every player, because every player's device starts with the same seed.
function Figure:_dice(): number
	self._seed = self._seed * 16807 % 2147483647
	return self._seed / 2147483647
end

function Figure:_between(range: { number }): number
	return range[1] + (range[2] - range[1]) * self:_dice()
end

function Figure:setStyle(style: any)
	self.style = style
	self.gait.style = style
end

-- Call when the body was not drawn for a while, so that it does not catch up on what nobody saw.
function Figure:reset()
	self._isNew = true
	self.glide = Glide.new()
end

---------------------------------------------------------------- poses that several kinds of body share

-- How far down, and how the chest and the head turn, because of what it is doing.
function Figure:_effort(shown: CFrame): (number, Vector3, Vector3, Vector3?)
	local crouch, chest, head, watched = 0, Vector3.zero, Vector3.zero, nil
	for _, layer in self.layers.list do
		local pose, weight = layer.pose, layer.weight
		if pose.Crouch then
			crouch = crouch * (1 - weight) + pose.Crouch * weight
		end
		if pose.Chest then
			chest += pose.Chest * weight
		end
		if pose.Head then
			head += pose.Head * weight
		end
		local sway = pose.Sway
		if sway and (sway.What == "Head" or sway.What == "Chest") then
			local move = sway.By * (weight * math.sin(2 * math.pi * layer.age / sway.Every))
			if sway.What == "Head" then
				head += move
			else
				chest += move
			end
		end
		if pose.Faces and layer.at then
			local gap = shown:PointToObjectSpace(layer.at)
			local yaw = math.atan2(-gap.X, -gap.Z)
			-- Something behind it is not worth breaking its back for.
			chest += Vector3.new(0, math.clamp(yaw, -0.7, 0.7) * 0.75 * weight, 0)
			watched = layer.at
		end
	end
	return crouch, chest, head, watched
end

-- Turns the head smoothly to a place in the world, or to a glance (up, left) if there is none.
function Figure:_turnHead(
	shown: CFrame,
	eyes: Vector3,
	target: Vector3?,
	most: number,
	speed: number,
	dt: number
)
	local goal = self._glance
	if target then
		local gap = shown:PointToObjectSpace(target) - eyes
		local yaw = math.atan2(-gap.X, -gap.Z)
		if math.abs(yaw) < most + 0.35 then
			local pitch = math.atan2(gap.Y, math.sqrt(gap.X * gap.X + gap.Z * gap.Z))
			goal = Vector3.new(math.clamp(pitch, -0.7, 0.6), math.clamp(yaw, -most, most), 0)
		end
	end
	local ticks = self.style.Ticks
	if ticks then
		if self._time >= self._tickAt then
			self._tickAt = self._time + self:_between(ticks.Seconds)
			local gap = goal - self._ticked
			self.ticks += if gap.Magnitude > 2 then 1 else 0
			self._ticked += if gap.Magnitude > ticks.Turn then gap.Unit * ticks.Turn else gap
		end
		goal = self._ticked
	end
	self._look, self._lookSpeed = Spring.step(self._look, self._lookSpeed, goal, speed, dt)
end

--[[
	Where the own hand goes to use something at `at`: towards it as the eyes see it, but in the lower part of the
	view, so that a hand is always seen at work and never covers what it works on. Both are in the space of the body.
]]
function Figure:_inSight(eye: CFrame, at: Vector3, sign: number): Vector3
	local gap = eye:PointToObjectSpace(at)
	local ahead = math.max(-gap.Z, 0.5)
	local way = Vector3.new(
		math.clamp(gap.X / ahead, -0.5, 0.5),
		math.clamp(gap.Y / ahead, HAND_DOWN, HAND_UP),
		-1
	).Unit
	local reach = math.clamp(gap.Magnitude - 0.3, self.arm * HAND_NEAR, self.arm * HAND_FAR)
	return eye * (way * reach + Vector3.new(sign * HAND_ASIDE, 0, 0))
end

-- Bends both arms into what the hands are doing. `upper` and `lower` are how they are turned without that.
function Figure:_arms(
	shown: CFrame,
	chest: CFrame,
	input: Input,
	upper: { [string]: CFrame },
	lower: { [string]: CFrame },
	wrist: { [string]: CFrame }
)
	local pose, bones, keeps = self.pose, self.skeleton.bones, self.style.Keeps
	local chestTurn = turnOf(chest)
	for _, side in SIDES do
		local name, sign = side.name, side.sign
		local shoulder = chest * bones[name .. "Shoulder"]
		local upperTurn, lowerTurn, wristTurn = upper[name], lower[name], wrist[name]
		for _, layer in self.layers.list do
			local spec, weight, out = layer.pose[name], layer.weight, layer.pose[name .. "Out"] or 0
			if keeps and layer.name ~= keeps then
				if name == "Right" then
					continue
				elseif not spec then
					spec, out = layer.pose.Right, layer.pose.RightOut or 0
				end
			end
			if not spec or weight <= 0 then
				continue
			end
			local to
			if spec == "At" then
				if layer.at then
					local at = shown:PointToObjectSpace(layer.at)
					to = if input.eye
						then self:_inSight(input.eye, at, sign)
						else at + Vector3.new(sign * 0.25, 0, 0)
					-- Not for something behind it: the arm would go through the body.
					local gap = to - shoulder
					local away = math.abs(math.atan2(gap.X, -gap.Z))
					weight *= math.clamp((2 - away) / 0.4, 0, 1)
				else
					to = shoulder + chestTurn * Vector3.new(0, -0.35, -0.75) * self.arm
				end
			elseif spec == "Box" then
				local box = input.box
				if not box then
					continue
				end
				to = box.at + Vector3.new(sign * box.half, 0, 0) + (box.grip or GRIP)
			elseif input.eye and layer.pose.Eye and layer.pose.Eye[name] then
				local place = layer.pose.Eye[name]
				to = input.eye * (Vector3.new(place.X * sign, place.Y, -place.Z) * self.arm)
			else
				to = shoulder + chestTurn * Vector3.new(spec.X * sign, spec.Y, -spec.Z) * self.arm
			end
			local sway = layer.pose.Sway
			if sway and (sway.What == name or sway.What == "Both") then
				local by = sway.By * (self.arm * math.sin(2 * math.pi * layer.age / sway.Every))
				to += Vector3.new(by.X * sign, by.Y, -by.Z)
			end
			local along = to - shoulder
			if along.Magnitude < 1e-3 or weight <= 0 then
				continue
			end
			local right = CFrame.fromAxisAngle(along.Unit, -sign * out) * chestTurn.XVector
			local newUpper, newLower =
				Limb.solve(shoulder, to, self.upperArm, self.lowerArm, bones[name .. "Elbow"].X, right, -1)
			upperTurn = upperTurn:Lerp(newUpper, weight)
			lowerTurn = lowerTurn:Lerp(newLower, weight)
			local newWrist = CFrame.identity
			if layer.pose[name .. "Level"] then
				newWrist = levelWrist(newLower)
				if input.tips then
					newWrist *= CFrame.Angles(0, sign * SLANT, 0)
				end
			end
			wristTurn = wristTurn:Lerp(newWrist, weight)
		end
		pose[name .. "Shoulder"] = chestTurn:Inverse() * upperTurn
		pose[name .. "Elbow"] = upperTurn:Inverse() * lowerTurn
		pose[name .. "Wrist"] = wristTurn
	end
end

--[[
	Arms of somebody who walks on their hands: both hands are put down like feet, in front of the body, and stay
	where they are until they are lifted.
]]
function Figure:_onHands(shown: CFrame, chest: CFrame, yaw: number, mode: Gait.Mode, dt: number)
	local pose, bones, style = self.pose, self.skeleton.bones, self.style.Paws
	local ahead = style.Ahead * self.leg
	self.paws:update(shown * Vector3.new(0, self.skeleton.ground, -ahead), yaw, mode, dt)
	local chestTurn = turnOf(chest)
	for i, side in SIDES do
		local name, sign, paw = side.name, side.sign, self.paws.feet[i]
		local up = style.Wrist + paw.lift + math.sin(math.max(-paw.pitch, 0)) * self.skeleton.palm
		local flat = CFrame.Angles(0, paw.yaw - yaw, 0)
		local wrist = shown:PointToObjectSpace(paw.at) + Vector3.new(0, up, 0)
		local right = CFrame.Angles(0, -sign * style.ElbowsOut, 0).XVector
		local shoulder = chest * bones[name .. "Shoulder"]
		local lower = -bones[name .. "Wrist"].Y
		local upperTurn, lowerTurn =
			Limb.solve(shoulder, wrist, self.upperArm, lower, bones[name .. "Elbow"].X, right, -1, 0.02)
		-- The back of the hand up, fingers ahead
		local hand = flat
			* CFrame.Angles(math.clamp(paw.pitch, -1, 0.2), 0, 0)
			* CFrame.fromMatrix(Vector3.zero, Vector3.new(0, sign, 0), Vector3.zAxis, Vector3.new(sign, 0, 0))
		pose[name .. "Shoulder"] = chestTurn:Inverse() * upperTurn
		pose[name .. "Elbow"] = upperTurn:Inverse() * lowerTurn
		pose[name .. "Wrist"] = lowerTurn:Inverse() * hand
	end
end

---------------------------------------------------------------- customers, creatures and the Attendant

-- Says something: one hand moves, by turns.
function Figure:talk()
	local talks = self.style.Talks
	if #talks > 0 then
		self.layers:play(talks[self._talked % #talks + 1])
		self._talked += 1
	end
end

-- What it does with its hands and eyes while nothing else is going on.
function Figure:_idle(input: Input, dt: number)
	local layers, style, now = self.layers, self.style, self._time
	self._still = if self.gait.isWalking or input.mode == "Slide" then 0 else self._still + dt
	local isStill = self._still > 0.7
	local isImpatient = input.patience ~= nil and input.patience < IMPATIENT
	local canRest = isStill and not input.isBusy

	if now >= self._restAt then
		self._restAt = now + self:_between(style.RestSeconds)
		if self._rest then
			layers:release(self._rest)
		end
		self._rest = style.Rests[1 + math.floor(self:_dice() * #style.Rests)]
	end
	layers:set("Tap", canRest and isImpatient)
	local rest = self._rest
	if rest then
		local isLow = self.config.Poses[rest].Low and input.mode ~= "Slide"
		layers:set(rest, (canRest or isLow and not input.isBusy) and not isImpatient)
	end
	if style.Keeps then
		layers:hold(style.Keeps)
	end
	if now >= self._fidgetAt then
		self._fidgetAt = now + self:_between(style.FidgetSeconds) * (if isImpatient then 0.6 else 1)
		if
			canRest
			and #style.Fidgets > 0
			and not layers:find("TalkRight")
			and not layers:find("TalkLeft")
		then
			layers:play(style.Fidgets[1 + math.floor(self:_dice() * #style.Fidgets)])
		end
	end
	if now >= self._shiftAt then
		self._shiftAt = now + self:_between(style.Shift)
		self._side = -self._side
	end
	if now >= self._glanceAt then
		self._glanceAt = now + 1.8 + 3.4 * self:_dice()
		self._isLooking = self:_dice() < style.LookUp
		local reach = if self._still > 0 then 0.55 else 0.2
		self._glance = Vector3.new((self:_dice() - 0.6) * 0.3, (self:_dice() * 2 - 1) * reach, 0)
			* style.Glance
	end
end

--[[
	The whole pose of a body whose root part is at `root`. Returns the same table every time.
	The feet decide everything else: hips go up and down over them, and arms swing against them.
]]
function Figure:walk(root: CFrame, input: Input, dt: number): Pose
	dt = math.clamp(dt, 1e-3, LONGEST_FRAME)
	self._time += dt
	local style, skeleton, gait, pose = self.style, self.skeleton, self.gait, self.pose
	local bones, leg = skeleton.bones, self.leg
	local shown, isElsewhere = self.glide:update(root, dt)
	local look = shown.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local spot = shown * Vector3.new(0, skeleton.ground, 0)
	local isNew = self._isNew
	if isElsewhere or isNew then
		self._isNew = false
		gait:place(spot, yaw)
		if self.paws then
			self.paws:place(shown * Vector3.new(0, skeleton.ground, -style.Paws.Ahead * leg), yaw)
		end
	end
	gait:update(spot, yaw, input.mode or "Stand", dt)
	self:_idle(input, dt)
	self.layers:update(dt, input.isFrozen)
	local crouch, chestMore, headMore, watched = self:_effort(shown)

	local speed = if input.mode == "Slide" then 0 else gait.speed
	self._moving += ((if gait.isWalking then 1 else 0) - self._moving) * (1 - math.exp(-9 * dt))
	local moving = self._moving
	local isRunning = math.clamp((speed - style.RunsAt[1]) / (style.RunsAt[2] - style.RunsAt[1]), 0, 1)
	self._running += (isRunning - self._running) * (1 - math.exp(-7 * dt))
	local running = self._running
	-- Leans into setting off, and back against stopping.
	self._slow, self._slowSpeed = Spring.step(self._slow, self._slowSpeed, speed, 4.5, dt)
	local lean = style.Lean * math.min(self._slow / 10, 1.4) + (speed - self._slow) * 0.014

	-- Where the feet are, seen from the body.
	local feet, ankles, soles = gait.feet, {}, {}
	local seat = input.seat
	local support, weights = 0, 0
	local highest = math.huge -- how high the hips may be before a leg is too short
	local ball = skeleton.foot
	for i, side in SIDES do
		local foot = feet[i]
		local at = shown:PointToObjectSpace(foot.at + Vector3.new(0, foot.lift, 0))
		local flatTurn = CFrame.Angles(0, foot.yaw - yaw, 0)
		local turn = flatTurn * CFrame.Angles(foot.pitch, 0, 0)
		-- It rolls over the heel first and over the ball of the foot last.
		local pivot = Vector3.new(0, -skeleton.sole, if foot.pitch < 0 then -ball else ball * 0.8)
		local ankle = at + flatTurn * (pivot + Vector3.new(0, skeleton.sole, 0)) - turn * pivot
		ankles[i], soles[i] = ankle, turn
		local weight = if foot.swing then 1 - math.sin(math.pi * foot.swing) else 1
		support += at.X * weight
		weights += weight
		if not foot.swing or foot.swing > 0.85 then
			local hip = bones[side.name .. "Hip"]
			local across = Vector3.new(ankle.X - hip.X, 0, ankle.Z - hip.Z).Magnitude
			local reach = leg * style.Reach
			local up = math.sqrt(math.max(reach * reach - across * across, 0.2 * reach * reach))
			highest = math.min(highest, ankle.Y + up - hip.Y)
		end
	end
	support = if weights > 0 then support / weights else 0
	-- Getting up and sitting down takes a moment. From 0, standing, to 1.
	local sits = if seat then 1 else 0
	self._sat = if isNew
		then sits
		else self._sat + math.clamp(sits - self._sat, -dt / SIT_SECONDS, dt / SIT_SECONDS)
	local sat = self._sat * self._sat * (3 - 2 * self._sat)
	if sat > 0 then
		-- Feet on the rail, wherever they would stand.
		local config = self.config.Seat
		for i, side in SIDES do
			local across = side.sign * math.abs(bones.RightHip.X) * config.Wide
			local rail = Vector3.new(across, skeleton.ground + config.Rail + skeleton.sole, -config.Ahead)
			ankles[i] = ankles[i]:Lerp(rail, sat)
			soles[i] = soles[i]:Lerp(CFrame.Angles(0, -side.sign * style.Splay, 0), sat)
		end
	end

	-- Hips
	if style.Holds and self._time >= self._holdAt then
		self._holdTill = self._holdAt + self:_between(style.Holds)
		self._holdAt = self._holdTill + style.Breath * (1.5 + 2 * self:_dice())
	end
	if not input.isFrozen and self._time >= self._holdTill then
		self._breath += dt / style.Breath * (1 + style.Slip * math.sin(0.9 * self._time))
	end
	local breath = math.sin(2 * math.pi * self._breath)
	local straight = bones.Root.Y
	local drop = math.max((style.Bend + crouch + 0.03 * running) * leg, straight - highest)
	if seat then
		drop = straight - (skeleton.ground + seat + self.config.Seat.Cushion)
	end
	self._drop, self._dropSpeed =
		Spring.step(if isNew then drop else self._drop, self._dropSpeed, drop, 17, dt)
	local rest = self._side * style.ShiftSize * gait.half * (1 - moving)
	if input.mode == "Slide" then
		rest = 0
	end
	local aside = rest + support * style.Sway * moving
	self._aside, self._asideSpeed =
		Spring.step(self._aside, self._asideSpeed, aside, if moving > 0.5 then 13 else 3, dt)
	local apart = (ankles[1].Z - ankles[2].Z) / leg -- below 0: the left foot is in front
	local hipYaw = math.clamp(apart, -1.2, 1.2) * style.HipTurn
	local hipRoll = style.HipRoll
		* (math.sin(math.pi * (feet[1].swing or 0)) - math.sin(math.pi * (feet[2].swing or 0)))
	-- Resting on one leg, the other hip sinks.
	hipRoll += self._aside / math.max(gait.half, 0.1) * 0.09 * (1 - moving)
	local bow = style.Hunch + lean
	local stands = math.sin(bow) * leg * 0.12
	local back = stands + (self.config.Seat.Back - stands) * sat
	local hips = CFrame.new(self._aside, straight - self._drop, back)
		* ANGLES(-bow * 0.3 - crouch * 0.25, hipYaw, hipRoll)

	-- Legs
	for i, side in SIDES do
		local name = side.name
		local hipTurn = turnOf(hips)
		local out = (feet[i].yaw - yaw) * 0.8
		out += (-side.sign * style.Splay - out) * sat
		local toes = CFrame.Angles(0, out + hipYaw * 0.2, 0)
		local thigh, shin = Limb.solve(
			hips * bones[name .. "Hip"],
			ankles[i],
			self.upperLeg,
			self.lowerLeg,
			bones[name .. "Knee"].X,
			toes.XVector,
			1,
			style.LegEase
		)
		pose[name .. "Hip"] = hipTurn:Inverse() * thigh
		pose[name .. "Knee"] = thigh:Inverse() * shin
		pose[name .. "Ankle"] = shin:Inverse() * soles[i]
	end

	-- Chest and head
	local target = watched
	if not target and input.look and (input.mustLook or self._isLooking) and input.mode ~= "Slide" then
		target = input.look
	end
	local neck = Vector3.new(0, straight + bones.Waist.Y + bones.Neck.Y, 0)
	if input.mode == "Slide" then
		self._glance = Vector3.zero
	end
	self:_turnHead(shown, neck, target, style.MostLook, style.LookSpeed, dt)
	local turned = self._look.Y * style.Torso
	if style.Follow then
		self._turned, self._turnedSpeed =
			Spring.step(self._turned, self._turnedSpeed, turned, style.Follow, dt)
		turned = self._turned
	end
	local chestTurn = ANGLES(
		-bow + breath * style.BreathSize * (1 - 0.6 * moving) + chestMore.X,
		-hipYaw * style.Counter + turned + chestMore.Y,
		-hipRoll * 0.7 + chestMore.Z
	)
	local chest = CFrame.new(hips * bones.Waist) * chestTurn
	local headTurn = ANGLES(
		style.Head.X + self._look.X + headMore.X - lean * 0.3,
		style.Head.Y + self._look.Y + headMore.Y,
		style.Head.Z + headMore.Z
	)
	pose.Waist = turnOf(hips):Inverse() * chestTurn
	pose.Neck = chestTurn:Inverse() * headTurn

	-- Arms hang from the shoulders and swing against the legs.
	self._swing, self._swingSpeed = Spring.step(self._swing, self._swingSpeed, apart / 1.05, 15, dt)
	local swing = math.clamp(self._swing, -1.15, 1.15) * style.ArmSwing * (1 + 0.7 * running) * moving
	local arms = CFrame.Angles(0, chestMore.Y + turned - hipYaw * style.Counter, 0)
	local upper, lower, wrist = {}, {}, {}
	for _, side in SIDES do
		local name, sign = side.name, side.sign
		local forward = -sign * swing
		local bend = style.Elbow * (0.6 + 0.4 * moving) + 1.15 * running + math.max(forward, 0) * 0.55
		upper[name] = arms
			* CFrame.Angles(
				forward + 0.03 + bow * 0.12 - 0.12 * running,
				0,
				sign * (style.ArmOut + breath * 0.012)
			)
		lower[name] = upper[name] * CFrame.Angles(bend, 0, 0)
		wrist[name] = CFrame.Angles(0.06, 0, 0)
	end
	if self.paws then
		self:_onHands(shown, chest, yaw, input.mode or "Stand", dt)
	else
		self:_arms(shown, chest, input, upper, lower, wrist)
	end

	pose.Root = CFrame.new(-bones.Root) * (root:Inverse() * shown) * hips
	return pose
end

---------------------------------------------------------------- players

--[[
	`base` is the pose of the avatar's own animation. Returns it with everything we add: leaning, looking,
	landing, and what the hands do. The legs keep walking as they were.
]]
function Figure:wear(base: Pose, root: CFrame, input: Input, dt: number): Pose
	dt = math.clamp(dt, 1e-3, LONGEST_FRAME)
	self._time += dt
	local config, skeleton, pose = self.config.Player, self.skeleton, self.pose
	local bones, leg = skeleton.bones, self.leg
	local before = self.glide.actual
	local shown, isElsewhere = self.glide:update(root, dt)
	if isElsewhere or self._isNew then
		self._isNew = false
		before = nil
	end
	local isOwn = input.eye ~= nil
	if isOwn then
		shown = root -- the eyes do not wait either
	end

	-- How it moves
	local forward = root.LookVector
	local yaw = math.atan2(-forward.X, -forward.Z)
	local velocity = if before then (root.Position - before.Position) / dt else Vector3.zero
	if velocity.Magnitude > 60 then
		velocity = self._velocity -- put somewhere else, not moving
	end
	local change = (velocity - self._velocity) * (1 - math.exp(-12 * dt))
	self._velocity += change
	local flat = Vector3.new(self._velocity.X, 0, self._velocity.Z)
	local turning = if before then ((yaw - self._yaw + math.pi) % (2 * math.pi) - math.pi) / dt else 0
	self._yaw = yaw
	self._slow, self._slowSpeed = Spring.step(self._slow, self._slowSpeed, flat:Dot(forward), 5, dt)
	local isUp = input.isOnFloor ~= false or input.isCalm
	local lean = Vector3.zero
	if not input.isDown and not input.isCalm then
		local push = math.clamp((flat:Dot(forward) - self._slow) / 9, -1, 1)
		local bank = math.clamp(turning * flat.Magnitude / 60, -1, 1)
		lean = Vector3.new(-push * config.LeanForward, 0, bank * config.LeanTurn)
		if input.isHunted then
			lean -= Vector3.new(config.HuntedLean * math.clamp(flat.Magnitude / 10, 0, 1), 0, 0)
		end
	end
	self._lean, self._leanSpeed = Spring.step(self._lean, self._leanSpeed, lean, config.LeanSpeed, dt)

	-- Landing: the faster it fell, the deeper the knees bend.
	if not isUp then
		self._falling = math.max(self._falling, -velocity.Y)
	elseif self._falling > 0 then
		self._dropSpeed += math.min(self._falling / 45, 1) * config.LandingDip * leg * 28
		self._falling = 0
	end
	self._drop, self._dropSpeed = Spring.step(self._drop, self._dropSpeed, 0, 10, dt)

	-- Out of breath for a while after getting away
	if input.isHunted then
		self._windedUntil = self._time + config.WindedSeconds
	end
	local isWinded = not input.isHunted
		and not input.isDown
		and self._time < self._windedUntil
		and flat.Magnitude < 2
	self.layers:set("Winded", isWinded)
	self.layers:update(dt)
	local crouch, chestMore, headMore, watched = self:_effort(shown)
	self.effort.crouch, self.effort.bend = crouch * leg, -chestMore.X
	self._low, self._lowSpeed = Spring.step(self._low, self._lowSpeed, input.crouch or 0, 9, dt)
	crouch += config.Crouch * self._low
	chestMore += Vector3.new(-config.CrouchBend * self._low, 0, 0)
	headMore += Vector3.new(config.CrouchBend * self._low * 0.6, 0, 0)
	if isOwn then
		chestMore *= OWN_CHEST
		self._lean = Vector3.zero
	end

	-- Hips: they lean about the floor, so the feet stay where they are.
	local floor = Vector3.new(0, skeleton.ground, 0)
	local leaning = CFrame.new(floor) * ANGLES(self._lean.X, 0, self._lean.Z) * CFrame.new(-floor)
	local standing = leaning * CFrame.new(bones.Root) * base.Root
	local down = math.clamp(self._drop + crouch * leg, 0, 0.7 * leg)
	if input.eye then -- our own body goes as low as our eyes do, or it would come into view
		down = math.clamp(math.max((input.stand or 1.5) - input.eye.Y, down), 0, 0.86 * leg)
	end
	local upright = if isOwn
		then CFrame.new(bones.Root) * CFrame.new():Lerp(base.Root, OWN_HIPS)
		else standing
	local back = if input.eye then math.max((input.chest or 0.5) - OWN_FRONT + input.eye.Z, 0) else 0
	local hips = upright + Vector3.new(0, -down, back)
	for name, turn in base do
		pose[name] = turn
	end
	-- Bent legs are worked out so that the feet stay down. While our own hardly bend, they are the avatar's.
	local bent = if isOwn
		then math.clamp((hips.Position - standing.Position).Magnitude / OWN_BENT, 0, 1)
		else 1
	if down > 0.004 or isOwn then
		for _, side in SIDES do
			local name = side.name
			local knee, ankle = bones[name .. "Knee"], bones[name .. "Ankle"]
			local thigh = turnOf(standing) * base[name .. "Hip"]
			local shin = thigh * base[name .. "Knee"]
			local at = standing * bones[name .. "Hip"] + thigh * knee + shin * ankle
			local newThigh, newShin = Limb.solve(
				hips * bones[name .. "Hip"],
				at,
				self.upperLeg,
				self.lowerLeg,
				knee.X,
				thigh.XVector,
				1
			)
			if bent < 1 then
				newThigh, newShin = thigh:Lerp(newThigh, bent), shin:Lerp(newShin, bent)
			end
			pose[name .. "Hip"] = turnOf(hips):Inverse() * newThigh
			pose[name .. "Knee"] = newThigh:Inverse() * newShin
			pose[name .. "Ankle"] = newShin:Inverse() * shin * base[name .. "Ankle"]
		end
	end

	-- Chest and head
	local neck = Vector3.new(0, bones.Root.Y + bones.Waist.Y + bones.Neck.Y, 0)
	self._glance = Vector3.zero
	self:_turnHead(shown, neck, watched or input.look, config.MostLook, config.LookSpeed, dt)
	local more = ANGLES(chestMore.X, chestMore.Y + self._look.Y * 0.15, chestMore.Z)
	pose.Waist = more * (if isOwn then CFrame.new():Lerp(base.Waist, OWN_CHEST) else base.Waist)
	local chestTurn = turnOf(hips) * pose.Waist
	local chest = CFrame.new(hips * bones.Waist) * chestTurn
	pose.Neck = ANGLES(
		self._look.X * 0.8 + headMore.X - chestMore.X * 0.6,
		self._look.Y * 0.85 - chestMore.Y + headMore.Y,
		headMore.Z
	) * base.Neck

	-- Arms
	if #self.layers.list > 0 then
		local upper, lower, wrist = {}, {}, {}
		for _, side in SIDES do
			local name = side.name
			upper[name] = chestTurn * base[name .. "Shoulder"]
			lower[name] = upper[name] * base[name .. "Elbow"]
			wrist[name] = base[name .. "Wrist"]
		end
		self:_arms(shown, chest, input, upper, lower, wrist)
	end

	pose.Root = CFrame.new(-bones.Root) * (root:Inverse() * shown) * hips

	-- Lying on the floor
	self._lying += ((if input.isDown then 1 else 0) - self._lying) * (1 - math.exp(-7 * dt))
	if self._lying > 0.002 then
		for name, turn in self.config.Lying do
			pose[name] = pose[name]:Lerp(turn, self._lying)
		end
		-- Down onto the floor. They lie on their front, so that is forward.
		pose.Root = CFrame.new(0, 0, -config.LyingDip * leg * self._lying) * pose.Root
	end
	return pose
end

return Figure
