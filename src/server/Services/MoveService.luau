--[[
	How fast each player may move. Their device asks for a pace and already shows it; here it is decided whether
	they may, and what everybody else sees. Attribute of the player: Pace, "Sprint" or "Crouch", nil for walking.

	A sprint costs breath, which is counted here as well. Nobody sprints with a box in their arms.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MoveConfig = require(Shared.Config.MoveConfig)
local Stamina = require(Shared.Logic.Stamina)
local Net = require(Shared.Net)
local Requests = require(script.Parent.Parent.Requests)

local CHECK_SECONDS = 0.2
local MOVING = 2 -- studs a second

local MoveService = {}

local breaths: { [Player]: any } = {}

local function paceOf(player: Player): string
	return player:GetAttribute("Pace") or "Walk"
end

local function mayMove(player: Player, pace: string): boolean
	if pace == "Walk" then
		return true
	elseif not Requests.isAble(player) then
		return false
	end
	local areHandsFull = player:GetAttribute("BoxCount") ~= nil or player:GetAttribute("Tray") ~= nil
	return pace ~= "Sprint" or (not areHandsFull and breaths[player]:canSprint())
end

local function set(player: Player, pace: string)
	if not mayMove(player, pace) then
		pace = "Walk"
	end
	player:SetAttribute("Pace", if pace == "Walk" then nil else pace)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = MoveConfig.Speeds[pace]
	end
end

local function isMoving(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local velocity = root and root.AssemblyLinearVelocity or Vector3.zero
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVING
end

function MoveService.start()
	local function join(player: Player)
		breaths[player] = Stamina.new(MoveConfig, MoveConfig.Slack)
		player.CharacterAdded:Connect(function()
			set(player, "Walk")
		end)
		for _, name in { "BoxCount", "Tray", "Downed", "Hiding" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				set(player, paceOf(player)) -- if it is still allowed
			end)
		end
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		breaths[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		join(player)
	end

	Requests.listen(
		Net.Names.Move,
		{ args = { "number" }, burst = 10, perSecond = 5 },
		function(player: Player, number: number)
			local pace = MoveConfig.Paces[number]
			if pace and breaths[player] then
				set(player, pace)
			end
		end
	)
	task.spawn(function()
		while true do
			local seconds = task.wait(CHECK_SECONDS)
			for player, breath in breaths do
				local isSprinting = paceOf(player) == "Sprint"
				local mayGoOn = breath:update(seconds, isSprinting and isMoving(player))
				if isSprinting and not mayGoOn and not breath:canSprint() then
					set(player, "Walk")
				end
			end
		end
	end)
end

return MoveService
