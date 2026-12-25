--[[
	Builds customer bodies: standard R15 characters in plain colours.
	One template per archetype is made at startup, then cloned. The regulars have bodies of their own (Cast).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Archetypes = require(ReplicatedStorage.Shared.Config.Customers)
local ResidentConfig = require(ReplicatedStorage.Shared.Config.ResidentConfig)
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

function Rig.start()
	for name, archetype in Archetypes do
		if archetype.Look then
			Rig.prepare(name, archetype.Look)
		end
	end
end

function Rig.isReady(name: string): boolean
	return templates[name] ~= nil or Archetypes[name].IsRegular == true
end

-- One of the regulars, on their own legs.
local function regular(name: string): Model
	local model = Cast.build(name, ResidentConfig.People[name].Paint, CFrame.identity)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.EvaluateStateMachine = true
	local root = model.PrimaryPart :: BasePart
	root.Anchored = false
	root.CanCollide = true
	root.Massless = false -- the one part that physics moves
	tidy(model)
	return model
end

function Rig.create(name: string): Model
	local isRegular = Archetypes[name] and Archetypes[name].IsRegular
	local model = if isRegular then regular(name) else templates[name]:Clone()
	model.Name = "Customer"
	model:SetAttribute("Style", name)
	if not isRegular then
		local look = looks[name]
		Rig.paint(model, pick(look.Skin), pick(look.Shirt), look.Pants)
	end
	return model
end

return Rig
