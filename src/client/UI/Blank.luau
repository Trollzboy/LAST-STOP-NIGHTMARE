--[[
	Takes everything off the screen for a moment, for a picture that has to be alone. The screens are put away as they
	are: whoever owns one can go on switching it on and off, and it is as it should be when it comes back.
	What covers the whole screen anyway (Theme.Layer.Fade and above) stays, and so does the thumbstick of Roblox.
]]
local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)

local NOT_OURS = { TouchGui = true, Chat = true, BubbleChat = true }

local Blank = {}

local away: Folder? = nil
local arriving: RBXScriptConnection? = nil

function Blank.set(isOn: boolean)
	local player = Players.LocalPlayer
	local screens = player:WaitForChild("PlayerGui")
	if isOn and not away then
		local folder = Instance.new("Folder")
		folder.Name = "ScreensAway"
		folder.Parent = player
		away = folder
		local function put(gui: Instance)
			if gui:IsA("ScreenGui") and gui.DisplayOrder < Theme.Layer.Fade and not NOT_OURS[gui.Name] then
				gui.Parent = folder
			end
		end
		arriving = screens.ChildAdded:Connect(function(gui)
			task.defer(function() -- Roblox does not let anything be moved at the moment it arrives
				if away == folder and gui.Parent == screens then
					put(gui)
				end
			end)
		end)
		for _, gui in screens:GetChildren() do
			put(gui)
		end
	elseif not isOn and away then
		(arriving :: RBXScriptConnection):Disconnect()
		local folder = away
		away, arriving = nil, nil
		for _, gui in folder:GetChildren() do
			gui.Parent = screens
		end
		folder:Destroy()
	end
end

return Blank
