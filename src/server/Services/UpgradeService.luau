--[[
	The station's upgrades tonight: the best of what everyone who worked this shift owns. Someone joining can
	make it better. Someone leaving never makes it worse.
	Clients read the levels as JSON in the "Upgrades" state.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Upgrades = require(Shared.Logic.Upgrades)
local SharedState = require(Shared.SharedState)
local DataService = require(script.Parent.DataService)
local ShiftService = require(script.Parent.ShiftService)

local UpgradeService = {}

local tonight: { [string]: number }? = nil

local function publish()
	SharedState.set("Upgrades", tonight and HttpService:JSONEncode(tonight))
end

local function include(player: Player)
	local profile = DataService.profile(player)
	if tonight and profile then
		tonight = Upgrades.best({ tonight, profile.upgrades })
		publish()
	end
end

-- The number to use for something that can be upgraded. See UpgradeConfig.
function UpgradeService.value(id: string): number
	return Upgrades.value(tonight or {}, id)
end

-- Start this before the services that ask for values when a shift begins.
function UpgradeService.start()
	DataService.onChanged(include)
	ShiftService.onShift(function(cleanup)
		tonight = Upgrades.best({})
		for _, player in Players:GetPlayers() do
			include(player)
		end
		publish()
		cleanup:add(function()
			tonight = nil
			publish()
		end)
	end)
end

return UpgradeService
