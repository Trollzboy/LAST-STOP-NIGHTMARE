--[[
	Movement in the interface. Windows slide in; what the server closes is gone at once, so nothing is ever
	waited for. Nothing flashes. Players who ask Roblox for less motion get the end state straight away.
]]
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Motion = {}

local homes: { [GuiObject]: UDim2 } = setmetatable({}, { __mode = "k" }) :: any

function Motion.to(object: Instance, seconds: number, goal: { [string]: any })
	if GuiService.ReducedMotionEnabled then
		for name, value in goal do
			(object :: any)[name] = value
		end
		return
	end
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(object, info, goal):Play()
end

-- Slides an object to its place from `x`, `y` units away. Only for objects whose place never changes.
function Motion.enter(object: GuiObject, x: number, y: number)
	local home = homes[object] or object.Position
	homes[object] = home
	if GuiService.ReducedMotionEnabled then
		return
	end
	object.Position = home + UDim2.fromOffset(x, y)
	Motion.to(object, Theme.Smooth, { Position = home })
end

-- Fades a plain background in, from nothing to `transparency`.
function Motion.fadeIn(object: GuiObject, transparency: number)
	object.BackgroundTransparency = if GuiService.ReducedMotionEnabled then transparency else 1
	Motion.to(object, Theme.Smooth, { BackgroundTransparency = transparency })
end

-- Everything in it becomes invisible, and then it is removed. For something that is no longer needed; what the
-- server closes goes at once instead.
function Motion.fadeAway(object: GuiObject, seconds: number)
	if GuiService.ReducedMotionEnabled then
		object:Destroy()
		return
	end
	local parts = object:GetDescendants()
	table.insert(parts, object)
	for _, part in parts do
		if part:IsA("UIStroke") then
			Motion.to(part, seconds, { Transparency = 1 })
		elseif part:IsA("TextLabel") then
			Motion.to(part, seconds, { TextTransparency = 1, BackgroundTransparency = 1 })
		elseif part:IsA("Frame") then
			Motion.to(part, seconds, { BackgroundTransparency = 1 })
		end
	end
	task.delay(seconds, object.Destroy, object)
end

return Motion
