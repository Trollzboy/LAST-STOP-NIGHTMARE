-- A room key with its tag, and a pile of clean linen, as real parts. Where they are held is up to the caller.
local KEY_TAG = Color3.fromRGB(120, 34, 34)
local BRASS = Color3.fromRGB(176, 142, 78)
local LINEN = { Color3.fromRGB(206, 200, 184), Color3.fromRGB(190, 184, 170) }
local LETTERS = Color3.fromRGB(236, 224, 196)
local INK = Color3.fromRGB(40, 34, 30)

local MotelThings = {}

local function shape(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material = name, size, color, material
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow, part.Massless = false, true
	return part
end

local function join(to: BasePart, part: BasePart, at: CFrame)
	local weld = Instance.new("Weld")
	weld.C0 = at
	weld.Part0, weld.Part1 = to, part
	weld.Parent = part
	part.Parent = to
end

local function write(part: BasePart, face: Enum.NormalId, text: string, size: number, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.fromEnum(Enum.Font.Oswald)
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.Parent = gui
	gui.Parent = part
end

-- The tag is held; the key hangs from it.
function MotelThings.key(number: number): BasePart
	local tag = shape("RoomKey", Vector3.new(0.34, 0.62, 0.07), KEY_TAG, Enum.Material.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		write(tag, face, tostring(number), 34, LETTERS)
	end
	join(
		tag,
		shape("Shaft", Vector3.new(0.06, 0.4, 0.04), BRASS, Enum.Material.Metal),
		CFrame.new(0, -0.5, 0)
	)
	join(
		tag,
		shape("Bit", Vector3.new(0.16, 0.1, 0.04), BRASS, Enum.Material.Metal),
		CFrame.new(0.07, -0.63, 0)
	)
	return tag
end

--[[
	A card on the board, over the hook of a room. The board has its keys painted on, as it were: they are part of the
	model and always hang there, so the card covers the one that is gone and says where it is.
]]
local CARDS = { Held = "OUT", Taken = "TAKEN", Used = "NEEDS\nLINEN" }

function MotelThings.card(hook: BasePart): BasePart
	local card = shape("KeyCard", Vector3.new(0.66, 0.74, 0.03), LETTERS, Enum.Material.SmoothPlastic)
	card.Anchored = true
	card.CFrame = hook.CFrame * CFrame.new(0, -0.05, 0) -- hides the hook and what hangs from it
	write(card, Enum.NormalId.Back, "", 26, INK)
	card.Parent = hook.Parent
	return card
end

function MotelThings.write(card: BasePart, state: string?)
	local text = CARDS[state :: string]
	card.Transparency = if text then 0 else 1
	local gui = card:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	gui.Enabled = text ~= nil
	(gui:FindFirstChildOfClass("TextLabel") :: TextLabel).Text = text or ""
end

-- Three folded sheets, one on the other.
function MotelThings.linen(): BasePart
	local bottom = shape("LinenPile", Vector3.new(1.5, 0.2, 1.05), LINEN[1], Enum.Material.Fabric)
	for i = 1, 2 do
		local sheet =
			shape("Sheet", Vector3.new(1.46 - i * 0.05, 0.19, 1.02), LINEN[i % 2 + 1], Enum.Material.Fabric)
		join(bottom, sheet, CFrame.new(0.02 * i, 0.195 * i, 0) * CFrame.Angles(0, math.rad(2 * i), 0))
	end
	return bottom
end

return MotelThings
