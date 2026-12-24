-- Runs every test file, with the slow one split up, side by side.   Run: lune run tests/all
local process = require("@lune/process")
local task = require("@lune/task")

local SHARDS = 4
local jobs = { { "tests/logic" }, { "tests/map" } }
for i = 1, SHARDS do
	table.insert(jobs, { "tests/game", `{i}/{SHARDS}` })
end

local left, failed = #jobs, false
for _, job in jobs do
	task.spawn(function()
		local result = process.exec("lune", { "run", table.unpack(job) })
		print(`{table.concat(job, " ")}\n{result.stdout}{result.stderr}`)
		failed = failed or not result.ok
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.1)
end
print(if failed then "SOME TESTS FAILED" else "ALL TESTS PASSED")
process.exit(if failed then 1 else 0)
