--[[
	Refusing and reporting customers, from the register or by walking up to them.
	A report is two steps: the player picks someone, then says which Handbook rule they broke.
	The player only ever sends a rule number; whether it was right is decided here.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local Notify = require(script.Parent.Parent.Notify)
local Requests = require(script.Parent.Parent.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local RegisterService = require(script.Parent.RegisterService)

local SHIFT_ONLY = { Shift = true }

local ReportService = {}

local offered: { [BasePart]: any } = {} -- customers, by the part their prompt is on
local asking: { [Player]: any } = {} -- the customer each player is choosing a rule for

local function ask(player: Player, customer: any)
	asking[player] = customer
	Net.remote(Net.Names.ReportView):FireClient(player, true)
end

local function stopAsking(player: Player)
	if asking[player] then
		asking[player] = nil
		Net.remote(Net.Names.ReportView):FireClient(player, false)
	end
end

local function decide(player: Player, customer: any, action: "Refuse" | "Report", rule: string?)
	local outcome = AnomalyService.decide(customer, action, rule, 0, player)
	if not outcome then
		return
	end
	Notify.cue(if outcome == "Reported" or outcome == "Refused" then "ReportRight" else "ReportWrong")
	customer.dismiss(player)
end

-- Lets players walk up to this customer and report them, until their visit is settled. `called`: their name, if
-- everybody knows it.
function ReportService.offer(customer: any, called: string?)
	local part = customer.model:FindFirstChild("HumanoidRootPart")
	offered[part] = customer
	InteractionService.attach(part, {
		Kind = "Customer",
		ActionText = "Report",
		ObjectText = called or "Customer",
		HoldSeconds = 0.5,
		Range = 8,
		SecondKey = true,
	})
	customer.visit:add(function()
		offered[part] = nil
		InteractionService.detach(part)
		for player, other in table.clone(asking) do
			if other == customer then
				stopAsking(player)
			end
		end
	end)
end

function ReportService.start()
	InteractionService.register("Customer", {
		states = SHIFT_ONLY,
		action = function(player, part)
			if offered[part] then
				ask(player, offered[part])
			end
		end,
	})

	InteractionService.register("Handbook", {
		states = SHIFT_ONLY,
		action = function(player)
			Net.remote(Net.Names.HandbookOpen):FireClient(player)
		end,
	})
	for _, part in CollectionService:GetTagged(MapTags.Handbook) do
		InteractionService.attach(part, {
			Kind = "Handbook",
			ActionText = "Read",
			ObjectText = "Employee Handbook",
			Range = 6,
		})
	end

	local button = { states = SHIFT_ONLY, needsAlive = true }
	Requests.listen(Net.Names.RegisterRefuse, button, function(player)
		local customer = RegisterService.customerOf(player)
		if customer then
			decide(player, customer, "Refuse")
		end
	end)
	Requests.listen(Net.Names.RegisterReport, button, function(player)
		local customer = RegisterService.customerOf(player)
		if customer then
			ask(player, customer)
		end
	end)
	Requests.listen(Net.Names.ReportSubmit, { args = { "number" } }, function(player, number)
		local customer = asking[player]
		local rule = number <= NightService.current().Rules and AnomalyConfig.Rules[number]
		stopAsking(player)
		if customer and rule and Requests.isAble(player) then
			decide(player, customer, "Report", rule.Id)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		asking[player] = nil
	end)
end

return ReportService
