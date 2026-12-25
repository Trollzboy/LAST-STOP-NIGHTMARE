--[[
	Everybody in the crew has a flashlight. Attribute of the player: Flashlight, true while it is on. The light
	itself is made on each player's device (FlashlightController); here it is only decided who has it on.
	It goes off when its owner is caught or hides, because then nobody holds it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Requests = require(script.Parent.Parent.Requests)

local FlashlightService = {}

function FlashlightService.start()
	local function join(player: Player)
		for _, name in { "Downed", "Hiding" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) then
					player:SetAttribute("Flashlight", nil)
				end
			end)
		end
		player.CharacterAdded:Connect(function()
			player:SetAttribute("Flashlight", nil)
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Requests.listen(
		Net.Names.Flashlight,
		{ args = { "boolean" }, needsAlive = true, burst = 5, perSecond = 2.5 },
		function(player: Player, isOn: boolean)
			player:SetAttribute("Flashlight", if isOn then true else nil)
		end
	)
end

return FlashlightService
