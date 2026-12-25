--[[
	Bodies that walk by themselves. Customers and regulars are people from CastManifest (see Residents/Cast), on their own
	legs; clients hang the detailed body on them. Anybody else, such as the Attendant, is a standard R15 character in plain
	colours: a template made at startup, then cloned.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Archetypes = require(ReplicatedStorage.Shared.Config.Customers)
local ResidentConfig = require(ReplicatedStorage.Shared.Config.ResidentConfig)
local RuntimeTags = require(ReplicatedStorage.Shared.Config.RuntimeTags)
local Cast = require(script.Parent.Parent.Residents.Cast)

-- Used only if the rig comes without its own Animate script.
local FALLBACK_ANIMATIONS = {
	walk = "rbxassetid://507777826",
	idle = "rbxassetid://507766388",
}
local SHOE = Color3.fromRGB(44, 40, 38)
local RETRY_SECONDS = 3

local Rig = {}

local templates: { [string]: Model } = {}
local looks: { [string]: any } = {}
local lastPerson = ""

local function build(look): Model
	local description = Instance.new("HumanoidDescription")
	description.HeightScale = look.Height
	description.WidthScale = look.Width
	description.DepthScale = look.Width
	description.BodyTypeScale = look.Build or 0 -- from a block (0) to the proportions of a person (1)
	return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
end

-- Moves the rig's own walk and idle animations somewhere easy to find, and removes its scripts.
local function tidy(model: Model)
	local animate = model:FindFirstChild("Animate")
	for name, fallback in FALLBACK_ANIMATIONS do
		local folder = animate and animate:FindFirstChild(name)
		local original = folder and folder:FindFirstChildOfClass("Animation")
		local animation = Instance.new("Animation")
		animation.Name = name
		animation.AnimationId = if original then original.AnimationId else fallback
		animation.Parent = model
	end
	if animate then
		animate:Destroy()
	end
	-- BodyColors would repaint the parts we colour ourselves.
	local bodyColors = model:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors:Destroy()
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
end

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

-- Starts making a template in the background.
function Rig.prepare(name: string, look: any)
	looks[name] = look
	task.spawn(function()
		while not templates[name] do
			local ok, result = pcall(build, look)
			if ok then
				tidy(result)
				templates[name] = result
			else
				warn(`[Rig] Could not build the {name} body, retrying: {result}`)
				task.wait(RETRY_SECONDS)
			end
		end
	end)
end

function Rig.isReady(name: string): boolean
	local archetype = Archetypes[name]
	return templates[name] ~= nil or archetype ~= nil and (archetype.IsRegular or archetype.People) ~= nil
end

local function onOwnLegs(who: string, paint: any): Model
	local model = Cast.build(who, paint, CFrame.identity)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.EvaluateStateMachine = true
	local root = model.PrimaryPart :: BasePart
	root.Anchored = false
	root.CanCollide = true
	root.Massless = false -- the one part that physics moves
	tidy(model)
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
		local look = looks[name]
		model = templates[name]:Clone()
		Rig.paint(model, pick(look.Skin), pick(look.Shirt), look.Pants)
	end
	model.Name = "Customer"
	model:SetAttribute("Style", name)
	return model
end

return Rig
