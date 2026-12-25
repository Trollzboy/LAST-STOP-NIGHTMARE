--[[
	How each place and each event changes the look of the hour in MoodConfig.
	Numbers are added. Colours are multiplied, so white changes nothing.

	Whatever is set here, tests/light.luau checks that nothing a player must see ever sinks into black.
]]
local function multiply(r: number, g: number, b: number): Color3
	return Color3.new(r, g, b)
end

return table.freeze({
	--[[
		Places are the boxes in the map with the tag LightZone. Outside is where none of them is.
		Within SOFT_EDGE studs of a box its look fades in, so walking through a door never jumps.
	]]
	SoftEdge = 5,
	Indoors = { Store = true, Back = true, Security = true, Motel = true, Lobby = true } :: { [string]: true? },
	Places = {
		Outside = { -- the open road at night: dark, but the eye finds the ground, the trees and the way
			Lighting = { ExposureCompensation = 0.22, OutdoorAmbient = multiply(1.3, 1.28, 1.24) },
			Grade = { Contrast = -0.05 },
		},
		Store = { -- fluorescent: a little green, clean and too bright to feel safe
			Lighting = { ExposureCompensation = -0.05 },
			Atmosphere = { Density = -0.14 },
			Grade = { Contrast = 0.03, TintColor = multiply(0.985, 1, 0.975) },
		},
		Back = { -- one tired bulb: yellowed and a little faded, never cosy
			Lighting = { ExposureCompensation = 0.05, Ambient = multiply(1.3, 1.25, 1.2) },
			Atmosphere = { Density = -0.14 },
			Grade = { Contrast = 0.02, Saturation = -0.12, TintColor = multiply(1, 0.99, 0.96) },
		},
		Motel = { -- the office: brown panels and one lamp the colour of old paper
			Lighting = { ExposureCompensation = 0.1, Ambient = multiply(1.35, 1.2, 1.05) },
			Atmosphere = { Density = -0.14 },
			Grade = { Contrast = 0.02, Saturation = -0.08, TintColor = multiply(1, 0.98, 0.93) },
		},
		Security = { -- the light of the screens
			Lighting = { ExposureCompensation = 0.3, Ambient = multiply(1, 1.12, 1.12) },
			Atmosphere = { Density = -0.14 },
			Grade = { Contrast = 0.03, TintColor = multiply(0.95, 1, 0.98) },
		},
		Canopy = { -- eyes close a little under the bright lamps, so the dark around looks darker
			Lighting = { ExposureCompensation = -0.12 },
			Grade = { Contrast = 0.02 },
		},
		Yard = { -- nothing but moon and fog
			Lighting = { ExposureCompensation = 0.45, OutdoorAmbient = multiply(1.12, 1.12, 1.15) },
			Atmosphere = { Color = multiply(1.12, 1.12, 1.12) },
			Grade = { Contrast = -0.02, Saturation = -0.04 },
		},
		Lobby = { -- the one safe room
			Lighting = { ExposureCompensation = 0.05, Ambient = multiply(1.15, 1.05, 0.95) },
			Atmosphere = { Density = -0.16 },
			Grade = { Contrast = -0.02, Saturation = 0.08, TintColor = multiply(1, 0.98, 0.94) },
		},
	},

	--[[
		The weather, from 0 to 1. See WeatherConfig. Fog gives the picture depth and hides the far away; what is
		within 60 studs stays easy to see, which tests/light.luau checks as well.
	]]
	Weather = {
		Fog = {
			Atmosphere = { Density = 0.045, Haze = 0.5, Color = multiply(1.06, 1.06, 1.06) },
			Glow = { Intensity = 0.12, Size = 4 },
			Grade = { Saturation = -0.05 },
		},
		Rain = { -- the moon is gone, and everything far away turns grey
			Lighting = { Brightness = -0.7, ExposureCompensation = 0.1 },
			Atmosphere = { Density = 0.03, Haze = 0.35, Color = multiply(0.96, 1, 1.04) },
			Grade = { Contrast = 0.02, Saturation = -0.07 },
		},
	},

	--[[
		Events. In and Out are the seconds it takes to come and to go.
		None of them may darken the picture much: a scare must never hide what the player has to do.
	]]
	Moments = {
		Title = { -- the title screen: a film camera
			In = 0,
			Out = 0,
			Lighting = { ExposureCompensation = 0.1 },
			Grade = { Contrast = 0.03, Saturation = 0.04 },
			Focus = { FarIntensity = 0.22 },
		},
		Blackout = { -- eyes get used to the dark, and the red lamps are all there is
			In = 5,
			Out = 0.8,
			Lighting = { ExposureCompensation = 0.58, Ambient = multiply(1.7, 1.75, 1.9) },
			Grade = { Saturation = -0.04, TintColor = multiply(1, 0.97, 0.96) },
		},
		Hunted = { -- everything but the way out loses its colour
			In = 0.5,
			Out = 2.5,
			Lighting = { ExposureCompensation = 0.12 },
			Grade = { Contrast = 0.06, Saturation = -0.22, TintColor = multiply(1, 0.93, 0.91) },
		},
		Down = {
			In = 0.4,
			Out = 1.2,
			Grade = { Contrast = 0.04, Saturation = -0.7, TintColor = multiply(0.93, 0.93, 0.98) },
		},
		Hiding = { -- the gap in the bars looks bright from in here
			In = 1.5,
			Out = 0.5,
			Lighting = { ExposureCompensation = 0.25 },
			Grade = { Contrast = 0.03 },
		},
		Camera = { -- an old security camera: green, grainy, and sees well in the dark
			In = 0,
			Out = 0,
			Lighting = { ExposureCompensation = 0.4 },
			Atmosphere = { Density = -0.06 },
			Grade = { Contrast = 0.1, Saturation = -0.62, TintColor = multiply(0.86, 1, 0.9) },
			Glow = { Intensity = 0.25 },
		},
	},

	--[[
		Eyes take a moment to get used to another light. Bright is how much light there is in each place, from 0 to
		1. Whoever comes out into the night sees less for a moment, and the shop is dazzling at first.
		Glare and Dark are the most it changes the exposure; ToBright and ToDark the seconds it lasts.
	]]
	Eyes = {
		Bright = {
			Store = 1,
			Canopy = 0.75,
			Lobby = 0.8,
			Back = 0.65,
			Security = 0.5,
			Motel = 0.5,
			Yard = 0,
			Outside = 0.15,
		},
		Glare = 0.28,
		Dark = 0.42,
		ToBright = 0.7,
		ToDark = 1.9,
	},

	-- One step of the Brightness option.
	BrightnessStep = 0.4,
})
