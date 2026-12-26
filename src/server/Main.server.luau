-- Server entry point. Order matters: shared objects, then services, then players.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunService = game:GetService("RunService")

if RunService:IsStudio() then
	-- The loading screen says it, if the game does not start because of it.
	game:GetService("ScriptContext").Error:Once(function(message: string)
		ReplicatedStorage:SetAttribute("StartProblem", message)
	end)
end

local Net = require(ReplicatedStorage.Shared.Net)
local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Services = script.Parent.Services

-- A mistake in what was imported costs the detailed models or the sounds, never the game. The rest goes on without.
for name, folder in { PropImport = "Props", SoundImport = "Sounds" } do
	local isFine, message = pcall(function()
		require(script.Parent[name]).start()
	end)
	if not isFine then
		warn(`[{folder}] The game goes on without them, because of an error: {message}`)
		if not ReplicatedStorage:FindFirstChild(folder) then
			local empty = Instance.new("Folder")
			empty.Name = folder
			empty:SetAttribute("Count", if folder == "Props" then 0 else nil)
			empty.Parent = ReplicatedStorage
		end
	end
end
SharedState.create()
Net.createRemotes()

require(script.Parent.Collisions).start()
require(script.Parent.Presence).start()
require(script.Parent.Hands).start()
require(Services.SpawnService).start()
require(Services.MoveService).start()
require(Services.FlashlightService).start()
require(Services.DoorService).start()
require(script.Parent.ReleaseCheck).start() -- before the data, whose first word it waits for
require(Services.DataService).start()
require(Services.NightService).start() -- before the services that ask what tonight is like
require(Services.UpgradeService).start() -- before the services that use its numbers
require(Services.ProgressService).start()
require(Services.JobService).start() -- before the services that ask who has which job
require(Services.TeamService).start()
require(Services.PowerService).start()
require(Services.CrewService).start()
require(script.Parent.Entities.Attendant).start()
require(Services.HidingService).start()
require(Services.PayphoneService).start()
require(Services.StockService).start()
require(Services.AnomalyService).start()
require(Services.RegisterService).start()
require(Services.FuelService).start()
require(Services.CoffeeService).start()
require(Services.MotelService).start()
require(Services.RepairService).start()
require(Services.ReportService).start()
require(Services.CCTVService).start()
-- After the services its customers use, so that at the end of a shift customers go first.
require(Services.CustomerService).start()
require(Services.ResidentService).start()
require(Services.ImpostorService).start()
require(Services.GhostService).start()
require(Services.PageService).start()
require(Services.CallOutService).start()
require(Services.NightDirectorService).start()
require(Services.FinaleService).start()
require(Services.DebugService).start()
require(Services.GameService).start()
require(Services.InteractionService).start() -- after every register() call
require(Services.GameService).run()

print("[Server] LAST STOP: NIGHTMARE is running")
