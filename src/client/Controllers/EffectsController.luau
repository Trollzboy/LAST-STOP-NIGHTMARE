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
local Settings = require(script.Parent.Parent.Settings)

local FULL = 1 -- the first choice of Effects in SettingConfig
local UPDATE_SECONDS = 0.5
local ENGINE_RUNS_ON = 1 -- seconds after the car has stopped

local EffectsController = {}

-- Everything that moves by itself, with what decides whether it runs.
type Running = { emitter: ParticleEmitter, rate: number, isWanted: () -> boolean, share: (() -> number)? }
local running: { [ParticleEmitter]: Running } = {}

local function isMoving(): boolean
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
	local isOn = isMoving() and entry.isWanted()
	if entry.emitter.Enabled ~= isOn then
		entry.emitter.Enabled = isOn
	end
end

local function emit(kind: string, parent: Instance, isWanted: () -> boolean, share: (() -> number)?)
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
		running[emitter] = nil
	end)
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
	return from.Share + (to.Share - from.Share) * alpha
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
	emit(kind, zone, function()
		return isNear(zone)
	end, if kind == "Mist" then mistShare else nil)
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
		end
	end)
end

return EffectsController
