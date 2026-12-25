--[[
	The three ghosts: when each of them comes, where they stand, and how they move while nobody looks. What they do
	next is in Logic/GhostBrain, what they know in server/Ghosts/Watch, and every number in GhostConfig.

	They change nothing about the work: nobody is hurt, paid or graded because of them. They are gone at once when the
	Attendant comes, so that nobody can take one for the other.

	  LateCheckout   comes when it rains
	  Vacancy        follows whoever read the guest book of the motel, or knocked on Room 14
	  BayThree       comes when the power goes out
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GhostConfig = require(Shared.Config.GhostConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Clock = require(Shared.Logic.Clock)
local GhostBrain = require(Shared.Logic.GhostBrain)
local Weather = require(Shared.Logic.Weather)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local HuntMap = require(Server.Entities.HuntMap)
local Watch = require(Server.Ghosts.Watch)
local Notify = require(Server.Notify)
local Cast = require(Server.Residents.Cast)
local TestMode = require(Server.TestMode)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local FLAT = Vector3.new(1, 0, 1)
local ROUTE_AGAIN = 2 -- seconds. The player it walks to moves too
local STEP_STUDS = 2 -- between two points of the way somebody went
local HIGHEST_GROUND = 1.5
local LONGEST_TRAIL = 60
local LOOK_AGAIN = 1 -- seconds, when there is no place for it now
local TRIES = 8 -- spots looked at each time
local BOOK = "14: Hale. A page earlier it was somebody else's. Her name is scratched out."
local KNOCK = "Nobody answers. Bedsprings creak."
local ANSWERS = 2.2 -- seconds

local GhostService = {}

type Ghost = {
	name: string,
	kind: any,
	model: Model,
	root: BasePart,
	brain: any,
	feet: CFrame,
	way: { Vector3 },
	wayAt: number,
	spot: BasePart?,
	mark: number, -- Vacancy: the number of the point of the trail she stands at
	thinksAt: number,
	thoughtAt: number,
	isForced: boolean, -- by the test menu: it needs no reason to be here
	leavesAt: number?,
}
type Plan = { nextAt: number?, visits: number } -- nextAt is nil while there is no reason for it to come

local ghosts: { Ghost } = {}
local plans: { [string]: Plan } = {}
local forced: { [string]: boolean } = {}

-- Vacancy
local waking: { player: Player, till: number }? = nil
local wakes, restsTill = 0, 0
local trail: { { at: Vector3, n: number } } = {}
local trailCount = 0
local indoorsSince: number? = nil

local switched: { [Player]: { number } } = {} -- when they used their flashlight

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function flatGap(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

---------------------------------------------------------------- the bodies

-- Which way it looks from `at`: to the player, or sideways to them.
local function turned(kind: any, at: Vector3, player: Vector3?): CFrame
	if not player or flatGap(at, player) < 0.1 then
		return CFrame.new(at)
	end
	local toward = CFrame.lookAt(at, Vector3.new(player.X, at.Y, player.Z))
	return if kind.Faces == "Aside" then toward * CFrame.Angles(0, math.pi / 2, 0) else toward
end

local function put(ghost: Ghost, feet: CFrame)
	ghost.feet = feet
	ghost.root.CFrame = Cast.rootAt(ghost.model, feet)
	ghost.model:SetAttribute("At", feet)
end

local function setMoving(ghost: Ghost, isMoving: boolean)
	ghost.model:SetAttribute("Moving", if isMoving then true else nil)
end

local function countOf(name: string?): number
	local count = 0
	for _, ghost in ghosts do
		if not ghost.leavesAt and (name == nil or ghost.name == name) then
			count += 1
		end
	end
	return count
end

local function appear(name: string, feet: CFrame, spot: BasePart?): Ghost
	local kind, now = GhostConfig.Kinds[name], workspace:GetServerTimeNow()
	local model = Cast.build(name, kind.Paint, feet)
	model:SetAttribute("Style", name)
	model:SetAttribute("At", feet)
	model:SetAttribute("Follows", if name == "Vacancy" and waking then waking.player.UserId else nil)
	model.Parent = workspace
	local ghost: Ghost = {
		name = name,
		kind = kind,
		model = model,
		root = model.PrimaryPart :: BasePart,
		brain = GhostBrain.new(GhostConfig, name, math.random),
		feet = feet,
		way = {},
		wayAt = 0,
		spot = spot,
		mark = 0,
		thinksAt = 0,
		thoughtAt = now,
		isForced = forced[name] == true,
		leavesAt = nil,
	}
	forced[name] = nil
	ghost.brain:arrived()
	table.insert(ghosts, ghost)
	CollectionService:AddTag(model, RuntimeTags.Ghost) -- last: clients read all of the above
	return ghost
end

--[[
	Clients fade it out; the body is taken away a little later. `from` is where the nearest player is: it backs away
	from them.
]]
local function leave(ghost: Ghost, how: string, from: Vector3?)
	if ghost.leavesAt then
		return
	end
	local now, plan = workspace:GetServerTimeNow(), plans[ghost.name]
	ghost.leavesAt = now
	local model, at = ghost.model, ghost.feet.Position
	local gap = if from then (at - from) * FLAT else Vector3.zero
	setMoving(ghost, false)
	model:SetAttribute("Lit", if how == "Back" then model:GetAttribute("Lit") else nil)
	model:SetAttribute("LeavesTo", if gap.Magnitude > 0.1 then gap.Unit else -ghost.feet.LookVector)
	model:SetAttribute("LeavesAt", now)
	model:SetAttribute("Leaves", how)
	if plan then
		plan.nextAt = now + between(ghost.kind.Again)
	end
end

local function remove(ghost: Ghost)
	local index = table.find(ghosts, ghost)
	if index then
		table.remove(ghosts, index)
	end
	ghost.model:Destroy()
end

local function leaveAll(how: string)
	for _, ghost in ghosts do
		leave(ghost, how)
	end
end

---------------------------------------------------------------- walking

-- Takes it along its way for so many studs. Returns whether it has got to the end.
local function advance(ghost: Ghost, studs: number): boolean
	local at = ghost.feet.Position
	while ghost.way[1] and studs > 0 do
		local goal = ghost.way[1]
		local gap = (goal - at) * FLAT
		if gap.Magnitude <= studs then
			studs -= gap.Magnitude
			at = Vector3.new(goal.X, at.Y, goal.Z)
			table.remove(ghost.way, 1)
		else
			at += gap.Unit * studs
			studs = 0
		end
		if gap.Magnitude > 0.05 then
			ghost.feet = CFrame.lookAt(at, at + gap)
		end
	end
	local floor = HuntMap.floor(at + Vector3.new(0, 3, 0))
	put(ghost, ghost.feet.Rotation + Vector3.new(at.X, floor.Y, at.Z))
	return ghost.way[1] == nil
end

local function spotsOf(name: string): { BasePart }
	local list = {}
	for _, part in CollectionService:GetTagged(MapTags.GhostSpot) do
		if part:GetAttribute("Who") == name then
			table.insert(list, part)
		end
	end
	return list
end

-- The next pillar for the mechanic: one of the nearest, but not where he was, and not on top of anybody.
local function nextPillar(ghost: Ghost, eyes: { Watch.Eye }): BasePart?
	local list = {}
	for _, spot in spotsOf(ghost.name) do
		local near = Watch.nearest(spot.Position, eyes)
		if spot ~= ghost.spot and near > ghost.kind.StopsAt and not Watch.isInTheWay(spot.Position) then
			table.insert(list, { spot = spot, gap = flatGap(spot.Position, ghost.feet.Position) })
		end
	end
	table.sort(list, function(a, b)
		return a.gap < b.gap
	end)
	local pick = list[math.random(math.max(1, math.min(3, #list)))]
	return pick and pick.spot
end

--[[
	Where it goes now, by kind. Returns nil if there is nowhere to go.
	  LateCheckout   to the nearest player outside
	  Vacancy        along the way her player went, so she is always where they have been
	  BayThree       from pillar to pillar
]]
local function findWay(ghost: Ghost, eyes: { Watch.Eye }, now: number): boolean
	local at = ghost.feet.Position
	if ghost.name == "LateCheckout" then
		if now - ghost.wayAt > ROUTE_AGAIN or not ghost.way[1] then
			local best, goal = math.huge, nil
			for _, eye in eyes do
				if eye.player and eye.isOutside and flatGap(eye.at, at) < best then
					best, goal = flatGap(eye.at, at), eye.at
				end
			end
			ghost.way = if goal then HuntMap.route(at, goal) else {}
			ghost.wayAt = now
		end
	elseif ghost.name == "Vacancy" then
		local player = waking and waking.player
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		ghost.way = {}
		local goal = root and GhostBrain.behind(trail, root.Position, ghost.kind.Follows)
		if goal and goal.n > ghost.mark then
			for _, point in trail do
				if point.n > ghost.mark and point.n <= goal.n then
					table.insert(ghost.way, point.at)
				end
			end
			ghost.mark = goal.n
		end
	elseif not ghost.way[1] then
		local spot = nextPillar(ghost, eyes)
		if spot then
			ghost.spot = spot
			ghost.way = HuntMap.route(at, spot.Position)
		end
	end
	return ghost.way[1] ~= nil
end

local function walk(ghost: Ghost, eyes: { Watch.Eye }, dt: number, now: number)
	local isOnWay = ghost.way[1] ~= nil and ghost.name ~= "LateCheckout"
	if not isOnWay and not findWay(ghost, eyes, now) then
		setMoving(ghost, false)
		return
	end
	setMoving(ghost, true)
	if advance(ghost, ghost.kind.Speed * dt) then
		setMoving(ghost, false)
		ghost.brain:arrived()
		if ghost.name == "BayThree" and ghost.spot then
			put(ghost, CFrame.new(ghost.feet.Position) * ghost.spot.CFrame.Rotation)
		end
	end
end

---------------------------------------------------------------- what each of them needs to be here

local function rain(now: number): number
	local test = SharedState.get("TestWeather")
	local startedAt, length = SharedState.get("ShiftStartedAt"), SharedState.get("ShiftLength")
	if not startedAt or not length or test == "None" then
		return 0
	end
	if test then
		return Weather.at(test, 0, WeatherConfig.TestHour).Rain
	end
	local name, late = Weather.plan(NightService.number(), startedAt)
	local hour = Clock.hourAt(now - startedAt, length, ShiftConfig.StartHour, ShiftConfig.EndHour)
	return Weather.at(name, late, hour).Rain
end

-- Whether there is a reason for it to be here now.
local function isWanted(name: string, now: number): boolean
	local hasPower = SharedState.get("Power") ~= false
	if name == "LateCheckout" then
		return hasPower and rain(now) >= GhostConfig.Kinds.LateCheckout.Rain
	elseif name == "Vacancy" then
		return hasPower and waking ~= nil and indoorsSince == nil
	end
	return not hasPower
end

--[[
	Where it comes: nobody may see it happen, but somebody could see it by turning round. If there is no such place,
	one that nobody can see at all will do.
]]
local function findPlace(name: string, eyes: { Watch.Eye }): (CFrame?, BasePart?, number)
	local kind = GhostConfig.Kinds[name]
	local function fits(feet: Vector3): boolean
		local nearest = math.huge
		for _, eye in eyes do
			if eye.player then
				nearest = math.min(nearest, flatGap(eye.at, feet))
			end
		end
		return nearest >= kind.From[1]
			and nearest <= kind.From[2]
			and not Watch.isInTheWay(feet)
			and not Watch.isSeen(feet, eyes)
	end
	local player = waking and waking.player
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if name == "Vacancy" then
		local point = root and GhostBrain.behind(trail, root.Position, kind.Follows)
		if point and fits(point.at) then
			return turned(kind, point.at, root.Position), nil, point.n
		end
	end
	local spots, hidden = spotsOf(name), nil
	for _ = 1, math.min(TRIES, #spots) do
		local spot = table.remove(spots, math.random(#spots)) :: BasePart
		local feet = HuntMap.floor(spot.Position + Vector3.new(0, 3, 0))
		if fits(feet) then
			local _, eye = Watch.nearest(feet, eyes)
			local place = if kind.Pause
				then CFrame.new(feet) * spot.CFrame.Rotation
				else turned(kind, feet, eye and eye.at)
			if eye and Watch.isOpen(eye, feet) then
				return place, spot, 0
			end
			hidden = hidden or { place, spot }
		end
	end
	if hidden and name ~= "Vacancy" then
		return hidden[1], hidden[2], 0
	end
	return nil, nil, 0
end

local function invite(name: string, eyes: { Watch.Eye }, now: number)
	local plan, kind = plans[name], GhostConfig.Kinds[name]
	if not plan then
		return
	end
	if forced[name] then
		plan.nextAt = math.min(plan.nextAt or now, now)
	elseif plan.visits >= kind.Visits or not isWanted(name, now) then
		plan.nextAt = nil
		return
	end
	plan.nextAt = plan.nextAt or now + between(kind.First)
	if now < plan.nextAt :: number or countOf(name) > 0 or countOf() >= GhostConfig.Most then
		return
	end
	local feet, spot, mark = findPlace(name, eyes)
	if feet then
		plan.visits += 1
		appear(name, feet, spot).mark = mark
	else
		plan.nextAt = now + LOOK_AGAIN
	end
end

---------------------------------------------------------------- following somebody

local function forgetWay()
	trail, indoorsSince = {}, nil
end

-- Remembers where the player went who woke her. Only the way outside: she does not come in.
local function follow(now: number)
	local wake = waking
	if not wake then
		return
	end
	local root = wake.player.Character and wake.player.Character:FindFirstChild("HumanoidRootPart")
	if now > wake.till or wake.player.Parent == nil then
		waking = nil
		restsTill = now + GhostConfig.Kinds.Vacancy.RestsFor
		return
	elseif not root then
		return
	end
	if not Watch.isOutside(root.Position) then
		trail = {}
		indoorsSince = indoorsSince or now
		return
	end
	indoorsSince = nil
	local last = trail[#trail]
	if last and flatGap(last.at, root.Position) < STEP_STUDS then
		return
	elseif last and flatGap(last.at, root.Position) > 5 * STEP_STUDS then
		trail = {} -- put somewhere else
	end
	local at = HuntMap.floor(root.Position)
	if at.Y > HIGHEST_GROUND then
		return -- they climbed onto something. She walks past it
	end
	trailCount += 1
	table.insert(trail, { at = at, n = trailCount })
	if #trail > LONGEST_TRAIL then
		table.remove(trail, 1)
	end
end

local function wake(player: Player)
	local now, kind = workspace:GetServerTimeNow(), GhostConfig.Kinds.Vacancy
	local plan = plans.Vacancy
	if not plan or waking or wakes >= kind.Wakes or now < restsTill then
		return
	end
	wakes += 1
	waking = { player = player, till = now + kind.First[2] + kind.WakesFor }
	plan.nextAt = nil
	forgetWay()
end

---------------------------------------------------------------- the night

local function think(ghost: Ghost, eyes: { Watch.Eye }, now: number)
	local dt = math.min(now - ghost.thoughtAt, 0.5)
	ghost.thoughtAt = now
	local at = ghost.feet.Position
	local sense: any = Watch.sense(at, eyes)
	local _, nearest = Watch.nearest(at, eyes)
	local rule = ghost.kind.Restless
	sense.mustGo = Watch.isInTheWay(at)
	if not ghost.isForced then
		local isLost = ghost.name == "Vacancy"
			and indoorsSince ~= nil
			and now - indoorsSince < ghost.kind.LostAfter
		sense.isOver = not isWanted(ghost.name, now) and not isLost
	end
	if rule and nearest and nearest.player and sense.near < rule.Reach then
		local times = switched[nearest.player]
		sense.isRestless = times ~= nil and GhostBrain.isRestless(rule, times, now)
	end
	local model = ghost.model
	if (model:GetAttribute("Lit") == true) ~= sense.isLit then
		model:SetAttribute("Lit", if sense.isLit then true else nil)
	end
	local what, how = ghost.brain:step(sense, dt)
	if what == "Leave" then
		leave(ghost, how, nearest and nearest.at)
	elseif what == "Walk" then
		walk(ghost, eyes, dt, now)
	else
		setMoving(ghost, false)
		if not sense.isSeen and not ghost.kind.Pause and nearest then
			put(ghost, turned(ghost.kind, at, nearest.at))
		end
	end
	local tick = GhostConfig.Tick
	ghost.thinksAt = now + (if sense.near < tick.Near then tick.Fast else tick.Slow) - 0.02
end

local function step()
	local now = workspace:GetServerTimeNow()
	for i = #ghosts, 1, -1 do
		local ghost = ghosts[i]
		if ghost.leavesAt and now - ghost.leavesAt > GhostConfig.LeaveSeconds then
			remove(ghost)
		end
	end
	if SharedState.danger() ~= nil then
		leaveAll("Fade")
		table.clear(forced)
		return
	end
	if next(plans) == nil then
		return
	end
	follow(now)
	local eyes = Watch.eyes()
	for _, ghost in ghosts do
		if not ghost.leavesAt and now >= ghost.thinksAt then
			think(ghost, eyes, now)
		end
	end
	for name in plans do
		invite(name, eyes, now)
	end
end

-- For the test menu: this one comes now, whatever the night and the weather.
function GhostService.show(name: string, player: Player): boolean
	if not GhostConfig.Kinds[name] or SharedState.get("State") ~= "Shift" then
		return false
	end
	local now = workspace:GetServerTimeNow()
	plans[name] = plans[name] or { nextAt = nil, visits = 0 }
	if name == "Vacancy" then
		waking = { player = player, till = now + GhostConfig.Kinds.Vacancy.WakesFor }
	end
	for _, ghost in ghosts do
		if ghost.name ~= name then
			leave(ghost, "Fade")
		end
	end
	forced[name] = true
	return true
end

local function begin()
	table.clear(plans)
	table.clear(forced)
	waking, wakes, restsTill = nil, 0, 0
	forgetWay()
	if not TestMode.isCalm() then
		for _, name in GhostBrain.tonight(GhostConfig, NightService.number()) do
			plans[name] = { nextAt = nil, visits = 0 }
		end
	end
end

function GhostService.start()
	InteractionService.register("GuestBook", {
		states = { Shift = true },
		action = function(player)
			Notify.player(player, BOOK, "Info")
			wake(player)
		end,
	})
	InteractionService.register("Room14", {
		states = { Shift = true },
		action = function(player, door)
			door:SetAttribute("KnockedAt", workspace:GetServerTimeNow()) -- clients knock. See GhostController
			task.delay(ANSWERS, function()
				if player.Parent then
					Notify.player(player, KNOCK, "Info")
				end
			end)
			wake(player)
		end,
	})
	local function join(player: Player)
		player:GetAttributeChangedSignal("Flashlight"):Connect(function()
			local times = switched[player] or {}
			switched[player] = times
			table.insert(times, workspace:GetServerTimeNow())
			if #times > 12 then
				table.remove(times, 1)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		switched[player] = nil
	end)
	ShiftService.onShift(function(cleanup)
		begin()
		cleanup:add(function()
			for _, ghost in table.clone(ghosts) do
				remove(ghost)
			end
			table.clear(plans)
			waking = nil
		end)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(GhostConfig.Tick.Fast)
				step()
			end
		end))
	end)
end

return GhostService
