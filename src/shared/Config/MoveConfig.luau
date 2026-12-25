--[[
	How players move. Speeds are in studs a second and the server sets them; the player's own device only starts
	them a moment earlier. The Attendant chases at 12.5 (EntityConfig), so walking is always enough to get away
	and running out of breath never gets anybody caught.
]]
return table.freeze({
	Speeds = table.freeze({ Walk = 14, Sprint = 18, Crouch = 7 }),
	Paces = table.freeze({ "Walk", "Sprint", "Crouch" }), -- as they are sent to the server, by number
	-- How fast the speed itself changes, in studs a second each second: quick, but never a jerk.
	Quicker = 16,
	Slower = 34,

	-- Breath, from 1 to 0
	SprintSeconds = 7, -- from full to empty
	RecoverSeconds = 9, -- from empty to full
	RecoverWait = 0.8, -- seconds before it begins to come back
	Again = 0.3, -- so much is needed to start again after it was empty
	Slack = 1.2, -- seconds more that the server allows, for a slow connection

	CrouchEyes = 1.2, -- studs the eyes go down, and with them what the Attendant can see of a player
	StopSeconds = 0.35, -- standing still this long ends a sprint that was switched on
})
