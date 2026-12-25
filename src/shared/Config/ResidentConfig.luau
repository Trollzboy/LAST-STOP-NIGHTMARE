--[[
	The eight people of the motel and the coffee counter. They are always here, they are odd, and they are not
	customers: they break no rule, nobody serves them, and nobody can report them. See docs/CAST.md.

	People, by name:
	  Called   what the prompt says
	  Paint    the plain body, seen while the detailed one has not been imported
	  Topics   what a player can ask, one after another, and what the answer is. Every text in Say is one bubble
	           FromNight: only from this night on. Stares: see below
	Each has one thing that is not right with them:
	  Greets   says exactly this to a player who comes back, whatever they were saying
	  Delay    seconds before every answer
	  Stares   (a topic) does not blink from then on, until you look away
	  Walks    goes from door to door and stops beside each. Stops are shares of the way in the map
	  Radio    crackles with your steps
	  DialTone the phone beside them is off the hook, and nobody touched it
	The others are in how they move: MotionConfig.Styles.

	Nights: who is there. A night that is not in the list has `Most` of them, chosen by chance.
	Nobody is there on the last night of the story. That is the point of it.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local People = {
	Arthur = {
		Called = "Arthur, night clerk",
		Paint = { Skin = rgb(196, 152, 126), Shirt = rgb(84, 92, 54), Pants = rgb(52, 50, 48) },
		Topics = {
			{ Ask = "Say good evening", Say = { "Welcome to the Last Stop. A room for tonight?" } },
			{
				Ask = "Ask about Room 14",
				Say = { "Fourteen is taken. He paid in cash.", "He has not come down yet." },
			},
			{
				Ask = "Ask about the payphone",
				Say = { "It does not ring.", "It has not rung since they moved the road." },
				Stares = true,
			},
			{
				Ask = "Ask about the job",
				Say = { "Nineteen years. Eleven to seven.", "I have never seen anyone check out." },
				FromNight = 4,
			},
		},
	},
	Tomasz = {
		Called = "Tomasz, driver",
		Paint = { Skin = rgb(190, 148, 122), Shirt = rgb(122, 44, 38), Pants = rgb(58, 70, 92) },
		Topics = {
			{ Ask = "Say hello", Say = { "Three nights now. I wait for the storm to finish." } },
			{
				Ask = "Ask about his truck",
				Say = { "At pump two. The engine is running.", "The gauge says empty. It is still running." },
			},
			{
				Ask = "Ask what he waits for",
				Say = { "The radio. When it clears, I go.", "It has not cleared." },
			},
			{
				Ask = "Ask if he has slept",
				Say = { "I do not think so. Is it still Thursday?" },
				FromNight = 6,
			},
		},
	},
	Maren = {
		Called = "Maren, waitress",
		Paint = { Skin = rgb(206, 164, 142), Shirt = rgb(70, 72, 112), Pants = rgb(120, 152, 168) },
		Greets = "Evening, hon. Coffee is fresh.",
		Topics = {
			{
				Ask = "Ask about the window",
				Say = { "One black coffee, every hour.", "I put it at the window. It is always empty after." },
			},
			{
				Ask = "Ask who comes here",
				Say = { "I never forget a license plate.", "Yours was here last week. You were not driving." },
			},
			{ Ask = "Ask about the pie", Say = { "One piece is gone. I did not sell it." } },
			{
				Ask = "Ask about Walt",
				Say = { "He took it black, and he always paid.", "Now he only walks past the window." },
				FromNight = 5,
			},
		},
	},
	Ray = {
		Called = "Ray, mechanic",
		Paint = { Skin = rgb(158, 112, 86), Shirt = rgb(40, 48, 72), Pants = rgb(40, 48, 72) },
		Topics = {
			{ Ask = "Say hello", Say = { "Pumps are fine. Generator is fine." } },
			{
				Ask = "Ask about Bay 3",
				Say = { "Sealed before I started here.", "But my book says I worked in it. Last Tuesday." },
			},
			{ Ask = "Ask about the wrench", Say = { "Nearly clean." } },
			{
				Ask = "Ask about the power",
				Say = { "It goes when it wants to.", "Reset it in the backroom. Do not wait for me." },
			},
		},
	},
	Elena = {
		Called = "Elena, housekeeper",
		Paint = { Skin = rgb(178, 128, 102), Shirt = rgb(116, 36, 44), Pants = rgb(102, 104, 108) },
		Walks = { Speed = 2.1, Stops = { 0.094, 0.483, 0.872 }, Seconds = { 5, 9 } },
		Topics = {
			{ Ask = "Say hello", Say = { "Quietly, please. People are sleeping." } },
			{
				Ask = "Ask who is staying",
				Say = { "I knock at every door.", "Nobody has ever said come in." },
			},
			{
				Ask = "Ask about Room 14",
				Say = { "I leave a clean mat. By morning it is wet.", "Nobody gave me that key." },
			},
			{
				Ask = "Ask about the light",
				Say = { "In fourteen? No.", "There is no bulb in there." },
				FromNight = 5,
			},
		},
	},
	Briggs = {
		Called = "Mr. Briggs",
		Paint = { Skin = rgb(204, 160, 142), Shirt = rgb(142, 104, 58), Pants = rgb(66, 62, 50) },
		Delay = 5,
		Topics = {
			{
				Ask = "Ask about the storm",
				Say = { "From the east. The same as that night." },
			},
			{
				Ask = "Ask about the old road",
				Say = { "I held the sign when they moved it.", "They all went round. One man stayed." },
			},
			{ Ask = "Ask if he is cold", Say = { "No, thank you. I already ate." } },
		},
	},
	Sienna = {
		Called = "Sienna",
		Paint = { Skin = rgb(214, 176, 156), Shirt = rgb(38, 70, 48), Pants = rgb(50, 58, 78) },
		DialTone = "PayPhone", -- the prop it comes from
		Topics = {
			{ Ask = "Say hello", Say = { "The tow truck said ten more minutes." } },
			{
				Ask = "Ask about her car",
				Say = { "It died half a mile back.", "I left the lights on. I cannot see them now." },
			},
			{
				Ask = "Ask about her phone",
				Say = { "No signal. But when I call, it picks up.", "It is the one behind me." },
			},
		},
	},
	Dale = {
		Called = "Dale, tow truck",
		Paint = { Skin = rgb(192, 146, 120), Shirt = rgb(54, 54, 56), Pants = rgb(56, 54, 48) },
		Radio = true,
		Topics = {
			{ Ask = "Say hello", Say = { "Go on in. I only watch the lot." } },
			{
				Ask = "Ask about a tow",
				Say = { "I had a call from that payphone.", "I came at once. Nobody was there." },
			},
			{
				Ask = "Ask about his radio",
				Say = { "It is not tuned to anything.", "It does that when you walk." },
			},
			{
				Ask = "Ask what he has seen",
				Say = { "A man in a cap. He goes round and round.", "He counts the windows." },
				FromNight = 5,
			},
		},
	},
}

return table.freeze({
	People = People,
	Most = 3, -- at once
	Nights = {
		{ "Maren", "Arthur", "Briggs" },
		{ "Maren", "Arthur", "Sienna" },
		{ "Tomasz", "Elena", "Dale" },
		{ "Briggs", "Arthur", "Ray" },
		{ "Maren", "Dale", "Elena" },
		{ "Arthur", "Tomasz", "Sienna" },
		{},
	},

	Range = 8, -- studs, to talk
	ThinkSeconds = 0.45, -- before an answer, for whoever has no Delay
	LineSeconds = 1.6, -- between two bubbles of one answer, and so much more for each letter
	SecondsPerLetter = 0.06,
	-- Greets: somebody who was farther away than Away and comes closer than Near.
	Greeting = { Near = 11, Away = 22, Seconds = 20 },
	-- Walks: they stay at a door while somebody is this close behind them, but not longer than this.
	Passing = { Studs = 8, MostSeconds = 14 },
	-- The radio: it answers steps for On seconds, then says nothing for Off seconds.
	RadioSeconds = { On = 9, Off = 16 },
	RadioDelay = 0.09,
	-- Stares: who looks further to the side than this has looked away.
	LookedAway = math.rad(48),
})
