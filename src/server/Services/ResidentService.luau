--[[
	The people of the motel and the coffee counter. They come and go with the shift, stand or sit at their place
	in the map (tag ResidentSpot), and answer when somebody talks to them. See ResidentConfig.

	Once a night each of them goes to the counter as a customer. Then there is no resident of that name until they
	are back: CustomerService asks who is ready(), and Behaviours/Shopper calls sendOut() and comeBack(). So nobody
	is ever in two places.

	Talking counts for nothing in the game: no pay, no goals, no threat. They fall silent while the Attendant is about
	and while the power is off, so that nobody misses a warning because of them.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Impostors = require(Shared.Logic.Impostors)
local Residents = require(Shared.Logic.Residents)
local SharedState = require(Shared.SharedState)
local Requests = require(script.Parent.Parent.Requests)
local Cast = require(script.Parent.Parent.Residents.Cast)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local FLAT = Vector3.new(1, 0, 1)
local STEP_SECONDS = 0.2
local SAME_PLACE = 1 -- studs
local KIND = "Resident"

local ResidentService = {}

type Resident = {
	name: string,
	person: any, -- its entry in ResidentConfig
	model: Model,
	root: BasePart,
	spot: BasePart,
	topics: { any },
	next: number, -- the topic the prompt offers
	answer: thread?,
	isHushed: boolean,
	isMoving: boolean, -- on the last steps back to their place, or on the first from it
	gone: { [Player]: boolean }, -- see Residents.comesBack
	greetedAt: { [Player]: number },
	-- Those who walk: what they are doing, and since when
	way: { from: CFrame, to: CFrame, at: number, seconds: number }?,
	stop: number, -- where they are: a number in _stops, or on the way to it
	stands: { from: number, till: number },
}
local residents: { [string]: Resident } = {}
local isShift = false
local tonight: { string } = {}
local asked: { [string]: number } = {} -- the topic each of them offers when they are back
local away: { [string]: number } = {} -- for how many more nights each of them stays away
local errands: { [string]: number } = {} -- how often each has been to the counter since the server started

---------------------------------------------------------------- talking

local function offer(resident: Resident)
	InteractionService.update(resident.root, {
		ActionText = resident.topics[resident.next].Ask,
		Enabled = resident.answer == nil and not resident.isHushed and not resident.isMoving,
	})
end

-- The same words as a customer: clients show a bubble and speak it. See RuntimeTags.
local function speak(resident: Resident, text: string)
	local model = resident.model
	model:SetAttribute("Speech", text)
	model:SetAttribute("SpeechSerial", (model:GetAttribute("SpeechSerial") or 0) + 1)
end

local function stopTalking(resident: Resident)
	if resident.answer then
		task.cancel(resident.answer)
		resident.answer = nil
	end
	resident.model:SetAttribute("Listens", nil)
end

local function answer(resident: Resident)
	local person, model = resident.person, resident.model
	local topic = resident.topics[resident.next]
	resident.next = resident.next % #resident.topics + 1
	resident.answer = task.spawn(function()
		if person.Delay then
			task.wait(person.Delay) -- and nothing shows that they have heard
			model:SetAttribute("Listens", true)
		else
			model:SetAttribute("Listens", true)
			task.wait(ResidentConfig.ThinkSeconds)
		end
		if topic.Stares then
			model:SetAttribute("Stares", (model:GetAttribute("Stares") or 0) + 1)
		end
		for _, text in topic.Say do
			speak(resident, text)
			task.wait(Residents.seconds(ResidentConfig, text))
		end
		resident.answer = nil
		model:SetAttribute("Listens", nil)
		offer(resident)
	end)
	offer(resident)
end

local function onTalk(_player: Player, part: BasePart)
	for _, resident in residents do
		if resident.root == part and not (resident.answer or resident.isHushed or resident.isMoving) then
			answer(resident)
		end
	end
end

-- The same words every time, whatever they were saying.
local function greet(resident: Resident, now: number)
	local greeting = ResidentConfig.Greeting
	for _, player in Players:GetPlayers() do
		local distance = Requests.reach(player, resident.root) or math.huge
		local isBack, isGone = Residents.comesBack(greeting, resident.gone[player] ~= false, distance)
		resident.gone[player] = isGone
		if isBack and now - (resident.greetedAt[player] or -math.huge) > greeting.Seconds then
			resident.greetedAt[player] = now
			speak(resident, resident.person.Greets)
		end
	end
end

---------------------------------------------------------------- walking

local function put(resident: Resident, feet: CFrame)
	resident.root.CFrame = Cast.rootAt(resident.model, feet)
end

-- Both ends of the way in the map, and a stop beside each door in between.
local function stopsOf(resident: Resident): { Vector3 }
	local from, to = resident.spot.Position, resident.spot:GetAttribute("To") :: Vector3
	local stops = { from }
	for _, share in resident.person.Walks.Stops do
		table.insert(stops, from:Lerp(to, share))
	end
	table.insert(stops, to)
	return stops
end

--[[
	Clients draw the walk themselves from WalkFrom, WalkTo, WalkAt and WalkSeconds, so it is smooth. The server
	keeps the root about where it is, for the prompt.
]]
local function setOut(resident: Resident, now: number)
	local stops = stopsOf(resident)
	local count = #stops
	-- There and back again: 1, 2, 3, 2, 1, 2 ...
	resident.stop = resident.stop % (2 * count - 2) + 1
	local goal = stops[if resident.stop <= count then resident.stop else 2 * count - resident.stop]
	local from = resident.root.Position * Vector3.new(1, 0, 1) + resident.spot.Position * Vector3.yAxis
	local gap = goal - from
	if gap.Magnitude < 0.5 then
		return
	end
	local seconds = gap.Magnitude / resident.person.Walks.Speed
	local turn = CFrame.lookAt(Vector3.zero, gap)
	resident.way = { from = turn + from, to = turn + goal, at = now, seconds = seconds }
	local model = resident.model
	model:SetAttribute("WalkFrom", from)
	model:SetAttribute("WalkTo", goal)
	model:SetAttribute("WalkSeconds", seconds)
	model:SetAttribute("WalkAt", now)
	model:SetAttribute("Moving", true)
end

-- Turns to the wall beside the door, with their back to whoever passes.
local function arrive(resident: Resident, now: number)
	local range = resident.person.Walks.Seconds
	resident.way = nil
	resident.stands = { from = now, till = now + range[1] + math.random() * (range[2] - range[1]) }
	local at = resident.root.Position * Vector3.new(1, 0, 1) + resident.spot.Position * Vector3.yAxis
	put(resident, CFrame.lookAt(at, at - Vector3.zAxis))
	resident.model:SetAttribute("Moving", nil)
	resident.model:SetAttribute("WalkAt", nil)
end

local function isPassed(resident: Resident): boolean
	for _, player in Players:GetPlayers() do
		local distance = Requests.reach(player, resident.root)
		if distance and distance < ResidentConfig.Passing.Studs then
			return true
		end
	end
	return false
end

local function walk(resident: Resident, now: number)
	local way = resident.way
	if way then
		local t = Residents.along(way.at, way.seconds, now)
		put(resident, way.from:Lerp(way.to, t))
		-- Whoever talks to them, or a hush, makes them stop where they are.
		if t == 1 or resident.answer or resident.isHushed then
			arrive(resident, now)
		end
	elseif not resident.answer and not resident.isHushed and now >= resident.stands.till then
		if not isPassed(resident) or now - resident.stands.from > ResidentConfig.Passing.MostSeconds then
			setOut(resident, now)
		end
	end
end

---------------------------------------------------------------- the shift

local function isQuiet(): boolean
	return SharedState.danger() ~= nil or SharedState.get("Power") == false
end

local function hush(resident: Resident, isHushed: boolean)
	if resident.isHushed ~= isHushed then
		resident.isHushed = isHushed
		resident.model:SetAttribute("Hushed", if isHushed then true else nil)
		if isHushed then
			stopTalking(resident)
		end
		offer(resident)
	end
end

local function step()
	local now, quiet = workspace:GetServerTimeNow(), isQuiet()
	for _, resident in residents do
		hush(resident, quiet)
		if resident.person.Greets and not quiet and not resident.isMoving then
			greet(resident, now)
		end
		if resident.person.Walks and not resident.isMoving then
			walk(resident, now)
		end
	end
end

local function spotOf(name: string): BasePart?
	for _, spot in CollectionService:GetTagged(MapTags.ResidentSpot) do
		if spot:GetAttribute("Who") == name then
			return spot
		end
	end
	return nil
end

-- Goes to a place in a straight line. Clients draw it, as for those who always walk.
local function stepTo(resident: Resident, goal: Vector3): number
	local from = resident.root.Position * FLAT + resident.spot.Position * Vector3.yAxis
	local seconds = ((goal - from) * FLAT).Magnitude / ResidentConfig.RiseSpeed
	local model = resident.model
	model:SetAttribute("WalkFrom", from)
	model:SetAttribute("WalkTo", goal * FLAT + from * Vector3.yAxis)
	model:SetAttribute("WalkSeconds", seconds)
	model:SetAttribute("WalkAt", workspace:GetServerTimeNow())
	model:SetAttribute("Moving", true)
	return seconds
end

local THERE = 0.1 -- studs: they have come back to exactly their place

local function nextErrand(name: string): number
	return (errands[name] or 0) % #ResidentConfig.People[name].Errands + 1
end

-- `from`: where they come from, a few steps away. Without it they are simply there.
local function appear(name: string, from: Vector3?)
	local spot = spotOf(name)
	local person = ResidentConfig.People[name]
	if not spot or residents[name] then
		return
	end
	if from and ((from - spot.Position) * FLAT).Magnitude < THERE then
		from = nil
	end
	local model = Cast.build(name, person.Paint, spot.CFrame)
	model:SetAttribute("Style", name)
	model:SetAttribute("BubblePart", "Head")
	if not from then
		model:SetAttribute("Seat", spot:GetAttribute("Seat"))
		model:SetAttribute("Errand", nextErrand(name)) -- so that clients can have its words ready
	end
	model.Parent = workspace
	local now = workspace:GetServerTimeNow()
	local resident: Resident = {
		name = name,
		person = person,
		model = model,
		root = model.PrimaryPart :: BasePart,
		spot = spot,
		topics = Residents.topics(person, NightService.number()),
		next = asked[name] or 1,
		answer = nil,
		isMoving = from ~= nil,
		isHushed = false,
		gone = {},
		greetedAt = {},
		way = nil,
		stop = 1,
		stands = { from = now, till = now + (if person.Walks then person.Walks.Seconds[1] else 0) },
	}
	residents[name] = resident
	InteractionService.attach(resident.root, {
		Kind = KIND,
		ActionText = resident.topics[resident.next].Ask,
		ObjectText = person.Called,
		Enabled = from == nil,
		Range = ResidentConfig.Range,
		HandsFree = true,
	})
	if from then
		put(resident, CFrame.lookAt(from, spot.Position * FLAT + from * Vector3.yAxis))
		local seconds = stepTo(resident, spot.Position)
		task.delay(seconds, function()
			if residents[name] == resident then
				put(resident, spot.CFrame)
				model:SetAttribute("Moving", nil)
				model:SetAttribute("WalkAt", nil)
				model:SetAttribute("Seat", spot:GetAttribute("Seat"))
				resident.isMoving = false
				offer(resident)
			end
		end)
	end
	CollectionService:AddTag(model, RuntimeTags.Resident) -- last: clients read all of the above
end

local function leave(name: string)
	local resident = residents[name]
	if resident then
		residents[name] = nil
		stopTalking(resident)
		resident.model:Destroy()
	end
end

---------------------------------------------------------------- going to the counter

-- Tonight's regulars, in the order in which they come to the counter.
function ResidentService.tonight(): { string }
	return tonight
end

-- Whether they are at their place and could go now. Nobody gets up while they talk, or are hushed.
function ResidentService.isReady(name: string): boolean
	local resident = residents[name]
	return resident ~= nil and not (resident.answer or resident.isHushed or resident.isMoving)
end

-- Who they are, and what they want this time: a number in Errands. The next time it is something else.
function ResidentService.errand(name: string): (any, number)
	local errand = nextErrand(name)
	errands[name] = (errands[name] or 0) + 1
	return ResidentConfig.People[name], errand
end

--[[
	They leave their place, and stop being a resident. Yields while somebody gets off their stool. Returns where
	their feet are then, and where to go when they come back, or nil if they are not here.
]]
function ResidentService.sendOut(name: string): (CFrame?, Vector3?)
	local resident = residents[name]
	if not resident then
		return nil, nil
	end
	local home = resident.spot.Position
	resident.isMoving = true
	stopTalking(resident)
	offer(resident)
	local height = resident.spot.Position * Vector3.yAxis
	local feet = resident.root.CFrame.Rotation + resident.root.Position * FLAT + height
	if resident.model:GetAttribute("Seat") then
		local first = resident.person.Way[1]
		local beside = Vector3.new(first[1], height.Y, first[2])
		resident.model:SetAttribute("Seat", nil)
		task.wait(stepTo(resident, beside))
		home = beside
		feet = CFrame.lookAt(beside, beside + (beside - resident.spot.Position) * FLAT)
	end
	asked[name] = resident.next
	leave(name)
	return feet, home
end

-- Where their place is.
function ResidentService.placeOf(name: string): Vector3
	return (spotOf(name) :: BasePart).Position
end

-- Whether this place belongs to somebody who is here tonight, at home or on an errand.
function ResidentService.ownsPlace(position: Vector3): boolean
	for _, spot in CollectionService:GetTagged(MapTags.ResidentSpot) do
		local who = spot:GetAttribute("Who")
		if residents[who] or table.find(tonight, who) then
			if ((spot.Position - position) * FLAT).Magnitude < SAME_PLACE then
				return true
			end
		end
	end
	return false
end

-- They are a few steps from their place again, at `from`.
function ResidentService.comeBack(name: string, from: Vector3)
	local spot = spotOf(name)
	if isShift and spot then
		appear(name, from * FLAT + spot.Position * Vector3.yAxis)
	end
end

---------------------------------------------------------------- what can happen to them. See ImpostorService

-- They are not here for the next nights.
function ResidentService.stayAway(name: string, nights: number)
	away[name] = math.max(away[name] or 0, nights)
end

-- Where their feet are, while they are at their place.
function ResidentService.feetOf(name: string): Vector3?
	local resident = residents[name]
	return if resident then resident.root.Position * FLAT + resident.spot.Position * Vector3.yAxis else nil
end

-- Their place is empty from now on.
function ResidentService.vanish(name: string)
	leave(name)
end

-- The nearest of them who is at their place, within `range` studs.
function ResidentService.nearest(position: Vector3, range: number): string?
	local best, nearest = range, nil
	for name, resident in residents do
		local distance = (resident.root.Position - position).Magnitude
		if distance <= best then
			best, nearest = distance, name
		end
	end
	return nearest
end

-- For the test menu: exactly these are here now. "Everyone" is more than the game ever shows at once.
function ResidentService.show(who: string)
	if SharedState.get("State") ~= "Shift" then
		return
	end
	for name in table.clone(residents) do
		leave(name)
	end
	if who == "Everyone" then
		for name in ResidentConfig.People do
			appear(name)
		end
	elseif ResidentConfig.People[who] then
		appear(who)
	end
end

function ResidentService.start()
	InteractionService.register(KIND, { states = { Shift = true }, action = onTalk })
	Players.PlayerRemoving:Connect(function(player)
		for _, resident in residents do
			resident.gone[player], resident.greetedAt[player] = nil, nil
		end
	end)
	ShiftService.onShift(function(cleanup)
		isShift = true
		table.clear(asked)
		local absent = Impostors.passNight(away)
		tonight = Residents.tonight(ResidentConfig, NightService.number(), math.random, absent)
		for _, name in tonight do
			appear(name)
		end
		cleanup:add(function()
			isShift = false
			tonight = {}
			for name in table.clone(residents) do
				leave(name)
			end
		end)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(STEP_SECONDS)
				step()
			end
		end))
	end)
end

return ResidentService
