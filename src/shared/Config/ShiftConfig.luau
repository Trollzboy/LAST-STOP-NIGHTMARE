-- Tunable numbers for the shift loop. Times are in real seconds unless noted.
return table.freeze({
	LengthSeconds = 18 * 60,
	StartHour = 0,
	EndHour = 6,

	MaxPlayers = 4,
	CountdownSeconds = 5,
	ResultsSeconds = 15,
	RespawnSeconds = 5,

	-- Studio only: a positive number in this Workspace attribute replaces LengthSeconds.
	TestLengthAttribute = "TestShiftSeconds",
	-- Studio only: true in this Workspace attribute means no anomalies and no events, to test the station.
	CalmAttribute = "TestCalm",
})
