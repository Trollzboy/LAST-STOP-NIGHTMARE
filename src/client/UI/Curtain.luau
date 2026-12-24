--[[
	The curtain between two parts of the game. Two dark halves close from above and below, and meet in the
	station's stripe: red above, cream below. It covers the moment in which players or their camera move.

	Players who ask Roblox for less motion get a fade instead. If nobody opens it, it opens by itself.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Create = require(script.Parent.Create)
local Responsive = require(script.Parent.Responsive)
local Theme = require(script.Parent.Theme)

local OPENING = TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
local FADE = TweenInfo.new(0.25)
local STUCK_SECONDS = 6
local EDGE = 12 -- pixels further out than the screen, so that no line stays

local Curtain = {}
Curtain.CloseSeconds = 0.35

local CLOSING = TweenInfo.new(Curtain.CloseSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local CLOSED = { Top = UDim2.fromScale(0, 0), Bottom = UDim2.fromScale(0, 0.5) }
local OPEN = { Top = UDim2.new(0, 0, -0.5, -EDGE), Bottom = UDim2.new(0, 0, 1, EDGE) }

local gui: ScreenGui
local halves: { [string]: Frame } = {}
local running: { Tween } = {}
local serial = 0 -- of the last thing asked, so that an earlier one does not go on

-- Moves both halves; without `info` at once.
local function move(info: TweenInfo?, isClosed: boolean)
	for _, tween in running do
		tween:Cancel()
	end
	table.clear(running)
	local isFade = GuiService.ReducedMotionEnabled
	for name, half in halves do
		local goal: { [string]: any }
		if isFade then
			goal = { BackgroundTransparency = if isClosed then 0 else 1 }
			if half.Position ~= CLOSED[name] then
				half.Position, half.BackgroundTransparency = CLOSED[name], 1
			end
		else
			goal = { Position = (if isClosed then CLOSED else OPEN)[name] }
			half.BackgroundTransparency = 0
		end
		(half:FindFirstChild("Stripe") :: Frame).Visible = not isFade
		if info then
			local tween = TweenService:Create(half, if isFade then FADE else info, goal)
			table.insert(running, tween)
			tween:Play()
		else
			for property, value in goal do
				(half :: any)[property] = value
			end
		end
	end
end

local function watch(this: number)
	task.delay(STUCK_SECONDS, function()
		if this == serial then
			Curtain.open()
		end
	end)
end

-- Closes it. Takes Curtain.CloseSeconds; this does not wait for that.
function Curtain.close()
	serial += 1
	gui.Enabled = true
	move(CLOSING, true)
	watch(serial)
end

-- Closed at once, for what could not be seen coming.
function Curtain.cut()
	serial += 1
	gui.Enabled = true
	move(nil, true)
	watch(serial)
end

-- Opens it, after `delay` seconds.
function Curtain.open(delay: number?)
	serial += 1
	local this = serial
	task.delay(delay or 0, function()
		if this ~= serial then
			return
		end
		move(OPENING, false)
		task.wait(OPENING.Time + 0.05)
		if this == serial then
			gui.Enabled = false
		end
	end)
end

-- Closes, does `action` where nobody can see it, and opens again. Comes back when it starts to open.
function Curtain.through(action: () -> ())
	Curtain.close()
	local this = serial
	task.wait(Curtain.CloseSeconds + 0.05)
	action()
	if this == serial then -- otherwise something else has taken over
		Curtain.open(0.1)
	end
end

function Curtain.start()
	gui = Create.screen("Curtain", Theme.Layer.Fade, Enum.ScreenInsets.None)
	gui.Enabled = false
	-- As thick as the stripe of the night's name, which stands exactly on it. The gap is two units.
	for name, stripe in { Top = { Theme.Red, 6, 1 }, Bottom = { Theme.Text, 2, 0 } } do
		local color, height, side = table.unpack(stripe)
		local half = Create.instance("Frame", {
			Name = name,
			Active = true, -- nothing behind it can be pressed
			BackgroundColor3 = Theme.Shade,
			BorderSizePixel = 0,
			Position = OPEN[name],
			Size = UDim2.new(1, 0, 0.5, 1),
			Parent = gui,
		}, {
			Create.instance("Frame", {
				Name = "Stripe",
				AnchorPoint = Vector2.new(0, side),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
			}),
		})
		halves[name] = half
		Responsive.onResize(function()
			local unit = Responsive.scale()
			local gap = math.round(unit) -- offsets are whole numbers, and would be cut off instead of rounded
			half.Stripe.Position = UDim2.new(0, 0, side, if side == 1 then -1 - gap else gap)
			half.Stripe.Size = UDim2.new(1, 0, 0, math.round(height * unit))
		end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Curtain
