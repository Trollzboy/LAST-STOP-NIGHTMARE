--[[
	The people of the motel and the coffee counter. They come and go with the shift, stand or sit at their place
	in the map (tag ResidentSpot), and answer when somebody talks to them. See ResidentConfig.

	Nothing here counts for the game: no pay, no goals, no threat. They fall silent while the Attendant is about
	and while the power is off, so that nobody misses a warning because of them.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Residents = require(Shared.Logic.Residents)
local SharedState = require(Shared.SharedState)
local Requests = require(script.Parent.Parent.Requests)
local Cast = require(script.Parent.Parent.Residents.Cast)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local STEP_SECONDS = 0.2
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
	gone: { [Player]: boolean }, -- see Residents.comesBack
	greetedAt: { [Player]: number },
	-- Those who walk: what they are doing, and since when
	way: { from: CFrame, to: CFrame, at: number, seconds: number }?,
	stop: number, -- where they are: a number in _stops, or on the way to it
	stands: { from: number, till: number },
}
local residents: { [string]: Resident } = {}

---------------------------------------------------------------- talking

local function offer(resident: Resident)
	InteractionService.update(resident.root, {
		ActionText = resident.topics[resident.next].Ask,
		Enabled = resident.answer == nil and not resident.isHushed,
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
		if resident.root == part and not resident.answer and not resident.isHushed then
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
	return SharedState.get("Danger") ~= nil or SharedState.get("Power") == false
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
		if resident.person.Greets and not quiet then
			greet(resident, now)
		end
		if resident.person.Walks then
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

local function appear(name: string)
	local spot = spotOf(name)
	local person = ResidentConfig.People[name]
	if not spot or residents[name] then
		return
	end
	local model = Cast.build(name, person.Paint, spot.CFrame)
	model:SetAttribute("Style", name)
	model:SetAttribute("BubblePart", "Head")
	model:SetAttribute("Seat", spot:GetAttribute("Seat"))
	model.Parent = workspace
	local now = workspace:GetServerTimeNow()
	local resident: Resident = {
		name = name,
		person = person,
		model = model,
		root = model.PrimaryPart :: BasePart,
		spot = spot,
		topics = Residents.topics(person, NightService.number()),
		next = 1,
		answer = nil,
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
		ActionText = resident.topics[1].Ask,
		ObjectText = person.Called,
		Range = ResidentConfig.Range,
		HandsFree = true,
	})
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
		for _, name in Residents.tonight(ResidentConfig, NightService.number(), math.random) do
			appear(name)
		end
		cleanup:add(function()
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
