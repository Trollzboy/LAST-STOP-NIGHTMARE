--[[
	Puts the game's sounds into a test place and says what a player hears. Used by tests/sound and
	tools/audio/listen.
]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Hear = {}

-- [file name] = { seconds, loop, stereo, loudness, peak }. Written by tools/audio/make.py. Those with `file` are
-- not files of their own but parts of that one.
Hear.Levels = serde.decode("json", fs.readFile("assets/audio/levels.json"))

-- As Studio leaves them: one Sound for each file, in a folder. `keep` leaves some out.
function Hear.import(engine, keep: ((string) -> boolean)?)
	local folder = engine.create("Folder")
	folder.Name = "LastStopSounds"
	local number = 0
	for name, level in Hear.Levels do
		number += 1
		if not level.file and (not keep or keep(name)) then
			local sound = engine.create("Sound")
			sound.Name = name
			sound.SoundId = `rbxassetid://{9000 + number}`
			sound.Parent = folder
			engine.soundSeconds[sound.SoundId] = level.seconds
		end
	end
	folder.Parent = engine.workspace
	return folder
end

-- What was started since `from`: { [file name without its number] = how often }, for one player.
function Hear.since(engine, from: number, player: any): { [string]: number }
	local found = {}
	for _, start in engine.heard do
		if start.at >= from and start.owner == player then
			local name = start.file:gsub("%d$", "")
			found[name] = (found[name] or 0) + 1
		end
	end
	return found
end

return Hear
