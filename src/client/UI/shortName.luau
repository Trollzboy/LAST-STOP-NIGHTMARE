-- Shortens a player's name so that what comes after it still fits. Names can hold any letters, so this counts
-- characters, not bytes.
local MOST = 14

return function(name: string): string
	local length = utf8.len(name)
	if not length or length <= MOST then
		return name
	end
	return name:sub(1, utf8.offset(name, MOST) - 1) .. "…"
end
