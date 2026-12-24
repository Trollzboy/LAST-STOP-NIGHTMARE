--[[
	Which screens want the middle of the screen right now: the title, the register, the cameras, hiding, danger.
	Others make way for them: the crew list closes on a small screen, and the clock leaves out its extras.
]]
local Focus = {}

local active: { [string]: boolean } = {}
local listeners: { () -> () } = {}

function Focus.set(name: string, isOn: boolean)
	if (active[name] == true) ~= isOn then
		active[name] = if isOn then true else nil
		for _, listener in listeners do
			listener()
		end
	end
end

-- Is this one active? Without a name: is any?
function Focus.has(name: string?): boolean
	if name then
		return active[name] == true
	end
	return next(active) ~= nil
end

function Focus.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

return Focus
