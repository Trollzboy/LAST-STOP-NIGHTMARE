--[[
	Tests how bodies move: feet that carry weight stay where they are, limbs bend the right way, nothing jumps,
	what customers hold and wear is right, and none of it changes the game or gives a customer away.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/motion
	To see the movement, use tools/motion.
]]
local roblox = require("@lune/roblox")
local Check = require("./check")
local Play = require("./play")
local load = require("./load")
local MotionConfig = load("src/shared/Config/MotionConfig")
local Products = load("src/shared/Config/Products")
local OutfitConfig = load("src/shared/Config/OutfitConfig")
local GoodsConfig = load("src/shared/Config/GoodsConfig")
local TeamConfig = load("src/shared/Config/TeamConfig")
local Figure = load("src/shared/Logic/Figure")
local Gait = load("src/shared/Logic/Gait")
local Glide = load("src/shared/Logic/Glide")
local Layers = load("src/shared/Logic/Layers")
local Limb = load("src/shared/Logic/Limb")
local Spring = load("src/shared/Logic/Spring")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, state, tagged, command = Play.boot, Play.state, Play.tagged, Play.command
local press, item, gui, waitUntil, assertClean =
	Play.press, Play.item, Play.gui, Play.waitUntil, Play.assertClean
local v, cf = roblox.Vector3.new, roblox.CFrame.new
local ZERO = roblox.Vector3.zero

local STYLES = { "Trucker", "Local", "Traveler", "Earl", "Stranger", "Attendant", "Freed" }
local SPEEDS = { Trucker = 10, Local = 9, Traveler = 11, Earl = 7, Stranger = 8, Attendant = 12.5, Freed = 8 }

-- A normal body, standing 3 studs above the floor.
local SKELETON = {
	bones = {
		Root = v(0, -1, 0),
		Waist = v(0, 0.2, 0),
		Neck = v(0, 1.6, 0),
		LeftShoulder = v(-1, 1.36, 0),
		RightShoulder = v(1, 1.36, 0),
		LeftElbow = v(-0.5, -0.73, 0),
		RightElbow = v(0.5, -0.73, 0),
		LeftWrist = v(0, -0.63, 0),
		RightWrist = v(0, -0.63, 0),
		LeftHip = v(-0.5, -0.2, 0),
		RightHip = v(0.5, -0.2, 0),
		LeftKnee = v(0, -0.82, 0),
		RightKnee = v(0, -0.82, 0),
		LeftAnkle = v(0, -0.75, 0),
		RightAnkle = v(0, -0.75, 0),
	},
	ground = -3,
	sole = 0.23,
	foot = 0.35,
	palm = 0.25,
}
local CHAIN = {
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

-- Where every joint of a body ends up in the world, the way the engine works it out.
local function placed(root, pose)
	local at = { Root = root * cf(SKELETON.bones.Root) * pose.Root }
	for _, link in CHAIN do
		at[link[1]] = at[link[2]] * cf(SKELETON.bones[link[1]]) * pose[link[1]]
	end
	return at
end
-- The sole of a foot, right under the ankle.
local function soleOf(at, side: string)
	return at[side .. "Ankle"] * v(0, -SKELETON.sole, 0)
end
local function angle(a, b): number
	local _, turn = (a:Inverse() * b):ToAxisAngle()
	return math.abs(turn)
end
local function newFigure(style: string, seed: number?)
	return Figure.new(SKELETON, MotionConfig.Styles[style], MotionConfig, seed or 5)
end

--[[
	Walks a figure: `path(t)` gives the root and the mode. Calls each(t, at, figure, pose) after every frame.
]]
local function drive(figure, fps: number, seconds: number, path, each, input: any?)
	for i = 0, math.floor(seconds * fps) do
		local t = i / fps
		local root, mode = path(t)
		local all = if input then table.clone(input) else {}
		all.mode = mode
		local pose = figure:walk(root, all, 1 / fps)
		each(t, placed(root, pose), pose, root)
	end
end
-- Stands, walks straight on, and stands again.
local function there(speed: number, from: number, to: number)
	return function(t: number)
		local z = -speed * (math.clamp(t, from, to) - from)
		return cf(0, 3, z), if t >= from and t < to + 0.45 then "Step" else "Stand"
	end
end

---------------------------------------------------------------- the parts

case("spring: gets there without passing it, the same at every frame rate", function()
	local results = {}
	for _, fps in { 15, 30, 60, 144 } do
		local value, speed, most = 0, 0, 0
		for _ = 1, fps // 2 do
			value, speed = Spring.step(value, speed, 1, 9, 1 / fps)
			most = math.max(most, value)
		end
		assert(most <= 1 + 1e-6, "it swung past")
		if fps ~= 15 then
			table.insert(results, value)
		end
	end
	for _, value in results do
		near(value, results[1], 0.03, "after half a second")
	end
end)

case(
	"limb: the hand arrives, the bones keep their length, and elbows and knees bend the right way",
	function()
		local random = 0
		local function dice(from: number, to: number): number
			random = (random * 16807 + 11) % 2147483647
			return from + (to - from) * random / 2147483647
		end
		for i = 1, 400 do
			local bend = if i % 2 == 0 then 1 else -1
			local aside = if bend == 1 then 0 else 0.5
			local from = v(1, 1, 0)
			-- In front of the body, within reach
			local to = from + v(dice(-0.6, 0.9), dice(-1.1, 0.4), -dice(0.25, 0.9))
			local upper, lower = Limb.solve(from, to, 0.73, 0.88, aside, v(1, 0, 0), bend)
			local elbow = from + upper * v(aside, -0.73, 0)
			local hand = elbow + lower * v(0, -0.88, 0)
			if (to - from).Magnitude < 1.3 and (to - from).Magnitude > 0.65 then
				assert((hand - to).Magnitude < 0.06, `missed by {(hand - to).Magnitude}`)
			end
			-- How the lower bone is turned against the upper one: only around the hinge, one way.
			local hinge = (upper:Inverse() * lower).XVector
			assert((hinge - v(1, 0, 0)).Magnitude < 0.02, `the hinge bent sideways: {hinge}`)
			local lowerAlong = upper:Inverse() * (lower * v(0, -1, 0))
			assert(lowerAlong.Z * bend > -1e-3, `bent the wrong way: {lowerAlong}`)
		end
		-- Too far away, or on top of itself: straight or folded, but always a number.
		for _, to in { v(0, 0, -50), ZERO, v(0, -1e-6, 0), v(9, 0, 0), v(-9, 0, 0) } do
			local upper, lower = Limb.solve(ZERO, to, 0.8, 0.8, 0.5, v(1, 0, 0), -1)
			for _, turn in { upper, lower } do
				for _, number in { turn:GetComponents() } do
					assert(number == number and math.abs(number) < 1.01, `no pose for {to}`)
				end
			end
		end
	end
)

case(
	"glide: a body the server turns at once turns smoothly, and one it moves far is there at once",
	function()
		local glide = Glide.new()
		glide:update(cf(), 1 / 60)
		local turned = roblox.CFrame.Angles(0, math.rad(170), 0)
		local before = roblox.CFrame.identity
		local seconds = 0
		for i = 1, 90 do
			local shown = glide:update(turned, 1 / 60)
			assert(
				angle(before, shown) < math.rad(12),
				`turned {math.deg(angle(before, shown))} degrees in one frame`
			)
			if angle(shown, turned) > 0.02 then
				seconds = i / 60
			end
			before = shown
		end
		assert(seconds > 0.3 and seconds < 0.85, `took {seconds} s`)
		local far = cf(0, 0, 40)
		local shown, isElsewhere = glide:update(far, 1 / 60)
		assert(isElsewhere and shown.Position == far.Position, "still on its way")
	end
)

case("layers: poses come and go without a jump, even when played again halfway", function()
	local layers = Layers.new(MotionConfig.Poses)
	local last, most = 0, 0
	for i = 1, 200 do
		if i == 5 or i == 30 or i == 60 then
			layers:play("Reach", v(0, 3, -2))
		end
		layers:update(1 / 60)
		local layer = layers:find("Reach")
		local weight = if layer then layer.weight else 0
		assert(math.abs(weight - last) < 0.12, `jumped from {last} to {weight}`)
		last, most = weight, math.max(most, weight)
	end
	near(most, 1, 1e-6, "all the way in")
	equal(#layers.list, 0, "poses left")
end)

---------------------------------------------------------------- feet

case("a foot that carries weight stays exactly where it is, at every speed and frame rate", function()
	for _, name in STYLES do
		for _, fps in { 20, 30, 60, 144 } do
			local gait = Gait.new(1.57, 0.5, MotionConfig.Styles[name])
			local spot, dt = ZERO, 1 / fps
			gait:place(spot, 0)
			local steps, inAir, frames = 0, 0, 0
			for i = 1, 4 * fps do
				local held, before = {}, {}
				for side, foot in gait.feet do
					held[side] = if foot.swing then false else foot.at
					before[side] = foot.at
				end
				spot += v(0, 0, -SPEEDS[name] * dt)
				gait:update(spot, 0, "Step", dt)
				local down = 0
				for side, foot in gait.feet do
					if not foot.swing then
						down += 1
						if held[side] then
							local slip = (foot.at - held[side]).Magnitude
							assert(slip < 1e-4, `{name} at {fps} fps: a standing foot slid {slip} studs`)
						else
							steps += 1
							local hop = (foot.at - before[side]).Magnitude
							assert(
								fps < 60 or hop < 0.2,
								`{name} at {fps} fps: a foot landed with a hop of {hop}`
							)
						end
						assert(math.abs(foot.lift) < 1e-6, "standing in the air")
					end
				end
				if i > fps then
					frames += 1
					inAir += if down == 0 then 1 else 0
				end
			end
			assert(steps >= 10, `{name} at {fps} fps took {steps} steps in 4 s`)
			assert(inAir / frames < 0.3, `{name} at {fps} fps is in the air {inAir / frames} of the time`)
		end
	end
end)

case("the soles of the drawn body are on the floor and stay put while they carry weight", function()
	for _, name in STYLES do
		local figure = newFigure(name)
		local last, worst, deepest = {}, 0, 0
		drive(figure, 60, 4, there(SPEEDS[name], 0.5, 3), function(t, at)
			for i, side in { "Left", "Right" } do
				local foot = figure.gait.feet[i]
				local sole = soleOf(at, side)
				-- Flat on the floor: the ankle does not roll then, so the sole must not move at all.
				local isFlat = not foot.swing and math.abs(foot.pitch) < 0.01
				if isFlat then
					near(sole.Y, 0, 0.12, `{name} at {t} s: height of the {side} sole`)
					if last[side] then
						worst = math.max(worst, ((sole - last[side]) * v(1, 0, 1)).Magnitude)
					end
				end
				deepest = math.min(deepest, sole.Y)
				last[side] = isFlat and sole or nil
			end
		end)
		assert(worst < 0.03, `{name}: a sole on the floor moved {worst} studs in one frame`)
		assert(deepest > -0.12, `{name}: a sole went {-deepest} studs into the floor`)
	end
end)

case(
	"starting, stopping, turning round and being pushed: nothing jumps, and it ends standing well",
	function()
		for _, name in STYLES do
			local figure = newFigure(name)
			local walk = there(SPEEDS[name], 0.5, 2)
			local last = nil
			local worst, where, walking = 0, "", 0
			drive(figure, 60, 6, function(t)
				local root, mode = walk(t)
				if t > 3 then
					root *= roblox.CFrame.Angles(0, math.rad(165), 0) -- the server turns it in one moment
				end
				if t > 4.4 then
					root += v(0.7, 0, 0)
				end
				return root, mode
			end, function(t, at, pose, root)
				local now = { root = at.Root }
				for joint, turn in pose do
					now[joint] = turn
				end
				for joint, turn in now do
					if last then
						local speed = angle(last[joint], turn) * 60
						if joint ~= "Root" and t > 0.7 and t < 2 then
							walking = math.max(walking, speed)
						end
						if joint ~= "Root" and speed > worst then
							worst, where = speed, `{joint} at {t} s`
						end
					end
				end
				if last then
					local jump = (now.root.Position - last.root.Position).Magnitude
					assert(jump < SPEEDS[name] / 60 + 0.12, `{name}: the hips jumped {jump} studs at {t} s`)
				end
				last = now
				if t > 5.9 then
					for i, foot in figure.gait.feet do
						local gap = (foot.at - figure.gait:_neutral(foot)).Magnitude
						assert(gap < 0.25, `{name}: foot {i} ended {gap} studs from its place`)
					end
				end
			end)
			-- Jumping into another pose would be hundreds. Setting off at full speed at once is the hardest part.
			assert(worst < 46, `{name}: {where} turned {worst} radians a second`)
			assert(walking < 30, `{name}: a joint turned {walking} radians a second while walking on`)
		end
	end
)

case("knees and elbows never bend backwards, and nobody turns their head round", function()
	for _, name in STYLES do
		local style = MotionConfig.Styles[name]
		local figure = newFigure(name)
		drive(figure, 30, 12, there(SPEEDS[name], 2, 4), function(t, _, pose)
			for _, side in { "Left", "Right" } do
				local shin = pose[side .. "Knee"] * v(0, -1, 0)
				assert(shin.Z > -0.03, `{name} at {t} s: a knee bent forwards`)
				local arm = pose[side .. "Elbow"] * v(0, -1, 0)
				assert(arm.Z < 0.05 or math.abs(arm.X) > 0.3, `{name} at {t} s: an elbow bent backwards`)
			end
			local look = (pose.Waist * pose.Neck).LookVector
			local yaw = math.abs(math.atan2(-look.X, -look.Z))
			assert(yaw < style.MostLook + math.rad(24), `{name}: head turned {math.deg(yaw)} degrees`)
		end, { look = v(3, 4, 40), mustLook = true, patience = 0.9 }) -- someone calls from behind
	end
end)

case("legs that must not move do not: a body that slides, for the whole way", function()
	for _, name in { "Trucker", "Local", "Traveler" } do
		local figure = newFigure(name)
		local first = nil
		local gait = figure.gait
		drive(figure, 30, 5, function(t)
			return cf(0, 3, -9 * t), "Slide"
		end, function(t, at, _, root)
			equal(gait.isWalking, false, "walking")
			for _, side in { "Left", "Right" } do
				local foot = root:PointToObjectSpace(soleOf(at, side))
				first = first or {}
				first[side] = first[side] or foot
				assert((foot - first[side]).Magnitude < 0.02, `{name}: its {side} foot moved at {t} s`)
			end
		end)
	end
end)

---------------------------------------------------------------- players

local function base()
	local pose = {}
	for name in SKELETON.bones do
		pose[name] = roblox.CFrame.identity
	end
	return pose
end

case("a player standing still looks exactly like their own avatar's animation", function()
	local figure = newFigure("Base")
	for _ = 1, 60 do
		local pose = figure:wear(base(), cf(0, 3, 0), { isOnFloor = true }, 1 / 30)
		for name, turn in pose do
			assert(turn:FuzzyEq(roblox.CFrame.identity, 1e-3), `{name} is not where the animation has it`)
		end
	end
end)

case("players lean into speed and turns, bend after a jump, and with less motion they do not", function()
	for _, isCalm in { false, true } do
		local figure = newFigure("Base")
		local z, y, most, lowest = 0, 0, 0, 0
		for i = 1, 90 do
			local t = i / 30
			z -= if t > 0.5 and t < 1.5 then 16 / 30 else 0
			y = if t > 2 and t < 2.5 then 7 * math.sin(math.pi * (t - 2) / 0.5) else 0
			local input = { isOnFloor = y == 0, isCalm = isCalm }
			local root = cf(0, 3 + y, z)
			local at = placed(root, figure:wear(base(), root, input, 1 / 30))
			most = math.max(most, angle(at.Root, root))
			if y == 0 then
				lowest = math.min(lowest, at.Root.Position.Y - 2)
				-- Bending is for the knees: the soles stay on the floor.
				if t > 2.55 then
					near(soleOf(at, "Left").Y, SKELETON.ground + 3 + 0.0, 0.05, "sole after landing")
				end
			end
		end
		if isCalm then
			assert(most < math.rad(0.6) and lowest > -0.01, `still moved: {math.deg(most)} degrees, {lowest}`)
		else
			assert(most > math.rad(1.5) and most < math.rad(12), `leaned {math.deg(most)} degrees`)
			assert(lowest < -0.08 and lowest > -0.6, `bent {lowest} studs after the jump`)
		end
	end
end)

case("both hands are on the sides of a carried box, also while running", function()
	local figure = newFigure("Base")
	local box = { at = v(0, -0.1, -1.7), half = 1 }
	figure.layers:hold("Box")
	for i = 1, 60 do
		local root = cf(0, 3, -12 * i / 30)
		local pose = figure:wear(base(), root, { isOnFloor = true, box = box }, 1 / 30)
		if i > 20 then
			local at = placed(root, pose)
			for _, side in { "Left", "Right" } do
				local hand = root:PointToObjectSpace(at[side .. "Wrist"] * v(0, -SKELETON.palm, 0))
				local gap = math.abs(math.abs(hand.X) - box.half)
				assert(gap < 0.35 and hand.Z < -0.9, `the {side} hand is at {hand}, not on the box`)
			end
		end
	end
end)

---------------------------------------------------------------- the lists

case("every pose, style, outfit and product that is named somewhere exists", function()
	local poses, pieces = MotionConfig.Poses, OutfitConfig.Pieces
	for name, style in MotionConfig.Styles do
		for _, list in { style.Rests, style.Fidgets } do
			for _, pose in list do
				assert(poses[pose], `{name} wants a pose "{pose}"`)
			end
		end
		for _, pose in style.Fidgets do
			assert(poses[pose].Seconds, `{pose} never ends`)
		end
	end
	for _, callOut in TeamConfig.CallOuts do
		assert(poses[callOut.Pose].Seconds, callOut.Text)
	end
	for _, kind in { "Generator", "Revive", "Shelf", "SupplyCrate", "FuelPump" } do
		assert(poses[kind] and not poses[kind].Seconds, `{kind} must last as long as the button is held`)
	end
	local limbs = {}
	for _, name in { "Head", "UpperTorso", "LowerTorso" } do
		limbs[name] = true
	end
	for _, name in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		limbs["Left" .. name], limbs["Right" .. name] = true, true
	end
	for name, list in pieces do
		for _, piece in list do
			assert(limbs[piece.On], `{name} is on "{piece.On}"`)
			assert(#piece.At == 3 and #piece.Size == 3, name)
		end
	end
	for _, name in STYLES do
		local outfit = assert(OutfitConfig.Outfits[name], `{name} has no outfit`)
		local function check(piece: string)
			assert(pieces[piece], `{name} wants "{piece}"`)
		end
		for _, entry in outfit.Wears do
			if type(entry) == "string" then
				check(entry)
			else
				for _, choice in entry do
					for _, piece in choice do
						check(piece)
					end
				end
			end
		end
		for _, piece in outfit.Without or {} do
			check(piece)
		end
	end
	for name in OutfitConfig.Details do
		assert(pieces[name], name)
	end
	for _, product in Products.List do
		assert(GoodsConfig[product.Id], `{product.Id} cannot be held`)
	end
end)

---------------------------------------------------------------- in the game

-- A shift with one player whose device also moves the bodies. More would share one set of joints here.
local function play(prepare: ((any) -> ())?, night: number?, names: { string }?)
	local engine, players = boot(names or { "Casey" }, 1080, night, prepare)
	engine.draws = true
	engine.frame = 1 / 20
	return engine, players[1], players
end
local function jointsOf(model)
	local joints = {}
	for _, joint in model:GetDescendants() do
		if joint.ClassName == "Motor6D" or joint.ClassName == "AnimationConstraint" then
			joints[joint.Name] = joint
		end
	end
	return joints
end
local LEGS = { "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" }
local function goodsOf(model): { any }
	local found = {}
	for _, child in model:GetChildren() do
		if child.Name == "Goods" then
			table.insert(found, child)
		end
	end
	return found
end
local function stay(engine, player, model)
	-- Beside the customer, looking at them, so that they are always near and in sight.
	local at = model.HumanoidRootPart.Position
	Play.root(player).CFrame = roblox.CFrame.lookAt(v(at.X, 3.5, at.Z + 9), v(at.X, 3.5, at.Z))
	engine:run(engine.frame)
end
local function nextCustomer(engine)
	return waitUntil(engine, 90, "a customer", function()
		return Play.walkers(engine)[1]
	end)
end

case("the game itself is the same with and without moving bodies", function()
	local function record(draws: boolean): { string }
		local engine = boot({ "Casey", "Robin" }, 600, 21)
		engine.draws = draws
		engine.frame = 1 / 20
		local lines = {}
		for i = 1, 80 do
			engine:run(1)
			local line = { `{i} {state(engine, "Earnings")} {state(engine, "Reputation")}` }
			local models = Play.walkers(engine)
			table.sort(models, function(a, b)
				return a:GetAttribute("VisitId") < b:GetAttribute("VisitId")
			end)
			for _, model in models do
				-- While they get onto a stool, only screens know where they are.
				local root = model:GetAttribute("WalkAt") and model:GetAttribute("WalkTo")
					or model.HumanoidRootPart.CFrame
				-- To a thousandth of a stud: putting a body on a stool and back rounds the last digits differently.
				local place = tostring(root):gsub("%-?[%d%.e%-]+", function(number)
					return string.format("%.3f", assert(tonumber(number)) + 0.00001)
				end)
				table.insert(line, `{model:GetAttribute("VisitId")}: {place} {model.Humanoid.WalkSpeed}`)
			end
			table.insert(lines, table.concat(line, " | "))
		end
		assertClean(engine)
		return lines
	end
	local with, without = record(true), record(false)
	local seen = 0
	for i, line in with do
		equal(line, without[i], `second {i}`)
		seen += if line:find("|") then 1 else 0
	end
	assert(seen > 30, `customers were there for only {seen} seconds`)
end)

case("a normal customer always steps while moving, and their feet do not slide over the floor", function()
	local engine, player = play()
	local model = nextCustomer(engine)
	local joints = nil
	local last, soles, still, longest, worst, slips = nil, {}, 0, 0, 0, 0
	local before = {}
	for _ = 1, 20 / engine.frame do
		stay(engine, player, model)
		joints = joints or jointsOf(model)
		local at = model.HumanoidRootPart.Position
		local moved = if last then (at - last).Magnitude else 0
		last = at
		-- The legs
		local turned = 0
		for _, name in LEGS do
			local turn = joints[name].Transform
			turned = math.max(turned, if before[name] then angle(before[name], turn) else 0)
			before[name] = turn
		end
		still = if moved > 0.05 and turned < 0.01 then still + engine.frame else 0
		longest = math.max(longest, still)
		-- The feet: while walking, the lower one stands.
		local left, right = model.LeftFoot.Position, model.RightFoot.Position
		local foot = if left.Y < right.Y then "LeftFoot" else "RightFoot"
		local position = model[foot].Position
		if soles.foot == foot and moved > 0.3 then
			local slip = ((position - soles.at) * v(1, 0, 1)).Magnitude / moved
			worst += slip
			slips += 1
		end
		soles = { foot = foot, at = position }
	end
	assert(longest < 0.2, `moved for {longest} s with still legs, which is how an anomaly looks`)
	assert(slips > 60, `only {slips} frames of walking`)
	-- 1 would be sliding all the way. The ankle still rolls over the toes, so it is not zero.
	assert(worst / slips < 0.35, `standing feet go {worst / slips} of the way with the body`)
	assertClean(engine)
end)

case("the one that slides never moves its legs, all the way in, for every kind of joint", function()
	for _, class in { "Motor6D", "AnimationConstraint" } do
		local engine, player = play(function(engine)
			engine.jointClass = class
		end)
		command(engine, player, "Tell:NoSteps")
		local model = nextCustomer(engine)
		-- Until its device is told to draw it, nothing has been written.
		local joints, first, way, last = nil, {}, 0, nil
		for i = 1, 25 / engine.frame do
			stay(engine, player, model)
			joints = joints or jointsOf(model)
			equal(joints.LeftHip.ClassName, class)
			local at = model.HumanoidRootPart.Position
			way += if last then (at - last).Magnitude else 0
			last = at
			equal(model:GetAttribute("Moving"), nil, "the server says it walks")
			if i > 3 then
				for _, name in LEGS do
					first[name] = first[name] or joints[name].Transform
					local turned = angle(first[name], joints[name].Transform)
					assert(turned < 0.12, `{name} moved {math.deg(turned)} degrees after {way} studs`)
				end
			end
		end
		assert(way > 60, `it only came {way} studs`)
		assertClean(engine)
	end
end)

case("the one that faces away never looks back over its shoulder", function()
	local engine, player = play()
	local model = Play.customerAtCounter(engine, player, "FacesAway")
	engine:run(3)
	local register = tagged(engine, "Register")[1].Position
	for _ = 1, 12 / engine.frame do
		engine:run(engine.frame)
		local gap = (register - model.Head.Position) * v(1, 0, 1)
		assert(model.Head.CFrame.LookVector:Dot(gap.Unit) < 0.25, "it looks at the register")
	end
	-- An ordinary customer does.
	press(engine, item(player, "Register", "Refuse"))
	local other = Play.customerAtCounter(engine, player)
	engine:run(4)
	local gap = (Play.root(player).Position - other.Head.Position) * v(1, 0, 1)
	assert(other.Head.CFrame.LookVector:Dot(gap.Unit) > 0.8, "an ordinary customer looks at who serves them")
	-- Also when that one steps aside: the head follows, not only the body that faces the register.
	local body, before = other.HumanoidRootPart.CFrame, Play.root(player).CFrame
	for _, side in { 1, -1 } do
		Play.root(player).CFrame = before + body.RightVector * (4 * side)
		engine:run(2)
		local turned = body:VectorToObjectSpace(other.Head.CFrame.LookVector).X * side
		assert(turned > 0.25, `the head turned {turned} towards someone at side {side}`)
	end
	assertClean(engine)
end)

case("a visit: takes things from the shelf, puts them on the counter, pays, and takes them along", function()
	local engine, player = play()
	local model = nextCustomer(engine)
	local seen, order = {}, {}
	local function note(what: string?)
		if what and order[#order] ~= what then
			table.insert(order, what)
			seen[what] = true
		end
	end
	model:GetAttributeChangedSignal("ActSerial"):Connect(function()
		note(model:GetAttribute("Act"))
	end)
	model:GetAttributeChangedSignal("Doing"):Connect(function()
		note(model:GetAttribute("Doing"))
	end)
	waitUntil(engine, 60, "something in its arm", function()
		return #goodsOf(model) > 0
	end)
	assert(seen.Browse and seen.Reach, table.concat(order, " "))
	local held = goodsOf(model)[1]
	assert((held.Position - model.UpperTorso.Position).Magnitude < 2.2, "not in its arm")
	equal(held.Anchored, false)

	local counter = tagged(engine, "Register")[1]
	Play.place(player, table.unpack(Play.REGISTER_SPOT))
	Play.trigger(engine, counter, player)
	waitUntil(engine, 90, "them at the counter", function()
		return model:GetAttribute("GoodsAt")
	end)
	engine:run(1)
	local ids = model:GetAttribute("Goods"):split(",")
	local lying = goodsOf(model)
	assert(#lying >= #ids, "something is missing on the counter")
	for _, thing in lying do
		equal(thing.Anchored, true)
		assert((thing.Position - counter.Position).Magnitude < 3, `on the counter: {thing.Position}`)
		equal(thing.CanCollide, false)
		equal(thing.CanQuery, false)
	end
	note("Counter")
	-- Scans and takes the money, as the player's buttons do.
	local bot = require("./bot")
	local clerk = bot.new(engine, player)
	bot.run(engine, { clerk }, 40, function()
		return model:GetAttribute("GoodsAt") == nil
	end)
	assert(seen.Put and seen.Pay, table.concat(order, " "))
	engine:run(1)
	equal(model:GetAttribute("Goods"), table.concat(ids, ","), "taken along")
	assert(#goodsOf(model) >= #ids, "leaves with empty hands")
	assert(not goodsOf(model)[1].Anchored, "still on the counter")
	waitUntil(engine, 90, "them to leave", function()
		return model.Parent == nil
	end)
	assertClean(engine)
end)

case("someone who leaves without paying takes nothing along", function()
	local engine, player = play()
	local model = Play.customerAtCounter(engine, player)
	engine:run(1)
	assert(#goodsOf(model) > 0, "nothing on the counter")
	press(engine, item(player, "Register", "Refuse"))
	engine:run(1)
	equal(#goodsOf(model), 0, "things still there")
	equal(model:GetAttribute("Doing"), nil)
	equal(model:GetAttribute("Act"), "Shrug")
	assertClean(engine)
end)

case("clothes: everyone is dressed, nothing can be bumped into, and slow devices draw less", function()
	local engine, player = play(nil, 5)
	local counts = {}
	local function check(model)
		local outfit = model:FindFirstChild("Outfit")
		local count = #outfit:GetChildren()
		assert(count >= 10 and count <= 60, `{model:GetAttribute("Style")} wears {count} pieces`)
		for _, part in outfit:GetChildren() do
			assert(not part.CanCollide and not part.CanQuery and not part.CanTouch, part.Name)
			assert(part.Massless and not part.Anchored, "would weigh the customer down")
			local limb = part.Weld.Part0
			assert(limb.Parent == model, "on somebody else")
			local reach = limb.Size.Magnitude * 1.6 + part.Size.Magnitude
			assert((part.Position - limb.Position).Magnitude < reach, "lost a piece")
		end
		return count
	end
	waitUntil(engine, 200, "five customers", function()
		for _, model in Play.walkers(engine) do
			local id = model:GetAttribute("VisitId")
			if model:FindFirstChild("Outfit") and not counts[id] then
				counts[id] = check(model)
			end
		end
		return counts[5]
	end)
	-- Everyone there can be, on a device that draws everything and on one that draws less.
	local model
	for _, each in Play.walkers(engine) do
		model = if each:FindFirstChild("Outfit") then each else model -- the others were not in sight yet
	end
	local function wears(style: string, number: number): number
		model:SetAttribute("Style", nil)
		engine:run(engine.frame)
		equal(model:FindFirstChild("Outfit"), nil, "the old clothes are still there")
		model:SetAttribute("VisitId", number)
		model:SetAttribute("Style", style)
		engine:run(engine.frame)
		return check(model)
	end
	local full = {}
	for _, isPlain in { false, true } do
		if isPlain then
			engine:asClient(player, function()
				local client = engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
				engine:require(client.Settings).choose("Effects", 2)
			end)
		end
		for _, style in STYLES do
			for number = 1, 12 do
				local count = wears(style, number)
				local key = `{style} {number}`
				if isPlain then
					assert(count <= full[key] * 0.7, `{key}: {count} of {full[key]} pieces on a slow device`)
				end
				full[key] = count
			end
		end
	end
	assertClean(engine)
end)

case("on a camera that shows it wrong, a customer is black all over: clothes, face and shopping", function()
	local engine, player, players = play(nil, nil, { "Casey", "Robin" })
	local watcher = players[2]
	Play.place(watcher, 26, -18)
	Play.trigger(engine, tagged(engine, "SecurityConsole")[1], watcher)
	local model = Play.customerAtCounter(engine, player, "WrongOnCamera")
	local black = roblox.Color3.new(0, 0, 0)
	waitUntil(engine, 15, "it to look wrong", function()
		return model.Head.Color == black
	end)
	engine:run(1)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			equal(part.Color, black, part:GetFullName())
		end
	end
	assertClean(engine)
end)

case("holding a button shows it: at once on your own body, and to the others through the server", function()
	local engine, player = play()
	local pump = tagged(engine, "SupplyCrate")[1]
	local prompt = pump.ProximityPrompt
	local at = pump.CFrame.Position
	Play.root(player).CFrame = roblox.CFrame.lookAt(v(at.X + 3, 3.5, at.Z), v(at.X, 3.5, at.Z))
	engine:run(1)
	local joints = jointsOf(player.Character)
	local before = joints.RightShoulder.Transform
	local service = engine.game:GetService("ProximityPromptService")
	engine:asClient(player, function()
		engine.signal(service, "PromptButtonHoldBegan"):fire(nil, prompt, player)
	end)
	engine:run(0.3)
	equal(player:GetAttribute("Doing"), nil, "the server was not told yet")
	assert(angle(before, joints.RightShoulder.Transform) > 0.3, "the arm did not move")
	engine.signal(prompt, "PromptButtonHoldBegan"):fire(nil, player)
	engine:run(0.1)
	equal(player:GetAttribute("Doing"), "SupplyCrate")
	local hand = player:GetAttribute("DoingAt")
	assert(math.abs(hand.X - at.X - pump.Size.X / 2) < 0.01, "their hand is not on the side they stand at")
	assert(math.abs(hand.Z - at.Z) < 0.01 and hand.Y > at.Y, "nor at a height for hands")
	-- Lets go too early
	engine.signal(prompt, "PromptButtonHoldEnded"):fire(nil, player)
	engine:asClient(player, function()
		engine.signal(service, "PromptButtonHoldEnded"):fire(nil, prompt, player)
	end)
	engine:run(1.5)
	equal(player:GetAttribute("Doing"), nil)
	assert(angle(before, joints.RightShoulder.Transform) < 0.05, "the arm did not come back")
	-- Someone who is down, or hides, cannot
	player:SetAttribute("Downed", 5)
	engine.signal(prompt, "PromptButtonHoldBegan"):fire(nil, player)
	equal(player:GetAttribute("Doing"), nil)
	player:SetAttribute("Downed", nil)
	-- It is held to the end
	engine.signal(prompt, "PromptButtonHoldBegan"):fire(nil, player)
	engine.signal(prompt, "Triggered"):fire(nil, player)
	engine:run(0.1)
	equal(player:GetAttribute("Doing"), nil, "after it is done")
	equal(player:GetAttribute("BoxCount") ~= nil, true, "a box in their hands")
	engine:run(0.5)
	assert(angle(before, joints.LeftShoulder.Transform) > 0.3, "the arms are not around the box")
	assertClean(engine)
end)

case("with Reduced Motion on their device, nobody leans", function()
	local engine, _, players = play(nil, nil, { "Casey", "Robin" }) -- nobody sees themselves lean
	local root, joint = Play.root(players[2]), jointsOf(players[2].Character).Root
	Play.place(players[1], root.CFrame.Position.X, root.CFrame.Position.Z + 14)
	local function run()
		local most, dt = 0, engine.frame
		for i = 1, 1.2 / dt do
			root.CFrame += v(0, 0, if i * dt < 0.6 then -16 * dt else 0)
			engine:run(dt)
			most = math.max(most, angle(joint.Transform, cf()))
		end
		return math.deg(most)
	end
	local normal = run()
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(1)
	local calm = run()
	assert(normal > 1 and calm < 0.6, `leaned {normal} degrees, and {calm} with less motion`)
	assertClean(engine)
end)

case("someone who leaves while holding a button is forgotten", function()
	local engine, _, players = play(nil, nil, { "Casey", "Robin" })
	local other = players[2]
	local prompt = tagged(engine, "SupplyCrate")[1].ProximityPrompt
	engine.signal(prompt, "PromptButtonHoldBegan"):fire(nil, other)
	engine:run(0.1)
	equal(other:GetAttribute("Doing"), "SupplyCrate")
	engine:leave(other)
	engine:run(0.1)
	equal(other:GetAttribute("Doing"), nil)
	assertClean(engine)
end)

case("quick messages are also a gesture, and a gesture never lasts", function()
	for number, callOut in TeamConfig.CallOuts do
		local engine, player = play()
		engine:run(1)
		local joints = jointsOf(player.Character)
		local names = { "RightShoulder", "RightElbow", "Neck", "Waist", "LeftShoulder", "LeftElbow" }
		local before = {}
		for _, name in names do
			before[name] = joints[name].Transform
		end
		Play.send(engine, player, "CallOut", number)
		engine:run(0.6)
		local moved = 0
		for _, name in names do
			moved = math.max(moved, angle(before[name], joints[name].Transform))
		end
		assert(moved > 0.3, `"{callOut.Text}" moved {math.deg(moved)} degrees`)
		engine:run(3)
		for _, name in names do
			assert(angle(before[name], joints[name].Transform) < 0.03, `{name} did not come back`)
		end
		assertClean(engine)
	end
end)

case("joints that no animation resets do not wind up", function()
	local engine, player = play()
	engine:run(1)
	local joints = jointsOf(player.Character)
	player:SetAttribute("BoxCount", 3)
	engine:run(2)
	local settled = {}
	for name, joint in joints do
		settled[name] = joint.Transform
	end
	engine:run(10)
	for name, joint in joints do
		assert(angle(settled[name], joint.Transform) < 0.03, `{name} kept turning`)
	end
	-- And a real animation underneath is still seen, by a player who looks down at their feet. While they look
	-- ahead, their hips make room for their eyes, and nobody sees that.
	player:SetAttribute("BoxCount", nil)
	engine.freeLook = true
	local camera = engine.workspace.CurrentCamera
	camera.CFrame *= roblox.CFrame.Angles(math.rad(-50), 0, 0)
	engine:run(1)
	local swing = roblox.CFrame.Angles(0.7, 0, 0)
	local function foot(turnOf) -- from the middle of the body
		local at = roblox.CFrame.new()
		for _, name in { "Root", "LeftHip", "LeftKnee", "LeftAnkle" } do
			at = at * joints[name].C0 * turnOf(name) * joints[name].C1:Inverse()
		end
		return at.Position
	end
	local wanted = foot(function(name)
		return if name == "LeftHip" then swing else roblox.CFrame.new()
	end)
	joints.LeftHip.Transform = swing
	engine:run(engine.frame)
	local off = (foot(function(name)
		return joints[name].Transform
	end) - wanted).Magnitude
	assert(off < 0.05, `the avatar's own walk is gone: {off} studs`)
	assertClean(engine)
end)

case("far away or behind the camera nothing is drawn, and an old kind of body is left alone", function()
	local engine, player = play()
	local model = nextCustomer(engine)
	local at = model.HumanoidRootPart.Position
	stay(engine, player, model)
	engine:run(0.5)
	local joints = jointsOf(model)
	local function isDrawn(): boolean
		local mark = roblox.CFrame.Angles(0.111, 0, 0)
		joints.LeftElbow.Transform = mark
		engine:run(2 * engine.frame)
		return angle(joints.LeftElbow.Transform, mark) > 0.001
	end
	equal(isDrawn(), true, "beside it")
	at = model.HumanoidRootPart.Position
	Play.root(player).CFrame = roblox.CFrame.lookAt(v(at.X, 3.5, at.Z + 30), v(at.X, 3.5, at.Z + 60))
	equal(isDrawn(), false, "behind the camera")
	at = model.HumanoidRootPart.Position
	Play.root(player).CFrame = roblox.CFrame.lookAt(v(at.X, 3.5, at.Z + 120), v(at.X, 3.5, at.Z))
	equal(isDrawn(), false, "far away")
	-- A body without all its joints
	joints.LeftElbow:Destroy()
	stay(engine, player, model)
	engine:run(3)
	assertClean(engine)
end)

case("a caught player falls and lies flat on the floor, and gets up again", function()
	local engine, player = play()
	engine:run(1)
	command(engine, player, "Down")
	engine:run(2.5)
	assert(player:GetAttribute("Downed"), "not down")
	local character = player.Character
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local y = part.Position.Y
			assert(y > 0.95 and y < 2.6, `{part.Name} is at a height of {y}, and the floor is at 1`)
		end
	end
	waitUntil(engine, 60, "them to get up", function()
		return player:GetAttribute("Downed") == nil
	end)
	engine:run(2)
	assert(character.Head.Position.Y - character.LeftFoot.Position.Y > 3.5, "not upright")
	assertClean(engine)
end)

case("nothing is left when everyone has gone, and what the server sends for it is little", function()
	local engine, player = play()
	engine:run(2)
	local objects = Play.countObjects(engine)
	local sent = engine.traffic.attributes
	local model = nextCustomer(engine)
	local came = {} -- others come meanwhile
	waitUntil(engine, 300, "them to leave", function()
		for _, other in Play.walkers(engine) do
			came[other] = true
		end
		return model.Parent == nil
	end)
	local total = 0
	for _, name in { "Act", "ActAt", "ActSerial", "Doing", "DoingAt", "Goods", "GoodsAt", "Moving" } do
		total += sent[name] or 0
	end
	local customers = 0
	for _ in came do
		customers += 1
	end
	assert(total > 5 and total / customers < 60, `{total} changes for {customers} customers`)
	command(engine, player, "Dawn")
	waitUntil(engine, 300, "the place to be empty", function()
		return #Play.walkers(engine) == 0
	end)
	engine:run(3)
	local more = Play.countObjects(engine) - objects
	assert(more < 60, `{more} more objects than before`)
	for _, part in engine.workspace:GetDescendants() do
		local isUniform = part.Parent.Name == "Uniform" -- the players are still there, and dressed for their job
		assert(isUniform or part.Name ~= "Clothing" and part.Name ~= "Goods", `{part:GetFullName()} is left`)
	end
	assertClean(engine)
end)

Check.finish()
