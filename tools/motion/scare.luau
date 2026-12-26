--[[
	Films the jumpscare: runs the real server and client, lets each of them catch the player, and writes what the player
	sees, so that tools/motion/scare.py can draw it with the detailed models.
	Run: rojo build -o build/LastStop.rbxl && lune run tools/motion/scare OUT.json [NAME ...]

	OUT holds { fps, view, lamp, takes = { NAME = { frames = { { Limb = the twelve numbers of its CFrame } } } } }. The eyes
	are at 0, 0, 0 and look along -Z.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Play = require("../../tests/play")
local load = require("../../tests/load")

local ScareConfig = load("src/shared/Config/ScareConfig")
local FPS = 24
local LONGEST = 3 -- seconds

local names = table.clone(process.args)
local out = assert(table.remove(names, 1), "where to?")
if #names == 0 then
	names = { "Keykeeper", "MeterWatcher", "PayphoneCarrier", "Attendant" }
end

local takes = {}
for _, name in names do
	local engine, players = Play.boot({ "Casey" })
	engine.draws, engine.frame = true, 1 / 48
	local player = players[1]
	Play.place(player, 0, 0)
	Play.send(engine, player, "DebugRun", `Event:{name}`)
	Play.waitUntil(engine, 60, name, function()
		return #Play.tagged(engine, if name == "Attendant" then "Attendant" else "Creature") > 0
	end)
	engine:run(1)
	player:SetAttribute("CaughtBy", name) -- as if it had come all the way
	local frames, colors, sizes = {}, {}, {}
	local since = engine.time
	while engine.time - since < LONGEST do
		engine:run(1 / FPS)
		local scare = engine:as(player, function()
			return engine.workspace:FindFirstChild("Scare")
		end)
		local camera = engine:as(player, function()
			return engine.workspace.CurrentCamera.CFrame
		end)
		if scare and camera.Y > 1000 then
			local frame = {}
			for _, part in scare.Double:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					frame[part.Name] = { camera:ToObjectSpace(part.CFrame):GetComponents() }
					sizes[part.Name] = { part.Size.X, part.Size.Y, part.Size.Z }
					colors[part.Name] = { part.Color.R, part.Color.G, part.Color.B }
				end
			end
			table.insert(frames, frame)
		elseif #frames > 0 then
			break
		end
	end
	assert(#frames > 0, `{name}: nothing was seen`)
	takes[name] = { frames = frames, sizes = sizes, colors = colors }
	print(name, #frames)
end
local lamp = ScareConfig.Lamp
fs.writeFile(
	out,
	serde.encode("json", {
		fps = FPS,
		view = ScareConfig.View,
		lamp = {
			at = { lamp.At.X, lamp.At.Y, lamp.At.Z },
			aim = { 0, 0, -ScareConfig.Nearest },
			range = lamp.Range,
			brightness = lamp.Brightness,
			angle = lamp.Angle,
			color = { lamp.Color.R, lamp.Color.G, lamp.Color.B },
		},
		takes = takes,
	})
)
