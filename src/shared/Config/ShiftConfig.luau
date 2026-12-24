-- Tunable numbers for the shift loop. Times are in real seconds unless noted.
return table.freeze({
	LengthSeconds = 18 * 60, -- a full night. NightConfig says how long each one is
	StartHour = 0,
	EndHour = 6,

	MaxPlayers = 4,
	CountdownSeconds = 5,
	ResultsSeconds = 15,
	EndingSeconds = 60, -- instead, after the last night of the story
	RespawnSeconds = 5,

	-- Studio only: a positive number in this Workspace attribute replaces the length of every night.
	TestLengthAttribute = "TestShiftSeconds",
	-- Studio only: true in this Workspace attribute means no anomalies and no events, to test the station.
	CalmAttribute = "TestCalm",
	-- Studio only: the number of a night in this Workspace attribute unlocks and chooses it.
	TestNightAttribute = "TestNight",
})
