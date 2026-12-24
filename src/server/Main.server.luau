-- Server entry point. Order matters: shared objects, then services, then players.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Services = script.Parent.Services

SharedState.create()
Net.createRemotes()

require(Services.SpawnService).start()
require(Services.DoorService).start()
require(Services.GameService).start()
require(Services.InteractionService).start() -- after every register() call
require(Services.GameService).run()

print("[Server] LAST STOP: NIGHTMARE is running")
