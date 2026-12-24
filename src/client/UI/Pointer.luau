--[[
	A small arrow that turns towards a place, as seen by the player: up is ahead, right is to the right.
	It only works while it is on the screen.
]]
local Players = game:GetService("Players")

local Icons = require(script.Parent.Icons)

local UPDATE_SECONDS = 0.1

local Pointer = {}
Pointer.__index = Pointer

-- `properties` place the arrow, which is an icon of `size` units.
function Pointer.new(size: number, color: Color3, properties: { [string]: any })
	local icon = Icons.new("Point", size, color, properties)
	icon.Name = "Pointer"
	icon.Visible = false
	return setmetatable({ icon = icon, target = nil :: BasePart?, isTurning = false }, Pointer)
end

-- The angle to turn an arrow that points up, in degrees. `look` is where the player looks. Only the ground plan.
function Pointer.angle(from: Vector3, look: Vector3, to: Vector3): number
	local ahead = Vector3.new(look.X, 0, look.Z)
	local gap = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if ahead.Magnitude < 1e-3 or gap.Magnitude < 1e-3 then
		return 0
	end
	local right = Vector3.new(-ahead.Z, 0, ahead.X)
	return math.deg(math.atan2(gap:Dot(right), gap:Dot(ahead)))
end

function Pointer:_turn()
	local character, camera = Players.LocalPlayer.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and camera and self.target then
		self.icon.Rotation = Pointer.angle(root.Position, camera.CFrame.LookVector, self.target.Position)
	end
end

-- Points at this part from now on. nil hides the arrow.
function Pointer:set(target: BasePart?)
	self.target = target
	self.icon.Visible = target ~= nil
	self:_turn()
	if target and not self.isTurning then
		self.isTurning = true
		task.spawn(function()
			while self.target do
				task.wait(UPDATE_SECONDS)
				self:_turn()
			end
			self.isTurning = false
		end)
	end
end

return Pointer
