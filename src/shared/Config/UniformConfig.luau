--[[
	What each job of JobConfig wears over the player's own avatar. Nothing of the avatar is taken away: its face, hair, arms
	and shoes stay as they are.

	Meshes, from LastStopWork.fbx: { prop, limb }. Each was made for a limb of the size in Limbs, and is stretched to the
	player's. Until the file has been imported, Blocks are worn: plain pieces, written like those in OutfitConfig.
]]
local rgb = Color3.fromRGB
local v = Vector3.new

local RED, HEM, WAIST, GOLD = rgb(124, 38, 34), rgb(74, 26, 24), rgb(38, 54, 50), rgb(176, 140, 70)
local LINEN, LEATHER, DENIM = rgb(206, 194, 164), rgb(128, 96, 62), rgb(44, 58, 82)

local function piece(on: string, at: { number }, size: { number }, paint: Color3): any
	return { On = on, At = at, Size = size, Paint = paint }
end
-- An open vest: its two halves in front, its back, and over the shoulders.
local function vest(cloth: Color3, hem: Color3, long: number): { any }
	local pieces = {
		piece("UpperTorso", { 0, -0.04, -1.03 }, { 1.06, long, 0.06 }, cloth),
		piece("UpperTorso", { 0, -0.62, 1.03 }, { 1.06, long * 0.42, 0.06 }, cloth),
	}
	for _, side in { -1, 1 } do
		table.insert(pieces, piece("UpperTorso", { side * 0.7, 0.3, 1.03 }, { 0.36, 0.72, 0.06 }, cloth))
		table.insert(pieces, piece("UpperTorso", { side * 0.72, 1.02, 0 }, { 0.34, 0.05, 1.08 }, cloth))
		table.insert(pieces, piece("UpperTorso", { side * 0.5, 0.36, 1.05 }, { 0.05, 0.62, 0.07 }, hem))
	end
	return pieces
end
local function both(piece1: any): (any, any)
	local other = table.clone(piece1)
	other.On = piece1.On:gsub("^Right", "Left")
	other.At = { -piece1.At[1], piece1.At[2], piece1.At[3] }
	return piece1, other
end

local CLERK = vest(RED, HEM, 1.02)
table.insert(CLERK, piece("UpperTorso", { 0.52, 0.42, 1.08 }, { 0.26, 0.12, 0.05 }, rgb(232, 226, 206)))
local PORTER = vest(WAIST, rgb(26, 36, 34), 1.08)
for i = 0, 2 do
	table.insert(PORTER, piece("UpperTorso", { 0, -0.36 - i * 0.24, 1.07 }, { 0.05, 0.06, 0.06 }, GOLD))
end

return table.freeze({
	Limbs = table.freeze({
		UpperTorso = v(2, 1.6, 1),
		LowerTorso = v(2, 0.4, 1),
		RightUpperLeg = v(1, 1.2, 1),
		LeftUpperLeg = v(1, 1.2, 1),
		RightLowerLeg = v(1, 1.2, 1),
		LeftLowerLeg = v(1, 1.2, 1),
	}),
	Uniforms = table.freeze({
		Clerk = { Meshes = { { "UniformVest", "UpperTorso" } }, Blocks = CLERK },
		Barista = {
			Meshes = {
				{ "UniformApron", "UpperTorso" },
				{ "UniformSkirt", "LowerTorso" },
				{ "UniformFlap", "RightUpperLeg" },
				{ "UniformFlap", "LeftUpperLeg" },
			},
			Blocks = {
				piece("UpperTorso", { 0, -0.24, 1.04 }, { 0.72, 0.78, 0.05 }, LINEN),
				piece("LowerTorso", { 0, -0.6, 1.16 }, { 1.06, 1.4, 0.05 }, LINEN),
				piece("RightUpperLeg", { 0, -0.1, 1.1 }, { 1.06, 1.1, 0.05 }, LINEN),
				piece("LeftUpperLeg", { 0, -0.1, 1.1 }, { 1.06, 1.1, 0.05 }, LINEN),
				piece("LowerTorso", { 0, 0.5, 0 }, { 1.08, 0.3, 1.1 }, LEATHER),
				both(piece("UpperTorso", { 0.5, 0.78, 1.03 }, { 0.07, 0.3, 0.05 }, LEATHER)),
			},
		},
		Porter = { Meshes = { { "UniformWaistcoat", "UpperTorso" } }, Blocks = PORTER },
		Mechanic = {
			Meshes = {
				{ "UniformBib", "UpperTorso" },
				{ "UniformHips", "LowerTorso" },
				{ "UniformThigh", "RightUpperLeg" },
				{ "UniformThigh", "LeftUpperLeg" },
				{ "UniformShin", "RightLowerLeg" },
				{ "UniformShin", "LeftLowerLeg" },
			},
			Blocks = {
				piece("UpperTorso", { 0, -0.26, 1.04 }, { 0.72, 0.74, 0.05 }, DENIM),
				piece("UpperTorso", { 0, -0.78, 0 }, { 1.05, 0.24, 1.07 }, DENIM),
				piece("LowerTorso", { 0, 0, 0 }, { 1.06, 1.15, 1.08 }, DENIM),
				piece("RightUpperLeg", { 0, 0, 0 }, { 1.07, 1.02, 1.07 }, DENIM),
				piece("LeftUpperLeg", { 0, 0, 0 }, { 1.07, 1.02, 1.07 }, DENIM),
				piece("RightLowerLeg", { 0, 0, 0 }, { 1.09, 1, 1.09 }, DENIM),
				piece("LeftLowerLeg", { 0, 0, 0 }, { 1.09, 1, 1.09 }, DENIM),
				both(piece("UpperTorso", { 0.5, 0.74, 1.03 }, { 0.1, 0.3, 0.05 }, DENIM)),
			},
		},
	}),
})
