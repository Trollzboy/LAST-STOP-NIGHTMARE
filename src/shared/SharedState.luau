--[[
	State every client may see, stored as attributes on one replicated folder.
	Late joiners get the current values automatically. Only the server's writes replicate.
	Never put secrets here: clients can read all of it.

	State          "Lobby" | "Intermission" | "Shift" | "Results"
	StateEndsAt    server time the state ends, or nil
	ShiftNumber    shifts started on this server
	Night          number in NightConfig: the night chosen, or being played
	Unlocked       the highest night the crew may choose
	ShiftStartedAt server time the shift began, or nil
	ShiftLength    shift length in seconds, or nil
	Reputation     0 to 100, or nil when no shift is running
	Earnings       cents taken this shift, or nil
	Power          false during a blackout, otherwise true
	CamerasDown    true while something interferes with the cameras
	Queue          customers waiting at the register, or nil
	Goals          the crew's goals as JSON, or nil. See Logic/Goals list()
	Upgrades       the station's upgrades tonight as JSON, or nil. See UpgradeService
	Danger         nil, or what the Attendant is doing: "Watching" | "Hunting" | "Chasing"
	Creature       which of the creatures is there, a name in CreatureConfig, or nil
	CreatureState  what it does: like Danger, or "Busy" while it is at a lock or a meter
	TestWeather    only in Studio: the plan in WeatherConfig that the test menu asked for, "None" for no weather
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER = "GameState"

local SharedState = {}

function SharedState.create()
	assert(RunService:IsServer(), "Only the server creates shared state")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder:SetAttribute("State", "Lobby")
	folder:SetAttribute("ShiftNumber", 0)
	folder:SetAttribute("Power", true)
	folder:SetAttribute("CamerasDown", false)
	folder.Parent = ReplicatedStorage
end

function SharedState.folder(): Folder
	return ReplicatedStorage:WaitForChild(FOLDER) :: Folder
end

function SharedState.get(name: string): any
	return SharedState.folder():GetAttribute(name)
end

-- What anything that hunts is doing, the Attendant or a creature: "Watching", "Hunting", "Chasing", or nil.
function SharedState.danger(): string?
	local creature = SharedState.get("CreatureState")
	return SharedState.get("Danger") or (if creature == "Busy" then "Hunting" else creature)
end

function SharedState.set(name: string, value: any)
	assert(RunService:IsServer(), "Only the server changes shared state")
	SharedState.folder():SetAttribute(name, value)
end

function SharedState.changed(name: string): RBXScriptSignal
	return SharedState.folder():GetAttributeChangedSignal(name)
end

function SharedState.dangerChanged(listener: () -> ())
	SharedState.changed("Danger"):Connect(listener)
	SharedState.changed("CreatureState"):Connect(listener)
end

return SharedState
