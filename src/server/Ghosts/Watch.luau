--[[
	What the ghosts know: who looks where, whose flashlight shines on what, and what is about to drive through them.

	The server does not know the camera of a player, only which way their body looks. In first person that is the same
	to the left and right, and up and down hardly matters at the distances ghosts keep.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GhostConfig = require(Shared.Config.GhostConfig)
local LookConfig = require(Shared.Config.LookConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local LanePath = require(Shared.Logic.LanePath)
local Look = require(Shared.Logic.Look)
local Rooms = require(Shared.Logic.Rooms)
local VehicleLanes = require(Shared.VehicleLanes)
local Server = script.Parent.Parent
local HuntMap = require(Server.Entities.HuntMap)
local Requests = require(Server.Requests)
local CCTVService = require(Server.Services.CCTVService)

local FLAT = Vector3.new(1, 0, 1)
local REACH = { [RuntimeTags.Customer] = GhostConfig.Alone, [RuntimeTags.Resident] = GhostConfig.Beside }

local Watch = {}

export type Eye = {
	player: Player?, -- nil for a security camera that somebody watches
	at: Vector3,
	look: Vector3,
	isOutside: boolean,
	hasLight: boolean,
}

local boxes: { Look.Box }? = nil

function Watch.isOutside(position: Vector3): boolean
	if not boxes then
		boxes = {}
		for _, part in CollectionService:GetTagged(MapTags.LightZone) do
			table.insert(
				boxes :: any,
				{ place = part:GetAttribute("Place"), at = part.CFrame, half = part.Size / 2 }
			)
		end
	end
	local place = Look.main(Look.places(boxes :: any, position, LookConfig.SoftEdge), Look.Outside)
	return Rooms.of(place) == "Outside"
end

-- Everybody who can look at something now, and every camera that somebody watches.
function Watch.eyes(): { Eye }
	local eyes: { Eye } = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and Requests.isAble(player) then
			local at = root.Position + Vector3.new(0, GhostConfig.Sight.Eyes, 0)
			table.insert(eyes, {
				player = player,
				at = at,
				look = root.CFrame.LookVector,
				isOutside = Watch.isOutside(at),
				hasLight = player:GetAttribute("Flashlight") == true,
			})
		end
	end
	for _, camera in CCTVService.watched() do
		table.insert(eyes, {
			player = nil,
			at = camera.Position,
			look = camera.LookVector,
			isOutside = false,
			hasLight = false,
		})
	end
	return eyes
end

-- Whether a direction is within an angle of another, seen from above.
local function isToward(look: Vector3, gap: Vector3, angle: number): boolean
	local a, b = look * FLAT, gap * FLAT
	if a.Magnitude < 1e-3 or b.Magnitude < 1e-3 then
		return true
	end
	return a.Unit:Dot(b.Unit) >= math.cos(angle)
end

-- Whether nothing solid hides all of a body that stands at `feet`. A post in front of its middle does not.
function Watch.isOpen(eye: Eye, feet: Vector3): boolean
	local gap = (feet - eye.at) * FLAT
	local side = if gap.Magnitude > 1e-3
		then Vector3.new(-gap.Z, 0, gap.X).Unit * GhostConfig.HalfWidth
		else FLAT
	for _, height in GhostConfig.Heights do
		local at = feet + Vector3.new(0, height, 0)
		for _, aside in { Vector3.zero, side, -side } do
			if HuntMap.canSee(eye.at, at + aside) then
				return true
			end
		end
	end
	return false
end

local function sees(eye: Eye, feet: Vector3): (boolean, boolean)
	local gap = feet - eye.at
	local sight = if eye.player then GhostConfig.Sight else GhostConfig.Camera
	if
		gap.Magnitude > sight.Far
		or not isToward(eye.look, gap, sight.Angle)
		or not Watch.isOpen(eye, feet)
	then
		return false, false
	end
	local light = GhostConfig.Light
	return true, eye.hasLight and gap.Magnitude < light.Far and isToward(eye.look, gap, light.Angle)
end

function Watch.isSeen(feet: Vector3, eyes: { Eye }): boolean
	for _, eye in eyes do
		if sees(eye, feet) then
			return true
		end
	end
	return false
end

-- How far away the nearest player is who could walk up to it, and who that is.
function Watch.nearest(feet: Vector3, eyes: { Eye }): (number, Eye?)
	local best, who = math.huge, nil
	for _, eye in eyes do
		if eye.player then
			local distance = ((eye.at - feet) * FLAT).Magnitude
			if distance < best and (eye.isOutside or Watch.isOpen(eye, feet)) then
				best, who = distance, eye
			end
		end
	end
	return best, who
end

function Watch.sense(feet: Vector3, eyes: { Eye }): { near: number, isSeen: boolean, isLit: boolean }
	local isSeen, isLit = false, false
	for _, eye in eyes do
		local one, light = sees(eye, feet)
		isSeen, isLit = isSeen or one, isLit or light
	end
	return { near = Watch.nearest(feet, eyes), isSeen = isSeen, isLit = isLit }
end

-- Where a car is now. The server only knows when it set off. See VehicleController.
local function placeOf(car: Model): (Vector3?, boolean)
	local leg, startedAt = car:GetAttribute("Leg"), car:GetAttribute("LegStartedAt")
	local duration = car:GetAttribute("LegDuration")
	if not leg or not startedAt or not duration then
		return nil, false
	end
	local t = (workspace:GetServerTimeNow() - startedAt) / duration
	local path = VehicleLanes.get(car:GetAttribute("Lane"))[leg]
	return (path:at(LanePath.ease(leg, t) * path.length)), t < 1
end

-- Whether a customer, a regular or a car is about to go through somebody who stands there.
function Watch.isInTheWay(feet: Vector3): boolean
	for _, car in CollectionService:GetTagged(RuntimeTags.Vehicle) do
		local at, isMoving = placeOf(car :: Model)
		if at and isMoving and ((at - feet) * FLAT).Magnitude < GhostConfig.CarReach then
			return true
		end
	end
	for tag, reach in REACH do
		for _, model in CollectionService:GetTagged(tag) do
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and ((root.Position - feet) * FLAT).Magnitude < reach then
				return true
			end
		end
	end
	return false
end

return Watch
