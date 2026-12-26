--[[
	Moves this player's camera somewhere else, for the title, the security cameras and hiding places. All the
	rest of the time they look through their own eyes: see EyeController.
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
local coming = nil :: { from: CFrame, view: number, age: number, length: number }?
local ownView: () -> number = function()
	return NORMAL_VIEW
end
local comeBack: ((CFrame, number) -> ())? = nil
local over = nil :: { at: CFrame, view: number, before: CFrame }? -- see ViewPoint.over

local function refreshPrompts()
	ProximityPromptService.Enabled = current == nil
		and over == nil
		and Players.LocalPlayer:GetAttribute("Downed") == nil
		and not Modal.isAnyOpen()
end

local function hold(dt: number)
	local camera = workspace.CurrentCamera
	if over and camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = over.at
		camera.FieldOfView = over.view
		return
	end
	if not current or not camera then
		return
	end
	local place, view = current, currentView
	if coming then
		coming.age += dt
		local t = math.min(coming.age / coming.length, 1)
		local eased = t * t * (3 - 2 * t)
		place = coming.from:Lerp(current, eased)
		view = coming.view + (currentView - coming.view) * eased
		if t >= 1 then
			coming = nil
		end
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = place
	camera.FieldOfView = view
end

--[[
	nil gives the player their own eyes back. A small `fieldOfView` is like a long lens. With `seconds`, the view
	moves there; without, it cuts.
]]
function ViewPoint.set(cframe: CFrame?, fieldOfView: number?, seconds: number?)
	local camera = workspace.CurrentCamera
	coming = if cframe
			and seconds
			and camera
		then { from = camera.CFrame, view = camera.FieldOfView, age = 0, length = seconds }
		else nil
	current, currentView = cframe, fieldOfView or NORMAL_VIEW
	if cframe and not connection then
		connection = RunService.RenderStepped:Connect(hold)
	elseif not cframe and connection and not over then
		connection:Disconnect()
		connection = nil
		if seconds and comeBack then
			comeBack(camera.CFrame, seconds)
		end
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = ownView()
	end
	hold(0)
	refreshPrompts()
end

--[[
	Goes over everything else for a moment, whatever is asked with ViewPoint.set meanwhile. nil ends it: the view is as
	it was, and looks where it looked before.
]]
function ViewPoint.over(cframe: CFrame?, fieldOfView: number?)
	local camera = workspace.CurrentCamera
	if cframe then
		over = {
			at = cframe,
			view = fieldOfView or NORMAL_VIEW,
			before = if over then over.before else camera.CFrame,
		}
		connection = connection or RunService.RenderStepped:Connect(hold)
	elseif over then
		local before = over.before
		over = nil
		if not current and connection then
			connection:Disconnect()
			connection = nil
			camera.CFrame = before -- Roblox goes on from where the camera looks
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = ownView()
		end
	end
	hold(0)
	refreshPrompts()
end

function ViewPoint.isElsewhere(): boolean
	return current ~= nil or over ~= nil
end

-- For EyeController: the player's normal view, and what makes the way back smooth.
function ViewPoint.onReturn(view: () -> number, back: (CFrame, number) -> ())
	ownView, comeBack = view, back
end

function ViewPoint.start()
	Players.LocalPlayer:GetAttributeChangedSignal("Downed"):Connect(refreshPrompts)
	Modal.onChanged(refreshPrompts)
end

return ViewPoint
