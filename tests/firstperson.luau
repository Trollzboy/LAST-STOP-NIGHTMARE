--[[
	Tests the game through a player's own eyes: the camera, the own body and arms, moving, the flashlight, doors and
	other things that move, the mouse, and what the interface leaves free of the view.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/firstperson
	To see it, use tools/motion/eyes and tools/motion/look.
]]
local roblox = require("@lune/roblox")
local Check = require("./check")
local Hear = require("./hear")
local Layout = require("./layout")
local Play = require("./play")
local load = require("./load")
local DoorConfig = load("src/shared/Config/DoorConfig")
local EyeConfig = load("src/shared/Config/EyeConfig")
local FlashlightConfig = load("src/shared/Config/FlashlightConfig")
local MoveConfig = load("src/shared/Config/MoveConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local tagged, command, press, item, gui, trigger, place, root =
	Play.tagged, Play.command, Play.press, Play.item, Play.gui, Play.trigger, Play.place, Play.root
local v, cf = roblox.Vector3.new, roblox.CFrame.new
local Enum = roblox.Enum
local FPS = 30
local SOLID = {
	FilterType = Enum.RaycastFilterType.Exclude,
	FilterDescendantsInstances = {},
	RespectCanCollide = true,
}
local STORE = { -14, 14, -90 } -- x, z, and where to look: a long way free ahead

---------------------------------------------------------------- playing with the eyes open

--[[
	A player whose device draws every frame, and who looks where the camera script leaves the camera. `ride` moves
	them as Roblox would:
	  walk, side   studs a second, never more than the game lets them
	  turn, tilt   degrees a second, as the mouse would
	  each(t)      after every frame
]]
local function begin(names: { string }?, options: { [string]: any }?)
	local engine, players = Play.boot(names or { "Casey" }, nil, nil, function(engine)
		if options and options.hears then
			Hear.import(engine)
		end
	end)
	local player = players[1]
	local wide = options and options.screen or { 1280, 720 }
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(wide[1], wide[2])
	engine.draws, engine.freeLook, engine.frame = true, true, 1 / FPS
	local rider = { engine = engine, player = player, players = players, yaw = 0, pitch = 0 }
	local camera = engine.workspace.CurrentCamera

	function rider.look(yaw: number, pitch: number)
		rider.yaw, rider.pitch = yaw, pitch
		local turn = roblox.CFrame.Angles(0, math.rad(yaw), 0)
		root(player).CFrame = cf(root(player).CFrame.Position) * turn
		engine:as(player, function()
			camera.CFrame = cf(root(player).CFrame.Position + v(0, 1.5, 0))
				* turn
				* roblox.CFrame.Angles(math.rad(pitch), 0, 0)
		end)
	end
	function rider.at(x: number, z: number, yaw: number, pitch: number?)
		place(player, x, z)
		rider.look(yaw, pitch or 0)
		engine:run(0.5)
	end
	function rider.ride(seconds: number, act: { [string]: any }?, each: ((number) -> ())?)
		local does = act or {}
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		for i = 1, math.floor(seconds * FPS + 0.5) do
			local body = root(player)
			if does.turn or does.tilt then
				rider.look(rider.yaw + (does.turn or 0) / FPS, rider.pitch + (does.tilt or 0) / FPS)
			end
			local wish = body.CFrame.Rotation * v(does.side or 0, 0, -(does.walk or 0))
			if wish.Magnitude > 0 then
				local speed = engine:as(player, function()
					return humanoid.WalkSpeed
				end)
				wish = wish.Unit * math.min(wish.Magnitude, speed)
			end
			body.CFrame += wish / FPS
			body.AssemblyLinearVelocity = wish
			humanoid.MoveDirection = if wish.Magnitude > 0 then wish.Unit else v(0, 0, 0)
			engine:run(1 / FPS)
			if each then
				each(i / FPS)
			end
		end
	end
	-- What this player sees now, and what a part looks like to them.
	function rider.eye()
		return engine:as(player, function()
			return camera.CFrame
		end)
	end
	function rider.view(): number
		return engine:as(player, function()
			return camera.FieldOfView
		end)
	end
	function rider.key(name: string, isUp: boolean?)
		engine
			.signal(engine.game:GetService("UserInputService"), if isUp then "InputEnded" else "InputBegan")
			:fire(function(owner)
				return owner == player
			end, {
				KeyCode = Enum.KeyCode[name],
				UserInputType = Enum.UserInputType.Keyboard,
			}, false)
	end
	return rider
end

local function angle(a, b): number
	local _, turn = (a:Inverse() * b):ToAxisAngle()
	return math.deg(math.abs(turn))
end
local function limb(player, name: string)
	return player.Character:FindFirstChild(name)
end
local function goTo(rider, spot: { number }, pitch: number?)
	rider.at(spot[1], spot[2], spot[3], pitch)
end
local function choose(rider, id: string, choice: number)
	local engine, player = rider.engine, rider.player
	press(engine, item(player, "Dock", "Options"))
	press(engine, item(player, "Options", id).Choices:FindFirstChild(`Choice{choice}`))
	press(engine, item(player, "Options", "Close"))
	engine:run(0.3)
end
local function calm(rider)
	rider.engine.game:GetService("GuiService").ReducedMotionEnabled = true
end

---------------------------------------------------------------- the camera

case("camera: first person only, and no key or wheel that changes it", function()
	local rider = begin()
	local starter = rider.engine.game:GetService("StarterPlayer")
	equal(starter.CameraMode, Enum.CameraMode.LockFirstPerson)
	equal(starter.EnableMouseLockOption, false, "shift lock would take the sprint key")
	assert(starter.CameraMaxZoomDistance <= 0.5, "it can be zoomed out")
	-- Nothing in the game takes the camera out of the player's hands without giving it back.
	local engine, p = rider.engine, rider.player
	local function kind()
		return engine:as(p, function()
			return engine.workspace.CurrentCamera.CameraType
		end)
	end
	equal(kind(), Enum.CameraType.Custom)
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	engine:run(0.5)
	equal(kind(), Enum.CameraType.Scriptable, "at the cameras")
	press(engine, item(p, "Cameras", "Close"))
	engine:run(0.5)
	equal(kind(), Enum.CameraType.Custom, "and back")
	Play.assertClean(engine)
end)

case("camera: nothing that is added to it adds up", function()
	local rider = begin()
	goTo(rider, STORE)
	rider.ride(1)
	local before = rider.eye()
	-- A minute of everything that moves the view, without the player turning it.
	local engine, p = rider.engine, rider.player
	for i = 1, 12 do
		rider.ride(1.5, { walk = if i % 2 == 0 then 14 else -14 })
		rider.key(if i % 3 == 0 then "LeftShift" else "LeftControl")
		rider.ride(1.5, { side = if i % 2 == 0 then 10 else -10 })
		rider.key(if i % 3 == 0 then "LeftShift" else "LeftControl", true)
		Play.remote(engine, "Cue"):FireClient(p, "PowerOff")
		rider.ride(1.5)
	end
	rider.ride(3)
	local after = rider.eye()
	near(angle(before.Rotation, after.Rotation), 0, 0.3, "degrees the view drifted") -- breathing is 0.1
	Play.assertClean(engine)
end)

case("camera: steps are felt and stay small, and there is no jerk", function()
	local rider = begin()
	for _, way in
		{
			{ name = "Walk", walk = 14, up = 0.06, turn = 0.5 },
			{ name = "Sprint", walk = 18, key = "LeftShift", up = 0.1, turn = 0.8 },
			{ name = "Crouch", walk = 7, key = "LeftControl", up = 0.045, turn = 0.4 },
		}
	do
		goTo(rider, STORE)
		if way.key then
			rider.key(way.key)
		end
		rider.ride(0.8, { walk = way.walk }) -- past the start
		local low, high, most, last = math.huge, -math.huge, 0, nil
		local plain = roblox.CFrame.Angles(0, math.rad(rider.yaw), 0)
		rider.ride(1.1, { walk = way.walk }, function()
			local eye = rider.eye()
			local up = eye.Position.Y - root(rider.player).CFrame.Position.Y
			low, high = math.min(low, up), math.max(high, up)
			most = math.max(most, angle(plain, eye.Rotation))
			if last then
				local step = (eye.Position - last).Magnitude
				assert(step < way.walk / FPS + 0.05, `{way.name}: {step} studs in one frame`)
			end
			last = eye.Position
		end)
		if way.key then
			rider.key(way.key, true)
		end
		assert(high - low > 0.02, `{way.name}: the steps cannot be felt: {high - low}`)
		assert(high - low < 2 * way.up, `{way.name}: {high - low} studs up and down`)
		assert(most < way.turn, `{way.name}: tilts by {most} degrees`)
		rider.ride(1)
	end
	Play.assertClean(rider.engine)
end)

case("camera: still with the option off, and for players who ask Roblox for less motion", function()
	for _, how in { "Option", "Roblox" } do
		local rider = begin()
		if how == "Option" then
			choose(rider, "Motion", 3)
		else
			calm(rider)
		end
		goTo(rider, STORE)
		rider.ride(0.5)
		local plain = roblox.CFrame.Angles(0, math.rad(rider.yaw), 0)
		local height = rider.eye().Position.Y
		Play.remote(rider.engine, "Cue"):FireClient(rider.player, "Crash")
		for _, act in { { walk = 14 }, {}, { side = 14 } } do
			rider.ride(1, act, function()
				local eye = rider.eye()
				near(eye.Position.Y, height, 1e-3, `{how}: up and down`)
				near(angle(plain, eye.Rotation), 0, 0.02, `{how}: degrees`)
				near(rider.view(), 70, 0.05, `{how}: view`)
			end)
		end
		-- Crouching is not a comfort movement: it has to show.
		rider.key("LeftControl")
		rider.ride(1)
		near(height - rider.eye().Position.Y, MoveConfig.CrouchEyes, 0.02, `{how}: crouched`)
		Play.assertClean(rider.engine)
	end
end)

case("camera: a scare is short, weaker from far away, and leaves the view where it was", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local function scare(x: number, z: number, name: string): number
		rider.at(x, z, 0)
		rider.ride(1.5)
		local before, most, late = rider.eye(), 0, 0
		Play.remote(engine, "Cue"):FireClient(p, name)
		rider.ride(1.6, nil, function(t)
			local turned = angle(before.Rotation, rider.eye().Rotation)
			most = math.max(most, turned)
			late = if t > 1.2 then math.max(late, turned) else late
		end)
		assert(late < 0.25, `{name}: still {late} degrees off after 1.2 seconds`)
		return most
	end
	-- The lights go out everywhere at once.
	near(scare(10, -14, "PowerOff"), scare(-14, 40, "PowerOff"), 0.1, "a blackout")
	local shelf = tagged(engine, "Shelf")[1].CFrame.Position
	local close = scare(shelf.X + 4, shelf.Z, "Crash")
	assert(close > 0.5 and close < 2.5, `{close} degrees next to it`)
	local far = scare(shelf.X, shelf.Z + 60, "Crash")
	assert(far < close, `{far} from far, {close} from near`)
	-- What happens to somebody else is not felt.
	assert(scare(-14, 40, "Seen") < 0.25, "it has seen somebody else")
	Play.assertClean(engine)
end)

case("camera: no wall, shelf or door ever comes so close that the picture cuts into it", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	choose(rider, "View", 3) -- the widest: its picture has the corners furthest out
	local tried, least = 0, math.huge
	-- Bodies are 1 stud thick and 2 wide, so nobody's middle gets closer to a wall than half a stud.
	local spots = {
		{ -14, 27.4, 180 }, -- the front window
		{ 3, -7.3, 0 }, -- the backroom door, shut
		{ -14, -7.3, 0 }, -- the wall behind the coolers
		{ 24, 10.7, 90 }, -- the counter
		{ 12.5, -19.3, 0 }, -- the generator
	}
	for _, spot in spots do
		for _, pitch in { -50, -20, 0, 30 } do
			rider.at(spot[1], spot[2], spot[3], pitch)
			rider.ride(0.4, { walk = 0.01 })
			rider.ride(0.3)
			local eye = rider.eye()
			local hit = engine:as(p, function()
				return engine.workspace:Raycast(eye.Position, (eye.LookVector * v(1, 0, 1)).Unit * 6, SOLID)
			end)
			tried += 1
			if hit then
				least = math.min(least, (hit.Position - eye.Position).Magnitude)
			end
		end
	end
	assert(tried == 20 and least < 3, `nothing was near: {least}`)
	assert(least > EyeConfig.Clear - 0.12, `{least} studs to something solid`)
	Play.assertClean(engine)
end)

case("camera: lying down, getting up and hiding are movements and not cuts", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local last, most
	local function watch()
		local at = rider.eye().Position
		most = math.max(most, if last then (at - last).Magnitude else 0)
		last = at
	end
	local function during(seconds: number, does: () -> ()): number
		last, most = rider.eye().Position, 0
		engine.animate = watch -- after every frame, also those that go by while a button is pressed
		does()
		rider.ride(seconds)
		engine.animate = nil
		return most
	end
	rider.at(0, 0, 0)
	local fell = during(1.2, function()
		command(engine, p, "Down")
	end)
	assert(fell < 0.7, `falls {fell} studs in one frame`)
	local rose = during(1.2, function()
		p:SetAttribute("Downed", nil)
	end)
	assert(rose < 0.7, `rises {rose} studs in one frame`)

	Play.assertClean(engine)

	rider = begin() -- somebody who was not just caught
	engine, p = rider.engine, rider.player
	local spot = tagged(engine, "HidingSpot")[1]
	rider.at(spot.Position.X + 3, spot.Position.Z + 3, 0)
	local shade = gui(p, "HidingShade")
	local into = during(1, function()
		trigger(engine, spot, p)
	end)
	assert(p:GetAttribute("Hiding"), "is not hiding")
	assert(into < 0.9, `{into} studs in one frame on the way in`)
	equal(shade.Enabled, true)
	local bars = 0
	for _, bar in shade:GetChildren() do
		bars += bar.Size.Y.Scale
		near(bar.Position.Y.Scale, bar.AnchorPoint.Y, 1e-6, "at the edge")
	end
	assert(bars < 0.6, "too little is left to see")
	local out = during(1, function()
		press(engine, item(p, "Hiding", "Leave"))
	end)
	assert(out < 0.9, `{out} studs in one frame on the way out`)
	equal(shade.Enabled, false)
	Play.assertClean(engine)

	-- Without the movement for players who ask for that.
	calm(rider)
	rider.at(spot.Position.X + 3, spot.Position.Z + 3, 0)
	trigger(engine, spot, p)
	engine:run(0.05)
	local eyes = spot.CFrame.Position + v(0, 2.6, 0)
	near((rider.eye().Position - eyes).Magnitude, 0, 0.01, "there at once")
	Play.assertClean(engine)
end)

case("camera: the option for the width of the view, also after the security cameras", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	goTo(rider, STORE)
	for choice, view in EyeConfig.Views do
		choose(rider, "View", choice)
		rider.ride(0.6)
		near(rider.view(), view, 0.05)
	end
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	engine:run(0.4)
	near(rider.view(), 70, 0.01, "their lens is their own")
	press(engine, item(p, "Cameras", "Close"))
	engine:run(0.4)
	near(rider.view(), EyeConfig.Views[3], 0.05)
	-- Sprinting makes it a little wider, and walking does not.
	goTo(rider, STORE)
	rider.ride(1, { walk = 14 })
	near(rider.view(), EyeConfig.Views[3], 0.1, "walking")
	rider.key("LeftShift")
	rider.ride(1, { walk = 18 })
	near(rider.view(), EyeConfig.Views[3] + EyeConfig.SprintView, 0.6, "sprinting")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the own body

local function clearness(rider, viewer, name: string): number
	return rider.engine:as(viewer, function()
		local part = limb(rider.player, name)
		return 1 - (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
	end)
end

case("body: players see their own arms and legs and not their own head, and others see all of it", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, other = rider.engine, rider.player, rider.players[2]
	goTo(rider, STORE)
	rider.ride(0.5)
	for _, name in { "LeftHand", "RightLowerArm", "LeftUpperLeg", "RightFoot", "UpperTorso" } do
		equal(clearness(rider, p, name), 0, `own {name}`)
	end
	equal(clearness(rider, p, "Head"), 1, "the own head would be in the way")
	for _, name in { "Head", "LeftHand", "UpperTorso" } do
		equal(clearness(rider, other, name), 0, `{name}, seen by Robin`)
	end
	-- On a security camera they see themselves from outside, whole.
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	engine:run(0.5)
	equal(clearness(rider, p, "Head"), 0, "from outside")
	press(engine, item(p, "Cameras", "Close"))
	engine:run(0.5)
	equal(clearness(rider, p, "Head"), 1)
	Play.assertClean(engine)
end)

--[[
	How near the own arms, the box and the flashlight come to the middle of the picture: 0 is the middle, 1 its upper
	or lower edge. Everything is measured by the corners of its blocks.
]]
local function nearestToMiddle(rider): (number, string, boolean)
	local engine, p = rider.engine, rider.player
	return engine:as(p, function()
		local eye, half = rider.eye(), math.tan(math.rad(rider.view()) / 2)
		local best, what, isSeen = math.huge, "", false
		local parts = {}
		for _, part in p.Character:GetDescendants() do
			if part:IsA("BasePart") and part.LocalTransparencyModifier < 1 and part.Transparency < 1 then
				table.insert(parts, part)
			end
		end
		for _, part in engine.workspace:GetDescendants() do
			if part.Parent and part.Parent.Name == "Flashlight" and part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
		for _, part in parts do
			local size = part.Size / 2
			for _, x in { -1, 0, 1 } do
				for _, y in { -1, 0, 1 } do
					for _, z in { -1, 0, 1 } do
						local at = eye:PointToObjectSpace(part.CFrame * (size * v(x, y, z)))
						if at.Z < -0.1 then
							local dx, dy = at.X / -at.Z / half, at.Y / -at.Z / half
							local away = math.sqrt(dx * dx + dy * dy)
							isSeen = isSeen or (math.abs(dy) < 1 and math.abs(dx) < 1.77)
							if away < best then
								best, what = away, part.Name
							end
						end
					end
				end
			end
		end
		return best, what, isSeen
	end)
end

case("arms: never in the middle of the view, whatever they do, and seen when they do something", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local prompts = engine.game:GetService("ProximityPromptService")
	local FREE = 0.3
	local function check(name: string, seconds: number, act, mustSee: boolean?)
		local seen = false
		rider.ride(seconds, act, function()
			local away, what, isSeen = nearestToMiddle(rider)
			assert(away > FREE, `{name}: {what} is {away} from the middle`)
			seen = seen or isSeen
		end)
		equal(seen, mustSee == true, `{name}: something of the own body in the picture`)
	end
	goTo(rider, STORE)
	check("standing", 1, {})
	check("walking", 1.5, { walk = 14 })
	rider.key("LeftShift")
	check("sprinting", 1, { walk = 18 })
	rider.key("LeftShift", true)
	goTo(rider, STORE, -60)
	check("looking down", 1.5, { walk = 14 }, true)

	goTo(rider, STORE)
	rider.key("F")
	rider.ride(0.4)
	check("flashlight", 1.5, { walk = 14, turn = 30 }, true)
	rider.key("LeftControl")
	check("crouching with it", 1, { walk = 7 }, true)
	rider.key("LeftControl", true)
	rider.key("F")

	rider.at(-26.5, -23.5, 90, -14)
	local crate = tagged(engine, "SupplyCrate")[1]
	engine.signal(prompts, "PromptButtonHoldBegan"):fire(nil, crate.ProximityPrompt, p)
	check("reaching for a box", 0.6, {}, true)
	engine.signal(prompts, "PromptButtonHoldEnded"):fire(nil, crate.ProximityPrompt, p)
	trigger(engine, crate, p)
	goTo(rider, STORE)
	check("carrying it", 1.5, { walk = 14 }, true)
	p:SetAttribute("BoxCount", nil)

	rider.at(3, -4, 0, -4)
	local door = tagged(engine, "Door")[1]
	for _, one in tagged(engine, "Door") do
		door = if (one.Position - v(3, 5, -8)).Magnitude < 1 then one else door
	end
	engine.signal(prompts, "PromptTriggered"):fire(nil, door.ProximityPrompt, p)
	engine.signal(door.ProximityPrompt, "Triggered"):fire(nil, p)
	check("opening a door", 1.2, {}, true)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- moving

local function speedOf(rider, viewer): number
	return rider.engine:as(viewer, function()
		return rider.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed
	end)
end

case("pace: keys, the speed on both sides, and no jerk in it", function()
	local rider = begin()
	local p = rider.player
	goTo(rider, STORE)
	rider.ride(0.5)
	equal(speedOf(rider, p), MoveConfig.Speeds.Walk)
	rider.key("LeftShift")
	local last, jumps = speedOf(rider, p), 0
	rider.ride(0.6, { walk = 18 }, function()
		local now, step = speedOf(rider, p), (1 + jumps) * MoveConfig.Quicker / FPS + 0.01
		if now == MoveConfig.Speeds.Sprint and now - last > step then
			jumps += 1 -- the server's answer. The device puts its own speed back in the next frame
			return
		end
		assert(now >= last and now - last <= step, `{last} to {now}`)
		last = now
	end)
	assert(jumps <= 1, `{jumps} frames at once at full speed`)
	near(last, MoveConfig.Speeds.Sprint, 0.01, "on the player's device")
	equal(p:GetAttribute("Pace"), "Sprint")
	equal(speedOf(rider, nil), MoveConfig.Speeds.Sprint, "on the server")
	rider.key("LeftShift", true)
	rider.ride(0.4, { walk = 14 })
	near(speedOf(rider, p), MoveConfig.Speeds.Walk, 0.01, "let go")
	equal(p:GetAttribute("Pace"), nil)
	rider.key("LeftControl")
	rider.ride(0.6, { walk = 7 })
	near(speedOf(rider, p), MoveConfig.Speeds.Crouch, 0.01)
	equal(p:GetAttribute("Pace"), "Crouch")
	rider.key("LeftControl", true)
	rider.ride(0.6)
	equal(p:GetAttribute("Pace"), nil)

	-- Press once instead of holding. Standing still ends the sprint, or it would surprise them later.
	choose(rider, "Keys", 2)
	rider.key("LeftShift")
	rider.key("LeftShift", true)
	rider.ride(0.6, { walk = 18 })
	equal(p:GetAttribute("Pace"), "Sprint", "pressed once")
	rider.ride(MoveConfig.StopSeconds + 0.3)
	rider.ride(0.4, { walk = 14 })
	equal(p:GetAttribute("Pace"), nil, "after standing still")
	Play.assertClean(rider.engine)
end)

case("pace: the server decides, whatever a device asks for", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, q = rider.engine, rider.player, rider.players[2]
	local humanoid = q.Character:FindFirstChildOfClass("Humanoid")
	-- Robin's device is a changed one: it does not listen to what the server says.
	local frames = engine.signal(engine.game:GetService("RunService"), "RenderStepped")
	for connection in table.clone(frames.connections) do
		if connection._owner == q then
			connection:Disconnect()
		end
	end
	local function ask(...)
		Play.send(engine, q, "Move", ...)
		engine:run(0.3)
	end
	for _, nonsense in { 0, 4, -1, 1.5, 0 / 0, math.huge, "Sprint", true } do
		ask(nonsense)
		equal(q:GetAttribute("Pace"), nil, tostring(nonsense))
	end
	ask()
	equal(q:GetAttribute("Pace"), nil)
	q:SetAttribute("BoxCount", 5)
	ask(2)
	equal(q:GetAttribute("Pace"), nil, "with a box")
	ask(3)
	equal(q:GetAttribute("Pace"), "Crouch", "crouching with a box is fine")
	q:SetAttribute("BoxCount", nil)
	ask(1)

	-- A device that never stops sprinting runs out of breath here too.
	ask(2)
	equal(q:GetAttribute("Pace"), "Sprint")
	equal(
		engine:as(nil, function()
			return humanoid.WalkSpeed
		end),
		MoveConfig.Speeds.Sprint
	)
	local ran = 0
	while q:GetAttribute("Pace") == "Sprint" and ran < 20 do
		root(q).AssemblyLinearVelocity = v(0, 0, -18)
		engine:run(0.5)
		ran += 0.5
	end
	near(ran, MoveConfig.SprintSeconds + MoveConfig.Slack, 1.2, "seconds of breath")
	equal(
		engine:as(nil, function()
			return humanoid.WalkSpeed
		end),
		MoveConfig.Speeds.Walk
	)
	ask(2)
	equal(q:GetAttribute("Pace"), nil, "not at once again")
	root(q).AssemblyLinearVelocity = v(0, 0, 0)
	engine:run(MoveConfig.RecoverSeconds)
	ask(2)
	equal(q:GetAttribute("Pace"), "Sprint", "after a rest")
	command(engine, q, "Down")
	equal(q:GetAttribute("Pace"), nil, "down")
	ask(2)
	equal(q:GetAttribute("Pace"), nil, "while down")
	assert(p:GetAttribute("Pace") == nil, "the other player")
	Play.assertClean(engine)
end)

case("breath: a line shows it while it is not full, it can be heard, and it comes back", function()
	local rider = begin(nil, { hears = true })
	local engine, p = rider.engine, rider.player
	local line = gui(p, "HUD").Breath
	goTo(rider, STORE)
	rider.ride(0.5)
	equal(line.Visible, false, "full")
	rider.key("LeftShift")
	local ran, way = 0, 18
	repeat -- to and fro
		rider.ride(0.5, { walk = way })
		ran, way = ran + 0.5, -way
	until p:GetAttribute("Pace") ~= "Sprint" or ran > 12
	near(ran, MoveConfig.SprintSeconds, 0.6, "seconds of breath")
	equal(line.Visible, true)
	assert(line.Fill.Size.X.Scale < 0.1, `{line.Fill.Size.X.Scale} left`)
	equal(p:GetAttribute("Pace"), nil, "out of breath")
	local loud = 0
	for _, sound in engine.game:GetDescendants() do
		if sound.ClassName == "Sound" and sound.Name == "Winded" then
			loud = math.max(loud, sound.Volume)
		end
	end
	assert(loud > 0, "it cannot be heard")
	rider.key("LeftShift", true)
	rider.ride(MoveConfig.RecoverSeconds + 1.5)
	equal(line.Visible, false, "full again")
	Play.assertClean(engine)
end)

case("crouch: the eyes and the body go down, and a counter hides a player from the Attendant", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, other = rider.engine, rider.player, rider.players[2]
	goTo(rider, STORE)
	rider.ride(0.5)
	local height = rider.eye().Position.Y
	local chest = engine:as(other, function()
		return limb(p, "UpperTorso").CFrame.Position.Y
	end)
	rider.key("LeftControl")
	rider.ride(1)
	near(height - rider.eye().Position.Y, MoveConfig.CrouchEyes, 0.05)
	local low = engine:as(other, function()
		return limb(p, "UpperTorso").CFrame.Position.Y
	end)
	assert(chest - low > 0.5, `others see the chest {chest - low} studs lower`)
	-- The own chest does not come into the own view for that.
	local away = nearestToMiddle(rider)
	assert(away > 0.9, `something is {away} from the middle`)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the flashlight

local function lamps(engine, viewer): { any }
	return engine:as(viewer, function()
		local found = {}
		for _, light in engine.workspace:GetDescendants() do
			if light.ClassName == "SpotLight" and light.Parent.Name == "Lamp" then
				table.insert(found, light)
			end
		end
		return found
	end)
end

case("flashlight: on and off, for everybody, and the server only takes a yes or a no", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, q = rider.engine, rider.player, rider.players[2]
	goTo(rider, STORE)
	rider.key("F")
	engine:run(0.6)
	equal(p:GetAttribute("Flashlight"), true)
	rider.key("F")
	engine:run(0.6)
	equal(p:GetAttribute("Flashlight"), nil)
	for _, nonsense in { 1, "true", {} } do
		Play.send(engine, q, "Flashlight", nonsense)
		engine:run(0.5)
		equal(q:GetAttribute("Flashlight"), nil, tostring(nonsense))
	end
	Play.send(engine, q, "Flashlight", true)
	engine:run(0.5)
	equal(q:GetAttribute("Flashlight"), true)
	-- Nobody holds it any more.
	command(engine, q, "Down")
	equal(q:GetAttribute("Flashlight"), nil, "down")
	Play.send(engine, q, "Flashlight", true)
	engine:run(0.3)
	equal(q:GetAttribute("Flashlight"), nil, "while down")
	rider.key("F")
	engine:run(0.6)
	local spot = tagged(engine, "HidingSpot")[1]
	place(p, spot.Position.X + 2, spot.Position.Z + 2)
	trigger(engine, spot, p)
	engine:run(0.5)
	equal(p:GetAttribute("Flashlight"), nil, "hidden")
	equal(#lamps(engine, p), 0, "and nothing of it is left")
	Play.assertClean(engine)
end)

case(
	"flashlight: a closed hand holds it, in the colour of the hand it stands for, and only while it does",
	function()
		local rider = begin({ "Casey", "Robin" })
		local engine, p, q = rider.engine, rider.player, rider.players[2]
		goTo(rider, STORE)
		place(q, STORE[1] + 6, STORE[2])
		limb(p, "LeftHand").Color = roblox.Color3.fromRGB(120, 80, 60)
		local function fists(): { any }
			local found = {}
			for _, item in engine.workspace:GetDescendants() do
				if item.Name == "Fist" then
					table.insert(found, item)
				end
			end
			return found
		end
		rider.ride(0.5)
		equal(#fists(), 0)
		rider.key("F")
		Play.send(engine, q, "Flashlight", true)
		rider.ride(1)
		equal(#fists(), 4, "one for each flashlight, on both devices")
		equal(clearness(rider, p, "LeftHand"), 1, "the own hand would be in it")
		equal(clearness(rider, p, "RightHand"), 0)
		engine:as(p, function()
			equal(limb(q, "LeftHand").LocalTransparencyModifier, 1, "the hand of the other one")
		end)
		-- It is where the hand is, joined to the arm, and around the flashlight.
		local own, least = nil, math.huge
		for _, fist in fists() do
			local gap = (fist:GetChildren()[1].CFrame.Position - limb(p, "LeftHand").CFrame.Position).Magnitude
			if gap < least then
				own, least = fist, gap
			end
		end
		assert(least < 0.8, `{least} studs from the hand`)
		local arm, joined = limb(p, "LeftLowerArm").CFrame.Position, math.huge
		for _, finger in own:GetChildren() do
			equal(finger.Color, limb(p, "LeftHand").Color)
			equal(finger.CanCollide or finger.CanQuery or finger.CanTouch, false)
			joined = math.min(joined, (finger.CFrame.Position - arm).Magnitude - finger.Size.Magnitude / 2)
		end
		assert(joined < 0.6, `{joined} studs from the arm`)
		-- With both hands full, the flashlight is on the chest and the avatar's own hands carry.
		p:SetAttribute("BoxCount", 3)
		rider.ride(1)
		equal(#fists(), 2, "with a box")
		equal(clearness(rider, p, "LeftHand"), 0)
		p:SetAttribute("BoxCount", nil)
		rider.ride(1)
		equal(#fists(), 4)
		-- Off: every hand is back.
		rider.key("F")
		Play.send(engine, q, "Flashlight", false)
		rider.ride(1)
		equal(#fists(), 0)
		equal(clearness(rider, p, "LeftHand"), 0)
		engine:as(p, function()
			equal(limb(q, "LeftHand").LocalTransparencyModifier, 0)
		end)
		Play.assertClean(engine)
	end
)

case("flashlight: glows up and down, and cannot be made to flash", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	goTo(rider, STORE)
	local function brightness(): number
		local all = 0
		for _, light in lamps(engine, p) do
			all += light.Brightness
		end
		return all
	end
	local last, turns, isRising = 0, 0, true
	-- Someone who presses the key ten times a second.
	for i = 1, 3 * FPS do
		if i % 3 == 0 then
			rider.key("F")
		end
		rider.ride(1 / FPS)
		local now = brightness()
		assert(math.abs(now - last) < 1.2, `{last} to {now} in one frame`)
		if math.abs(now - last) > 0.2 and (now > last) ~= isRising then
			isRising = now > last
			turns += 1
		end
		last = now
	end
	-- Three flashes a second are what nobody may ever see: a flash is up and down.
	assert(turns / 2 / 3 < 3, `{turns / 2 / 3} flashes a second`)
	assert(turns > 0, "it did nothing")
	Play.assertClean(engine)
end)

case("flashlight: lights what the player looks at, follows smoothly, and leaves no wall white", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local function main()
		for _, light in lamps(engine, p) do
			if light.Shadows then
				return light
			end
		end
		return error("no light with shadows")
	end
	rider.at(STORE[1], STORE[2], STORE[3])
	rider.key("F")
	rider.ride(1)
	local far = main().Brightness
	-- What the player looks at is inside the bright part, near and far, and also while walking.
	local function offset(): number
		local eye, beam = rider.eye(), main().Parent.CFrame
		local hit = engine:as(p, function()
			return engine.workspace:Raycast(eye.Position, eye.LookVector * 60, SOLID)
		end)
		local target = if hit then hit.Position else eye.Position + eye.LookVector * 40
		return math.deg(math.acos(math.clamp((target - beam.Position).Unit:Dot(beam.LookVector), -1, 1)))
	end
	for _, spot in { STORE, { 3, -3.4, 0 }, { -14, -3.4, 0 }, { 0, 60, 180 } } do
		rider.at(spot[1], spot[2], spot[3])
		rider.ride(0.6)
		local off = offset()
		assert(off < 0.35 * FlashlightConfig.Own[1].Angle, `{off} degrees beside it at {spot[1]}, {spot[2]}`)
	end
	-- Behind the eyes when they turn quickly, but never far, and there soon.
	goTo(rider, STORE)
	rider.ride(0.5, { turn = 240 }, function()
		local behind = angle(main().Parent.CFrame.Rotation, rider.eye().Rotation)
		assert(behind < 30, `{behind} degrees behind`)
	end)
	rider.ride(0.5)
	assert(offset() < 8, "it does not arrive")
	-- Up close there is less of it.
	rider.at(3, -6.5, 0)
	rider.ride(1.2)
	assert(main().Brightness < 0.65 * far, `{main().Brightness} up close, {far} in the open`)
	Play.assertClean(engine)
end)

case("flashlight: no more shadows than a phone can bear, also when the whole crew has one on", function()
	local rider = begin({ "Casey", "Robin", "Sam", "Alex" })
	local engine, p = rider.engine, rider.player
	for i, player in rider.players do
		place(player, -14 + 3 * i, 14)
		Play.send(engine, player, "Flashlight", true)
	end
	rider.look(-90, 0)
	engine:run(1)
	local function counted(): (number, number)
		return engine:as(p, function()
			local shadows, lit = 0, 0
			for _, light in engine.workspace:GetDescendants() do
				if light:IsA("Light") and light.Enabled and light.Brightness > 0 then
					lit += 1
					shadows += if light.Shadows then 1 else 0
				end
			end
			return shadows, lit
		end)
	end
	-- The test world is one for all four devices, so it holds what each of them made.
	local own, others = #FlashlightConfig.Own, 3 * #FlashlightConfig.Others
	equal(#lamps(engine, p), 4 * (own + others), "all four")
	local shadows, lit = counted()
	assert(shadows - 3 <= 4, `{shadows - 3} lights with shadows`)
	local each = lit - 3 * (own + others)
	assert(each <= 36, `{each} lights`)
	choose(rider, "Effects", 2)
	rider.ride(0.5)
	local dark = 0
	for _, light in lamps(engine, p) do
		dark += if light.Shadows then 1 else 0
	end
	equal(dark, 3, "with fewer effects: only the three others keep theirs")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- things that move

case("doors: swing in small steps to where the server has them, and are solid before and after", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local swung = 0
	for _, door in tagged(engine, "Door") do
		if not door:GetAttribute("OpenAngle") then
			continue
		end
		swung += 1
		rider.at(door.CFrame.X, door.CFrame.Z + 4, 0)
		local shut = door.CFrame
		for _, isOpen in { true, false } do
			local last, most, frames = rider.engine:as(p, function()
				return door.CFrame
			end), 0, 0
			equal(door.CanCollide, true)
			engine.animate = function()
				local now = engine:as(p, function()
					return door.CFrame
				end)
				local turned = angle(last, now)
				most = math.max(most, turned)
				frames += if turned > 0.5 then 1 else 0
				last = now
			end
			trigger(engine, door, p)
			equal(door:GetAttribute("IsOpen"), isOpen)
			equal(door.CanCollide, false, "solid while it swings")
			rider.ride(DoorConfig.Seconds + 1)
			engine.animate = nil
			assert(most < 25, `{door.Name} turns {most} degrees in one frame`)
			assert(frames >= 6, `{door.Name} is there after {frames} frames`)
			equal(door.CanCollide, true)
			local there = engine:as(nil, function()
				return door.CFrame
			end)
			near(angle(there, last), 0, 0.2, "where the server has it")
			near((there.Position - last.Position).Magnitude, 0, 0.02)
			equal(angle(shut, there) > 45, isOpen)
		end
	end
	equal(swung, 4)
	Play.assertClean(engine)
end)

case("box: is lifted into the arms, and others see it higher than who carries it", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, other = rider.engine, rider.player, rider.players[2]
	rider.at(-26.5, -23.5, 90)
	trigger(engine, tagged(engine, "SupplyCrate")[1], p)
	local function height(viewer): number
		return engine:as(viewer, function()
			return limb(p, "StockBox"):FindFirstChildOfClass("Weld").C0.Position.Y
		end)
	end
	local first = height(p)
	rider.ride(0.8)
	assert(height(p) > first + 0.2, `from {first} to {height(p)}`)
	assert(height(other) > height(p) + 0.2, "for others it is at the chest")
	-- It does not float: a hand on each side, near the top, where its owner can see them.
	engine:as(p, function()
		local box, eye = limb(p, "StockBox"), rider.eye()
		for _, name in { "LeftHand", "RightHand" } do
			local hand = limb(p, name)
			local at = box.CFrame:PointToObjectSpace(hand.CFrame.Position)
			near(math.abs(at.X), box.Size.X / 2, 0.2, `{name}, beside the box`)
			assert(math.abs(at.Y) < box.Size.Y / 2 + 0.1 and math.abs(at.Z) < box.Size.Z / 2, `{name}: {at}`)
			local seen = eye:PointToObjectSpace(hand.CFrame * v(0, 0, -hand.Size.Z / 2))
			assert(seen.Y / -seen.Z > -math.tan(math.rad(35)) - 0.15, `{name} is below the picture`)
		end
	end)
	Play.assertClean(engine)
end)

case("pages: come to the hand before they are read, and at once for players who want less motion", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local prompts = engine.game:GetService("ProximityPromptService")
	local function newPage(x: number, z: number)
		local part = engine.create("Part")
		part.Name, part.Size, part.Anchored = "Page", v(0.95, 0.04, 1.25), true
		part.CFrame = cf(x, 3, z)
		local prompt = engine.create("ProximityPrompt")
		prompt:SetAttribute("Kind", "Page")
		prompt.Parent = part
		part.Parent = engine.workspace
		return part, prompt
	end
	local function flying()
		return engine:as(p, function()
			return engine.workspace.CurrentCamera:FindFirstChild("Page")
		end)
	end
	goTo(rider, STORE)
	local part, prompt = newPage(STORE[1] + 4, STORE[2] + 1)
	local from = part.CFrame.Position
	engine.signal(prompts, "PromptTriggered"):fire(nil, prompt, p)
	engine:run(0) -- the device knows before the server has answered
	part:Destroy()
	Play.remote(engine, "PageOpen"):FireClient(p, "ShiftNotes")
	rider.ride(0.1)
	equal(gui(p, "Page").Enabled, false, "still on its way")
	local sheet = assert(flying(), "no page in the air")
	assert((sheet.CFrame.Position - from).Magnitude < 1.5, "it starts where it lay")
	rider.ride(0.25)
	local away = rider.eye():PointToObjectSpace(flying().CFrame.Position)
	assert(away.Z < -1 and away.Magnitude < 2.6, `{away} from the eyes`)
	local hand = rider.eye():PointToObjectSpace(engine:as(p, function()
		return limb(p, "RightHand").CFrame.Position
	end))
	assert(hand.Y / -hand.Z < -0.45, `the hand is in front of the page: {hand}`)
	assert((hand - away).Magnitude < 1.3, `the hand is somewhere else: {hand}, {away}`)
	rider.ride(0.2)
	equal(gui(p, "Page").Enabled, true)
	equal(flying(), nil, "nothing is left of it")
	press(engine, item(p, "Page", "Close"))
	engine:run(0.4)

	calm(rider)
	part, prompt = newPage(STORE[1] + 4, STORE[2] + 1)
	engine.signal(prompts, "PromptTriggered"):fire(nil, prompt, p)
	engine:run(0) -- the device knows before the server has answered
	part:Destroy()
	Play.remote(engine, "PageOpen"):FireClient(p, "ShiftNotes")
	rider.ride(0.1)
	equal(gui(p, "Page").Enabled, true, "at once")
	Play.assertClean(engine)
end)

case("shelves and the generator: items slide in one by one, and the switch follows the power", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local shelf = tagged(engine, "Shelf")[1]
	rider.at(shelf.Position.X + 5, shelf.Position.Z, 90)
	shelf:SetAttribute("Stock", 0)
	rider.ride(0.4)
	local function there(): (number, number)
		local seen, out = 0, 0
		for _, object in shelf:GetChildren() do
			if object.Name == "StockItem" and object.Transparency == 0 then
				seen += 1
				out = math.max(out, math.abs(object.CFrame.Position.X - shelf.CFrame.Position.X))
			end
		end
		return seen, out
	end
	equal((there()), 0)
	shelf:SetAttribute("Stock", 4)
	rider.ride(0.07)
	local few, far = there()
	assert(few >= 1 and few < 4, `{few} at once`)
	rider.ride(0.8)
	local all, home = there()
	equal(all, 4)
	assert(far > home + 0.2, `from {far} to {home}`)
	shelf:SetAttribute("Stock", 3)
	rider.ride(0.05)
	equal((there()), 3, "one that is taken goes at once")

	local generator = tagged(engine, "Generator")[1]
	local function lever(): number
		local most = -math.huge
		local knob
		for _, object in generator:GetChildren() do
			if object.Name == "Switch" and object.Size.X > most and object.Size.Z > 0.15 then
				knob = object
			end
		end
		return generator.CFrame:PointToObjectSpace(knob.CFrame.Position).X
	end
	rider.ride(0.5)
	local run = lever()
	command(engine, p, "Event:Blackout")
	rider.ride(6)
	local off = lever()
	assert(math.abs(run - off) > 0.3, `the switch stays: {run}, {off}`)
	place(p, 8, -20)
	trigger(engine, generator, p)
	rider.ride(1)
	near(lever(), run, 0.02, "back at RUN")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the mouse, fingers, and what is in the way

case("mouse: turns the view while working, and is free wherever there is something to click", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local input = engine.game:GetService("UserInputService")
	local function isFree(): boolean
		local release = gui(p, "Cursor").Release
		equal(input.MouseIconEnabled, release.Visible, "the arrow shows when it can be used")
		equal(gui(p, "Reticle").Enabled, not release.Visible, "and the dot when it cannot")
		return release.Visible
	end
	equal(gui(p, "Cursor").Release.Modal, true, "how Roblox is told")
	equal(isFree(), false, "at work")
	for _, name in { "Handbook", "Options" } do
		press(engine, item(p, "Dock", name))
		equal(isFree(), true, name)
		press(engine, item(p, name, "Close"))
		equal(isFree(), false, `{name} closed`)
	end
	place(p, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], p)
	equal(isFree(), true, "at the register")
	press(engine, item(p, "Register", "Leave"))
	equal(isFree(), false)
	rider.key("Tab")
	engine:run(0.1)
	equal(isFree(), true, "with Tab")
	assert(item(p, "Dock", "Mouse").Text:find("Tab", 1, true))
	rider.key("Tab")
	engine:run(0.1)
	equal(isFree(), false)
	Play.assertClean(engine)
end)

case("keys: the corner says what they do until they were used, and the Handbook always", function()
	local rider = begin()
	local engine, p = rider.engine, rider.player
	local hints = gui(p, "KeyHints")
	local function shown(): string
		local names = {}
		for _, name in { "Run", "Crouch", "Light" } do
			local row = hints.Column:FindFirstChild(name)
			if hints.Enabled and row.Visible then
				table.insert(names, `{row.Key.Text} {row.Text.Text}`)
			end
		end
		return table.concat(names, ", ")
	end
	engine:run(6) -- the name of the night goes
	equal(shown(), "Shift Run, Ctrl Crouch, F Flashlight")
	goTo(rider, STORE)
	rider.key("LeftShift")
	rider.ride(0.5, { walk = 18 })
	rider.key("LeftShift", true)
	equal(shown(), "Ctrl Crouch, F Flashlight")
	local input = engine.game:GetService("UserInputService")
	input.PreferredInput = Enum.PreferredInput.Gamepad
	engine:run(0.1)
	equal(shown(), "B Crouch, Up Flashlight")
	input.PreferredInput = Enum.PreferredInput.Touch
	engine:run(0.1)
	equal(shown(), "", "there are buttons")
	for name, word in { Touch = "round buttons", Gamepad = "left stick", KeyboardAndMouse = "Shift" } do
		input.PreferredInput = Enum.PreferredInput[name]
		engine:run(0.1)
		local said = false
		for _, label in item(p, "Handbook", "Pages"):GetChildren() do
			said = said or (label.ClassName == "TextLabel" and label.Text:find(word, 1, true) ~= nil)
		end
		assert(said, `the Handbook does not say "{word}"`)
	end
	press(engine, item(p, "Dock", "Options"))
	equal(shown(), "", "under a window")
	press(engine, item(p, "Options", "Close"))
	engine:run(80)
	equal(shown(), "", "not for ever")
	Play.assertClean(engine)
end)

case("call-outs: with a number, without letting go of the view", function()
	local rider = begin({ "Casey", "Robin" })
	local engine, p, other = rider.engine, rider.player, rider.players[2]
	rider.key("Three")
	engine:run(0.2)
	assert(not Play.notices(other):find("On my way", 1, true), "the list is not open")
	rider.key("Q")
	engine:run(0.3)
	equal(gui(p, "CallOuts").Enabled, true)
	equal(gui(p, "Cursor").Release.Visible, false, "the view still turns")
	equal(item(p, "CallOuts", "Call3").Key.Visible, true)
	rider.key("Three")
	engine:run(0.3)
	equal(gui(p, "CallOuts").Enabled, false)
	assert(Play.notices(other):find("Casey: On my way", 1, true), Play.notices(other))
	Play.assertClean(engine)
end)

case("fingers: buttons to run, crouch and light, only on a touch screen and only at work", function()
	local rider = begin(nil, { screen = { 844, 390 } })
	local engine, p = rider.engine, rider.player
	local input = engine.game:GetService("UserInputService")
	local touch = gui(p, "Touch")
	equal(touch.Enabled, false, "with a keyboard")
	input.PreferredInput = Enum.PreferredInput.Touch
	engine:run(0.1)
	equal(touch.Enabled, false, "while the name of the night is shown")
	engine:run(6)
	equal(touch.Enabled, true)
	goTo(rider, STORE)
	press(engine, item(p, "Touch", "Run"))
	rider.ride(0.6, { walk = 18 })
	equal(p:GetAttribute("Pace"), "Sprint")
	equal(item(p, "Touch", "Run"):GetAttribute("Kind"), "Selected", "it shows that it is on")
	press(engine, item(p, "Touch", "Crouch"))
	rider.ride(0.4)
	equal(p:GetAttribute("Pace"), "Crouch", "one takes the place of the other")
	press(engine, item(p, "Touch", "Crouch"))
	rider.ride(0.4)
	equal(p:GetAttribute("Pace"), nil)
	press(engine, item(p, "Touch", "Light"))
	rider.ride(0.4)
	equal(p:GetAttribute("Flashlight"), true)
	p:SetAttribute("BoxCount", 3)
	engine:run(0.2)
	equal(item(p, "Touch", "Run").Interactable, false, "nobody runs with a box")
	p:SetAttribute("BoxCount", nil)
	press(engine, item(p, "Dock", "Handbook"))
	equal(touch.Enabled, false, "under a window")
	press(engine, item(p, "Handbook", "Close"))
	equal(touch.Enabled, true)
	Play.assertClean(engine)
end)

case("the interface leaves the view free: little of the screen, and nothing in the middle", function()
	for _, device in { Layout.Devices.Desktop, Layout.Devices.Tablet, Layout.Devices.SmallPhone } do
		local rider = begin()
		local engine, p = rider.engine, rider.player
		engine.insets = Layout.insets(device)
		engine.game:GetService("UserInputService").PreferredInput = Layout.input(device)
		engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(device.width, device.height)
		engine:run(25) -- past the start, when more is said
		for _, notice in Play.gui(p, "Notices").List:GetChildren() do
			if notice.Name == "Notice" then
				notice:Destroy()
			end
		end
		p:SetAttribute("BoxCount", 6)
		engine:run(0.3)
		if gui(p, "Debug") then
			gui(p, "Debug").Enabled = false
		end
		local screens = Layout.screens(p.PlayerGui, device)
		-- A grid of points over the screen: which of them have something drawn over them?
		local covered, all, w, h = 0, 0, device.width, device.height
		local middle = {}
		for gx = 0.5, 95.5 do
			for gy = 0.5, 53.5 do
				local x, y = gx / 96 * w, gy / 54 * h
				all += 1
				for _, screen in screens do
					local isHit = false
					for _, one in screen.items do
						local rect = one.rect
						if
							one.object.BackgroundTransparency < 0.9
							and x >= rect.x
							and x <= rect.x + rect.w
							and y >= rect.y
							and y <= rect.y + rect.h
						then
							isHit = true
							local dx, dy = (x - w / 2) / h, (y - h / 2) / h
							if dx * dx + dy * dy < 0.18 * 0.18 and screen.gui.Name ~= "Reticle" then
								middle[one.object:GetFullName()] = true
							end
						end
					end
					if isHit then
						covered += 1
						break
					end
				end
			end
		end
		local share = covered / all
		local most = if device.width > 1500 then 0.05 elseif device.width > 900 then 0.09 else 0.16
		assert(share < most, `{device.width} by {device.height}: {share * 100}% of the view is covered`)
		equal(next(middle), nil, "in the middle of the view")
		Play.assertClean(engine)
	end
end)

---------------------------------------------------------------- sound

case("sound: rooms answer differently, and outside hardly at all", function()
	local rider = begin(nil, { hears = true })
	local engine, p = rider.engine, rider.player
	local function echo(): (number, number)
		local level, decay = 0, 0
		engine:as(p, function()
			for _, effect in engine.game:GetDescendants() do
				if effect.ClassName == "ReverbSoundEffect" then
					level, decay = effect.WetLevel, effect.DecayTime
				end
			end
		end)
		return level, decay
	end
	local levels = {}
	for name, spot in { Store = { -14, 14 }, Backroom = { 3, -17 }, Outside = { 0, 90 } } do
		rider.at(spot[1], spot[2], 0)
		engine:run(4)
		levels[name] = { echo() }
	end
	assert(
		levels.Outside[1] < levels.Store[1] - 3,
		`outside {levels.Outside[1]}, in the shop {levels.Store[1]}`
	)
	assert(
		levels.Backroom[1] ~= levels.Store[1] or levels.Backroom[2] ~= levels.Store[2],
		"two rooms, one sound"
	)
	Play.assertClean(engine)
end)

case("sound: steps follow the pace: more and louder in a sprint, hardly heard when crouched", function()
	local rider = begin(nil, { hears = true })
	local engine, p = rider.engine, rider.player
	local function steps(key: string?, speed: number): (number, number)
		goTo(rider, STORE)
		if key then
			rider.key(key)
		end
		rider.ride(0.6, { walk = speed })
		local from, count, loud = engine.time, 0, 0
		rider.ride(1.4, { walk = speed })
		for _, start in engine.heard do
			if start.at >= from and start.owner == p and start.file:find("^Step") then
				count += 1
				loud += start.volume
			end
		end
		if key then
			rider.key(key, true)
		end
		rider.ride(1)
		assert(count > 1, `{count} steps at {speed}`)
		return count, loud / count
	end
	local walked, plain = steps(nil, 14)
	local ran, strong = steps("LeftShift", 18)
	local sneaked, soft = steps("LeftControl", 7)
	assert(ran >= walked and sneaked <= walked, `{sneaked}, {walked} and {ran} steps`)
	assert(strong > 1.1 * plain and soft < 0.5 * plain, `{soft}, {plain} and {strong}`)
	Play.assertClean(engine)
end)

Check.finish()
