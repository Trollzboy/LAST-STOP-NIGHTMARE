-- Joins the pieces: players arriving and leaving, readying up, and moving between game states.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local GameFlow = require(Shared.Logic.GameFlow)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Requests = require(script.Parent.Parent.Requests)
local DoorService = require(script.Parent.DoorService)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)
local SpawnService = require(script.Parent.SpawnService)

local UPDATE_SECONDS = 0.1
local READY_STATES = { Lobby = true, Intermission = true }

local GameService = {}

local flow

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function publishReady(player: Player)
	player:SetAttribute("Ready", flow:isReady(player))
end

local function onShiftFinished(summary)
	Net.remote(Net.Names.ShiftResults):FireAllClients(summary)
	flow:finishShift(serverNow())
end

local function onStateChanged(state: GameFlow.State, previous: GameFlow.State)
	if state == "Shift" then
		DoorService.closeAll()
		ShiftService.begin(Players:GetPlayers(), serverNow(), onShiftFinished)
		SpawnService.setArea("Station")
	elseif state == "Lobby" then
		if previous == "Shift" then
			ShiftService.close()
		end
		SpawnService.setArea("Lobby")
	end
	for _, player in Players:GetPlayers() do
		publishReady(player)
	end
	SharedState.set("StateEndsAt", flow.endsAt)
	SharedState.set("State", state)
end

local function setReady(player: Player, ready: boolean)
	if flow:setReady(player, ready) then
		publishReady(player)
	end
end

local function onPlayerAdded(player: Player)
	flow:addPlayer(player)
	publishReady(player)
	-- Someone who joins during a shift goes straight to work.
	ShiftService.addPlayer(player, serverNow())
	SpawnService.addPlayer(player)
end

local function onPlayerRemoving(player: Player)
	ShiftService.removePlayer(player, serverNow())
	SpawnService.removePlayer(player)
	Requests.forget(player)
	flow:removePlayer(player)
end

function GameService.start()
	flow = GameFlow.new(ShiftConfig, onStateChanged)

	Requests.listen(Net.Names.SetReady, { args = { "boolean" }, states = READY_STATES }, setReady)
	InteractionService.register("TimeClock", {
		states = READY_STATES,
		action = function(player)
			setReady(player, not flow:isReady(player))
		end,
	})
end

-- Called last, once every service is ready for players.
function GameService.run()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	task.spawn(function()
		while true do
			local now = serverNow()
			ShiftService.update(now)
			flow:update(now)
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return GameService
