--[[
	Who is playing and who has stopped without leaving. A player who has not moved or used anything for a while
	gets the attribute Away. They are not waited for in the lobby, not paid, and do not make the night busier.
	Requests calls note(). Moving is noticed here.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local TeamConfig = require(Shared.Config.TeamConfig)
local PresenceLogic = require(Shared.Logic.Presence)

local CHECK_SECONDS = 1

local Presence = {}

local logic = PresenceLogic.new(TeamConfig.Away.AfterSeconds)
local here: { [Player]: { root: BasePart?, position: Vector3 } } = {}
local listeners: { (Player, boolean) -> () } = {}

-- Calls back when someone joins, leaves, goes away or returns, and whether they are still in the game.
function Presence.onChanged(listener: (Player, boolean) -> ())
	table.insert(listeners, listener)
end

local function announce(player: Player)
	for _, listener in listeners do
		listener(player, here[player] ~= nil)
	end
end

function Presence.isAway(player: Player): boolean
	return player:GetAttribute("Away") == true
end

-- How many players the night should be made for.
function Presence.activeCount(): number
	local count = 0
	for player in here do
		count += if Presence.isAway(player) then 0 else 1
	end
	return math.max(count, 1)
end

local function refresh(player: Player)
	local isAway = logic:isAway(player, os.clock())
	if isAway ~= Presence.isAway(player) then
		player:SetAttribute("Away", if isAway then true else nil)
		announce(player)
	end
end

-- They did something.
function Presence.note(player: Player)
	if here[player] then
		logic:note(player, os.clock())
		refresh(player)
	end
end

-- The game moved them, so it does not count as moving.
function Presence.settle(player: Player)
	if here[player] then
		here[player].root = nil
	end
end

local function check(player: Player)
	local entry = here[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		entry.root = nil
	elseif entry.root ~= root then
		entry.root, entry.position = root, root.Position
	elseif (root.Position - entry.position).Magnitude >= TeamConfig.Away.MovedStuds then
		entry.position = root.Position
		logic:note(player, os.clock())
	end
	refresh(player)
end

local function add(player: Player)
	if not here[player] then
		here[player] = { root = nil, position = Vector3.zero }
		logic:note(player, os.clock())
		announce(player)
	end
end

function Presence.start()
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		here[player] = nil
		logic:forget(player)
		announce(player)
	end)
	for _, player in Players:GetPlayers() do
		add(player)
	end
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for player in table.clone(here) do
				check(player)
			end
		end
	end)
end

return Presence
