-- Server entry point. Order matters: shared objects, then services, then players.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Services = script.Parent.Services

require(script.Parent.PropImport).start()
require(script.Parent.SoundImport).start()
SharedState.create()
Net.createRemotes()

require(script.Parent.Collisions).start()
require(script.Parent.Presence).start()
require(Services.SpawnService).start()
require(Services.MoveService).start()
require(Services.FlashlightService).start()
require(Services.DoorService).start()
require(Services.DataService).start()
require(Services.NightService).start() -- before the services that ask what tonight is like
require(Services.UpgradeService).start() -- before the services that use its numbers
require(Services.ProgressService).start()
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
require(Services.ReportService).start()
require(Services.CCTVService).start()
-- After the services its customers use, so that at the end of a shift customers go first.
require(Services.CustomerService).start()
require(Services.ResidentService).start()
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
