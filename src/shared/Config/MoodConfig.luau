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
			Brightness = 2.3, -- the moon
			Ambient = Color3.fromRGB(38, 42, 52),
			OutdoorAmbient = Color3.fromRGB(44, 54, 76),
			ExposureCompensation = 0.15,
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
		Glow = { Intensity = 0.5, Size = 26 },
	},
	{ -- The fog comes in from the road.
		Hour = 1.5,
		Lighting = {
			Brightness = 2.1,
			Ambient = Color3.fromRGB(37, 42, 49),
			OutdoorAmbient = Color3.fromRGB(40, 52, 68),
			ExposureCompensation = 0.15,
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
		Glow = { Intensity = 0.6, Size = 30 },
	},
	{ -- The dead of night: thickest fog, sickly and drained of colour.
		Hour = 3,
		Lighting = {
			Brightness = 1.9,
			Ambient = Color3.fromRGB(35, 41, 43),
			OutdoorAmbient = Color3.fromRGB(37, 50, 54),
			ExposureCompensation = 0.2,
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
		Glow = { Intensity = 0.7, Size = 34 },
	},
	{ -- The blue hour: the longest one.
		Hour = 4.75,
		Lighting = {
			Brightness = 2.2,
			Ambient = Color3.fromRGB(40, 45, 58),
			OutdoorAmbient = Color3.fromRGB(48, 60, 88),
			ExposureCompensation = 0.15,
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
		Glow = { Intensity = 0.6, Size = 30 },
	},
	{ -- Dawn: warmth returns as the shift ends.
		Hour = 6,
		Lighting = {
			Brightness = 1.6,
			Ambient = Color3.fromRGB(60, 54, 56),
			OutdoorAmbient = Color3.fromRGB(96, 82, 84),
			ExposureCompensation = 0.1,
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
		Glow = { Intensity = 0.5, Size = 28 },
	},
})
