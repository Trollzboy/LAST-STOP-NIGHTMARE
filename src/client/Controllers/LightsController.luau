--[[
	The station's lights: which are lit during a blackout, and the faulty ones that dim. Visual only.
	  PowerLight      goes out with the power, along with any sign on the same part
	  EmergencyLight  the opposite
	  FlickerLight    dims now and then
]]
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Flicker = require(Shared.Logic.Flicker)
local Upgrades = require(Shared.Logic.Upgrades)
local SharedState = require(Shared.SharedState)

local UNLIT = Color3.fromRGB(46, 48, 50)
local TAGS = { MapTags.PowerLight, MapTags.EmergencyLight, MapTags.FlickerLight }

local LightsController = {}

type Fixture = { level: number?, color: Color3, brightness: { [Light]: number } }
local fixtures: { [BasePart]: Fixture } = {}

local function apply(part: BasePart, fixture: Fixture, level: number)
	fixture.level = level
	if part.Material == Enum.Material.Neon then
		part.Color = UNLIT:Lerp(fixture.color, math.min(level, 1))
	end
	for _, instance in part:GetDescendants() do
		if instance:IsA("Light") then
			fixture.brightness[instance] = fixture.brightness[instance] or instance.Brightness
			instance.Brightness = fixture.brightness[instance] * level
			instance.Enabled = level > 0
		elseif instance:IsA("SurfaceGui") then
			instance.Enabled = level > 0
		end
	end
end

local emergencyLevel = 1

local function readUpgrades()
	local json = SharedState.get("Upgrades")
	emergencyLevel = Upgrades.value(if json then HttpService:JSONDecode(json) else {}, "Lighting")
end

local function levelOf(part: BasePart, now: number, hasPower: boolean, isSteady: boolean): number
	if part:HasTag(MapTags.EmergencyLight) then
		return if hasPower then 0 else emergencyLevel
	elseif not hasPower and part:HasTag(MapTags.PowerLight) then
		return 0
	elseif not isSteady and part:HasTag(MapTags.FlickerLight) then
		return Flicker.level(part:GetAttribute("FlickerId"), now)
	end
	return 1
end

local function step()
	local now = workspace:GetServerTimeNow()
	local hasPower, isSteady = SharedState.get("Power"), GuiService.ReducedMotionEnabled
	for part, fixture in fixtures do
		local level = levelOf(part, now, hasPower, isSteady)
		if level ~= fixture.level then
			apply(part, fixture, level)
		end
	end
end

function LightsController.start()
	local function add(part: BasePart)
		if fixtures[part] then
			return
		end
		local fixture = { level = 1, color = part.Color, brightness = {} }
		fixtures[part] = fixture
		-- Its light can stream in later.
		part.DescendantAdded:Connect(function()
			fixture.level = nil
		end)
	end
	for _, tag in TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
			fixtures[part] = nil
		end)
		for _, part in CollectionService:GetTagged(tag) do
			add(part)
		end
	end
	SharedState.changed("Upgrades"):Connect(readUpgrades)
	readUpgrades()
	RunService.RenderStepped:Connect(step)
end

return LightsController
