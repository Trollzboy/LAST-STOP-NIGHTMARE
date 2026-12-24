-- Loads a config module that uses Roblox value types such as Color3, which plain require cannot provide.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

return function(path: string): any
	return luau.load(fs.readFile(path .. ".luau"), {
		debugName = path,
		environment = { CFrame = roblox.CFrame, Color3 = roblox.Color3, Vector3 = roblox.Vector3 },
	})()
end
