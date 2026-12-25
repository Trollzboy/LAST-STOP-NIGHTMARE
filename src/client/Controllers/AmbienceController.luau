--[[
	The background: the beds of the place the player is in, the machines around them, and small sounds now and
	then. What is heard when is decided in Logic/Ambience.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EventConfig = require(Shared.Config.EventConfig)
local MapTags = require(Shared.Config.MapTags)
local SoundConfig = require(Shared.Config.SoundConfig)
local Ambience = require(Shared.Logic.Ambience)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Ear = require(Client.Audio.Ear)
local Sounds = require(Client.Audio.Sounds)
local Focus = require(Client.UI.Focus)
local Weather = require(Client.Weather)
local LightsController = require(script.Parent.LightsController)

local UPDATE_SECONDS = 0.1
local NEAREST_SECONDS = 0.5
local FROM_OUTSIDE = { "BedNight", "Crickets", "Rain", "Drips", "WindTrees" } -- walls take from these
local LULL_LEAVES = 0.12 -- of a machine
local THUNDER = { 260, 420 } -- studs from the ear
local HUSH_SECONDS = EventConfig.Events.Attendant.Warning.Seconds + 4 -- until he is there, and a little more
local STATION = 260 -- studs from the ear. The trees of the station must not be heard in the lobby
local RUNS_DOWN = 1.6 -- seconds that a machine takes to stop or start
local TREES = { 80, 150 } -- studs from the ear
local AROUND = { 9, 20 }
local ABOVE = Vector3.new(0, 8, 0)
local TRIES = 4

local AmbienceController = {}

type Machine = { part: BasePart, loop: any, kind: any }

local machines: { Machine } = {}
local hushedAt = -math.huge

---------------------------------------------------------------- machines

local function addMachine(kind: any, part: BasePart)
	table.insert(machines, { part = part, kind = kind, loop = Sounds.from(kind.Sound, part) })
end

local function findMachines()
	for _, kind in SoundConfig.Machines do
		local tag = kind.Tag or MapTags.Prop
		local function add(part: Instance)
			if part:IsA("BasePart") and (kind.Tag or part:GetAttribute("Prop") == kind.Prop) then
				addMachine(kind, part)
			end
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
			for i = #machines, 1, -1 do
				if machines[i].part == part and machines[i].kind == kind then
					machines[i].loop:destroy()
					table.remove(machines, i)
				end
			end
		end)
		for _, part in CollectionService:GetTagged(tag) do
			add(part)
		end
	end
end

-- Only the nearest few of each kind run. `power` is 0 to 1: machines run down when it goes, and up again.
-- `lull` is from Ambience.lull.
local function runMachines(power: number, lull: number)
	local at = Ear.at().Position
	for _, kind in SoundConfig.Machines do
		local near = {}
		for _, machine in machines do
			if machine.kind == kind then
				table.insert(near, { machine = machine, distance = (machine.part.Position - at).Magnitude })
			end
		end
		table.sort(near, function(a, b)
			return a.distance < b.distance
		end)
		local share = if kind.HasPlug then power else 1
		local quiet = if kind.Sound == "Cooler" then 1 - (1 - LULL_LEAVES) * lull else 1
		for i, each in near do
			each.machine.loop:set(if i <= kind.Most then share * quiet else 0, 0.35 + 0.65 * share)
		end
	end
end

---------------------------------------------------------------- now and then

local function nearestProp(name: string, at: Vector3): Vector3?
	local best, found = math.huge, nil
	for _, part in CollectionService:GetTagged(MapTags.Prop) do
		if part:GetAttribute("Prop") == name then
			local distance = (part.Position - at).Magnitude
			if distance < best then
				best, found = distance, part.Position
			end
		end
	end
	return if best < STATION then found else nil
end

local function anyWay(): Vector3
	local angle = math.random() * 2 * math.pi
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function placeOf(from: string): Vector3?
	local at = Ear.at().Position
	if from == "Sky" then
		return at
			+ anyWay() * (THUNDER[1] + (THUNDER[2] - THUNDER[1]) * math.random())
			+ Vector3.new(0, 90, 0)
	elseif from == "Trees" then
		return at + anyWay() * (TREES[1] + (TREES[2] - TREES[1]) * math.random()) + Vector3.new(0, 14, 0)
	elseif from == "Above" then
		return at + anyWay() * 6 + ABOVE
	elseif from ~= "Around" then
		return nearestProp(from, at)
	end
	-- In the same room, if chance finds a place there in a few tries.
	local least, best = math.huge, at
	for _ = 1, TRIES do
		local spot = at + anyWay() * (AROUND[1] + (AROUND[2] - AROUND[1]) * math.random())
		local loss = Ear.loss(spot)
		if loss < least then
			least, best = loss, spot
		end
	end
	return best
end

---------------------------------------------------------------- all together

function AmbienceController.start()
	if not Sounds.isReady() then
		return
	end
	findMachines()
	Net.remote(Net.Names.Cue).OnClientEvent:Connect(function(name: string)
		if name == "Hush" then
			hushedAt = os.clock()
		end
	end)

	local rare = Ambience.rare(SoundConfig.Rare :: any, math.random)
	local panes: { [BasePart]: any } = {}
	local function addPane(pane: BasePart)
		panes[pane] = panes[pane] or Sounds.from("RainGlass", pane)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Window):Connect(addPane)
	for _, pane in CollectionService:GetTagged(MapTags.Window) do
		addPane(pane)
	end
	local power, sinceUpdate, sinceNearest = 1, 0, math.huge
	RunService.RenderStepped:Connect(function(dt: number)
		sinceUpdate += dt
		if sinceUpdate < UPDATE_SECONDS then
			return
		end
		local seconds = sinceUpdate
		sinceUpdate = 0

		local hasPower = SharedState.get("Power") ~= false
		local danger = SharedState.get("Danger")
		local isHushed = os.clock() - hushedAt < HUSH_SECONDS
		local isTitle = Focus.has("Menu")
		local weather = Weather.now()
		-- Not when it could be taken for a blackout, or for him.
		local creature = SharedState.get("CreatureState")
		local canLull = hasPower and not danger and not creature and not isHushed and not isTitle
		local lull = if canLull then Ambience.lull(workspace:GetServerTimeNow()) else 0
		local beds = Ambience.beds({
			weights = Ear.weights(),
			hasPower = hasPower,
			danger = danger,
			creature = creature,
			isHunted = game:GetService("Players").LocalPlayer:GetAttribute("Hunted") == true,
			isHushed = isHushed,
			isTitle = isTitle,
			weather = weather,
			lull = lull,
		})
		local loss, dull = Ear.lossFrom("Outside")
		for name, level in beds do
			local isOutside = table.find(FROM_OUTSIDE, name) ~= nil
			Sounds.loop(name, level, 1, if isOutside then loss else 0, if isOutside then dull else 0)
		end

		for _, loop in panes do
			loop:set(weather.Rain)
		end

		local before = power
		local most = seconds / RUNS_DOWN
		power += math.clamp((if hasPower then 1 else 0) - power, -most, most)
		sinceNearest += seconds
		local mains = LightsController.mains() -- they slow down for a moment when the lamps sink
		if power ~= before or mains < 1 or lull % 1 ~= 0 or sinceNearest >= NEAREST_SECONDS then
			sinceNearest = 0
			runMachines(power * mains, lull)
		end

		local isCalm = not danger and not isHushed and not isTitle and Sounds.sinceGroup("Alerts") > 1
		local item = rare:update(seconds, Ear.room(), hasPower, isCalm and lull == 0, weather)
		local at = item and placeOf(item.From)
		if item and at then
			Sounds.play(item.Sound, { at = at })
		end
	end)
end

return AmbienceController
