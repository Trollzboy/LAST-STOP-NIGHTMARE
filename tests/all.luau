-- Runs every test file, with the slow ones split up, side by side.   Run: lune run tests/all
local process = require("@lune/process")
local task = require("@lune/task")

local SHARDS = 4
local AT_ONCE = 4 -- more than there are processor cores only makes each one slower
local jobs = { { "tests/logic" }, { "tests/map" } }
for _, file in
	{
		"tests/cast",
		"tests/impostors",
		"tests/customers",
		"tests/coffee",
		"tests/motel",
		"tests/mechanic",
		"tests/jobs",
		"tests/creatures",
		"tests/ghosts",
		"tests/firstperson",
		"tests/game",
		"tests/horror",
		"tests/light",
		"tests/motion",
		"tests/team",
		"tests/progress",
		"tests/publish",
		"tests/props",
		"tests/scare",
		"tests/scenes",
		"tests/feedback",
		"tests/monkey",
		"tests/sound",
		"tests/story",
		"tests/title",
		"tests/ui",
		"tests/voice",
		"tests/weather",
		"tests/unease",
	}
do
	for i = 1, SHARDS do
		table.insert(jobs, { file, `{i}/{SHARDS}` })
	end
end

local left, failed = #jobs, false
local function work()
	while #jobs > 0 do
		local job = table.remove(jobs)
		local result = process.exec("lune", { "run", table.unpack(job) })
		-- Count it first: printing can fail if the output is cut off, and then this would wait forever.
		failed = failed or not result.ok
		left -= 1
		print(`{table.concat(job, " ")}\n{result.stdout}{result.stderr}`)
	end
end
for _ = 1, AT_ONCE do
	task.spawn(work)
end
while left > 0 do
	task.wait(0.1)
end
print(if failed then "SOME TESTS FAILED" else "ALL TESTS PASSED")
process.exit(if failed then 1 else 0)
