--[[
	Swinging doors. A door is one anchored part tagged "Door" and "Interactable" with Kind = "Door".
	Part attributes: HingeOffset (studs from centre to hinge along the part's X axis), OpenAngle (degrees).
	It opens away from whoever opens it, so that it never goes through them: the attribute Way says to which side.

	Here a door is either open or shut, at once. Its IsOpen attribute tells every device to swing it there
	(DoorController), which is smooth, while moving it from here would be seen in small jerks.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DoorConfig = require(ReplicatedStorage.Shared.Config.DoorConfig)
local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local Swing = require(ReplicatedStorage.Shared.Logic.Swing)
local InteractionService = require(script.Parent.InteractionService)

local DOUBLE_PRESS_SECONDS = 0.6 -- two players pressing the same door at once must not undo each other

local DoorService = {}

type Door = {
	closed: CFrame,
	offset: number,
	angle: number,
	isOpen: boolean,
	swinging: thread?,
	changedAt: number,
	changedBy: Player?,
}

local doors: { [BasePart]: Door } = {}

local function openedAt(part: BasePart, door: Door, way: number): CFrame
	local hinge = Swing.hinge(part.Size, door.offset, door.angle, way)
	return door.closed * Swing.at(hinge, math.rad(door.angle) * way)
end

local function rootOf(player: Player?): BasePart?
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- `from`: where whoever opens it stands. Without it, it opens as the map says.
local function setOpen(part: BasePart, isOpen: boolean, player: Player?, from: Vector3?)
	local door = doors[part]
	if not door or door.isOpen == isOpen then
		return
	end
	door.isOpen = isOpen
	door.changedAt, door.changedBy = os.clock(), player
	local root = rootOf(player)
	local place = from or root and root.Position
	local way = 1
	if isOpen then
		if place then
			way = Swing.awayFrom(door.offset, door.angle, door.closed:PointToObjectSpace(place))
		end
		part:SetAttribute("Way", way) -- first, so that devices know it when the door moves
	end
	part:SetAttribute("IsOpen", isOpen)
	if door.swinging then
		task.cancel(door.swinging)
	end
	InteractionService.update(part, { ActionText = if isOpen then "Close" else "Open" })

	-- Not solid while swinging, so it cannot shove or trap anyone.
	part.CanCollide = false
	part.CFrame = if isOpen then openedAt(part, door, way) else door.closed
	door.swinging = task.delay(DoorConfig.Seconds, function()
		door.swinging = nil
		part.CanCollide = true
	end)
end

function DoorService.isOpen(part: BasePart): boolean
	return doors[part] ~= nil and doors[part].isOpen
end

-- Opens or shuts a door without a player.
function DoorService.open(part: BasePart, from: Vector3?)
	setOpen(part, true, nil, from)
end
function DoorService.shut(part: BasePart)
	setOpen(part, false)
end

-- A shut door that the straight line between two places goes through.
function DoorService.shutDoorBetween(from: Vector3, to: Vector3): BasePart?
	for part, door in doors do
		if not door.isOpen then
			local a, b = door.closed:PointToObjectSpace(from), door.closed:PointToObjectSpace(to)
			if (a.Z > 0) ~= (b.Z > 0) then
				local crossing = a:Lerp(b, a.Z / (a.Z - b.Z))
				if math.abs(crossing.X) < part.Size.X / 2 + 1 then
					return part
				end
			end
		end
	end
	return nil
end

function DoorService.closeAll()
	for part in doors do
		setOpen(part, false)
	end
end

function DoorService.start()
	for _, part in CollectionService:GetTagged(MapTags.Door) do
		doors[part] = {
			closed = part.CFrame,
			offset = part:GetAttribute("HingeOffset") or part.Size.X / 2,
			angle = part:GetAttribute("OpenAngle") or 90,
			isOpen = false,
			swinging = nil,
			changedAt = -math.huge,
			changedBy = nil,
		}
	end
	InteractionService.register("Door", {
		states = { Shift = true, Results = true },
		action = function(player, part)
			local door = doors[part]
			local isDoublePress = door
				and player ~= door.changedBy
				and os.clock() - door.changedAt < DOUBLE_PRESS_SECONDS
			if door and not isDoublePress then
				setOpen(part, not door.isOpen, player)
			end
		end,
	})
end

return DoorService
