--[[
	What a customer has picked, drawn in their arm or on the counter. Attributes of the body, from the server:
	  Goods     ids from Products with commas between them, or nil
	  GoodsAt   where on the counter they lie, or nil while they are in the customer's arm
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Products = require(Shared.Config.Products)

local PUT_SECONDS = 0.35 -- until the hand reaches the counter
local ON_COUNTER = 0.72 -- studs from one to the next
-- Where the bottom of each is in the arm, from the middle of the chest, in chest sizes.
local IN_ARM = {
	Vector3.new(-0.3, -0.42, -0.72),
	Vector3.new(0.0, -0.44, -0.76),
	Vector3.new(-0.46, -0.4, -0.66),
	Vector3.new(-0.14, -0.38, -1.02),
}

local Goods = {}
Goods.__index = Goods

function Goods.new(model: Model): any
	local self = setmetatable({
		model = model,
		_items = {} :: { BasePart },
		_connections = {} :: { RBXScriptConnection },
		_serial = 0,
	}, Goods)
	for _, attribute in { "Goods", "GoodsAt" } do
		table.insert(
			self._connections,
			model:GetAttributeChangedSignal(attribute):Connect(function()
				self:_changed()
			end)
		)
	end
	self:_changed()
	return self
end

function Goods:isInHand(): boolean
	return self.model:GetAttribute("Goods") ~= nil and self.model:GetAttribute("GoodsAt") == nil
end

function Goods:_clear()
	for _, item in self._items do
		item:Destroy()
	end
	table.clear(self._items)
end

function Goods:_changed()
	self._serial += 1
	local serial = self._serial
	if self.model:GetAttribute("GoodsAt") then
		task.delay(PUT_SECONDS, function()
			if self._serial == serial then
				self:_draw()
			end
		end)
	else
		self:_draw()
	end
end

local function piece(size: Vector3, isRound: boolean?, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "Goods"
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Massless = true
	if isRound then
		part.Shape = Enum.PartType.Cylinder -- lies along X
		part.Size = Vector3.new(size.Y, size.X, size.Z)
	else
		part.Size = size
	end
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

-- Returns the pieces of one product and where each goes, from the middle of its bottom.
local function create(id: string): { { part: BasePart, at: CFrame } }
	local look = GoodsConfig[id]
	local size = look.Size
	local turn = if look.IsRound then UPRIGHT else CFrame.identity
	local pieces = {
		{
			part = piece(size, look.IsRound, Products.ById[id].Color),
			at = CFrame.new(0, size.Y / 2, 0) * turn,
		},
	}
	local top = look.Top
	if top then
		local topSize = Vector3.new(size.X * top[2], top[1], size.Z * top[2])
		pieces[2] = {
			part = piece(topSize, look.IsRound, top[3]),
			at = CFrame.new(0, size.Y + top[1] / 2 - 0.01, 0) * turn,
		}
	end
	return pieces
end

function Goods:_draw()
	self:_clear()
	local list = self.model:GetAttribute("Goods")
	local chest = self.model:FindFirstChild("UpperTorso") :: BasePart?
	if not list or not chest then
		return
	end
	local ids = string.split(list, ",")
	local place = self.model:GetAttribute("GoodsAt")
	for i, id in ids do
		if not Products.ById[id] or (not place and i > #IN_ARM) then
			continue
		end
		for _, each in create(id) do
			local part = each.part
			if place then
				local row = (i - (#ids + 1) / 2) * ON_COUNTER
				part.Anchored = true
				part.CFrame = CFrame.new(place + chest.CFrame.RightVector * row) * each.at
			else
				local weld = Instance.new("Weld")
				weld.C0 = CFrame.new(IN_ARM[i] * chest.Size)
					* CFrame.Angles(0.12, 0.3 * (i % 2 * 2 - 1), 0)
					* each.at
				weld.Part0 = chest
				weld.Part1 = part
				weld.Parent = part
			end
			part.Parent = self.model
			table.insert(self._items, part)
		end
	end
end

function Goods:destroy()
	self._serial += 1
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self:_clear()
end

return Goods
