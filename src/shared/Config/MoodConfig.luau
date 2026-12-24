--[[
	How the night looks, by in-game hour. Values blend smoothly from one entry to the next.
	Too dark or too bright on real screens? Change ExposureCompensation in all three (0.3 is a small step).
	The first entry is also set in default.project.json, so Studio shows it while editing.
]]
return table.freeze({
	{ -- Midnight: cold and clear.
		Hour = 0,
		Lighting = {
			Ambient = Color3.fromRGB(34, 37, 46),
			OutdoorAmbient = Color3.fromRGB(36, 42, 58),
			ExposureCompensation = 0.1,
		},
		Atmosphere = {
			Density = 0.38,
			Haze = 1.6,
			Color = Color3.fromRGB(42, 48, 60),
			Decay = Color3.fromRGB(20, 23, 32),
		},
		Grade = {
			Contrast = 0.12,
			Saturation = -0.1,
			TintColor = Color3.fromRGB(240, 247, 255),
		},
	},
	{ -- The dead of night: thicker fog, sickly and drained of colour.
		Hour = 3,
		Lighting = {
			Ambient = Color3.fromRGB(28, 32, 36),
			OutdoorAmbient = Color3.fromRGB(29, 36, 44),
			ExposureCompensation = 0,
		},
		Atmosphere = {
			Density = 0.46,
			Haze = 2.2,
			Color = Color3.fromRGB(36, 44, 48),
			Decay = Color3.fromRGB(16, 21, 24),
		},
		Grade = {
			Contrast = 0.17,
			Saturation = -0.24,
			TintColor = Color3.fromRGB(232, 250, 240),
		},
	},
	{ -- Dawn: warmth returns as the shift ends.
		Hour = 6,
		Lighting = {
			Ambient = Color3.fromRGB(58, 52, 54),
			OutdoorAmbient = Color3.fromRGB(84, 74, 78),
			ExposureCompensation = 0.1,
		},
		Atmosphere = {
			Density = 0.34,
			Haze = 1.8,
			Color = Color3.fromRGB(168, 134, 118),
			Decay = Color3.fromRGB(92, 70, 74),
		},
		Grade = {
			Contrast = 0.08,
			Saturation = 0,
			TintColor = Color3.fromRGB(255, 244, 232),
		},
	},
})
