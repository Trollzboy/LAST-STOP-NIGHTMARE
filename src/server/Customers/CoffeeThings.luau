--[[
	A cup of coffee and a slice of pie, as real parts: on a tray, on the counter, or in a guest's hand. Each is made of
	an unseen block, whose middle is where it is held, with its pieces welded to it. The cup is the mug of
	LastStopStory.fbx where that has been imported.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)

local CHINA = Color3.fromRGB(214, 206, 186)
local COFFEE = Color3.fromRGB(38, 24, 16)
local CRUST = Color3.fromRGB(176, 122, 66)
local FILLING = Color3.fromRGB(116, 44, 34)
local TRAY = Color3.fromRGB(74, 70, 66)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X

local CoffeeThings = {}

CoffeeThings.Heights = table.freeze({ Cup = 0.48, Pie = 0.3 })
-- On a tray, from its middle.
CoffeeThings.OnTray =
	table.freeze({ Cup = CFrame.new(-0.42, 0.28, -0.08), Pie = CFrame.new(0.42, 0.19, -0.05) })

local function shape(class: string, size: Vector3, color: Color3): BasePart
	local part = Instance.new(class) :: BasePart
	part.Size, part.Color = size, color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Massless = true
	return part
end

local function base(name: string, size: Vector3): BasePart
	local part = shape("Part", size, CHINA)
	part.Name = name
	part.Transparency = 1
	return part
end

local function join(to: BasePart, part: BasePart, at: CFrame, name: string)
	part.Name = name
	local weld = Instance.new("Weld")
	weld.C0 = at
	weld.Part0, weld.Part1 = to, part
	weld.Parent = part
	part.Parent = to
end

local function round(width: number, height: number, color: Color3): BasePart
	local part = shape("Part", Vector3.new(height, width, width), color) :: Part
	part.Shape = Enum.PartType.Cylinder
	return part
end

local MAKERS = {
	Cup = function(): BasePart
		local cup = base("Cup", Vector3.new(0.4, 0.48, 0.4))
		cup:SetAttribute("Prop", "Mug")
		cup:SetAttribute("PropShadow", false)
		join(cup, round(0.42, 0.46, CHINA), UPRIGHT, "Wall")
		join(cup, round(0.34, 0.02, COFFEE), CFrame.new(0, 0.225, 0) * UPRIGHT, "Coffee")
		for _, part in cup:GetChildren() do
			part:SetAttribute("CoveredBy", "Mug")
			CollectionService:AddTag(part, MapTags.PropCover)
		end
		CollectionService:AddTag(cup, MapTags.Prop)
		return cup
	end,
	Pie = function(): BasePart
		local plate = base("Pie", Vector3.new(0.72, 0.3, 0.72))
		join(plate, round(0.72, 0.05, CHINA), CFrame.new(0, -0.125, 0) * UPRIGHT, "Plate")
		-- A wedge on its side is a slice from above: its point to the guest, its crust to the back.
		local lying = CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(0, 0, math.pi / 2)
		join(
			plate,
			shape("WedgePart", Vector3.new(0.17, 0.4, 0.4), FILLING),
			CFrame.new(0, -0.02, 0) * lying,
			"Slice"
		)
		join(
			plate,
			shape("WedgePart", Vector3.new(0.04, 0.42, 0.42), CRUST),
			CFrame.new(0, 0.08, 0) * lying,
			"Top"
		)
		return plate
	end,
}

-- "Cup" or "Pie". Its middle is its CFrame.
function CoffeeThings.make(name: string): BasePart
	return MAKERS[name]()
end

-- Only the plate is left.
function CoffeeThings.eat(pie: BasePart)
	for _, name in { "Slice", "Top" } do
		local part = pie:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
end

-- An empty tray.
function CoffeeThings.tray(): BasePart
	local part = shape("Part", Vector3.new(1.8, 0.08, 1.15), TRAY)
	part.Name = "CoffeeTray"
	part.Material = Enum.Material.Metal
	return part
end

-- Puts a thing on another part, or in a hand, where it stays.
function CoffeeThings.fix(to: BasePart, thing: BasePart, at: CFrame)
	thing.Anchored = false
	local old = thing:FindFirstChild("Hold")
	if old then
		old:Destroy()
	end
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.C0 = at
	weld.Part0, weld.Part1 = to, thing
	weld.Parent = thing -- which also brings it there
	thing.Parent = to
end

-- Puts it down somewhere in the world. `at` is where its bottom is.
function CoffeeThings.place(thing: BasePart, name: string, at: CFrame, parent: Instance)
	thing.Anchored = true
	thing.CFrame = at * CFrame.new(0, CoffeeThings.Heights[name] / 2, 0)
	thing.Parent = parent
end

return CoffeeThings
