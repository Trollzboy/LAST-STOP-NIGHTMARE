--[[
	The security cameras. Each player at the desk has their own view, which ends when they step away,
	are caught, or the power goes out. Only someone watching is told which customers look wrong on camera.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Requests = require(Server.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local InteractionService = require(script.Parent.InteractionService)
local PowerService = require(script.Parent.PowerService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)

local PROMPT_RANGE = 9
local WATCHING_RANGE = 14
local CHECK_SECONDS = 0.3

local CCTVService = {}

local console: BasePart
local cameras: { BasePart } = {}
local viewers: { [Player]: { camera: number, wrong: { Model } } } = {}

local function send(player: Player)
	local viewer = viewers[player]
	local part = cameras[viewer.camera]
	viewer.wrong = if SharedState.get("CamerasDown") then {} else AnomalyService.wrongOnCamera()
	Net.remote(Net.Names.CameraView):FireClient(player, {
		camera = viewer.camera,
		label = part:GetAttribute("Label"),
		cframe = part.CFrame,
		wrong = viewer.wrong,
	})
end

local function stop(player: Player)
	if viewers[player] then
		viewers[player] = nil
		player:SetAttribute("Job", nil)
		if player.Parent then
			Net.remote(Net.Names.CameraView):FireClient(player, nil)
		end
	end
end

function CCTVService.isWatching(player: Player): boolean
	return viewers[player] ~= nil
end

local function refreshPrompt()
	local isDown = SharedState.get("CamerasDown")
	InteractionService.update(console, {
		ActionText = if isDown then "Reset cameras" else "Watch cameras",
		Enabled = PowerService.isOn(),
	})
end

function CCTVService.setInterference(on: boolean)
	SharedState.set("CamerasDown", on)
	refreshPrompt()
	for player in viewers do
		send(player)
	end
end

local function onPrompt(player: Player)
	if SharedState.get("CamerasDown") then
		CCTVService.setInterference(false)
		TeamService.credit(player, "Fixed")
		Notify.everyone(`{player.DisplayName} got the cameras back`, "Good")
		return
	end
	viewers[player] = { camera = 1, wrong = {} }
	player:SetAttribute("Job", "Cameras")
	send(player)
end

local function onSwitch(player: Player, step: number)
	local viewer = viewers[player]
	if viewer and (step == 1 or step == -1) then
		viewer.camera = (viewer.camera - 1 + step) % #cameras + 1
		send(player)
	end
end

local function sameList(a: { Model }, b: { Model }): boolean
	if #a ~= #b then
		return false
	end
	for _, model in a do
		if not table.find(b, model) then
			return false
		end
	end
	return true
end

local function check()
	for player, viewer in table.clone(viewers) do
		local distance = Requests.reach(player, console)
		if not distance or distance > WATCHING_RANGE then
			stop(player)
		elseif
			not SharedState.get("CamerasDown") and not sameList(viewer.wrong, AnomalyService.wrongOnCamera())
		then
			send(player)
		end
	end
end

function CCTVService.start()
	console = CollectionService:GetTagged(MapTags.SecurityConsole)[1]
	cameras = CollectionService:GetTagged(MapTags.CCTVCamera)
	table.sort(cameras, function(a, b)
		return a:GetAttribute("CameraId") < b:GetAttribute("CameraId")
	end)

	InteractionService.register("SecurityConsole", { states = { Shift = true }, action = onPrompt })
	InteractionService.attach(console, {
		Kind = "SecurityConsole",
		ActionText = "Watch cameras",
		ObjectText = "Security desk",
		HoldSeconds = 0.4,
		Range = PROMPT_RANGE,
	})
	Requests.listen(
		Net.Names.CameraSwitch,
		{ args = { "number" }, states = { Shift = true }, needsAlive = true, burst = 6, perSecond = 6 },
		onSwitch
	)
	Requests.listen(Net.Names.CameraClose, {}, stop)
	Players.PlayerRemoving:Connect(stop)
	PowerService.onChanged(function()
		refreshPrompt()
		if not PowerService.isOn() then
			for player in table.clone(viewers) do
				stop(player)
			end
		end
	end)

	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			for player in table.clone(viewers) do
				stop(player)
			end
			CCTVService.setInterference(false)
		end)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				check()
			end
		end))
	end)
end

return CCTVService
