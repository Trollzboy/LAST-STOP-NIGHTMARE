--[[
	Moves the body of a player on top of the animation of their own avatar: leaning, looking, landing, and what
	their hands do. Their legs, their speed and the controls stay exactly as they are.

	Attributes of the player: BoxCount, Tray, Linen, Part, Key, Job, Doing and DoingAt (what a button is held for), Act with ActAt and
	ActSerial (something done once), Downed, Hunted, Pace, Flashlight.

	The player's own body is seen from inside: its chest stays out of the view, and its hands work where the eyes
	see them. OwnView says where the eyes are.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EyeConfig = require(Shared.Config.EyeConfig)
local MotionConfig = require(Shared.Config.MotionConfig)
local Load = require(Shared.Load)
local Figure = require(Shared.Logic.Figure)
local OwnView = require(script.Parent.Parent.OwnView)
local Body = require(script.Parent.Body)

local CONFIG = MotionConfig.Player
local CHECK_BODY = 1
local LOOK_AGAIN = 0.3
local LONGEST_HOLD = 6 -- seconds. In case the end of it never arrives
local BOX = { at = MotionConfig.BoxPlace.Position, half = 1 }
local TRAY = { at = MotionConfig.TrayPlace.Position, half = 0.9, grip = Vector3.new(0, -0.05, 0.2) }
-- What our own hands did when the button was pressed, before the server said so.
local AT_ONCE = { Use = true, Door = true }

local Person = {}
Person.__index = Person

function Person.new(player: Player): any
	local self = setmetatable({
		player = player,
		body = nil :: any,
		figure = nil :: any,
		swing = nil :: number?, -- how far the left leg is in front of the right one, or nil if it is not drawn
		_character = nil :: Model?,
		_checkAt = 0,
		_lookAt = 0,
		_target = nil :: BasePart?,
		_wasSeen = false,
		_doing = nil :: string?,
		_doingSince = 0,
		_early = nil :: { name: string, at: Vector3 }?,
		_held = nil :: { name: string, thing: BasePart, at: Vector3 }?,
		_connections = {} :: { RBXScriptConnection },
	}, Person)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("ActSerial"):Connect(function()
			local act = player:GetAttribute("Act")
			if player ~= Players.LocalPlayer or not AT_ONCE[act] then
				self:play(act, player:GetAttribute("ActAt"))
			end
		end)
	)
	return self
end

-- `thing` is what the hand stays on while it moves, such as a door.
function Person:play(name: string, at: Vector3?, thing: BasePart?)
	if self.figure then
		self.figure.layers:play(name, at)
		self._held = if thing and at
			then { name = name, thing = thing, at = thing.CFrame:PointToObjectSpace(at) }
			else nil
	end
end

-- Whether the left hand has something more important to do than to hold a flashlight.
function Person:isLeftBusy(): boolean
	local layers = self.figure and self.figure.layers.list or {}
	for _, layer in layers do
		if layer.pose.Left and layer.pose.Order > MotionConfig.Poses.Torch.Order and layer.weight > 0.35 then
			return true
		end
	end
	return false
end

-- Our own hands do not wait for the server to say what we are doing.
function Person:begin(name: string, at: Vector3)
	self._early = { name = name, at = at }
end

function Person:finish()
	self._early = nil
end

function Person:_findBody(now: number)
	local character = self.player.Character
	if character == self._character and now < self._checkAt then
		return
	end
	self._checkAt = now + CHECK_BODY
	if character == self._character and self.body and not self.body:isOld() then
		return
	end
	self._character = character
	self.body = character and Body.find(character)
	if self.body then
		self.figure =
			Figure.new(self.body.skeleton, MotionConfig.Styles.Base, MotionConfig, self.player.UserId)
	end
end

--[[
	What they look at. We look where our own camera looks. For others it is whoever is close and in front of
	them, which their own device cannot tell us, but it is what people do.
]]
function Person:_look(now: number, others: { BasePart }): Vector3?
	local root = self.body.root :: BasePart
	if self.player == Players.LocalPlayer then
		local camera = workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Custom then
			return self.body.head.Position + camera.CFrame.LookVector * 30
		end
		return nil
	end
	if now >= self._lookAt then
		self._lookAt = now + LOOK_AGAIN
		self._target = nil
		local best = CONFIG.LookRange
		for _, head in others do
			local gap = head.Position - root.Position
			local isInFront = gap:Dot(root.CFrame.LookVector) > 0.3 * gap.Magnitude
			if head.Parent ~= self._character and isInFront and gap.Magnitude < best then
				best, self._target = gap.Magnitude, head
			end
		end
	end
	local target = self._target
	return if target and target.Parent then target.Position else nil
end

function Person:_hands(now: number)
	local player, layers = self.player, self.figure.layers
	local early = self._early
	local doing = if early then early.name else player:GetAttribute("Doing")
	local at = if early then early.at else player:GetAttribute("DoingAt")
	if doing ~= self._doing then
		if self._doing then
			layers:release(self._doing)
		end
		self._doing, self._doingSince = doing, now
	end
	if doing then
		layers:set(doing, now - self._doingSince < LONGEST_HOLD, at)
	end
	local isUp = not player:GetAttribute("Downed")
	layers:set("Box", Load.isCarrying(player) and isUp)
	layers:set("RoomKey", player:GetAttribute("Key") ~= nil and isUp)
	local isLit = if player == Players.LocalPlayer
		then OwnView.isLit
		else player:GetAttribute("Flashlight") == true
	layers:set("Torch", isLit and isUp)
	local held = self._held
	local layer = held and layers:find(held.name)
	if held and layer then
		layer.at = held.thing.CFrame * held.at
	end
	local velocity = self.body.root.AssemblyLinearVelocity
	local isStill = velocity.X * velocity.X + velocity.Z * velocity.Z < 1
	layers:set("Register", player:GetAttribute("Job") == "Register" and isStill)
end

function Person:update(dt: number, weight: number, others: { BasePart })
	local now = os.clock()
	self:_findBody(now)
	local body, figure = self.body, self.figure
	if not body or weight <= 0 or self.player:GetAttribute("Hiding") then
		self._wasSeen = false
		self.swing = nil
		return
	end
	if not self._wasSeen then
		self._wasSeen = true
		figure:reset()
	end
	self:_hands(now)
	local calm = GuiService.ReducedMotionEnabled
	local isLocal = self.player == Players.LocalPlayer
	local eye = if isLocal then OwnView.eye else nil
	local pace = if isLocal then OwnView.pace else self.player:GetAttribute("Pace")
	local hasLinen = self.player:GetAttribute("Linen") ~= nil
	local hasPart = self.player:GetAttribute("Part") ~= nil
	local isFlat = hasLinen or hasPart or self.player:GetAttribute("Tray") ~= nil
	local own = if hasPart
		then OwnView.part
		elseif hasLinen then OwnView.linen
		elseif isFlat then OwnView.tray
		else OwnView.box
	local seen = if isFlat then TRAY else BOX
	local played = body:read()
	-- A leg that points forward looks up or down by the same angle. Which of the two does not matter.
	self.swing = played.LeftHip.LookVector.Y - played.RightHip.LookVector.Y
	body:write(
		figure:wear(played, body.root.CFrame, {
			look = self:_look(now, others),
			box = if eye then own else seen,
			crouch = if pace == "Crouch" then 1 else 0,
			eye = eye,
			chest = body.root.Size.Z / 2,
			stand = EyeConfig.Eyes + (body.root.Size.Y - 2) / 2,
			isOnFloor = body.humanoid.FloorMaterial ~= Enum.Material.Air,
			isHunted = self.player:GetAttribute("Hunted") == true,
			isDown = self.player:GetAttribute("Downed") ~= nil,
			isCalm = calm,
		}, dt),
		weight
	)
	if isLocal then
		OwnView.effort = figure.effort
	end
end

function Person:destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
end

return Person
