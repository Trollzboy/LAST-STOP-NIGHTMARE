--[[
	Decides when faulty lights dip. Everyone works it out from the server's clock, so all players see
	the same flicker without any network traffic.

	Safety: fast flashing can trigger seizures. Only one light in the whole map may flicker in any
	slot, and at most twice, so the screen never gets near three flashes in a second. Keep it that way.
]]
local SLOT_SECONDS = 4
local FIRST_DIP = 0.12
local SECOND_DIP_AFTER = 0.55
local DIM = 0.2

local Flicker = {}

-- Ids run from 1 to this. Slots that pick an unused id stay quiet.
Flicker.MaxId = 8

-- A repeatable number from 0 to 1. Whole numbers only, so every device gets the same answer.
local function pick(slot: number, salt: number): number
	local n = (slot % 65536 * 40503 + salt * 30011) % 65521
	n = n * (n + salt * 7 + 1) % 65521
	return n / 65521
end

-- How bright the light with this id is at a time: 1 is normal, 0 is off.
function Flicker.level(id: number?, now: number): number
	local slot = now // SLOT_SECONDS
	if math.floor(pick(slot, 1) * Flicker.MaxId) + 1 ~= id then
		return 1
	end
	local since = now - slot * SLOT_SECONDS - (0.5 + pick(slot, 2) * 1.2)
	local secondDip = 0.15 + pick(slot, 3) * 0.7
	local isDim = (since >= 0 and since < FIRST_DIP)
		or (since >= SECOND_DIP_AFTER and since < SECOND_DIP_AFTER + secondDip)
	return if isDim then DIM else 1
end

--[[
	A worn tube never dips, but is never quite the same either: over many seconds it gets a little weaker and
	stronger again. From 0 (as new) to 1. Every lamp has its own `seed`.
]]
function Flicker.worn(seed: number, now: number): number
	local slow = 0.5 + 0.5 * math.sin(now / 17.3 + seed * 2.1)
	local quick = 0.5 + 0.5 * math.sin(now / 5.9 + seed)
	return slow * (0.55 + 0.45 * quick)
end

local SAG_EVERY, SAG_CHANCE = 150, 0.5
local SAG_DOWN, SAG_UP = 0.7, 1.8

-- Now and then the whole station gets less power for two or three seconds: 1 is normal. It sinks and rises, and
-- never goes out. That is only the old line. A blackout is always announced in words.
function Flicker.sag(now: number): number
	local slot = now // SAG_EVERY
	if pick(slot, 5) > SAG_CHANCE then
		return 1
	end
	local since = now - slot * SAG_EVERY - 20 - pick(slot, 6) * (SAG_EVERY - 45)
	local holds, depth = 1 + pick(slot, 7) * 1.6, 0.26 + pick(slot, 8) * 0.14
	local share = math.min(since / SAG_DOWN, (SAG_DOWN + holds + SAG_UP - since) / SAG_UP)
	share = math.clamp(share, 0, 1)
	return 1 - depth * share * share * (3 - 2 * share)
end

return Flicker
