--[[
	Every sound of the game. The files are in assets/audio, and docs/SOUND.md says how to bring them into Studio.
	Until then the game is silent and works the same: everything a sound tells the player is also shown on screen.

	  Files    one or more files. With several, a different one is heard each time
	  Until    the file that is played for as long as none of these has been uploaded
	  Group    one of Groups below
	  Level    loudness in dB. 0 is as in the file, -6 is clearly softer, -20 is very soft. All files are equally
	           loud to begin with, so these numbers are the whole mix
	  Pitch    how much its pitch may differ each time: 0.05 is a little
	  Speed    1 is as in the file; lower is slower and deeper
	  Near     it is somewhere in the world: full loudness within so many studs...
	  Far      ...and silent from here on
	  Where    the map tag of the thing it comes from, for sounds that are always at the same thing
	  Through  how much of what walls take is taken from it, from 0 to 1. Low for what everybody has to hear
	  Gap      seconds before it may be heard again
	  Ducks    how far it pushes the background down while it is heard, in dB
	  IsSudden softer for players who choose softer sudden sounds
	  Caption  the words for players who choose sound captions
	  Wide     a loop that is all around: one on the left and one on the right, never in step
	  Loop     repeats until it is stopped. Fade: seconds it takes to come and go
]]
local MapTags = require("./MapTags")

local SoundConfig = {}

-- Uploaded by tools/audio/upload. To use another sound for one of the files, change its id there:
-- for example StepTile1 = "rbxassetid://1234567890".
SoundConfig.Ids = require("./SoundIds") :: { [string]: string }

-- Sounds that are parts of one longer file, with the seconds they begin and end at. Written by tools/audio/make.py.
SoundConfig.Regions = require("./SoundRegions") :: { [string]: { File: string, From: number, To: number } }

-- Most: how many sounds of a group can be heard at once. IsBackground: goes with the option "Background sound".
SoundConfig.Groups = table.freeze({
	Music = { Level = 0, IsBackground = true },
	Ambience = { Level = 0, IsBackground = true, Most = 3 },
	Machines = { Level = 0, IsBackground = true },
	World = { Level = 2, Most = 10 },
	Steps = { Level = 3, Most = 8 },
	Alerts = { Level = 0 },
	Self = { Level = 0 },
	Interface = { Level = 0, Most = 4 },
})

-- The names of a file, or of its versions: files("Owl", 2) is Owl1 and Owl2.
local function files(name: string, count: number): { string }
	if count == 1 then
		return { name }
	end
	local list = {}
	for i = 1, count do
		list[i] = `{name}{i}`
	end
	return list
end

SoundConfig.Sounds = {
	---------------------------------------------------------------- the night speaks. Names the server uses
	Warning = {
		Files = files("Warning", 1),
		Group = "Alerts",
		Level = -4,
		Ducks = -7,
	},
	-- "The birds outside have gone quiet." See Hush in Logic/Ambience.
	Hush = {
		Files = files("Warning", 1),
		Group = "Alerts",
		Level = -6,
		Speed = 0.8,
		Ducks = -14,
	},
	PowerOff = { Files = files("PowerOff", 1), Group = "Alerts", Level = -3, Ducks = -10, IsSudden = true },
	PowerOn = { Files = files("PowerOn", 1), Group = "Alerts", Level = -5, Ducks = -4 },
	Crash = {
		Files = files("Crash", 1),
		Group = "Alerts",
		Level = -2,
		Near = 26,
		Far = 170,
		Where = MapTags.Shelf,
		Through = 0.35,
		Ducks = -6,
		IsSudden = true,
		Caption = "Something falls over",
	},
	Lock = {
		Files = files("Lock", 1),
		Group = "Alerts",
		Level = -1,
		Near = 40,
		Far = 260,
		Where = MapTags.RearDoor,
		Through = 0.3,
		Ducks = -9,
		Caption = "A lock turns",
	},
	DoorOpens = {
		Files = files("RearDoor", 1),
		Group = "Alerts",
		Level = -2,
		Near = 40,
		Far = 260,
		Where = MapTags.RearDoor,
		Through = 0.3,
		Ducks = -6,
		IsSudden = true,
		Caption = "The rear exit creaks open",
	},
	CamerasFail = {
		Files = files("CameraLost", 1),
		Group = "Alerts",
		Level = -1,
		Near = 40,
		Far = 260,
		Where = MapTags.SecurityConsole,
		Through = 0.3,
		Ducks = -7,
		Caption = "The cameras crackle",
	},
	Seen = { Files = files("Seen", 1), Group = "Alerts", Level = -1, Ducks = -10, IsSudden = true },
	Caught = { Files = files("Caught", 1), Group = "Alerts", Level = 0, Ducks = -16, IsSudden = true },
	-- The face of the jumpscare. With "Caught", which is heard at the same moment, also without it
	Scream = { Files = files("Scream", 1), Group = "Alerts", Level = -1, Ducks = -16, IsSudden = true },
	ReportRight = { Files = files("Right", 1), Group = "Alerts", Level = -7 },
	ReportWrong = { Files = files("Wrong", 1), Group = "Alerts", Level = -7 },

	NightBegins = { Files = files("NightBegins", 1), Group = "Alerts", Level = -5, Ducks = -6 },
	Hour = { Files = files("Hour", 1), Group = "Alerts", Level = -10 },
	Survived = { Files = files("Survived", 1), Group = "Alerts", Level = -5, Ducks = -12 },
	Failed = { Files = files("Failed", 1), Group = "Alerts", Level = -5, Ducks = -12 },
	Heartbeat = { Files = files("Heartbeat", 1), Group = "Self", Level = -4.5 },

	---------------------------------------------------------------- the player's own body. Nobody else hears it
	Winded = { Files = files("Winded", 1), Group = "Self", Level = -9, Loop = true, Fade = 1.1 },
	Gasp = { Files = files("Gasp", 1), Group = "Self", Level = -12, Pitch = 0.05, Gap = 9 },
	Cloth = { Files = files("Cloth", 1), Group = "Self", Level = -21, Pitch = 0.12, Gap = 0.25 },
	TorchOn = { Files = files("Torch", 1), Group = "Self", Level = -15, Pitch = 0.02 },
	TorchOff = { Files = files("Torch", 1), Group = "Self", Level = -16, Speed = 0.84, Pitch = 0.02 },

	---------------------------------------------------------------- the background. Not somewhere: all around
	Title = { Files = files("Title", 1), Group = "Music", Level = -1, Loop = true, Fade = 2.5 },
	BedNight = { Files = files("BedNight", 1), Group = "Ambience", Level = -6, Loop = true, Fade = 1.2 },
	Crickets = { Files = files("Crickets", 1), Group = "Ambience", Level = -13, Loop = true, Fade = 1.2 },
	BedStore = { Files = files("BedStore", 1), Group = "Ambience", Level = -7, Loop = true, Fade = 0.9 },
	BedBack = { Files = files("BedBack", 1), Group = "Ambience", Level = -7, Loop = true, Fade = 0.9 },
	BedLobby = { Files = files("BedLobby", 1), Group = "Ambience", Level = -7, Loop = true, Fade = 0.9 },
	BedDread = { Files = files("BedDread", 1), Group = "Ambience", Level = -5, Loop = true, Fade = 4 },
	BedHunt = { Files = files("BedHunt", 1), Group = "Ambience", Level = -2, Loop = true, Fade = 0.8 },
	-- The weather. The nearest parts of it come from the windows; see WeatherConfig for how hard it rains
	Rain = { Files = files("Rain", 1), Group = "Ambience", Wide = true, Level = -8, Loop = true, Fade = 2 },
	RainRoof = { Files = files("RainRoof", 1), Group = "Ambience", Level = -11, Loop = true, Fade = 1.2 },
	RainGlass = {
		Files = files("RainGlass", 1),
		Group = "Ambience",
		Level = -14,
		Near = 8,
		Far = 40,
		Fade = 1.5,
	},
	Drips = { Files = files("Drips", 1), Group = "Ambience", Wide = true, Level = -15, Loop = true, Fade = 3 },
	WindTrees = {
		Files = files("WindTrees", 1),
		Group = "Ambience",
		Wide = true,
		Level = -10,
		Loop = true,
		Fade = 2,
	},
	-- A car on the new highway, far behind the trees
	Highway = {
		Files = files("Highway", 1),
		Group = "Ambience",
		Level = -10,
		Near = 170,
		Far = 900,
		Fade = 2,
	},
	Static = { Files = files("Static", 1), Group = "World", Level = -13, Loop = true, Fade = 0.15 },
	-- Dale's radio, which answers steps, and a payphone off the hook. See ResidentController.
	Radio = { Files = files("Static", 1), Group = "World", Level = -20, Near = 5, Far = 26, Fade = 0.03 },
	DialTone = { Files = files("DialTone", 1), Group = "World", Level = -19, Near = 4, Far = 24 },

	---------------------------------------------------------------- now and then. See Rare below
	Owl = {
		Files = files("Owl", 2),
		Group = "Ambience",
		Level = -4,
		Pitch = 0.03,
		Near = 60,
		Far = 320,
		Through = 0.5,
	},
	Gust = { Files = files("Gust", 1), Group = "Ambience", Level = -8, Pitch = 0.14, Near = 26, Far = 220 },
	Creak = { Files = files("Creak", 1), Group = "Ambience", Level = -8, Pitch = 0.1, Near = 24, Far = 150 },
	Tick = { Files = files("Tick", 1), Group = "Ambience", Level = -15, Pitch = 0.15, Near = 14, Far = 60 },
	Pipe = { Files = files("Pipe", 1), Group = "Ambience", Level = -12, Pitch = 0.1, Near = 14, Far = 80 },
	Compressor = {
		Files = files("Compressor", 1),
		Group = "Ambience",
		Level = -13,
		Pitch = 0.05,
		Near = 12,
		Far = 70,
	},

	Thunder = {
		Files = files("Thunder", 2),
		Group = "Ambience",
		Level = -5,
		Pitch = 0.08,
		Near = 160,
		Far = 900,
		Through = 0.6,
		Caption = "Thunder, far away",
	},
	Groan = { Files = files("Groan", 2), Group = "Ambience", Level = -11, Pitch = 0.08, Near = 20, Far = 110 },

	---------------------------------------------------------------- quiet scares. See UneaseConfig
	GhostTile = {
		Files = files("StepTile", 4),
		Group = "Steps",
		Level = -10,
		Speed = 0.94,
		Pitch = 0.04,
		Near = 13,
		Far = 90,
		Through = 0.55,
		Caption = "Footsteps",
	},
	GhostStone = {
		Files = files("StepStone", 4),
		Group = "Steps",
		Level = -10,
		Speed = 0.94,
		Pitch = 0.04,
		Near = 13,
		Far = 90,
		Through = 0.55,
		Caption = "Footsteps",
	},
	Clang = {
		Files = files("Clang", 2),
		Group = "World",
		Level = -9,
		Pitch = 0.08,
		Near = 22,
		Far = 170,
		Through = 0.6,
		Caption = "Metal, somewhere outside",
	},
	Knock = {
		Files = files("Knock", 2),
		Group = "World",
		Level = -10,
		Pitch = 0.03,
		Near = 14,
		Far = 90,
		Through = 0.5,
		Caption = "A knock",
	},
	Rattle = {
		Files = files("Rattle", 1),
		Group = "World",
		Level = -11,
		Pitch = 0.06,
		Near = 20,
		Far = 150,
		Through = 0.6,
		Caption = "Something rattles",
	},
	Ajar = {
		Files = files("Ajar", 1),
		Group = "World",
		Level = -14,
		Pitch = 0.05,
		Near = 12,
		Far = 70,
		Caption = "A hinge creaks",
	},
	Dying = { Files = files("Dying", 1), Group = "World", Level = -9, Pitch = 0.05, Near = 26, Far = 190 },

	---------------------------------------------------------------- the three ghosts. See GhostController
	GhostHum = {
		Files = files("GhostHum", 1),
		Group = "World",
		Level = -13,
		Fade = 2,
		Near = 8,
		Far = 72,
	},
	CoatDrag = {
		Files = files("CoatDrag", 2),
		Group = "World",
		Level = -9,
		Pitch = 0.06,
		Near = 8,
		Far = 72,
		Caption = "Wet cloth drags over the ground",
	},
	CaseLatch = {
		Files = files("CaseLatch", 1),
		Group = "World",
		Level = -12,
		Pitch = 0.03,
		Near = 8,
		Far = 72,
		Caption = "The latch of a case",
	},
	CoatHiss = {
		Files = files("CoatHiss", 1),
		Group = "World",
		Level = -11,
		Pitch = 0.05,
		Near = 8,
		Far = 72,
		Caption = "Cloth rustles",
	},
	BareStep = {
		Files = files("BareStep", 3),
		Group = "World",
		Level = -12,
		Pitch = 0.06,
		Near = 8,
		Far = 60,
		Caption = "Bare feet",
	},
	NearBreath = {
		Files = files("NearBreath", 1),
		Level = -13,
		Group = "Self",
		Pitch = 0.05,
		Caption = "Somebody breathes out, right behind you",
	},
	Bedspring = {
		Files = files("Bedspring", 2),
		Group = "World",
		Level = -12,
		Pitch = 0.06,
		Near = 8,
		Far = 72,
		Caption = "Bedsprings creak",
	},
	WrenchTap = {
		Files = files("WrenchTap", 2),
		Group = "World",
		Level = -11,
		Pitch = 0.02,
		Near = 8,
		Far = 72,
		Caption = "Tapping on metal",
	},
	Wheeze = {
		Files = files("Wheeze", 1),
		Group = "World",
		Level = -14,
		Pitch = 0.06,
		Near = 7,
		Far = 46,
		Caption = "Somebody wheezes",
	},
	Hydraulic = {
		Files = files("Hydraulic", 1),
		Group = "World",
		Level = -11,
		Pitch = 0.05,
		Near = 8,
		Far = 72,
		Caption = "A hiss of air",
	},
	GhostGone = {
		Files = files("GhostGone", 1),
		Group = "World",
		Level = -10,
		Pitch = 0.04,
		Near = 10,
		Far = 72,
		Caption = "A breath of cold air",
	},

	---------------------------------------------------------------- the three creatures. See CreatureController
	-- The warnings of two of them. The payphone is heard from everywhere, and tells where it is.
	KeyRing = {
		Files = files("KeyRing", 1),
		Group = "Alerts",
		Level = -5,
		Ducks = -7,
		Caption = "Keys jingle at the motel",
	},
	PhoneRings = {
		Files = files("PhoneRing", 1),
		Group = "Alerts",
		Level = -3,
		Pitch = 0,
		Near = 34,
		Far = 320,
		Where = MapTags.Payphone,
		Through = 0.3,
		Ducks = -5,
		Caption = "A payphone rings",
	},
	KeysJingle = {
		Files = files("KeysJingle", 3),
		Group = "World",
		Level = -12,
		Pitch = 0.06,
		Near = 9,
		Far = 72,
		Caption = "Keys jingle",
	},
	LegDrag = {
		Files = files("LegDrag", 2),
		Group = "World",
		Level = -13,
		Pitch = 0.06,
		Near = 8,
		Far = 60,
		Caption = "Something is dragged along",
	},
	LockTry = {
		Files = files("LockTry", 2),
		Group = "World",
		Level = -8,
		Pitch = 0.03,
		Near = 10,
		Far = 72,
		Caption = "Somebody tries a lock",
	},
	CopperHum = {
		Files = files("CopperHum", 1),
		Group = "World",
		Level = -12,
		Fade = 1.6,
		Near = 9,
		Far = 72,
		Caption = "A hum, like wires in a wall",
	},
	GlassTick = {
		Files = files("GlassTick", 3),
		Group = "World",
		Level = -14,
		Pitch = 0.04,
		Near = 8,
		Far = 60,
		Caption = "Glass ticks",
	},
	MeterTick = {
		Files = files("MeterTick", 1),
		Group = "World",
		Level = -7,
		Pitch = 0.02,
		Near = 12,
		Far = 90,
		Caption = "A meter ticks, faster and faster",
	},
	PhoneLine = {
		Files = files("PhoneLine", 1),
		Group = "World",
		Level = -12,
		Fade = 1.6,
		Near = 8,
		Far = 72,
		Caption = "The tone of an open line",
	},
	PhoneStatic = {
		Files = files("PhoneStatic", 2),
		Group = "World",
		Level = -11,
		Pitch = 0.04,
		Near = 8,
		Far = 72,
		Caption = "A line crackles, as if somebody were about to speak",
	},
	KnuckleDrag = {
		Files = files("KnuckleDrag", 3),
		Group = "World",
		Level = -9,
		Pitch = 0.05,
		Near = 9,
		Far = 72,
		Caption = "Something drags itself along",
	},

	---------------------------------------------------------------- machines and cars. See Machines below
	Cooler = { Files = files("Cooler", 1), Group = "Machines", Level = -9, Near = 7, Far = 55 },
	Neon = { Files = files("Neon", 1), Group = "Machines", Level = -14, Near = 9, Far = 60 },
	Monitors = { Files = files("Monitors", 1), Group = "Machines", Level = -10, Near = 7, Far = 45 },
	Generator = { Files = files("Generator", 1), Group = "Machines", Level = -10, Near = 8, Far = 75 },
	-- Cars have to be heard at the register, or nobody goes out to them
	CarIdle = {
		Files = files("Engine", 1),
		Until = "CarIdle", -- mostly too deep for the speakers of a phone or a laptop
		Group = "World",
		Level = -5,
		Near = 34,
		Far = 210,
		Through = 0.4,
		Caption = "A car",
	},
	CarRoll = {
		Files = files("CarRoll", 1),
		Group = "World",
		Level = -5,
		Near = 30,
		Far = 200,
		Through = 0.4,
	},
	CarStart = {
		Files = files("EngineStart", 1),
		Group = "World",
		Level = -5,
		Near = 30,
		Far = 190,
		Through = 0.4,
	},
	-- A driver who has waited for half of their patience
	Horn = {
		Files = files("Horn", 1),
		Group = "World",
		Level = -6,
		Near = 40,
		Far = 240,
		Through = 0.35,
		Caption = "Somebody honks at the pumps",
	},
	-- The hose across the forecourt of old gas stations: a car rolls over it, and a bell rings twice indoors
	PumpBell = {
		Files = files("DoorChime", 1),
		Group = "Alerts",
		Level = -2,
		Ducks = -5,
		Speed = 2.2,
		Caption = "The bell: a car at the pumps",
	},
	PumpFlow = { Files = files("PumpFlow", 1), Group = "World", Level = -7, Near = 12, Far = 90 },
	Crank = { Files = files("Crank", 1), Group = "World", Level = -5, Near = 12, Far = 100 },
	-- The same machine, faster and smaller: a wrench on a broken car.
	Wrench = { Files = files("Crank", 1), Group = "World", Level = -9, Speed = 1.7, Near = 9, Far = 60 },
	Breath = {
		Files = files("Breath", 1),
		Group = "World",
		Level = -2,
		Near = 9,
		Far = 48,
		Caption = "Slow breathing",
	},

	---------------------------------------------------------------- feet. See Floors below
	StepTile = {
		Files = files("StepTile", 4),
		Group = "Steps",
		Level = -9,
		Pitch = 0.05,
		Near = 13,
		Far = 90,
	},
	StepStone = {
		Files = files("StepStone", 4),
		Group = "Steps",
		Level = -10,
		Pitch = 0.06,
		Near = 13,
		Far = 90,
	},
	StepWood = {
		Files = files("StepWood", 3),
		Group = "Steps",
		Level = -9,
		Pitch = 0.06,
		Near = 13,
		Far = 80,
	},
	StepGround = {
		Files = files("StepGround", 3),
		Group = "Steps",
		Level = -11,
		Pitch = 0.07,
		Near = 13,
		Far = 80,
	},
	StepHeavy = {
		Files = files("StepHeavy", 4),
		Group = "Steps",
		Level = -5,
		Pitch = 0.04,
		Near = 30,
		Far = 220,
		Through = 0.6,
		Caption = "Heavy footsteps",
	},

	---------------------------------------------------------------- doors and hiding
	DoorOpen = {
		Files = files("DoorOpen", 2),
		Group = "World",
		Level = -6,
		Pitch = 0.04,
		Near = 16,
		Far = 110,
		Caption = "A door opens",
	},
	DoorShut = {
		Files = files("DoorShut", 2),
		Group = "World",
		Level = -6,
		Pitch = 0.04,
		Near = 16,
		Far = 110,
		Caption = "A door shuts",
	},
	SlideOpen = {
		Files = files("SlideOpen", 1),
		Group = "World",
		Level = -11,
		Pitch = 0.03,
		Near = 14,
		Far = 80,
		Gap = 1,
	},
	SlideShut = {
		Files = files("SlideShut", 1),
		Group = "World",
		Level = -13,
		Pitch = 0.03,
		Near = 14,
		Far = 80,
		Gap = 1,
	},
	DoorChime = {
		Files = files("DoorChime", 1),
		Group = "World",
		Level = -13,
		Near = 30,
		Far = 120,
		Gap = 9,
		Caption = "The door chime",
	},
	HideIn = { Files = files("HideIn", 1), Group = "World", Level = -7, Pitch = 0.04, Near = 14, Far = 70 },
	HideOut = { Files = files("HideOut", 1), Group = "World", Level = -7, Pitch = 0.04, Near = 14, Far = 70 },
	LampOff = { Files = files("LampOff", 1), Group = "World", Level = -7, Pitch = 0.1, Near = 24, Far = 160 },

	---------------------------------------------------------------- work
	Scan = { Files = files("Scan", 1), Group = "World", Level = -13, Pitch = 0.01, Near = 15, Far = 70 },
	Till = { Files = files("Till", 1), Group = "World", Level = -8, Pitch = 0.03, Near = 15, Far = 80 },
	Card = { Files = files("CardOk", 1), Group = "World", Level = -12, Near = 15, Far = 70 },
	PutDown = { Files = files("PutDown", 3), Group = "World", Level = -10, Pitch = 0.1, Near = 13, Far = 60 },
	Take = { Files = files("Take", 1), Group = "World", Level = -13, Pitch = 0.12, Near = 12, Far = 45 },
	BoxUp = { Files = files("BoxUp", 1), Group = "World", Level = -7, Pitch = 0.05, Near = 14, Far = 60 },
	BoxDown = { Files = files("BoxDown", 1), Group = "World", Level = -8, Pitch = 0.05, Near = 14, Far = 60 },
	Stock = { Files = files("Shelf", 3), Group = "World", Level = -8, Pitch = 0.07, Near = 14, Far = 70 },
	-- Somebody rings the bell on the motel desk. Everybody on the job hears it, wherever they are
	DeskBell = {
		Files = files("DoorChime", 1),
		Group = "Alerts",
		Level = -15,
		Speed = 1.7,
		Gap = 5,
		Caption = "The bell on the motel desk",
	},
	-- The coffee counter, made of sounds that are there already: see CoffeeController
	Brew = { Files = files("PumpFlow", 1), Group = "World", Level = -17, Speed = 1.35, Near = 6, Far = 34 },
	Pour = {
		Files = files("Nozzle", 1),
		Group = "World",
		Level = -14,
		Speed = 1.3,
		Pitch = 0.06,
		Near = 7,
		Far = 34,
	},
	PotReady = {
		Files = files("Torch", 1),
		Group = "World",
		Level = -8,
		Speed = 0.8,
		Near = 10,
		Far = 46,
		Caption = "The coffee is ready",
	},
	Nozzle = { Files = files("Nozzle", 1), Group = "World", Level = -7, Pitch = 0.07, Near = 14, Far = 70 },
	Fall = {
		Files = files("Fall", 1),
		Group = "World",
		Level = -3,
		Pitch = 0.04,
		Near = 16,
		Far = 90,
		Caption = "Someone falls",
	},
	HelpUp = { Files = files("HelpUp", 1), Group = "World", Level = -7, Pitch = 0.04, Near = 14, Far = 60 },

	---------------------------------------------------------------- screens
	Press = { Files = files("Press", 1), Group = "Interface", Level = -13, Pitch = 0.03, Gap = 0.05 },
	-- Something is missing. Lower and softer than a press, so that it never sounds like a mistake.
	No = { Files = files("Press", 1), Group = "Interface", Level = -12, Speed = 0.6, Gap = 0.3 },
	Open = { Files = files("Open", 1), Group = "Interface", Level = -15, Gap = 0.1 },
	Close = { Files = files("Open", 1), Group = "Interface", Level = -18, Speed = 0.78, Gap = 0.1 },
	Count = { Files = files("Count", 1), Group = "Interface", Level = -14 },
	Good = { Files = files("Good", 1), Group = "Interface", Level = -13, Gap = 1.5 },
	Bad = { Files = files("Bad", 1), Group = "Interface", Level = -12, Gap = 1.5 },
	Call = { Files = files("Call", 1), Group = "Interface", Level = -9, Gap = 0.4 },
	Page = { Files = files("Page", 1), Group = "Interface", Level = -10, Pitch = 0.05 },
	Start = { Files = files("Start", 1), Group = "Interface", Level = -4 },
	Reward = { Files = files("Reward", 1), Group = "Interface", Level = -9, Gap = 2 },
	Buy = { Files = files("Buy", 1), Group = "Interface", Level = -9 },
	CameraCut = { Files = files("CameraCut", 1), Group = "Interface", Level = -13, Pitch = 0.06 },
}

-- What a foot sounds like on each material of the floor. Anything else is stone.
SoundConfig.Floors = table.freeze({
	CeramicTiles = "StepTile",
	Marble = "StepTile",
	Glass = "StepTile",
	Plastic = "StepTile",
	SmoothPlastic = "StepTile",
	WoodPlanks = "StepWood",
	Wood = "StepWood",
	Grass = "StepGround",
	LeafyGrass = "StepGround",
	Ground = "StepGround",
	Mud = "StepGround",
	Sand = "StepGround",
	Snow = "StepGround",
	Fabric = "StepGround",
})
SoundConfig.OtherFloor = "StepStone"

--[[
	Machines that run all the time.
	  Tag or Prop   what makes the sound: parts with this map tag, or drawn as this prop
	  Most          only the nearest few are heard
	  HasPlug       stops in a blackout
]]
SoundConfig.Machines = table.freeze({
	{ Sound = "Cooler", Prop = "Cooler", Most = 2, HasPlug = true },
	{ Sound = "Cooler", Prop = "SodaMachine", Most = 1, HasPlug = true },
	{ Sound = "Cooler", Prop = "IceChest", Most = 1, HasPlug = true },
	{ Sound = "Neon", Tag = MapTags.LampBeam, Most = 2, HasPlug = true },
	{ Sound = "Monitors", Tag = MapTags.SecurityConsole, Most = 1, HasPlug = true },
	{ Sound = "Generator", Tag = MapTags.Generator, Most = 1, HasPlug = true },
})

--[[
	Things that are heard now and then, so that no minute sounds like the last. They are only the building and
	the night: none may sound like the Attendant, a door or a warning, and none is heard while he is there.
	  Places    where the player has to be
	  Every     seconds between two of them, from and to
	  From      where it comes from: "Trees" far away, "Around" the player, "Above" them, or the name of a prop
	  HasPlug   not in a blackout
	  Rain      only while it rains between so hard and so hard; Wind the same. See WeatherConfig
]]
SoundConfig.Rare = table.freeze({
	{
		Sound = "Owl",
		Places = { "Outside", "Store", "Back" },
		Every = { 55, 130 },
		From = "Trees",
		Rain = { 0, 0.3 },
	},
	{
		Sound = "Gust",
		Places = { "Outside", "Back", "Security", "Motel" },
		Every = { 25, 70 },
		From = "Around",
		Wind = { 0.12, 1 },
	},
	{
		Sound = "Creak",
		Places = { "Outside", "Store" },
		Every = { 45, 110 },
		From = "StoreSign",
		Wind = { 0.08, 1 },
	},
	{
		Sound = "Thunder",
		Places = { "Outside", "Store", "Back", "Security", "Motel" },
		Every = { 40, 100 },
		From = "Sky",
		Rain = { 0.55, 1 },
	},
	{ Sound = "Groan", Places = { "Store", "Back", "Security" }, Every = { 70, 160 }, From = "Above" },
	{ Sound = "Tick", Places = { "Store", "Back", "Security", "Motel" }, Every = { 30, 80 }, From = "Above" },
	{ Sound = "Pipe", Places = { "Back", "Security", "Motel" }, Every = { 40, 100 }, From = "Around" },
	{ Sound = "Compressor", Places = { "Store" }, Every = { 50, 120 }, From = "Cooler", HasPlug = true },
})

-- What doors and walls take from a sound: Loss in dB, and how dull it gets, from 0 to 1.
SoundConfig.Walls = table.freeze({
	OpenDoor = { Loss = 2.5, Dull = 0.12 },
	ShutDoor = { Loss = 11, Dull = 0.7 },
	Wall = { Loss = 19, Dull = 1 },
})

-- Rooms whose door is held open for good
SoundConfig.Doorways = table.freeze({ { "Motel", "Outside" } })

-- dB that a step gains or loses, by the pace of whoever takes it. See MoveConfig
SoundConfig.PaceSteps = table.freeze({ Sprint = 2.5, Crouch = -9 })

--[[
	How the room answers what happens in it: the steps, the doors, the things in it. Level is in dB below the
	sound itself, Decay in seconds. The sounds have a little of it already, so this is only what tells a tiled shop
	from the open night. "Hidden" is inside a locker or a dumpster.
]]
SoundConfig.Rooms = table.freeze({
	Outside = { Level = -40, Decay = 0.4, Density = 0.3 },
	Store = { Level = -15, Decay = 0.9, Density = 0.9 },
	Back = { Level = -12, Decay = 1.1, Density = 1 },
	Security = { Level = -18, Decay = 0.45, Density = 1 },
	Motel = { Level = -21, Decay = 0.35, Density = 1 }, -- carpet
	Lobby = { Level = -14, Decay = 0.8, Density = 0.8 },
	Hidden = { Level = -9, Decay = 0.22, Density = 1 },
})
SoundConfig.RoomGroups = table.freeze({ "World", "Steps", "Machines" })

SoundConfig.OwnSteps = -5 -- dB. A player hears their own steps all night, so they are softer than others'
SoundConfig.SofterSudden = -9 -- dB, with the option for softer sudden sounds

return table.freeze(SoundConfig)
