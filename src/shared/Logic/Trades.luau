-- What a player's own job (JobConfig) changes, and which one they start with. Pure.
local JobConfig = require("../Config/JobConfig")

local Trades = {}

local byId, numbers = {}, {}
for number, job in JobConfig.Jobs do
	byId[job.Id], numbers[job.Id] = job, number
end

function Trades.get(id: string?): any
	return byId[id :: string]
end

-- How it is saved.
function Trades.number(id: string): number
	return numbers[id]
end

-- How long this player holds the button of a prompt of this kind, compared with others.
function Trades.holdShare(id: string?, kind: string?): number
	local job = byId[id :: string]
	return if job and table.find(job.Kinds, kind) then JobConfig.HoldShare else 1
end

-- For somebody who has not chosen: the first job nobody has. With more players than jobs it starts again.
function Trades.free(taken: { string }): string
	local counts = {}
	for _, id in taken do
		counts[id] = (counts[id] or 0) + 1
	end
	local best, fewest = JobConfig.Order[1], math.huge
	for _, id in JobConfig.Order do
		if (counts[id] or 0) < fewest then
			best, fewest = id, counts[id] or 0
		end
	end
	return best
end

-- What one thing done counts for, in the own job. 0 for everything else.
function Trades.points(id: string?, kind: string): number
	local job = byId[id :: string]
	return if job then job.Points[kind] or 0 else 0
end

-- Coins for what was collected with points() over a night.
function Trades.bonus(points: number): number
	return math.min(math.floor(points + 1e-6), JobConfig.MostBonus)
end

return Trades
