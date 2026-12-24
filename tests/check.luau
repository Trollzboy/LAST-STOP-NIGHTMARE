-- Tiny test helper: named cases, readable failures, and a non-zero exit code.
local process = require("@lune/process")

local Check = { passed = 0, failed = 0 }

function Check.case(name: string, fn: () -> ())
	local ok, message = xpcall(fn, function(e)
		return tostring(e) .. "\n" .. debug.traceback()
	end)
	if ok then
		Check.passed += 1
		print("  ok    " .. name)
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
