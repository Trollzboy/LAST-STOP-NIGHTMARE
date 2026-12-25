--[[
	The loading screen. It is there before anything else of the game, and needs nothing else: only what is in
	this folder.

	It never makes anyone wait. It goes as soon as the client says it is ready (finish), and by itself if that
	never happens, so a mistake elsewhere cannot leave a player here. Only in Studio it stays then, and says which
	mistake it was: the first one of this device, or of the server (see server/Main).
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local TweenService = game:GetService("TweenService")

local Identity = require(script.Parent.Identity)
local Logo = require(script.Parent.Logo)

local make = Identity.make

local LOGO_WIDTH = 408 -- the same as on the title screen, where it goes next
local BOX = 100
local GIVE_UP_SECONDS = 25
local SLOW_SECONDS = 9
local SPEED = 3.5 -- how quickly the clock catches up
local LAST_FRAME = 0.05 -- seconds after a movement, so that its last frame has been seen
local MOVE = TweenInfo.new(0.8, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
local FADE = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LINES = {
	"Most customers are people.",
	"Look at their feet before you look at the till.",
	"Not sure? You may always refuse service.",
	"Cars keep their headlights on.",
	"Nobody who walks in should know your name.",
	"The cameras do not lie. Customers might.",
	"You were hired for nights. Nobody asked why.",
}

local Loading = {}
Loading.LogoWidth = LOGO_WIDTH

local current: any = nil
local problem: string? = nil

-- Puts it on the screen. Only the first call does anything.
function Loading.show()
	if current then
		return
	end
	local gui = make("ScreenGui", {
		Name = "Loading",
		DisplayOrder = 100,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local back = make("Frame", {
		Name = "Back",
		Active = true,
		BackgroundColor3 = Identity.Shade,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	-- What is in units goes into a small box in the middle of the screen, and may be larger than it.
	local scale = make("UIScale", {})
	local middle = make("Frame", {
		Name = "Middle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(BOX, BOX),
		Parent = gui,
	}, { scale })
	local camera = workspace.CurrentCamera
	local function resize()
		scale.Scale = Identity.scale(if camera then camera.ViewportSize.Y else 720)
	end
	resize()
	local logo = Logo.new(LOGO_WIDTH, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -30),
		Parent = middle,
	})
	logo:setShare(0)
	local function text(name: string, y: number, properties: { [string]: any }): TextLabel
		local label = make("TextLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			FontFace = Identity.Font,
			Position = UDim2.new(0.5, 0, 0.5, y),
			Size = UDim2.fromOffset(600, 26),
			TextColor3 = Identity.Muted,
			TextSize = 18,
			Parent = middle,
		})
		for key, value in properties do
			(label :: any)[key] = value
		end
		return label
	end
	local clock = text("Time", 62, {
		FontFace = Identity.Mono,
		Size = UDim2.fromOffset(300, 32),
		TextColor3 = Identity.Accent,
		TextSize = 26,
	})
	local line = text("Line", 104, { Text = LINES[math.random(#LINES)] })
	current = {
		gui = gui,
		back = back,
		scale = scale,
		logo = logo,
		clock = clock,
		line = line,
		goal = 0.15,
		isFinishing = false,
		hasFailed = false,
		resized = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize),
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Only now, so that there is never a moment without either.
	ReplicatedFirst:RemoveDefaultLoadingScreen()

	task.spawn(function()
		local this, waited = current, 0
		while this.gui.Parent and this.logo.share < 1 do
			local dt = task.wait()
			waited += dt
			-- Always a little further, so that it never looks stuck, but never past what is really done.
			local share = this.logo.share + (this.goal - this.logo.share) * math.min(1, dt * SPEED)
			this.logo:setShare(if share > 0.995 then 1 else share)
			if not this.hasFailed then
				clock.Text = logo:timeText()
			end
			if waited > SLOW_SECONDS and not this.isFinishing and not this.hasFailed then
				line.Text = "Still loading. A slow connection can take a little longer."
			end
		end
	end)
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		Loading.reach(0.55)
	end)
	if RunService:IsStudio() then
		ScriptContext.Error:Once(function(message: string)
			problem = message
		end)
	end
	task.delay(GIVE_UP_SECONDS, function()
		local reason = ReplicatedStorage:GetAttribute("StartProblem") or problem
		if RunService:IsStudio() and reason and not current.isFinishing then
			clock.Text = "The game could not start"
			line.Text = reason
			line.TextWrapped = true
			line.TextYAlignment = Enum.TextYAlignment.Top
			line.Size = UDim2.fromOffset(600, 120)
			current.hasFailed = true
		else
			Loading.finish(nil)
		end
	end)
end

-- How far the game is, from 0 to 1.
function Loading.reach(share: number)
	if current then
		current.goal = math.max(current.goal, share)
	end
end

-- Is it still on the screen?
function Loading.isShowing(): boolean
	return current ~= nil and current.gui.Parent ~= nil
end

--[[
	Takes the screen away. With `place`, an empty frame as large as the logo, the logo moves there first.
	Comes back when it is gone.
]]
function Loading.finish(place: GuiObject?)
	local this = current
	if not this or this.isFinishing then
		return
	end
	this.isFinishing = true
	Loading.reach(1)
	for _, label in { this.clock, this.line } do
		TweenService:Create(label, FADE, { TextTransparency = 1 }):Play()
	end
	while this.logo.share < 1 do
		this.goal = 1.2 -- the last bit goes quickly
		task.wait()
	end
	if place and place:IsDescendantOf(game) and not GuiService.ReducedMotionEnabled then
		local logo = this.logo.frame
		local from = logo.AbsolutePosition + logo.AbsoluteSize / 2
		local to = place.AbsolutePosition + place.AbsoluteSize / 2
		-- As a share of the box, because offsets are whole numbers.
		local step = (to - from) / this.scale.Scale / BOX
		TweenService:Create(logo, MOVE, { Position = logo.Position + UDim2.fromScale(step.X, step.Y) }):Play()
		TweenService:Create(this.back, MOVE, { BackgroundTransparency = 1 }):Play()
		task.wait(MOVE.Time + LAST_FRAME)
	else
		TweenService:Create(this.back, FADE, { BackgroundTransparency = 1 }):Play()
		this.logo:fade(FADE)
		task.wait(FADE.Time + LAST_FRAME)
	end
	if this.resized then
		this.resized:Disconnect()
	end
	this.gui:Destroy()
end

return Loading
