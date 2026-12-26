--[[
	The jumpscare: the face of whoever caught the player, for a moment, before they are down. Only that player sees it,
	and only while the option "Jumpscares" is on. See client/Controllers/ScareController.

	It is one cut into the dark and one fade out of it, so nothing ever flashes. No blood, and no wounds.
]]
return table.freeze({
	Seconds = 1, -- the face, from the first moment to the last
	Fade = 0.8, -- and then the dark goes away

	-- How far the face is from the eyes, in studs: it comes out of the dark in Rush seconds, and then goes on slowly.
	From = 7,
	Near = 1.62,
	Nearest = 1.3,
	Rush = 0.2,
	Below = 0.05, -- its middle is so far under the middle of the picture
	Shake = 0.03, -- studs, at the first moment. With the option "Camera motion" less, or nothing
	View = 50, -- degrees

	-- One lamp from below and beside, so short that what stands behind the face stays dark.
	Lamp = {
		At = Vector3.new(-1.3, -1.3, 0.5), -- from the eyes
		Range = 6,
		Brightness = 2.2,
		Angle = 80,
		Color = Color3.fromRGB(255, 226, 196),
	},

	Pose = "Scare", -- in MotionConfig.Poses
	Sound = "Scream",
	-- By Style, as in RuntimeTags. Voice: how deep or high the sound is. Back: studs farther away. Light: how much
	-- of the lamp. The Attendant is a cap and two eyes in the dark: more would tell who he was.
	Kinds = {
		Attendant = { Voice = 0.8, Back = 0.75, Light = 0.35 },
		Keykeeper = { Voice = 0.92, Back = 0, Light = 1 },
		MeterWatcher = { Voice = 1.14, Back = 0, Light = 1 },
		PayphoneCarrier = { Voice = 1, Back = 0, Light = 1 },
	} :: { [string]: { Voice: number, Back: number, Light: number } },
})
