--[[
	What makes a screen good or bad, as numbers. Each check returns the faults it finds in a laid-out interface
	(tests/layout): { kind, where, detail }. Used by tests/ui.

	  Off       part of it is outside the screen, or outside the box that cuts it off
	  Cut       text that does not fit its box, also when Roblox would end it with dots
	  Small     text smaller than MIN_TEXT pixels
	  Tap       a button too small for a finger
	  Covered   text or a button under something else
	  Faint     too little contrast between text and what is behind it
	  Taken     where Roblox has its own: a button at the top bar, anything under the jump button or the chat
	  Thumb     panels that catch so many touches at the bottom left that walking often does not start
]]
local Layout = require("./layout")

local MIN_TEXT = 12
local MIN_TAP = 44 -- pixels, for a finger
local MIN_CLICK = 32 -- and for a mouse
local BRIGHT = 0.42 -- how bright (0 to 1) the brightest place behind a see-through panel is, for contrast
local SLACK = 0.6 -- of a pixel
local MOST_CAUGHT = 0.45 -- of the area where Roblox lets a thumb start to walk. The register needs the most

local Checks = {}

local function pathOf(object): string
	local names = {}
	while object and object.ClassName ~= "PlayerGui" and object.ClassName ~= "Attachment" and #names < 6 do
		table.insert(names, 1, object.Name)
		object = object.Parent
	end
	return table.concat(names, ".")
end

local function isInside(a, b): boolean
	return a.x >= b.x - SLACK
		and a.y >= b.y - SLACK
		and a.x + a.w <= b.x + b.w + SLACK
		and a.y + a.h <= b.y + b.h + SLACK
end

-- Where the letters are, inside the label.
local function lettersOf(item)
	local text, box, object = item.text, item.box, item.object
	local w, h = math.min(text.w, box.w), text.h
	local ax, ay = Layout.enumName(object.TextXAlignment), Layout.enumName(object.TextYAlignment)
	local left = if ax == "Left" then 0 elseif ax == "Right" then 1 else 0.5
	local top = if ay == "Top" then 0 elseif ay == "Bottom" then 1 else 0.5
	return { x = box.x + (box.w - w) * left, y = box.y + (box.h - h) * top, w = w, h = h }
end

local function scrollerOf(object)
	local at = object.Parent
	while at and at.ClassName ~= "ScreenGui" and at.ClassName ~= "BillboardGui" do
		if at.ClassName == "ScrollingFrame" then
			return at
		end
		at = at.Parent
	end
	return nil
end

local function isWithin(object, ancestor): boolean
	while object do
		if object == ancestor then
			return true
		end
		object = object.Parent
	end
	return false
end

local function shows(item): boolean
	return item.text ~= nil and item.object.Text ~= "" and item.object.TextTransparency < 0.95
end

-- Also one that is off now: it will be on at another moment, in the same place.
local function isButton(object): boolean
	-- What only frees the mouse is nothing to press: see UI/Cursor.
	local isRelease = object.ClassName == "TextButton" and object.Modal and object.BackgroundTransparency == 1
	return (object.ClassName == "TextButton" or object.ClassName == "ImageButton")
		and object.Active
		and not isRelease
end

local function channel(v: number): number
	return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
end
local function luminance(r: number, g: number, b: number): number
	return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
end
local function contrast(a: number, b: number): number
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

-- How transparent an object is at a point, with a UIGradient that runs across (0) or down (90).
local function transparencyAt(object, rect, x: number, y: number): number
	local gradient = object:FindFirstChildOfClass("UIGradient")
	local fade = 0
	if gradient then
		local at = if gradient.Rotation == 90 then (y - rect.y) / rect.h else (x - rect.x) / rect.w
		local keys = gradient.Transparency.Keypoints
		for i = 2, #keys do
			local from, to = keys[i - 1], keys[i]
			if at >= from.Time and at <= to.Time then
				fade = from.Value + (to.Value - from.Value) * (at - from.Time) / (to.Time - from.Time)
			end
		end
	end
	return 1 - (1 - object.BackgroundTransparency) * (1 - fade)
end

-- The part of a rectangle that is not cut off.
local function visiblePart(rect, clip)
	return if clip then Layout.overlap(rect, clip) else rect
end

-- What of Roblox's own interface is on the screen now, for the options of `run`.
function Checks.around(engine): { canJump: boolean, hasChat: boolean, chat: { number }? }
	-- The size of the chat window is not documented by Roblox: this is what 475 by 275 becomes, with its margin.
	local window = engine.game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")
	local chat = nil
	if window and Layout.enumName(window.VerticalAlignment) == "Bottom" then
		chat = { 475 * window.WidthScale + 9, 275 * window.HeightScale + 8 }
	end
	return {
		canJump = engine.game:GetService("GuiService").TouchControlsEnabled,
		hasChat = engine.coreGui.Chat ~= false,
		chat = chat,
	}
end

--[[
	`device` is one of Layout.Devices. `options`:
	  canJump   the jump button is on the screen
	  hasChat   the chat window may be on the screen; true when left out
	  chat      its size at the bottom left. Elsewhere it is over our things, and the player closes it
]]
function Checks.run(
	screens: { any },
	device,
	options: { canJump: boolean?, hasChat: boolean?, chat: { number }? }?
)
	local faults = {}
	local function fault(kind: string, item, detail: string)
		table.insert(faults, { kind = kind, where = pathOf(item.object), detail = detail })
	end
	local stats = { minText = math.huge, texts = 0, buttons = 0 }

	-- Everything drawn, back to front.
	local order, place = {}, {}
	for _, screen in screens do
		for _, item in screen.items do
			table.insert(order, item)
			place[item] = #order
		end
	end
	local safe = {
		x = device.left or 0,
		y = 0,
		w = device.width - (device.left or 0) - (device.right or 0),
		h = device.height - (device.bottom or 0),
	}

	-- A dimmer means that a window is open.
	local hasWindow = false
	for _, item in order do
		local rect, t = item.rect, item.object.BackgroundTransparency
		if t < 0.75 and rect.w >= device.width * 0.98 and rect.h >= device.height * 0.98 then
			hasWindow = true
		end
	end

	local chat = if options and options.hasChat ~= false then options.chat else nil
	local jump = nil
	if device.jump and options and options.canJump then
		local size, right, bottom = table.unpack(device.jump)
		jump = { x = safe.x + safe.w - right, y = safe.y + safe.h - bottom, w = size, h = size }
	end

	if jump and not hasWindow then
		-- Roblox's own area for the left thumb: 40% of the width, the lower two thirds.
		local thumb = { x = 0, y = device.height / 3, w = device.width * 0.4, h = device.height * 2 / 3 }
		for _, item in order do
			local over = Layout.overlap(item.rect, thumb)
			local share = over.w * over.h / (thumb.w * thumb.h)
			local isCurtain = pathOf(item.object):find("^Curtain%.") ~= nil -- there for a moment only
			local isShade = item.rect.w >= device.width * 0.98 and item.rect.h >= device.height * 0.98 -- on purpose
			local isCaught = item.object.Active and over.w > 0 and over.h > 0 and share > MOST_CAUGHT
			if isCaught and not isCurtain and not isShade then
				fault("Thumb", item, string.format("catches touches on %.0f%% of it", share * 100))
			end
		end
	end

	for i, item in order do
		local object, rect = item.object, item.rect
		local canPress = isButton(object)
		if not shows(item) and not canPress then
			continue
		end
		if not shows(item) and rect.w >= device.width * 0.98 and rect.h >= device.height * 0.98 then
			continue -- the dimmer behind a window, which is also a way to close it
		end
		-- What scrolled away does not count.
		local seen = visiblePart(rect, item.clip)
		local scroller = scrollerOf(object)
		if scroller and (seen.w <= 1 or seen.h < math.min(rect.h, 8)) then
			continue
		end

		if not isInside(rect, safe) and not scroller then
			fault("Off", item, "outside the screen")
		elseif item.clip and not scroller and not isInside(rect, item.clip) then
			fault("Off", item, "cut off by its parent")
		end

		if shows(item) then
			stats.texts += 1
			stats.minText = math.min(stats.minText, item.text.size)
			if item.text.size < MIN_TEXT - 0.01 then
				fault("Small", item, string.format("%.1f px", item.text.size))
			end
			if item.text.h > item.box.h + SLACK or item.text.w > item.box.w + SLACK then
				fault(
					"Cut",
					item,
					string.format(
						'"%s" needs %.0fx%.0f, has %.0fx%.0f',
						object.Text:sub(1, 40),
						item.text.w,
						item.text.h,
						item.box.w,
						item.box.h
					)
				)
			end

			-- Contrast against everything drawn behind it, over a dark and a bright place in the world.
			local worst = math.huge
			local middle = lettersOf(item)
			local cx, cy = middle.x + middle.w / 2, middle.y + middle.h / 2
			for _, world in { 0.02, BRIGHT } do
				local r, g, b = world, world, world
				for j = 1, i do
					local back = order[j]
					local area = visiblePart(back.rect, back.clip)
					local t = transparencyAt(back.object, back.rect, cx, cy)
					if
						t < 1
						and back.object.Rotation == 0
						and cx >= area.x
						and cx <= area.x + area.w
						and cy >= area.y
						and cy <= area.y + area.h
					then
						local c = back.object.BackgroundColor3
						r, g, b = r * t + c.R * (1 - t), g * t + c.G * (1 - t), b * t + c.B * (1 - t)
					end
				end
				local c, t = object.TextColor3, object.TextTransparency
				local front = luminance(r * t + c.R * (1 - t), g * t + c.G * (1 - t), b * t + c.B * (1 - t))
				worst = math.min(worst, contrast(front, luminance(r, g, b)))
			end
			-- Large letters need less. An outline makes its own contrast.
			local needs = if item.text.em >= 18 then 3 else 4.5
			local outlined = object.TextStrokeTransparency < 0.6
				or object:FindFirstChildOfClass("UIStroke") ~= nil
			local isOff = object.ClassName == "TextButton" and not object.Interactable
			if worst < needs and not outlined and not isOff then
				fault("Faint", item, string.format("contrast %.1f of %.1f", worst, needs))
			end
		end

		if canPress then
			stats.buttons += 1
			local least = if device.jump then MIN_TAP else MIN_CLICK
			if rect.w < least - 0.5 or rect.h < least - 0.5 then
				fault("Tap", item, string.format("%.0fx%.0f px", rect.w, rect.h))
			end
			local isBackdrop = rect.w >= safe.w - 2 and rect.h >= safe.h * 0.8
			local bar = { x = safe.x, y = 0, w = device.cluster, h = device.top }
			local hit = Layout.overlap(rect, bar)
			if hit.w > 1 and hit.h > 1 and not isBackdrop then
				fault("Taken", item, "under Roblox's top bar")
			end
			if jump and not isBackdrop and not hasWindow then -- Roblox's touch controls are under our windows
				local over = Layout.overlap(rect, jump)
				if over.w > 1 and over.h > 1 then
					fault("Taken", item, "under the jump button")
				end
			end
		elseif jump and not hasWindow then
			local over = Layout.overlap(visiblePart(lettersOf(item), item.clip), jump)
			if over.w > 1 and over.h > 1 then
				fault("Taken", item, "under the jump button")
			end
		end

		-- Is anything drawn over it later? Its own children are part of it, and a dimmer covers on purpose.
		local own = if shows(item) then lettersOf(item) else rect
		own = visiblePart(own, item.clip)
		local isDimmed = false
		for j = i + 1, #order do
			local over = order[j]
			local above = over.object
			if isWithin(above, object) then
				continue
			end
			local covers = above.BackgroundTransparency < 0.95 or shows(over)
			if not covers then
				continue
			end
			local area = if above.BackgroundTransparency < 0.95 then over.rect else lettersOf(over)
			area = visiblePart(area, over.clip)
			if pathOf(above):find("^Curtain%.") then
				isDimmed = true -- nothing is meant to be seen through it
				break
			end
			if area.w >= device.width * 0.98 and area.h >= device.height * 0.98 then
				if above.BackgroundTransparency < 0.75 then
					isDimmed = true
					break -- everything before this is dimmed: out of use, on purpose
				end
				continue
			end
			local hit = Layout.overlap(own, area)
			if hit.w > 2 and hit.h > 2 then
				fault("Covered", item, `by {pathOf(above)}`)
				break
			end
		end
		-- The chat may be over a window that is open for a moment, but not over what stays.
		if chat and not isDimmed and not hasWindow then
			local w, h = chat[1], chat[2]
			local over = Layout.overlap(own, { x = 0, y = device.height - h, w = w, h = h })
			if over.w > 1 and over.h > 1 then
				fault("Taken", item, "under the chat window")
			end
		end
	end
	return faults, stats
end

return Checks
