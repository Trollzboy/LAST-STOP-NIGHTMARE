--[[
	Rain around the camera, its splashes, what drips from the edges of roofs, and what runs down the big windows.

	One emitter cannot make rain for a whole station. So the drops fall in a square that goes with the camera,
	and Logic/OpenSky cuts the roofs out of it: it never rains into the shop or under the canopy.
	"Fewer" in the options and Reduced Motion take all of it away; the wet ground, the haze and the sound stay.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local MapTags = require(Shared.Config.MapTags)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local OpenSky = require(Shared.Logic.OpenSky)
local Client = script.Parent.Parent
local Place = require(Client.Place)
local Roofs = require(Client.Roofs)
local Weather = require(Client.Weather)
local EffectsController = require(script.Parent.EffectsController)

local CONFIG = WeatherConfig.Rain
local UPDATE_SECONDS = 0.2
local GROUND = 0.15 -- studs. The height of what the drops hit
local HARDLY = 0.02 -- a change of rain nobody would see
local LITTLE = 0.02 -- less rain than this is none
local LOWEST, HIGHEST = -4, 60 -- studs. A camera outside of this looks at something else

local RainController = {}

type Tile = {
	part: BasePart,
	drops: ParticleEmitter,
	ground: BasePart,
	splashes: ParticleEmitter,
	area: number,
}
type Edge = { part: BasePart, drips: ParticleEmitter, length: number }
type Window = { pane: BasePart, sheet: BasePart, drops: ParticleEmitter }

local folder: Folder
local tiles: { Tile } = {}
local edges: { Edge } = {}
local edgesOf = -1 -- the version of the roofs they were made for
local windows: { [BasePart]: Window } = {}
local laidAt: Vector3? = nil
local laidFor = -1
local drawnRain, drawnSlant = -1, -1

local function isPhone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function ghost(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder
	return part
end

local function emitter(kind: string, parent: BasePart): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Name = kind
	new.Enabled = false
	for property, value in EffectConfig.Emitters[kind] do
		(new :: any)[property] = value
	end
	new.Parent = parent
	return new
end

local function set(target: ParticleEmitter, rate: number)
	local isOn = rate > 0
	if isOn and target.Rate ~= rate then
		target.Rate = rate
	end
	if target.Enabled ~= isOn then
		target.Enabled = isOn
	end
end

---------------------------------------------------------------- the square around the camera

local function newTile(): Tile
	local part, ground = ghost("RainTile"), ghost("SplashTile")
	return {
		part = part,
		drops = emitter("Rain", part),
		ground = ground,
		splashes = emitter("Splash", ground),
		area = 0,
	}
end

-- How many live drops there may be becomes how many each emitter makes in a second.
local function perSecond(live: number, kind: string): number
	local life = EffectConfig.Emitters[kind].Lifetime
	return live / ((life.Min + life.Max) / 2)
end

local function layOut(center: Vector3)
	local phone = isPhone()
	local half = (if phone then CONFIG.Phone else CONFIG.Window).Size / 2
	local square = { x0 = center.X - half, x1 = center.X + half, z0 = center.Z - half, z1 = center.Z + half }
	local most = if phone then CONFIG.MostPerEmitterPhone else CONFIG.MostPerEmitter
	local open = OpenSky.split(OpenSky.cut(square, Roofs.all()), most / perSecond(CONFIG.Drops, "Rain"))
	for i, area in open do
		local tile = tiles[i]
		if not tile then
			tile = newTile()
			tiles[i] = tile
		end
		local size = Vector3.new(area.x1 - area.x0, 0.2, area.z1 - area.z0)
		local x, z = (area.x0 + area.x1) / 2, (area.z0 + area.z1) / 2
		tile.part.Size, tile.ground.Size = size, size
		tile.part.CFrame = CFrame.new(x, CONFIG.Top, z)
		tile.ground.CFrame = CFrame.new(x, GROUND, z)
		tile.area = OpenSky.size(area)
	end
	for i = #open + 1, #tiles do
		tiles[i].area = 0
	end
end

local function rainOn(rain: number)
	for _, tile in tiles do
		set(tile.drops, perSecond(CONFIG.Drops, "Rain") * tile.area * rain)
		set(tile.splashes, perSecond(CONFIG.Splashes, "Splash") * tile.area * rain)
	end
end

---------------------------------------------------------------- edges of roofs

local function findEdges()
	edgesOf = Roofs.version()
	for _, edge in edges do
		edge.part:Destroy()
	end
	edges = {}
	for _, roof in Roofs.all() do
		if roof.part:GetAttribute("Drips") == false then
			continue
		end
		local x, z = (roof.x0 + roof.x1) / 2, (roof.z0 + roof.z1) / 2
		local wide, deep = roof.x1 - roof.x0, roof.z1 - roof.z0
		for _, side in
			{
				{ Vector3.new(x, roof.bottom, roof.z0), Vector3.new(wide, 0.1, 0.1) },
				{ Vector3.new(x, roof.bottom, roof.z1), Vector3.new(wide, 0.1, 0.1) },
				{ Vector3.new(roof.x0, roof.bottom, z), Vector3.new(0.1, 0.1, deep) },
				{ Vector3.new(roof.x1, roof.bottom, z), Vector3.new(0.1, 0.1, deep) },
			}
		do
			local part = ghost("DripEdge")
			part.Size = side[2]
			part.CFrame = CFrame.new(side[1])
			local drips = emitter("Drip", part)
			-- They are gone when they reach the ground.
			drips.Lifetime = NumberRange.new(math.sqrt(2 * roof.bottom / -drips.Acceleration.Y))
			table.insert(edges, { part = part, drips = drips, length = math.max(wide, deep) })
		end
	end
end

local function distanceTo(part: BasePart, position: Vector3): number
	local at = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return Vector3.new(
		math.max(math.abs(at.X) - half.X, 0),
		math.max(math.abs(at.Y) - half.Y, 0),
		math.max(math.abs(at.Z) - half.Z, 0)
	).Magnitude
end

local function drip(at: Vector3, now: any, share: number)
	-- Everything drips while it rains, and for a long time after.
	local wet = math.clamp((now.Wet - 0.35) / 0.65, 0, 1)
	for _, edge in edges do
		local isNear = distanceTo(edge.part, at) < CONFIG.DripsNear
		set(
			edge.drips,
			if isNear then edge.length * CONFIG.Drips * wet * (0.35 + 0.65 * now.Rain) * share else 0
		)
	end
end

---------------------------------------------------------------- windows

local function addWindow(pane: BasePart)
	local sheet = ghost("WindowRain")
	sheet.Size = Vector3.new(pane.Size.X, pane.Size.Y, 0.02)
	windows[pane] = { pane = pane, sheet = sheet, drops = emitter("OnGlass", sheet) }
end

local function removeWindow(pane: BasePart)
	if windows[pane] then
		windows[pane].sheet:Destroy()
		windows[pane] = nil
	end
end

-- The drops are on the outside, and drawn just in front of the pane for whoever looks at it.
local function wetWindows(at: Vector3, now: any, share: number)
	for pane, window in windows do
		local isNear = distanceTo(pane, at) < CONFIG.OnGlassNear
		if isNear then
			local side = if pane.CFrame:PointToObjectSpace(at).Z > 0 then 1 else -1
			window.sheet.CFrame = pane.CFrame * CFrame.new(0, 0, side * (pane.Size.Z / 2 + 0.03))
		end
		local area = pane.Size.X * pane.Size.Y
		local rain = now.Rain * (0.5 + 0.5 * now.Wind)
		set(window.drops, if isNear then area * CONFIG.OnGlass * rain * share else 0)
	end
end

---------------------------------------------------------------- all together

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now, at = Weather.now(), camera.CFrame.Position
	local isShown = EffectsController.isMoving()
		and Place.main() ~= "Lobby"
		and at.Y > LOWEST
		and at.Y < HIGHEST
	local rain = if isShown and now.Rain > LITTLE then now.Rain else 0
	if rain > 0 then
		local window = if isPhone() then CONFIG.Phone else CONFIG.Window
		local look = camera.CFrame.LookVector
		local grid = window.Grid
		local center = Vector3.new(
			math.round((at.X + look.X * window.Ahead) / grid) * grid,
			0,
			math.round((at.Z + look.Z * window.Ahead) / grid) * grid
		)
		if center ~= laidAt or laidFor ~= Roofs.version() then
			laidAt, laidFor = center, Roofs.version()
			layOut(center)
			drawnRain = -1
		end
	end
	if math.abs(rain - drawnRain) > HARDLY or (rain == 0 and drawnRain ~= 0) then
		drawnRain = rain
		rainOn(rain)
	end
	local slant = Weather.gust() * CONFIG.Slant
	if rain > 0 and math.abs(slant - drawnSlant) > 0.5 then
		drawnSlant = slant
		for _, tile in tiles do
			tile.drops.Acceleration = WeatherConfig.Wind.Toward.Unit * slant
		end
	end
	if edgesOf ~= Roofs.version() then
		findEdges()
	end
	local share = if not isShown then 0 elseif isPhone() then EffectConfig.PhoneShare else 1
	drip(at, now, share)
	wetWindows(at, now, share)
end

function RainController.start()
	folder = Instance.new("Folder")
	folder.Name = "Weather"
	folder.Parent = workspace
	CollectionService:GetInstanceAddedSignal(MapTags.Window):Connect(addWindow)
	CollectionService:GetInstanceRemovedSignal(MapTags.Window):Connect(removeWindow)
	for _, pane in CollectionService:GetTagged(MapTags.Window) do
		addWindow(pane)
	end
	local since = 0
	RunService.RenderStepped:Connect(function(seconds: number)
		since += seconds
		if since >= UPDATE_SECONDS then
			since = 0
			update()
		end
	end)
end

return RainController
