--[[
	Films characters: runs the real motion code on bodies and writes where every part is, so that
	tools/motion/render.js can draw it. This is how poses are judged without opening Studio.
	Run: lune run tools/motion/film OUT.json SCENE [SCENE ...]    (no scene: lists them)

	The bodies are the standard blocky ones with the real clothes. Their size is roughly Roblox's.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Engine = require("../../tests/engine")

local v, cf = roblox.Vector3.new, roblox.CFrame.new
local FPS = 30
local LYING_DROP = 2.3 -- see CrewService

-- Along a straight line towards -Z: { seconds, speed } one after another.
local function straight(legs: { { number } })
	return function(t: number)
		local z = 0
		for _, leg in legs do
			local part = math.min(t, leg[1])
			z -= part * leg[2]
			t -= part
			if t <= 0 then
				return cf(0, 0, z), leg[2] > 0
			end
		end
		return cf(0, 0, z), false
	end
end
local function still()
	return cf(0, 0, 0), false
end

--[[
	style, seconds, path(t) -> where the root is and whether the server says "Moving"
	at: { [seconds] = function(set) } things that happen; `set` changes an attribute of the body
]]
local Scenes: { [string]: any } = {}
for _, style in { "Trucker", "Local", "Traveler", "Earl", "Stranger", "Attendant" } do
	local speed = ({ Trucker = 10, Local = 9, Traveler = 11, Earl = 7, Stranger = 8, Attendant = 8 })[style]
	Scenes["Walk" .. style] =
		{ style = style, seconds = 3.4, path = straight({ { 0.5, 0 }, { 2, speed }, { 1, 0 } }) }
	Scenes["Idle" .. style] = { style = style, seconds = 12, path = still }
end
Scenes.Chase = { style = "Attendant", seconds = 2.4, path = straight({ { 0.3, 0 }, { 2, 12.5 }, { 1, 0 } }) }
Scenes.Turn = {
	style = "Local",
	seconds = 2.4,
	path = function(t)
		return if t < 0.5 then cf() else roblox.CFrame.Angles(0, math.rad(150), 0), false
	end,
}
Scenes.Slide = {
	style = "Local",
	seconds = 3,
	path = function(t)
		return cf(0, 0, -9 * t), false
	end,
}
Scenes.Shop = {
	style = "Traveler",
	seconds = 7.5,
	path = still,
	at = {
		[0.4] = function(set)
			set("DoingAt", v(0, 3.4, -2.4))
			set("Doing", "Browse")
		end,
		[2.2] = function(set)
			set("Doing", nil)
			set("DoingAt", nil)
			set("ActAt", v(0.2, 3.4, -2.4))
			set("Act", "Reach")
			set("ActSerial", 1)
		end,
		[2.55] = function(set)
			set("Goods", "Soda,Chips,Milk")
		end,
		[4.4] = function(set)
			set("ActAt", v(0, 3.4, -2.6))
			set("Act", "Put")
			set("ActSerial", 2)
			set("GoodsAt", v(0, 3.4, -2.6))
		end,
		[6] = function(set)
			set("Speech", "My phone lost signal miles ago.")
			set("SpeechSerial", 1)
		end,
	},
}

-- Players. Their own avatar's animation is played here by a simple stand-in, see avatarWalk().
local function corner(t: number)
	-- Straight on for a second, a quarter turn to the left in 0.4 s, and on.
	local speed, turn = 16, math.rad(90)
	local at, yaw = cf(0, 0, 0), 0
	local step = 1 / 60
	for i = 1, math.floor(t / step) do
		local now = i * step
		if now > 1 and now <= 1.4 then
			yaw += turn * step / 0.4
		end
		if now > 0.3 and now < 2.2 then
			at += roblox.CFrame.Angles(0, yaw, 0).LookVector * speed * step
		end
	end
	return cf(at.Position) * roblox.CFrame.Angles(0, yaw, 0), t > 0.3 and t < 2.2
end
local function hop(t: number)
	local up = math.max(0, 7.2 * math.sin(math.pi * math.clamp((t - 0.4) / 0.62, 0, 1)))
	return cf(0, up, 0), false
end
Scenes.PlayerRun = { player = true, style = "Local", seconds = 3, path = corner }
Scenes.PlayerJump = { player = true, style = "Local", seconds = 2, path = hop }
Scenes.PlayerBox = {
	player = true,
	style = "Local",
	seconds = 2.6,
	path = straight({ { 0.6, 0 }, { 1.4, 12 }, { 1, 0 } }),
	at = {
		[0.2] = function(set)
			set("BoxCount", 4)
		end,
	},
}
Scenes.PlayerDown = {
	player = true,
	style = "Local",
	seconds = 2,
	path = function(t) -- as CrewService lays them down
		return if t < 0.3 then cf() else cf(0, -LYING_DROP, 0) * roblox.CFrame.Angles(math.rad(-90), 0, 0),
			false
	end,
	at = {
		[0.3] = function(set)
			set("Downed", 1)
		end,
	},
}
Scenes.PlayerWork = {
	player = true,
	style = "Local",
	seconds = 4,
	path = still,
	at = {
		[0.2] = function(set)
			set("DoingAt", v(0.2, 1.4, -2.2))
			set("Doing", "Revive")
		end,
		[2] = function(set)
			set("Doing", nil)
			set("ActAt", v(0.6, 3.6, -2.4))
			set("Act", "Key")
			set("ActSerial", 1)
		end,
	},
}
-- What an avatar's own run looks like, roughly.
local function avatarWalk(model, distance: number, isMoving: boolean)
	local swing = if isMoving then math.sin(distance * 0.62) else 0
	local lift = if isMoving then math.cos(distance * 0.62) else 0
	local turns = {
		LeftHip = swing * 0.85,
		RightHip = -swing * 0.85,
		LeftKnee = -0.2 - math.max(lift, 0) * 1.3,
		RightKnee = -0.2 - math.max(-lift, 0) * 1.3,
		LeftAnkle = 0.15,
		RightAnkle = 0.15,
		LeftShoulder = -swing * 0.7,
		RightShoulder = swing * 0.7,
		LeftElbow = 0.35,
		RightElbow = 0.35,
	}
	for _, joint in model:GetDescendants() do
		if joint.ClassName == "Motor6D" then
			joint.Transform = roblox.CFrame.Angles(turns[joint.Name] or 0, 0, 0)
		end
	end
end

-- "Pose" and a name from MotionConfig.Poses: a body that holds it.
local MotionConfig = require("../../tests/load")("src/shared/Config/MotionConfig")
for name, pose in MotionConfig.Poses do
	Scenes["Pose" .. name] = {
		style = "Local",
		seconds = 3,
		path = still,
		pose = name,
		thing = if name == "Revive" or name == "SupplyCrate" then v(0.2, 1.2, -2.2) else v(0.4, 3.4, -2.3),
	}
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

math.randomseed(4)
local engine = Engine.new("build/LastStop.rbxl")
local server = engine.game:GetService("ServerScriptService"):FindFirstChild("Server", true)
	or engine.game:GetService("ServerScriptService"):GetChildren()[1]
local viewer = engine.create("Player")
viewer.Name = "Viewer"
viewer.UserId = 1
viewer.Parent = engine.players

local function shot(name: string)
	local scene = assert(Scenes[name], `No scene "{name}"`)
	local Rig = engine:require(server.Customers.Rig)
	engine.globals.task.spawn(Rig.start)
	engine.globals.task.spawn(engine:require(server.Entities.Attendant).start)
	engine:run(1)
	local model = Rig.create(scene.style)
	if scene.style == "Attendant" then
		engine:require(server.Entities.Attendant).dress(model)
	end
	model:SetAttribute("VisitId", scene.visit or 3)
	model.Parent = engine.workspace
	local root = model.HumanoidRootPart
	local height = root.Size.Y / 2 + model.Humanoid.HipHeight
	local client = engine.game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
	local walker
	root.CFrame = scene.path(0) + v(0, height, 0)
	engine.owner = viewer
	local player = nil
	if scene.player then
		player = engine.create("Player")
		player.UserId = 2
		player.Character = model
		walker = engine:require(client.Motion.Person).new(player)
	else
		walker = engine:require(client.Motion.Walker).new(model)
	end
	engine.owner = nil
	local subject = player or model
	local distance, last = 0, root.Position
	engine:run(0.1)

	local parts, index, frames = {}, {}, {}
	local events = scene.at or {}
	local happened = {}
	for i = 0, math.floor(scene.seconds * FPS) do
		local t = i / FPS
		for at, event in events do
			if t >= at and not happened[at] then
				happened[at] = true
				event(function(key, value)
					subject:SetAttribute(key, value)
				end)
			end
		end
		local place, isMoving = scene.path(t)
		model:SetAttribute("Moving", if isMoving then true else nil)
		root.CFrame = place + v(0, height, 0)
		distance += (root.Position - last).Magnitude
		last = root.Position
		if player then
			avatarWalk(model, distance, isMoving)
			model.Humanoid.FloorMaterial = if place.Y > 0.05
				then roblox.Enum.Material.Air
				else roblox.Enum.Material.Concrete
		end
		engine:run(1 / FPS)
		engine.owner = viewer
		if scene.pose and walker.figure then
			local layers = walker.figure.layers
			if not rawget(layers, "set") then
				-- Only this pose: nothing else may start, or end this one.
				layers.set = function() end
				layers.play = function() end
				layers.release = function() end
			end
			layers:hold(scene.pose, scene.thing)
		end
		walker:update(1 / FPS, 1, {})
		engine.owner = nil
		local frame = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				if not index[part] then
					local mesh = part:FindFirstChildOfClass("SpecialMesh")
					local shape = if mesh
						then "Ball"
						elseif
							part.ClassName == "Part" and part.Shape == roblox.Enum.PartType.Cylinder
						then "Rod"
						elseif part.Name == "Head" then "Head"
						else "Block"
					table.insert(parts, {
						name = part.Name,
						shape = shape,
						color = { part.Color.R, part.Color.G, part.Color.B },
						glows = part.Material == roblox.Enum.Material.Neon,
					})
					index[part] = #parts
				end
				if part.Transparency < 1 and part.LocalTransparencyModifier < 1 then
					local size = part.Size
					table.insert(frame, { index[part], size.X, size.Y, size.Z, part.CFrame:GetComponents() })
				end
			end
		end
		table.insert(frames, { parts = frame, root = { root.CFrame:GetComponents() } })
	end
	walker:destroy()
	model:Destroy()
	assert(#engine.errors == 0, table.concat(engine.errors, "\n"))
	return { name = name, fps = FPS, height = height, parts = parts, frames = frames }
end

local film = {}
for i = 2, #args do
	table.insert(film, shot(args[i]))
end
fs.writeFile(args[1], serde.encode("json", film))
print(`{#film} scenes`)
