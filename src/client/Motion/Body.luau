--[[
	The joints of one R15 body: reads how they are built, and turns them.

	The engine writes the played animation to Joint.Transform in every frame, and we change it afterwards, in
	PreSimulation. That is only for looks and only on this device. Joints are Motor6D or AnimationConstraint:
	Roblox is replacing the first with the second for players, and both work the same here.
	An R6 body, or one that has not loaded, has no Body and simply keeps its normal animation.
]]
local Figure = require(game:GetService("ReplicatedStorage").Shared.Logic.Figure)

local Body = {}
Body.__index = Body

-- Each joint and the one before it, in an order that never looks ahead.
local CHAIN = {
	{ "Root" },
	{ "Waist", "Root" },
	{ "Neck", "Waist" },
	{ "LeftShoulder", "Waist" },
	{ "LeftElbow", "LeftShoulder" },
	{ "LeftWrist", "LeftElbow" },
	{ "RightShoulder", "Waist" },
	{ "RightElbow", "RightShoulder" },
	{ "RightWrist", "RightElbow" },
	{ "LeftHip", "Root" },
	{ "LeftKnee", "LeftHip" },
	{ "LeftAnkle", "LeftKnee" },
	{ "RightHip", "Root" },
	{ "RightKnee", "RightHip" },
	{ "RightAnkle", "RightKnee" },
}
local NAMES = {}
for _, link in CHAIN do
	NAMES[link[1]] = true
end
local SAME = 1e-4 -- a joint this close to what we wrote was not touched by an animation since

local function isJoint(item: Instance): boolean
	return NAMES[item.Name] ~= nil and (item:IsA("Motor6D") or item:IsA("AnimationConstraint"))
end

-- Returns nil if this is not a complete R15 body.
function Body.find(model: Model): any
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil
	end
	local joints = {}
	for _, item in model:GetDescendants() do
		if isJoint(item) and (item :: any).Part0 and (item :: any).Part1 then
			joints[item.Name] = item
		end
	end
	local bones, turns, rests = {}, {}, {}
	for _, link in CHAIN do
		local name, before = link[1], link[2]
		local joint = joints[name]
		if not joint then
			return nil
		end
		-- From the joint before this one to this one, along the axes of the body.
		local step = if before then joints[before].C1:Inverse() * joint.C0 else joint.C0
		local turn = if before then turns[before] else CFrame.identity
		bones[name] = turn * step.Position
		turns[name] = turn * step.Rotation
		rests[name] = joint.C0
	end
	local straightened = {}
	for name, turn in turns do
		-- Only some avatars have joints that are turned themselves. The others need no extra work.
		if (turn.XVector - Vector3.xAxis).Magnitude + (turn.YVector - Vector3.yAxis).Magnitude > 1e-3 then
			straightened[name] = turn
		end
	end
	local foot, hand = joints.LeftAnkle.Part1, joints.LeftWrist.Part1
	-- How high the ankle is over the middle of the foot. It is also behind it, and that must not count.
	local ankle = joints.LeftAnkle.C1
	local overFoot = (turns.LeftAnkle * ankle.Rotation:Inverse() * ankle.Position).Y
	local skeleton: Figure.Skeleton = {
		bones = bones,
		ground = -(root.Size.Y / 2 + humanoid.HipHeight),
		sole = overFoot + foot.Size.Y / 2,
		foot = foot.Size.Z * 0.35,
		palm = joints.LeftWrist.C1.Position.Magnitude + hand.Size.Y * 0.3,
	}
	return setmetatable({
		model = model,
		root = root,
		humanoid = humanoid,
		head = joints.Neck.Part1,
		skeleton = skeleton,
		_joints = joints,
		_turns = straightened,
		_rests = rests,
		_hip = humanoid.HipHeight,
		_base = {},
		_wrote = {},
	}, Body)
end

-- Whether it has changed since: another size, or other parts. Then it must be found again.
function Body:isOld(): boolean
	if math.abs(self.humanoid.HipHeight - self._hip) > 0.02 then
		return true
	end
	for _, name in { "Root", "Neck", "LeftKnee", "RightShoulder" } do
		local joint = self._joints[name]
		if not joint.Parent or not joint.C0:FuzzyEq(self._rests[name], 1e-3) then
			return true
		end
	end
	return false
end

--[[
	The pose of the played animation. The engine does not write it in every frame for bodies that are far away
	or play nothing. Then a joint still holds what we wrote, and adding to that again and again would twist it.
]]
function Body:read(): Figure.Pose
	local base = self._base
	for name, joint in self._joints do
		local now = joint.Transform
		local wrote = self._wrote[name]
		if not base[name] or not wrote or not now:FuzzyEq(wrote, SAME) then
			local turn = self._turns[name]
			base[name] = if turn then turn * now * turn:Inverse() else now
		end
	end
	return base
end

-- `weight` below 1 mixes the pose with the played animation.
function Body:write(pose: Figure.Pose, weight: number)
	local base = if weight < 1 then self:read() else nil
	for name, joint in self._joints do
		local value = pose[name]
		if base then
			value = base[name]:Lerp(value, weight)
		end
		local turn = self._turns[name]
		if turn then
			value = turn:Inverse() * value * turn
		end
		joint.Transform = value
		self._wrote[name] = value
	end
end

return Body
