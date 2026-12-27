--[[
	Moves the body of a customer, of the Attendant, of a resident, of a ghost or of a creature. What it does comes from
	attributes the server sets (see RuntimeTags); how it does it is in MotionConfig.

	One rule of the game is about legs: "Customers walk. Nobody slides across the floor." So the legs move only
	while the server says so. A body that is carried along without that never takes a step.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MotionConfig = require(Shared.Config.MotionConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local ScareConfig = require(Shared.Config.ScareConfig)
local Figure = require(Shared.Logic.Figure)
local Residents = require(Shared.Logic.Residents)
local Body = require(script.Parent.Body)
local Goods = require(script.Parent.Goods)
local Way = require(script.Parent.Way)
local Wardrobe = require(script.Parent.Wardrobe)

local LOOK_AGAIN = 0.3 -- seconds between choosing whom to look at
local CHECK_BODY = 1

local Walker = {}
Walker.__index = Walker

function Walker.new(model: Model): any
	local self = setmetatable({
		model = model,
		isResident = model:HasTag(RuntimeTags.Resident),
		isGhost = model:HasTag(RuntimeTags.Ghost), -- GhostController puts it where it is
		isCreature = model:HasTag(RuntimeTags.Creature),
		-- Whoever goes where the server says and not by physics.
		_way = if model:HasTag(RuntimeTags.Creature)
				or model:HasTag(RuntimeTags.Attendant)
				or model:GetAttribute("At") and model:HasTag(RuntimeTags.Customer)
			then Way.new(model, not model:HasTag(RuntimeTags.Creature))
			else nil,
		_drawn = nil :: CFrame?, -- where this device has put its root
		isFrozen = false, -- stops in the middle of whatever it does. Set by whoever moves the body
		body = nil :: any,
		figure = nil :: any,
		_goods = Goods.new(model),
		_clothes = Wardrobe.new(model),
		_checkAt = 0,
		_lookAt = 0,
		_target = nil :: BasePart?,
		mode = "Stand", -- "Step" while its legs may move. See _mode
		_wasSeen = false,
		_isDressed = false, -- not before someone can see it: most customers come from far away
		_stoppedAt = -math.huge,
		_slid = 0,
		_slides = false,
		_last = nil :: Vector3?,
		_connections = {} :: { RBXScriptConnection },
	}, Walker)
	local function on(attribute: string, react: () -> ())
		table.insert(self._connections, model:GetAttributeChangedSignal(attribute):Connect(react))
	end
	on("Moving", function()
		if not model:GetAttribute("Moving") then
			self._stoppedAt = os.clock()
		end
	end)
	on("SpeechSerial", function()
		local text = model:GetAttribute("Speech")
		if self.figure and text ~= "..." then
			self.figure:talk()
		end
		self._clothes:talk(text)
	end)
	on("ActSerial", function()
		if self.figure then
			self.figure.layers:play(model:GetAttribute("Act"), model:GetAttribute("ActAt"))
		end
	end)
	on("Stares", function()
		self._clothes.isStaring = true
	end)
	on("Style", function()
		if self.figure then
			self.figure:setStyle(self:_style())
		end
		if self._isDressed then
			self._clothes:dress()
		end
	end)
	return self
end

function Walker:_style(): any
	local styles = MotionConfig.Styles
	return styles[self.model:GetAttribute("Style")] or styles.Base
end

function Walker:_findBody(now: number)
	if now < self._checkAt then
		return
	end
	self._checkAt = now + CHECK_BODY
	if self.body and not self.body:isOld() then
		return
	end
	self.body = Body.find(self.model)
	if self.body then
		local seed = self.model:GetAttribute("VisitId") or 1
		self.figure = Figure.new(self.body.skeleton, self:_style(), MotionConfig, seed * 7919)
	end
end

local function headOf(player: Player): BasePart?
	if player:GetAttribute("Hiding") then
		return nil
	end
	return player.Character and player.Character:FindFirstChild("Head") :: BasePart?
end

-- Whom it looks at: who serves it, or who is close. A creature only at the one it is after.
function Walker:_chooseTarget(isWaiting: boolean)
	if self.isCreature then
		self._target = nil
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("HuntedBy") == self.model.Name then
				self._target = headOf(player)
			end
		end
		return
	end
	if self._clothes.isStaring then
		self._target = headOf(Players.LocalPlayer)
		return
	end
	local style = self.figure.style
	local best, target = style.LookRange, nil
	for _, player in Players:GetPlayers() do
		local head = headOf(player)
		if head then
			local distance = (head.Position - self.body.root.Position).Magnitude
			if isWaiting and player:GetAttribute("Job") == "Register" then
				distance *= 0.3
			end
			if distance < best then
				best, target = distance, head
			end
		end
	end
	self._target = target
end

-- A resident who walks: the server says from where to where and since when, and here it is drawn smoothly.
function Walker:_carry()
	local model = self.model
	local at = model:GetAttribute("WalkAt")
	if at then
		local from, to = model:GetAttribute("WalkFrom"), model:GetAttribute("WalkTo")
		local t = Residents.along(at, model:GetAttribute("WalkSeconds"), workspace:GetServerTimeNow())
		local feet = CFrame.lookAt(from, to) - from + from:Lerp(to, t)
		self._drawn = feet * CFrame.new(0, -self.body.skeleton.ground, 0)
		self.body.root.CFrame = self._drawn
	else
		self._drawn = nil
	end
end

--[[
	Right before the picture is drawn. Since update() the server may have said again where the body is, which is a
	little behind, or in the middle of the next room. For one picture it would be seen there: a flicker.
]]
function Walker:hold()
	local root = self.body and self.body.root
	if self.isResident and not self.model:GetAttribute("WalkAt") then
		return -- it is there, and from now on the server's word counts
	end
	if root and self._drawn and root.CFrame ~= self._drawn then
		root.CFrame = self._drawn
	end
end

-- Somebody who does not blink stares at this player only, until this player looks away.
function Walker:_stare()
	local camera = workspace.CurrentCamera
	if self._clothes.isStaring and camera then
		local gap = self.body.head.Position - camera.CFrame.Position
		if gap.Magnitude > 0.1 then
			local aside = math.acos(math.clamp(gap.Unit:Dot(camera.CFrame.LookVector), -1, 1))
			self._clothes.isStaring = aside < ResidentConfig.LookedAway
		end
	end
end

-- Whether its legs may move now. See the rule at the top.
function Walker:_mode(now: number): string
	local position = self.body.root.Position
	local moved = if self._last then (position - self._last) * Vector3.new(1, 0, 1) else Vector3.zero
	self._last = position
	if self.isGhost and self.model:GetAttribute("Leaves") then
		return "Slide" -- it backs away without a step
	end
	if self.model:GetAttribute("Moving") then
		self._slid, self._slides = 0, false
		return "Step"
	end
	if now - self._stoppedAt < MotionConfig.StopSeconds then
		return "Step" -- the last bit of its way is still arriving here
	end
	if self._way and self.model:GetAttribute("Legs") then
		self._slides = true -- it is on its way, and nobody said that it walks
	end
	if moved.Magnitude < 4 then -- not put somewhere else
		self._slid += moved.Magnitude
	end
	if self._slid > MotionConfig.SlideStuds then
		self._slides = true
	end
	return if self._slides then "Slide" else "Stand"
end

-- `weight` is how much of this is shown: 0 when it is far away or out of sight.
function Walker:update(dt: number, weight: number)
	local now = os.clock()
	self:_findBody(now)
	local body, figure = self.body, self.figure
	if not body then
		return
	end
	if self.isResident then
		self:_carry()
		self:_stare()
	elseif self._way then
		self._drawn = self._way:update(dt) * CFrame.new(0, -body.skeleton.ground, 0)
		body.root.CFrame = self._drawn
	end
	local mode = self:_mode(now)
	self.mode = mode
	if (self.isGhost or self.isCreature) and not self._isDressed then
		self._isDressed = true -- it is seen by turning round, and has to be all there at once
		self._clothes:dress()
	end
	if weight <= 0 then
		self._wasSeen = false
		return
	end
	if not self._wasSeen then
		self._wasSeen = true
		figure:reset()
	end
	if not self._isDressed then
		self._isDressed = true
		self._clothes:dress()
	end
	local model = self.model
	local patience = model:GetAttribute("Patience")
	local doing, at = model:GetAttribute("Doing"), model:GetAttribute("DoingAt")
	if self._doing and self._doing ~= doing then
		figure.layers:release(self._doing)
	end
	self._doing = doing
	self._clothes:scream(doing == ScareConfig.Pose)
	if doing then
		figure.layers:hold(doing, at)
	end
	local hasGoods = self._goods:isInHand()
	figure.layers:set("Cradle", hasGoods)
	local isHushed = model:GetAttribute("Hushed") == true
	figure.layers:set("Bowed", isHushed)
	if figure.style.Lit then
		figure.layers:set(figure.style.Lit, model:GetAttribute("Lit") == true)
	end
	local mustLook = at ~= nil
		or patience ~= nil
		or model:GetAttribute("Listens") == true
		or self._clothes.isStaring
	if now >= self._lookAt then
		self._lookAt = now + LOOK_AGAIN
		self:_chooseTarget(patience ~= nil)
	end
	local target = self._target
	local look = if at then at elseif target and target.Parent then target.Position else nil
	if isHushed then
		look = nil
	end
	body:write(
		figure:walk(body.root.CFrame, {
			mode = mode,
			look = look,
			mustLook = mustLook,
			seat = model:GetAttribute("Seat"),
			patience = patience,
			isBusy = doing ~= nil or hasGoods,
			tips = model:GetAttribute("Tips") == true,
			isFrozen = self.isFrozen,
		}, dt),
		weight
	)
	self._clothes:update(now)
end

-- Its voice is heard from now on, for so long. Without a voice the mouth goes by the length of the text.
function Walker:talkFor(seconds: number)
	self._clothes:talkFor(seconds)
end

-- Where its feet are in their two steps, from 0 to 1, or nil if it is not drawn now or does not walk.
function Walker:stepPhase(): number?
	local gait = self._wasSeen and self.figure and self.figure.gait
	return if gait and gait.isWalking then gait.phase else nil
end

function Walker:destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	if self._way then
		self._way:destroy()
	end
	self._goods:destroy()
	self._clothes:destroy()
end

return Walker
