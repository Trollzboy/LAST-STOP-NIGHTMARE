--[[
	Moves somebody on foot who is not moved by physics: a customer, or the Attendant. The body is anchored. It goes
	exactly where it is told and never pushes, gets stuck or stumbles from one point to the next.
	The server keeps where it is, for all rules. How it looks is up to each device (client/Motion/Way), from two
	attributes: Legs, its whole way (see Logic/Legs), and At, where its feet are and where it looks while it stands.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Legs = require(ReplicatedStorage.Shared.Logic.Legs)
local HuntMap = require(script.Parent.Entities.HuntMap)

local FLAT = Vector3.new(1, 0, 1)
local ABOVE = 2.5 -- studs over a point: from there the floor is looked for
local NOT_A_TURN = 0.1 -- studs

local Stroll = {}
Stroll.__index = Stroll

-- Before the model is shown. `height` is how far its root is above its feet, which are at `feet`.
function Stroll.new(model: Model, height: number, feet: CFrame): any
	local look = feet.LookVector * FLAT
	local self = setmetatable({
		feet = feet.Position,
		look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis,
		_model = model,
		_root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		_height = height,
		_legs = {} :: { Legs.Leg },
	}, Stroll)
	self._root.Anchored = true
	self:stand()
	return self
end

function Stroll:_draw()
	local at = self.feet + Vector3.new(0, self._height, 0)
	self._model:PivotTo(CFrame.lookAt(at, at + self.look))
end

local function onFloor(point: Vector3): Vector3
	return HuntMap.floor(point + Vector3.new(0, ABOVE, 0))
end

-- Where it can still change its mind: a little further on, because its next steps are told already.
function Stroll:ahead(): Vector3
	local legs = self._legs
	return if legs[1] then Legs.place(legs, workspace:GetServerTimeNow() + Legs.Soft) else self.feet
end

--[[
	Goes through these points, from now on or, if `isOnward`, after the way it is on. `isFlying`: at the heights the
	points have, such as onto a stool, and not on the floor.
]]
function Stroll:go(points: { Vector3 }, speed: number, isOnward: boolean?, isFlying: boolean?)
	local now = workspace:GetServerTimeNow()
	self:place(now)
	local legs = self._legs
	if now > Legs.ends(legs) then
		legs = {}
	elseif not isOnward then
		legs = Legs.cut(legs, now + Legs.Soft) -- it does not stop to think
	end
	local last = legs[#legs]
	local path = {}
	for i, point in points do
		path[i] = if isFlying then point else onFloor(point)
	end
	local from = if last then last.to else self.feet
	local at = if last then Legs.ends(legs) else now + Legs.Soft
	for _, leg in Legs.along(from, path, at, speed) do
		table.insert(legs, leg)
	end
	self._legs = legs
	if #legs > 0 then
		self._model:SetAttribute("Legs", Legs.pack(legs))
	end
end

-- Puts the body where it is now.
function Stroll:place(now: number)
	local legs = self._legs
	-- What is behind it for longer than a corner lasts is of no use any more.
	while legs[2] and now - Legs.Soft > legs[2].at do
		table.remove(legs, 1)
	end
	if legs[1] then
		local feet, way = Legs.soft(legs, now)
		self.feet = feet
		if way.Magnitude > NOT_A_TURN then
			self.look = way.Unit
		end
		self:_draw()
	end
end

-- The end of the straight piece it is on, or nil if it stands.
function Stroll:nextCorner(now: number): Vector3?
	local legs = self._legs
	for _, leg in legs do
		if leg.at + leg.seconds > now then
			return leg.to
		end
	end
	return if legs[1] then legs[#legs].to else nil
end

-- Seconds until it is there. 0 if it stands.
function Stroll:left(now: number): number
	return if self._legs[1] then math.max(0, Legs.ends(self._legs) + Legs.Soft - now) else 0
end

function Stroll:isWalking(): boolean
	return self._legs[1] ~= nil
end

-- Stands where it is now, looking at something.
function Stroll:stand(facing: Vector3?)
	self:place(workspace:GetServerTimeNow())
	self._legs = {}
	local gap = if facing then (facing - self.feet) * FLAT else Vector3.zero
	if gap.Magnitude > NOT_A_TURN then
		self.look = gap.Unit
	end
	self:_draw()
	self._model:SetAttribute("At", CFrame.lookAt(self.feet, self.feet + self.look))
	self._model:SetAttribute("Legs", nil) -- last: from now on At counts
end

-- Somewhere else at once.
function Stroll:put(place: Vector3, facing: Vector3?)
	self._legs = {}
	self.feet = onFloor(place)
	self:stand(facing)
end

return Stroll
