--[[
	What is saved for a player, and how to read it back safely. Pure.

	When the shape changes: raise VERSION and add MIGRATIONS[old version], which turns that version into the
	next. Never reuse a version number.
]]
local Profile = {}

local VERSION = 3
local MOST = 1e9 -- no number in a profile may be larger

export type Profile = {
	version: number,
	coins: number,
	xp: number,
	upgrades: { [string]: number }, -- level by id in UpgradeConfig
	achievements: { [string]: number }, -- 1 by id in AchievementConfig, once reached
	stats: { [string]: number },
	story: { [string]: number }, -- see Logic/Story
	pages: { [string]: number }, -- 1 by id in PageConfig, once found
	settings: { [string]: number }, -- number of the choice by id in SettingConfig, once chosen
}

local MIGRATIONS: { [number]: (any) -> any } = {
	-- The campaign was added.
	[1] = function(data)
		data.story, data.pages = {}, {}
		return data
	end,
	-- The options were added.
	[2] = function(data)
		data.settings = {}
		return data
	end,
}

function Profile.new(): Profile
	return {
		version = VERSION,
		coins = 0,
		xp = 0,
		upgrades = {},
		achievements = {},
		stats = {},
		story = {},
		pages = {},
		settings = {},
	}
end

local function number(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, MOST)
end

-- Ids the game does not know are kept: they may belong to something that comes back.
local function numbers(value: any): { [string]: number }
	local clean = {}
	for id, amount in if type(value) == "table" then value else {} do
		if type(id) == "string" then
			clean[id] = number(amount)
		end
	end
	return clean
end

-- A copy with every value checked.
function Profile.copy(profile: any): Profile
	return {
		version = profile.version,
		coins = number(profile.coins),
		xp = number(profile.xp),
		upgrades = numbers(profile.upgrades),
		achievements = numbers(profile.achievements),
		stats = numbers(profile.stats),
		story = numbers(profile.story),
		pages = numbers(profile.pages),
		settings = numbers(profile.settings),
	}
end

--[[
	Turns saved data into a profile. Returns nil and the reason if it must not be used or replaced:
	  "Damaged"  not something this game wrote
	  "Newer"    written by a newer version of the game, which may still be running on other servers
]]
function Profile.load(saved: any): (Profile?, string?)
	if saved == nil then
		return Profile.new(), nil
	end
	if type(saved) ~= "table" or type(saved.version) ~= "number" then
		return nil, "Damaged"
	end
	if saved.version > VERSION then
		return nil, "Newer"
	end
	local data = table.clone(saved)
	while data.version < VERSION do
		local from = data.version
		local migrate = MIGRATIONS[from]
		if not migrate then
			return nil, "Damaged"
		end
		data = migrate(data)
		data.version = from + 1
	end
	return Profile.copy(data), nil
end

return Profile
