-- Draws the items on each shelf from its Stock attribute. Local only: the server keeps the count.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Products = require(Shared.Config.Products)
local StationConfig = require(Shared.Config.StationConfig)
local ShelfLayout = require(Shared.Logic.ShelfLayout)
local Props = require(script.Parent.Parent.Props)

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

local function decorate(display: BasePart)
	if displays[display] then
		return
	end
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
	end
	displays[display] = {}
	display:GetAttributeChangedSignal("Stock"):Connect(refresh)
	display:GetAttributeChangedSignal("ProductId"):Connect(refresh)
	refresh()
end

function StockController.start()
	for _, display in CollectionService:GetTagged(MapTags.Shelf) do
		decorate(display)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Shelf):Connect(decorate)
end

return StockController
