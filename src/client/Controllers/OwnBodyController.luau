--[[
	Lets players see their own body: the arms, the chest and the legs of their real avatar, with its shirt, trousers
	and shoes. Roblox hides all of it in first person. The head, and what is on it, stays hidden, because the eyes
	are inside. So hands always hang on arms, and arms on shoulders, and they are the same ones others see.

	A blocky avatar has arms as thick as its head is wide, and so close to the eyes they would hide what they do.
	Here, and only here, they are drawn slimmer.

	Only for bodies with 15 parts, because only those are moved out of the view (Motion/Body). For any other, nothing
	is shown, which is what Roblox does by itself.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MapTags = require(game:GetService("ReplicatedStorage").Shared.Config.MapTags)
local Props = require(script.Parent.Parent.Props)
local OwnView = require(script.Parent.Parent.OwnView)
local MotionController = require(script.Parent.MotionController)
local ViewPoint = require(script.Parent.ViewPoint)

local AFTER = Enum.RenderPriority.Camera.Value + 3 -- after Roblox has hidden them
local LOOK_AGAIN = 2 -- seconds
local LIMBS = {}
for _, side in { "Left", "Right" } do
	for _, name in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		LIMBS[side .. name] = true
	end
end
LIMBS.UpperTorso, LIMBS.LowerTorso = true, true
-- Clothes that lie on those parts. Bags, wings, hair and hats would hang in front of the eyes.
local CLOTHES = {
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.LeftShoe] = true,
	[Enum.AccessoryType.RightShoe] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}

local BOX = "StockBox"
local UNIFORM = "Uniform" -- see UniformController
local CARRIED = { [BOX] = true, CoffeeTray = true, LinenPile = true, RoomKey = true, CarPart = true }
local MOST_THICK = { UpperArm = 0.76, LowerArm = 0.6, Hand = 0.58 } -- studs

local OwnBodyController = {}

local items: { [any]: number } = {} -- what the player's own body is made of, and how see-through each is to them
local listedFor: Model?, lookAt = nil, 0

-- 0 for what is seen in first person, 1 for the rest.
local function hiding(item: Instance, character: Model): number
	local part = if item:IsA("Decal") then item.Parent :: Instance else item
	if part.Name == BOX then
		return if Props.has(BOX) then 1 else 0 -- the prop is drawn in its place
	end
	if part:HasTag(MapTags.PropCover) and Props.has(part:GetAttribute("CoveredBy")) then
		return 1 -- the same, for a cup
	end
	local holder: Instance? = part
	while holder and holder ~= character do
		if CARRIED[holder.Name] or holder.Name == UNIFORM then
			return 0
		elseif holder:IsA("Accessory") then
			return if CLOTHES[holder.AccessoryType] then 0 else 1
		end
		holder = holder.Parent
	end
	return if LIMBS[part.Name] then 0 else 1
end

local function slim(part: BasePart)
	local most = MOST_THICK[part.Name:gsub("^Left", ""):gsub("^Right", "")]
	local size = part.Size
	if most and (size.X > most or size.Z > most) then
		part.Size = Vector3.new(math.min(size.X, most), size.Y, math.min(size.Z, most))
	end
end

local function list(character: Model)
	table.clear(items)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			items[item] = hiding(item, character)
			if item:IsA("BasePart") and items[item] == 0 then
				slim(item)
			end
		end
	end
end

local function step()
	local player = Players.LocalPlayer
	local character = player.Character
	if not character then
		return
	end
	if character ~= listedFor then
		character.DescendantAdded:Connect(function()
			lookAt = 0 -- clothes arrive late, and boxes come and go
		end)
	end
	if character ~= listedFor or os.clock() > lookAt then
		listedFor, lookAt = character, os.clock() + LOOK_AGAIN
		list(character)
	end
	-- From outside, on a security camera, they are whole.
	local isOutside = ViewPoint.isElsewhere()
	local _, persons = MotionController.movers()
	local person = persons[player]
	local isPosed = person ~= nil and person.body ~= nil
	for item, own in items do
		local wanted = if isOutside then 0 elseif isPosed then own else 1
		if item.Name == BOX and Props.has(BOX) or item.Name == "LeftHand" and OwnView.hasFist then
			wanted = 1
		end
		if item.LocalTransparencyModifier ~= wanted then
			item.LocalTransparencyModifier = wanted
		end
	end
end

function OwnBodyController.start()
	RunService:BindToRenderStep("OwnBody", AFTER, step)
end

return OwnBodyController
