--[[
	What Studio says is left to do before the game is published, and that nothing for tests reaches the live game.
	Run: lune run tests/publish [filter or shard]
]]
local Release = require("../src/shared/Logic/Release")
local Check = require("./check")
local Engine = require("./engine")
local Importer = require("./importer")
local Play = require("./play")
local case, equal = Check.case, Check.equal

local function facts(changes: { [string]: any }?): Release.Facts
	local all = {
		isPublished = true,
		isGroup = false,
		maxPlayers = 4,
		wantedPlayers = 4,
		isR15 = true,
		canSave = true,
		skipsTitle = false,
		props = { LastStopProps = { count = 48, total = 48 }, LastStopWork = { count = 13, total = 13 } },
		missingSounds = {},
	}
	for key, value in changes or {} do
		all[key] = value
	end
	return all :: any
end
local function wrong(changes): { string }
	local found = {}
	for _, line in Release.lines(facts(changes)) do
		if not line.isDone then
			table.insert(found, line.text)
		end
	end
	return found
end

case("the list: nothing to do when everything is right", function()
	equal(#wrong({}), 0)
	assert(Release.report(facts()):find("Nothing left to do", 1, true))
end)

case("the list: each thing that can be forgotten has its own line, and comes first", function()
	for _, row in
		{
			{ { maxPlayers = 30 }, "takes 30 players" },
			{ { isPublished = false }, "Publish to Roblox" },
			{ { isGroup = true }, "group" },
			{ { isR15 = false }, "R15" },
			{ { canSave = false }, "API Services" },
			{ { skipsTitle = true }, "SkipTitle" },
			{ { missingSounds = { "NightSounds" } }, "NightSounds" },
			{ { missingSounds = table.create(40, "Wrong") }, "40 sounds are missing" },
			{ { props = { LastStopWork = { count = 0, total = 13 } } }, "LastStopWork.fbx is not imported" },
			{ { props = { LastStopWork = { count = 10, total = 13 } } }, "3 of its 13" },
		}
	do
		local found = wrong(row[1])
		equal(#found, 1, row[2])
		assert(found[1]:find(row[2], 1, true), found[1])
		local report = Release.report(facts(row[1]))
		assert(report:find("1 thing to do", 1, true), report)
		assert(report:split("\n")[2]:find("TO DO", 1, true), report)
	end
end)

case("the list: says nothing about what it cannot know yet", function()
	equal(#wrong({ isR15 = false, canSave = false }), 2)
	local all = facts()
	all.isR15, all.canSave = nil, nil
	for _, line in Release.lines(all) do
		assert(not line.text:find("R15") and not line.text:find("saved"), line.text)
	end
	equal(
		#wrong({ isPublished = false, maxPlayers = 30, canSave = false }),
		1,
		"only that it is not published"
	)
end)

local function printed(isStudio: boolean, prepare: ((any) -> ())?): { string }
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = isStudio
	if prepare then
		prepare(engine)
	end
	local lines = {}
	engine.globals.print = function(...)
		table.insert(lines, table.concat({ ... }, " "))
	end
	engine:startServer()
	engine:join("Casey", 501)
	engine:run(15)
	equal(#engine.errors, 0, engine.errors[1])
	local found = {}
	for _, line in lines do
		if line:find("[Publish]", 1, true) then
			table.insert(found, line)
		end
	end
	return found
end

case("in Studio it is printed once, and knows which files are there", function()
	local bare = printed(true)
	equal(#bare, 1)
	for _, file in Importer.files do
		assert(bare[1]:find(`{file}.fbx is not imported`, 1, true), file)
	end
	local full = printed(true, function(engine)
		Importer.import(engine)
	end)
	assert(not full[1]:find("not imported", 1, true) and not full[1]:find("is old", 1, true), full[1])
end)

case(
	"in Studio, with the ids of the uploaded sounds, only the file that was never uploaded is missing",
	function()
		local report = printed(true, function(engine)
			engine.hasUploads = true
		end)[1]
		assert(report:find("Sounds are missing: NightSounds\n", 1, true), report)
	end
)

case("the live game prints nothing of it", function()
	equal(#printed(false), 0)
end)

case("the live game ignores the switches for tests, and has no test menu", function()
	local engine = Engine.new("build/LastStop.rbxl")
	engine.workspace:SetAttribute("TestCalm", true)
	engine.workspace:SetAttribute("TestNight", 7)
	engine:startServer()
	local player = engine:join("Casey", 501)
	engine:run(10)
	equal(#engine.errors, 0, engine.errors[1])
	for _, gui in player.PlayerGui:GetChildren() do
		assert(not gui.Name:find("Debug") and not gui.Name:find("Test"), gui.Name)
	end
	equal(Play.state(engine, "Night"), 1, "the night to play")
	equal(Play.state(engine, "Unlocked"), 1, "the nights that are open")
end)

Check.finish()
