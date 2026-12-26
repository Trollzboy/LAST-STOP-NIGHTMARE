--[[
	A closed hand around the handle of a flashlight. The fingers of an avatar cannot bend, and most hands are one
	stiff piece, so while somebody holds a flashlight this is drawn in place of their left hand, in the colour of
	their own skin. Local parts that touch nothing.

	All places are around the handle, which runs along Z with the light at -Z: `angle` in degrees, 0 to the right, 90
	on top, 180 to the left, and `out` from its middle. The palm lies on the left and below. The fingers go
	underneath and come up on the right, where the player sees them, and the thumb lies on top, behind the button.
]]
local Fist = {}
Fist.__index = Fist

local LENGTHWISE = CFrame.Angles(0, math.rad(90), 0) -- cylinders lie along X
local ROUND = 0.17 -- the middle of a finger from the middle of the handle
local FINGERS =
	{ -- from the index finger to the little one: { along the handle, thickness, how far it reaches }
		{ -0.19, 0.115, 66 },
		{ -0.066, 0.12, 74 },
		{ 0.058, 0.115, 70 },
		{ 0.172, 0.1, 54 },
	}
local BENDS = { -128, -72, -8 } -- where a finger bends, before its tip
local THUMB = { { 158, 0.215, 0.13, 0.17 }, { 128, 0.195, -0.09, 0.14 }, { 106, 0.172, -0.3, 0.12 } } -- { angle, out, along, thickness }
local PALM = { { 150, 0.2, 0.15 }, { 186, 0.215, 0.17 }, { 222, 0.205, 0.15 } } -- ridges side by side: { angle, out, thickness }
local PALM_LONG = 0.4
local WRIST = { angle = 200, out = 0.21, along = 0.13, thick = 0.29 }
local SAME = 0.02 -- studs. The wrist is not made anew for less

local function around(angle: number, out: number, along: number): Vector3
	local turn = math.rad(angle)
	return Vector3.new(math.cos(turn) * out, math.sin(turn) * out, along)
end

-- Something round from `from` to `to`, lying along X.
local function between(from: Vector3, to: Vector3): CFrame
	local gap = to - from
	local up = if math.abs(gap.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt((from + to) / 2, to, up) * LENGTHWISE
end

function Fist.new(parent: Instance): any
	local self = setmetatable({
		_folder = Instance.new("Folder"),
		_pieces = {} :: { { part: BasePart, at: CFrame } },
		_wrist = nil :: any,
		_color = nil :: Color3?,
		_at = nil :: CFrame?,
		_from = nil :: Vector3?,
	}, Fist)
	self._folder.Name = "Fist"
	for _, finger in FINGERS do
		local along, thick, reach = finger[1], finger[2], finger[3]
		local last = nil
		for i, angle in { BENDS[1], BENDS[2], BENDS[3], reach } do
			local at = around(angle, ROUND, along)
			if last then
				self:_rod(last, at, thick)
			end
			if i > 1 then
				self:_ball(at, thick)
			end
			last = at
		end
	end
	for i, joint in THUMB do
		local at = around(joint[1], joint[2], joint[3])
		self:_ball(at, joint[4])
		local before = THUMB[i - 1]
		if before then
			self:_rod(around(before[1], before[2], before[3]), at, (before[4] + joint[4]) / 2)
		end
	end
	for _, ridge in PALM do
		local half = PALM_LONG / 2
		local front, back = around(ridge[1], ridge[2], -half), around(ridge[1], ridge[2], half)
		self:_rod(front, back, ridge[3])
		self:_ball(front, ridge[3])
		self:_ball(back, ridge[3])
	end
	self:_ball(around(WRIST.angle, WRIST.out, WRIST.along), WRIST.thick)
	self._wrist = self:_part("Cylinder")
	self._folder.Parent = parent
	return self
end

function Fist:_part(shape: string): Part
	local part = Instance.new("Part")
	part.Name = "Finger"
	part.Shape = (Enum.PartType :: any)[shape]
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = self._folder
	return part
end

function Fist:_ball(at: Vector3, thick: number)
	local part = self:_part("Ball")
	part.Size = Vector3.one * thick
	table.insert(self._pieces, { part = part, at = CFrame.new(at) })
end

function Fist:_rod(from: Vector3, to: Vector3, thick: number)
	local part = self:_part("Cylinder")
	part.Size = Vector3.new((to - from).Magnitude, thick, thick)
	table.insert(self._pieces, { part = part, at = between(from, to) })
end

-- `at` is the handle where it is held, and `arm` the end of the forearm.
function Fist:show(at: CFrame, arm: Vector3, color: Color3)
	if self._color ~= color then
		self._color = color
		for _, item in self._pieces do
			item.part.Color = color
		end
		self._wrist.Color = color
	end
	if self._at and self._at:FuzzyEq(at, 1e-3) and self._from and self._from:FuzzyEq(arm, 1e-2) then
		return
	end
	self._at, self._from = at, arm
	for _, item in self._pieces do
		item.part.CFrame = at * item.at
	end
	local palm = at * around(WRIST.angle, WRIST.out, WRIST.along)
	local long = math.max((palm - arm).Magnitude, 0.05)
	if math.abs(self._wrist.Size.X - long) > SAME then
		self._wrist.Size = Vector3.new(long, WRIST.thick, WRIST.thick)
	end
	self._wrist.CFrame = between(arm, palm)
end

function Fist:destroy()
	self._folder:Destroy()
end

return Fist
