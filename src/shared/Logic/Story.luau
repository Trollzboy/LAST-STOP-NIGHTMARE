--[[
	The campaign: which nights a player may choose, which pages they have found, and how it ends for them. Pure.

	In a profile, `pages` has 1 for each page found, by Id, and `story` has these numbers:
	  Unlocked    the highest night unlocked. Missing means 1
	  Met3, Let3  how many that were not people Night 3 had, and how many of those were served. From the best
	              time this player survived it. The same for every night of the story
]]
local NightConfig = require("../Config/NightConfig")
local PageConfig = require("../Config/PageConfig")
local StoryConfig = require("../Config/StoryConfig")
local Progress = require("./Progress")

local Story = {}

export type Ending = "Truth" | "Bad" | "Escape"
type Night = { number: number, survived: boolean, share: number, met: number, served: number }

Story.PageCount = #PageConfig

-- "Night 3: Camera four". Nights after the story have only their name.
function Story.nightName(number: number): string
	local title = NightConfig[number].Title
	return if number <= StoryConfig.LastNight then `Night {number}: {title}` else title
end

-- "Night 3", for where there is little room.
function Story.shortName(number: number): string
	return if number <= StoryConfig.LastNight then `Night {number}` else NightConfig[number].Title
end

function Story.pagesOf(night: number): { any }
	local list = {}
	for _, page in PageConfig do
		if page.Night == night then
			table.insert(list, page)
		end
	end
	return list
end

function Story.page(id: any): any
	for _, page in PageConfig do
		if page.Id == id then
			return page
		end
	end
	return nil
end

---------------------------------------------------------------- nights

function Story.unlocked(profile: any): number
	return math.clamp(profile.story.Unlocked or 1, 1, #NightConfig)
end

function Story.isNight(number: any, unlocked: number): boolean
	return type(number) == "number" and number % 1 == 0 and number >= 1 and number <= unlocked
end

local function share(let: number, met: number): number
	return if met > 0 then let / met else 0
end

-- Adds a night to a profile. Returns the night it unlocked, or nil.
function Story.addNight(profile: any, night: Night): number?
	if not night.survived or not Progress.counts(night.share) then
		return nil
	end
	local story, n = profile.story, night.number
	if n <= StoryConfig.LastNight then
		local met, let = story[`Met{n}`], story[`Let{n}`]
		if not met or share(night.served, night.met) <= share(let or 0, met) then
			story[`Met{n}`], story[`Let{n}`] = night.met, night.served
		end
	end
	local nextNight = math.min(n + 1, #NightConfig)
	if nextNight > Story.unlocked(profile) then
		story.Unlocked = nextNight
		return nextNight
	end
	return nil
end

---------------------------------------------------------------- pages

-- Returns whether it was new to them.
function Story.addPage(profile: any, id: string): boolean
	if not Story.page(id) or profile.pages[id] then
		return false
	end
	profile.pages[id] = 1
	profile.stats.Pages = Story.pagesFound({ profile })
	return true
end

-- How many different pages these players have found between them.
function Story.pagesFound(profiles: { any }): number
	local count = 0
	for _, page in PageConfig do
		for _, profile in profiles do
			if profile.pages[page.Id] then
				count += 1
				break
			end
		end
	end
	return count
end

---------------------------------------------------------------- the ending

-- The share of everything that was not a person that this player let through, over the story so far, 0 to 1.
function Story.townShare(profile: any): number
	local met, let = 0, 0
	for n = 1, StoryConfig.LastNight do
		met += profile.story[`Met{n}`] or 0
		let += profile.story[`Let{n}`] or 0
	end
	return share(let, met)
end

function Story.townText(profile: any): string
	local let = Story.townShare(profile)
	for _, line in StoryConfig.Town do
		if let < line.Below then
			return line.Text
		end
	end
	error("The last line about the town must fit any share")
end

function Story.knowsEnough(pages: number): boolean
	return pages >= StoryConfig.PagesForTruth
end

-- `clockedOut`: the crew knew who the last customer was, and let him go.
function Story.ending(profile: any, clockedOut: boolean): Ending
	if clockedOut then
		return "Truth"
	end
	return if Story.townShare(profile) >= StoryConfig.BadFrom then "Bad" else "Escape"
end

return Story
