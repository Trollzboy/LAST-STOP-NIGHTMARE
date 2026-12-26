--[[
	What needs doing right now (Logic/Objectives), worked out from what every client already knows, and where in
	the world it is. It looks again only when something it depends on changes.
]]
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local StationConfig = require(Shared.Config.StationConfig)
local Objectives = require(Shared.Logic.Objectives)
local Story = require(Shared.Logic.Story)
local Upgrades = require(Shared.Logic.Upgrades)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.ProgressView)

local NEARLY_EMPTY = 1

local Tasks = {}

local list: { Objectives.Objective } = {}
local listeners: { () -> () } = {}
local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local isWaiting = false

local function openRearDoor(): BasePart?
	for _, door in CollectionService:GetTagged(MapTags.RearDoor) do
		if door:GetAttribute("IsOpen") then
			return door
		end
	end
	return nil
end

-- The first pump where a driver waits for somebody.
local function waitingPump(): BasePart?
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		local phase = pump:GetAttribute("FuelPhase")
		if phase == "Waiting" or phase == "Payment" then
			return pump
		end
	end
	return nil
end

-- What a broken car needs, or that nobody has looked at it yet. nil if none is here.
local function repair(): string?
	local part = CollectionService:GetTagged(RuntimeTags.Repair)[1]
	return if part then part:GetAttribute("Wants") or Objectives.UNKNOWN else nil
end

-- Where on the bench the part lies that the broken car needs.
local function partOnBench(): BasePart?
	local needs = repair()
	for _, bench in CollectionService:GetTagged(MapTags.PartsBench) do
		if bench:GetAttribute("Part") == needs then
			return bench
		end
	end
	return nil
end

-- Where to go for an objective, for the "Crate" with the boxes, or for the "Bench" with the part a car needs.
function Tasks.place(id: string): BasePart?
	if id == "Power" then
		return CollectionService:GetTagged(MapTags.Generator)[1]
	elseif id == "RearDoor" then
		return openRearDoor()
	elseif id == "Cameras" then
		return CollectionService:GetTagged(MapTags.SecurityConsole)[1]
	elseif id == "Motel" then
		return CollectionService:GetTagged(MapTags.MotelDesk)[1]
	elseif id == "Pumps" then
		return waitingPump()
	elseif id == "Repair" then
		return CollectionService:GetTagged(RuntimeTags.Repair)[1]
	elseif id == "Bench" then
		return partOnBench()
	elseif id == "Crate" then
		return CollectionService:GetTagged(MapTags.SupplyCrate)[1]
	end
	return nil
end

-- Everyone in the game. Roblox still lists a player while they are being removed; this does not.
function Tasks.players(): { Player }
	local present = {}
	for _, player in Players:GetPlayers() do
		if not leaving[player] then
			table.insert(present, player)
		end
	end
	return present
end

-- Who does this job now: "Register" or "Cameras". Not counting `except`.
function Tasks.workerAt(job: string, except: Player?): Player?
	for _, player in Tasks.players() do
		if player ~= except and player:GetAttribute("Job") == job then
			return player
		end
	end
	return nil
end

-- How many items fit in a box tonight.
function Tasks.boxCapacity(): number
	local encoded = SharedState.get("Upgrades")
	return Upgrades.value(if encoded then HttpService:JSONDecode(encoded) else {}, "Storage")
end

-- How many shelves have room for more, for someone with a box.
function Tasks.shelvesWithRoom(): number
	local count = 0
	for _, shelf in CollectionService:GetTagged(MapTags.Shelf) do
		count += if (shelf:GetAttribute("Stock") or 0) < StationConfig.ShelfCapacity then 1 else 0
	end
	return count
end

local function look()
	if SharedState.get("State") ~= "Shift" then
		list = {}
		return
	end
	local cars, empty, low, guests = 0, 0, 0, 0
	for _, seat in CollectionService:GetTagged(MapTags.CoffeeSeat) do
		guests += if seat:GetAttribute("Wants") then 1 else 0
	end
	local lodgers, calls, used = 0, {}, {}
	for _, desk in CollectionService:GetTagged(MapTags.MotelDesk) do
		lodgers += if desk:GetAttribute("Wants") then 1 else 0
	end
	for _, room in CollectionService:GetTagged(MapTags.MotelRoom) do
		local state = room:GetAttribute("State")
		if room:GetAttribute("Needs") then
			table.insert(if state == "Used" then used else calls, room:GetAttribute("Room"))
		end
	end
	table.sort(calls)
	table.sort(used)
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		local phase = pump:GetAttribute("FuelPhase")
		cars += if phase == "Waiting" or phase == "Payment" then 1 else 0
	end
	for _, shelf in CollectionService:GetTagged(MapTags.Shelf) do
		local stock = shelf:GetAttribute("Stock") or 0
		empty += if stock == 0 then 1 else 0
		low += if stock > 0 and stock <= NEARLY_EMPTY then 1 else 0
	end
	local pages, found = Story.pagesOf(SharedState.get("Night") or 1), 0
	for _, page in pages do
		found += if ProgressView.profile().pages[page.Id] then 1 else 0
	end
	list = Objectives.list({
		hasPower = SharedState.get("Power") ~= false,
		isRearDoorOpen = openRearDoor() ~= nil,
		queue = SharedState.get("Queue") or 0,
		hasCashier = Tasks.workerAt("Register") ~= nil,
		guests = guests,
		lodgers = lodgers,
		calls = calls,
		used = used,
		cars = cars,
		repair = repair(),
		trade = Players.LocalPlayer:GetAttribute("Trade"),
		areCamerasDown = SharedState.get("CamerasDown") == true,
		emptyShelves = empty,
		lowShelves = low,
		pagesLeft = if ProgressView.isLoaded() then #pages - found else 0,
		pages = #pages,
	})
end

local function changed()
	-- Many things change at once when a shift starts: look once, after all of them.
	if not isWaiting then
		isWaiting = true
		task.defer(function()
			isWaiting = false
			look()
			for _, listener in listeners do
				listener()
			end
		end)
	end
end

-- Most urgent first. Nothing outside a shift.
function Tasks.list(): { Objectives.Objective }
	return list
end

-- Calls back now, and whenever the list may have changed.
function Tasks.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

function Tasks.start()
	for tag, attribute in
		{
			[MapTags.RearDoor] = "IsOpen",
			[MapTags.FuelPump] = "FuelPhase",
			[MapTags.Shelf] = "Stock",
			[MapTags.CoffeeSeat] = "Wants",
			[MapTags.MotelDesk] = "Wants",
			[MapTags.MotelRoom] = "Needs",
			[RuntimeTags.Repair] = "Wants",
		}
	do
		local function watch(part: Instance)
			part:GetAttributeChangedSignal(attribute):Connect(changed)
			changed()
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(changed)
		for _, part in CollectionService:GetTagged(tag) do
			watch(part)
		end
	end
	local function watchPlayer(player: Player)
		player:GetAttributeChangedSignal("Job"):Connect(changed)
		player:GetAttributeChangedSignal("Trade"):Connect(changed)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		changed()
	end)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	for _, name in { "State", "Night", "Power", "Queue", "CamerasDown", "Upgrades" } do
		SharedState.changed(name):Connect(changed)
	end
	ProgressView.onChanged(changed)
	look()
end

return Tasks
