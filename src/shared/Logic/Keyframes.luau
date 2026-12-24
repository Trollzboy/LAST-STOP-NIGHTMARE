-- Finds where an hour falls in a list of keyframes sorted by `Hour`.
local Keyframes = {}

-- Returns the keyframes on either side, and how far between them (0 to 1).
function Keyframes.at<T>(keys: { T & { Hour: number } }, hour: number): (T, T, number)
	for i = 2, #keys do
		local from, to = keys[i - 1], keys[i]
		if hour < to.Hour then
			return from, to, math.clamp((hour - from.Hour) / (to.Hour - from.Hour), 0, 1)
		end
	end
	return keys[#keys], keys[#keys], 1
end

return Keyframes
