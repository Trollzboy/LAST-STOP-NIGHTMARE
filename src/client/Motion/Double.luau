--[[
	A copy of a body that is in the world, only on this device and out of the game: it carries no tags but those for
	what it wears, makes no sound and touches nothing. It is dressed and moved by the same code as the real one.
	It does one thing, a pose of MotionConfig, and looks at one place.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local Walker = require(script.Parent.Walker)

local NOT_COPIED = { "Outfit" } -- what Wardrobe puts on. The copy is dressed again
local LEFT_OUT =
	{ "Sound", "Light", "ParticleEmitter", "LayerCollector", "ProximityPrompt", "LuaSourceContainer" }
local KEPT = { Style = true, Person = true, VisitId = true }

local MOST_TIPPED = math.rad(70)

local Double = {}
Double.__index = Double

local function clean(model: Model)
	for _, name in NOT_COPIED do
		local item = model:FindFirstChild(name)
		if item then
			item:Destroy()
		end
	end
	for name in model:GetAttributes() do
		if not KEPT[name] then
			model:SetAttribute(name, nil)
		end
	end
	for _, tag in model:GetTags() do
		model:RemoveTag(tag)
	end
	for _, item in model:GetDescendants() do
		for _, class in LEFT_OUT do
			if item:IsA(class) then
				item:Destroy()
				break
			end
		end
		if item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			for _, tag in item:GetTags() do
				if tag ~= MapTags.Prop then
					item:RemoveTag(tag)
				end
			end
		end
	end
end

-- Returns nil if it is not a body that can be moved.
function Double.new(original: Model, parent: Instance): any
	local model = original:Clone()
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or not model:FindFirstChild("Head") then
		return nil
	end
	clean(model)
	humanoid.EvaluateStateMachine = false
	root.Anchored = true
	model.Name = "Double"
	model.Parent = parent
	return setmetatable({
		model = model,
		root = root,
		head = model:FindFirstChild("Head") :: BasePart,
		_walker = Walker.new(model),
	}, Double)
end

-- It does this from now on, and looks at `at`.
function Double:act(pose: string, at: Vector3)
	self.model:SetAttribute("Doing", pose)
	self.model:SetAttribute("DoingAt", at)
end

--[[
	Puts it where its head is at `place`, wherever the pose has the head. The whole body is tipped until the head looks
	where `place` does: some of them go bent, and would show the top of their heads.
]]
function Double:putHead(place: CFrame)
	local head = self.root.CFrame:ToObjectSpace(self.head.CFrame)
	local look = head.LookVector
	local tip = math.clamp(math.asin(math.clamp(look.Y, -1, 1)), -MOST_TIPPED, MOST_TIPPED)
	self.root.CFrame = place * CFrame.Angles(-tip, 0, 0) * CFrame.new(-head.Position)
end

-- In PreSimulation, as every body.
function Double:update(dt: number)
	self._walker:update(dt, 1)
end

function Double:destroy()
	self._walker:destroy()
	self.model:Destroy()
end

return Double
