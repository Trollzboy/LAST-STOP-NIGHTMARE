--[[
	The design tokens: every colour, letter size, space and layer the interface uses. See docs/UI.md.
	What the loading screen needs too is in ReplicatedFirst, in First/Identity.
	The look is a night shift at an old gas station: ink-dark panels, cream print, sodium-lamp amber and
	the red of the canopy. Controllers take values from here and never write their own.

	Sizes are in UI units. Responsive turns them into pixels: one unit is 0.75 px on a phone, so the smallest
	text (16) is 12 px there and the smallest button (60) is 45 px.
]]
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local Identity = require(ReplicatedFirst:WaitForChild("First").Identity)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function face(family: string, weight: Enum.FontWeight): Font
	return Font.new(`rbxasset://fonts/families/{family}.json`, weight)
end

local Theme = {}

-- Surfaces, from the back to the front.
Theme.Shade = Identity.Shade -- behind windows
Theme.Panel = rgb(19, 21, 27)
Theme.Raised = rgb(37, 41, 51) -- rows and ordinary buttons
Theme.RaisedHover = rgb(52, 57, 70)
Theme.Sunk = rgb(9, 10, 13) -- displays and empty bars
Theme.PanelTransparency = 0.07
Theme.HudTransparency = 0.24 -- what is always there while playing: the world shows through a little more
Theme.ShadeTransparency = 0.35

-- Print. All of it has at least 4.5:1 contrast on every dark surface.
Theme.Text = Identity.Text
Theme.Muted = Identity.Muted
Theme.Line = rgb(240, 235, 222) -- hairlines, mostly see-through
Theme.LineTransparency = 0.86

-- What a colour means is always in words or in an icon as well.
Theme.Accent = Identity.Accent -- the one thing to do next; the clock
Theme.OnAccent = rgb(28, 19, 6)
Theme.Good = rgb(142, 212, 156)
Theme.Bad = rgb(246, 130, 116)
Theme.Call = rgb(150, 204, 242) -- from another player
Theme.Red = Identity.Red -- the station's red: stripes and dangerous buttons
Theme.OnRed = rgb(255, 240, 232)

-- Paper: the Handbook and the pages of the story.
Theme.Paper = rgb(228, 218, 192)
Theme.PaperRaised = rgb(212, 200, 170)
Theme.Ink = rgb(44, 36, 28)
Theme.InkMuted = rgb(92, 76, 58)
Theme.InkRed = rgb(140, 34, 28)

-- Letters. Display is the condensed face of road signs; Mono is the till and the clock.
Theme.Logo = Identity.Logo -- only for the logo
Theme.Display = Identity.Display
Theme.Heading = face("Oswald", Enum.FontWeight.Medium)
Theme.Font = Identity.Font
Theme.FontBold = face("Roboto", Enum.FontWeight.Bold)
Theme.Mono = Identity.Mono
Theme.Typewriter = face("SpecialElite", Enum.FontWeight.Regular)
Theme.Handwriting = face("PatrickHand", Enum.FontWeight.Regular)
Theme.Newsprint = face("Merriweather", Enum.FontWeight.Regular)

-- Text styles: Create.label({ Style = "Title" }). Height is one line with room to spare.
Theme.Styles = {
	Display = { FontFace = Theme.Display, TextSize = 58, Height = 66 },
	Title = { FontFace = Theme.Display, TextSize = 32, Height = 38 },
	Heading = { FontFace = Theme.Display, TextSize = 25, Height = 32 },
	Strong = { FontFace = Theme.FontBold, TextSize = 18, Height = 24 },
	Body = { FontFace = Theme.Font, TextSize = 18, Height = 24 },
	Small = { FontFace = Theme.Font, TextSize = 16, Height = 21, TextColor3 = Theme.Muted },
	Label = { FontFace = Theme.Heading, TextSize = 20, Height = 26, TextColor3 = Theme.Muted },
	Number = { FontFace = Theme.Mono, TextSize = 26, Height = 32 },
}

-- Space and corners.
Theme.Gap = 8
Theme.Pad = 14
Theme.Margin = 10 -- from the edge of the screen
Theme.Corner = 10 -- windows
Theme.CornerSmall = 6 -- buttons, rows and chips
Theme.ButtonHeight = 60 -- still above the 44 px touch minimum at the smallest scale
Theme.HudHeight = 40 -- of the clock at the top. News goes below it
Theme.TopBar = 80 -- the height of Roblox's own buttons at the top left, on a phone

-- Seconds. Everything is instant for players who ask Roblox for less motion.
Theme.Quick = 0.1
Theme.Smooth = 0.22

-- Which screen is in front of which.
Theme.Layer = table.freeze({
	World = 0, -- over the picture only: camera lines, dark edges
	Prompts = 6, -- what can be used here, and the dot in the middle
	Hud = 10,
	Crew = 11,
	Dock = 12,
	Notices = 13,
	Work = 16, -- the register, the cameras, hiding
	Danger = 18,
	Results = 20,
	Menu = 24, -- the title screen
	Window = 30, -- one at a time, with a shade just below
	Page = 34, -- can be opened from a window
	Fade = 40,
	Title = 41,
	Ending = 50,
	Debug = 60,
})

return table.freeze(Theme)
