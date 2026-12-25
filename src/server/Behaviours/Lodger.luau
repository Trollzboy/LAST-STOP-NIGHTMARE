--[[
	Comes to the motel desk, asks for a room, stays there for a while, and leaves in the morning, which here is a few
	minutes later. Some ask for towels meanwhile. Tells and habits show at the desk as they do at the register.
	Whoever has a key has been let in: from then on nobody can report them.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local MotelConfig = require(Shared.Config.MotelConfig)
local MotelJob = require(Shared.Logic.MotelJob)
local Server = script.Parent.Parent
local Presence = require(Server.Presence)
local Routes = require(Server.Customers.Routes)
local AnomalyService = require(Server.Services.AnomalyService)
local MotelService = require(Server.Services.MotelService)
local ReportService = require(Server.Services.ReportService)
local Shopper = require(script.Parent.Shopper)

local TELL_SECONDS = 8 -- as at the register
local HABIT_SECONDS = 13
local ASK_SECONDS = 4 -- nothing else is said until everybody has read which room they want
local STEP_SECONDS = 0.2
local INDOORS = 14 -- studs from the desk
local ON_THE_WAY = 46 -- the same. Further away they are still on the paths of the map
local BESIDE_DOOR = 0.7 -- seconds until a door has swung out of their way

local Lodger = {}

-- From the office or the rooms. Not simply to the nearest path: that one is on the other side of the store's wall.
local function toRoad(customer)
	customer:walkTo(Routes.position(MotelConfig.Lot), true)
end

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

local function through(customer, number: number, isIn: boolean)
	local outside, inside = MotelService.places(number)
	MotelService.open(number)
	task.wait(BESIDE_DOOR)
	customer:glideTo(outside) -- first of all, so that they do not go through the frame
	if isIn then
		customer:glideTo(inside)
		task.wait(BESIDE_DOOR)
		MotelService.shut(number)
	end
end

-- In the room. Asks for towels, or not.
local function stay(customer, number: number)
	local seconds = between(MotelConfig.StaySeconds)
	local crew = MotelJob.crew(MotelConfig, Presence.activeCount())
	if math.random() < crew.Calls then
		task.wait(between(MotelConfig.CallAfter))
		local call = MotelService.call(number)
		local waited = 0
		while not call.isDone and waited < MotelConfig.CallSeconds do
			waited += task.wait(STEP_SECONDS)
		end
		if call.isDone then
			-- Half out of the dark, for as long as it takes to say thank you.
			customer.isAway = false
			through(customer, number, false)
			customer:say("Towels")
			task.wait(MotelConfig.StepsOut)
			through(customer, number, true)
			customer.isAway = true
		else
			MotelService.hangUp(number)
		end
	end
	task.wait(seconds)
end

function Lodger.run(customer)
	local visit = MotelService.reserve(customer)
	if not visit then
		return
	end
	customer.visit:add(function()
		MotelService.leaveDesk(visit)
	end)
	customer.fullPatience *= MotelJob.crew(MotelConfig, Presence.activeCount()).Patience
	customer.patience = customer.fullPatience

	local home = Routes.randomSpawn()
	customer:appear(home)
	ReportService.offer(customer)
	customer:travel(MotelConfig.Lot)
	customer:follow(MotelConfig.ToDesk)
	customer:halt()
	local at, look = customer:position(), MotelConfig.Desk
	local gap = Vector3.new(look[1] - at.X, 0, look[2] - at.Z)
	customer:face(if customer.tell == "FacesAway" then at - gap else at + gap)

	MotelService.ask(visit)
	customer:say(if visit.wish then "RoomAsk" else "RoomAny", { room = MotelConfig.Words[visit.wish] })
	local talk = if customer.tell == "KnowsName"
		then customer:chatter(AnomalyConfig.KnowingLines, TELL_SECONDS, MotelService.staffName)
		elseif customer.habit then customer:chatter(customer.habit.Lines, HABIT_SECONDS)
		else nil
	local since = os.clock()
	local hasKey = customer:waitFor(
		function()
			return visit.room ~= nil
		end,
		nil,
		function()
			if talk and os.clock() - since > ASK_SECONDS then
				talk()
			end
		end
	)
	local number = visit.room
	if not hasKey or not number then
		customer:say("WalkOut")
		AnomalyService.decide(customer, "Ignore", nil, 0)
		customer.visit:clean()
		customer:follow(MotelConfig.ToDesk, true)
		toRoad(customer)
		customer:travel(home)
		return
	end

	local isOut = false
	local function checkOut()
		if not isOut then -- only once: the next guest may have this room before they are gone
			isOut = true
			MotelService.vacate(number)
		end
	end
	customer.cleanup:add(checkOut)
	customer.visit:clean()
	customer:say("Thanks")
	customer:follow(MotelConfig.ToWalk)
	local outside = MotelService.places(number)
	customer:walkTo(Vector3.new(outside.X, 0, MotelConfig.WalkZ), true)
	customer:walkTo(outside)
	customer:face(outside - Vector3.zAxis * 9)
	through(customer, number, true)
	customer.isAway = true
	stay(customer, number)

	customer.isAway = false
	through(customer, number, false)
	customer:letGo()
	customer:say("RoomOut")
	checkOut()
	customer:walkTo(Vector3.new(outside.X, 0, MotelConfig.WalkZ), true)
	customer:follow({ MotelConfig.ToWalk[#MotelConfig.ToWalk] }) -- to the end of the walk, not between its posts
	toRoad(customer)
	customer:travel(home)
end

-- Reported at the desk, or on the way to it.
function Lodger.dismissed(customer, player: Player)
	Shopper.dismissed(customer, player, function()
		local desk = MotelConfig.Desk
		local gap = customer:position() - Vector3.new(desk[1], 0, desk[2])
		local far = Vector3.new(gap.X, 0, gap.Z).Magnitude
		if far < INDOORS then
			customer:follow(MotelConfig.ToDesk, true)
		end
		if far < ON_THE_WAY then
			toRoad(customer)
		end
	end)
end

return Lodger
