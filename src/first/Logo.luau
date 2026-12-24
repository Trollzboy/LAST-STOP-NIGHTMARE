--[[
	The wordmark. LAST STOP in the letters of the station's sign, with a clock for the O; the stripe of the
	canopy; and NIGHTMARE in red neon, of which the last four letters are failing.

	The clock and the stripe also tell how far something is: the clock goes from 11:48 to midnight, and the
	stripe grows from the left. Drawn from text and plain frames, so there is no picture to wait for.
]]
local TweenService = game:GetService("TweenService")

local Identity = require(script.Parent.Identity)

local make = Identity.make

-- Its own units. The letters have the largest size Roblox allows; UIScale makes them larger.
local WIDTH, HEIGHT = 312, 112
local LETTERS = 100 -- the size of LAST STOP. Capitals are 55 high and start 26 below the top of their line
local CAP_TOP, CAP_HEIGHT = 26, 55
local CLOCK_X, CLOCK_SIZE, RIM = 244, 57, 8
local STRIPES_Y = 65
local NIGHTMARE = "NIGHTMARE"
local FAILING_FROM = 6 -- the M
local FIRST_X, LAST_X, SMALL = 8, 305, 46
local MINUTES_BEFORE = 12

local DIM = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local Logo = {}
Logo.__index = Logo
Logo.Size = Vector2.new(WIDTH, HEIGHT)

local function hand(name: string, length: number, thickness: number, color: Color3): Frame
	-- Roblox turns things around their middle, so the hand is the upper half of a frame that turns.
	return make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(thickness, 2 * length),
	}, {
		make("Frame", {
			Name = "Bar",
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0.5, thickness / 2),
		}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
	})
end

-- `width` in units of the screen it is on. Its frame is that wide, and as high as Logo.heightFor tells.
function Logo.new(width: number, properties: { [string]: any })
	local frame = make("Frame", {
		Name = "Logo",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, Logo.heightFor(width)),
	})
	for name, value in properties do
		if name ~= "Parent" then
			frame[name] = value
		end
	end
	-- Everything is drawn in the logo's own units, in a box that is scaled as a whole.
	local art = make("Frame", {
		Name = "Art",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = frame,
	}, { make("UIScale", { Scale = width / WIDTH }) })

	-- The stripe: a faint one for all of it, and the real one that grows.
	local grown = {}
	for _, stripe in { { "Red", Identity.Red, 0, 7 }, { "Cream", Identity.Text, 9, 2 } } do
		local name, color, y, height = table.unpack(stripe)
		for _, isAll in { true, false } do
			local bar = make("Frame", {
				Name = if isAll then `{name}Track` else name,
				BackgroundColor3 = color,
				BackgroundTransparency = if isAll then 0.8 else 0,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(0, STRIPES_Y + y),
				Size = UDim2.fromOffset(WIDTH, height),
				Parent = art,
			})
			if not isAll then
				table.insert(grown, bar)
			end
		end
	end

	local function word(name: string, text: string, x: number, w: number, side: Enum.TextXAlignment)
		make("TextLabel", {
			Name = name,
			BackgroundTransparency = 1,
			FontFace = Identity.Logo,
			Position = UDim2.fromOffset(x, -CAP_TOP),
			Size = UDim2.fromOffset(w, LETTERS),
			Text = text,
			TextColor3 = Identity.Text,
			TextSize = LETTERS,
			TextXAlignment = side,
			Parent = art,
		})
	end
	-- Both words lean on the clock, so it always fits between them, however wide Roblox draws the letters.
	local before = CLOCK_X - CLOCK_SIZE / 2 - 4
	word("LastSt", "LAST ST", -12, before + 12, Enum.TextXAlignment.Right)
	word("P", "P", CLOCK_X + CLOCK_SIZE / 2 + 1, 46, Enum.TextXAlignment.Left)

	local minute, hour = hand("Minute", 18, 3, Identity.Accent), hand("Hour", 11, 5, Identity.Accent)
	local round = { CornerRadius = UDim.new(0.5, 0) }
	make("Frame", {
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Identity.Text,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(CLOCK_X, CAP_HEIGHT / 2),
		Size = UDim2.fromOffset(CLOCK_SIZE, CLOCK_SIZE),
		Parent = art,
	}, {
		make("UICorner", round),
		make("Frame", {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Identity.Shade,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(CLOCK_SIZE - 2 * RIM, CLOCK_SIZE - 2 * RIM),
		}, { make("UICorner", round), hour, minute }),
	})

	-- NIGHTMARE, spread over the same width.
	local failing = {}
	for i = 1, #NIGHTMARE do
		local letter = make("TextLabel", {
			Name = `Letter{i}`,
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			FontFace = Identity.Display,
			Position = UDim2.fromOffset(FIRST_X + (i - 1) * (LAST_X - FIRST_X) / (#NIGHTMARE - 1), 75),
			Size = UDim2.fromOffset(34, SMALL),
			Text = NIGHTMARE:sub(i, i),
			TextColor3 = Identity.Neon,
			TextSize = SMALL,
			Parent = art,
		})
		if i >= FAILING_FROM then
			table.insert(failing, letter)
		end
	end

	local self = setmetatable({
		frame = frame,
		art = art,
		minute = minute,
		hour = hour,
		grown = grown,
		failing = failing,
		share = 1,
	}, Logo)
	self:setShare(1)
	frame.Parent = properties.Parent
	return self
end

function Logo.heightFor(width: number): number
	return HEIGHT * width / WIDTH
end

-- From 0, twelve minutes to midnight and no stripe, to 1.
function Logo:setShare(share: number)
	self.share = share
	local minutes = MINUTES_BEFORE * (1 - share)
	self.minute.Rotation = -6 * minutes
	self.hour.Rotation = -minutes / 2
	for _, bar in self.grown do
		bar.Size = UDim2.fromOffset(WIDTH * share, bar.Size.Y.Offset)
	end
end

-- What the clock shows, in words.
function Logo:timeText(): string
	local minutes = math.ceil(MINUTES_BEFORE * (1 - self.share) - 0.001)
	return if minutes <= 0 then "12:00 AM" else `11:{60 - minutes} PM`
end

-- The failing letters lose their light, or get it back. Slowly: nothing here may flash.
function Logo:setFailing(isFailing: boolean)
	for i, letter in self.failing do
		local info = TweenInfo.new(DIM.Time, DIM.EasingStyle, DIM.EasingDirection, 0, false, (i - 1) * 0.12)
		TweenService:Create(letter, info, { TextTransparency = if isFailing then 0.72 else 0 }):Play()
	end
end

-- Fades all of it out.
function Logo:fade(info: TweenInfo)
	for _, part in self.art:GetDescendants() do
		if part:IsA("TextLabel") then
			TweenService:Create(part, info, { TextTransparency = 1 }):Play()
		elseif part:IsA("Frame") and part.BackgroundTransparency < 1 then
			TweenService:Create(part, info, { BackgroundTransparency = 1 }):Play()
		end
	end
end

return Logo
