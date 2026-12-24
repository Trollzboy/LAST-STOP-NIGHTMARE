-- The Attendant, and what happens to players it catches. Times are in real seconds.
return table.freeze({
	Attendant = table.freeze({
		WatchSeconds = 10, -- stands still in plain sight first
		HuntSeconds = 65, -- then searches the station for this long
		NoticeSeconds = 1.6, -- stops and stares before every chase
		LoseSeconds = 3, -- out of sight this long and it gives up the chase
		SearchSeconds = 5,
		RestSeconds = 6, -- after catching someone
		LongestChase = 25,
		HuntSpeed = 8,
		ChaseSpeed = 12.5, -- players walk at 14
		SightRange = 45,
		SenseRange = 10, -- notices you from behind within this distance
		Reach = 4.5,
		DoorSeconds = 2.5, -- a closed door holds it up this long
		Scale = 1.16,
	}),
	Crew = table.freeze({
		WakeSeconds = 30, -- a downed player recovers alone after this
		SoloWakeSeconds = 8,
		GraceSeconds = 10, -- cannot be hunted for this long after getting up
		ReviveHoldSeconds = 3,
	}),
})
