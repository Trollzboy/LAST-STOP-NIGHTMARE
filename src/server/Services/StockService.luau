--[[
	Shelf stock. Customers take items; players carry a box from the supply crate and refill shelves.

	Each display part gets the attributes ProductId and Stock, which clients use to draw the items.
	A player's BoxCount attribute is how many items are left in the box they carry.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Products = require(Shared.Config.Products)
local MotionConfig = require(Shared.Config.MotionConfig)
local StationConfig = require(Shared.Config.StationConfig)
local Inventory = require(Shared.Logic.Inventory)
local Hands = require(script.Parent.Parent.Hands)
local Notify = require(script.Parent.Parent.Notify)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)
local UpgradeService = require(script.Parent.UpgradeService)

local SHIFT_ONLY = { Shift = true }
local HOLD = "Box"

local StockService = {}

local displays: { [string]: BasePart } = {} -- by product id
local inventory = nil
local boxes: { [Player]: { part: BasePart, count: number } } = {}

local function publish(productId: string)
	local part = displays[productId]
	local count = if inventory then inventory:count(productId) else 0
	part:SetAttribute("Stock", count)
	InteractionService.update(part, {
		ObjectText = `{Products.ById[productId].Name} ({count}/{StationConfig.ShelfCapacity})`,
		Enabled = count < StationConfig.ShelfCapacity,
	})
end

local function dropBox(player: Player)
	local box = boxes[player]
	if box then
		boxes[player] = nil
		Hands.free(player, HOLD)
		player:SetAttribute("BoxCount", nil)
		box.part:Destroy()
	end
end

local function giveBox(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local capacity = UpgradeService.value("Storage")
	local part = Instance.new("Part")
	part.Name = "StockBox"
	part.Size = Vector3.new(2, 1.4, 1.4)
	part.Color = Color3.fromRGB(156, 118, 78)
	part.Material = Enum.Material.WoodPlanks
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = root.CFrame * MotionConfig.BoxPlace
	part:SetAttribute("Prop", "StockBox")
	CollectionService:AddTag(part, MapTags.Prop)
	-- A weld whose place can be changed: devices lift it from the floor. See CarryController.
	local weld = Instance.new("Weld")
	weld.C0 = MotionConfig.BoxPlace
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = character

	Hands.take(player, HOLD, function()
		dropBox(player)
	end)
	boxes[player] = { part = part, count = capacity }
	player:SetAttribute("BoxCount", capacity)
	-- Respawning or leaving destroys the character, and the box with it.
	part.Destroying:Once(function()
		if boxes[player] and boxes[player].part == part then
			boxes[player] = nil
			Hands.free(player, HOLD)
			player:SetAttribute("BoxCount", nil)
		end
	end)
end

local function onCrate(player: Player)
	local box = boxes[player]
	if box and box.count >= UpgradeService.value("Storage") then
		Notify.player(player, "Your box is already full", "Info")
		return
	end
	dropBox(player)
	giveBox(player)
end

local function onShelf(player: Player, part: BasePart)
	local box = boxes[player]
	if not box then
		Notify.player(player, "Take a box from the storage room first", "Info")
		return
	end
	local productId = part:GetAttribute("ProductId")
	local added = inventory:add(productId, box.count)
	box.count -= added
	publish(productId)
	if added > 0 then
		TeamService.credit(player, "Restocked", added)
	end
	if box.count == 0 then
		dropBox(player)
		Notify.player(player, "Box empty", "Info")
	else
		player:SetAttribute("BoxCount", box.count)
	end
end

-- Takes one item off the shelf. Returns false if it is sold out.
function StockService.take(productId: string): boolean
	local taken = inventory ~= nil and inventory:take(productId)
	if taken then
		publish(productId)
	end
	return taken
end

function StockService.count(productId: string): number
	return if inventory then inventory:count(productId) else 0
end

-- Takes everything off a shelf.
function StockService.empty(productId: string)
	for _ = 1, StockService.count(productId) do
		StockService.take(productId)
	end
end

-- Puts back items from a customer who gave up. Anything that does not fit is lost.
function StockService.putBack(productIds: { string })
	if inventory then
		for _, productId in productIds do
			inventory:add(productId, 1)
			publish(productId)
		end
	end
end

function StockService.display(productId: string): BasePart
	return displays[productId]
end

function StockService.start()
	InteractionService.register("Shelf", { states = SHIFT_ONLY, action = onShelf })
	InteractionService.register("SupplyCrate", { states = SHIFT_ONLY, action = onCrate })

	for _, part in CollectionService:GetTagged(MapTags.Shelf) do
		local product = Products.ByDisplay[part:GetAttribute("DisplayId")]
		assert(product, `{part:GetFullName()} has no product for its DisplayId`)
		displays[product.Id] = part
		part:SetAttribute("ProductId", product.Id)
		InteractionService.attach(part, { Kind = "Shelf", ActionText = "Restock", HoldSeconds = 0.6 })
		publish(product.Id)
	end
	for _, product in Products.List do
		assert(displays[product.Id], `No shelf in the map has DisplayId {product.DisplayId} ({product.Name})`)
	end
	for _, part in CollectionService:GetTagged(MapTags.SupplyCrate) do
		InteractionService.attach(part, {
			Kind = "SupplyCrate",
			ActionText = "Take a box",
			ObjectText = "Supplies",
			HoldSeconds = 0.4,
		})
	end

	ShiftService.onShift(function(cleanup)
		local ids = {}
		for id in displays do
			table.insert(ids, id)
		end
		inventory = Inventory.new(ids, StationConfig.ShelfCapacity, StationConfig.ShelfStartStock)
		for id in displays do
			publish(id)
		end
		cleanup:add(function()
			for player in table.clone(boxes) do
				dropBox(player)
			end
			inventory = nil
			for id in displays do
				publish(id)
			end
		end)
	end)
end

return StockService
