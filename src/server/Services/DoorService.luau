--[[
	Swinging doors. A door is one anchored part tagged "Door" and "Interactable" with Kind = "Door".
	Part attributes: HingeOffset (studs from centre to hinge along the part's X axis), OpenAngle (degrees).

	Here a door is either open or shut, at once. Its IsOpen attribute tells every device to swing it there
	(DoorController), which is smooth, while moving it from here would be seen in small jerks.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DoorConfig = require(ReplicatedStorage.Shared.Config.DoorConfig)
local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local InteractionService = require(script.Parent.InteractionService)

local DOUBLE_PRESS_SECONDS = 0.6 -- two players pressing the same door at once must not undo each other

local DoorService = {}

type Door = {
	closed: CFrame,
	opened: CFrame,
	isOpen: boolean,
	swinging: thread?,
	changedAt: number,
	changedBy: Player?,
}

local doors: { [BasePart]: Door } = {}

local function setOpen(part: BasePart, isOpen: boolean, player: Player?)
	local door = doors[part]
	if not door or door.isOpen == isOpen then
		return
	end
	door.isOpen = isOpen
	door.changedAt, door.changedBy = os.clock(), player
	part:SetAttribute("IsOpen", isOpen)
	if door.swinging then
		task.cancel(door.swinging)
	end
	InteractionService.update(part, { ActionText = if isOpen then "Close" else "Open" })

	-- Not solid while swinging, so it cannot shove or trap anyone.
	part.CanCollide = false
	part.CFrame = if isOpen then door.opened else door.closed
	door.swinging = task.delay(DoorConfig.Seconds, function()
		door.swinging = nil
		part.CanCollide = true
	end)
end

function DoorService.isOpen(part: BasePart): boolean
	return doors[part] ~= nil and doors[part].isOpen
end

-- Opens or shuts a door without a player.
function DoorService.open(part: BasePart)
	setOpen(part, true)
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
		local hinge = CFrame.new(part:GetAttribute("HingeOffset") or part.Size.X / 2, 0, 0)
		local swing = CFrame.Angles(0, math.rad(part:GetAttribute("OpenAngle") or 90), 0)
		doors[part] = {
			closed = part.CFrame,
			opened = part.CFrame * hinge * swing * hinge:Inverse(),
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
