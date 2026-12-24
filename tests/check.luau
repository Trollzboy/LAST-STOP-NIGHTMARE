-- Tiny test helper: named cases, readable failures, and a non-zero exit code.
local process = require("@lune/process")

local Check = { passed = 0, failed = 0 }

--[[
	Optional argument, to run part of a file:
	  "2/4"        the second quarter of the cases
	  other text   cases whose name contains it
]]
local only = process.args[1]
local shard, shards = string.match(only or "", "^(%d+)/(%d+)$")
local count = 0

local function isSelected(name: string): boolean
	if shard then
		return count % tonumber(shards) == tonumber(shard) % tonumber(shards)
	end
	return not only or name:find(only, 1, true) ~= nil
end

function Check.case(name: string, fn: () -> ())
	count += 1
	if not isSelected(name) then
		return
	end
	local began = os.clock()
	local ok, message = xpcall(fn, function(e)
		return tostring(e) .. "\n" .. debug.traceback()
	end)
	if ok then
		Check.passed += 1
		print(string.format("  ok    %s  (%.1fs)", name, os.clock() - began))
	else
		Check.failed += 1
		print("  FAIL  " .. name .. "\n" .. message)
	end
end

function Check.equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end

function Check.near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
	end
end

function Check.finish()
	print(`\n{Check.passed} passed, {Check.failed} failed`)
	process.exit(if Check.failed == 0 then 0 else 1)
end

return Check
