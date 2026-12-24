-- The first script that runs on a player's device.
local First = script.Parent
for _, name in { "Identity", "Logo", "Loading" } do
	First:WaitForChild(name)
end
require(First.Loading).show()
