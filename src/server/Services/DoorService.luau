--[[
	Swinging doors. A door is one anchored part tagged "Door" and "Interactable" with Kind = "Door".
	Part attributes: HingeOffset (studs from centre to hinge along the part's X axis), OpenAngle (degrees).
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local InteractionService = require(script.Parent.InteractionService)

local SWING = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local DoorService = {}

type Door = { closed: CFrame, opened: CFrame, isOpen: boolean, tween: Tween? }

local doors: { [BasePart]: Door } = {}

local function setOpen(part: BasePart, isOpen: boolean)
	local door = doors[part]
	if not door or door.isOpen == isOpen then
		return
	end
	door.isOpen = isOpen
	if door.tween then
		door.tween:Cancel()
	end
	InteractionService.update(part, { ActionText = if isOpen then "Close" else "Open" })

	-- Not solid while swinging, so it cannot shove or trap anyone.
	part.CanCollide = false
	local tween = TweenService:Create(part, SWING, { CFrame = if isOpen then door.opened else door.closed })
	door.tween = tween
	tween.Completed:Connect(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed then
			part.CanCollide = true
		end
	end)
	tween:Play()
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
			tween = nil,
		}
	end
	InteractionService.register("Door", {
		states = { Shift = true, Results = true },
		action = function(_player, part)
			local door = doors[part]
			if door then
				setOpen(part, not door.isOpen)
			end
		end,
	})
end

return DoorService
