--[[
	Clothes, hair and faces of customers, made of simple parts. Drawn by client/Motion/Wardrobe on top of the
	plain bodies the server makes. It is all original and needs no uploads.

	Each piece:
	  On     the limb it is on
	  At     its middle: { right, up, front } from the middle of the limb, where 1 is the edge of the limb
	  Size   { width, height, depth } compared with the limb
	  Shape  Block (normal), Ball (stretched to Size), Cylinder (upright), Rod (a cylinder across), Wedge
	  Turn   { x, y, z } degrees
	  Paint  "Skin", "Shirt", "Pants", "Hair" or a colour; Shade makes it darker (below 1) or lighter
	  Glows  shines by itself
	  Part   what it does: "Lid" closes to blink, "Mouth" moves while talking
	  Detail left out for players who chose fewer effects, like everything named in Details
	A name in Pieces may be used by several outfits. In an outfit, a list of lists is a choice: one of them is
	worn, and the customer's VisitId decides which, so everyone sees the same person.
	Hides is a part of the body that this outfit draws better. Without says what to wear while a detailed prop
	has not been imported.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local WHITE, INK = rgb(232, 230, 222), rgb(34, 28, 28)
local LEATHER, METAL, RUBBER = rgb(58, 42, 32), rgb(170, 160, 132), rgb(28, 27, 27)

local function mirror(piece: any): any
	local other = table.clone(piece)
	other.At = { -piece.At[1], piece.At[2], piece.At[3] }
	other.On = piece.On:gsub("^Right", "Left")
	if piece.Turn then
		other.Turn = { piece.Turn[1], -piece.Turn[2], -piece.Turn[3] }
	end
	return other
end

-- Every { Both = piece } becomes the piece and its mirror image.
local function both(list: { any }): { any }
	local all = {}
	for _, piece in list do
		if piece.Both then
			table.insert(all, piece.Both)
			table.insert(all, mirror(piece.Both))
		else
			table.insert(all, piece)
		end
	end
	return all
end

local Pieces = {
	---------------------------------------------------------------- faces
	Eyes = both({
		{
			Both = {
				On = "Head",
				At = { 0.34, 0.12, 0.93 },
				Size = { 0.16, 0.12, 0.08 },
				Shape = "Ball",
				Paint = WHITE,
			},
		},
		{
			Both = {
				On = "Head",
				At = { 0.33, 0.12, 0.985 },
				Size = { 0.075, 0.09, 0.05 },
				Shape = "Ball",
				Paint = INK,
			},
		},
		{
			Both = {
				On = "Head",
				At = { 0.34, 0.12, 0.945 },
				Size = { 0.175, 0.135, 0.12 },
				Shape = "Ball",
				Paint = "Skin",
				Shade = 0.93,
				Part = "Lid",
			},
		},
	}),
	Nose = {
		{
			On = "Head",
			At = { 0, -0.06, 1.0 },
			Size = { 0.13, 0.17, 0.15 },
			Shape = "Ball",
			Paint = "Skin",
			Shade = 0.93,
		},
	},
	BigNose = {
		{
			On = "Head",
			At = { 0, -0.08, 1.02 },
			Size = { 0.17, 0.2, 0.2 },
			Shape = "Ball",
			Paint = "Skin",
			Shade = 0.9,
		},
	},
	Mouth = {
		{
			On = "Head",
			At = { 0, -0.44, 0.97 },
			Size = { 0.24, 0.035, 0.06 },
			Paint = rgb(112, 58, 52),
			Part = "Mouth",
		},
	},
	Ears = both({
		{
			Both = {
				On = "Head",
				At = { 1.0, 0.04, 0 },
				Size = { 0.1, 0.2, 0.14 },
				Shape = "Ball",
				Paint = "Skin",
				Shade = 0.93,
			},
		},
	}),
	Brows = both({
		{
			Both = {
				On = "Head",
				At = { 0.34, 0.33, 0.94 },
				Size = { 0.2, 0.045, 0.08 },
				Turn = { 0, -20, 4 },
				Paint = "Hair",
			},
		},
	}),
	BushyBrows = both({ -- raised at the outside: friendly
		{
			Both = {
				On = "Head",
				At = { 0.33, 0.35, 0.95 },
				Size = { 0.23, 0.07, 0.1 },
				Turn = { 0, -20, -9 },
				Paint = "Hair",
			},
		},
	}),
	WorriedBrows = both({
		{
			Both = {
				On = "Head",
				At = { 0.33, 0.35, 0.94 },
				Size = { 0.18, 0.04, 0.08 },
				Turn = { 0, -20, -16 },
				Paint = "Hair",
			},
		},
	}),
	HeavyBrows = both({
		{
			Both = {
				On = "Head",
				At = { 0.33, 0.31, 0.95 },
				Size = { 0.24, 0.07, 0.1 },
				Turn = { 0, -20, 3 },
				Paint = "Hair",
			},
		},
	}),
	Tired = both({ -- lines under the eyes
		{
			Both = {
				On = "Head",
				At = { 0.33, -0.04, 0.945 },
				Size = { 0.15, 0.03, 0.05 },
				Turn = { 0, -20, 0 },
				Paint = "Skin",
				Shade = 0.78,
			},
		},
	}),
	Glasses = both({
		{ On = "Head", At = { 0, 0.24, 1.04 }, Size = { 0.8, 0.035, 0.03 }, Paint = INK },
		{
			Both = {
				On = "Head",
				At = { 0.34, -0.03, 1.06 },
				Size = { 0.24, 0.025, 0.03 },
				Turn = { 0, -8, 0 },
				Paint = INK,
			},
		},
		{ Both = { On = "Head", At = { 0.57, 0.1, 1.04 }, Size = { 0.025, 0.13, 0.03 }, Paint = INK } },
		{
			Both = {
				On = "Head",
				At = { 0.12, 0.1, 1.06 },
				Detail = true,
				Size = { 0.025, 0.13, 0.03 },
				Paint = INK,
			},
		},
		{
			Both = {
				On = "Head",
				At = { 0.92, 0.24, 0.5 },
				Detail = true,
				Size = { 0.03, 0.035, 0.5 },
				Turn = { 0, 11, 0 },
				Paint = INK,
			},
		},
	}),

	---------------------------------------------------------------- hair
	ShortHair = {
		{
			On = "Head",
			At = { 0, 0.16, -0.12 },
			Size = { 1.05, 0.62, 1.0 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ On = "Head", At = { 0, 0.56, -0.02 }, Size = { 1.13, 0.88, 1.13 }, Shape = "Ball", Paint = "Hair" },
		{
			On = "Head",
			At = { 0.2, 0.86, 0.66 },
			Size = { 0.66, 0.24, 0.42 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 0, 0, -10 },
		},
	},
	MessyHair = {
		{
			On = "Head",
			At = { 0, 0.1, -0.13 },
			Size = { 1.07, 0.76, 1.0 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ On = "Head", At = { 0, 0.58, -0.02 }, Size = { 1.16, 0.94, 1.15 }, Shape = "Ball", Paint = "Hair" },
		{
			On = "Head",
			At = { -0.3, 0.8, 0.72 },
			Size = { 0.52, 0.34, 0.42 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 0, 0, 24 },
		},
		{
			On = "Head",
			At = { 0.32, 0.86, 0.68 },
			Size = { 0.54, 0.3, 0.44 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 0, 0, -22 },
		},
		{
			On = "Head",
			At = { 0.16, 1.28, -0.3 },
			Detail = true,
			Size = { 0.46, 0.26, 0.52 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 20, 0, 12 },
		},
		{
			On = "Head",
			At = { -0.5, 1.04, -0.42 },
			Detail = true,
			Size = { 0.4, 0.3, 0.46 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 0, 20, 30 },
		},
	},
	LongHair = both({
		{ On = "Head", At = { 0, 0.58, -0.02 }, Size = { 1.15, 0.92, 1.14 }, Shape = "Ball", Paint = "Hair" },
		{
			On = "Head",
			At = { 0, -0.12, -0.17 },
			Size = { 1.09, 0.95, 1.0 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ On = "Head", At = { 0, -0.95, -0.62 }, Size = { 1.0, 0.86, 0.5 }, Shape = "Ball", Paint = "Hair" },
		{
			Both = {
				On = "Head",
				At = { 0.52, 0.76, 0.6 },
				Size = { 0.54, 0.36, 0.46 },
				Shape = "Ball",
				Paint = "Hair",
				Turn = { 0, 0, -30 },
			},
		},
	}),
	BunHair = {
		{
			On = "Head",
			At = { 0, 0.14, -0.13 },
			Size = { 1.05, 0.66, 1.0 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ On = "Head", At = { 0, 0.56, -0.02 }, Size = { 1.13, 0.88, 1.13 }, Shape = "Ball", Paint = "Hair" },
		{ On = "Head", At = { 0, 1.1, -0.86 }, Size = { 0.44, 0.42, 0.44 }, Shape = "Ball", Paint = "Hair" },
	},
	OldHair = both({ -- what is left of it
		{
			Both = {
				On = "Head",
				At = { 0.86, 0.02, -0.32 },
				Size = { 0.24, 0.5, 0.66 },
				Shape = "Ball",
				Paint = "Hair",
			},
		},
		{ On = "Head", At = { 0, -0.1, -0.88 }, Size = { 0.86, 0.56, 0.28 }, Shape = "Ball", Paint = "Hair" },
	}),
	SleekHair = {
		{
			On = "Head",
			At = { 0, 0.12, -0.1 },
			Size = { 1.03, 0.66, 1.0 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ On = "Head", At = { 0, 0.62, -0.02 }, Size = { 1.07, 0.66, 1.1 }, Shape = "Ball", Paint = "Hair" },
		{
			On = "Head",
			At = { -0.34, 0.8, 0.62 },
			Size = { 0.6, 0.2, 0.5 },
			Shape = "Ball",
			Paint = "Hair",
			Turn = { 0, 0, 12 },
		},
	},
	Beard = both({
		{ On = "Head", At = { 0, -0.86, 0.5 }, Size = { 0.84, 0.36, 0.62 }, Shape = "Ball", Paint = "Hair" },
		{
			On = "Head",
			At = { 0, -0.8, 0.03 },
			Size = { 1.05, 0.22, 1.05 },
			Shape = "Cylinder",
			Paint = "Hair",
		},
		{ Both = { On = "Head", At = { 0.96, -0.34, 0.24 }, Size = { 0.09, 0.42, 0.26 }, Paint = "Hair" } },
		{ On = "Head", At = { 0, -0.29, 0.97 }, Size = { 0.42, 0.09, 0.14 }, Shape = "Ball", Paint = "Hair" },
	}),
	Moustache = both({
		{
			Both = {
				On = "Head",
				At = { 0.14, -0.29, 0.99 },
				Size = { 0.26, 0.13, 0.16 },
				Shape = "Ball",
				Turn = { 0, 0, -18 },
				Paint = "Hair",
			},
		},
	}),

	---------------------------------------------------------------- hats
	TruckerCap = {
		{
			On = "Head",
			At = { 0, 0.72, 0 },
			Size = { 1.09, 0.34, 1.09 },
			Shape = "Cylinder",
			Paint = rgb(66, 76, 60),
		},
		{
			On = "Head",
			At = { 0, 1.04, -0.02 },
			Size = { 1.07, 0.56, 1.07 },
			Shape = "Ball",
			Paint = rgb(66, 76, 60),
		},
		{
			On = "Head",
			At = { 0, 0.9, 0.72 },
			Detail = true,
			Size = { 0.7, 0.42, 0.42 },
			Shape = "Ball",
			Paint = rgb(214, 204, 178),
		},
		{
			On = "Head",
			At = { 0, 0.6, 1.3 },
			Size = { 0.86, 0.06, 0.8 },
			Shape = "Ball",
			Paint = rgb(48, 56, 46),
		},
	},
	Beanie = {
		{
			On = "Head",
			At = { 0, 0.56, -0.04 },
			Size = { 1.12, 0.26, 1.12 },
			Shape = "Cylinder",
			Paint = rgb(120, 62, 48),
			Shade = 0.82,
		},
		{
			On = "Head",
			At = { 0, 0.92, -0.06 },
			Size = { 1.08, 0.8, 1.08 },
			Shape = "Ball",
			Paint = rgb(120, 62, 48),
		},
	},
	FlatCap = {
		{
			On = "Head",
			At = { 0, 0.82, 0.02 },
			Size = { 1.14, 0.36, 1.16 },
			Shape = "Ball",
			Turn = { 6, 0, 0 },
			Paint = rgb(92, 84, 70),
		},
		{
			On = "Head",
			At = { 0, 0.66, 0.92 },
			Size = { 0.86, 0.09, 0.62 },
			Shape = "Ball",
			Turn = { 14, 0, 0 },
			Paint = rgb(76, 69, 58),
		},
	},

	---------------------------------------------------------------- clothes
	Collar = both({
		{
			Both = {
				On = "UpperTorso",
				At = { 0.2, 0.98, 0.72 },
				Size = { 0.2, 0.09, 0.34 },
				Turn = { -14, 0, -20 },
				Paint = "Shirt",
				Shade = 1.16,
			},
		},
		{
			On = "UpperTorso",
			At = { 0, 1.0, -0.42 },
			Size = { 0.62, 0.09, 0.36 },
			Paint = "Shirt",
			Shade = 1.16,
		},
	}),
	Buttons = {
		{ On = "UpperTorso", At = { 0, 0, 1.0 }, Size = { 0.05, 0.96, 0.03 }, Paint = "Shirt", Shade = 0.72 },
		{ On = "UpperTorso", At = { 0, 0.55, 1.03 }, Size = { 0.03, 0.035, 0.03 }, Paint = METAL },
		{ On = "UpperTorso", At = { 0, 0.1, 1.03 }, Size = { 0.03, 0.035, 0.03 }, Paint = METAL },
		{ On = "UpperTorso", At = { 0, -0.35, 1.03 }, Size = { 0.03, 0.035, 0.03 }, Paint = METAL },
	},
	Checks = { -- a work shirt
		{
			On = "UpperTorso",
			At = { 0, 0.42, 0 },
			Size = { 1.012, 0.07, 1.02 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "UpperTorso",
			At = { 0, -0.22, 0 },
			Size = { 1.012, 0.07, 1.02 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "UpperTorso",
			At = { 0, -0.8, 0 },
			Size = { 1.012, 0.07, 1.02 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "RightUpperArm",
			At = { 0, 0.1, 0 },
			Size = { 1.015, 0.09, 1.015 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "LeftUpperArm",
			At = { 0, 0.1, 0 },
			Size = { 1.015, 0.09, 1.015 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "RightUpperArm",
			At = { 0, -0.62, 0 },
			Size = { 1.015, 0.09, 1.015 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			On = "LeftUpperArm",
			At = { 0, -0.62, 0 },
			Size = { 1.015, 0.09, 1.015 },
			Paint = "Shirt",
			Shade = 0.62,
		},
	},
	Vest = both({
		{
			Both = {
				On = "UpperTorso",
				At = { 0.62, -0.04, 1.02 },
				Size = { 0.4, 0.98, 0.12 },
				Paint = rgb(72, 58, 44),
			},
		},
		{ On = "UpperTorso", At = { 0, -0.04, -1.02 }, Size = { 1.04, 0.98, 0.12 }, Paint = rgb(72, 58, 44) },
		{
			Both = {
				On = "UpperTorso",
				At = { 1.02, -0.32, 0 },
				Size = { 0.05, 0.7, 1.1 },
				Paint = rgb(72, 58, 44),
			},
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.62, -0.35, 1.13 },
				Detail = true,
				Size = { 0.26, 0.24, 0.05 },
				Paint = rgb(58, 46, 35),
			},
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.62, 1.0, 0 },
				Detail = true,
				Size = { 0.38, 0.06, 1.08 },
				Paint = rgb(72, 58, 44),
			},
		},
	}),
	OpenJacket = both({
		{
			Both = {
				On = "UpperTorso",
				At = { 0.66, 0, 1.03 },
				Size = { 0.36, 1.02, 0.1 },
				Paint = "Shirt",
				Shade = 0.62,
			},
		},
		{
			On = "UpperTorso",
			At = { 0, 0, -1.02 },
			Size = { 1.03, 1.02, 0.09 },
			Paint = "Shirt",
			Shade = 0.62,
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 1.02, -0.3, 0 },
				Size = { 0.05, 0.72, 1.08 },
				Paint = "Shirt",
				Shade = 0.62,
			},
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.66, 1.01, 0 },
				Detail = true,
				Size = { 0.37, 0.06, 1.08 },
				Paint = "Shirt",
				Shade = 0.62,
			},
		},
		{
			Both = {
				On = "RightUpperArm",
				At = { 0, 0.05, 0 },
				Size = { 1.05, 1.0, 1.05 },
				Paint = "Shirt",
				Shade = 0.62,
			},
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.4, 0.62, 1.12 },
				Detail = true,
				Size = { 0.13, 0.46, 0.06 },
				Turn = { 0, 0, 10 },
				Paint = "Shirt",
				Shade = 0.5,
			},
		},
	}),
	Sleeves = both({ -- long ones
		{ Both = { On = "RightLowerArm", At = { 0, 0.12, 0 }, Size = { 1.06, 0.9, 1.06 }, Paint = "Shirt" } },
		{
			Both = {
				On = "RightLowerArm",
				At = { 0, -0.72, 0 },
				Detail = true,
				Size = { 1.1, 0.14, 1.1 },
				Paint = "Shirt",
				Shade = 0.82,
			},
		},
	}),
	JacketSleeves = both({
		{
			Both = {
				On = "RightLowerArm",
				At = { 0, 0.1, 0 },
				Size = { 1.07, 0.92, 1.07 },
				Paint = "Shirt",
				Shade = 0.62,
			},
		},
		{
			Both = {
				On = "RightLowerArm",
				At = { 0, -0.76, 0 },
				Detail = true,
				Size = { 1.03, 0.12, 1.03 },
				Paint = WHITE,
				Shade = 0.86,
			},
		},
	}),
	RolledSleeves = both({
		{
			Both = {
				On = "RightUpperArm",
				At = { 0, -0.86, 0 },
				Size = { 1.1, 0.18, 1.1 },
				Paint = "Shirt",
				Shade = 0.82,
			},
		},
	}),
	Hood = both({
		{
			On = "UpperTorso",
			At = { 0, 0.94, -0.82 },
			Size = { 0.74, 0.46, 0.66 },
			Shape = "Ball",
			Paint = "Shirt",
			Shade = 0.88,
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.14, 0.62, 1.03 },
				Detail = true,
				Size = { 0.03, 0.34, 0.04 },
				Paint = WHITE,
			},
		},
		{
			On = "UpperTorso",
			At = { 0, -0.52, 1.02 },
			Detail = true,
			Size = { 0.62, 0.3, 0.07 },
			Paint = "Shirt",
			Shade = 0.88,
		},
	}),
	Tie = {
		{ On = "UpperTorso", At = { 0, 0.88, 1.03 }, Size = { 0.1, 0.1, 0.08 }, Paint = rgb(70, 34, 38) },
		{ On = "UpperTorso", At = { 0, 0.26, 1.02 }, Size = { 0.12, 0.62, 0.05 }, Paint = rgb(70, 34, 38) },
	},
	Scarf = {
		{
			On = "UpperTorso",
			At = { 0, 0.94, 0.1 },
			Size = { 0.72, 0.16, 1.44 },
			Shape = "Cylinder",
			Paint = rgb(96, 44, 48),
		},
		{
			On = "UpperTorso",
			At = { 0.22, 0.5, 1.08 },
			Size = { 0.17, 0.56, 0.1 },
			Turn = { 0, 0, 4 },
			Paint = rgb(96, 44, 48),
			Shade = 0.88,
		},
	},
	Backpack = both({
		{ On = "UpperTorso", At = { 0, 0.02, -1.62 }, Size = { 0.76, 0.98, 0.56 }, Paint = rgb(88, 74, 52) },
		{
			On = "UpperTorso",
			At = { 0, -0.3, -2.3 },
			Detail = true,
			Size = { 0.52, 0.42, 0.18 },
			Paint = rgb(70, 59, 42),
		},
		{
			On = "UpperTorso",
			At = { 0, 1.1, -1.5 },
			Detail = true,
			Size = { 0.82, 0.18, 0.4 },
			Shape = "Rod",
			Paint = rgb(120, 118, 108),
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.5, 0.18, 1.03 },
				Size = { 0.13, 0.86, 0.05 },
				Paint = rgb(62, 52, 38),
			},
		},
		{
			Both = {
				On = "UpperTorso",
				At = { 0.5, 1.02, 0 },
				Detail = true,
				Size = { 0.13, 0.05, 1.08 },
				Paint = rgb(62, 52, 38),
			},
		},
	}),
	Belt = {
		{ On = "LowerTorso", At = { 0, 0.55, 0 }, Size = { 1.02, 0.42, 1.03 }, Paint = LEATHER },
		{
			On = "LowerTorso",
			At = { 0, 0.55, 1.05 },
			Detail = true,
			Size = { 0.14, 0.4, 0.05 },
			Paint = METAL,
		},
	},
	Shoes = both({
		{ Both = { On = "RightFoot", At = { 0, -0.74, 0.18 }, Size = { 1.04, 0.28, 1.24 }, Paint = RUBBER } },
		{
			Both = {
				On = "RightFoot",
				At = { 0, 0.0, 1.05 },
				Size = { 0.94, 0.62, 0.34 },
				Paint = rgb(52, 46, 42),
			},
		},
	}),
	Boots = both({
		{
			Both = {
				On = "RightFoot",
				At = { 0, -0.7, 0.2 },
				Detail = true,
				Size = { 1.1, 0.34, 1.32 },
				Paint = RUBBER,
			},
		},
		{
			Both = {
				On = "RightFoot",
				At = { 0, 0.1, 0.2 },
				Size = { 1.02, 0.84, 1.22 },
				Paint = LEATHER,
				Shade = 1.15,
			},
		},
		{
			Both = {
				On = "RightLowerLeg",
				At = { 0, -0.72, 0 },
				Size = { 1.06, 0.36, 1.06 },
				Paint = LEATHER,
				Shade = 1.15,
			},
		},
	}),
	Cuffs = both({ -- of the trousers
		{
			Both = {
				On = "RightLowerLeg",
				At = { 0, -0.86, 0 },
				Size = { 1.07, 0.12, 1.07 },
				Paint = "Pants",
				Shade = 0.8,
			},
		},
	}),
	-- Two dim lamps. The server's own eyes are one simple bar, for players without this.
	LampEyes = both({
		{
			Both = {
				On = "Head",
				At = { 0.34, 0.14, 0.9 },
				Size = { 0.26, 0.085, 0.1 },
				Shape = "Ball",
				Turn = { 0, -20, -9 },
				Paint = rgb(236, 232, 210),
				Glows = true,
			},
		},
	}),
	StationCap = { -- until the detailed one is imported
		{
			On = "Head",
			At = { 0, 0.66, 0 },
			Size = { 1.12, 0.26, 1.12 },
			Shape = "Cylinder",
			Paint = rgb(46, 44, 46),
		},
		{
			On = "Head",
			At = { 0, 1.12, 0.06 },
			Size = { 1.34, 0.36, 1.36 },
			Shape = "Ball",
			Turn = { 8, 0, 0 },
			Paint = rgb(98, 34, 30),
			Shade = 0.8,
		},
		{
			On = "Head",
			At = { 0, 0.56, 1.1 },
			Size = { 0.9, 0.05, 0.62 },
			Shape = "Ball",
			Turn = { 12, 0, 0 },
			Paint = rgb(24, 23, 25),
		},
		{ On = "Head", At = { 0, 0.86, 1.14 }, Size = { 0.16, 0.16, 0.06 }, Shape = "Ball", Paint = METAL },
	},
	Fingers = both({ -- longer than they should be
		{
			Both = {
				On = "RightHand",
				At = { 0.62, -1.5, 0.1 },
				Size = { 0.13, 1.9, 0.14 },
				Turn = { 4, 0, 5 },
				Paint = "Skin",
			},
		},
		{
			Both = {
				On = "RightHand",
				At = { 0.2, -1.8, 0.1 },
				Size = { 0.13, 2.3, 0.14 },
				Turn = { 7, 0, 1 },
				Paint = "Skin",
			},
		},
		{
			Both = {
				On = "RightHand",
				At = { -0.22, -1.75, 0.1 },
				Size = { 0.13, 2.2, 0.14 },
				Turn = { 5, 0, -1 },
				Paint = "Skin",
			},
		},
		{
			Both = {
				On = "RightHand",
				At = { -0.64, -1.4, 0.1 },
				Size = { 0.13, 1.7, 0.14 },
				Turn = { 3, 0, -5 },
				Paint = "Skin",
			},
		},
	}),
}

local BROWNS = { rgb(58, 40, 30), rgb(92, 62, 40), rgb(34, 28, 27), rgb(126, 92, 58) }

local Outfits = {
	Trucker = {
		Hair = { rgb(72, 50, 36), rgb(120, 112, 104), rgb(40, 32, 30) },
		Wears = {
			"Eyes",
			"BigNose",
			"Mouth",
			"Ears",
			"HeavyBrows",
			"Checks",
			"Collar",
			"RolledSleeves",
			"Belt",
			"Boots",
			{ { "TruckerCap", "Beard" }, { "TruckerCap", "Moustache", "Tired" }, { "ShortHair", "Beard" } },
			{ { "Vest" }, { "Buttons" }, { "Vest" } },
		},
	},
	Local = {
		Hair = { rgb(150, 140, 130), rgb(92, 62, 40), rgb(58, 40, 30), rgb(168, 128, 76) },
		Wears = {
			"Eyes",
			"Nose",
			"Mouth",
			"Ears",
			"Brows",
			"Sleeves",
			"Shoes",
			"Cuffs",
			{ { "Beanie" }, { "BunHair", "Glasses" }, { "ShortHair" }, { "LongHair" } },
			{ { "Scarf", "Buttons" }, { "Buttons", "Collar" }, { "Buttons", "Tired", "Collar" } },
		},
	},
	Traveler = {
		Hair = BROWNS,
		Wears = {
			"Eyes",
			"Nose",
			"Mouth",
			"Ears",
			"Brows",
			"Hood",
			"Sleeves",
			"Backpack",
			"Shoes",
			{ { "MessyHair" }, { "LongHair" }, { "BunHair" }, { "MessyHair", "Glasses" } },
		},
	},
	Earl = {
		Hair = { rgb(214, 210, 202) },
		Wears = {
			"Eyes",
			"BigNose",
			"Mouth",
			"Ears",
			"BushyBrows",
			"OldHair",
			"Moustache",
			"Glasses",
			"FlatCap",
			"OpenJacket",
			"Sleeves",
			"Tie",
			"Belt",
			"Shoes",
		},
	},
	-- Everything about him is neat, and he never blinks.
	Stranger = {
		Hair = { rgb(26, 24, 26) },
		NeverBlinks = true,
		Wears = {
			"Eyes",
			"Nose",
			"Mouth",
			"Ears",
			"WorriedBrows",
			"SleekHair",
			"OpenJacket",
			"JacketSleeves",
			"Tie",
			"Shoes",
		},
	},
	-- His name tag and his detailed cap come from the server.
	Attendant = {
		Hair = { rgb(20, 20, 22) },
		Hides = "Eyes",
		Without = { AttendantCap = "StationCap" },
		Wears = { "LampEyes", "Collar", "Buttons", "Sleeves", "Belt", "Fingers", "Shoes" },
	},
	Freed = {
		Hair = { rgb(196, 190, 182) },
		Without = { AttendantCap = "StationCap" },
		Wears = {
			"Eyes",
			"BigNose",
			"Mouth",
			"Ears",
			"WorriedBrows",
			"Tired",
			"OldHair",
			"Moustache",
			"Collar",
			"Buttons",
			"Sleeves",
			"Belt",
			"Boots",
		},
	},
}

-- The people of the motel and the coffee counter, for as long as their detailed bodies have not been imported.
for name, wears in
	{
		Arthur = { "Nose", "Brows", "Tired", "ShortHair", "Collar", "Buttons", "Belt", "Shoes" },
		Tomasz = {
			"BigNose",
			"HeavyBrows",
			"Tired",
			"TruckerCap",
			"Checks",
			"Collar",
			"RolledSleeves",
			"Belt",
			"Boots",
		},
		Maren = { "Nose", "Brows", "Tired", "BunHair", "Collar", "Buttons", "Shoes" },
		Ray = { "BigNose", "HeavyBrows", "ShortHair", "Collar", "RolledSleeves", "Belt", "Boots" },
		Elena = { "Nose", "Brows", "Tired", "BunHair", "Buttons", "Sleeves", "Shoes" },
		Briggs = { "BigNose", "BushyBrows", "OldHair", "FlatCap", "OpenJacket", "Sleeves", "Shoes" },
		Sienna = { "Nose", "WorriedBrows", "LongHair", "Hood", "Sleeves", "Boots" },
		Dale = { "BigNose", "HeavyBrows", "ShortHair", "Collar", "Buttons", "Sleeves", "Belt", "Boots" },
	}
do
	for _, face in { "Eyes", "Mouth", "Ears" } do
		table.insert(wears, face)
	end
	Outfits[name] =
		{ Hair = { if name == "Briggs" then rgb(206, 202, 194) else rgb(74, 62, 54) }, Wears = wears }
end

return table.freeze({
	Pieces = table.freeze(Pieces),
	Outfits = table.freeze(Outfits),
	-- Left out for players who chose fewer effects. Nothing here tells one person from another.
	Details = table.freeze({
		Buttons = true,
		Checks = true,
		Cuffs = true,
		Ears = true,
		Fingers = true,
		RolledSleeves = true,
		Shoes = true,
		Tired = true,
	}),
	BlinkEvery = { 2.4, 6.5 }, -- seconds
	BlinkSeconds = 0.13,
	SyllableSeconds = 0.17, -- how often the mouth opens or closes while talking
	SecondsPerLetter = 0.045,
})
