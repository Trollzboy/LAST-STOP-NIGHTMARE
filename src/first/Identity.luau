--[[
	What the loading screen needs before the rest of the game has arrived, and the interface uses as well:
	the main colours, the letters, and how large a unit is. UI/Theme takes these from here.
]]
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function face(family: string, weight: Enum.FontWeight): Font
	return Font.new(`rbxasset://fonts/families/{family}.json`, weight) -- part of Roblox, so nothing to download
end

local DESIGN_HEIGHT = 720
local MIN_SCALE = 0.75 -- a 60 unit button stays above the 44 px touch minimum
local LEAST_UNITS = 480 -- every screen needs at least this height
local MAX_SCALE = 1.3

local Identity = {
	Shade = rgb(5, 6, 8),
	Text = rgb(240, 235, 222), -- cream
	Muted = rgb(176, 177, 182),
	Accent = rgb(246, 184, 82), -- a sodium lamp
	Red = rgb(178, 44, 38), -- the canopy
	Neon = rgb(236, 74, 58), -- the same red, lit

	Logo = face("Oswald", Enum.FontWeight.Bold),
	Display = face("Oswald", Enum.FontWeight.SemiBold),
	Font = face("Roboto", Enum.FontWeight.Regular),
	Mono = face("RobotoMono", Enum.FontWeight.Medium),
}

-- Pixels for each unit, for a screen this high.
function Identity.scale(height: number): number
	-- On the very smallest phones everything has to be a little smaller than is comfortable, or it does not fit.
	local least = math.min(MIN_SCALE, height / LEAST_UNITS)
	return math.clamp(height / DESIGN_HEIGHT, least, MAX_SCALE)
end

function Identity.make(className: string, properties: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className)
	for name, value in properties do
		if name ~= "Parent" then
			(instance :: any)[name] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end

return table.freeze(Identity)
