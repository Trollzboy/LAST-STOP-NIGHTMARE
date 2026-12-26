--[[
	The one list of remotes. The server creates them at startup; clients wait for them.
	Server code should receive requests through server/Requests, never by connecting directly.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER = "Remotes"

local Net = {}

Net.Names = table.freeze({
	SetReady = "SetReady", -- client -> server: (ready: boolean)
	RegisterScan = "RegisterScan", -- client -> server: (item number)
	RegisterPay = "RegisterPay", -- client -> server: (option number)
	RegisterClose = "RegisterClose", -- client -> server: ()
	RegisterRefuse = "RegisterRefuse", -- client -> server: () refuses the customer being served
	RegisterReport = "RegisterReport", -- client -> server: () asks to report the customer being served
	ReportSubmit = "ReportSubmit", -- client -> server: (rule number, or 0 to cancel)
	CameraSwitch = "CameraSwitch", -- client -> server: (1 for the next camera, -1 for the previous)
	CameraClose = "CameraClose", -- client -> server: ()
	HideLeave = "HideLeave", -- client -> server: () gets out of a hiding place
	CallOut = "CallOut", -- client -> server: (number in TeamConfig.CallOuts)
	CameraMark = "CameraMark", -- client -> server: (VisitId of a customer) only while watching the cameras
	ChooseNight = "ChooseNight", -- client -> server: (number in NightConfig)
	ChooseJob = "ChooseJob", -- client -> server: (number in JobConfig.Jobs)
	BuyUpgrade = "BuyUpgrade", -- client -> server: (Id in UpgradeConfig, the level to buy)
	SaveSetting = "SaveSetting", -- client -> server: (Id in SettingConfig, number of the choice)
	Move = "Move", -- client -> server: (number in MoveConfig.Paces)
	Flashlight = "Flashlight", -- client -> server: (on: boolean)
	DebugRun = "DebugRun", -- client -> server: (command). Does nothing outside Studio.

	ShiftResults = "ShiftResults", -- server -> client: (summary)
	Progress = "Progress", -- server -> client: ({ status, profile }) the player's own. See DataService
	RegisterView = "RegisterView", -- server -> client: (what the register shows, or nil to close it)
	Notice = "Notice", -- server -> client: (text, "Good" | "Bad" | "Info" | "Warning")
	ReportView = "ReportView", -- server -> client: (true to ask which rule was broken, false to close)
	CameraView = "CameraView", -- server -> client: ({ camera, label, wrong, double } or nil to stop watching)
	HandbookOpen = "HandbookOpen", -- server -> client: ()
	PageOpen = "PageOpen", -- server -> client: (Id in PageConfig) the page they just found
	CalledOut = "CalledOut", -- server -> client: (UserId of the player, number in TeamConfig.CallOuts, name of a regular or nil)
	Cue = "Cue", -- server -> client: (name of a sound in SoundConfig)
})

function Net.createRemotes()
	assert(RunService:IsServer(), "Only the server creates remotes")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, name in Net.Names do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.remote(name: string): RemoteEvent
	assert(Net.Names[name], `Unknown remote "{name}"`)
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteEvent
end

return Net
