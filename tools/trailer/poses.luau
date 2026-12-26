--[[
	How somebody moves, worked out by the game's own motion code (Logic/Figure), one pose for each frame of the trailer.
	Run: lune run tools/trailer/poses IN.json OUT.json

	IN is a list of takes:
	  id, who     a name in CastManifest
	  style       a name in MotionConfig.Styles, if it is not `who`
	  tips        true for a cup that is not level
	  before      seconds of the first step that happen before the first frame
	  steps       { seconds, speed, turn (degrees a second), doing (a pose), hands (where), look (where), mode }
	  bends       { joint, from, to (seconds), angles (degrees), back (seconds; it returns) }: on top of what the game does
	OUT holds { id = { frames = { { Limb = the twelve numbers of its CFrame } } } }. The floor under them is always 0, 0, 0
	and they look along -Z: the shot moves them, as fast as they walk.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("../../tests/load")

local CF, v = roblox.CFrame, roblox.Vector3.new
local CastManifest = load("src/shared/Config/CastManifest")
local MotionConfig = load("src/shared/Config/MotionConfig")
local Figure = load("src/shared/Logic/Figure")
local FPS, STEPS = 24, 4 -- the motion is worked out four times for each frame

local BEFORE = { Waist = "Root", Neck = "Waist" }
local LIMB = { Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head" }
for _, side in { "Left", "Right" } do
	for joint, row in
		{
			Shoulder = { "Waist", "UpperArm" },
			Elbow = { side .. "Shoulder", "LowerArm" },
			Wrist = { side .. "Elbow", "Hand" },
			Hip = { "Root", "UpperLeg" },
			Knee = { side .. "Hip", "LowerLeg" },
			Ankle = { side .. "Knee", "Foot" },
		}
	do
		BEFORE[side .. joint], LIMB[side .. joint] = row[1], side .. row[2]
	end
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function perform(take)
	local cast = CastManifest[take.who]
	local joints, limbs = cast.Joints, cast.Limbs
	local up = joints.Root.Y + 1 -- the middle of the root part over the floor
	local bones = { Root = joints.Root - v(0, up, 0) }
	for joint, before in BEFORE do
		bones[joint] = joints[joint] - joints[before]
	end
	local hand, foot = limbs.LeftHand, limbs.LeftFoot
	local style = MotionConfig.Styles[take.style or take.who] or MotionConfig.Styles.Base
	local figure = Figure.new({
		bones = bones,
		ground = -up,
		sole = joints.LeftAnkle.Y - foot.Middle.Y + foot.Size.Y / 2,
		foot = foot.Size.Z * 0.35,
		palm = joints.LeftWrist.Y - hand.Middle.Y + hand.Size.Y * 0.3,
	}, style, MotionConfig, take.seed or 7919)

	local root, now = CF.new(0, up, 0), -(take.before or 0)
	local frames, dt = {}, 1 / FPS / STEPS
	local count = 0
	for _, step in take.steps do
		for _ = 1, math.floor(step.seconds * FPS * STEPS + 0.5) do
			root = root
				* CF.Angles(0, math.rad(step.turn or 0) * dt, 0)
				* CF.new(0, 0, -(step.speed or 0) * dt)
			if step.doing then
				local at = step.hands or { 0.3, 3.4, -2 }
				figure.layers:hold(step.doing, root * v(at[1], at[2] - up, at[3]))
			end
			local look = step.look and root * v(step.look[1], step.look[2] - up, step.look[3])
			local pose = figure:walk(root, {
				mode = step.mode or (if (step.speed or 0) > 0 then "Step" else "Stand"),
				look = look,
				isBusy = step.doing ~= nil,
				tips = take.tips,
			}, dt)
			now += dt
			count += 1
			if now <= 0 or count % STEPS ~= 0 then
				continue
			end
			local world = {}
			local function place(joint: string)
				if not world[joint] then
					local before = BEFORE[joint]
					local more = CF.new()
					for _, bend in take.bends or {} do
						if bend.joint == joint then
							local share = smooth((now - bend.from) / math.max(bend.to - bend.from, 1e-3))
							if bend.back then
								share *= 1 - smooth((now - bend.to) / bend.back)
							end
							local a = bend.angles
							more *= CF.Angles(
								math.rad(a[1]) * share,
								math.rad(a[2]) * share,
								math.rad(a[3]) * share
							)
						end
					end
					world[joint] = (if before then place(before) else root)
						* CF.new(bones[joint])
						* pose[joint]
						* more
				end
				return world[joint]
			end
			-- Seen from the floor under them: the shot says where they walk
			local start = root * CF.new(0, -up, 0)
			local frame = {}
			for joint, limb in LIMB do
				local at = place(joint) * CF.new(limbs[limb].Middle - joints[joint])
				frame[limb] = { (start:Inverse() * at):GetComponents() }
			end
			table.insert(frames, frame)
		end
	end
	return { frames = frames }
end

local out = {}
for _, take in serde.decode("json", fs.readFile(process.args[1])) do
	out[take.id] = perform(take)
	print(take.id, #out[take.id].frames, "frames")
end
fs.writeFile(process.args[2], serde.encode("json", out))
