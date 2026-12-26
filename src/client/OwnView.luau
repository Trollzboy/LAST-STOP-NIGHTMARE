--[[
	What the player's own eyes and hands share, so that they never disagree: where the eyes are, what the player
	is doing with their legs, and where a carried box is held. EyeController and MoveController write it.
]]
local OwnView = {
	-- The eyes in the space of a body that faces where the player looks. nil while the player does not look
	-- through them: on the title, at the cameras, in a hiding place, lying on the floor.
	eye = nil :: CFrame?,
	pace = "Walk", -- before the server has heard of it
	isLit = false, -- the flashlight, the same
	hasFist = false, -- a closed hand is drawn around the flashlight, in place of the own left one
	winded = 0, -- 0 to 1
	effort = { crouch = 0, bend = 0 }, -- see Figure
	steps = 0, -- of the own feet
	-- Lower than others see it, so that it does not stand in the player's way. From the root part.
	box = { at = Vector3.new(0, -0.38, -1.38), half = 1, grip = Vector3.new(0, 0.62, -0.1) },
	-- A tray is held higher, so that they see what is on it.
	tray = { at = Vector3.new(0, 0.42, -1.75), half = 0.9, grip = Vector3.new(0, -0.05, 0.25) },
	-- A car part is thick and heavy, so it is lower again.
	part = { at = Vector3.new(0, -0.05, -1.75), half = 0.85, grip = Vector3.new(0, -0.15, 0.25) },
	-- So is a pile of linen.
	linen = { at = Vector3.new(0, 0.02, -1.7), half = 0.75, grip = Vector3.new(0, -0.05, 0.2) },
}

return OwnView
