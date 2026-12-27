--[[
	The jumpscares of an ordinary night (HauntConfig). Logic/Haunt says when one is due. Then the first of these happens:

	  Door     the player opens a door, and somebody stands behind it
	  Camera   they watch a security camera, and a face is in the picture
	  Window   somebody looks in from outside, until they are seen
	  Behind   somebody stands behind the player. One step is heard, and they turn round. If they do not, he comes
	           into their view by himself

	It is a copy of a body on this device alone (Motion/Double). Until it is seen it only waits; then it screams, comes at
	the eyes, and the dark takes it. When something real happens it is gone at once. Nothing here changes the game,
	and none of it can start while the player serves somebody, reads, hides or is hunted.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local HauntConfig = require(Shared.Config.HauntConfig)
local MapTags = require(Shared.Config.MapTags)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Haunt = require(Shared.Logic.Haunt)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Place = require(Client.Place)
local Settings = require(Client.Settings)
local Sounds = require(Client.Audio.Sounds)
local Double = require(Client.Motion.Double)
local Focus = require(Client.UI.Focus)
local Sight = require(Client.Unease.Sight)
local EyeController = require(script.Parent.EyeController)
local ScareController = require(script.Parent.ScareController)
local ShiftClock = require(script.Parent.ShiftClock)
local UneaseController = require(script.Parent.UneaseController)

local ON = 1 -- the choice in SettingConfig
local UPDATE_SECONDS = 0.25
local SETTLE = 3 -- frames in which the body takes its pose before it may be seen
local FACING = CFrame.Angles(0, math.pi, 0) -- towards the eyes
local FLAT = Vector3.new(1, 0, 1)
local STEP = 1.2 -- studs. He never stands higher or lower than the player by more
local TIRED = 1.2 -- seconds after one that found nobody before another kind is tried
local AGAIN = 60 -- and before the same kind is
local ASIDE = CFrame.new(3.2, -0.4, -0.4) * FACING -- beside the eyes, out of the picture

local HauntController = {}

type Visit = {
	kind: string,
	double: any,
	height: number, -- of the root over its feet
	feet: Vector3,
	seen: number, -- degrees from the middle of the view at which he is seen
	waits: number, -- seconds until he gives up
	after: number, -- seconds until he may be seen
	leaves: number, -- how far the player may go away, in studs
	rushes: boolean,
	step: number?, -- when a step is heard
	age: number,
	frames: number,
	strike: number?, -- seconds since he was seen
	from: CFrame?, -- where his head was then
	isBeside: boolean, -- they never turned round, so he comes from the side
	lamp: BasePart?,
	folder: Folder,
}

local night: any = nil -- of Logic/Haunt
local visit: Visit? = nil
local dangerAt, triedAt = -math.huge, -math.huge
local missed: { [string]: number } = {} -- when this kind found nobody
local watched, looksFor = 0, 0 -- seconds at a security camera, and how long it takes tonight
local walls = RaycastParams.new()

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function body(): BasePart?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------- places

local function floorAt(place: Vector3): Vector3?
	local hit = workspace:Raycast(place, Vector3.new(0, -7, 0), walls)
	return if hit then hit.Position else nil
end

-- Whether he can stand there, `way` from the player, with nothing solid in between but `door`.
local function fits(from: Vector3, way: Vector3, door: BasePart?): Vector3?
	local ground, floor = floorAt(from), floorAt(from + way)
	if not ground or not floor or math.abs(ground.Y - floor.Y) > STEP then
		return nil
	end
	walls.FilterDescendantsInstances = { workspace.Map }
	local side = Vector3.new(-way.Z, 0, way.X).Unit * HauntConfig.Room
	local ahead = way.Unit * HauntConfig.Room
	for _, line in { { from, way + ahead }, { from + way, side }, { from + way, -side } } do
		local hit = workspace:Raycast(line[1], line[2], walls)
		if hit and hit.Instance ~= door then
			return nil
		end
	end
	return if Sight.isAnyoneNear(from + way, HauntConfig.Company) then nil else floor
end

local find = {}

function find.Behind(): any
	local root = body()
	local config = HauntConfig.Behind
	local look = workspace.CurrentCamera.CFrame.LookVector * FLAT
	if not root or look.Magnitude < 0.2 then
		return nil
	end
	for away = config.Far, config.Near, -1 do
		local feet = fits(root.Position, look.Unit * -away)
		if feet then
			return {
				feet = feet,
				seen = config.Seen,
				waits = config.Waits,
				leaves = config.Leaves,
				step = config.Step,
				rushes = true,
			}
		end
	end
	return nil
end

function find.Window(): any
	local config, good = HauntConfig.Window, {}
	for _, spot in Sight.spots("Passer") do
		local floor = floorAt(spot.Position + Vector3.new(0, 2, 0))
		local head = if floor then floor + Vector3.new(0, 6, 0) else spot.Position
		local distance = Sight.distance(head)
		if
			floor
			and spot:GetAttribute("From") == Place.main()
			and distance > config.Near
			and distance < config.Far
			and Sight.angle(head) > config.Hidden
			and Sight.isClear(head)
			and not Sight.isAnyoneNear(floor, HauntConfig.Company)
		then
			table.insert(good, floor)
		end
	end
	local feet = Sight.any(good)
	return if feet
		then { feet = feet, seen = config.Seen, waits = config.Waits, leaves = config.Far + 6, rushes = false }
		else nil
end

local function isWatching(): boolean
	return Focus.has("Cameras") and SharedState.get("CamerasDown") ~= true
end

---------------------------------------------------------------- one visit

local function finish()
	local this = visit
	if this then
		visit = nil
		this.double:destroy()
		this.folder:Destroy()
	end
end

local function begin(kind: string, spot: any): boolean
	local original = ReplicatedStorage:FindFirstChild(HauntConfig.Body) :: Model?
	if visit or not original then
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "Haunt"
	local double = Double.new(original, folder)
	if not double then
		return false
	end
	local humanoid = double.model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local feet = spot.feet or Vector3.new(0, 1600, 0) -- in front of a camera: nowhere until then
	double:act(HauntConfig.Pose, Sight.eye())
	double.root.CFrame = CFrame.new(feet + Vector3.new(0, 900, 0)) -- not to be seen before it has its pose
	folder.Parent = workspace
	visit = {
		kind = kind,
		double = double,
		height = humanoid.HipHeight + double.root.Size.Y / 2,
		feet = feet,
		seen = spot.seen,
		waits = spot.waits,
		after = spot.after or 0,
		leaves = spot.leaves,
		rushes = spot.rushes,
		step = spot.step,
		age = 0,
		frames = 0,
		strike = nil,
		from = nil,
		isBeside = false,
		lamp = nil,
		folder = folder,
	}
	return true
end

local function addLamp(this: Visit)
	local bulb = Instance.new("Part")
	bulb.Name = "Lamp"
	bulb.Anchored = true
	bulb.CanCollide, bulb.CanTouch, bulb.CanQuery = false, false, false
	bulb.Transparency = 1
	bulb.Size = Vector3.one * 0.1
	local config = HauntConfig.Lamp
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle, light.Range, light.Brightness = config.Angle, config.Range, config.Brightness
	light.Color = config.Color
	light.Shadows = false
	light.Parent = bulb
	bulb.Parent = this.folder
	this.lamp = bulb
end

local function strike(this: Visit)
	this.strike = 0
	this.from = this.double.head.CFrame
	addLamp(this)
	Sounds.play(HauntConfig.Sound, { speed = between(HauntConfig.Voice) })
	if night then
		night:done(this.kind)
	end
end

-- Whether his head is on the screen, and nothing solid is before it.
local function isSeen(this: Visit): boolean
	local head = this.double.head.Position
	return Sight.angle(head) < this.seen and Sight.isClear(head)
end

-- Stands there and looks at the player.
local function stand(this: Visit)
	local eye = Sight.eye()
	local gap = (eye - this.feet) * FLAT
	local at = this.feet + Vector3.new(0, this.height, 0)
	this.double:act(HauntConfig.Pose, eye)
	this.double.root.CFrame = if gap.Magnitude > 0.1 then CFrame.lookAt(at, at + gap) else CFrame.new(at)
end

local function come(this: Visit, age: number)
	local config = HauntConfig
	local eyes = workspace.CurrentCamera.CFrame
	local amount = EyeController.amount()
	local shake = config.Shake * amount * (1 - age / config.Seconds)
	local x = math.sin(age * 41) + 0.6 * math.sin(age * 67 + 1)
	local y = math.sin(age * 53 + 2) + 0.6 * math.sin(age * 71)
	local face = eyes * CFrame.new(x * shake, y * shake - config.Below, -config.Near) * FACING
	if this.kind == "Camera" or this.isBeside and amount == 0 then
		this.double:putHead(face)
	elseif this.rushes and amount > 0 then
		local left = (1 - math.clamp(age / config.Rush, 0, 1)) ^ 2
		local from = if this.isBeside then eyes * ASIDE else this.from :: CFrame
		this.double:putHead(face:Lerp(from, left))
	else
		stand(this)
	end
	local lamp = this.lamp :: BasePart
	local head = this.double.head.Position
	-- From below, and near him if he stays outside.
	local towards = eyes.Position - head
	local from = head + towards.Unit * math.min(towards.Magnitude, 3) - Vector3.new(0, 1.1, 0)
	lamp.CFrame = CFrame.lookAt(from, head)
end

local function move(dt: number)
	local this = visit
	if not this then
		return
	end
	this.double:update(dt)
	this.frames += 1
	if this.strike then
		this.strike += dt
		if this.strike >= HauntConfig.Seconds then
			finish()
			ScareController.dim(HauntConfig.Fade)
		else
			come(this, this.strike)
		end
		return
	end
	if this.frames <= SETTLE then
		return
	elseif this.kind == "Camera" then
		if isWatching() then
			strike(this)
			come(this, 0)
		else
			finish()
		end
		return
	end
	this.age += dt
	stand(this)
	if this.step and this.age >= this.step then
		this.step = nil
		Sounds.play("GhostTile", { at = this.feet, level = 3 })
	end
	if this.frames > SETTLE + 1 and this.age >= this.after and isSeen(this) then
		strike(this)
	elseif Sight.distance(this.feet) > this.leaves or this.age > this.waits and this.kind ~= "Behind" then
		finish()
		triedAt = os.clock()
		if this.kind ~= "Behind" then
			missed[this.kind] = triedAt
		end
	elseif this.age > this.waits then
		this.isBeside = true
		strike(this)
	end
end

---------------------------------------------------------------- when

local function isAllowed(): boolean
	return Settings.get("Jumpscares") == ON and not UneaseController.isDisturbed()
end

local function isQuiet(kind: string?): boolean
	return isAllowed() and (kind == "Camera" or not UneaseController.isBusy())
end

local function try(kind: string): boolean
	if kind == "Camera" then
		return begin(kind, {})
	end
	local spot = find[kind]()
	return spot ~= nil and begin(kind, spot)
end

-- A door opens. Right behind it, on the other side, he stands.
local function onDoor(door: BasePart)
	local root = body()
	local config = HauntConfig.Door
	if
		not door:GetAttribute("IsOpen")
		or visit
		or not root
		or not night
		or not night.isDue
		or not night:allows("Door")
		or not isQuiet()
		or (door.Position - root.Position).Magnitude > config.Reach
		or Sight.angle(door.Position) > config.Angle
	then
		return
	end
	local through = (door.Position - root.Position) * FLAT
	if through.Magnitude < 1 then
		return
	end
	local way = through + through.Unit * config.Behind
	local feet = fits(root.Position, way, door)
	if feet then
		begin("Door", {
			feet = feet,
			seen = config.Angle,
			after = config.Opens,
			waits = config.Waits,
			leaves = config.Reach + config.Behind + 4,
			rushes = true,
		})
	end
end

local function watchDoor(door: Instance)
	door:GetAttributeChangedSignal("IsOpen"):Connect(function()
		onDoor(door :: BasePart)
	end)
end

local function think(dt: number)
	watched = if isWatching() then watched + dt else 0
	if SharedState.danger() or SharedState.get("Power") == false then
		dangerAt = os.clock()
	end
	local this = visit
	if this and not (if this.strike then isAllowed() else isQuiet(this.kind)) then
		finish() -- something real happens
	end
	if not night or workspace:GetAttribute(ShiftConfig.CalmAttribute) then
		return
	end
	night:hush(HauntConfig.AfterDanger - (os.clock() - dangerAt))
	night:hush(HauntConfig.AfterAlert - Sounds.sinceGroup("Alerts"))
	local isAtCamera = isWatching()
	night.isDue = night:update(dt, isQuiet(if isAtCamera then "Camera" else nil), ShiftClock.hour() or 6)
	if not night.isDue or visit then
		return
	end
	if isAtCamera then
		if watched >= looksFor and night:allows("Camera") then
			try("Camera")
		end
	elseif os.clock() - triedAt > TIRED then
		for _, kind in { "Window", "Behind" } do
			local isTired = missed[kind] and os.clock() - missed[kind] < AGAIN
			if night:allows(kind) and not isTired and try(kind) then
				return
			end
		end
	end
end

-- For the test menu: this kind now, if it fits here. A door has to be opened, and a camera watched.
function HauntController.force(kind: string): boolean
	if not isAllowed() or visit then
		return false
	end
	if kind == "Door" and night then
		night.due = { 0 }
		night._wait, night._since, night.isDue = 0, 999, true
		return true
	end
	return (kind ~= "Camera" or isWatching()) and try(kind)
end

function HauntController.start()
	walls.FilterType = Enum.RaycastFilterType.Include
	walls.FilterDescendantsInstances = { workspace.Map }
	walls.RespectCanCollide = true
	for _, door in CollectionService:GetTagged(MapTags.Door) do
		watchDoor(door)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Door):Connect(watchDoor)

	local function watchState()
		finish()
		night = if SharedState.get("State") == "Shift"
			then Haunt.new(SharedState.get("Night") or 1, math.random)
			else nil
		table.clear(missed)
		looksFor = between(HauntConfig.Camera.Looks)
	end
	SharedState.changed("State"):Connect(watchState)
	watchState()

	RunService.PreSimulation:Connect(move)
	local since = 0
	RunService.RenderStepped:Connect(function(seconds: number)
		since += seconds
		if since >= UPDATE_SECONDS then
			think(since)
			since = 0
		end
	end)
end

return HauntController
