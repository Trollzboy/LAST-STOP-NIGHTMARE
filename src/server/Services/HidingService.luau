--[[
	Lockers and other places to hide. One person fits in each. A hidden player cannot be seen, and cannot
	do anything but get out. The player's Hiding attribute is the label of the place.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Requests = require(Server.Requests)
local Attendant = require(Server.Entities.Attendant)
local Creature = require(Server.Entities.Creature)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)

local BELOW_FLOOR = Vector3.new(0, -14, 0) -- out of everyone's sight; the player looks out from the spot

local HidingService = {}

type Stay = { spot: BasePart, root: BasePart, cameFrom: CFrame, destroying: RBXScriptConnection? }
local stays: { [Player]: Stay } = {}

local function getOut(player: Player)
	local stay = stays[player]
	if not stay then
		return
	end
	stays[player] = nil
	stay.destroying:Disconnect()
	player:SetAttribute("Hiding", nil)
	InteractionService.update(stay.spot, { Enabled = true })
	if stay.root.Parent then
		stay.root.Parent:PivotTo(stay.cameFrom)
		stay.root.Anchored = false
	end
end

local function hide(player: Player, spot: BasePart)
	if Attendant.isWatching(player) or Creature.isWatching(player) then
		Notify.player(player, "It can see you. Run!", "Bad")
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or stays[player] then
		return
	end
	local stay: Stay = { spot = spot, root = root, cameFrom = root.CFrame, destroying = nil }
	stays[player] = stay
	InteractionService.update(spot, { Enabled = false })
	player:SetAttribute("Hiding", spot:GetAttribute("Label"))
	root.Anchored = true
	root.Parent:PivotTo(CFrame.new(spot.Position + BELOW_FLOOR))
	stay.destroying = root.Destroying:Once(function()
		getOut(player)
	end)
end

function HidingService.start()
	InteractionService.register("HidingSpot", { states = { Shift = true }, action = hide })
	for _, spot in CollectionService:GetTagged(MapTags.HidingSpot) do
		InteractionService.attach(spot, {
			Kind = "HidingSpot",
			ActionText = "Hide",
			ObjectText = spot:GetAttribute("Label"),
			HoldSeconds = 0.3,
			Range = 8,
		})
	end
	Requests.listen(Net.Names.HideLeave, {}, getOut)
	Players.PlayerRemoving:Connect(getOut)
	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			for player in table.clone(stays) do
				getOut(player)
			end
		end)
	end)
end

return HidingService
