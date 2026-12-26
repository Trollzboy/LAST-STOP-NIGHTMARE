--[[
	What drifts in the air and shines in the fog. Only drawn on each player's own screen.

	Cost: tests/light.luau adds up the most particles there can be at once and keeps them under Budget.
	Phones and tablets get PhoneShare of them. "Fewer" in the options, or Reduced Motion on the device, turns
	off everything that moves by itself; the beams under the lamps stay.

	The pictures come with Roblox. For softer ones, upload the three files in assets/effects and put their ids
	here, as in "rbxassetid://123".
]]
local PUFF = "rbxasset://textures/particles/smoke_main.dds" -- Mist.png
local BEAM = "rbxasset://textures/particles/smoke_main.dds" -- Beam.png
local SPECK = "rbxasset://textures/particles/sparkles_main.dds" -- Speck.png

local function fade(peak: number): NumberSequence -- comes and goes softly; `peak` is the lowest transparency
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, peak),
		NumberSequenceKeypoint.new(0.7, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

return table.freeze({
	Budget = 560, -- particles at once, in all. Raindrops are thin and cost far less than fog
	PhoneShare = 0.5,
	Near = 170, -- studs. What is farther from the camera does not run

	Beam = { Texture = BEAM, Transparency = { 0.8, 0.93 }, TopWidth = 2.5 },
	Headlight = { Texture = BEAM, Transparency = { 0.72, 0.9 }, Length = 20, Drop = 1.2, Width = { 0.9, 7 } },

	-- The share of mist by hour: most at 3, when MoodConfig has the thickest fog.
	MistByHour = {
		{ Hour = 0, Share = 0.55 },
		{ Hour = 3, Share = 1 },
		{ Hour = 6, Share = 0.45 },
	},

	-- What the weather does to it: the share at Fog 1, and what is left in the heaviest rain.
	MistInFog = 1.25,
	MistInClear = 0.6,
	MistInRain = 0.5,

	-- It is cold out there: the crew sees its breath. Seconds between two, Puffs in each.
	Breath = { Every = { 3.4, 4.6 }, Running = 1.7, Puffs = 3, Near = 45 },

	-- Rate is for a whole AirZone box or lamp. The rest are properties of a ParticleEmitter.
	Emitters = {
		Breath = {
			Texture = PUFF,
			Rate = 0, -- only when somebody breathes out
			Lifetime = NumberRange.new(1, 1.7),
			Size = NumberSequence.new(0.18, 0.95),
			Transparency = fade(0.93),
			Color = ColorSequence.new(Color3.fromRGB(206, 214, 222)),
			LightInfluence = 1,
			LightEmission = 0,
			Speed = NumberRange.new(1.1, 1.7),
			Drag = 2.2,
			SpreadAngle = Vector2.new(9, 9),
			EmissionDirection = Enum.NormalId.Front,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-20, 20),
		},
		Mist = {
			Texture = PUFF,
			Rate = 2.6,
			Lifetime = NumberRange.new(11, 16),
			Size = NumberSequence.new(11, 19),
			Transparency = fade(0.93),
			Color = ColorSequence.new(Color3.fromRGB(176, 192, 206)),
			LightInfluence = 1, -- lit by the lamps it drifts past
			LightEmission = 0,
			Speed = NumberRange.new(0.3, 0.9),
			SpreadAngle = Vector2.new(180, 6),
			EmissionDirection = Enum.NormalId.Right,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-4, 4),
		},
		-- Flat sheets that lie low over the ground and slide along with the wind.
		Bank = {
			Texture = PUFF,
			Rate = 0.6,
			Lifetime = NumberRange.new(13, 19),
			Size = NumberSequence.new(20, 30),
			Transparency = fade(0.88),
			Color = ColorSequence.new(Color3.fromRGB(170, 188, 204)),
			LightInfluence = 1,
			LightEmission = 0,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.04, 0.08), -- up, so slowly that nobody sees it: this is what keeps it flat
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-2, 2),
		},
		-- RainController sets the rate of the next four.
		Rain = {
			Texture = SPECK,
			Rate = 0,
			Lifetime = NumberRange.new(0.37, 0.4), -- from WeatherConfig.Rain.Top to the ground
			Size = NumberSequence.new(0.62),
			Squash = NumberSequence.new(-2.2), -- a streak along the way it falls
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Transparency = NumberSequence.new(0.5),
			Color = ColorSequence.new(Color3.fromRGB(186, 200, 216)),
			LightInfluence = 1, -- seen under the lamps and in the flashlight, and hardly in the dark
			LightEmission = 0.1,
			Speed = NumberRange.new(60, 66),
			EmissionDirection = Enum.NormalId.Bottom,
		},
		Splash = {
			Texture = SPECK,
			Rate = 0,
			Lifetime = NumberRange.new(0.12, 0.2),
			Size = NumberSequence.new(0.1, 0.42),
			Squash = NumberSequence.new(-0.8), -- flat
			Transparency = NumberSequence.new(0.55, 1),
			Color = ColorSequence.new(Color3.fromRGB(196, 208, 222)),
			LightInfluence = 1,
			LightEmission = 0.1,
			Speed = NumberRange.new(0.5, 1.5),
			EmissionDirection = Enum.NormalId.Top,
		},
		Drip = {
			Texture = SPECK,
			Rate = 0,
			Lifetime = NumberRange.new(0.65), -- by the height of its roof
			Size = NumberSequence.new(0.22),
			Squash = NumberSequence.new(0, -1.2),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Transparency = NumberSequence.new(0.35),
			Color = ColorSequence.new(Color3.fromRGB(196, 208, 222)),
			LightInfluence = 1,
			LightEmission = 0.15,
			Speed = NumberRange.new(0.1),
			Acceleration = Vector3.new(0, -70, 0),
			EmissionDirection = Enum.NormalId.Bottom,
		},
		OnGlass = {
			Texture = SPECK,
			Rate = 0,
			Lifetime = NumberRange.new(1.2, 2.6),
			Size = NumberSequence.new(0.16, 0.12),
			Squash = NumberSequence.new(-0.9),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(0.75, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(206, 218, 230)),
			LightInfluence = 0.8,
			LightEmission = 0.15,
			Speed = NumberRange.new(0.1, 0.9),
			Acceleration = Vector3.new(0, -0.8, 0),
			EmissionDirection = Enum.NormalId.Bottom,
		},
		Dust = {
			Texture = SPECK,
			Rate = 4,
			Lifetime = NumberRange.new(8, 13),
			Size = NumberSequence.new(0.06),
			Transparency = fade(0.45),
			Color = ColorSequence.new(Color3.fromRGB(228, 224, 210)),
			LightInfluence = 1,
			LightEmission = 0.2,
			Speed = NumberRange.new(0.1, 0.35),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -0.02, 0),
		},
		Moths = {
			Texture = SPECK,
			Rate = 4,
			Lifetime = NumberRange.new(1.6, 3),
			Size = NumberSequence.new(0.14),
			Transparency = fade(0.2),
			Color = ColorSequence.new(Color3.fromRGB(255, 214, 160)),
			LightInfluence = 0,
			LightEmission = 0.4,
			Speed = NumberRange.new(1.5, 3.5),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 0.6,
		},
		Exhaust = {
			Texture = PUFF,
			Rate = 9,
			Lifetime = NumberRange.new(0.9, 1.6),
			Size = NumberSequence.new(0.5, 2.6),
			Transparency = NumberSequence.new(0.78, 1),
			Color = ColorSequence.new(Color3.fromRGB(190, 190, 196)),
			LightInfluence = 1,
			LightEmission = 0,
			Speed = NumberRange.new(1.5, 3),
			EmissionDirection = Enum.NormalId.Back,
			Acceleration = Vector3.new(0, 0.8, 0),
			Rotation = NumberRange.new(0, 360),
		},
		-- Marks the generator while the power is out.
		Smoke = {
			Texture = PUFF,
			Rate = 5,
			Lifetime = NumberRange.new(2.4, 3.6),
			Size = NumberSequence.new(0.5, 3),
			Transparency = NumberSequence.new(0.7, 1),
			Color = ColorSequence.new(Color3.fromRGB(150, 150, 150)),
			LightInfluence = 0.7,
			LightEmission = 0,
			Speed = NumberRange.new(1, 1.8),
			SpreadAngle = Vector2.new(10, 10),
			Rotation = NumberRange.new(0, 360),
		},
		-- From under the hood of a car without oil. See RepairController.
		HoodSmoke = {
			Texture = PUFF,
			Rate = 7,
			Lifetime = NumberRange.new(1.8, 2.8),
			Size = NumberSequence.new(0.7, 3.4),
			Transparency = NumberSequence.new(0.6, 1),
			Color = ColorSequence.new(Color3.fromRGB(128, 126, 122)),
			LightInfluence = 0.8,
			LightEmission = 0,
			Speed = NumberRange.new(1.4, 2.4),
			SpreadAngle = Vector2.new(16, 16),
			Acceleration = Vector3.new(0, 0.5, 0),
			Rotation = NumberRange.new(0, 360),
		},
		-- The ghosts. See GhostController. Never more than eight a second from one of them.
		Vapour = { -- off wet shoulders
			Texture = PUFF,
			Rate = 5,
			Lifetime = NumberRange.new(1.4, 2.2),
			Size = NumberSequence.new(0.4, 1.7),
			Transparency = fade(0.9),
			Color = ColorSequence.new(Color3.fromRGB(196, 206, 214)),
			LightInfluence = 1,
			LightEmission = 0,
			Speed = NumberRange.new(0.5, 0.9),
			SpreadAngle = Vector2.new(24, 24),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-14, 14),
		},
		Upward = { -- rain that runs off his cuffs the wrong way
			Texture = SPECK,
			Rate = 4,
			Lifetime = NumberRange.new(0.7, 1),
			Size = NumberSequence.new(0.13, 0.09),
			Squash = NumberSequence.new(-1),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.6, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(206, 218, 230)),
			LightInfluence = 0.8,
			LightEmission = 0.15,
			Speed = NumberRange.new(0.2, 0.5),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 4.5, 0),
			EmissionDirection = Enum.NormalId.Top,
		},
		Steam = { -- the coffee machine, while it brews
			Texture = PUFF,
			Rate = 4,
			Lifetime = NumberRange.new(1, 1.8),
			Size = NumberSequence.new(0.2, 0.9),
			Transparency = fade(0.88),
			Color = ColorSequence.new(Color3.fromRGB(214, 214, 210)),
			LightInfluence = 1,
			LightEmission = 0,
			Speed = NumberRange.new(0.5, 0.9),
			SpreadAngle = Vector2.new(14, 14),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-20, 20),
		},
		Closing = { -- mist closes where somebody stood
			Texture = PUFF,
			Rate = 0,
			Lifetime = NumberRange.new(1.2, 2),
			Size = NumberSequence.new(2.4, 5),
			Transparency = fade(0.8),
			Color = ColorSequence.new(Color3.fromRGB(176, 188, 200)),
			LightInfluence = 1,
			LightEmission = 0,
			Speed = NumberRange.new(0.4, 1.4),
			SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-20, 20),
		},
		-- The dark that comes with the Attendant.
		Dread = {
			Texture = PUFF,
			Rate = 11,
			Lifetime = NumberRange.new(1.2, 2),
			Size = NumberSequence.new(1.6, 3.6),
			Transparency = NumberSequence.new(0.72, 1),
			Color = ColorSequence.new(Color3.fromRGB(6, 7, 9)),
			LightInfluence = 0,
			LightEmission = 0,
			Speed = NumberRange.new(0.2, 0.8),
			SpreadAngle = Vector2.new(180, 40),
			Rotation = NumberRange.new(0, 360),
		},
	},

	-- Lamps sink a little when the Attendant is near them. Slowly: never a flash.
	Dread = {
		Reach = 26, -- studs from him to the lamp
		Lowest = 0.45, -- how bright a lamp stays right above him
		PerSecond = 0.7, -- how fast a lamp may change
	},
})
