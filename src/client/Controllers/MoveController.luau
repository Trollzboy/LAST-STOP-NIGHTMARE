--[[
	Sprinting and crouching: the keys, the breath and the speed. Walking and turning are Roblox's own controls.
	  Keyboard   Shift to sprint and Ctrl to crouch. Held or pressed once, as the player chose in the options
	  Gamepad    the left stick pressed, and B
	  Touch      two buttons beside the jump button. See TouchController
	The own legs start at once. The server decides (MoveService) and what it says counts.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local MoveConfig = require(Shared.Config.MoveConfig)
local Stamina = require(Shared.Logic.Stamina)
local Net = require(Shared.Net)
local Client = script.Parent.Parent
local OwnView = require(Client.OwnView)
local Settings = require(Client.Settings)
local Focus = require(Client.UI.Focus)
local Modal = require(Client.UI.Modal)

local PRESS_ONCE = 2 -- the choice in SettingConfig
local SPRINT_KEYS = { [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.RightShift] = true }
local CROUCH_KEYS = { [Enum.KeyCode.LeftControl] = true, [Enum.KeyCode.RightControl] = true }
local ANSWER_SECONDS = 1 -- how long the server may take to say the same
local WINDED_FROM = 0.45 -- of the breath left. Below it, it can be heard and seen
local HUNTED_WINDED = 0.75 -- just after being chased
local CALM_SECONDS = 7

local MoveController = {}

local breath = Stamina.new(MoveConfig)
local wantsSprint, wantsCrouch = false, false
local isSwitched = false -- the sprint was switched on, so standing still ends it
local pace, askedAt = "Walk", -math.huge
local speed = MoveConfig.Speeds.Walk
local stillFor = 0
local calmAt = -math.huge
local listeners: { () -> () } = {}

local function tell()
	for _, listener in listeners do
		listener()
	end
end

local function ask(newPace: string)
	if newPace == pace then
		return
	end
	pace, askedAt = newPace, os.clock()
	OwnView.pace = newPace
	Net.remote(Net.Names.Move):FireServer(table.find(MoveConfig.Paces, newPace) :: number)
	tell()
end

local function isAble(humanoid: Humanoid?): boolean
	local player = Players.LocalPlayer
	return humanoid ~= nil
		and humanoid.Health > 0
		and not player:GetAttribute("Downed")
		and not player:GetAttribute("Hiding")
		and not Focus.has("Menu")
end

local function choose(humanoid: Humanoid?, dt: number): string
	if not humanoid or not isAble(humanoid) then
		wantsSprint, wantsCrouch = false, false
		return "Walk"
	end
	local isMoving = humanoid.MoveDirection.Magnitude > 0.1
	stillFor = if isMoving then 0 else stillFor + dt
	if isSwitched and stillFor > MoveConfig.StopSeconds then
		wantsSprint = false
	end
	if wantsCrouch then
		return "Crouch"
	end
	local isFree = Players.LocalPlayer:GetAttribute("BoxCount") == nil
		and Players.LocalPlayer:GetAttribute("Tray") == nil
	return if wantsSprint and isMoving and isFree and breath:canSprint() then "Sprint" else "Walk"
end

-- When the server has had time to answer and says something else, it is right.
local function listen(said: string)
	if said == pace or os.clock() - askedAt < ANSWER_SECONDS then
		return
	end
	if pace == "Sprint" then
		breath.left, breath.isEmpty = 0, true
	end
	wantsSprint, wantsCrouch = false, false
	pace, OwnView.pace = said, said
	tell()
end

local function step(dt: number)
	local player = Players.LocalPlayer
	listen(player:GetAttribute("Pace") or "Walk")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	ask(choose(humanoid, dt))
	local left = breath.left
	breath:update(dt, pace == "Sprint")
	if breath.isEmpty and isSwitched then
		wantsSprint = false
	end
	if player:GetAttribute("Hunted") then
		calmAt = os.clock() + CALM_SECONDS
	end
	local after = math.clamp((calmAt - os.clock()) / CALM_SECONDS, 0, 1) * HUNTED_WINDED
	OwnView.winded = math.max(after, math.clamp((WINDED_FROM - breath.left) / WINDED_FROM, 0, 1))
	if (left < 1) ~= (breath.left < 1) then
		tell()
	end

	-- The speed changes quickly, but not in one frame.
	local goal = MoveConfig.Speeds[pace]
	local change = (if goal > speed then MoveConfig.Quicker else MoveConfig.Slower) * dt
	speed += math.clamp(goal - speed, -change, change)
	if humanoid and math.abs(humanoid.WalkSpeed - speed) > 1e-3 then
		humanoid.WalkSpeed = speed
	end
end

function MoveController.pace(): string
	return pace
end

-- How much breath is left, from 0 to 1, and whether it has run out.
function MoveController.breath(): (number, boolean)
	return breath.left, breath.isEmpty
end

function MoveController.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function MoveController.switchSprint()
	wantsSprint = not wantsSprint
	isSwitched, stillFor = true, 0
	if wantsSprint then
		wantsCrouch = false
	end
end

function MoveController.switchCrouch()
	wantsCrouch = not wantsCrouch
	if wantsCrouch then
		wantsSprint = false
	end
end

-- There, B has something else to do.
local function isAtWork(): boolean
	return Focus.has("Register") or Focus.has("Cameras") or Focus.has("CallOuts")
end

local function onKey(input: InputObject, isUsed: boolean)
	local key = input.KeyCode
	if isUsed or Focus.has("Menu") then
		return
	end
	if key == Enum.KeyCode.ButtonL3 then
		MoveController.switchSprint()
	elseif key == Enum.KeyCode.ButtonB and not Modal.isAnyOpen() and not isAtWork() then
		MoveController.switchCrouch()
	elseif SPRINT_KEYS[key] then
		if Settings.get("Keys") == PRESS_ONCE then
			MoveController.switchSprint()
		else
			wantsSprint, isSwitched, wantsCrouch = true, false, false
		end
	elseif CROUCH_KEYS[key] then
		if Settings.get("Keys") == PRESS_ONCE then
			MoveController.switchCrouch()
		else
			wantsCrouch = true
		end
	end
end

local function onKeyUp(input: InputObject)
	if Settings.get("Keys") == PRESS_ONCE then
		return
	end
	if SPRINT_KEYS[input.KeyCode] then
		wantsSprint = false
	elseif CROUCH_KEYS[input.KeyCode] then
		wantsCrouch = false
	end
end

function MoveController.start()
	UserInputService.InputBegan:Connect(onKey)
	UserInputService.InputEnded:Connect(onKeyUp)
	-- Another window took the keyboard, so the key will never be seen to go up.
	UserInputService.WindowFocusReleased:Connect(function()
		wantsSprint, wantsCrouch = false, false
	end)
	RunService.RenderStepped:Connect(step)
end

return MoveController
