--[[
	Players who are caught: lying down, helped up by a teammate, waking in the backroom, or losing the shift.
	The rules are in Logic/CrewStatus. A player's Downed attribute is the server time they wake by themselves, and
	CaughtBy the Style of whoever caught them, if anybody did.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EntityConfig = require(Shared.Config.EntityConfig)
local CrewStatus = require(Shared.Logic.CrewStatus)
local Notify = require(script.Parent.Parent.Notify)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)
local SpawnService = require(script.Parent.SpawnService)
local TeamService = require(script.Parent.TeamService)

local CHECK_SECONDS = 0.2
local LYING_DROP = 2.3 -- how far the middle of the body drops when lying down

local CrewService = {}

local status = nil -- by UserId, so it still knows someone who leaves and comes back
local lying: { [Player]: { root: BasePart, standing: CFrame } } = {}
local hints: { [Player]: string } = {} -- what they are told when they come to

local function now(): number
	return workspace:GetServerTimeNow()
end

local function lieDown(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or lying[player] then
		return
	end
	-- Only the direction they face is kept: they may have been falling or tumbling.
	local _, yaw = root.CFrame:ToOrientation()
	local standing = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
	lying[player] = { root = root, standing = standing }
	root.Anchored = true
	character:PivotTo(standing * CFrame.new(0, -LYING_DROP, 0) * CFrame.Angles(math.rad(-90), 0, 0))
	InteractionService.attach(root, {
		Kind = "Revive",
		ActionText = "Help up",
		ObjectText = player.DisplayName,
		HoldSeconds = EntityConfig.Crew.ReviveHoldSeconds,
	})
end

local function standUp(player: Player)
	local place = lying[player]
	lying[player] = nil
	player:SetAttribute("Downed", nil)
	player:SetAttribute("CaughtBy", nil)
	if place and place.root.Parent then
		InteractionService.detach(place.root)
		place.root.Parent:PivotTo(place.standing)
		place.root.Anchored = false
	end
end

-- What can be learned from it, once.
local function hint(player: Player)
	if hints[player] then
		Notify.player(player, hints[player], "Info")
		hints[player] = nil
	end
end

-- Returns whether they were caught. False if they are already down or just got up. `isMild`: see CrewStatus.
-- `by`: whose hands it was, a name in MotionConfig.Styles. For looks only.
function CrewService.down(player: Player, isMild: boolean?, whatToLearn: string?, by: string?): boolean
	if not status or not status:down(player.UserId, now(), isMild) then
		return false
	end
	player:SetAttribute("Downed", status:wakesAt(player.UserId))
	player:SetAttribute("CaughtBy", by) -- after Downed, which closes what was open
	player:SetAttribute("Hunted", nil)
	player:SetAttribute("HuntedBy", nil)
	hints[player] = whatToLearn
	lieDown(player)
	Notify.everyone(`{player.DisplayName} is down`, "Bad")
	TeamService.credit(player, "Downed")
	return true
end

-- Just got up, so cannot be hunted yet.
function CrewService.isSafe(player: Player): boolean
	return status ~= nil and status:isSafe(player.UserId, now())
end

local function update()
	local woken = status:update(now())
	for _, player in Players:GetPlayers() do
		if table.find(woken, player.UserId) then
			standUp(player)
			SpawnService.bringBack(player)
			Notify.player(player, "You wake up in the backroom", "Info")
			hint(player)
		end
	end
	for player in lying do
		player:SetAttribute("Downed", status:wakesAt(player.UserId)) -- a second chance can shorten it
	end
end

function CrewService.start()
	InteractionService.register("Revive", {
		states = { Shift = true },
		action = function(helper, root)
			for player, place in table.clone(lying) do
				if place.root == root and status and status:revive(player.UserId, now()) then
					standUp(player)
					TeamService.credit(helper, "Revived")
					Notify.everyone(`{helper.DisplayName} helped {player.DisplayName} up`, "Good")
					hint(player)
				end
			end
		end,
	})
	ShiftService.failWhen(function()
		if status and status.isLost then
			return "Everyone was caught"
		end
		return nil
	end)

	ShiftService.onShift(function(cleanup)
		status = CrewStatus.new(EntityConfig.Crew)
		cleanup:add(function()
			for player in table.clone(lying) do
				standUp(player)
			end
			for _, player in Players:GetPlayers() do
				player:SetAttribute("Downed", nil)
				player:SetAttribute("CaughtBy", nil)
			end
			status = nil
			table.clear(hints)
		end)
		local function join(player: Player)
			status:add(player.UserId)
			player:SetAttribute("Downed", status:wakesAt(player.UserId))
			-- Neither resetting the character nor leaving the game is a way out: they are still down.
			local function watch(character: Model)
				lying[player] = nil
				local humanoid = character:WaitForChild("Humanoid") :: Humanoid
				character:WaitForChild("HumanoidRootPart")
				cleanup:add(humanoid.Died:Connect(function()
					if player:GetAttribute("Hunted") then
						CrewService.down(player, player:GetAttribute("HuntedBy") ~= nil)
					end
				end))
				if status and status:isDown(player.UserId) then
					lieDown(player)
				end
			end
			cleanup:add(player.CharacterAdded:Connect(watch))
			if player.Character then
				watch(player.Character)
			end
		end
		for _, player in Players:GetPlayers() do
			join(player)
		end
		cleanup:add(Players.PlayerAdded:Connect(join))
		cleanup:add(Players.PlayerRemoving:Connect(function(player)
			status:remove(player.UserId)
			lying[player] = nil
			hints[player] = nil
		end))
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				update()
			end
		end))
	end)
end

return CrewService
