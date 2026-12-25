--[[
	The building blocks of the interface: panels, text, buttons, meters and so on, all drawn with the tokens in
	Theme. See docs/UI.md.

	Sizes are fixed or worked out here (see `fit`). AutomaticSize is only for text in scrolling lists, because
	Roblox does not always get it right together with UIScale and size limits.
]]
local GuiService = game:GetService("GuiService")

local Sounds = require(script.Parent.Parent.Audio.Sounds)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Responsive = require(script.Parent.Responsive)
local Theme = require(script.Parent.Theme)

local Create = {}

type Properties = { [string]: any }

function Create.instance(className: string, properties: Properties, children: { Instance }?): any
	local instance = Instance.new(className)
	for name, value in properties do
		if name ~= "Parent" then
			(instance :: any)[name] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end

-- `properties` win over `defaults`. The keys in `own` are not Roblox properties, so they are left out.
local function build(
	className: string,
	defaults: Properties,
	properties: Properties,
	own: { string },
	children: { Instance }?
): any
	local all = table.clone(defaults)
	for name, value in properties do
		all[name] = value
	end
	for _, name in own do
		all[name] = nil
	end
	return Create.instance(className, all, children)
end

---------------------------------------------------------------- small parts

function Create.corner(units: number): UICorner
	return Create.instance("UICorner", { CornerRadius = UDim.new(0, units) })
end

function Create.stroke(color: Color3, transparency: number, thickness: number?): UIStroke
	return Create.instance("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- around the box, never around the letters
		Color = color,
		Transparency = transparency,
		Thickness = thickness or 1.25,
	})
end

function Create.padding(top: number, side: number, bottom: number?): UIPadding
	return Create.instance("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, side),
		PaddingRight = UDim.new(0, side),
	})
end

function Create.list(gap: number, isAcross: boolean?): UIListLayout
	return Create.instance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if isAcross then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
	})
end

-- How see-through what is always on the screen is. Players can ask Roblox for less of that.
function Create.hudTransparency(): number
	return Theme.HudTransparency * GuiService.PreferredTransparency
end

-- An invisible box to put things in.
function Create.box(properties: Properties, children: { Instance }?): Frame
	return build("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0 }, properties, {}, children)
end

--[[
	Keeps a frame exactly as high as what it shows, for frames with a UIListLayout from top to bottom.
	Children need a height in units; those that are not visible do not count.
]]
function Create.fit(frame: Frame)
	local list = frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local padding = frame:FindFirstChildOfClass("UIPadding")
	local edges = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
	local function refresh()
		local height, count = 0, 0
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				height += child.Size.Y.Offset
				count += 1
			end
		end
		height += edges + list.Padding.Offset * math.max(0, count - 1)
		frame.Size = UDim2.new(frame.Size.X, UDim.new(0, height))
	end
	local function watch(child: Instance)
		if child:IsA("GuiObject") then
			child:GetPropertyChangedSignal("Visible"):Connect(refresh)
			child:GetPropertyChangedSignal("Size"):Connect(refresh)
			refresh()
		end
	end
	frame.ChildAdded:Connect(watch)
	frame.ChildRemoved:Connect(refresh)
	for _, child in frame:GetChildren() do
		watch(child)
	end
	refresh()
end

---------------------------------------------------------------- surfaces

--[[
	A dark panel, stacked top to bottom and as high as what is in it.
	  Tone   "Panel" (default), "Raised" or "Paper"
	  Gap    between the children
	  Fixed  true if the caller sets the height
	  Free   true if the caller also puts the children in place: no stacking and no padding
]]
function Create.panel(properties: Properties): Frame
	local tone = properties.Tone or "Panel"
	local isPaper, isFree = tone == "Paper", properties.Free == true
	local clear = if tone == "Panel" then Theme.PanelTransparency else 0
	local panel = build(
		"Frame",
		{
			BackgroundColor3 = if isPaper
				then Theme.Paper
				elseif tone == "Raised" then Theme.Raised
				else Theme.Panel,
			BackgroundTransparency = clear * GuiService.PreferredTransparency,
			BorderSizePixel = 0,
			Active = true, -- a tap on a panel stays on the panel
		},
		properties,
		{ "Tone", "Gap", "Fixed", "Free", "Parent" },
		{
			Create.corner(Theme.Corner),
			Create.stroke(if isPaper then Theme.InkMuted else Theme.Line, Theme.LineTransparency),
			-- Lit from above, just enough to not look flat.
			Create.instance("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 214, 220)),
			}),
		}
	)
	if not isFree then
		Create.padding(Theme.Pad, Theme.Pad).Parent = panel
		Create.list(properties.Gap or Theme.Gap).Parent = panel
		if not properties.Fixed then
			Create.fit(panel)
		end
	end
	panel.Parent = properties.Parent
	return panel
end

-- The station's stripe: red and cream, like the edge of the canopy. It marks a title.
function Create.stripe(properties: Properties): Frame
	return Create.box(properties, {
		Create.instance("Frame", {
			Name = "Red",
			BackgroundColor3 = Theme.Red,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 5, 1, 0),
		}),
		Create.instance("Frame", {
			Name = "Cream",
			BackgroundColor3 = Theme.Text,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(7, 0),
			Size = UDim2.new(0, 2, 1, 0),
		}),
	})
end

function Create.divider(order: number, parent: Instance): Frame
	return Create.instance("Frame", {
		Name = "Divider",
		LayoutOrder = order,
		BackgroundColor3 = Theme.Line,
		BackgroundTransparency = Theme.LineTransparency,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Parent = parent,
	})
end

---------------------------------------------------------------- text

-- Style: one of Theme.Styles. The label is one line of it high unless Size says otherwise.
function Create.label(properties: Properties): TextLabel
	local style = Theme.Styles[properties.Style or "Body"]
	return build("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = style.FontFace,
		TextColor3 = style.TextColor3 or Theme.Text,
		TextSize = style.TextSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, style.Height),
	}, properties, { "Style" })
end

-- A paragraph in a scrolling list: as high as its text.
function Create.paragraph(properties: Properties): TextLabel
	local all = table.clone(properties)
	all.TextWrapped = true
	all.TextTruncate = Enum.TextTruncate.None
	all.AutomaticSize = Enum.AutomaticSize.Y
	all.Size = UDim2.new(1, 0, 0, 0)
	return Create.label(all)
end

-- A small coloured tag with a word in it.
function Create.chip(properties: Properties): TextLabel
	local tone = properties.Tone or Theme.Muted
	return build("TextLabel", {
		Name = "Chip",
		BackgroundColor3 = tone:Lerp(Theme.Sunk, 0.8),
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		TextColor3 = tone,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromOffset(100, 28),
	}, properties, { "Tone" }, { Create.corner(Theme.CornerSmall), Create.padding(0, 8) })
end

function Create.setChip(chip: TextLabel, text: string, tone: Color3)
	chip.Text = text
	chip.TextColor3 = tone
	chip.BackgroundColor3 = tone:Lerp(Theme.Sunk, 0.8)
end

---------------------------------------------------------------- buttons

type Look = {
	fill: Color3,
	hover: Color3,
	press: Color3,
	text: Color3,
	line: Color3,
	edge: number,
}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local function solid(fill: Color3, text: Color3): Look
	return {
		fill = fill,
		hover = fill:Lerp(WHITE, 0.22),
		press = fill:Lerp(BLACK, 0.22),
		text = text,
		line = WHITE,
		edge = 0.8,
	}
end

--[[
	  Primary    the one thing to do here
	  Secondary  everything else
	  Danger     cannot be taken back
	  Quiet      closes or leaves
	  Selected   is on, or its panel is open
	  Paper      on paper
]]
local LOOKS: { [string]: Look } = {
	Primary = solid(Theme.Accent, Theme.OnAccent),
	Danger = solid(Theme.Red, Theme.OnRed),
	Paper = {
		fill = Theme.PaperRaised,
		hover = Theme.PaperRaised:Lerp(WHITE, 0.3),
		press = Theme.PaperRaised:Lerp(BLACK, 0.15),
		text = Theme.Ink,
		line = Theme.Ink,
		edge = 0.6,
	},
	Secondary = {
		fill = Theme.Raised,
		hover = Theme.RaisedHover,
		press = Theme.Sunk,
		text = Theme.Text,
		line = Theme.Line,
		edge = 0.8,
	},
	Quiet = {
		fill = Theme.Panel,
		hover = Theme.Raised,
		press = Theme.Sunk,
		text = Theme.Text,
		line = Theme.Line,
		edge = 0.88,
	},
	Selected = {
		fill = Theme.Raised,
		hover = Theme.RaisedHover,
		press = Theme.Sunk,
		text = Theme.Accent,
		line = Theme.Accent,
		edge = 0.2,
	},
}

local function paint(button: TextButton, seconds: number)
	local look = LOOKS[button:GetAttribute("Kind")]
	local state, isOff = button.GuiState, not button.Interactable
	local fill = if state == Enum.GuiState.Press
		then look.press
		elseif state == Enum.GuiState.Hover then look.hover
		else look.fill
	local text = look.text
	if isOff then
		fill, text = Theme.Panel, Theme.Muted
	end
	text = button:GetAttribute("Tone") or text
	button.TextColor3 = text
	local icon = button:FindFirstChild("Icon")
	if icon then
		Icons.set(icon :: Frame, icon:GetAttribute("Icon"), text)
	end
	local line = button:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color = if isOff then Theme.Line else look.line
	line.Transparency = if isOff
		then 0.9
		elseif state == Enum.GuiState.Hover then look.edge * 0.5
		else look.edge
	if seconds > 0 then
		Motion.to(button, seconds, { BackgroundColor3 = fill })
	else
		button.BackgroundColor3 = fill
	end
end

--[[
	A button that shows when it is pointed at, pressed or switched off.
	  Kind   one of the looks above. Change it later with setKind
	  Icon   a name from Icons, drawn at the left, or in the middle when Text is not given
	  Interactable = false switches it off
]]
function Create.button(properties: Properties): TextButton
	local iconName = properties.Icon
	local isIconOnly = iconName ~= nil and properties.Text == nil
	local button = build(
		"TextButton",
		{
			BorderSizePixel = 0,
			AutoButtonColor = false, -- the states are drawn here
			FontFace = Theme.Display,
			Text = "",
			TextSize = 22,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		},
		properties,
		{ "Kind", "Icon", "Parent" },
		{
			Create.corner(Theme.CornerSmall),
			Create.stroke(Theme.Line, 0.8),
		}
	)
	if iconName and isIconOnly then
		Icons.new(iconName, 24, Theme.Text, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}).Parent =
			button
	else
		Create.instance("UIPadding", {
			PaddingLeft = UDim.new(0, if iconName then 40 else 8),
			PaddingRight = UDim.new(0, 8),
			Parent = button,
		})
		if iconName then
			Icons.new(iconName, 22, Theme.Text, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, -28, 0.5, 0), -- in the room the padding leaves
			}).Parent =
				button
		end
	end
	button:SetAttribute("Kind", properties.Kind or "Secondary")
	paint(button, 0)
	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		paint(button, Theme.Quick)
	end)
	button:GetPropertyChangedSignal("Interactable"):Connect(function()
		paint(button, 0)
	end)
	button.Activated:Connect(Sounds.press)
	button.Parent = properties.Parent
	return button
end

-- A button with its icon above a small Label.
function Create.tile(properties: Properties): TextButton
	local all = table.clone(properties)
	all.Label = nil
	local tile = Create.button(all)
	local icon = tile:FindFirstChild("Icon") :: Frame
	icon.Position = UDim2.new(0.5, 0, 0, 20)
	local label = Create.label({
		Name = "Label",
		Style = "Small",
		Text = properties.Label,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -5),
		Parent = tile,
	})
	local function matchLabel()
		label.TextColor3 = tile.TextColor3
	end
	tile:GetPropertyChangedSignal("TextColor3"):Connect(matchLabel)
	matchLabel()
	return tile
end

-- `tone` is another colour for the letters and the icon, for a button that says how something ended.
function Create.setKind(button: TextButton, kind: string, tone: Color3?)
	button:SetAttribute("Kind", kind)
	button:SetAttribute("Tone", tone)
	paint(button, 0)
end

--[[
	One line of news on a dark bar, with an icon at the left. Set it with setBanner.
	The outline has the colour of the letters, so it stands out from ordinary panels.
]]
function Create.banner(properties: Properties): TextLabel
	return build(
		"TextLabel",
		{
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency * GuiService.PreferredTransparency,
			BorderSizePixel = 0,
			FontFace = Theme.FontBold,
			TextColor3 = Theme.Text,
			TextSize = 17,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.fromOffset(330, 38),
		},
		properties,
		{},
		{
			Create.corner(Theme.CornerSmall),
			Create.stroke(Theme.Text, 0.5),
			Create.instance("UIPadding", { PaddingLeft = UDim.new(0, 40), PaddingRight = UDim.new(0, 14) }),
			Icons.new("Info", 22, Theme.Text, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, -28, 0.5, 0),
			}),
		}
	)
end

function Create.setBanner(banner: TextLabel, text: string, iconName: string, color: Color3)
	banner.Text = text
	banner.TextColor3 = color
	Icons.set(banner:FindFirstChild("Icon") :: Frame, iconName, color);
	(banner:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = color
end

-- A row that shares its width between `count` buttons.
function Create.row(properties: Properties, count: number): Frame
	local gap = Theme.Gap
	return build(
		"Frame",
		{
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		},
		properties,
		{},
		{
			Create.instance("UIGridLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				CellPadding = UDim2.fromOffset(gap, gap),
				-- Offsets are whole numbers, so round down: one pixel too many moves the last button to a new row.
				CellSize = UDim2.new(1 / count, -math.ceil(gap * (count - 1) / count), 1, 0),
			}),
		}
	)
end

---------------------------------------------------------------- showing amounts

-- A bar that fills from the left. Set it with setMeter.
function Create.meter(properties: Properties): Frame
	local color = properties.Color or Theme.Accent
	return build(
		"Frame",
		{
			Name = "Meter",
			BackgroundColor3 = Theme.Sunk,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 6),
		},
		properties,
		{ "Color" },
		{
			Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Create.instance("Frame", {
				Name = "Fill",
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(0, 1),
			}, { Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		}
	)
end

function Create.setMeter(meter: Frame, share: number, color: Color3?)
	local fill = meter:FindFirstChild("Fill") :: Frame
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	if color then
		fill.BackgroundColor3 = color
	end
end

-- A small number at the corner of a button: so many things to do behind it. Set it with setBadge.
function Create.badge(parent: GuiObject): TextLabel
	return build("TextLabel", {
		Name = "Badge",
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.OnAccent,
		TextSize = 16,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(22, 22),
		Visible = false,
		ZIndex = 2,
		Parent = parent,
	}, {}, {}, { Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end

function Create.setBadge(badge: TextLabel, count: number)
	badge.Visible = count > 0
	badge.Text = if count > 9 then "9+" else tostring(count)
end

-- A key on a keyboard, to show what to press.
function Create.keycap(properties: Properties): TextLabel
	return build("TextLabel", {
		Name = "Key",
		BackgroundColor3 = Theme.Text,
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Panel,
		TextSize = 16,
		Size = UDim2.fromOffset(22, 22),
	}, properties, {}, { Create.corner(4) })
end

-- A player's face, with the first letter of their name behind it for when there is no picture.
function Create.avatar(player: Player, size: number, properties: Properties): Frame
	local letter = player.DisplayName:sub(1, (utf8.offset(player.DisplayName, 2) or 2) - 1):upper()
	return build(
		"Frame",
		{
			Name = "Avatar",
			BackgroundColor3 = Theme.RaisedHover,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(size, size),
		},
		properties,
		{},
		{
			Create.corner(Theme.CornerSmall),
			Create.label({
				Name = "Letter",
				Style = "Heading",
				Text = letter,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
			}),
			Create.instance("ImageLabel", {
				Name = "Face",
				BackgroundTransparency = 1,
				Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
				Size = UDim2.fromScale(1, 1),
			}, { Create.corner(Theme.CornerSmall) }),
		}
	)
end

---------------------------------------------------------------- lists

-- A list that scrolls when it is longer than its height. `Gap` between the entries.
function Create.scroll(properties: Properties): ScrollingFrame
	return build(
		"ScrollingFrame",
		{
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Theme.Muted,
		},
		properties,
		{ "Gap" },
		{
			Create.list(properties.Gap or Theme.Gap),
			-- Room for the scroll bar, and for the outline of the entries.
			Create.instance("UIPadding", {
				PaddingTop = UDim.new(0, 2),
				PaddingBottom = UDim.new(0, 2),
				PaddingLeft = UDim.new(0, 2),
				PaddingRight = UDim.new(0, 14),
			}),
		}
	)
end

---------------------------------------------------------------- in the world

--[[
	Something that hangs in the world: the same size on the screen from near and far, a little larger on large
	screens, and never darker in the dark.
]]
function Create.board(properties: Properties): BillboardGui
	local scale = math.max(1, Responsive.scale())
	local size = properties.Size
	local board = build(
		"BillboardGui",
		{ LightInfluence = 0, ResetOnSpawn = false },
		properties,
		{ "Size", "Parent" },
		{ Create.instance("UIScale", { Scale = scale }) }
	)
	board.Size = UDim2.fromOffset(size.X.Offset * scale, size.Y.Offset * scale)
	board.Parent = properties.Parent
	return board
end

-- A line of text floating above a part, seen through walls. `lift` is studs above the part.
function Create.marker(
	name: string,
	part: BasePart,
	color: Color3,
	lift: number,
	iconName: string,
	width: number?
): BillboardGui
	local marker = Create.board({
		Name = name,
		Adornee = part,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(width or 240, 36),
		StudsOffsetWorldSpace = Vector3.new(0, lift, 0),
		Parent = part,
	})
	Create.instance("TextLabel", {
		Name = "Text",
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		TextColor3 = color,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -4, 1, -4),
		Position = UDim2.fromOffset(2, 2),
		Parent = marker,
	}, {
		Create.corner(Theme.CornerSmall),
		Create.stroke(color, 0.5),
		Create.instance("UIPadding", { PaddingLeft = UDim.new(0, 32), PaddingRight = UDim.new(0, 8) }),
		Icons.new(iconName, 20, color, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -24, 0.5, 0),
		}),
	})
	return marker
end

---------------------------------------------------------------- screens

--[[
	A ScreenGui whose contents shrink on small screens and grow slightly on large ones. Parent it when it is ready.
	`insets`: by default it starts below Roblox's top bar. DeviceSafeInsets uses the whole screen without the
	notches, so nothing may go to the top left; None is for backgrounds.
]]
function Create.screen(name: string, layer: number, insets: Enum.ScreenInsets?): ScreenGui
	local gui = Create.instance("ScreenGui", {
		Name = name,
		DisplayOrder = layer,
		ResetOnSpawn = false,
		ScreenInsets = insets or Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	if insets ~= Enum.ScreenInsets.None then
		Responsive.track(Create.instance("UIScale", { Parent = gui }))
	end
	return gui
end

return Create
