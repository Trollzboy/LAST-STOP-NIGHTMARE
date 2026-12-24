-- Dims the faulty lights: parts tagged "FlickerLight" that hold a Light. Visual only.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Flicker = require(Shared.Logic.Flicker)

local UNLIT = Color3.fromRGB(46, 48, 50)

local FlickerController = {}

type Fixture = { level: number, color: Color3, light: Light?, brightness: number }
local fixtures: { [BasePart]: Fixture } = {}

local function apply(part: BasePart, fixture: Fixture, level: number)
	if not fixture.light then
		-- The light can stream in after the part it belongs to.
		for _, child in part:GetChildren() do
			if child:IsA("Light") then
				fixture.light, fixture.brightness = child, child.Brightness
			end
		end
	end
	fixture.level = level
	part.Color = UNLIT:Lerp(fixture.color, level)
	if fixture.light then
		fixture.light.Brightness = fixture.brightness * level
	end
end

local function step()
	local now = workspace:GetServerTimeNow()
	local isSteady = GuiService.ReducedMotionEnabled
	for part, fixture in fixtures do
		local level = if isSteady then 1 else Flicker.level(part:GetAttribute("FlickerId"), now)
		if level ~= fixture.level then
			apply(part, fixture, level)
		end
	end
end

function FlickerController.start()
	local function add(part: BasePart)
		fixtures[part] = { level = 1, color = part.Color, light = nil, brightness = 0 }
	end
	CollectionService:GetInstanceAddedSignal(MapTags.FlickerLight):Connect(add)
	CollectionService:GetInstanceRemovedSignal(MapTags.FlickerLight):Connect(function(part)
		fixtures[part] = nil
	end)
	for _, part in CollectionService:GetTagged(MapTags.FlickerLight) do
		add(part)
	end
	RunService.RenderStepped:Connect(step)
end

return FlickerController
