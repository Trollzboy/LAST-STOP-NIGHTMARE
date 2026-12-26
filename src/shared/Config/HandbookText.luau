-- The Employee Handbook, after the rules about customers (see AnomalyConfig.Rules).
-- FromNight: the first night of NightConfig whose handbook has the section.
-- Keys: its first line, which depends on what the player holds in their hands.
-- HasRegulars: after its lines comes one for each regular, from ImpostorConfig.Known.
return table.freeze({
	Intro = "Welcome to the night shift. Most customers are people. Some are not. Those break one of these rules:",
	Torn = "The next pages have been torn out.", -- while not all the rules are in force
	Sections = {
		{
			Title = "What to do",
			Lines = {
				"Breaks a rule? Report it and pick the rule. Use the register, or walk up and press Report.",
				"Not sure which rule? Refuse service. Safe if you are right, rude if you are wrong.",
				"Odd is not wrong. People get tired, nervous and rude. Report only a broken rule.",
				"Serve one by mistake and the night gets worse. Serve many and so does your grade.",
			},
		},
		{
			Title = "The station",
			Lines = {
				"Cars keep their headlights on. Never fuel a dark car. It will leave.",
				"Coffee guests sit at the counter. Brew a pot, pour a cup, take a slice, then serve it at their stool.",
				"Motel guests ask for a room. Give them its key from the board. Rooms need clean linen after each guest.",
				"A car that will not start? Look at it, get the part from the bench in front of the store, and fit it.",
				"No power? Reset the generator in the backroom.",
				"Camera trouble? Reset it at the security desk.",
				"If the rear exit opens by itself, close it.",
				"The regulars at the motel and the coffee counter are odd. They always were. Remember how each of them is.",
			},
		},
		{
			Title = "People you know",
			FromNight = 4,
			HasRegulars = true,
			Lines = {
				"Somebody may look like a regular and not be one. Is anything below wrong? Report them: rule 5.",
				"Regulars come from their own place, once a night. Never from the road.",
				"Not sure? See who is at their place, on foot or on the cameras. Or ask the crew: Call out, Who is here.",
				"Served a false one? It goes to the real one. Keep your eyes on them until it gives up.",
				"Send a real one away and you will not see them for two nights.",
			},
		},
		{
			Title = "If nobody else sees them",
			FromNight = 2,
			Lines = {
				"Some out there have waited since the night nobody was at the counter. They will not hurt you.",
				"They only come closer while you look away. Light sends them off. So does walking up to them.",
			},
		},
		{
			Title = "Getting around",
			Keys = {
				Keyboard = "Shift runs, Ctrl crouches, F is your flashlight. Tab frees the mouse.",
				Gamepad = "Press the left stick to run, B to crouch and up on the D-pad for your flashlight.",
				Touch = "The round buttons run, crouch and switch your flashlight on.",
			},
			Lines = {
				"Running takes breath, and both hands: not with a box, a tray, linen or a car part.",
				"Crouch behind a counter or a car and you are harder to see.",
			},
		},
		{
			Title = "Working together",
			Lines = {
				"Anyone can do any job. Your own is only quicker, and pays a little extra. You choose it in the lobby.",
				"The Crew list shows what needs doing. Cannot talk? Call out: ask for help, or point out a customer.",
				"On the cameras, tap a customer to mark them for everyone. A mark is only an opinion.",
				"Pay is otherwise equal. It depends on the grade, the goals and the hours you were here.",
				"You are paid when the night ends. Whoever has left by then is not.",
				"Between nights, buy upgrades. The station has the best of what the crew owns.",
			},
		},
		{
			Title = "If someone is standing outside",
			FromNight = 3,
			Lines = {
				"Hide before it sees you: the locker, the storage crates or the dumpster.",
				"If it has seen you, run and get out of its sight. You are faster.",
				"Help up anyone who is down.",
			},
		},
		{
			Title = "If the payphone rings",
			FromNight = 4,
			Lines = {
				"Do not run outside. He only hears running, and he follows it to where it stopped.",
				"Walk over and answer it. It is him they were going to call.",
			},
		},
		{
			Title = "If you hear keys",
			FromNight = 5,
			Lines = {
				"Shut the doors. A shut door holds him up, and he is blind while he tries a lock.",
				"Slip past behind his back. When a lock gives, he stands there and looks in.",
			},
		},
		{
			Title = "If the wires hum",
			FromNight = 6,
			Lines = {
				"Turn off your flashlight. It sees light and nothing else.",
				"It wants to read the meter, and then the power stops. A light far away makes it forget.",
			},
		},
	},
})
