--[[
	The four jobs of the crew: choosing one, what it changes, what it pays, and the uniform it comes with.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/jobs
]]
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Check = require("./check")
local Engine = require("./engine")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local JobConfig = load("src/shared/Config/JobConfig")
local MotelConfig = load("src/shared/Config/MotelConfig")
local NightConfig = load("src/shared/Config/NightConfig")
local ProgressConfig = load("src/shared/Config/ProgressConfig")
local RepairConfig = load("src/shared/Config/RepairConfig")
local UniformConfig = load("src/shared/Config/UniformConfig")
local Objectives = load("src/shared/Logic/Objectives")
local Trades = load("src/shared/Logic/Trades")
local case, equal, near = Check.case, Check.equal, Check.near
local gui, item, press, tagged, trigger, place, state, waitUntil, assertClean =
	Play.gui,
	Play.item,
	Play.press,
	Play.tagged,
	Play.trigger,
	Play.place,
	Play.state,
	Play.waitUntil,
	Play.assertClean

---------------------------------------------------------------- the rules

case("jobs: everything about one exists, and it is offered from the night there is work", function()
	local taken, tasks = {}, {}
	for number, job in JobConfig.Jobs do
		equal(Trades.get(job.Id).Name, job.Name)
		equal(Trades.number(job.Id), number)
		assert(UniformConfig.Uniforms[job.Id], `{job.Id} has no uniform`)
		assert(table.find(JobConfig.Order, job.Id), `{job.Id} is never given to anybody`)
		for _, kind in job.Kinds do
			equal(taken[kind], nil, `{kind} belongs to two jobs`)
			taken[kind] = job.Id
		end
		for _, id in job.Tasks do
			equal(tasks[id], nil, `{id} belongs to two jobs`)
			tasks[id] = job.Id
		end
	end
	equal(#JobConfig.Order, #JobConfig.Jobs)
	equal(Trades.get("Porter").FromNight, MotelConfig.FromNight)
	equal(Trades.get("Barista").FromNight, load("src/shared/Config/CoffeeConfig").FromNight)
	assert(RepairConfig.FromNight <= #NightConfig)
	equal(Trades.get(nil), nil)
	equal(Trades.get("Boss"), nil)
end)

case("whoever has not chosen gets a job nobody has, and a fifth starts again", function()
	local taken = {}
	for i = 1, 8 do
		local id = Trades.free(taken)
		equal(id, JobConfig.Order[(i - 1) % #JobConfig.Order + 1])
		table.insert(taken, id)
	end
	equal(Trades.free({ "Mechanic" }), "Clerk")
	equal(Trades.free({ "Clerk", "Clerk", "Barista" }), "Mechanic")
end)

case("pay: only work in the own job counts, and the bonus stays small", function()
	equal(Trades.points("Clerk", "Served"), 0.5)
	equal(Trades.points("Mechanic", "Served"), 0)
	equal(Trades.points(nil, "Served"), 0)
	equal(Trades.points("Clerk", "Nonsense"), 0)
	equal(Trades.bonus(0), 0)
	equal(Trades.bonus(0.9), 0)
	equal(Trades.bonus(10 * 0.1), 1, "ten items are one coin")
	equal(Trades.bonus(1e6), JobConfig.MostBonus)
	assert(JobConfig.MostBonus < load("src/shared/Config/TeamConfig").Pay.PerGoal, "worth more than a goal")
end)

case("hands: quicker in the own job, never slower elsewhere", function()
	for _, job in JobConfig.Jobs do
		for _, other in JobConfig.Jobs do
			for _, kind in other.Kinds do
				equal(Trades.holdShare(job.Id, kind), if job == other then JobConfig.HoldShare else 1)
			end
		end
	end
	equal(Trades.holdShare(nil, "Shelf"), 1)
	equal(Trades.holdShare("Clerk", nil), 1)
	assert(JobConfig.HoldShare > 0.4 and JobConfig.HoldShare < 1)
end)

case("the to-do list has the same entries for everybody, only in another order", function()
	local facts = {
		hasPower = false,
		isRearDoorOpen = false,
		queue = 1,
		hasCashier = false,
		guests = 1,
		lodgers = 1,
		calls = { 11 },
		used = { 12 },
		cars = 1,
		repair = "Oil",
		areCamerasDown = false,
		emptyShelves = 1,
		lowShelves = 1,
		pagesLeft = 0,
		pages = 0,
	}
	local function ids(trade: string?): { string }
		(facts :: any).trade = trade
		local found = {}
		for _, objective in Objectives.list(facts) do
			table.insert(found, objective.id)
		end
		return found
	end
	local plain = ids(nil)
	for _, job in JobConfig.Jobs do
		local own = ids(job.Id)
		equal(#own, #plain)
		equal(own[1], "Power")
		table.sort(own)
		local sorted = table.clone(plain)
		table.sort(sorted)
		equal(table.concat(own, ","), table.concat(sorted, ","), job.Id)
	end
end)

---------------------------------------------------------------- choosing

local function choose(engine, player, id: string)
	press(engine, item(player, "Lobby", "Job"))
	engine:run(0.4)
	press(engine, gui(player, "Jobs"):FindFirstChild(id, true).Choose)
	engine:run(0.3)
end
local function lobby(names: { string }, prepare: ((any) -> ())?)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestCalm", true)
	engine.workspace:SetAttribute("TestShiftSeconds", 1080)
	engine.workspace:SetAttribute("TestNight", #NightConfig)
	if prepare then
		prepare(engine)
	end
	engine:startServer()
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	engine:run(1)
	return engine, players
end
local function begin(engine, players)
	for _, player in players do
		press(engine, item(player, "Lobby", "Ready"))
	end
	waitUntil(engine, 30, "the shift", function()
		return state(engine, "State") == "Shift"
	end)
	engine:run(1)
end

case("the lobby: everybody has a job, can choose another, and everybody sees it", function()
	local engine, players = lobby({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	equal(p:GetAttribute("Trade"), "Clerk")
	equal(q:GetAttribute("Trade"), "Mechanic")
	equal(item(p, "Lobby", "Job").Text, "Your job: Clerk")
	choose(engine, p, "Porter")
	equal(p:GetAttribute("Trade"), "Porter")
	equal(item(p, "Lobby", "Job").Text, "Your job: Motel desk")
	local own = gui(p, "Jobs"):FindFirstChild("Porter", true).Choose
	equal(own.Text, "Your job")
	equal(own.Interactable, false)
	local function says(player, text: string): boolean
		for _, screen in { "Lobby", "Jobs" } do
			for _, label in gui(player, screen):GetDescendants() do
				if label:IsA("TextLabel") and label.Text:find(text, 1, true) then
					return true
				end
			end
		end
		return false
	end
	assert(says(q, "Motel desk, not ready") or says(q, "Motel desk, "), "the crew does not see it")
	assert(says(q, "Motel desk, also Casey"), "the window does not say who has it")
	-- Two may have the same one, and a newcomer gets one that is free.
	press(engine, item(p, "Jobs", "Close"))
	choose(engine, q, "Porter")
	equal(q:GetAttribute("Trade"), "Porter")
	local late = engine:join("Sam", 3)
	engine:run(1)
	equal(late:GetAttribute("Trade"), "Clerk")
	engine:leave(p)
	engine:run(0.3)
	assert(not says(q, "also Casey"), "somebody who left")
	assertClean(engine)
end)

case("a choice is saved and counts next time; without one there is nothing to save", function()
	local store = `{ProgressConfig.Save.StudioStore}/Player_1`
	local engine, players = lobby({ "Casey", "Robin" })
	choose(engine, players[1], "Barista")
	engine:leave(players[1])
	engine:leave(players[2])
	engine:run(5)
	equal(serde.decode("json", engine.cloud.values[store]).profile.settings[JobConfig.Setting], 2)
	local again, back = lobby({ "Casey", "Robin" }, function(new)
		new.cloud.values = engine.cloud.values
	end)
	again:run(2)
	equal(back[1]:GetAttribute("Trade"), "Barista")
	assertClean(again)
end)

case("a broken save: a job that does not exist is not worn", function()
	for _, saved in { 0, 99, 1.5, -1, "Clerk", true } do
		local engine, players = lobby({ "Casey" }, function(engine)
			Play.given(engine.cloud, 1, { settings = { [JobConfig.Setting] = saved } })
		end)
		engine:run(1)
		equal(players[1]:GetAttribute("Trade"), "Clerk", `{saved}`)
		assertClean(engine)
	end
end)

case("hostile client: no job but these four, and no changing it for a better bonus during a shift", function()
	local engine, players = lobby({ "Casey", "Robin" })
	local p = players[1]
	for _, value in { 0, 5, -1, 1.5, 0 / 0, math.huge, "Mechanic", true, {} } do
		Play.send(engine, p, "ChooseJob", value)
		engine:run(0.3)
		equal(p:GetAttribute("Trade"), "Clerk", `{value}`)
	end
	Play.send(engine, p, "ChooseJob")
	Play.send(engine, p, "ChooseJob", 4, 2)
	engine:run(0.5)
	equal(players[2]:GetAttribute("Trade"), "Mechanic", "somebody else's")
	Play.send(engine, p, "ChooseJob", 1)
	engine:run(0.5)
	begin(engine, players)
	Play.send(engine, p, "ChooseJob", 2)
	engine:run(0.5)
	equal(p:GetAttribute("Trade"), "Clerk", "changed during the shift")
	assertClean(engine)
end)

---------------------------------------------------------------- what it changes

case("a shift: the own job is quicker on your own screen only, and anybody can do anything", function()
	local engine, players = lobby({ "Casey" })
	local p = players[1]
	begin(engine, players)
	local crate, generator = tagged(engine, "SupplyCrate")[1], tagged(engine, "Generator")[1]
	local function hold(part): number
		place(p, part.Position.X + 3, part.Position.Z)
		engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(function(owner)
			return owner == p
		end, part.ProximityPrompt, roblox.Enum.ProximityPromptInputType.Keyboard)
		engine:run(0.1)
		local seconds = part.ProximityPrompt.HoldDuration
		engine.signal(part.ProximityPrompt, "PromptHidden"):fire()
		engine:run(0.1)
		return seconds
	end
	near(hold(crate), crate.ProximityPrompt:GetAttribute("HoldSeconds") * JobConfig.HoldShare, 0.001)
	near(hold(generator), generator.ProximityPrompt:GetAttribute("HoldSeconds"), 0.001)
	place(p, crate.Position.X + 3, crate.Position.Z)
	trigger(engine, crate, p)
	assert(p:GetAttribute("BoxCount"), "cannot do their job")
	for _, bench in tagged(engine, "PartsBench") do
		place(p, bench.Position.X, bench.Position.Z + 3)
		trigger(engine, bench, p)
		assert(p:GetAttribute("Part"), "a clerk may not take a battery")
		break
	end
	assertClean(engine)
end)

-- Repairs one car, then ends the night. Returns everything on the results, and the coins of the first player.
local function payOf(trade: string): (string, number)
	local engine, players = lobby({ "Casey" }, function(engine)
		local job = engine:require(engine.game:GetService("ReplicatedStorage").Shared.Logic.RepairJob)
		job.pick = function()
			return "Oil"
		end
	end)
	if trade ~= "Clerk" then
		choose(engine, players[1], trade)
		press(engine, item(players[1], "Jobs", "Close"))
	end
	begin(engine, players)
	local p = players[1]
	Play.command(engine, p, "Mechanic:Next")
	local car = waitUntil(engine, 60, "a broken car", function()
		return tagged(engine, "Repair")[1]
	end)
	local function use(part, away: number)
		place(p, part.Position.X, part.Position.Z + away)
		trigger(engine, part, p)
	end
	use(car, -4)
	for _, bench in tagged(engine, "PartsBench") do
		if bench:GetAttribute("Part") == "Oil" then
			use(bench, 3)
		end
	end
	use(car, -4)
	engine:run(60)
	Play.command(engine, p, "Dawn")
	waitUntil(engine, 60, "the results", function()
		return state(engine, "State") == "Results"
	end)
	engine:run(1)
	local texts = {}
	for _, label in gui(p, "Results"):GetDescendants() do
		if label:IsA("TextLabel") then
			table.insert(texts, label.Text)
		end
	end
	assertClean(engine)
	local all = table.concat(texts, " | ")
	return all, tonumber(all:match("You earned (%d+) coins")) or 0
end

case("the results say when the own job paid something, and only then", function()
	local mechanic, more = payOf("Mechanic")
	local clerk, less = payOf("Clerk")
	assert(mechanic:find("own job", 1, true), mechanic)
	assert(not clerk:find("own job", 1, true), clerk)
	assert(more > less and more - less <= JobConfig.MostBonus, `{more} and {less}`)
end)

---------------------------------------------------------------- uniforms

-- With and without the file with the clothes.
for _, isImported in { true, false } do
	case(
		`uniforms: over the own avatar, {if isImported then "from the file" else "plain ones without it"}`,
		function()
			local engine, players = lobby(
				{ "Casey" },
				function(engine) -- alone: here all screens share one world
					if isImported then
						Importer.import(engine)
					end
				end
			)
			engine:run(3)
			local p = players[1]
			local character = p.Character
			local before = {}
			for _, thing in character:GetChildren() do
				if thing.Name ~= "Uniform" and thing:IsA("BasePart") then
					before[thing] = thing.Transparency
				end
			end
			local function worn(): (number, any)
				local folder, count = nil, 0
				for _, thing in character:GetChildren() do
					if thing.Name == "Uniform" then
						folder, count = thing, count + 1
					end
				end
				equal(count, 1, "uniforms at once")
				return #folder:GetChildren(), folder
			end
			for _, job in JobConfig.Jobs do
				Play.send(engine, p, "ChooseJob", Trades.number(job.Id))
				engine:run(1.5)
				local pieces, folder = worn()
				local uniform = UniformConfig.Uniforms[job.Id]
				equal(pieces, if isImported then #uniform.Meshes else #uniform.Blocks, job.Id)
				for _, piece in folder:GetChildren() do
					equal(piece.CanCollide or piece.CanQuery or piece.CanTouch, false, "in the way")
					equal(piece.Anchored, false)
					equal(piece.Massless, true)
					local weld = piece:FindFirstChildOfClass("Weld")
					assert(
						weld and weld.Part0.Parent == character and weld.Part1 == piece,
						"hangs on nothing"
					)
					assert(weld.Part0.Name ~= "Head", "something in the face")
					local reach = weld.C0.Position.Magnitude + piece.Size.Magnitude / 2
					assert(reach < 3.4, `{piece.Name} of {job.Id} reaches {reach} studs`)
				end
			end
			for thing, transparency in before do
				assert(thing.Parent == character, `{thing.Name} was taken away`)
				equal(thing.Transparency, transparency, thing.Name)
			end
			-- An avatar that grows, and one that starts again.
			character.UpperTorso.Size *= 1.2
			engine:run(1.5)
			local _, folder = worn()
			assert(#folder:GetChildren() > 0)
			character:FindFirstChildOfClass("Humanoid").Health = 0
			engine:run(8)
			character = p.Character
			worn()
			assertClean(engine)
		end
	)
end

case("first person: looking down you see your uniform, and never your own head", function()
	local engine, players = lobby({ "Casey" })
	begin(engine, players)
	engine.draws = true
	engine:run(3)
	local character = players[1].Character
	local folder = character:FindFirstChild("Uniform")
	assert(folder and #folder:GetChildren() > 0, "no uniform during a shift")
	for _, piece in folder:GetChildren() do
		equal(piece.LocalTransparencyModifier, 0, piece.Name)
	end
	equal(character.Head.LocalTransparencyModifier, 1)
	assertClean(engine)
end)

case("a body with other limbs keeps its own clothes, and nothing breaks", function()
	local engine, players = lobby({ "Casey" })
	engine:run(1)
	local character = players[1].Character
	character.LowerTorso:Destroy()
	engine:run(3)
	equal(character:FindFirstChild("Uniform"), nil)
	assertClean(engine)
end)

Check.finish()
