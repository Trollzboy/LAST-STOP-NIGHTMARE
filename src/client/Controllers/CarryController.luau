--[[
	A box is lifted from the floor into the arms, and does not simply appear there. In the player's own view it is
	held lower than others see it, so that they see where they walk. Only for looks, and only on this device.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MotionConfig = require(ReplicatedStorage.Shared.Config.MotionConfig)
local OwnView = require(script.Parent.Parent.OwnView)
local EyeController = require(script.Parent.EyeController)

local LIFT_SECONDS = 0.34
local FROM = Vector3.new(0, -1.5, -0.25) -- studs from where it is held
local TILT = math.rad(-7) -- towards the player, in the own view

local CarryController = {}

local boxes: { [Weld]: { player: Player, age: number, isSettled: boolean } } = {}

local function find(player: Player)
	local character = player.Character
	local box = character and character:FindFirstChild("StockBox")
	local weld = box and box:FindFirstChildOfClass("Weld")
	if weld and not boxes[weld] then
		boxes[weld] = { player = player, age = 0, isSettled = false }
		weld.Destroying:Once(function()
			boxes[weld] = nil
		end)
	end
end

local function step(dt: number)
	for weld, box in boxes do
		local isOwn = box.player == Players.LocalPlayer and OwnView.eye ~= nil
		if box.isSettled and not (box.player == Players.LocalPlayer) then
			continue
		end
		box.age += dt
		local t = math.min(box.age / LIFT_SECONDS, 1)
		box.isSettled = t >= 1
		local left = (1 - t) * (1 - t)
		local place = if isOwn
			then CFrame.new(OwnView.box.at) * CFrame.Angles(TILT, 0, 0)
			else MotionConfig.BoxPlace
		local goal = place + FROM * left
		if weld.C0 ~= goal then
			weld.C0 = goal
		end
	end
end

function CarryController.start()
	local function join(player: Player)
		player:GetAttributeChangedSignal("BoxCount"):Connect(function()
			local hadOne = false
			for _, box in boxes do
				hadOne = hadOne or box.player == player
			end
			if player:GetAttribute("BoxCount") then
				find(player)
				if not hadOne and player == Players.LocalPlayer then
					EyeController.kick("Lift")
				end
			end
		end)
		-- The box itself may arrive after the news of it.
		local function watch(character: Model)
			character.ChildAdded:Connect(function(child)
				if child.Name == "StockBox" then
					task.defer(find, player)
				end
			end)
			find(player)
		end
		player.CharacterAdded:Connect(watch)
		if player.Character then
			watch(player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	RunService.RenderStepped:Connect(step)
end

return CarryController
