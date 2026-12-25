--[[
	Comes in, sits down at the coffee counter, says what they want, eats and drinks, and leaves. Tells and habits show
	here as they do at the register: one that faces away sits with its back to the counter. See AnomalyConfig.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local CoffeeConfig = require(Shared.Config.CoffeeConfig)
local CoffeeJob = require(Shared.Logic.CoffeeJob)
local Server = script.Parent.Parent
local CoffeeThings = require(Server.Customers.CoffeeThings)
local Presence = require(Server.Presence)
local Routes = require(Server.Customers.Routes)
local AnomalyService = require(Server.Services.AnomalyService)
local CoffeeService = require(Server.Services.CoffeeService)
local ReportService = require(Server.Services.ReportService)
local Shopper = require(script.Parent.Shopper)

local TELL_SECONDS = 8 -- as at the register
local HABIT_SECONDS = 13
local ORDER_SECONDS = 4 -- nothing else is said until everybody has read what they want
local THANKS_SECONDS = 2
-- In their right hand. A level fist has its thumb, -Z, on top: so has the cup its rim.
local HOLD_CUP = CFrame.new(0, -0.32, -0.12) * CFrame.Angles(-math.pi / 2, 0, 0)
local AISLE = "QueueTail" -- where they leave the walkways of the map

local Diner = {}

local function enjoy(customer, seat)
	local stay = CoffeeConfig.StaySeconds
	local seconds = stay[1] + math.random() * (stay[2] - stay[1])
	task.wait(THANKS_SECONDS)
	local cup, pie = seat.things.Cup, seat.things.Pie
	local hand = customer.model:FindFirstChild("RightHand")
	if cup and hand then
		customer:act("Reach", cup.Position)
		task.wait(0.4)
		CoffeeThings.fix(hand, cup, HOLD_CUP)
		customer:busy("Sip")
	elseif pie then
		customer:busy("Eat", pie.Position)
	end
	if pie then
		task.wait(CoffeeConfig.PieSeconds)
		CoffeeThings.eat(pie)
		seconds -= CoffeeConfig.PieSeconds
		if not cup then
			customer:busy(nil)
		end
	end
	task.wait(math.max(seconds, 1))
	customer:busy(nil)
end

function Diner.run(customer)
	local seat = CoffeeService.reserve(customer)
	if not seat then
		return
	end
	customer.cleanup:add(function()
		CoffeeService.release(seat, customer)
	end)
	customer.fullPatience *= CoffeeJob.crew(CoffeeConfig, Presence.activeCount()).Patience
	customer.patience = customer.fullPatience

	local home = Routes.randomSpawn()
	customer:appear(home)
	ReportService.offer(customer)
	customer:travel(AISLE)
	local facesAway = customer.tell == "FacesAway"
	customer:sit(seat.stool, seat.height, if facesAway then -1 else 1)

	local wish = CoffeeJob.choose(CoffeeConfig, math.random)
	customer:say(wish.Line)
	local order = CoffeeService.order(seat, wish.Wants)
	customer.visit:add(function()
		CoffeeService.cancel(seat, customer)
	end)
	local talk = if customer.tell == "KnowsName"
		then customer:chatter(AnomalyConfig.KnowingLines, TELL_SECONDS, CoffeeService.staffName)
		elseif customer.habit then customer:chatter(customer.habit.Lines, HABIT_SECONDS)
		else nil
	local since = os.clock()
	local served = customer:waitFor(
		function()
			return order:isDone()
		end,
		nil,
		function()
			if talk and os.clock() - since > ORDER_SECONDS then
				talk()
			end
		end
	)
	if served then
		customer.visit:clean()
		customer:say("Thanks")
		enjoy(customer, seat)
	else
		customer:say("WalkOut")
		AnomalyService.decide(customer, "Ignore", nil, 0)
		customer.visit:clean()
	end
	customer:rise()
	CoffeeService.release(seat, customer)
	customer:travel(home)
end

-- Reported by a player while they came in or sat there.
function Diner.dismissed(customer, player: Player)
	customer:rise()
	Shopper.dismissed(customer, player)
end

return Diner
