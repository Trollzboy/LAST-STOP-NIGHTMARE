-- Joins the pieces: players arriving and leaving, readying up, and moving between game states.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local GameFlow = require(Shared.Logic.GameFlow)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Notify = require(script.Parent.Parent.Notify)
local Presence = require(script.Parent.Parent.Presence)
local Requests = require(script.Parent.Parent.Requests)
local DoorService = require(script.Parent.DoorService)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local ProgressService = require(script.Parent.ProgressService)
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
	summary.night, summary.worth = NightService.number(), NightService.worth()
	ProgressService.settle(summary)
	if summary.outcome == "Survived" then
		NightService.moveOn(summary.night)
	end
	Net.remote(Net.Names.ShiftResults):FireAllClients(summary)
	flow:finishShift(serverNow(), if summary.finale then ShiftConfig.EndingSeconds else nil)
end

local function onStateChanged(state: GameFlow.State, previous: GameFlow.State)
	if state == "Shift" then
		DoorService.closeAll()
		local length = NightService.current().Minutes * 60
		ShiftService.begin(Players:GetPlayers(), serverNow(), length, onShiftFinished)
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

-- Away players are not waited for, and are not paid until they are back.
local function onPresence(player: Player, isHere: boolean)
	if not isHere then
		return
	end
	local isAway = Presence.isAway(player)
	flow:setAway(player, isAway)
	if isAway then
		ShiftService.removePlayer(player, serverNow())
		if flow.state == "Shift" then
			Notify.player(player, "You are away. Move to start earning again", "Info")
		end
	else
		ShiftService.addPlayer(player, serverNow())
	end
end

local function onPlayerAdded(player: Player)
	flow:addPlayer(player)
	if flow.state == "Shift" then
		Notify.everyone(`{player.DisplayName} joined the shift`, "Info")
	end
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
	if flow.state == "Shift" then
		Notify.everyone(`{player.DisplayName} left the shift`, "Info")
	end
end

function GameService.start()
	flow = GameFlow.new(ShiftConfig, onStateChanged)
	NightService.onChosen(function()
		flow:clearReady()
		for _, player in Players:GetPlayers() do
			publishReady(player)
		end
	end)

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
	Presence.onChanged(onPresence)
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
