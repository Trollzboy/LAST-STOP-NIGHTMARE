--[[
	What a player's decision about a customer leads to. Pure.
	Outcomes are Ledger outcomes. The second value names an entry in AnomalyConfig.Threat, or is nil.
]]
local Verdict = {}

-- Ignore: nobody decided, and they gave up waiting. It says nothing about what they were.
export type Action = "Serve" | "Refuse" | "Report" | "Ignore"

function Verdict.judge(
	case: { category: string, tell: string? },
	action: Action,
	rule: string?
): (string, string?)
	local isAnomaly = case.category == "Anomalous"
	if action == "Ignore" then
		return "WalkedOut", nil
	end
	if action == "Serve" then
		if isAnomaly then
			return "ServedAnomaly", "ServedAnomaly"
		end
		return "Served", nil
	elseif action == "Refuse" then
		return if isAnomaly then "Refused" else "RefusedWrongly", nil
	end
	assert(action == "Report", `Unknown verdict {action}`)
	if not isAnomaly then
		return "ReportedWrongly", nil
	elseif rule == case.tell then
		return "Reported", "Reported"
	end
	return "WrongRule", "WrongRule"
end

return Verdict
