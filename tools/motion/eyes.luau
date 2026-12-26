--[[
	Films the game through a player's eyes: runs the real server and client, moves the player and writes what their
	camera sees, so that tools/motion/look.js can draw it. This is how the first-person view is judged without Studio.
	Run: lune run tools/motion/eyes OUT.json SCENE [SCENE ...]    (no scene: lists them)

	The map is drawn as its plain blocks. The body is the standard blocky one, the largest that is usual, so arms that
	do not get in the way here never do. Roblox's own walk animation is played by a simple stand-in.

	SCENES=file.luau  more scenes, from a file that returns a function (key) -> scenes: tools/trailer has some
	FPS=24            frames a second, if not 30
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Play = require("../../tests/play")

local v, cf = roblox.Vector3.new, roblox.CFrame.new
local FPS = tonumber(process.env.FPS or "30") :: number
local SEEN = 90 -- studs
local COLORS = { -- of a body, by the part's name
	Hand = { 0.78, 0.6, 0.48 },
	Finger = { 0.78, 0.6, 0.48 },
	Head = { 0.78, 0.6, 0.48 },
	LowerArm = { 0.78, 0.6, 0.48 },
	UpperArm = { 0.5, 0.16, 0.14 },
	UpperTorso = { 0.5, 0.16, 0.14 },
	LowerTorso = { 0.16, 0.18, 0.24 },
	UpperLeg = { 0.16, 0.18, 0.24 },
	LowerLeg = { 0.16, 0.18, 0.24 },
	Foot = { 0.09, 0.09, 0.1 },
}

--[[
	A scene is a list of moments, one after another: { seconds, what the player does meanwhile }
	  walk    studs a second, forward; side: to the right
	  turn    degrees a second, to the left. tilt: degrees a second, up
	  look    { yaw, pitch } to look there at once
	  at      { x, z } to be there at once
	  run     a function, once at the beginning of the moment
]]
local function key(name: string)
	return function(film)
		film.press(name)
	end
end
local STORE = { at = { -14, 14 }, look = { -90, -3 } }
local Scenes: { [string]: any } = {
	Walk = { { 0.4, STORE }, { 2, { walk = 14 } }, { 0.8, {} } },
	Down = { { 0.4, { at = { 6, 6 }, look = { 0, -62 } } }, { 1.2, { walk = 14 } }, { 0.4, {} } },
	Sprint = { { 0.3, STORE }, { 1.6, { walk = 18, run = key("LeftShift") } }, { 0.8, {} } },
	Crouch = { { 0.4, STORE }, { 1, { run = key("LeftControl") } }, { 1, { walk = 7 } } },
	Light = {
		{ 0.5, STORE },
		{ 1, { run = key("F") } },
		{ 1, { turn = 120 } },
		{ 0.6, {} },
		{ 1.4, { walk = 14 } },
	},
	LightDown = {
		{ 0.5, { at = { 6, 0 }, look = { 0, -50 } } },
		{ 1, { run = key("F") } },
		{ 0.8, { tilt = 100 } },
	},
	Box = {
		{ 0.4, { at = { -26.5, -23.5 }, look = { 90, -14 } } },
		{
			0.7,
			{
				run = function(film)
					film.hold("SupplyCrate")
				end,
			},
		},
		{
			1.2,
			{
				run = function(film)
					film.done("SupplyCrate")
				end,
			},
		},
		{ 0.6, { turn = -300, tilt = 18 } },
		{ 1.2, { walk = 14 } },
	},
	Door = {
		{ 0.4, { at = { 3, -4 }, look = { 0, -4 } } },
		{
			1.4,
			{
				run = function(film)
					film.use("Door", v(3, 5, -8))
				end,
			},
		},
		{ 0.8, { walk = 10 } },
	},
	Generator = {
		{ 0.4, { at = { 13, -17.2 }, look = { 0, -14 } } },
		{
			2,
			{
				run = function(film)
					film.hold("Generator")
				end,
			},
		},
	},
	Register = {
		{ 0.4, { at = { 26, 8 }, look = { 90, -12 } } },
		{
			2,
			{
				run = function(film)
					film.done("Register")
				end,
			},
		},
	},
	Page = { -- pinned to a wall, on the first night
		{ 0.5, { at = { 32.5, -3.4 }, look = { 0, 1 } } },
		{
			0.42,
			{
				run = function(film)
					film.use("Page")
				end,
			},
		},
	},
	Coffee = { -- pours a cup and takes a slice, for the guest on the stool
		{
			20,
			{
				at = { 14, -6 },
				look = { 180, -8 },
				run = function(film)
					film.send("DebugRun", "Coffee:Next")
					film.done("CoffeeMachine")
				end,
			},
		},
		{
			1.5,
			{
				at = { 17, -6 },
				look = { 180, -16 },
				run = function(film)
					film.done("CoffeeMachine")
				end,
			},
		},
		{
			1.5,
			{
				at = { 11.5, -6 },
				look = { 180, -16 },
				run = function(film)
					film.done("PieStand")
				end,
			},
		},
		{ 1, { at = { 14, -6 }, look = { 180, -8 } } },
		{
			12,
			{
				run = function(film)
					film.guest()
				end,
			},
		},
	},
	Motel = { -- a guest asks for a room, gets the key, goes in, and later the bed is made
		{
			30,
			{
				at = { -55, 1 },
				look = { 200, -6 },
				run = function(film)
					film.send("DebugRun", "Motel:Next")
				end,
			},
		},
		{ 0.5, { look = { 0, -2 } } },
		{
			1.5,
			{
				run = function(film)
					film.key()
				end,
			},
		},
		{ 1, { look = { 210, -14 } } },
		{
			1.5,
			{
				run = function(film)
					film.done("MotelDesk")
				end,
			},
		},
		{ 1, { look = { 0, -2 } } }, -- the board says where it is
		{
			12,
			{
				run = function(film)
					film.watchRoom()
				end,
			},
		},
		{
			1.5,
			{
				at = { -68.4, 15.8 },
				look = { 0, -10 },
				run = function(film)
					film.done("LinenCart")
				end,
			},
		},
	},
	Hide = {
		{ 0.4, { at = { 4, -16.5 }, look = { 0, 0 } } },
		{
			1.4,
			{
				run = function(film)
					film.done("HidingSpot", v(4, 4, -14))
				end,
			},
		},
	},
}

if process.env.SCENES then
	local source = fs.readFile(process.env.SCENES)
	for name, scene in require("@lune/luau").load(source)()(key) do
		Scenes[name] = scene
	end
end

local args = process.args
if #args < 2 then
	local names = {}
	for name in Scenes do
		table.insert(names, name)
	end
	table.sort(names)
	print(table.concat(names, " "))
	process.exit(0)
end

-- What belongs to the map and is still not always the same.
local function moves(part): boolean
	return part:HasTag("Door") or part:HasTag("RoomDoor") or part:HasTag("RoomDark")
end

-- What an avatar's own walk looks like, roughly.
local function animate(model, distance: number, speed: number)
	local much = math.clamp(speed / 16, 0, 1.2)
	local swing, lift = math.sin(distance * 0.62) * much, math.cos(distance * 0.62) * much
	local turns = {
		LeftHip = swing * 0.85,
		RightHip = -swing * 0.85,
		LeftKnee = -0.2 * much - math.max(lift, 0) * 1.3,
		RightKnee = -0.2 * much - math.max(-lift, 0) * 1.3,
		LeftShoulder = -swing * 0.7,
		RightShoulder = swing * 0.7,
		LeftElbow = 0.35 * much,
		RightElbow = 0.35 * much,
	}
	for _, joint in model:GetDescendants() do
		if joint.ClassName == "Motor6D" then
			joint.Transform = roblox.CFrame.Angles(turns[joint.Name] or 0, 0, 0)
		end
	end
end

local function shapeOf(part): string
	if part:FindFirstChildOfClass("SpecialMesh") then
		return "Ball"
	elseif part.ClassName == "Part" and part.Shape == roblox.Enum.PartType.Cylinder then
		return "Rod"
	elseif part.ClassName == "Part" and part.Shape == roblox.Enum.PartType.Ball then
		return "Ball"
	elseif part.ClassName == "WedgePart" then
		return "Wedge"
	end
	return if part.Name == "Head" then "Head" else "Block"
end

local function shoot(name: string)
	local scene = assert(Scenes[name], `No scene "{name}"`)
	local engine, players = Play.boot({ "Casey" }, 1080, nil, function(engine)
		if name == "Page" then
			engine.workspace:SetAttribute("TestNight", 1)
		end
	end)
	local player = players[1]
	engine.draws, engine.freeLook, engine.frame = true, true, 1 / FPS
	local root, humanoid = Play.root(player), player.Character:FindFirstChildOfClass("Humanoid")
	local camera = engine.workspace.CurrentCamera
	local yaw, pitch, distance = 0, 0, 0
	local prompts = engine.game:GetService("ProximityPromptService")
	local input = engine.game:GetService("UserInputService")
	local function near(tag: string, at)
		local best, least = nil, math.huge
		local all = Play.tagged(engine, tag)
		for _, part in engine.workspace:GetDescendants() do
			if part.Name == tag and part:IsA("BasePart") and part:FindFirstChild("ProximityPrompt") then
				table.insert(all, part) -- pages have no tag
			end
		end
		for _, part in all do
			local gap = (part.CFrame.Position - (at or root.CFrame.Position)).Magnitude
			if gap < least then
				best, least = part, gap
			end
		end
		return best
	end
	local film = {
		send = function(...)
			Play.send(engine, player, ...)
		end,
		guest = function() -- goes to whoever waits at the coffee counter, and serves them
			for _, seat in Play.tagged(engine, "CoffeeSeat") do
				if seat:GetAttribute("Wants") then
					root.CFrame = cf(seat.CFrame.Position.X, root.CFrame.Position.Y, -5.4)
						* root.CFrame.Rotation
					engine.signal(seat.ProximityPrompt, "Triggered"):fire(nil, player)
				end
			end
		end,
		key = function() -- takes the one the guest at the motel desk wants
			local wish = Play.tagged(engine, "MotelDesk")[1]:GetAttribute("Wants")
			for _, hook in Play.tagged(engine, "MotelKey") do
				if hook:GetAttribute("Room") == wish then
					engine.signal(hook.ProximityPrompt, "Triggered"):fire(nil, player)
				end
			end
		end,
		watchRoom = function() -- stands outside, in front of the room somebody has taken
			for _, room in Play.tagged(engine, "MotelRoom") do
				if room:GetAttribute("State") == "Taken" then
					root.CFrame = cf(room.CFrame.Position.X + 6, root.CFrame.Position.Y, 16)
					yaw, pitch = 62, -3
				end
			end
		end,
		press = function(code: string)
			engine.signal(input, "InputBegan"):fire(nil, {
				KeyCode = roblox.Enum.KeyCode[code],
				UserInputType = roblox.Enum.UserInputType.Keyboard,
			}, false)
		end,
		hold = function(tag: string, at)
			local prompt = near(tag, at).ProximityPrompt
			engine.signal(prompts, "PromptButtonHoldBegan"):fire(nil, prompt, player)
		end,
		done = function(tag: string, at)
			local prompt = near(tag, at).ProximityPrompt
			engine.signal(prompts, "PromptButtonHoldEnded"):fire(nil, prompt, player)
			engine.signal(prompt, "Triggered"):fire(nil, player)
		end,
		use = function(tag: string, at)
			local prompt = near(tag, at).ProximityPrompt
			engine.signal(prompts, "PromptTriggered"):fire(nil, prompt, player)
			engine.signal(prompt, "Triggered"):fire(nil, player)
		end,
	}

	local parts, index, frames, still = {}, {}, {}, {}
	local function describe(part)
		if index[part] then
			return index[part]
		end
		local color = { part.Color.R, part.Color.G, part.Color.B }
		if part:IsDescendantOf(player.Character) or part.Name == "Finger" then
			for word, other in COLORS do
				if part.Name:find(word) then
					color = other
				end
			end
		end
		table.insert(parts, {
			name = part.Name,
			shape = shapeOf(part),
			color = color,
			glows = part.Material == roblox.Enum.Material.Neon,
			isBody = part:IsDescendantOf(player.Character),
			prop = part:GetAttribute("Prop"),
			propTurn = part:GetAttribute("PropTurn"),
		})
		index[part] = #parts
		return #parts
	end
	local function record(part)
		local clear = 1 - (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
		if clear > 0.97 then
			return nil
		end
		local size = part.Size
		return { describe(part), clear, size.X, size.Y, size.Z, part.CFrame:GetComponents() }
	end

	local isFirst = true
	for _, moment in scene do
		local seconds, act = moment[1], moment[2]
		if act.at then
			root.CFrame = cf(act.at[1], 3.5, act.at[2])
		end
		if act.look then
			yaw, pitch = act.look[1], act.look[2]
		end
		if act.run then
			act.run(film)
		end
		if isFirst then
			engine:run(0.5)
			isFirst = false
		end
		for _ = 1, math.floor(seconds * FPS) do
			yaw += (act.turn or 0) / FPS
			pitch = math.clamp(pitch + (act.tilt or 0) / FPS, -80, 80)
			local facing = roblox.CFrame.Angles(0, math.rad(yaw), 0)
			local isFree = not root.Anchored
			if isFree then
				root.CFrame = cf(root.CFrame.Position) * facing
			end
			local velocity = facing * v(act.side or 0, 0, -(act.walk or 0))
			if velocity.Magnitude > 0 and isFree then
				-- As fast as the game lets them.
				velocity = velocity.Unit * math.min(velocity.Magnitude, humanoid.WalkSpeed)
				root.CFrame += velocity / FPS
			end
			distance += velocity.Magnitude / FPS
			root.AssemblyLinearVelocity = velocity
			humanoid.MoveDirection = if velocity.Magnitude > 0 then velocity.Unit else v(0, 0, 0)
			engine.animate = function()
				animate(player.Character, distance, velocity.Magnitude)
			end
			if camera.CameraType == roblox.Enum.CameraType.Custom then
				local look = facing * roblox.CFrame.Angles(math.rad(pitch), 0, 0)
				camera.CFrame = cf(root.CFrame.Position + v(0, 1.5, 0)) * look
			end
			engine:run(1 / FPS)

			engine.owner = player -- as their own device has it
			local frame, lights = {}, {}
			local eye = camera.CFrame.Position
			for _, part in engine.workspace:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					local isStill = part:IsDescendantOf(engine.workspace.Map) and part.Anchored
					if isStill and still[part] == nil then
						still[part] = true
					end
					local far = (part.CFrame.Position - eye).Magnitude - part.Size.Magnitude / 2
					if far < SEEN and not (isStill and not moves(part)) then
						table.insert(frame, record(part))
					end
				elseif
					part.ClassName == "SpotLight"
					and part.Parent.Name == "Lamp"
					and part.Brightness > 0
				then
					table.insert(lights, {
						angle = part.Angle,
						range = part.Range,
						brightness = part.Brightness,
						shadows = part.Shadows,
						color = { part.Color.R, part.Color.G, part.Color.B },
						at = { part.Parent.CFrame:GetComponents() },
					})
				end
			end
			engine.owner = nil
			table.insert(frames, {
				parts = frame,
				lights = lights,
				eye = { camera.CFrame:GetComponents() },
				view = camera.FieldOfView,
			})
		end
	end
	local map, lamps = {}, {}
	for part in still do
		if not moves(part) then
			table.insert(map, record(part))
		end
		for _, light in part:GetDescendants() do
			if light:IsA("Light") and light.Enabled then
				table.insert(lamps, {
					range = light.Range,
					brightness = light.Brightness,
					color = { light.Color.R, light.Color.G, light.Color.B },
					at = { part.CFrame.X, part.CFrame.Y, part.CFrame.Z },
				})
			end
		end
	end
	assert(#engine.errors == 0, table.concat(engine.errors, "\n"))
	return { name = name, fps = FPS, parts = parts, map = map, lamps = lamps, frames = frames }
end

local film = {}
for i = 2, #args do
	table.insert(film, shoot(args[i]))
end
fs.writeFile(args[1], serde.encode("json", film))
print(`{#film} scenes`)
