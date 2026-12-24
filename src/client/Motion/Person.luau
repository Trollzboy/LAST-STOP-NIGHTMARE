--[[
	Moves the body of a player on top of the animation of their own avatar: leaning, looking, landing, and what
	their hands do. Their legs, their speed and the controls stay exactly as they are.

	Attributes of the player: BoxCount, Job, Doing and DoingAt (what a button is held for), Act with ActAt and
	ActSerial (something done once), Downed, Hunted.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MotionConfig = require(Shared.Config.MotionConfig)
local Figure = require(Shared.Logic.Figure)
local Body = require(script.Parent.Body)

local CONFIG = MotionConfig.Player
local CHECK_BODY = 1
local LOOK_AGAIN = 0.3
local LONGEST_HOLD = 6 -- seconds. In case the end of it never arrives
local BOX = { at = Vector3.new(0, -0.1, -1.7), half = 1 }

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
		_connections = {} :: { RBXScriptConnection },
	}, Person)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("ActSerial"):Connect(function()
			-- For our own hands, the button already did it. See begin() and use().
			if player ~= Players.LocalPlayer or player:GetAttribute("Act") ~= "Use" then
				self:play(player:GetAttribute("Act"), player:GetAttribute("ActAt"))
			end
		end)
	)
	return self
end

function Person:play(name: string, at: Vector3?)
	if self.figure then
		self.figure.layers:play(name, at)
	end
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
	layers:set("Box", player:GetAttribute("BoxCount") ~= nil and not player:GetAttribute("Downed"))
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
	local played = body:read()
	-- A leg that points forward looks up or down by the same angle. Which of the two does not matter.
	self.swing = played.LeftHip.LookVector.Y - played.RightHip.LookVector.Y
	body:write(
		figure:wear(played, body.root.CFrame, {
			look = self:_look(now, others),
			box = BOX,
			isOnFloor = body.humanoid.FloorMaterial ~= Enum.Material.Air,
			isHunted = self.player:GetAttribute("Hunted") == true,
			isDown = self.player:GetAttribute("Downed") ~= nil,
			isCalm = calm,
		}, dt),
		weight
	)
end

function Person:destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
end

return Person
