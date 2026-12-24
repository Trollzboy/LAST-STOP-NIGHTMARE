-- Loads a module that uses Roblox value types such as Color3, which plain require cannot provide.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local TYPES = {
	"CFrame",
	"Color3",
	"ColorSequence",
	"Enum",
	"NumberRange",
	"NumberSequence",
	"NumberSequenceKeypoint",
	"Vector2",
	"Vector3",
}

local function load(path: string): any
	local environment: { [string]: any } = {}
	for _, name in TYPES do
		environment[name] = roblox[name]
	end
	environment.require = function(other: string) -- only modules beside this one
		return load(path:gsub("[^/]+$", "") .. other:gsub("^%./", ""))
	end
	environment.typeof = typeof
	return luau.load(fs.readFile(path .. ".luau"), { debugName = path, environment = environment })()
end

return load
