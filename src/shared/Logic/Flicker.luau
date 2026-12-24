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

return Flicker
