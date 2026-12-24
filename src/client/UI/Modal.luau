--[[
	Windows: a title, a way to close, and the world dimmed behind it. Only one is open at a time.

	A window closes with its button, with a tap beside it, or with B on a gamepad, and by itself when its reader
	is in danger. Its height is what it asks for, or what the screen has.

	  Name, Title
	  Width, Height   in units. The height is a maximum
	  Layer           Theme.Layer.Window unless given. Windows in different layers can be open together
	  Tone            "Panel" or "Paper"
	  IsForced        cannot be closed by the player, and stays in danger
	  IsClear         the world behind it is not dimmed, and the window is low so that it can be seen
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(script.Parent.Parent.Audio.Sounds)
local Create = require(script.Parent.Create)
local Motion = require(script.Parent.Motion)
local Responsive = require(script.Parent.Responsive)
local Theme = require(script.Parent.Theme)

local HEADER = 48
local EDGE = 8 -- between a window and the edge of the screen
local CLEAR_SHARE = 0.46 -- of the height, for windows that do not dim the world: so much of it stays in view

local Modal = {}
Modal.__index = Modal

export type Options = {
	Name: string,
	Title: string,
	Width: number,
	Height: number,
	Layer: number?,
	Tone: string?,
	IsForced: boolean?,
	IsClear: boolean?,
}

local windows: { any } = {}
local listeners: { () -> () } = {}

local function changed()
	for _, listener in listeners do
		listener()
	end
end

function Modal.new(options: Options)
	local layer = options.Layer or Theme.Layer.Window
	local isPaper = options.Tone == "Paper"
	local gui = Create.screen(options.Name, layer)
	gui.Enabled = false
	local shade = Create.screen(`{options.Name}Shade`, layer - 1, Enum.ScreenInsets.None)
	shade.Enabled = false
	-- A button, so that nothing behind it can be pressed.
	local dim = Create.instance("TextButton", {
		Name = "Shade",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Shade,
		BackgroundTransparency = if options.IsClear then 1 else Theme.ShadeTransparency,
		BorderSizePixel = 0,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = shade,
	})

	local panel = Create.panel({
		Name = "Panel",
		Fixed = true,
		Gap = 10,
		Tone = options.Tone,
		AnchorPoint = Vector2.new(0.5, if options.IsClear then 1 else 0.5),
		Position = if options.IsClear then UDim2.new(0.5, 0, 1, -EDGE) else UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.Width, options.Height),
		Parent = gui,
	})
	local header = Create.box({
		Name = "Header",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, HEADER),
		Parent = panel,
	})
	Create.stripe({
		Name = "Stripe",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(9, 30),
		Parent = header,
	})
	local title = Create.label({
		Name = "Title",
		Style = "Title",
		Text = options.Title,
		TextColor3 = if isPaper then Theme.Ink else Theme.Text,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 20, 0.5, 0),
		Size = UDim2.new(1, -20 - (if options.IsForced then 0 else 68), 0, 38),
		Parent = header,
	})
	-- What the caller fills: everything under the title.
	local body = Create.box({
		Name = "Body",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 1, -HEADER - 10),
		Parent = panel,
	})

	local self = setmetatable({
		gui = gui,
		panel = panel,
		header = header,
		title = title,
		body = body,
		shade = shade,
		dim = dim,
		layer = layer,
		isForced = options.IsForced == true,
		isPaper = isPaper,
		isClear = options.IsClear == true,
		height = options.Height,
		onClosed = nil :: (() -> ())?,
	}, Modal)

	if not options.IsForced then
		Create.button({
			Name = "Close",
			Kind = if isPaper then "Paper" else "Secondary",
			Icon = "Cross",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(Theme.ButtonHeight, Theme.ButtonHeight),
			Parent = header,
		}).Activated
			:Connect(function()
				self:close()
			end)
		dim.Activated:Connect(function()
			self:close()
		end)
	end
	Responsive.onResize(function()
		self:_resize()
	end, gui)
	table.insert(windows, self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	shade.Parent = playerGui
	gui.Parent = playerGui
	return self
end

function Modal:_resize()
	local most = Responsive.room(self.gui).Y - 2 * EDGE
	if self.isClear then
		most *= CLEAR_SHARE
	end
	local height = math.floor(math.max(200, math.min(self.height, most)))
	self.panel.Size = UDim2.fromOffset(self.panel.Size.X.Offset, height)
end

-- Asks for another height, for windows whose contents change.
function Modal:setHeight(height: number)
	self.height = height
	self:_resize()
end

function Modal:isOpen(): boolean
	return self.gui.Enabled
end

function Modal:open()
	if self.gui.Enabled then
		return
	end
	for _, other in windows do
		if other ~= self and other.layer == self.layer then
			other:close()
		end
	end
	self:_resize()
	self.gui.Enabled = true
	self.shade.Enabled = true
	Sounds.play(if self.isPaper then "Page" else "Open")
	Motion.enter(self.panel, 0, 24)
	if not self.isClear then
		Motion.fadeIn(self.dim, Theme.ShadeTransparency)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(self.panel)
	end
	changed()
end

function Modal:close()
	if not self.gui.Enabled then
		return
	end
	self.gui.Enabled = false
	self.shade.Enabled = false
	Sounds.play("Close")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
	if self.onClosed then
		self.onClosed()
	end
	changed()
end

-- The open window in front of all others.
local function front(): any
	local best = nil
	for _, window in windows do
		if window.gui.Enabled and (not best or window.layer > best.layer) then
			best = window
		end
	end
	return best
end

function Modal.isAnyOpen(): boolean
	return front() ~= nil
end

-- Calls back whenever a window opens or closes.
function Modal.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function Modal.start()
	local player = Players.LocalPlayer
	for _, danger in { "Hunted", "Downed" } do
		player:GetAttributeChangedSignal(danger):Connect(function()
			if player:GetAttribute(danger) then
				for _, window in windows do
					if not window.isForced then
						window:close()
					end
				end
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local window = front()
		if input.KeyCode == Enum.KeyCode.ButtonB and window and not window.isForced then
			window:close()
		end
	end)
	-- What a gamepad has selected gets an amber outline.
	Players.LocalPlayer:WaitForChild("PlayerGui").SelectionImageObject = Create.instance("Frame", {
		Name = "Selection",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, { Create.corner(Theme.CornerSmall), Create.stroke(Theme.Accent, 0, 3) })
end

return Modal
