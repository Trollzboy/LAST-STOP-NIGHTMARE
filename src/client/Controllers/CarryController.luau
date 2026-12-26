--[[
	A box is lifted from the floor into the arms, and does not simply appear there. So is a tray, from the counter.
	In the player's own view a box is held lower than others see it, so that they see where they walk, and a tray
	higher, so that they see what is on it. Only for looks, and only on this device.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MotionConfig = require(ReplicatedStorage.Shared.Config.MotionConfig)
local OwnView = require(script.Parent.Parent.OwnView)
local EyeController = require(script.Parent.EyeController)

local LIFT_SECONDS = 0.34
--[[
	By the name of the part, and Attribute: what the player has while they carry it.
	  from   where it comes from, in studs from where it is held
	  tilt   towards the player, in the own view
]]
local THINGS = {
	StockBox = {
		attribute = "BoxCount",
		from = Vector3.new(0, -1.5, -0.25),
		tilt = math.rad(-7),
		place = MotionConfig.BoxPlace,
		own = OwnView.box,
	},
	CoffeeTray = {
		attribute = "Tray",
		from = Vector3.new(0, -0.4, -0.3),
		tilt = 0,
		place = MotionConfig.TrayPlace,
		own = OwnView.tray,
	},
	LinenPile = {
		attribute = "Linen",
		from = Vector3.new(0, -0.4, -0.3),
		tilt = 0,
		place = MotionConfig.TrayPlace,
		own = OwnView.linen,
	},
	CarPart = {
		attribute = "Part",
		from = Vector3.new(0, -0.9, -0.3),
		tilt = 0,
		place = MotionConfig.TrayPlace,
		own = OwnView.part,
	},
}

local CarryController = {}

local boxes: { [Weld]: { player: Player, thing: any, age: number, isSettled: boolean } } = {}

local function find(player: Player, name: string)
	local character = player.Character
	local box = character and character:FindFirstChild(name)
	local weld = box and box:FindFirstChildOfClass("Weld")
	if weld and not boxes[weld] then
		boxes[weld] = { player = player, thing = THINGS[name], age = 0, isSettled = false }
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
			then CFrame.new(box.thing.own.at) * CFrame.Angles(box.thing.tilt, 0, 0)
			else box.thing.place
		local goal = place + box.thing.from * left
		if weld.C0 ~= goal then
			weld.C0 = goal
		end
	end
end

function CarryController.start()
	local function join(player: Player)
		for name, thing in THINGS do
			player:GetAttributeChangedSignal(thing.attribute):Connect(function()
				local hadOne = false
				for _, box in boxes do
					hadOne = hadOne or box.player == player and box.thing == thing
				end
				if player:GetAttribute(thing.attribute) then
					find(player, name)
					if name == "StockBox" and not hadOne and player == Players.LocalPlayer then
						EyeController.kick("Lift")
					end
				end
			end)
		end
		-- The box itself may arrive after the news of it.
		local function watch(character: Model)
			character.ChildAdded:Connect(function(child)
				if THINGS[child.Name] then
					task.defer(find, player, child.Name)
				end
			end)
			for name in THINGS do
				find(player, name)
			end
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
