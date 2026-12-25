--[[
	The motel as a job: keys at the desk, and linen for the rooms. Whoever feels like it works there. Money is in
	cents, times in seconds. See docs/MOTEL.md. Room 14 is not in the list, and never will be.
]]
return table.freeze({
	Rooms = table.freeze({ 11, 12, 13 }),
	Words = table.freeze({ [11] = "Eleven", [12] = "Twelve", [13] = "Thirteen" }), -- how guests say them

	FromNight = 3, -- the first night guests come. The counter comes first, then coffee, then this
	Price = 1800, -- for a room, paid when they get the key
	Tip = 300, -- for clean towels, brought in time

	StaySeconds = { 55, 95 }, -- in the room, before they leave
	CallAfter = { 12, 25 }, -- seconds in the room until they ask for towels, if they do
	CallSeconds = 75, -- how long they wait for them
	StepsOut = 5, -- seconds at the door, when they take them

	--[[
		By the number of players, 1 to 4. As at the coffee counter, these guests come in place of a shopper.
		  Share     of those who would have been shoppers
		  Patience  times what this kind of customer has at the register
		  Calls     how many of them ask for towels
	]]
	Crew = table.freeze({
		{ Share = 0.05, Patience = 2.4, Calls = 0 },
		{ Share = 0.08, Patience = 1.8, Calls = 0.25 },
		{ Share = 0.12, Patience = 1.5, Calls = 0.5 },
		{ Share = 0.14, Patience = 1.4, Calls = 0.5 },
	}),

	RoomSeconds = 1.2, -- how long the button is held at a door
	DoorSeconds = 1.1, -- it stands open this long for a pair of hands
	KeyRange = 6,
	Range = 7,

	-- Feet on the ground, { x, z }: from the lot to the desk, and from there to the rooms. The rest is in the map.
	ToDesk = { { -50.4, 20.5 }, { -49.8, 9 }, { -53.2, 6.9 } },
	Desk = { -53.2, 3.4 }, -- where they look
	ToWalk = { { -49.8, 9 }, { -50.4, 16.2 } },
	WalkZ = 16.2,
	Lot = "LotWest", -- the waypoint that joins it to the road
})
