--[[
	Cars that break down (Behaviours/Breakdown): the parts on the bench, what players carry, and the work on the car.

	What clients need to see is on the parts, and they only read it:
	  PartsBench   Part: what lies there
	  a car        Fault: what is wrong, from the start, because it can be seen
	  RepairUse    on the car, where the hands go. Wants: the part it needs, once somebody has looked
	  a player     Part: what they carry
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local MotionConfig = require(Shared.Config.MotionConfig)
local RepairConfig = require(Shared.Config.RepairConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local RepairJob = require(Shared.Logic.RepairJob)
local Server = script.Parent.Parent
local RepairThings = require(Server.Customers.RepairThings)
local Hands = require(Server.Hands)
local Notify = require(Server.Notify)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)

local SHIFT_ONLY = { Shift = true }
local PART = "Part"
-- From the middle of a car at the height of its axles, which looks along -Z: under the hood, or its front left wheel.
local PLACES = {
	Battery = { at = CFrame.new(0, 1.1, -6), size = Vector3.new(3.6, 0.8, 2) },
	Oil = { at = CFrame.new(0, 1.1, -6), size = Vector3.new(3.6, 0.8, 2) },
	Tyre = { at = CFrame.new(-3, -0.3, -4.4), size = Vector3.new(0.8, 2, 2.2) },
}

local RepairService = {}

type Work = { customer: any, part: BasePart, job: any }
local works: { [BasePart]: Work } = {}
local held: { [Player]: { name: string, thing: BasePart } } = {}

---------------------------------------------------------------- in a player's hands

local function putAway(player: Player)
	local carried = held[player]
	if carried then
		held[player] = nil
		Hands.free(player, PART)
		player:SetAttribute(PART, nil)
		carried.thing:Destroy()
	end
end

local function onBench(player: Player, bench: BasePart)
	local name = bench:GetAttribute("Part")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if held[player] and held[player].name == name then
		putAway(player) -- back where it was
		return
	elseif not root then
		return
	end
	putAway(player)
	Hands.take(player, PART, function()
		putAway(player)
	end)
	local thing = RepairThings.make(name)
	local weld = Instance.new("Weld") -- devices lift it into the hands. See CarryController
	weld.C0 = MotionConfig.TrayPlace
	weld.Part0, weld.Part1 = root, thing
	weld.Parent = thing
	thing.Parent = character
	held[player] = { name = name, thing = thing }
	player:SetAttribute(PART, name)
	-- Respawning or leaving destroys the character, and what it carries.
	thing.Destroying:Once(function()
		if held[player] and held[player].thing == thing then
			putAway(player)
		end
	end)
end

---------------------------------------------------------------- the car

local function publish(work: Work)
	local job = work.job
	local isKnown = job.state == "Known"
	work.part:SetAttribute("Wants", if isKnown then job.fault.Needs else nil)
	InteractionService.update(work.part, {
		ActionText = if isKnown then job.fault.Work else "Look at it",
		ObjectText = if isKnown then job.fault.Found else "Broken car",
		HoldSeconds = if isKnown then RepairConfig.FitSeconds else RepairConfig.LookSeconds,
		Enabled = job.state ~= "Fixed",
	})
end

local function onCar(player: Player, part: BasePart)
	local work = works[part]
	if not work then
		return
	end
	local job, carried = work.job, held[player]
	if job:look() then
		Notify.player(player, `{job.fault.Found}. The parts are in front of the store`, "Info")
		publish(work)
	elseif job:fit(carried and carried.name) then
		putAway(player)
		publish(work)
		local price = job:settle()
		if price then
			EconomyService.closeVisit(work.customer, "Repaired", price, player)
		end
	elseif job.state == "Known" then
		Notify.player(
			player,
			`It needs {RepairConfig.Parts[job.fault.Needs].One}, from the bench in front of the store`,
			"Info"
		)
	end
end

-- The car stands still, and the driver has said what is wrong. Returns the job.
function RepairService.request(customer: any, model: Model, fault: string): any
	local place = PLACES[fault]
	local part = Instance.new("Part")
	part.Name = "RepairUse"
	part.Size, part.CFrame = place.size, model:GetPivot() * place.at
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Transparency, part.CastShadow = 1, false
	part.Parent = model
	local work: Work = { customer = customer, part = part, job = RepairJob.new(RepairConfig, fault) }
	works[part] = work
	InteractionService.attach(part, { Kind = "Repair", Range = RepairConfig.Range })
	CollectionService:AddTag(part, RuntimeTags.Repair)
	publish(work)
	return work.job
end

-- Nobody can work on it any more: it is repaired, or the driver has given up. Safe to call twice.
function RepairService.release(customer: any)
	for part, work in works do
		if work.customer == customer then
			works[part] = nil
			part:Destroy()
		end
	end
end

function RepairService.start()
	InteractionService.register("PartsBench", { states = SHIFT_ONLY, action = onBench })
	InteractionService.register("Repair", { states = SHIFT_ONLY, action = onCar })
	for _, bench in CollectionService:GetTagged(MapTags.PartsBench) do
		InteractionService.attach(bench, {
			Kind = "PartsBench",
			ActionText = "Take it",
			ObjectText = `Car parts: {RepairConfig.Parts[bench:GetAttribute("Part")].Name}`,
			HoldSeconds = 0.4,
			Range = RepairConfig.BenchRange,
		})
	end
	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			for player in table.clone(held) do
				putAway(player)
			end
		end)
	end)
end

return RepairService
