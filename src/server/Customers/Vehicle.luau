--[[
	Simple block cars. The server decides when a car sets off and when it has arrived; clients draw
	the movement in between (see VehicleController). The car is solid only while parked.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local VehicleLanes = require(Shared.VehicleLanes)

local AVERAGE_SPEED = 42 -- studs per second
local START_SECONDS = 1.1
local BEAM, WEAK_LIGHT = 4, 0.3
local LEANING = CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(-1.6), 0, math.rad(2.6)) -- to the front left
local PAINT = {
	Color3.fromRGB(120, 44, 40),
	Color3.fromRGB(52, 70, 96),
	Color3.fromRGB(148, 146, 136),
	Color3.fromRGB(62, 78, 62),
	Color3.fromRGB(40, 40, 46),
}
local PAINT_SHINE = 0.12
local GLASS = Color3.fromRGB(40, 48, 54)
local TYRE = Color3.fromRGB(26, 26, 28)
local HEADLIGHT = Color3.fromRGB(255, 244, 214)
local TAILLIGHT = Color3.fromRGB(170, 30, 26)
local DARK_PAINT = Color3.fromRGB(14, 14, 16)
local DARK_LAMP = Color3.fromRGB(34, 34, 36)

local Vehicle = {}
Vehicle.__index = Vehicle

local function part(model: Model, name: string, size: Vector3, offset: Vector3, color: Color3, material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = CFrame.new(offset)
	p.Color = color
	p.Material = material
	p.Parent = model
	return p
end

-- Forward is -Z. The chassis centre sits 1.5 studs above the road, like the lane markers.
local function build(isDark: boolean): Model
	local paint = if isDark then DARK_PAINT else PAINT[math.random(#PAINT)]
	local lampMaterial = if isDark then Enum.Material.Glass else Enum.Material.Neon
	local pickup = math.random() < 0.4
	local model = Instance.new("Model")
	model.Name = "Vehicle"
	model:SetAttribute("Body", if pickup then "Pickup" else "Saloon") -- which detailed car to draw
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.PrimaryPart =
		part(model, "Chassis", Vector3.new(6, 2, 14), Vector3.zero, paint, Enum.Material.SmoothPlastic)
	model.PrimaryPart.Reflectance = PAINT_SHINE

	local cabinLength = if pickup then 4.6 else 7.4
	local cabinZ = if pickup then -1 else 0.8
	part(
		model,
		"Windows",
		Vector3.new(5.2, 1.7, cabinLength),
		Vector3.new(0, 1.85, cabinZ),
		GLASS,
		Enum.Material.Glass
	)
	local roof = part(
		model,
		"Roof",
		Vector3.new(5.3, 0.3, cabinLength - 0.6),
		Vector3.new(0, 2.8, cabinZ),
		paint,
		Enum.Material.SmoothPlastic
	)
	roof.Reflectance = PAINT_SHINE
	for _, x in { -2.8, 2.8 } do
		for _, z in { -4.4, 4.4 } do
			local wheel = part(
				model,
				"Wheel",
				Vector3.new(0.9, 2.2, 2.2),
				Vector3.new(x, -0.4, z),
				TYRE,
				Enum.Material.Rubber
			)
			wheel.Shape = Enum.PartType.Cylinder
		end
		part(
			model,
			"Taillight",
			Vector3.new(0.9, 0.5, 0.2),
			Vector3.new(x * 0.75, 0.3, 7),
			if isDark then DARK_LAMP else TAILLIGHT,
			lampMaterial
		)
		local lamp = part(
			model,
			"Headlight",
			Vector3.new(0.9, 0.6, 0.2),
			Vector3.new(x * 0.75, 0.1, -7),
			if isDark then DARK_LAMP else HEADLIGHT,
			lampMaterial
		)
		if isDark then
			continue
		end
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Angle = 70
		beam.Range = 60
		beam.Brightness = BEAM
		beam.Shadows = false
		beam.Color = HEADLIGHT
		beam.Parent = lamp
	end
	return model
end

local function pivotAt(path, distance: number): CFrame
	local position, forward = path:at(distance)
	return CFrame.lookAt(position, position + forward)
end

-- Appears at the start of the lane for a pump. A dark car has its lights off.
function Vehicle.new(lane: number, isDark: boolean?)
	local self = setmetatable({ model = build(isDark == true), _lane = lane }, Vehicle)
	self.model:SetAttribute("Lane", lane)
	self.model:SetAttribute("BubblePart", "Roof")
	self.model:PivotTo(pivotAt(VehicleLanes.get(lane).Arriving, 0))
	CollectionService:AddTag(self.model, RuntimeTags.Vehicle)
	CollectionService:AddTag(self.model, RuntimeTags.Customer)
	self.model.Parent = workspace
	return self
end

function Vehicle:_setSolid(solid: boolean)
	for _, name in { "Chassis", "Windows" } do
		self.model:FindFirstChild(name).CanCollide = solid
	end
end

--[[
	Something is wrong with it, a name in RepairConfig.Faults: before it drives. Its lights grow weak without a battery,
	but they stay on: only what must not be served drives in the dark. Smoke is drawn by clients, see RepairController.
]]
function Vehicle:breakDown(fault: string)
	self._fault = fault
	self.model:SetAttribute("Fault", fault)
	self:_dim(if fault == "Battery" then WEAK_LIGHT else 1)
end

-- As good as new.
function Vehicle:repair()
	self._fault = nil
	self.model:SetAttribute("Fault", nil)
	self:_dim(1)
	self.model:PivotTo(self:_parked())
end

function Vehicle:_dim(share: number)
	for _, lamp in self.model:GetChildren() do
		local beam = lamp.Name == "Headlight" and lamp:FindFirstChildOfClass("SpotLight")
		if beam then
			beam.Brightness = BEAM * share
		end
	end
end

-- Where it stands at the pump. On a flat tire it leans over it.
function Vehicle:_parked(): CFrame
	local path = VehicleLanes.get(self._lane).Arriving
	return pivotAt(path, path.length) * (if self._fault == "Tyre" then LEANING else CFrame.identity)
end

-- The driver turns the key. Yields until the engine runs.
function Vehicle:startEngine()
	self.model:SetAttribute("IsStarting", true)
	task.wait(START_SECONDS)
end

-- Drives one leg. Yields until the car gets there.
function Vehicle:drive(leg: "Arriving" | "Leaving")
	local path = VehicleLanes.get(self._lane)[leg]
	local duration = path.length / AVERAGE_SPEED
	self:_setSolid(false)
	self.model:SetAttribute("LegStartedAt", workspace:GetServerTimeNow())
	self.model:SetAttribute("LegDuration", duration)
	self.model:SetAttribute("Leg", leg)
	task.wait(duration)
	self.model:PivotTo(if leg == "Arriving" then self:_parked() else pivotAt(path, path.length))
	if leg == "Arriving" then
		self:_setSolid(true)
	end
end

return Vehicle
