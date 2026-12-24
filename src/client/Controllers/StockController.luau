-- Draws the items on each shelf from its Stock attribute. Local only: the server keeps the count.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Products = require(Shared.Config.Products)
local StationConfig = require(Shared.Config.StationConfig)
local ShelfLayout = require(Shared.Logic.ShelfLayout)

local StockController = {}

local function decorate(display: BasePart)
	local size = display.Size
	local facing = display:GetAttribute("Facing")
	local items: { BasePart } = {}
	for i, slot in ShelfLayout.slots(size.X, size.Y, size.Z, facing, StationConfig.ShelfCapacity) do
		local item = Instance.new("Part")
		item.Name = "StockItem"
		item.Anchored = true
		item.CanCollide = false
		item.CanQuery = false
		item.CanTouch = false
		item.CastShadow = false
		item.Material = Enum.Material.SmoothPlastic
		item.Size = Vector3.new(slot.sizeX, slot.sizeY, slot.sizeZ)
		item.CFrame = display.CFrame * CFrame.new(slot.x, slot.y, slot.z)
		item.Parent = display
		items[i] = item
	end

	local function refresh()
		local product = Products.ById[display:GetAttribute("ProductId")]
		local stock = display:GetAttribute("Stock") or 0
		for i, item in items do
			item.Transparency = if product and i <= stock then 0 else 1
			if product then
				item.Color = product.Color
			end
		end
	end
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
