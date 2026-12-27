--[[
	Makes bodies move well: customers and the Attendant (Motion/Walker) and players (Motion/Person).
	Everything here is for looks and only on this device. If it stopped, everyone would still play the simple
	animations the server and Roblox start, and the game would be the same.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MotionConfig = require(Shared.Config.MotionConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local TeamConfig = require(Shared.Config.TeamConfig)
local Handles = require(Shared.Logic.Handles)
local Motion = script.Parent.Parent.Motion
local Person = require(Motion.Person)
local Walker = require(Motion.Walker)
local EyeController = require(script.Parent.EyeController)

local BESIDE_VIEW = 0.35 -- as a share of the distance. Further to the side than this nothing can be seen
local ALWAYS = 14 -- studs. This close, a body is moved even when it is behind the camera, for its shadow

local TAGS = {
	RuntimeTags.Customer,
	RuntimeTags.Attendant,
	RuntimeTags.Resident,
	RuntimeTags.Ghost,
	RuntimeTags.Creature,
}

local MotionController = {}

local walkers: { [Model]: any } = {}
local persons: { [Player]: any } = {}

--[[
	How much of our movement a body gets: all when near, none when far away or behind the camera. `isAlone` is for
	bodies without a simple animation for far away: residents would stand up from their stools, and ghosts and
	creatures would be stiff.
]]
local function weightOf(root: BasePart?, eye: CFrame, isAlone: boolean?): number
	if not root then
		return 1 -- not found yet; it decides by itself
	end
	local gap = root.Position - eye.Position
	local distance = gap.Magnitude
	if distance < ALWAYS then
		return 1
	elseif gap:Dot(eye.LookVector) < BESIDE_VIEW * distance then
		return 0
	elseif isAlone then
		return 1
	end
	return math.clamp((MotionConfig.Far - distance) / (MotionConfig.Far - MotionConfig.Near), 0, 1)
end

local function rootOf(mover: any): BasePart?
	return mover.body and mover.body.root
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or dt <= 0 then
		return
	end
	local eye = camera.CFrame
	-- Whom players look at: each other, customers and the Attendant.
	local heads: { BasePart } = {}
	for _, mover in walkers do
		if mover.body and not mover.isGhost then -- whoever sees one has to say so
			table.insert(heads, mover.body.head)
		end
	end
	for player, mover in persons do
		if mover.body and not player:GetAttribute("Hiding") then
			table.insert(heads, mover.body.head)
		end
	end
	for _, mover in walkers do
		local isAlone = mover.isResident or mover.isGhost or mover.isCreature
		-- So would a customer at the coffee counter.
		isAlone = isAlone or mover.model:GetAttribute("Seat") ~= nil
		mover:update(dt, weightOf(rootOf(mover), eye, isAlone))
	end
	for _, mover in persons do
		mover:update(dt, weightOf(rootOf(mover), eye), heads)
	end
end

--[[
	Someone sends a quick message: they also show it. TeamConfig.CallOuts names the pose; one that points
	at a customer points at the nearest one.
]]
function MotionController.callOut(player: Player, number: number)
	local person = persons[player]
	local callOut = TeamConfig.CallOuts[number]
	if not person or not person.body or player:GetAttribute("Downed") then
		return
	end
	local at = nil
	if callOut.Marks then
		local best = TeamConfig.MarkRange
		for _, mover in walkers do
			local isCustomer = not (mover.isResident or mover.isGhost or mover.isCreature)
			local head = mover.body and isCustomer and mover.body.head
			local distance = head and (head.Position - person.body.root.Position).Magnitude or math.huge
			if distance < best then
				best, at = distance, head.Position
			end
		end
	end
	person:play(callOut.Pose, at)
end

-- The player's own hands stay in a pose until this is called with nil.
function MotionController.hold(name: string?)
	local person = persons[Players.LocalPlayer]
	if person and name then
		person:begin(name, Vector3.zero)
	elseif person then
		person:finish()
	end
end

-- Somebody's voice is heard from now on, for so long: their mouth moves with it.
function MotionController.talk(model: Model, seconds: number)
	local walker = walkers[model]
	if walker then
		walker:talkFor(seconds)
	end
end

-- Everybody who moves: customers and the Attendant by model, and players. For their footsteps.
function MotionController.movers(): ({ [Model]: any }, { [Player]: any })
	return walkers, persons
end

function MotionController.start()
	for _, tag in TAGS do
		local function add(model: Instance)
			-- A car is a customer too, but it has no Style.
			if model:IsA("Model") and model:GetAttribute("Style") and not walkers[model] then
				walkers[model] = Walker.new(model)
			end
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model: Instance)
			local walker = walkers[model :: Model]
			if walker then
				walkers[model :: Model] = nil
				walker:destroy()
			end
		end)
		for _, model in CollectionService:GetTagged(tag) do
			add(model)
		end
	end

	local function join(player: Player)
		persons[player] = persons[player] or Person.new(player)
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		if persons[player] then
			persons[player]:destroy()
			persons[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		join(player)
	end

	-- Our own hands move at once, before the server knows.
	local localPlayer = Players.LocalPlayer
	local function thingOf(prompt: ProximityPrompt): (BasePart?, Vector3)
		local part = prompt.Parent
		local root = rootOf(persons[localPlayer])
		if part and part:IsA("BasePart") then
			return part, if root then Handles.of(part, root.Position) else part.Position
		end
		return nil, Vector3.zero
	end
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt, player)
		local part, at = thingOf(prompt)
		if part and (player == nil or player == localPlayer) then
			persons[localPlayer]:begin(prompt:GetAttribute("Pose") or "FuelPump", at)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function()
		persons[localPlayer]:finish()
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local part, at = thingOf(prompt)
		if part and prompt.HoldDuration == 0 and not prompt:GetAttribute("HandsFree") then
			local isDoor = prompt:GetAttribute("Kind") == "Door"
			persons[localPlayer]:play(if isDoor then "Door" else "Use", at, part)
			EyeController.kick(if isDoor then "Door" else "Press")
		end
	end)

	RunService.PreSimulation:Connect(step)
	RunService.RenderStepped:Connect(function()
		for _, mover in walkers do
			mover:hold()
		end
	end)
end

return MotionController
