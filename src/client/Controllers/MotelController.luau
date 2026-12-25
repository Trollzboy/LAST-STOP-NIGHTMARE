--[[
	The doors of rooms 11 to 13, and the bell on the desk. The front of the rooms is one model, with its doors shut.
	While one is open, a door of its own swings there, with the dark behind it, and both are gone when it is shut
	again. What each room needs is in the words of the prompts. See server/Services/MotelService.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DoorConfig = require(Shared.Config.DoorConfig)
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local DoorController = require(script.Parent.DoorController)

local BRASS = Color3.fromRGB(176, 142, 78)
local AFTER_SHUT = DoorConfig.Seconds + 0.5 -- by then it has come to rest

local MotelController = {}

local function decorate(leaf: BasePart): { BasePart }
	local knob = Instance.new("Part")
	knob.Name = "Knob"
	knob.Shape = Enum.PartType.Ball
	knob.Size = Vector3.one * 0.26
	knob.Color, knob.Material = BRASS, Enum.Material.Metal
	knob.CanCollide, knob.CanQuery, knob.CanTouch, knob.Massless = false, false, false, true
	knob.CastShadow = false
	local weld = Instance.new("Weld")
	weld.C0 = CFrame.new(leaf.Size.X / 2 - 0.3, -0.4, leaf.Size.Z / 2 + 0.1)
	weld.Part0, weld.Part1 = leaf, knob
	weld.Parent = knob
	knob.Parent = leaf
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Number"
	gui.Face = Enum.NormalId.Back -- the side that is outside while it is shut
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, 0.08)
	label.Size = UDim2.fromScale(1, 0.12)
	label.FontFace = Font.fromEnum(Enum.Font.Oswald)
	label.Text = tostring(leaf:GetAttribute("Room"))
	label.TextColor3 = BRASS
	label.TextSize = 30
	label.Parent = gui
	gui.Parent = leaf
	return { leaf, knob }
end

local function hang(leaf: BasePart)
	local parts = decorate(leaf)
	local number = leaf:GetAttribute("Room")
	local serial = 0
	local function show(isThere: boolean)
		for _, part in parts do
			part.Transparency = if isThere then 0 else 1
		end
		for _, dark in CollectionService:GetTagged(MapTags.RoomDark) do
			if dark:GetAttribute("Room") == number then
				dark.Transparency = if isThere then 0 else 1
			end
		end
		(leaf:FindFirstChild("Number") :: SurfaceGui).Enabled = isThere
	end
	local middle = leaf.Position
	DoorController.hang(leaf)
	show(leaf:GetAttribute("IsOpen") == true)
	leaf:GetAttributeChangedSignal("IsOpen"):Connect(function()
		serial += 1
		local now, isOpen = serial, leaf:GetAttribute("IsOpen") == true
		if SharedState.get("State") == "Shift" then
			Sounds.play(if isOpen then "DoorOpen" else "DoorShut", { at = middle })
		end
		if isOpen then
			show(true)
		else
			task.delay(AFTER_SHUT, function()
				if serial == now then
					show(false)
				end
			end)
		end
	end)
end

local function listen(desk: BasePart)
	desk:GetAttributeChangedSignal("Wants"):Connect(function()
		if desk:GetAttribute("Wants") then
			Sounds.play("DeskBell")
		end
	end)
end

function MotelController.start()
	for tag, add in { [MapTags.RoomDoor] = hang, [MapTags.MotelDesk] = listen } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		for _, part in CollectionService:GetTagged(tag) do
			add(part)
		end
	end
end

return MotelController
