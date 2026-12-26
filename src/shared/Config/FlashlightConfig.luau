--[[
	The crew's flashlights. A wide, dim ring with a brighter middle, as a cheap real one has.

	They never have to be on: tests/light.luau makes sure that everything that matters can be seen without one.
	There is no battery. A light that dies in a blackout would leave the player who needs it most with nothing to
	do but wait, and nothing in this game may take away the picture (see LookConfig).

	Lights cost the most of all, so only the own one casts shadows, and a lamp of the station gives up its shadows
	for it (LightsController.reserve). With "Fewer" in the options it casts none.
]]
return table.freeze({
	Color = Color3.fromRGB(255, 238, 208),
	Own = table.freeze({
		{ Angle = 44, Range = 50, Brightness = 2.4, HasShadows = true },
		{ Angle = 100, Range = 20, Brightness = 0.55 },
	}),
	Others = table.freeze({
		{ Angle = 46, Range = 36, Brightness = 1.8 },
	}),
	Far = 110, -- studs. Farther ones are not lit

	OnSeconds = 0.14, -- it glows up and down like a bulb, so it can never flash
	OffSeconds = 0.2,
	Again = 0.4, -- seconds before the switch works again
	Follow = 15, -- how quickly the hand follows the eyes
	MostBehind = math.rad(9), -- and how far it may be behind
	Meets = NumberRange.new(3.5, 26), -- studs. The beam crosses the line of sight at what the player looks at
	Near = 11, -- studs. Closer walls get less light, so that they are never white
	Dimmest = 0.32,

	-- The light that hangs in the air before it: Clear is how see-through that is on a clear night, Thick in fog
	-- or rain, and Indoors where there is only dust.
	Shaft = table.freeze({
		Texture = "rbxasset://textures/particles/smoke_main.dds", -- the same as Beam in EffectConfig
		Length = 17,
		Width = { 0.25, 6.5 },
		Clear = 0.955,
		Thick = 0.86,
		Indoors = 0.985,
	}),

	-- Where it is when both hands are busy: clipped to the chest. From the eyes.
	Clip = Vector3.new(-0.42, -0.78, -0.75),
	-- In the hand: from its middle to the middle of the flashlight, along the beam. Up is in halves of the arm's
	-- width, so that its end lies on a thick arm and a slim one.
	Grip = Vector3.new(0.1, 0.9, -0.28),
	Held = 0.27, -- and from there to where the fingers are around it. See Motion/Fist
	FistFar = 45, -- studs. Farther away the hand of the avatar is good enough
})
