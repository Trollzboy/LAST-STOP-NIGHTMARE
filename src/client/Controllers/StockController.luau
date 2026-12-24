--[[
	Draws the items on each shelf from its Stock attribute. Local only: the server keeps the count.
	Someone with a box sees a small sign with the count at every shelf that has room.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Products = require(Shared.Config.Products)
local StationConfig = require(Shared.Config.StationConfig)
local ShelfLayout = require(Shared.Logic.ShelfLayout)
local Client = script.Parent.Parent
local Props = require(Client.Props)
local Create = require(Client.UI.Create)
local Theme = require(Client.UI.Theme)

local SIGN_WIDTH, SIGN_HEIGHT = 58, 30
local SIGN_RANGE = 45 -- studs
local SIGN_ABOVE = 0.8 -- studs over a low shelf. On a cooler it is at its middle
local LOW_SHELF = 3 -- studs high

local StockController = {}

local displays: { [BasePart]: { BasePart } } = {}

-- One plain block per item, for products without a mesh.
local function blocks(display: BasePart, color: Color3): { BasePart }
	local items = {}
	local size = display.Size
	local facing = display:GetAttribute("Facing")
	for i, slot in ShelfLayout.slots(size.X, size.Y, size.Z, facing, StationConfig.ShelfCapacity) do
		local item = Instance.new("Part")
		item.Anchored = true
		item.CanCollide = false
		item.CanQuery = false
		item.CanTouch = false
		item.Material = Enum.Material.SmoothPlastic
		item.Color = color
		item.Size = Vector3.new(slot.sizeX, slot.sizeY, slot.sizeZ)
		item.CFrame = display.CFrame * CFrame.new(slot.x, slot.y, slot.z)
		items[i] = item
	end
	return items
end

local function meshes(display: BasePart, name: string): { BasePart }
	local items = {}
	local size = display.Size
	local facing = display:GetAttribute("Facing")
	local turn = CFrame.Angles(0, if facing == "West" then math.pi else 0, 0)
	for i, place in ShelfLayout.places(size.X, size.Y, size.Z, facing, StationConfig.ShelfCapacity) do
		local item, middle = Props.clone(name)
		item.CFrame = display.CFrame * CFrame.new(place.x, place.y, place.z) * turn * middle
		items[i] = item
	end
	return items
end

local function clear(display: BasePart)
	for _, item in displays[display] or {} do
		item:Destroy()
	end
	displays[display] = nil
end

-- "2/6", in front of the shelf so that its other side does not show it.
local function createSign(display: BasePart): () -> ()
	local size = display.Size
	local side = if display:GetAttribute("Facing") == "West" then -1 else 1
	local board = Create.board({
		Name = "Room",
		Adornee = display,
		Enabled = false,
		MaxDistance = SIGN_RANGE,
		Size = UDim2.fromOffset(SIGN_WIDTH, SIGN_HEIGHT),
		StudsOffsetWorldSpace = Vector3.new(
			side * (size.X / 2 + 0.4),
			if size.Y < LOW_SHELF then size.Y / 2 + SIGN_ABOVE else 0,
			0
		),
		Parent = display,
	})
	local label = Create.instance("TextLabel", {
		Name = "Text",
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		FontFace = Theme.Mono,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		TextSize = 18,
		Parent = board,
	}, { Create.corner(Theme.CornerSmall), Create.stroke(Theme.Accent, 0.4) })
	return function()
		local stock = display:GetAttribute("Stock") or 0
		board.Enabled = Players.LocalPlayer:GetAttribute("BoxCount") ~= nil
			and stock < StationConfig.ShelfCapacity
		label.Text = `{stock}/{StationConfig.ShelfCapacity}`
		label.TextColor3 = if stock == 0 then Theme.Bad else Theme.Accent
	end
end

local function decorate(display: BasePart)
	if displays[display] then
		return
	end
	local refreshSign = createSign(display)
	local shown: string?
	local function refresh()
		local product = Products.ById[display:GetAttribute("ProductId")]
		local stock = display:GetAttribute("Stock") or 0
		if product and product.Id ~= shown then
			shown = product.Id
			clear(display)
			displays[display] = if Props.has(product.Id)
				then meshes(display, product.Id)
				else blocks(display, product.Color)
			for _, item in displays[display] do
				item.Name = "StockItem"
				item.CastShadow = false
				item.Parent = display
			end
		end
		for i, item in displays[display] do
			item.Transparency = if product and i <= stock then 0 else 1
		end
		refreshSign()
	end
	displays[display] = {}
	display:GetAttributeChangedSignal("Stock"):Connect(refresh)
	display:GetAttributeChangedSignal("ProductId"):Connect(refresh)
	Players.LocalPlayer:GetAttributeChangedSignal("BoxCount"):Connect(refreshSign)
	refresh()
end

function StockController.start()
	for _, display in CollectionService:GetTagged(MapTags.Shelf) do
		decorate(display)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Shelf):Connect(decorate)
end

return StockController
