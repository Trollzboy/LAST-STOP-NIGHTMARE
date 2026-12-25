--[[
	The wind: clouds that move, and trees and weeds that bend. A gust is seen running through the trees from one
	side to the other. Without wind nothing moves at all, which is worse.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Client = script.Parent.Parent
local Weather = require(Client.Weather)
local EffectsController = require(script.Parent.EffectsController)
local PropController = require(script.Parent.PropController)

local CONFIG = WeatherConfig.Wind
local SKY_SECONDS = 0.5
local HARDLY = 0.01

local WindController = {}

local clouds: Clouds
local toward = CONFIG.Toward.Unit
local across = toward:Cross(Vector3.yAxis).Unit -- what a tree bends around
local wasSwaying = false

local function between(range: { number }, share: number): number
	return range[1] + (range[2] - range[1]) * share
end

-- The point on the ground that a mesh stands on, however it is turned.
local function footOf(at: CFrame, size: Vector3): Vector3
	local tall = math.abs(at.RightVector.Y) * size.X
		+ math.abs(at.UpVector.Y) * size.Y
		+ math.abs(at.LookVector.Y) * size.Z
	return at.Position - Vector3.new(0, tall / 2, 0)
end

local function moveSky()
	local now = Weather.now()
	workspace.GlobalWind = toward * between(CONFIG.Clouds, math.min(1, now.Wind * 0.7 + Weather.gust() * 0.3))
	local grey = math.max(now.Rain, now.Fog * 0.7, now.Wind * 0.5)
	local cover = between(WeatherConfig.Clouds.Cover, grey)
	if math.abs(clouds.Cover - cover) > HARDLY then
		clouds.Cover = cover
		clouds.Density = between(WeatherConfig.Clouds.Density, grey)
	end
end

local function sway(clock: number, isStill: boolean)
	local parts, places = {}, {}
	local eye = workspace.CurrentCamera.CFrame.Position
	for part, pieces in PropController.swaying() do
		local spec = CONFIG.Sway[part:GetAttribute("Prop")]
		if not isStill and (part.Position - eye).Magnitude > (spec.Near or CONFIG.SwayNear) then
			continue
		end
		for _, piece in pieces do
			local rest = part.CFrame * piece.offset
			local foot = footOf(rest, piece.mesh.Size)
			local place = rest
			if not isStill then
				local gust = Weather.gust(foot:Dot(toward) / CONFIG.GustTravels)
				local phase = foot.X * 1.7 + foot.Z * 2.9
				local swing = math.sin(clock * spec.Often * 2 * math.pi + phase)
				local bend = math.rad(spec.Bend) * gust * (0.6 + 0.4 * swing)
				local side = math.rad(spec.Bend) * gust * 0.25 * math.sin(clock * spec.Often * 4.1 + phase)
				place = CFrame.new(foot)
					* CFrame.fromAxisAngle(across, -bend)
					* CFrame.fromAxisAngle(toward, side)
					* CFrame.new(-foot)
					* rest
			end
			table.insert(parts, piece.mesh)
			table.insert(places, place)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function WindController.start()
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Color = WeatherConfig.Clouds.Color
	clouds.Cover, clouds.Density = WeatherConfig.Clouds.Cover[1], WeatherConfig.Clouds.Density[1]
	clouds.Parent = workspace.Terrain
	moveSky()

	local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local step = 1 / (if isPhone then CONFIG.StepsPerSecondPhone else CONFIG.StepsPerSecond)
	local sinceSky, sinceSway = 0, 0
	RunService.RenderStepped:Connect(function(seconds: number)
		sinceSky += seconds
		sinceSway += seconds
		if sinceSky >= SKY_SECONDS then
			sinceSky = 0
			moveSky()
		end
		if sinceSway >= step then
			sinceSway = 0
			local isSwaying = EffectsController.isMoving()
			if isSwaying or wasSwaying then
				sway(workspace:GetServerTimeNow() % 3600, not isSwaying)
			end
			wasSwaying = isSwaying
		end
	end)
end

return WindController
