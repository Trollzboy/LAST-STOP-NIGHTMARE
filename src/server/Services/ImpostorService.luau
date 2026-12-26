--[[
	The false regulars, and what a wrong decision about a regular leads to. See ImpostorConfig.
	CustomerService brings them in, Behaviours/Shopper plays them. Here is who comes tonight, what is wrong with them,
	and what they do to the real one when they have been served.

	Who has been hurt or taken stays away for some nights. This server remembers it, and forgets it when it closes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ImpostorConfig = require(Shared.Config.ImpostorConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local Impostors = require(Shared.Logic.Impostors)
local Residents = require(Shared.Logic.Residents)
local Server = script.Parent.Parent
local Watch = require(Server.Ghosts.Watch)
local Notify = require(Server.Notify)
local TestMode = require(Server.TestMode)
local NightService = require(script.Parent.NightService)
local ResidentService = require(script.Parent.ResidentService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.25
local FLAT = Vector3.new(1, 0, 1)

local ImpostorService = {}

local visits: { Impostors.Visit } = {}
local came: { [string]: number } = {} -- how often each has been imitated since the server started
local names: { string } = {}
for name in ResidentConfig.People do
	table.insert(names, name)
end
local isShift = false
local record = { hurt = {}, taken = {} }

-- Tonight's, in the order in which they come.
function ImpostorService.tonight(): { Impostors.Visit }
	return visits
end

-- What is wrong with whoever comes as this person now. The next time it is something else.
function ImpostorService.fake(name: string): any
	local fake = Impostors.fake(ImpostorConfig, name, came[name] or 0)
	came[name] = (came[name] or 0) + 1
	return fake
end

-- What an impostor always is. `wrong` is for the results.
function ImpostorService.case(name: string, fake: any): any
	return {
		category = "Anomalous",
		tell = ImpostorConfig.Rule,
		wrong = `One was not {Residents.shortName(ResidentConfig.People[name])}. It {fake.Wrong}`,
	}
end

-- The real one was refused or reported.
function ImpostorService.hurt(name: string)
	ResidentService.stayAway(name, ImpostorConfig.Away.Hurt)
	table.insert(record.hurt, name)
end

local function take(name: string)
	ResidentService.stayAway(name, ImpostorConfig.Away.Taken)
	ResidentService.vanish(name)
	table.insert(record.taken, name)
	local tonight = record
	task.delay(ImpostorConfig.NoticeSeconds, function()
		if isShift and record == tonight then
			local short = Residents.shortName(ResidentConfig.People[name])
			Notify.everyone(`Nobody has seen {short} for a while`, "Bad")
		end
	end)
end

--[[
	It stands beside the real one now. Yields until both are gone, or until it gives up because somebody never stopped
	looking. Returns whether they are gone. `feet` returns where it stands.
]]
function ImpostorService.wait(name: string, feet: () -> Vector3): boolean
	local unseen, waited = 0, 0
	while waited < ImpostorConfig.StandsSeconds do
		local elapsed = task.wait(CHECK_SECONDS)
		waited += elapsed
		local real = ResidentService.feetOf(name)
		if not real then
			return false
		end
		local eyes = Watch.eyes()
		local isSeen = Watch.isSeen(real, eyes) or Watch.isSeen(feet(), eyes)
		unseen = if isSeen then 0 else unseen + elapsed
		if unseen >= ImpostorConfig.UnseenSeconds then
			take(name)
			return true
		end
	end
	return false
end

-- Where it goes to stand beside the real one, coming from `from`. nil if they are not at their place.
function ImpostorService.beside(name: string, from: Vector3): Vector3?
	local real = ResidentService.isReady(name) and ResidentService.feetOf(name)
	if not real then
		return nil
	end
	local gap = (from - real) * FLAT
	if gap.Magnitude <= ImpostorConfig.Beside then
		return from
	end
	return real + gap.Unit * ImpostorConfig.Beside
end

function ImpostorService.start()
	ShiftService.addToSummary("regulars", function()
		local function called(list: { string }): { string }
			local short = {}
			for i, name in list do
				short[i] = Residents.shortName(ResidentConfig.People[name])
			end
			return short
		end
		return { hurt = called(record.hurt), taken = called(record.taken) }
	end)
	ShiftService.onShift(function(cleanup)
		isShift = true
		record = { hurt = {}, taken = {} }
		visits = if TestMode.isCalm()
			then {}
			else Impostors.tonight(ImpostorConfig, NightService.number(), names, math.random)
		cleanup:add(function()
			isShift = false
			visits = {}
		end)
	end)
end

return ImpostorService
