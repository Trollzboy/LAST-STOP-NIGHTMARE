-- Converts real time into in-game time. Pure: no Roblox APIs.
local Clock = {}

function Clock.hourAt(elapsed: number, length: number, startHour: number, endHour: number): number
	if length <= 0 then
		return endHour
	end
	return startHour + math.clamp(elapsed / length, 0, 1) * (endHour - startHour)
end

function Clock.isOver(elapsed: number, length: number): boolean
	return elapsed >= length
end

-- 0 -> "12:00 AM", 2.5 -> "2:30 AM", 13 -> "1:00 PM"
function Clock.format(hour: number): string
	-- The small offset stops 2.9999999 showing as 2:59 when 3:00 was meant.
	local totalMinutes = math.floor(hour * 60 + 1e-6) % (24 * 60)
	local h = totalMinutes // 60
	local suffix = if h < 12 then "AM" else "PM"
	local shown = if h % 12 == 0 then 12 else h % 12
	return string.format("%d:%02d %s", shown, totalMinutes % 60, suffix)
end

return Clock
