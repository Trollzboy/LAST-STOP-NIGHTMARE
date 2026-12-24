--[[
	Works out where everything in the interface is on a given device, the way Roblox lays it out: lists, grids,
	padding, automatic sizes, scaling, scrolling, safe areas and wrapped text. Reads the interface the real
	client code has built. Used by tests/ui and by tools/ui to draw pictures.

	What it does NOT know: exact text rendering. Letter widths come from the same fonts (fontwidths), but
	Roblox may round differently, so tests leave some room.
]]
local roblox = require("@lune/roblox")
local FontWidths = require("./fontwidths")

local Layout = {}

--[[
	Sizes in pixels.
	  top      how much of the top Roblox keeps for its own buttons, in screens that do not opt out
	  cluster  how far its buttons reach from the left
	  left, right, bottom   notches and rounded corners
	  jump     the jump button: size, and distance from the right and the bottom
]]
Layout.Devices = {
	SmallPhone = { width = 667, height = 375, top = 58, cluster = 164, jump = { 70, 95, 90 } },
	Phone = {
		width = 844,
		height = 390,
		top = 58,
		cluster = 164,
		left = 47,
		right = 47,
		bottom = 21,
		jump = { 70, 95, 90 },
	},
	Tablet = { width = 1024, height = 768, top = 58, cluster = 164, jump = { 120, 170, 210 } },
	Laptop = { width = 1366, height = 768, top = 58, cluster = 164 },
	Desktop = { width = 1920, height = 1080, top = 58, cluster = 164 },
	-- The hardest of `More`: the smallest phone still in use, a window that is not on the whole screen, a sofa.
	SmallAndroid = { width = 640, height = 360, top = 58, cluster = 164, jump = { 70, 95, 90 } },
	Window = { width = 800, height = 600, top = 58, cluster = 164 },
	Console = { width = 1920, height = 1080, top = 58, cluster = 164, gamepad = true },
}

-- More sizes, for tools/ui/audit. They passed when they were last tried, except for the smallest: see docs/QA.md.
Layout.More = {
	Phone4Inch = { width = 568, height = 320, jump = { 70, 95, 90 } },
	TallAndroid = { width = 915, height = 412, left = 32, bottom = 16, jump = { 70, 95, 90 } },
	LargePhone = { width = 932, height = 430, left = 59, right = 59, bottom = 21, jump = { 70, 95, 90 } },
	WidePhone = { width = 1000, height = 412, left = 40, right = 40, bottom = 16, jump = { 70, 95, 90 } },
	SmallTablet = { width = 1133, height = 744, bottom = 20, jump = { 120, 170, 210 } },
	LargeTablet = { width = 1366, height = 1024, bottom = 20, jump = { 120, 170, 210 } },
	Foldable = { width = 1104, height = 884, jump = { 120, 170, 210 } },
	SmallLaptop = { width = 1280, height = 720 },
	Monitor1440 = { width = 2560, height = 1440 },
	Ultrawide = { width = 3440, height = 1440 },
	Monitor4K = { width = 3840, height = 2160 },
}
for _, device in Layout.More do
	device.top, device.cluster = 58, 164
end

-- What the test engine needs to know about a device.
function Layout.insets(device)
	return {
		top = device.top,
		left = device.left or 0,
		right = device.right or 0,
		bottom = device.bottom or 0,
	}
end
function Layout.input(device)
	local input = roblox.Enum.PreferredInput
	return if device.gamepad then input.Gamepad elseif device.jump then input.Touch else input.KeyboardAndMouse
end

export type Rect = { x: number, y: number, w: number, h: number }

---------------------------------------------------------------- text

local function enumName(item): string
	return (tostring(item):match("%.([%w_]+)%)?>?$")) or tostring(item)
end
Layout.enumName = enumName

local WEIGHTS = { Thin = 100, ExtraLight = 200, Light = 300, Regular = 400, Medium = 500, SemiBold = 600 }
WEIGHTS.Bold, WEIGHTS.ExtraBold, WEIGHTS.Heavy = 700, 800, 900

local function fontOf(object): (any, string, number)
	local face = object.FontFace
	local family = face.Family:match("([%w]+)%.json$")
	local weight = WEIGHTS[enumName(face.Weight)]
	local best, gap = nil, math.huge
	for key, widths in FontWidths do
		local name, w = key:match("^(.-)/(%d+)$")
		if name == family and math.abs(tonumber(w) - weight) < gap then
			best, gap = widths, math.abs(tonumber(w) - weight)
		end
	end
	assert(best, `{object:GetFullName()}: tests/fontwidths has no {family}`)
	return best, family, weight
end

local function widthOf(text: string, font, em: number): number
	local total = 0
	for _, code in utf8.codes(text) do
		local width = if code >= 32 and code < 127 then font.Ascii[code - 31] else font.More[utf8.char(code)]
		total += width or 600
	end
	return total / 1000 * em
end

-- Breaks text into lines no wider than `width`.
local function wrap(text: string, font, em: number, width: number): { string }
	local lines = {}
	for paragraph in (text .. "\n"):gmatch("(.-)\n") do
		local line = ""
		for word in paragraph:gmatch("%S+") do
			local longer = if line == "" then word else line .. " " .. word
			if line ~= "" and widthOf(longer, font, em) > width then
				table.insert(lines, line)
				line = word
			else
				line = longer
			end
		end
		table.insert(lines, line)
	end
	return lines
end

-- The lines of a label with a fixed size, and how much room the widest needs, in pixels.
function Layout.lines(label): ({ string }, number)
	local font = fontOf(label)
	local em = label.TextSize * font.Em
	local lines = { label.Text }
	if label.TextWrapped then
		lines = wrap(label.Text, font, em, label.Size.X.Offset)
	end
	local widest = 0
	for _, line in lines do
		widest = math.max(widest, widthOf(line, font, em))
	end
	return lines, widest
end

---------------------------------------------------------------- solving

local TEXT = { TextLabel = true, TextButton = true, TextBox = true }

local Solver = {}
Solver.__index = Solver

local function first(node, className: string)
	return node:FindFirstChildOfClass(className)
end

local function px(udim, parent: number, scale: number): number
	return udim.Scale * parent + udim.Offset * scale
end

local function padding(node, w: number, h: number, scale: number): (number, number, number, number)
	local pad = first(node, "UIPadding")
	if not pad then
		return 0, 0, 0, 0
	end
	return px(pad.PaddingLeft, w, scale),
		px(pad.PaddingRight, w, scale),
		px(pad.PaddingTop, h, scale),
		px(pad.PaddingBottom, h, scale)
end

local function visibleChildren(node): { any }
	local found = {}
	for i, child in node:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			table.insert(found, { object = child, index = i })
		end
	end
	return found
end

local function inOrder(node, layout): { any }
	local children = visibleChildren(node)
	local byName = enumName(layout.SortOrder) == "Name"
	table.sort(children, function(a, b)
		if byName and a.object.Name ~= b.object.Name then
			return a.object.Name < b.object.Name
		elseif not byName and a.object.LayoutOrder ~= b.object.LayoutOrder then
			return a.object.LayoutOrder < b.object.LayoutOrder
		end
		return a.index < b.index
	end)
	local objects = {}
	for i, child in children do
		objects[i] = child.object
	end
	return objects
end

-- The text of a label at this width: its lines, and the room they need.
function Solver:text(object, width: number, scale: number)
	local font, family, weight = fontOf(object)
	local size = object.TextSize * scale + self.growth
	local limit = first(object, "UITextSizeConstraint")
	if limit then
		size = math.min(size, limit.MaxTextSize * scale)
	end
	local em = size * font.Em
	local wraps = object.TextWrapped
	local lines = if object.Text == ""
		then {}
		else wrap(object.Text, font, em, if wraps then width + 0.01 else math.huge)
	local widest = 0
	for _, line in lines do
		widest = math.max(widest, widthOf(line, font, em))
	end
	return {
		lines = lines,
		w = widest,
		h = #lines * size * object.LineHeight,
		size = size,
		em = em,
		family = family,
		weight = weight,
	}
end

-- How much room the children need inside a box of this size.
function Solver:content(node, w: number, h: number, scale: number): (number, number)
	local list, grid = first(node, "UIListLayout"), first(node, "UIGridLayout")
	if list then
		local isAcross = enumName(list.FillDirection) == "Horizontal"
		local gap = px(list.Padding, if isAcross then w else h, scale)
		local along, across, count = 0, 0, 0
		for _, child in inOrder(node, list) do
			local cw, ch = self:measure(child, w, h, scale)
			along += if isAcross then cw else ch
			across = math.max(across, if isAcross then ch else cw)
			count += 1
		end
		along += gap * math.max(0, count - 1)
		if isAcross then
			return along, across
		end
		return across, along
	elseif grid then
		local cells = self:grid(node, grid, w, h, scale)
		return cells.w, cells.h
	end
	local right, bottom = 0, 0
	for _, child in visibleChildren(node) do
		local cw, ch = self:measure(child.object, w, h, scale)
		local at, anchor = child.object.Position, child.object.AnchorPoint
		right = math.max(right, px(at.X, w, scale) - anchor.X * cw + cw)
		bottom = math.max(bottom, px(at.Y, h, scale) - anchor.Y * ch + ch)
	end
	return right, bottom
end

function Solver:grid(node, grid, w: number, h: number, scale: number)
	local cw, ch = px(grid.CellSize.X, w, scale), px(grid.CellSize.Y, h, scale)
	local gx, gy = px(grid.CellPadding.X, w, scale), px(grid.CellPadding.Y, h, scale)
	local children = inOrder(node, grid)
	-- Offsets are whole numbers in Roblox, so a cell can be up to a pixel off.
	local columns = math.max(1, math.floor((w + gx + 0.02) / (cw + gx)))
	if grid.FillDirectionMaxCells > 0 then
		columns = math.min(columns, grid.FillDirectionMaxCells)
	end
	local rows = math.ceil(#children / columns)
	return {
		children = children,
		columns = columns,
		cw = cw,
		ch = ch,
		gx = gx,
		gy = gy,
		w = math.min(#children, columns) * (cw + gx) - gx,
		h = math.max(0, rows * (ch + gy) - gy),
	}
end

-- The size of an object inside a parent with this much room.
function Solver:measure(node, parentW: number, parentH: number, scale: number): (number, number)
	local known = self.known[node]
	if known and known[1] == parentW and known[2] == parentH then
		return known[3], known[4]
	end
	local own = first(node, "UIScale")
	local inner = scale * (own and own.Scale or 1)
	local w = px(node.Size.X, parentW, scale) * inner / scale
	local h = px(node.Size.Y, parentH, scale) * inner / scale
	local limits = first(node, "UISizeConstraint")
	local function limit()
		if limits then
			w = math.clamp(w, limits.MinSize.X * inner, math.max(limits.MinSize.X, limits.MaxSize.X) * inner)
			h = math.clamp(h, limits.MinSize.Y * inner, math.max(limits.MinSize.Y, limits.MaxSize.Y) * inner)
		end
	end
	local auto = enumName(node.AutomaticSize)
	if auto ~= "None" and node.ClassName ~= "ScrollingFrame" then
		local growsX, growsY = auto:find("X") ~= nil, auto:find("Y") ~= nil
		local l, r, t, b = padding(node, w, h, inner)
		local needW, needH = self:content(node, w - l - r, h - t - b, inner)
		if TEXT[node.ClassName] then
			local room = if growsX
				then (if limits then limits.MaxSize.X * inner - l - r else math.huge)
				else w - l - r
			local text = self:text(node, room, inner)
			needW, needH = math.max(needW, text.w), math.max(needH, text.h)
		end
		if growsX then
			w = math.max(w, needW + l + r)
		end
		if growsY then
			h = math.max(h, needH + t + b)
		end
	end
	limit()
	local ratio = first(node, "UIAspectRatioConstraint")
	if ratio then
		if w / h > ratio.AspectRatio then
			w = h * ratio.AspectRatio
		else
			h = w / ratio.AspectRatio
		end
	end
	self.known[node] = { parentW, parentH, w, h }
	return w, h
end

local function overlap(a: Rect, b: Rect?): Rect
	if not b then
		return a
	end
	local x, y = math.max(a.x, b.x), math.max(a.y, b.y)
	return {
		x = x,
		y = y,
		w = math.max(0, math.min(a.x + a.w, b.x + b.w) - x),
		h = math.max(0, math.min(a.y + a.h, b.y + b.h) - y),
	}
end
Layout.overlap = overlap

-- Where a list puts its children: { object, x, y, w, h }
function Solver:list(node, list, x: number, y: number, w: number, h: number, scale: number)
	local isAcross = enumName(list.FillDirection) == "Horizontal"
	local room, depth = if isAcross then w else h, if isAcross then h else w
	local gap = px(list.Padding, room, scale)
	local items, used, grows = {}, 0, 0
	local flex = enumName(if isAcross then list.HorizontalFlex else list.VerticalFlex)
	local crossFlex = enumName(if isAcross then list.VerticalFlex else list.HorizontalFlex)
	for i, child in inOrder(node, list) do
		local cw, ch = self:measure(child, w, h, scale)
		local item = first(child, "UIFlexItem")
		local mode = item and enumName(item.FlexMode)
		local grow = if mode == "Fill" or mode == "Grow" or flex == "Fill" then 1 else 0
		local along, across = if isAcross then cw else ch, if isAcross then ch else cw
		if crossFlex == "Fill" or enumName(list.ItemLineAlignment) == "Stretch" then
			across = depth
		end
		items[i] = { object = child, along = along, across = across, grow = grow }
		used += along
		grows += grow
	end
	used += gap * math.max(0, #items - 1)
	local spare = room - used
	if grows > 0 then
		for _, item in items do
			item.along = math.max(0, item.along + spare * item.grow / grows)
		end
		spare = 0
	elseif flex == "SpaceBetween" and #items > 1 then
		gap += spare / (#items - 1)
		spare = 0
	end
	local function start(alignment: string, free: number): number
		if alignment == "Center" then
			return free / 2
		elseif alignment == "Right" or alignment == "Bottom" then
			return free
		end
		return 0
	end
	local ax, ay = enumName(list.HorizontalAlignment), enumName(list.VerticalAlignment)
	local line = enumName(list.ItemLineAlignment)
	local at = start(if isAcross then ax else ay, spare)
	local placed = {}
	for i, item in items do
		local side = start(if isAcross then ay else ax, depth - item.across)
		if line == "Center" then
			side = (depth - item.across) / 2
		elseif line == "Start" or line == "Stretch" then
			side = 0
		elseif line == "End" then
			side = depth - item.across
		end
		placed[i] = if isAcross
			then { object = item.object, x = x + at, y = y + side, w = item.along, h = item.across }
			else { object = item.object, x = x + side, y = y + at, w = item.across, h = item.along }
		at += item.along + gap
	end
	return placed
end

function Solver:arrange(node, rect: Rect, scale: number, clip: Rect?, depth: number)
	local own = first(node, "UIScale")
	local inner = scale * (own and own.Scale or 1)
	local item = { object = node, rect = rect, scale = inner, clip = clip, depth = depth }
	table.insert(self.items, item)
	self.at[node] = item
	local l, r, t, b = padding(node, rect.w, rect.h, inner)
	local x, y, w, h = rect.x + l, rect.y + t, rect.w - l - r, rect.h - t - b
	if TEXT[node.ClassName] and node.Text ~= "" then
		item.text = self:text(node, w, inner)
		item.box = { x = x, y = y, w = w, h = h }
	end
	if node.ClassName == "ScrollingFrame" then
		local tall = px(node.CanvasSize.Y, rect.h, inner)
		if enumName(node.AutomaticCanvasSize):find("Y") then
			local _, need = self:content(node, w, h, inner)
			tall = math.max(tall, need + t + b)
		end
		item.canvas = tall
		h = math.max(h, tall - t - b)
		y -= math.clamp(node.CanvasPosition.Y * inner, 0, math.max(0, tall - rect.h))
		clip = overlap(rect, clip)
	elseif node:IsA("GuiObject") and node.ClipsDescendants then
		clip = overlap(rect, clip)
	end
	self:place(node, x, y, w, h, inner, clip, depth)
end

function Solver:place(node, x: number, y: number, w: number, h: number, scale: number, clip, depth: number)
	local list, grid = first(node, "UIListLayout"), first(node, "UIGridLayout")
	local placed = {}
	if list then
		placed = self:list(node, list, x, y, w, h, scale)
	elseif grid then
		local cells = self:grid(node, grid, w, h, scale)
		local spare = w - cells.w
		local align = enumName(grid.HorizontalAlignment)
		local from = x + (if align == "Center" then spare / 2 elseif align == "Right" then spare else 0)
		for i, child in cells.children do
			local column, row = (i - 1) % cells.columns, (i - 1) // cells.columns
			placed[i] = {
				object = child,
				x = from + column * (cells.cw + cells.gx),
				y = y + row * (cells.ch + cells.gy),
				w = cells.cw,
				h = cells.ch,
			}
		end
	else
		for i, child in visibleChildren(node) do
			local object = child.object
			local cw, ch = self:measure(object, w, h, scale)
			placed[i] = {
				object = object,
				x = x + px(object.Position.X, w, scale) - object.AnchorPoint.X * cw,
				y = y + px(object.Position.Y, h, scale) - object.AnchorPoint.Y * ch,
				w = cw,
				h = ch,
			}
		end
	end
	-- Drawn by ZIndex, then in the order they were added.
	local rank = {}
	for i, child in node:GetChildren() do
		rank[child] = i
	end
	table.sort(placed, function(a, b)
		local za, zb = a.object.ZIndex, b.object.ZIndex
		return if za ~= zb then za < zb else rank[a.object] < rank[b.object]
	end)
	for _, p in placed do
		self:arrange(p.object, { x = p.x, y = p.y, w = p.w, h = p.h }, scale, clip, depth + 1)
	end
end

---------------------------------------------------------------- whole screens

local function solver(growth: number?)
	return setmetatable({ items = {}, at = {}, known = {}, growth = growth or 0 }, Solver)
end

-- The part of the screen a ScreenGui may use.
function Layout.area(gui, device): Rect
	local insets = enumName(gui.ScreenInsets)
	if insets == "CoreUISafeInsets" and gui.IgnoreGuiInset then
		insets = "DeviceSafeInsets"
	end
	if insets == "None" then
		return { x = 0, y = 0, w = device.width, h = device.height }
	end
	local left, right, bottom = device.left or 0, device.right or 0, device.bottom or 0
	local top = if insets == "CoreUISafeInsets" then device.top else 0
	return { x = left, y = top, w = device.width - left - right, h = device.height - top - bottom }
end

--[[
	Lays out every ScreenGui that is showing, back to front.
	`growth` adds pixels to all text, as Roblox's own text size setting does.
	Returns the screens, and the items by object: { object, rect, scale, clip, text, box }
]]
function Layout.screens(playerGui, device, growth: number?): ({ any }, { [any]: any })
	local screens, all = {}, {}
	for i, gui in playerGui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Enabled then
			local s = solver(growth)
			local own = first(gui, "UIScale")
			local area = Layout.area(gui, device)
			s:place(gui, area.x, area.y, area.w, area.h, own and own.Scale or 1, nil, 0)
			table.insert(screens, { gui = gui, area = area, items = s.items, index = i })
			for object, item in s.at do
				all[object] = item
			end
		end
	end
	table.sort(screens, function(a, b)
		local da, db = a.gui.DisplayOrder, b.gui.DisplayOrder
		return if da ~= db then da < db else a.index < b.index
	end)
	return screens, all
end

-- Lays out one BillboardGui by itself, with its corner at 0, 0.
function Layout.board(board): any
	local s = solver()
	local w, h = board.Size.X.Offset, board.Size.Y.Offset
	s:place(board, 0, 0, w, h, 1, nil, 0)
	return { gui = board, area = { x = 0, y = 0, w = w, h = h }, items = s.items }
end

return Layout
