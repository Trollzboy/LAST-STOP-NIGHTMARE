--[[
	The security cameras. Each player at the desk has their own view, which ends when they step away,
	are caught, or the power goes out. Only someone watching is told which customers look wrong on camera.

	On some nights a camera shows the person watching it, standing somewhere they are not. It is only a picture
	for that player, drawn by their own client from the place given here. See Doubles in NightConfig.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local HuntMap = require(Server.Entities.HuntMap)
local Notify = require(Server.Notify)
local Requests = require(Server.Requests)
local TestMode = require(Server.TestMode)
local AnomalyService = require(script.Parent.AnomalyService)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local PowerService = require(script.Parent.PowerService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)

local PROMPT_RANGE = 9
local WATCHING_RANGE = 14
local CHECK_SECONDS = 0.3
-- Where a double can stand, from the camera: near enough to be recognised and well inside the picture.
local DOUBLE_NEAREST, DOUBLE_FURTHEST = 12, 50
local DOUBLE_IN_VIEW = 0.86 -- the cosine of the angle
local DOUBLE_ALONE = 14 -- not this close to any player

local CCTVService = {}

local console: BasePart
local cameras: { BasePart } = {}
local viewers: { [Player]: { camera: number, wrong: { Model }, double: CFrame? } } = {}
local hasSeenFirst: { [Player]: boolean } = {} -- tonight's promised double

local function send(player: Player)
	local viewer = viewers[player]
	local part = cameras[viewer.camera]
	viewer.wrong = if SharedState.get("CamerasDown") then {} else AnomalyService.wrongOnCamera()
	Net.remote(Net.Names.CameraView):FireClient(player, {
		camera = viewer.camera,
		label = part:GetAttribute("Label"),
		cframe = part.CFrame,
		wrong = viewer.wrong,
		double = viewer.double,
	})
end

local function isAlone(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude < DOUBLE_ALONE then
			return false
		end
	end
	return true
end

-- The places this camera can show a double: on the ground, looking at the camera.
function CCTVService.doubleSpots(camera: BasePart): { CFrame }
	local eye, spots = camera.Position, {}
	for _, node in CollectionService:GetTagged(MapTags.HuntNode) do
		local gap = node.Position - eye
		local distance = gap.Magnitude
		if
			distance >= DOUBLE_NEAREST
			and distance <= DOUBLE_FURTHEST
			and gap:Dot(camera.CFrame.LookVector) >= distance * DOUBLE_IN_VIEW
			and HuntMap.canSee(eye, node.Position)
			and isAlone(node.Position)
		then
			local floor = HuntMap.floor(node.Position)
			table.insert(spots, CFrame.lookAt(floor, Vector3.new(eye.X, floor.Y, eye.Z)))
		end
	end
	return spots
end

local function chooseDouble(player: Player, camera: number): CFrame?
	local doubles = NightService.current().Doubles
	if not doubles or TestMode.isCalm() or SharedState.get("CamerasDown") then
		return nil
	end
	local isFirst = camera == doubles.First and not hasSeenFirst[player]
	if not isFirst and math.random() >= doubles.Chance then
		return nil
	end
	local spots = CCTVService.doubleSpots(cameras[camera])
	if #spots == 0 then
		return nil
	end
	hasSeenFirst[player] = hasSeenFirst[player] or isFirst
	return spots[math.random(#spots)]
end

local function watch(player: Player, camera: number)
	viewers[player] = { camera = camera, wrong = {}, double = chooseDouble(player, camera) }
	send(player)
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

-- What is on a screen that somebody looks at now: where each of those cameras is and looks.
function CCTVService.watched(): { CFrame }
	local list = {}
	for _, viewer in viewers do
		table.insert(list, cameras[viewer.camera].CFrame)
	end
	return list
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
	player:SetAttribute("Job", "Cameras")
	watch(player, 1)
end

local function onSwitch(player: Player, step: number)
	local viewer = viewers[player]
	if viewer and (step == 1 or step == -1) then
		watch(player, (viewer.camera - 1 + step) % #cameras + 1)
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
			table.clear(hasSeenFirst)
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
