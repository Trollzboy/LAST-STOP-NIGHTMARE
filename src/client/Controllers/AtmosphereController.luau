--[[
	The look of the picture: light, fog and colour. It adds up the hour (MoodConfig), the places the camera is
	in, the weather and what is going on (LookConfig), and the player's own brightness.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local LookConfig = require(Shared.Config.LookConfig)
local MoodConfig = require(Shared.Config.MoodConfig)
local Look = require(Shared.Logic.Look)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local Client = script.Parent.Parent
local Place = require(Client.Place)
local Settings = require(Client.Settings)
local Weather = require(Client.Weather)
local Focus = require(Client.UI.Focus)

local NORMAL_BRIGHTNESS = 2
local TOO_SMALL = 0.0015 -- a change nobody can see is not worth telling the renderer
local QUIET_SECONDS = 0.5 -- how often to look when nothing but the clock moves
local CLOCK_STEP = 0.02 -- hours. Moving the moon makes Roblox draw the sky and its shadows again

local JUMP = 12 -- studs in one frame

local AtmosphereController = {}

local targets: { [string]: Instance } = {}
local felt: { [string]: number } = {} -- how strongly each event is felt now, 0 to 1
local usedTo, dazzle = nil :: number?, 0 -- the light the eyes are used to, and how much that changes the exposure
local lastHour = 0
local drawnAt = -math.huge
local lastEye = Vector3.zero

local function isGoingOn(): { [string]: boolean }
	local player = Players.LocalPlayer
	local isDown = player:GetAttribute("Downed") ~= nil and not Focus.has("Scare")
	return {
		Title = Focus.has("Menu"),
		Camera = Focus.has("Cameras"),
		Hiding = Focus.has("Hiding"),
		Blackout = SharedState.get("Power") == false,
		Down = isDown,
		Hunted = player:GetAttribute("Hunted") == true and not isDown,
	}
end

local function set(target: any, property: string, value: any)
	local old = target[property]
	local difference = if typeof(value) == "Color3"
		then math.max(math.abs(old.R - value.R), math.abs(old.G - value.G), math.abs(old.B - value.B))
		else math.abs(old - value)
	if difference > TOO_SMALL then
		target[property] = value
	end
end

-- The hour of the shift. The results keep the last one, and before a shift it is midnight.
local function hourNow(): number
	local hour = ShiftClock.hour()
	if hour then
		lastHour = hour
	elseif SharedState.get("State") ~= "Results" then
		lastHour = 0
	end
	return lastHour
end

-- Moves every event towards on or off. Returns whether any of them moved.
local function feel(seconds: number): boolean
	local events, isMoving = isGoingOn(), false
	for name, change in LookConfig.Moments do
		local old = felt[name] or 0
		felt[name] = Look.approach(old, events[name], change, seconds)
		isMoving = isMoving or felt[name] ~= old
	end
	return isMoving
end

-- To another place in no time: the curtain was closed, or it is another camera.
local function hasJumped(): boolean
	local camera = workspace.CurrentCamera
	local at = if camera then camera.CFrame.Position else Vector3.zero
	local gap = (at - lastEye).Magnitude
	lastEye = at
	return gap > JUMP
end

-- Returns whether the eyes are still getting used to the light.
local function adapt(seconds: number): boolean
	local bright = Look.bright(Place.weights(), LookConfig.Eyes.Bright)
	local isCut = Focus.has("Menu") or Focus.has("Cameras") or hasJumped()
	local before = dazzle
	usedTo, dazzle = Look.adapt(if isCut then bright else usedTo or bright, bright, LookConfig.Eyes, seconds)
	return dazzle ~= before
end

local function draw()
	drawnAt = os.clock()
	local hour = hourNow()
	local look = Look.at(MoodConfig, hour)
	local weights = Place.weights()
	for place, weight in weights do
		if LookConfig.Places[place] then
			Look.add(look, LookConfig.Places[place], weight)
		end
	end
	Look.add(look, LookConfig.Places.Outside, Look.open(weights))
	local weather = Weather.now() :: any
	for name, change in LookConfig.Weather do
		Look.add(look, change, weather[name])
	end
	for name, change in LookConfig.Moments do
		Look.add(look, change, felt[name] or 0)
	end
	look.Lighting.ExposureCompensation += dazzle
	look.Lighting.ExposureCompensation += (Settings.get("Brightness") - NORMAL_BRIGHTNESS) * LookConfig.BrightnessStep

	if math.abs(Lighting.ClockTime - hour) > CLOCK_STEP then
		Lighting.ClockTime = hour
	end
	for group, target in targets do
		for property, value in look[group] or {} do
			set(target, property, value)
		end
	end
	local focus = targets.Focus :: DepthOfFieldEffect
	local isSoft = look.Focus ~= nil and look.Focus.FarIntensity > 0.01
	if focus.Enabled ~= isSoft then
		focus.Enabled = isSoft
	end
end

function AtmosphereController.start()
	targets.Lighting = Lighting
	for _, name in { "Atmosphere", "Grade", "Glow", "Focus" } do
		targets[name] = Lighting:WaitForChild(name)
	end
	RunService.RenderStepped:Connect(function(seconds: number)
		local hasMoved, isChanging = Place.update(), feel(seconds)
		isChanging = adapt(seconds) or isChanging
		if hasMoved or isChanging or os.clock() - drawnAt > QUIET_SECONDS then
			draw()
		end
	end)
	Settings.onChanged(draw)
end

return AtmosphereController
