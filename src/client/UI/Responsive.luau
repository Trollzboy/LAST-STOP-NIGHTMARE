-- Keeps UIScale objects matched to the screen height, including rotation and window resizing.
local Responsive = {}

local DESIGN_HEIGHT = 720
local MIN_SCALE = 0.75 -- a 60 px button stays above the 44 px touch minimum
local MAX_SCALE = 1.3

local scales: { UIScale } = {}

local function scaleFor(height: number): number
	return math.clamp(height / DESIGN_HEIGHT, MIN_SCALE, MAX_SCALE)
end

local function refresh()
	local camera = workspace.CurrentCamera
	if camera then
		for _, scale in scales do
			scale.Scale = scaleFor(camera.ViewportSize.Y)
		end
	end
end

function Responsive.track(scale: UIScale)
	table.insert(scales, scale)
	refresh()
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
