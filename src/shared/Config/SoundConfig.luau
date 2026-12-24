--[[
	Sound slots. Empty slots are silent. To fill one, find a sound in the Creator Store that you are
	allowed to use, and paste its id, e.g. Id = "rbxassetid://1234567890".
	Everything a sound tells the player is also shown on screen.
]]
local function slot(volume: number)
	return { Id = "", Volume = volume, Speed = 1 }
end

return table.freeze({
	Warning = slot(0.6), -- something is about to happen
	PowerOff = slot(0.9),
	PowerOn = slot(0.8),
	Crash = slot(0.7), -- items falling off a shelf
	DoorOpens = slot(0.8), -- the rear exit
	Seen = slot(1), -- the Attendant has noticed someone
	Caught = slot(1),
	ReportRight = slot(0.6),
	ReportWrong = slot(0.6),

	Start = slot(0.6), -- the button on the title screen

	-- Loops
	Title = slot(0.5), -- music for the title screen
	Heartbeat = slot(0.7), -- while hunted; faster while chased
	Static = slot(0.3), -- while watching the cameras
})
