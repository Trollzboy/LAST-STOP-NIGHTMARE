--[[
	Draws the real interface: plays the game to each screen and writes what render.js needs.

	    rojo build -o build/LastStop.rbxl
	    lune run tools/ui/preview JOBS.json OUTFOLDER BACKFOLDER Phone,Desktop [Lobby,Register]
	    node tools/ui/render.js JOBS.json FONTS

	BACKFOLDER may hold a picture for each screen (Lobby.png and so on) to draw behind it.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Layout = require("../../tests/layout")
local Tour = require("../../tests/tour")
local Drawing = require("./drawing")

local file, out, backs, devices, only = table.unpack(process.args)
local density = tonumber(process.env.DENSITY or "1") -- 2 for pictures that people look at
local jobs = {}
local names = devices:split(",")
Tour.run(function(name, engine, player)
	local camera = engine.workspace.CurrentCamera
	for _, deviceName in names do
		local device = Layout.Devices[deviceName] or Layout.More[deviceName]
		engine.insets = Layout.insets(device)
		engine.game:GetService("UserInputService").PreferredInput = Layout.input(device)
		camera.ViewportSize = roblox.Vector2.new(device.width, device.height)
		engine:run(0.05)
		local debugMenu = player.PlayerGui:FindFirstChild("Debug")
		if debugMenu then
			debugMenu.Enabled = false -- only in Studio
		end
		local back = `{backs}/{name}.png`
		table.insert(jobs, {
			out = `{out}/{name}-{deviceName}.png`,
			width = device.width,
			height = device.height,
			density = density,
			device = device,
			back = if fs.isFile(back) then back else nil,
			items = Drawing.of((Layout.screens(player.PlayerGui, device))),
		})
	end
end, if only then only:split(",") else nil)
fs.writeFile(file, serde.encode("json", jobs))
print(`{#jobs} pictures to draw`)
