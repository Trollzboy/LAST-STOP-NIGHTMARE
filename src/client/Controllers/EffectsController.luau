--[[
	Mist, dust, moths, beams of light in the fog, exhaust and smoke. EffectConfig has the numbers.
	All of it is only on this player's screen, and never the only sign of anything.
]]
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Keyframes = require(Shared.Logic.Keyframes)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Settings = require(script.Parent.Parent.Settings)
local Weather = require(script.Parent.Parent.Weather)

local FULL = 1 -- the first choice of Effects in SettingConfig
local UPDATE_SECONDS = 0.5
local ENGINE_RUNS_ON = 1 -- seconds after the car has stopped
local BANK_LIES = 0.7 -- studs above the bottom of its box

local EffectsController = {}

-- Everything that moves by itself, with what decides whether it runs.
type Running = { emitter: ParticleEmitter, rate: number, isWanted: () -> boolean, share: (() -> number)? }
local running: { [ParticleEmitter]: Running } = {}
local drifting: { [ParticleEmitter]: Vector3 } = {} -- which way the wind pushes them

-- Whether things in the air may move at all on this screen.
function EffectsController.isMoving(): boolean
	return Settings.get("Effects") == FULL and not GuiService.ReducedMotionEnabled
end

local function phoneShare(): number
	local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return if isPhone then EffectConfig.PhoneShare else 1
end

local function refresh(entry: Running)
	local rate = entry.rate * phoneShare() * (if entry.share then entry.share() else 1)
	if entry.emitter.Rate ~= rate then
		entry.emitter.Rate = rate
	end
	local isOn = EffectsController.isMoving() and entry.isWanted()
	if entry.emitter.Enabled ~= isOn then
		entry.emitter.Enabled = isOn
	end
end

local function emit(
	kind: string,
	parent: Instance,
	isWanted: () -> boolean,
	share: (() -> number)?
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = kind
	emitter.Enabled = false
	for property, value in EffectConfig.Emitters[kind] do
		(emitter :: any)[property] = value
	end
	local entry = { emitter = emitter, rate = emitter.Rate, isWanted = isWanted, share = share }
	running[emitter] = entry
	refresh(entry)
	emitter.Parent = parent
	emitter.Destroying:Connect(function()
		running[emitter], drifting[emitter] = nil, nil
	end)
	return emitter
end

local function isNear(part: BasePart): boolean
	local camera = workspace.CurrentCamera
	local at = part.CFrame:PointToObjectSpace(camera.CFrame.Position)
	local half = part.Size / 2
	return Vector3.new(
		math.max(math.abs(at.X) - half.X, 0),
		math.max(math.abs(at.Y) - half.Y, 0),
		math.max(math.abs(at.Z) - half.Z, 0)
	).Magnitude < EffectConfig.Near
end

local function mistShare(): number
	local from, to, alpha = Keyframes.at(EffectConfig.MistByHour, ShiftClock.hour() or 0)
	local weather = Weather.now()
	local fog = EffectConfig.MistInClear + (EffectConfig.MistInFog - EffectConfig.MistInClear) * weather.Fog
	local rain = 1 - (1 - EffectConfig.MistInRain) * weather.Rain
	return (from.Share + (to.Share - from.Share) * alpha) * fog * rain
end

-- The wind pushes fog along the longer side of its box, so that it never drifts through a wall.
local function drift(emitter: ParticleEmitter, zone: BasePart)
	local along = if zone.Size.X > zone.Size.Z then zone.CFrame.RightVector else zone.CFrame.LookVector
	local toward = WeatherConfig.Wind.Toward
	drifting[emitter] = if along:Dot(toward) < 0 then -along else along
end

local function blow()
	local push = Weather.gust() * WeatherConfig.Wind.Mist
	for emitter, along in drifting do
		emitter.Acceleration = along * push
	end
end

local function shine(spec, parent: BasePart, from: Vector3, to: Vector3, widths: { number }, color: Color3)
	local ends = {}
	for i, position in { from, to } do
		ends[i] = Instance.new("Attachment")
		ends[i].Name = `Beam{i}`
		ends[i].Position = position
		ends[i].Parent = parent
	end
	local beam = Instance.new("Beam")
	beam.Name = "Glow"
	beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = widths[1], widths[2]
	beam.Texture = spec.Texture
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, spec.Transparency[1]),
		NumberSequenceKeypoint.new(0.5, spec.Transparency[2]),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = parent
end

local function addAir(zone: BasePart)
	local kind = zone:GetAttribute("Effect")
	if not EffectConfig.Emitters[kind] or zone:FindFirstChild(kind) then
		return
	end
	local function isWanted(): boolean
		return isNear(zone)
	end
	if kind ~= "Mist" then
		emit(kind, zone, isWanted)
		return
	end
	drift(emit("Mist", zone, isWanted, mistShare), zone)
	local floor = Instance.new("Part")
	floor.Name = "BankFloor"
	floor.Anchored = true
	floor.CanCollide, floor.CanQuery, floor.CanTouch = false, false, false
	floor.CastShadow = false
	floor.Transparency = 1
	floor.Size = Vector3.new(zone.Size.X, 0.1, zone.Size.Z)
	floor.CFrame = zone.CFrame * CFrame.new(0, BANK_LIES - zone.Size.Y / 2, 0)
	floor.Parent = zone
	drift(emit("Bank", floor, isWanted, mistShare), zone)
end

-- The part's own size is the lamp's, so everything hangs under its middle.
local function addLamp(lamp: BasePart)
	if lamp:FindFirstChild("Glow") then
		return
	end
	local length, width = lamp:GetAttribute("BeamLength") or 12, lamp:GetAttribute("BeamWidth") or 12
	local spec, light = EffectConfig.Beam, lamp:FindFirstChildWhichIsA("Light")
	local color = if light then light.Color else lamp.Color -- the part itself goes grey in a blackout
	shine(spec, lamp, Vector3.zero, Vector3.new(0, -length, 0), { spec.TopWidth, width }, color)
	if lamp:GetAttribute("Moths") then
		local mount = Instance.new("Attachment")
		mount.Name = "MothMount"
		mount.Position = Vector3.new(0, -1, 0)
		mount.Parent = lamp
		emit("Moths", mount, function()
			return light ~= nil and light.Enabled and isNear(lamp)
		end, function()
			return 1 - Weather.now().Rain -- they do not fly in the rain
		end)
	end
end

local function addCar(car: Model)
	local chassis = car:WaitForChild("Chassis", 10)
	if not chassis or chassis:FindFirstChild("Exhaust", true) then
		return
	end
	local spec, isLit = EffectConfig.Headlight, false
	for _, lamp in car:GetChildren() do
		if lamp.Name == "Headlight" and lamp:FindFirstChildOfClass("SpotLight") then
			isLit = true
			shine(spec, lamp, Vector3.zero, Vector3.new(0, -spec.Drop, -spec.Length), spec.Width, lamp.Color)
		end
	end
	if not isLit then
		return -- the dark car gives nothing away
	end
	local pipe = Instance.new("Attachment")
	pipe.Name = "Pipe"
	pipe.Position = Vector3.new(1.8, -0.9, chassis.Size.Z / 2)
	pipe.Parent = chassis
	emit("Exhaust", pipe, function()
		local startedAt, duration = car:GetAttribute("LegStartedAt"), car:GetAttribute("LegDuration")
		return startedAt ~= nil
			and duration ~= nil
			and workspace:GetServerTimeNow() < startedAt + duration + ENGINE_RUNS_ON
	end)
end

local function addAttendant(model: Model)
	local chest = model:WaitForChild("UpperTorso", 10)
	if chest and not chest:FindFirstChild("Dread") then
		emit("Dread", chest, function()
			return model:FindFirstChild("Eyes") ~= nil -- without them he is only a man going home
		end)
	end
end

local function addGenerator(part: BasePart)
	if not part:FindFirstChild("Smoke") then
		emit("Smoke", part, function()
			return SharedState.get("Power") == false
		end)
	end
end

-- An effect of something that works now and then. It follows the budget and Reduced Motion like all others.
-- Call refresh as soon as the answer of `isWanted` changes; otherwise it is asked again before long.
function EffectsController.add(kind: string, parent: Instance, isWanted: () -> boolean): () -> ()
	local emitter = emit(kind, parent, isWanted)
	return function()
		if running[emitter] then
			refresh(running[emitter])
		end
	end
end

function EffectsController.start()
	for tag, add in
		{
			[MapTags.AirZone] = addAir,
			[MapTags.LampBeam] = addLamp,
			[MapTags.Generator] = addGenerator,
			[RuntimeTags.Vehicle] = addCar,
			[RuntimeTags.Attendant] = addAttendant,
		} :: { [string]: (any) -> () }
	do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		for _, instance in CollectionService:GetTagged(tag) do
			task.spawn(add, instance)
		end
	end
	local function refreshAll()
		for _, entry in running do
			refresh(entry)
		end
	end
	Settings.onChanged(refreshAll)
	SharedState.changed("Power"):Connect(refreshAll)
	task.spawn(function()
		while true do
			task.wait(UPDATE_SECONDS)
			refreshAll()
			blow()
		end
	end)
end

return EffectsController
