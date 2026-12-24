-- Saving, experience and levels. What a night pays in coins is in TeamConfig.
return table.freeze({
	Save = table.freeze({
		Store = "Progress",
		StudioStore = "ProgressStudio", -- Studio never touches the progress of real players
		EverySeconds = 120, -- also keeps the lock alive
		SoonSeconds = 8, -- after something worth saving happened
		RetrySeconds = 15,
		-- A server that crashed leaves its lock behind. Others may take over after this long. It must be
		-- several saves long, so that a few failed saves do not cost a server its lock.
		LockSeconds = 420,
		StudioLockSeconds = 10, -- a test that was cut off should not keep you waiting
		LeaveTries = { 0, 1, 2, 4, 8 }, -- seconds before each try to save someone who left. Shutdown allows 30
		ShutdownSeconds = 27,
	}),

	MaxLevel = 50,
	FirstLevelXp = 100, -- from level 1 to 2...
	ExtraPerLevelXp = 50, -- ...and this much more for each level after that

	-- Experience for a whole night, the same for everyone. Less for part of one.
	Xp = table.freeze({
		Hours = 100,
		Survived = 50,
		PerGoal = 20,
		PerStopped = 5, -- each one that was not a person, turned away by anyone
	}),

	-- A night counts for the achievements about nights if you were there for at least this much of it.
	CountsFrom = 0.5,
})
