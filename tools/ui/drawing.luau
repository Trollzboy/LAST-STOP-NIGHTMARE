-- Turns a laid-out interface (tests/layout) into plain data that render.js can draw.
local Layout = require("../../tests/layout")

local enumName = Layout.enumName
local Drawing = {}

local function color(c): { number }
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

local function gradientOf(node)
	local gradient = node:FindFirstChildOfClass("UIGradient")
	if not gradient then
		return nil
	end
	local colors, fades = {}, {}
	for i, key in gradient.Color.Keypoints do
		colors[i] = { key.Time, color(key.Value) }
	end
	for i, key in gradient.Transparency.Keypoints do
		fades[i] = { key.Time, key.Value }
	end
	return { rotation = gradient.Rotation, colors = colors, fades = fades }
end

local function strokesOf(node, scale: number, isText: boolean): (any, any)
	local border, outline = nil, nil
	for _, child in node:GetChildren() do
		if child.ClassName == "UIStroke" and child.Enabled then
			local stroke =
				{ color = color(child.Color), t = child.Transparency, thick = child.Thickness * scale }
			if isText and enumName(child.ApplyStrokeMode) == "Contextual" then
				outline = stroke
			else
				border = stroke
			end
		end
	end
	return border, outline
end

local function draw(item)
	local node, rect = item.object, item.rect
	local corner = node:FindFirstChildOfClass("UICorner")
	local radius = 0
	if corner then
		local short = math.min(rect.w, rect.h)
		radius =
			math.min(corner.CornerRadius.Scale * short + corner.CornerRadius.Offset * item.scale, short / 2)
	end
	local border, outline = strokesOf(node, item.scale, item.text ~= nil)
	local out = {
		name = node.Name,
		class = node.ClassName,
		x = rect.x,
		y = rect.y,
		w = rect.w,
		h = rect.h,
		clip = item.clip,
		fill = color(node.BackgroundColor3),
		t = node.BackgroundTransparency,
		radius = radius,
		rotation = node.Rotation,
		stroke = border,
		gradient = gradientOf(node),
	}
	if item.text and node.Text ~= "" then
		out.text = {
			lines = item.text.lines,
			x = item.box.x,
			y = item.box.y,
			w = item.box.w,
			h = item.box.h,
			color = color(node.TextColor3),
			t = node.TextTransparency,
			em = item.text.em,
			line = item.text.size * node.LineHeight,
			family = item.text.family,
			weight = item.text.weight,
			alignX = enumName(node.TextXAlignment),
			alignY = enumName(node.TextYAlignment),
			truncate = enumName(node.TextTruncate) ~= "None",
			outline = outline or (if node.TextStrokeTransparency < 1
				then { color = color(node.TextStrokeColor3), t = node.TextStrokeTransparency, thick = 1 }
				else nil),
		}
	elseif node.ClassName == "ImageLabel" or node.ClassName == "ImageButton" then
		out.image = { source = node.Image, color = color(node.ImageColor3), t = node.ImageTransparency }
	elseif node.ClassName == "ScrollingFrame" and item.canvas > rect.h + 0.5 then
		out.bar = {
			thick = node.ScrollBarThickness * item.scale,
			color = color(node.ScrollBarImageColor3),
			t = node.ScrollBarImageTransparency,
			share = rect.h / item.canvas,
			from = node.CanvasPosition.Y * item.scale / item.canvas,
		}
	end
	return out
end

-- Roblox turns what is inside a turned object with it, around the middle of that object.
local function turn(out, node, at)
	local parent = node.Parent
	while parent and at[parent] do
		local angle = if parent:IsA("GuiObject") then parent.Rotation else 0
		if angle ~= 0 then
			local rect, a = at[parent], math.rad(angle)
			local px, py = rect.x + rect.w / 2, rect.y + rect.h / 2
			local dx, dy = out.x + out.w / 2 - px, out.y + out.h / 2 - py
			out.x = px + dx * math.cos(a) - dy * math.sin(a) - out.w / 2
			out.y = py + dx * math.sin(a) + dy * math.cos(a) - out.h / 2
			out.rotation += angle
		end
		parent = parent.Parent
	end
end

-- `screens` from Layout.screens, or a list with one Layout.board.
function Drawing.of(screens: { any }): { any }
	local list = {}
	for _, screen in screens do
		local at = {}
		for _, item in screen.items do
			at[item.object] = item.rect
		end
		for _, item in screen.items do
			local out = draw(item)
			turn(out, item.object, at)
			table.insert(list, out)
		end
	end
	return list
end

return Drawing
