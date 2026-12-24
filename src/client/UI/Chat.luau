--[[
	Roblox's own chat window. It starts at the top left, over our messages and the crew in the lobby, so on a
	computer it moves to the bottom left, where nothing of ours is. On a touch screen the thumb is there, so
	the window stays where Roblox puts it, and players close it with Roblox's chat button.
]]
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Focus = require(script.Parent.Focus)
local Responsive = require(script.Parent.Responsive)
local Theme = require(script.Parent.Theme)

local WIDTH, HEIGHT = 0.7, 0.8 -- of its normal size, to stay clear of what is in the middle

local Chat = {}

-- Is it at the bottom left now?
function Chat.isAtBottom(): boolean
	return UserInputService.PreferredInput ~= Enum.PreferredInput.Touch and not Responsive.isCompact()
end

local function arrange(window: ChatWindowConfiguration)
	local isAtBottom = Chat.isAtBottom()
	window.VerticalAlignment = if isAtBottom
		then Enum.VerticalAlignment.Bottom
		else Enum.VerticalAlignment.Top
	window.WidthScale = if isAtBottom then WIDTH else 1
	window.HeightScale = if isAtBottom then HEIGHT else 1
	window.BackgroundColor3 = Theme.Panel
	window.TextColor3 = Theme.Text
	window.FontFace = Theme.Font
end

function Chat.start()
	local window: ChatWindowConfiguration? = nil
	local function refresh()
		if window then
			arrange(window)
		end
	end
	local function find(child: Instance)
		if child:IsA("ChatWindowConfiguration") then
			window = child
			refresh()
		end
	end
	TextChatService.ChildAdded:Connect(find)
	for _, child in TextChatService:GetChildren() do
		find(child)
	end
	local isOn = true
	Focus.onChanged(function()
		if isOn == Focus.has("Menu") then -- the title screen has the left side for itself
			isOn = not isOn
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, isOn)
		end
	end)
	Responsive.onResize(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
end

return Chat
