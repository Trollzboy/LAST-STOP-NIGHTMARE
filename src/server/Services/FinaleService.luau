--[[
	The end of the last story night. At 6 AM the power goes off once, and when it comes back the Attendant is at
	the counter with his time card. What the crew does with him decides the ending: see Logic/Story.
	The shift does not end until he has gone, or StoryConfig.Finale.LongestSeconds have passed.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cleanup = require(Shared.Cleanup)
local StoryConfig = require(Shared.Config.StoryConfig)
local Story = require(Shared.Logic.Story)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local Customer = require(Server.Customers.Customer)
local Attendant = require(Server.Entities.Attendant)
local Notify = require(Server.Notify)
local CustomerService = require(script.Parent.CustomerService)
local NightDirectorService = require(script.Parent.NightDirectorService)
local NightService = require(script.Parent.NightService)
local PowerService = require(script.Parent.PowerService)
local RegisterService = require(script.Parent.RegisterService)
local ReportService = require(script.Parent.ReportService)
local ShiftService = require(script.Parent.ShiftService)

local CONFIG = StoryConfig.Finale
local CHECK_SECONDS = 0.2
local LINE_SECONDS = 6 -- between the things he says while he waits
local LAST_WORDS_SECONDS = 3
local DARK_AFTER_SECONDS = 5 -- how long the lights are off for good before the ending is shown
local PERSON = table.freeze({ Patience = 90, WalkSpeed = 8, Lines = {} })

type Scene = {
	isOver: boolean,
	answer: string?, -- what the crew did: a Verdict action, or nil if they left him standing
	pages: number,
	clockedOut: boolean,
}

local FinaleService = {}

local scene: Scene? = nil

-- Stands him at the counter while it is dark.
local function bringIn(cleanup: any): any
	local customer = Customer.new("Attendant", PERSON)
	cleanup:add(function()
		customer.visit:clean()
		customer.cleanup:clean()
	end)
	customer:appear("QueueExit")
	Attendant.dress(customer.model)
	RegisterService.joinQueue(customer)
	customer.visit:add(function()
		RegisterService.leave(customer)
	end)
	customer:standAt(RegisterService.place(customer), RegisterService.position())
	ReportService.offer(customer)
	return customer
end

-- Waits for the crew to decide. Returns nil if nobody did.
local function ask(customer: any): string?
	local answer = nil
	customer.answer = function(action: string)
		answer = answer or action
	end
	local card = { id = "TimeCard", name = CONFIG.Item, price = 0 }
	RegisterService.present(customer, { card }, "Card", { title = CONFIG.Ask, button = CONFIG.Button })
	local talk = customer:recite(CONFIG.Lines, LINE_SECONDS)
	talk()
	customer:waitFor(function()
		return answer ~= nil
	end, function()
		return RegisterService.isBeingServed(customer)
	end, talk)
	customer.visit:clean()
	return answer
end

local function leave(customer: any, lastWords: { string })
	for _, line in lastWords do
		customer:speak(line)
		task.wait(LAST_WORDS_SECONDS)
	end
	customer:travel("Front")
end

local function play(current: Scene, cleanup: any)
	if not Attendant.isReady() then
		return -- without a body there is no scene, and the night simply ends
	end
	NightDirectorService.stopAll()
	PowerService.set(false)
	task.wait(CONFIG.DarkSeconds / 2)
	CustomerService.clear()
	local customer = bringIn(cleanup)
	task.wait(CONFIG.DarkSeconds / 2)
	PowerService.set(true)
	Notify.everyone(CONFIG.Notice, "Warning")

	current.answer = ask(customer)
	current.pages = Story.pagesFound(NightService.crew())
	if current.answer ~= "Serve" then
		leave(customer, { CONFIG.Refused })
	elseif not Story.knowsEnough(current.pages) then
		leave(customer, { CONFIG.Unknown })
	else
		current.clockedOut = true
		Attendant.free(customer.model)
		leave(customer, CONFIG.Thanks)
		PowerService.set(false)
		task.wait(DARK_AFTER_SECONDS)
	end
end

function FinaleService.start()
	ShiftService.holdWhile(function()
		if not scene or scene.isOver then
			return false
		end
		local dawn = SharedState.get("ShiftStartedAt") + SharedState.get("ShiftLength")
		return workspace:GetServerTimeNow() < dawn + CONFIG.LongestSeconds
	end)
	ShiftService.addToSummary("finale", function(summary)
		if not scene or summary.outcome ~= "Survived" then
			return nil
		end
		return { clockedOut = scene.clockedOut, answer = scene.answer, pages = scene.pages }
	end)
	ShiftService.onShift(function(cleanup)
		if not NightService.current().Finale then
			return
		end
		local current: Scene = { isOver = false, answer = nil, pages = 0, clockedOut = false }
		scene = current
		local props = Cleanup.new()
		cleanup:add(function()
			scene = nil
			props:clean()
		end)
		cleanup:add(task.spawn(function()
			while ShiftService.progress(workspace:GetServerTimeNow()) < 1 do
				task.wait(CHECK_SECONDS)
			end
			-- The scene going wrong must not keep the shift from ending.
			local ok, message = pcall(play, current, props)
			if not ok then
				warn(`[FinaleService] the last scene ended early because of an error: {message}`)
			end
			current.isOver = true
		end))
	end)
end

return FinaleService
