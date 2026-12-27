--[[
	Bodies for customers, regulars and the Attendant. All are people from CastManifest (see Residents/Cast), on their own
	legs; clients hang the detailed body on them. Nobody is a Roblox avatar.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Archetypes = require(ReplicatedStorage.Shared.Config.Customers)
local ResidentConfig = require(ReplicatedStorage.Shared.Config.ResidentConfig)
local RuntimeTags = require(ReplicatedStorage.Shared.Config.RuntimeTags)
local Cast = require(script.Parent.Parent.Residents.Cast)

-- Roblox's own, for devices on which a body is too far away to be moved by client/Motion.
local ANIMATIONS = {
	walk = "rbxassetid://507777826",
	idle = "rbxassetid://507766388",
}
local SHOE = Color3.fromRGB(44, 40, 38)
-- How he looks until his detailed body has been imported: nearly black, in the old uniform of the station.
local ATTENDANT = {
	Skin = Color3.fromRGB(16, 16, 18),
	Shirt = Color3.fromRGB(92, 30, 26),
	Pants = Color3.fromRGB(26, 26, 30),
}

local Rig = {}

local lastPerson = ""

function Rig.paint(model: Model, skin: Color3, shirt: Color3, pants: Color3)
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local name = part.Name
		if name:find("Foot") then
			part.Color = SHOE
		elseif name:find("Leg") or name == "LowerTorso" then
			part.Color = pants
		elseif name == "UpperTorso" or name:find("UpperArm") then
			part.Color = shirt
		else
			part.Color = skin
		end
	end
end

local function pick<T>(list: { T }): T
	return list[math.random(#list)]
end

-- Whether there is a body for this kind of customer. Drivers and guests in cars have none.
function Rig.isReady(name: string): boolean
	local archetype = Archetypes[name]
	return name == "Attendant" or archetype ~= nil and (archetype.IsRegular or archetype.People) ~= nil
end

-- Physics does not move it: see server/Stroll.
local function onOwnLegs(who: string, paint: any): Model
	local model = Cast.build(who, paint, CFrame.identity)
	for name, id in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.Name = name
		animation.AnimationId = id
		animation.Parent = model
	end
	Instance.new("Animator").Parent = model:FindFirstChildOfClass("Humanoid")
	return model
end

-- Somebody who is not here already if possible, and best of all not the last to come either.
local function choosePerson(people: { [string]: any }): string
	local here = {}
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		here[model:GetAttribute("Person") or ""] = true
	end
	local best, choices = -1, {}
	for who in people do
		local score = (if here[who] then 0 else 2) + (if who == lastPerson then 0 else 1)
		if score > best then
			best = score
			table.clear(choices)
		end
		if score == best then
			table.insert(choices, who)
		end
	end
	lastPerson = pick(choices)
	return lastPerson
end

--[[
	Style says how somebody moves, speaks and is dressed without the detailed body. Person says whose body it is, when that
	is somebody else's name.
]]
function Rig.create(name: string): Model
	local archetype = Archetypes[name]
	local model
	if archetype and archetype.IsRegular then
		model = onOwnLegs(name, ResidentConfig.People[name].Paint)
	elseif archetype and archetype.People then
		local who = choosePerson(archetype.People)
		model = onOwnLegs(who, archetype.People[who])
		model:SetAttribute("Person", who)
	else
		assert(name == "Attendant", `Nobody has a body called {name}`)
		model = onOwnLegs(name, ATTENDANT)
	end
	model.Name = "Customer"
	model:SetAttribute("Style", name)
	return model
end

return Rig
