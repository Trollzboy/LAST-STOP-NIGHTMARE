--[[
	How the night looks outside, by in-game hour. Values blend smoothly from one entry to the next.
	LookConfig says how each place and each event changes this. docs/LIGHTING.md explains both.
	Too dark or too bright on real screens? Change ExposureCompensation in all of them (0.3 is a small step).
	The first entry is also set in default.project.json, so Studio shows it while editing.
]]
return table.freeze({
	{ -- Midnight: cold and clear.
		Hour = 0,
		Lighting = {
			Brightness = 1.6, -- the moon
			Ambient = Color3.fromRGB(28, 32, 39),
			OutdoorAmbient = Color3.fromRGB(33, 40, 57),
			ExposureCompensation = -0.15,
		},
		Atmosphere = {
			Density = 0.42,
			Haze = 1.8,
			Color = Color3.fromRGB(48, 60, 82),
			Decay = Color3.fromRGB(22, 27, 40),
		},
		Grade = {
			Contrast = 0.1,
			Saturation = -0.04,
			TintColor = Color3.fromRGB(240, 246, 255),
		},
		Glow = { Intensity = 0.28, Size = 20 },
	},
	{ -- The fog comes in from the road.
		Hour = 1.5,
		Lighting = {
			Brightness = 1.45,
			Ambient = Color3.fromRGB(28, 32, 37),
			OutdoorAmbient = Color3.fromRGB(30, 39, 51),
			ExposureCompensation = -0.15,
		},
		Atmosphere = {
			Density = 0.47,
			Haze = 2.1,
			Color = Color3.fromRGB(46, 60, 74),
			Decay = Color3.fromRGB(20, 27, 35),
		},
		Grade = {
			Contrast = 0.11,
			Saturation = -0.1,
			TintColor = Color3.fromRGB(236, 247, 250),
		},
		Glow = { Intensity = 0.33, Size = 24 },
	},
	{ -- The dead of night: thickest fog, sickly and drained of colour.
		Hour = 3,
		Lighting = {
			Brightness = 1.3,
			Ambient = Color3.fromRGB(26, 31, 32),
			OutdoorAmbient = Color3.fromRGB(28, 38, 40),
			ExposureCompensation = -0.1,
		},
		Atmosphere = {
			Density = 0.53,
			Haze = 2.4,
			Color = Color3.fromRGB(44, 60, 60),
			Decay = Color3.fromRGB(18, 26, 27),
		},
		Grade = {
			Contrast = 0.13,
			Saturation = -0.2,
			TintColor = Color3.fromRGB(232, 250, 240),
		},
		Glow = { Intensity = 0.39, Size = 28 },
	},
	{ -- The blue hour: the longest one.
		Hour = 4.75,
		Lighting = {
			Brightness = 1.5,
			Ambient = Color3.fromRGB(30, 34, 44),
			OutdoorAmbient = Color3.fromRGB(36, 45, 66),
			ExposureCompensation = -0.15,
		},
		Atmosphere = {
			Density = 0.46,
			Haze = 2.1,
			Color = Color3.fromRGB(58, 72, 100),
			Decay = Color3.fromRGB(32, 36, 56),
		},
		Grade = {
			Contrast = 0.11,
			Saturation = -0.08,
			TintColor = Color3.fromRGB(236, 242, 255),
		},
		Glow = { Intensity = 0.33, Size = 24 },
	},
	{ -- Dawn: warmth returns as the shift ends.
		Hour = 6,
		Lighting = {
			Brightness = 1.4,
			Ambient = Color3.fromRGB(45, 40, 42),
			OutdoorAmbient = Color3.fromRGB(72, 62, 63),
			ExposureCompensation = -0.2,
		},
		Atmosphere = {
			Density = 0.36,
			Haze = 1.8,
			Color = Color3.fromRGB(184, 142, 120),
			Decay = Color3.fromRGB(98, 72, 76),
		},
		Grade = {
			Contrast = 0.08,
			Saturation = 0.04,
			TintColor = Color3.fromRGB(255, 244, 232),
		},
		Glow = { Intensity = 0.28, Size = 22 },
	},
})
