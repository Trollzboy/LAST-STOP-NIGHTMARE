--[[
	Swings the doors. The server only says that a door is open or shut; every device moves it there by itself,
	in every frame, so that it is smooth right in front of the player's eyes. Attributes: see DoorService.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local DoorConfig = require(Shared.Config.DoorConfig)
local MapTags = require(Shared.Config.MapTags)
local Swing = require(Shared.Logic.Swing)

local DONE = 0.002 -- radians, and radians a second
local SLOW = 0.16 -- of the usual speed, for a door that nobody touches

local DoorController = {}

type Door = {
	part: BasePart,
	closed: CFrame,
	hinge: CFrame,
	way: number, -- to which side it opens, or opened last. See Logic/Swing
	angle: number, -- as it is drawn
	speed: number,
	goal: number,
	waits: number, -- seconds until the lever is down
	open: number, -- how far it opens
	lean: number, -- how far it stands ajar while it is shut
	isSlow: boolean, -- moved by nobody
}
local doors: { [BasePart]: Door } = {}
local moving: { [BasePart]: Door } = {}

local function place(door: Door, angle: number): CFrame
	return door.closed * Swing.at(door.hinge, angle)
end

local function step(dt: number)
	for part, door in moving do
		if door.waits > 0 then
			door.waits -= dt
			part.CFrame = place(door, door.angle)
			continue
		end
		-- A door that opens swings a little past its end; one that shuts meets its frame.
		local isOpening = door.goal ~= 0
		local speed = DoorConfig.Speed * (if door.isSlow then SLOW else 1)
		local rub = if isOpening and not door.isSlow then 2 - DoorConfig.Settle * 2 else 2
		local left = math.min(dt, 0.1)
		while left > 0 do -- in small parts, so that a slow device sees the same
			local part_ = math.min(left, 1 / 120)
			door.speed += ((door.goal - door.angle) * speed * speed - door.speed * rub * speed) * part_
			door.angle += door.speed * part_
			left -= part_
		end
		if math.abs(door.goal - door.angle) < DONE and math.abs(door.speed) < DONE * 10 then
			door.angle, door.speed = door.goal, 0
			moving[part] = nil
		end
		part.CFrame = place(door, door.angle)
	end
end

-- From now on this part swings as its IsOpen says. Every Door does.
function DoorController.hang(part: BasePart)
	if doors[part] then
		return
	end
	local offset, degrees =
		part:GetAttribute("HingeOffset") or part.Size.X / 2, part:GetAttribute("OpenAngle") or 90
	local isOpen = part:GetAttribute("IsOpen") == true
	local way = part:GetAttribute("Way") or 1
	local hinge = Swing.hinge(part.Size, offset, degrees, way)
	local open = math.rad(degrees) * way
	local swung = Swing.at(hinge, open)
	local door: Door = {
		part = part,
		closed = if isOpen then part.CFrame * swung:Inverse() else part.CFrame,
		hinge = hinge,
		way = way,
		angle = if isOpen then open else 0,
		speed = 0,
		goal = if isOpen then open else 0,
		waits = 0,
		open = open,
		lean = 0,
		isSlow = false,
	}
	doors[part] = door
	part:GetAttributeChangedSignal("IsOpen"):Connect(function()
		if doors[part] ~= door then
			return
		end
		door.lean, door.isSlow = 0, false
		local now = part:GetAttribute("Way") or 1
		if part:GetAttribute("IsOpen") and now ~= door.way then
			-- To the other side this time. If it was not quite shut yet, it goes on from there.
			door.way, door.angle, door.speed = now, 0, 0
			door.hinge = Swing.hinge(part.Size, offset, degrees, now)
			door.open = math.rad(degrees) * now
		end
		door.goal = if part:GetAttribute("IsOpen") then door.open else 0
		door.waits = if door.angle == 0 then DoorConfig.LatchSeconds else 0
		moving[part] = door
		part.CFrame = place(door, door.angle) -- not for one frame where the server has put it
	end)
end

-- Lets a shut door stand open by a few degrees, or shuts it again with 0. Only to look at: for everything else
-- it is still shut. As soon as somebody uses it, it is a door like any other.
function DoorController.lean(part: BasePart, degrees: number)
	local door = doors[part]
	if not door or part:GetAttribute("IsOpen") then
		return
	end
	door.lean = math.rad(degrees) * math.sign(door.open)
	door.goal, door.isSlow, door.waits = door.lean, true, 0
	moving[part] = door
end

function DoorController.start()
	CollectionService:GetInstanceAddedSignal(MapTags.Door):Connect(DoorController.hang)
	-- Parts far away are taken out of the game and can come back later.
	CollectionService:GetInstanceRemovedSignal(MapTags.Door):Connect(function(part)
		doors[part], moving[part] = nil, nil
	end)
	for _, part in CollectionService:GetTagged(MapTags.Door) do
		DoorController.hang(part)
	end
	RunService.RenderStepped:Connect(step)
end

return DoorController
