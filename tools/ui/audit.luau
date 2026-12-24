--[[
	Prints what is wrong with every screen on every device, by the rules of tests/uichecks.

	    lune run tools/ui/audit [Phone,Desktop] [Lobby,Register] [brief]
	    lune run tools/ui/audit More "" brief      all the other sizes in tests/layout
]]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Checks = require("../../tests/uichecks")
local Layout = require("../../tests/layout")
local Tour = require("../../tests/tour")

local names = (process.args[1] or "SmallPhone,Phone,Tablet,Laptop,Desktop"):split(",")
if names[1] == "More" then
	names = {}
	for name in Layout.More do
		table.insert(names, name)
	end
	table.sort(names)
end
local only = if process.args[2] and process.args[2] ~= "" then process.args[2]:split(",") else nil
local isBrief = process.args[3] == "brief"
local totals, count = {}, 0
Tour.run(function(name, engine, player)
	for _, deviceName in names do
		local device = Layout.Devices[deviceName] or Layout.More[deviceName]
		engine.insets = Layout.insets(device)
		engine.game:GetService("UserInputService").PreferredInput = Layout.input(device)
		engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(device.width, device.height)
		engine:run(0.05)
		if player.PlayerGui:FindFirstChild("Debug") then
			player.PlayerGui.Debug.Enabled = false
		end
		local faults, stats =
			Checks.run((Layout.screens(player.PlayerGui, device)), device, Checks.around(engine))
		local kinds, seen = {}, {}
		for _, f in faults do
			kinds[f.kind] = (kinds[f.kind] or 0) + 1
			totals[f.kind] = (totals[f.kind] or 0) + 1
			count += 1
		end
		local parts = {}
		for kind, n in kinds do
			table.insert(parts, `{kind} {n}`)
		end
		table.sort(parts)
		print(
			string.format(
				"%-13s %-10s min text %.1f px  %s",
				name,
				deviceName,
				stats.minText,
				table.concat(parts, ", ")
			)
		)
		if not isBrief then
			for _, f in faults do
				local line = `      {f.kind}  {f.where}: {f.detail}`
				if not seen[line] then
					seen[line] = true
					print(line)
				end
			end
		end
	end
end, only)
local parts = {}
for kind, n in totals do
	table.insert(parts, `{kind} {n}`)
end
table.sort(parts)
print(`{count} faults: {table.concat(parts, ", ")}`)
