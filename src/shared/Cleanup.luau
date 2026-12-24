-- Collects things that must be undone together: connections, instances, functions and threads.
local Cleanup = {}
Cleanup.__index = Cleanup

function Cleanup.new()
	return setmetatable({ _items = {} :: { any } }, Cleanup)
end

function Cleanup:add<T>(item: T): T
	table.insert(self._items, item)
	return item
end

-- Safe to call more than once; the object can be reused afterwards.
function Cleanup:clean()
	local items = self._items
	self._items = {}
	for i = #items, 1, -1 do
		local item = items[i]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			item:Destroy()
		elseif kind == "function" then
			item()
		elseif kind == "thread" then
			task.cancel(item)
		else
			error(`Cleanup cannot handle a {kind}`)
		end
	end
end

return Cleanup
