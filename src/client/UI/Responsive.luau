--[[
	Turns UI units into pixels. A screen is designed about 720 units high; UIScale objects shrink it on phones
	and grow it on large monitors. Also tells how many units there are, so that windows can be cut to size.
]]
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local Identity = require(ReplicatedFirst:WaitForChild("First").Identity)

local Responsive = {}

local COMPACT_BELOW = 620 -- units high: phones

local scales: { UIScale } = {}
local listeners: { () -> () } = {}

-- The whole screen, in pixels.
function Responsive.viewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

function Responsive.scale(): number
	return Identity.scale(Responsive.viewport().Y)
end

-- A phone, or a window that is just as low.
function Responsive.isCompact(): boolean
	return Responsive.viewport().Y / Responsive.scale() < COMPACT_BELOW
end

-- The size of a screen in units, without the parts Roblox and notches take from it.
function Responsive.room(gui: ScreenGui): Vector2
	local size = gui.AbsoluteSize
	if size.Y < 1 then -- not on the screen yet
		size = Responsive.viewport() - Vector2.new(0, 58)
	end
	return size / Responsive.scale()
end

local function refresh()
	local scale = Responsive.scale()
	for _, item in scales do
		item.Scale = scale
	end
	for _, listener in listeners do
		listener()
	end
end

function Responsive.track(scale: UIScale)
	table.insert(scales, scale)
	scale.Scale = Responsive.scale()
end

-- Calls back now, and whenever the size of the screen changes. `gui` when its own size matters.
function Responsive.onResize(listener: () -> (), gui: ScreenGui?)
	table.insert(listeners, listener)
	if gui then
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(listener)
	end
	listener()
end

function Responsive.start()
	local connection: RBXScriptConnection? = nil
	local function watchCamera()
		if connection then
			connection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		connection = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

return Responsive
