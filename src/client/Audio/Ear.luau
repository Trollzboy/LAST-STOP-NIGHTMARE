--[[
	Where the player hears from, and what walls and doors take from a sound on its way there.

	The ears are on the character's head and turn with the camera, so what is heard fits the body and not a
	camera that floats behind it, or a security camera in another room. On the title the camera listens.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Swing = require(Shared.Logic.Swing)
local SoundConfig = require(Shared.Config.SoundConfig)
local Look = require(Shared.Logic.Look)
local Rooms = require(Shared.Logic.Rooms)
local Client = script.Parent.Parent
local Place = require(Client.Place)
local Focus = require(Client.UI.Focus)

local Ear = {}

local A_STEP = 0.2 -- studs
local BESIDE_DOOR = 4 -- studs from a door: that far, it is surely the room behind it

local at = CFrame.identity
local lastAt: Vector3? = nil
local weights: { [string]: number } = {}
local main = Look.Outside
local isCamera = false
local placesKnown = 0
local doors: { [BasePart]: Rooms.Door } = {}
local doorList: { Rooms.Door } = {}

-- How a door hangs when it is shut, also if it is open now.
local function shutPlace(part: BasePart): CFrame
	if part:GetAttribute("IsOpen") and part:HasTag(MapTags.Door) then
		local offset = part:GetAttribute("HingeOffset") or part.Size.X / 2
		local degrees, way = part:GetAttribute("OpenAngle") or 90, part:GetAttribute("Way") or 1
		local hinge = Swing.hinge(part.Size, offset, degrees, way)
		return part.CFrame * Swing.at(hinge, math.rad(degrees) * way):Inverse()
	end
	return part.CFrame
end

-- Which rooms it is between.
local function findRooms(part: BasePart, door: Rooms.Door)
	local shut = shutPlace(part)
	door.a = Rooms.of(Place.of((shut * CFrame.new(0, 0, BESIDE_DOOR)).Position))
	door.b = Rooms.of(Place.of((shut * CFrame.new(0, 0, -BESIDE_DOOR)).Position))
end

local function addDoor(part: BasePart)
	if doors[part] then
		return
	end
	local door = { a = "", b = "", isOpen = part:GetAttribute("IsOpen") == true }
	findRooms(part, door)
	doors[part] = door
	table.insert(doorList, door)
	part:GetAttributeChangedSignal("IsOpen"):Connect(function()
		door.isOpen = part:GetAttribute("IsOpen") == true
	end)
end

local function removeDoor(part: BasePart)
	local index = table.find(doorList, doors[part])
	if index then
		table.remove(doorList, index)
	end
	doors[part] = nil
end

function Ear.update()
	if placesKnown ~= Place.version() then -- the map may arrive after us, piece by piece
		placesKnown = Place.version()
		lastAt = nil
		for part, door in doors do
			findRooms(part, door)
		end
	end
	local camera, player = workspace.CurrentCamera, Players.LocalPlayer
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if head and not Focus.has("Menu") then
		local isWatching = player:GetAttribute("Job") == "Cameras"
		local turn = if isWatching or not camera then head.CFrame.Rotation else camera.CFrame.Rotation
		at = CFrame.new(head.Position) * turn
		SoundService:SetListener(Enum.ListenerType.CFrame, at)
		isCamera = false
	elseif camera then
		at = camera.CFrame
		if not isCamera then
			SoundService:SetListener(Enum.ListenerType.Camera)
			isCamera = true
		end
	end
	if not lastAt or (at.Position - lastAt).Magnitude > A_STEP then
		lastAt = at.Position
		weights = Place.around(at.Position)
		main = Look.main(weights, main)
	end
end

function Ear.at(): CFrame
	return at
end

-- How much of each place the player is in. See Look.places.
function Ear.weights(): { [string]: number }
	return weights
end

function Ear.room(): string
	return Rooms.of(main)
end

-- What is lost from a room to the ear: dB, and how dull it gets.
function Ear.lossFrom(room: string): (number, number)
	return Rooms.between(room, Rooms.of(main), doorList, SoundConfig.Walls)
end

function Ear.loss(position: Vector3): (number, number)
	return Ear.lossFrom(Rooms.of(Place.of(position)))
end

function Ear.start()
	for _, rooms in SoundConfig.Doorways do
		table.insert(doorList, { a = rooms[1], b = rooms[2], isOpen = true })
	end
	for _, tag in { MapTags.Door, MapTags.AutoDoor } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(addDoor)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(removeDoor)
		for _, part in CollectionService:GetTagged(tag) do
			addDoor(part)
		end
	end
end

return Ear
