--[[
	Moves this player's camera somewhere else, for the title, the security cameras and hiding places.
	World prompts are switched off meanwhile, while the player is down, because none would work, and while a window
	is open, so that a key pressed there does not open a door behind it.
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local Modal = require(script.Parent.Parent.UI.Modal)

local ViewPoint = {}

local NORMAL_VIEW = 70 -- Roblox's own field of view, in degrees

local current: CFrame? = nil
local currentView = NORMAL_VIEW
local connection: RBXScriptConnection? = nil

local function refreshPrompts()
	ProximityPromptService.Enabled = current == nil
		and Players.LocalPlayer:GetAttribute("Downed") == nil
		and not Modal.isAnyOpen()
end

local function hold()
	local camera = workspace.CurrentCamera
	if current and camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = current
		camera.FieldOfView = currentView
	end
end

-- nil gives the normal camera back. A small `fieldOfView` is like a long lens.
function ViewPoint.set(cframe: CFrame?, fieldOfView: number?)
	current, currentView = cframe, fieldOfView or NORMAL_VIEW
	if cframe and not connection then
		connection = RunService.RenderStepped:Connect(hold)
	elseif not cframe and connection then
		connection:Disconnect()
		connection = nil
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		workspace.CurrentCamera.FieldOfView = NORMAL_VIEW
	end
	hold()
	refreshPrompts()
end

function ViewPoint.start()
	Players.LocalPlayer:GetAttributeChangedSignal("Downed"):Connect(refreshPrompts)
	Modal.onChanged(refreshPrompts)
end

return ViewPoint
