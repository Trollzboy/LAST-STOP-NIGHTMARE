--[[
	Moves this player's camera somewhere else, for the security cameras and hiding places.
	World prompts are switched off meanwhile, and while the player is down, because none would work.
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local ViewPoint = {}

local current: CFrame? = nil
local connection: RBXScriptConnection? = nil

local function refreshPrompts()
	ProximityPromptService.Enabled = current == nil and Players.LocalPlayer:GetAttribute("Downed") == nil
end

local function hold()
	local camera = workspace.CurrentCamera
	if current and camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = current
	end
end

-- nil gives the normal camera back.
function ViewPoint.set(cframe: CFrame?)
	current = cframe
	if cframe and not connection then
		connection = RunService.RenderStepped:Connect(hold)
	elseif not cframe and connection then
		connection:Disconnect()
		connection = nil
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
	hold()
	refreshPrompts()
end

function ViewPoint.start()
	Players.LocalPlayer:GetAttributeChangedSignal("Downed"):Connect(refreshPrompts)
end

return ViewPoint
