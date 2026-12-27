--[[
	The station's lamps. Visual only: the server only says whether there is power.
	  PowerLight      goes out with the power, along with any sign on the same part
	  EmergencyLight  the opposite
	  FlickerLight    dims now and then
	  (Worn)          an attribute, 0 to 0.3: how much weaker an old tube gets at times
	  LampBeam        has light in the air under it; see EffectsController
	  PlaceShadow     casts shadows only while the camera is in the right place
	The lobby and the station are far apart. The lamps of the one the camera is not in are off, and cost nothing.

	A lamp's level also counts for the beam that hangs on it. Nothing here may flash: read
	Logic/Flicker and Logic/PowerSweep before changing how a level moves.
]]
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local EffectConfig = require(Shared.Config.EffectConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Flicker = require(Shared.Logic.Flicker)
local PowerSweep = require(Shared.Logic.PowerSweep)
local Upgrades = require(Shared.Logic.Upgrades)
local SharedState = require(Shared.SharedState)
local Place = require(script.Parent.Parent.Place)

local UNLIT = Color3.fromRGB(46, 48, 50)
local TAGS = {
	MapTags.PowerLight,
	MapTags.EmergencyLight,
	MapTags.FlickerLight,
	MapTags.LampBeam,
	MapTags.PlaceShadow,
}
local DREAD = EffectConfig.Dread
local METER = CreatureConfig.Kinds.MeterWatcher
local MOST_DIMMED = { Reach = METER.DimsRadius, Lowest = METER.Dims.Lowest, PerSecond = METER.Dims.PerSecond }
local MOST_SHADOWS = 4 -- lamps with shadows at once. They cost the most, above all on phones
local STATION = 150 -- studs from the generator. The lobby is farther, and must not count
local ELSEWHERE = 260 -- studs from the camera. The station is smaller than this, and the lobby is farther away
local TOO_SMALL = 0.01
local SAG_PER_SECOND = 1.2

local LightsController = {}

type Fixture = {
	is: { [string]: boolean }, -- its tags from TAGS
	level: number?, -- as last drawn
	dread: number, -- 1, or less near the Attendant or the Meter-Watcher
	far: number, -- see PowerSweep
	worn: number,
	seed: number,
	sunk: { level: number, goal: number, perSecond: number }?, -- see LightsController.sink
	color: Color3,
	brightness: { [Instance]: number },
}
local fixtures: { [BasePart]: Fixture } = {}

local function apply(part: BasePart, fixture: Fixture, level: number)
	fixture.level = level
	if part.Material == Enum.Material.Neon then
		part.Color = UNLIT:Lerp(fixture.color, math.min(level, 1))
	end
	for _, instance in part:GetDescendants() do
		if instance:IsA("Light") or instance:IsA("Beam") then
			fixture.brightness[instance] = fixture.brightness[instance] or instance.Brightness
			instance.Brightness = fixture.brightness[instance] * level
			instance.Enabled = level > 0
		elseif instance:IsA("SurfaceGui") then
			instance.Enabled = level > 0
		end
	end
end

---------------------------------------------------------------- power

local emergencyLevel = 1
local powerChangedAt = -math.huge
local farthest = 1

local function readUpgrades()
	local json = SharedState.get("Upgrades")
	emergencyLevel = Upgrades.value(if json then HttpService:JSONDecode(json) else {}, "Lighting")
end

-- How far each lamp is from the generator, as a share of the farthest one.
local function measure()
	local generator = CollectionService:GetTagged(MapTags.Generator)[1]
	if not generator then
		return
	end
	farthest = 1
	local distances = {}
	for part, fixture in fixtures do
		if fixture.is[MapTags.PowerLight] then
			distances[part] = (part.Position - generator.Position).Magnitude
			if distances[part] < STATION then
				farthest = math.max(farthest, distances[part])
			end
		end
	end
	for part, distance in distances do
		fixtures[part].far = math.min(1, distance / farthest)
	end
end

---------------------------------------------------------------- the Attendant and the Meter-Watcher

--[[
	The Meter-Watcher takes much more light, and does so for everybody: a lamp that sinks is how players see it
	coming, one room ahead. It is slow enough for Reduced Motion.
]]
local function findMeterWatcher(): Vector3?
	for _, model in CollectionService:GetTagged(RuntimeTags.Creature) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and model:GetAttribute("Style") == "MeterWatcher" then
			return root.Position
		end
	end
	return nil
end

local function findAttendant(): Vector3?
	for _, model in CollectionService:GetTagged(RuntimeTags.Attendant) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and model:GetAttribute("Style") ~= "Freed" then -- then he is only a man going home
			return root.Position
		end
	end
	return nil
end

local function moveDread(part: BasePart, fixture: Fixture, him: Vector3?, how: any, seconds: number)
	local goal = 1
	if him then
		local near = math.clamp(1 - (part.Position - him).Magnitude / how.Reach, 0, 1)
		goal = 1 - (1 - how.Lowest) * math.min(1, near * 2)
	end
	local most = how.PerSecond * seconds
	fixture.dread += math.clamp(goal - fixture.dread, -most, most)
end

---------------------------------------------------------------- every frame

local mains = 1

-- How much power the station gets, from 0.6 to 1. See Flicker.sag.
function LightsController.mains(): number
	return mains
end

local function levelOf(
	part: BasePart,
	fixture: Fixture,
	now: number,
	hasPower: boolean,
	isSteady: boolean
): number
	local since = os.clock() - powerChangedAt
	if fixture.is[MapTags.EmergencyLight] then
		return PowerSweep.emergency(hasPower, since) * emergencyLevel
	end
	local level = fixture.dread * (if fixture.sunk then fixture.sunk.level else 1)
	if fixture.is[MapTags.PowerLight] then
		level *= PowerSweep.lamp(fixture.far, hasPower, since) * mains
	end
	if not isSteady and fixture.is[MapTags.FlickerLight] then
		level *= Flicker.level(part:GetAttribute("FlickerId"), now)
	end
	if not isSteady and fixture.worn > 0 then
		level *= 1 - fixture.worn * Flicker.worn(fixture.seed, now)
	end
	return level
end

local function step(seconds: number)
	local now = workspace:GetServerTimeNow()
	local hasPower, isSteady = SharedState.get("Power"), GuiService.ReducedMotionEnabled
	local it = findMeterWatcher()
	local how = if it then MOST_DIMMED else DREAD
	local him = it or (if isSteady then nil else findAttendant()) -- never both at once
	local canSag = hasPower
		and not isSteady
		and SharedState.get("State") == "Shift"
		and not SharedState.danger()
	local goal = if canSag then Flicker.sag(now) else 1
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position
	mains += math.clamp(goal - mains, -SAG_PER_SECOND * seconds, SAG_PER_SECOND * seconds)
	for part, fixture in fixtures do
		if him or fixture.dread < 1 then
			moveDread(part, fixture, him, how, seconds)
		end
		local sunk = fixture.sunk
		if sunk then
			local most = sunk.perSecond * seconds
			sunk.level += math.clamp(sunk.goal - sunk.level, -most, most)
			if sunk.level == 1 and sunk.goal == 1 then
				fixture.sunk = nil
			end
		end
		local isElsewhere = eye and (part.Position - eye).Magnitude > ELSEWHERE
		local level = if isElsewhere then 0 else levelOf(part, fixture, now, hasPower, isSteady)
		local old = fixture.level
		if not old or math.abs(level - old) > TOO_SMALL or (level ~= old and (level == 0 or level == 1)) then
			apply(part, fixture, level)
		end
	end
end

-- Lets one lamp go out and come back by itself: `level` from 0 to 1 is reached in `seconds`, at least 1.
function LightsController.sink(part: BasePart, level: number, seconds: number)
	local fixture = fixtures[part]
	if fixture then
		local now = if fixture.sunk then fixture.sunk.level else 1
		fixture.sunk = { level = now, goal = level, perSecond = 1 / math.max(seconds, 1) }
	end
end

--[[
	Shadows follow the player: the lamps of the place the camera is in cast them, in the order of the map's
	Shadow<Place> attributes. So every room has real shadows and no light through its walls, for the price of
	a few lamps.
]]
local shadowsAt: string? = nil
local reserved = 0

-- So many of the lamps with shadows make way for other lights with shadows, such as the player's flashlight.
function LightsController.reserve(count: number)
	if count ~= reserved then
		reserved = count
		shadowsAt = nil
	end
end

local function moveShadows()
	local place = Place.main()
	if place == shadowsAt then
		return
	end
	shadowsAt = place
	for part, fixture in fixtures do
		if fixture.is[MapTags.PlaceShadow] then
			local order = part:GetAttribute(`Shadow{place}`)
			local light = part:FindFirstChildOfClass("SpotLight") or part:FindFirstChildOfClass("PointLight")
			if light then
				light.Shadows = order ~= nil and order <= MOST_SHADOWS - reserved
			end
		end
	end
end

function LightsController.start()
	local function add(part: BasePart, tag: string)
		if fixtures[part] then
			fixtures[part].is[tag] = true
			fixtures[part].level = nil
			shadowsAt = nil
			return
		end
		local fixture = {
			is = { [tag] = true },
			level = 1,
			dread = 1,
			far = 0,
			worn = part:GetAttribute("Worn") or 0,
			seed = (part.Position.X * 0.37 + part.Position.Z * 0.59) % 100,
			color = part.Color,
			brightness = {},
		}
		fixtures[part] = fixture
		-- Its light, or something that hangs on it, can come later.
		part.DescendantAdded:Connect(function()
			fixture.level = nil
			shadowsAt = nil
		end)
		shadowsAt = nil
	end
	for _, tag in TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
			add(part, tag)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
			fixtures[part] = nil
		end)
		for _, part in CollectionService:GetTagged(tag) do
			add(part, tag)
		end
	end
	SharedState.changed("Power"):Connect(function()
		measure()
		powerChangedAt = os.clock()
	end)
	SharedState.changed("Upgrades"):Connect(readUpgrades)
	readUpgrades()
	RunService.RenderStepped:Connect(function(seconds: number)
		step(seconds)
		moveShadows()
	end)
end

return LightsController
