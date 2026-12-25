--[[
	Builds the body of one of the eight people from CastManifest: fifteen plain limbs on the joints of their
	detailed model, so that clients can hang the real meshes on them (client/Motion/Skin). Without those meshes
	the limbs are what players see, in the colours of ResidentConfig.

	The body stands on its root, which is anchored: nothing can push it, and it costs no physics. The joints have
	the names of a Roblox body, so it moves like everybody else (client/Motion).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CastManifest = require(Shared.Config.CastManifest)
local ResidentConfig = require(Shared.Config.ResidentConfig)

local ROOT = Vector3.new(1.4, 2, 1)
local SHOE = Color3.fromRGB(44, 40, 38)
-- Each joint, the limb before it and the limb it moves.
local JOINTS = {
	{ "Root", "HumanoidRootPart", "LowerTorso" },
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "Neck", "UpperTorso", "Head" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm" },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm" },
	{ "RightElbow", "RightUpperArm", "RightLowerArm" },
	{ "RightWrist", "RightLowerArm", "RightHand" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
	{ "RightHip", "LowerTorso", "RightUpperLeg" },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg" },
	{ "RightAnkle", "RightLowerLeg", "RightFoot" },
}

local Cast = {}

local function colorOf(limb: string, paint: any): Color3
	if limb:find("Foot") then
		return SHOE
	elseif limb:find("Leg") or limb == "LowerTorso" then
		return paint.Pants
	elseif limb == "UpperTorso" or limb:find("UpperArm") then
		return paint.Shirt
	end
	return paint.Skin
end

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	-- Nobody can get stuck on them, and nothing they stand in front of is out of reach.
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Massless = true
	return part
end

--[[
	`feet` is where they stand and which way they look. How high the root is over the floor does not matter to
	anybody else: Humanoid.HipHeight says it, as for every Roblox body.
]]
function Cast.build(name: string, feet: CFrame): Model
	local manifest = CastManifest[name]
	local paint = ResidentConfig.People[name].Paint
	local hips = manifest.Joints.Root.Y

	local model = Instance.new("Model")
	model.Name = name
	local root = newPart("HumanoidRootPart", ROOT)
	root.Transparency = 1
	root.CastShadow = false
	root.Anchored = true
	root.CFrame = feet * CFrame.new(0, hips + ROOT.Y / 2, 0)
	root.Parent = model

	local middles = { HumanoidRootPart = Vector3.new(0, hips + ROOT.Y / 2, 0) }
	local parts = { HumanoidRootPart = root }
	for limb, box in manifest.Limbs do
		local part = newPart(limb, box.Size)
		part.Color = colorOf(limb, paint)
		part.Material = Enum.Material.SmoothPlastic
		part.CFrame = feet * CFrame.new(box.Middle)
		part.Parent = model
		middles[limb], parts[limb] = box.Middle, part
	end
	for _, link in JOINTS do
		local joint, before, limb = link[1], link[2], link[3]
		local at = manifest.Joints[joint]
		local motor = Instance.new("Motor6D")
		motor.Name = joint
		motor.C0 = CFrame.new(at - middles[before])
		motor.C1 = CFrame.new(at - middles[limb])
		motor.Part0, motor.Part1 = parts[before], parts[limb]
		motor.Parent = parts[limb]
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = hips
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false -- it never walks by itself, so it needs no thinking
	humanoid.Parent = model

	model.PrimaryPart = root
	return model
end

-- Where the root is when the feet are at `feet`.
function Cast.rootAt(model: Model, feet: CFrame): CFrame
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	return feet * CFrame.new(0, humanoid.HipHeight + ROOT.Y / 2, 0)
end

return Cast
