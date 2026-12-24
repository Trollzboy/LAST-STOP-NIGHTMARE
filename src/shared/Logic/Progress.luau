-- Levels, what a night is worth, and achievements. Pure.
local ProgressConfig = require("../Config/ProgressConfig")
local AchievementConfig = require("../Config/AchievementConfig")

local Progress = {}

export type Night = {
	share: number, -- how much of the night this player was there, 0 to 1
	worth: number, -- the length of the night, compared with a full one
	survived: boolean,
	grade: string,
	coins: number,
	goalsDone: number,
	goalsTotal: number,
	met: number, -- how many were not people...
	stopped: number, -- ...and how many of those were turned away
	crew: number, -- how many players were there for enough of the night
	work: { [string]: number }, -- what this player did, by kind
}
export type Earned = {
	coins: number, -- in all
	bonus: number, -- the part that came from achievements
	xp: number,
	level: number,
	isNewLevel: boolean,
	achievements: { string }, -- titles of the new ones
}

local FULL_CREW = 4
local FLAWLESS_MET = 5 -- with fewer it could be luck

-- Experience needed in all to reach a level.
function Progress.xpFor(level: number): number
	local steps = level - 1
	return steps * ProgressConfig.FirstLevelXp + steps * (steps - 1) / 2 * ProgressConfig.ExtraPerLevelXp
end

function Progress.level(xp: number): number
	local level = 1
	while level < ProgressConfig.MaxLevel and xp >= Progress.xpFor(level + 1) do
		level += 1
	end
	return level
end

-- How far someone is: the level, the share of the way to the next one, and how much is left. No amount is left
-- at the highest level.
function Progress.standing(xp: number): (number, number, number?)
	local level = Progress.level(xp)
	if level >= ProgressConfig.MaxLevel then
		return level, 1, nil
	end
	local from, to = Progress.xpFor(level), Progress.xpFor(level + 1)
	return level, (xp - from) / (to - from), to - xp
end

function Progress.counts(share: number): boolean
	return share >= ProgressConfig.CountsFrom
end

function Progress.nightXp(night: Night): number
	local config = ProgressConfig.Xp
	local whole = config.Hours
		+ (if night.survived then config.Survived else 0)
		+ night.goalsDone * config.PerGoal
		+ night.stopped * config.PerStopped
	return math.floor(math.clamp(night.share, 0, 1) * night.worth * whole + 0.5)
end

local function add(profile, stat: string, amount: number)
	profile.stats[stat] = (profile.stats[stat] or 0) + amount
end

local function countNight(profile, night: Night)
	for kind, amount in night.work do
		add(profile, kind, amount)
	end
	if not night.survived or not Progress.counts(night.share) then
		return
	end
	local isGood = night.grade == "S" or night.grade == "A"
	for stat, isTrue in
		{
			Nights = true,
			PerfectNights = night.goalsTotal > 0 and night.goalsDone == night.goalsTotal,
			TopNights = night.grade == "S",
			UntouchedNights = (night.work.Downed or 0) == 0,
			FlawlessNights = isGood and night.met >= FLAWLESS_MET and night.stopped == night.met,
			FullCrewNights = night.crew >= FULL_CREW,
		}
	do
		if isTrue then
			add(profile, stat, 1)
		end
	end
end

-- Adds one night to a profile. The caller makes sure each night is added once.
function Progress.addNight(profile: any, night: Night): Earned
	local before = Progress.level(profile.xp)
	local bonus, xp = 0, Progress.nightXp(night)
	countNight(profile, night)
	local reached = {}
	for _, achievement in AchievementConfig do
		if
			not profile.achievements[achievement.Id]
			and (profile.stats[achievement.Stat] or 0) >= achievement.Need
		then
			profile.achievements[achievement.Id] = 1
			bonus += achievement.Coins
			table.insert(reached, achievement.Title)
		end
	end
	local coins = night.coins + bonus
	profile.coins += coins
	profile.xp += xp
	local level = Progress.level(profile.xp)
	return {
		coins = coins,
		bonus = bonus,
		xp = xp,
		level = level,
		isNewLevel = level > before,
		achievements = reached,
	}
end

return Progress
