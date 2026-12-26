-- What must be right before the game is published and cannot be set from code. ReleaseCheck reads the facts in Studio.
local MOST_NAMED = 6 -- sounds; more are only counted

local Release = {}

export type Facts = {
	isPublished: boolean, -- the place has a number on Roblox
	isGroup: boolean, -- a group owns it
	maxPlayers: number,
	wantedPlayers: number,
	isR15: boolean?, -- nil: nobody has a body yet
	canSave: boolean?, -- nil: not known yet
	skipsTitle: boolean,
	props: { [string]: { count: number, total: number } }, -- by file
	missingSounds: { string },
}
export type Line = { isDone: boolean, text: string }

-- Every line, with what is wrong first, in the order in which to put it right.
function Release.lines(facts: Facts): { Line }
	local lines: { Line } = {}
	local function add(isDone: boolean, done: string, wrong: string)
		table.insert(lines, { isDone = isDone, text = if isDone then done else wrong })
	end
	local files = {}
	for file in facts.props do
		table.insert(files, file)
	end
	table.sort(files)
	for _, file in files do
		local count, total = facts.props[file].count, facts.props[file].total
		add(
			count == total,
			`{file} is in the place`,
			if count == 0
				then `{file}.fbx is not imported. Simple blocks are shown instead`
				else `{file}.fbx is old: {total - count} of its {total} models are missing. Import the newest one`
		)
	end
	add(
		#facts.missingSounds == 0,
		"All sounds are in the place",
		if #facts.missingSounds <= MOST_NAMED
			then `Sounds are missing: {table.concat(facts.missingSounds, ", ")}`
			else `{#facts.missingSounds} sounds are missing. See docs/SOUND.md`
	)
	add(
		facts.isPublished,
		"The place is on Roblox",
		"The place is not on Roblox yet: File > Publish to Roblox"
	)
	if facts.isPublished then -- before that, Roblox has no settings to read
		add(
			facts.maxPlayers == facts.wantedPlayers,
			`A server takes {facts.wantedPlayers} players`,
			`A server takes {facts.maxPlayers} players. Set the server size to {facts.wantedPlayers}`
		)
		if facts.canSave ~= nil then
			add(
				facts.canSave,
				"Progress can be saved from Studio",
				"Saving is not tested: turn on Enable Studio Access to API Services, then play again"
			)
		end
	end
	if facts.isR15 ~= nil then
		add(facts.isR15, "Avatars are R15", "Avatars are not R15. Set the avatar type to R15")
	end
	add(not facts.skipsTitle, "The title screen is on", "Workspace attribute SkipTitle is on. Untick it")
	if facts.isGroup then
		add(
			false,
			"",
			"A group owns this game. Sounds uploaded by a person may be silent in it: listen for them"
		)
	end
	local sorted = {}
	for _, wanted in { false, true } do
		for _, line in lines do
			if line.isDone == wanted then
				table.insert(sorted, line)
			end
		end
	end
	return sorted
end

-- The same as text for the Output window.
function Release.report(facts: Facts): string
	local lines, left = Release.lines(facts), 0
	local rows = {}
	for _, line in lines do
		left += if line.isDone then 0 else 1
		table.insert(rows, `   {if line.isDone then "ok     " else "TO DO  "}{line.text}`)
	end
	local head = if left == 0
		then "[Publish] Nothing left to do in Studio. The rest is in docs/PUBLISH.md"
		else `[Publish] {left} {if left == 1 then "thing" else "things"} to do before you publish. See docs/PUBLISH.md`
	return head .. "\n" .. table.concat(rows, "\n")
end

return Release
