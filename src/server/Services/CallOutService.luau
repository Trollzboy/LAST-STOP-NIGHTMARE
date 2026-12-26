--[[
	Quick messages between players, and marks on customers.
	A mark shows everyone which customer someone means. It says who made it, never whether they are right.
	Each player has one mark: making another moves it, and marking the same customer again removes it.
	While marked, a customer's body has the attribute MarkedBy.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local TeamConfig = require(Shared.Config.TeamConfig)
local Net = require(Shared.Net)
local Requests = require(script.Parent.Parent.Requests)
local CCTVService = require(script.Parent.CCTVService)
local CustomerService = require(script.Parent.CustomerService)
local ResidentService = require(script.Parent.ResidentService)
local ShiftService = require(script.Parent.ShiftService)

local SHIFT_ONLY = { Shift = true }

local CallOutService = {}

local marks: { [Player]: any } = {} -- the customer each player has marked

local function refresh(customer: any)
	if not customer.model or not customer.model.Parent then
		return
	end
	local names = {}
	for player, marked in marks do
		if marked == customer then
			table.insert(names, player.DisplayName)
		end
	end
	table.sort(names)
	customer.model:SetAttribute("MarkedBy", if #names > 0 then table.concat(names, " and ") else nil)
end

local function unmark(player: Player)
	local customer = marks[player]
	if customer then
		marks[player] = nil
		refresh(customer)
	end
end

local function mark(player: Player, customer: any)
	if marks[player] == customer then
		return
	end
	unmark(player)
	marks[player] = customer
	refresh(customer)
	-- Gone as soon as someone has decided about them.
	customer.visit:add(function()
		if marks[player] == customer then
			unmark(player)
		end
	end)
end

local function onCallOut(player: Player, number: number)
	local callOut = TeamConfig.CallOuts[number]
	if not callOut then
		return
	end
	if callOut.Marks then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		-- Someone who is down or hiding can say it, but not point.
		local customer = root
			and Requests.isAble(player)
			and CustomerService.nearest(root.Position, TeamConfig.MarkRange)
		if customer then
			mark(player, customer)
		end
	end
	local name = nil
	if callOut.Names then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		name = root and ResidentService.nearest(root.Position, TeamConfig.MarkRange)
	end
	Net.remote(Net.Names.CalledOut):FireAllClients(player.UserId, number, name)
end

-- From the cameras, where the player taps the customer they mean.
local function onMark(player: Player, visitId: number)
	local customer = CCTVService.isWatching(player) and CustomerService.byVisit(visitId)
	if not customer then
		return
	elseif marks[player] == customer then
		unmark(player)
	else
		mark(player, customer)
	end
end

function CallOutService.start()
	-- Being down or hiding is exactly when someone needs to call out, so only the state is checked.
	Requests.listen(
		Net.Names.CallOut,
		{ args = { "number" }, states = SHIFT_ONLY, burst = 2, perSecond = 0.4 },
		onCallOut
	)
	Requests.listen(
		Net.Names.CameraMark,
		{ args = { "number" }, states = SHIFT_ONLY, needsAlive = true },
		onMark
	)
	Players.PlayerRemoving:Connect(unmark)
	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			table.clear(marks)
		end)
	end)
end

return CallOutService
