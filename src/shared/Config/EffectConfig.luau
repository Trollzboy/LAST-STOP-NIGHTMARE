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
	Budget = 420, -- particles at once, in all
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

	-- Rate is for a whole AirZone box or lamp. The rest are properties of a ParticleEmitter.
	Emitters = {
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
