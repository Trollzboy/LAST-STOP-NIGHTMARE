--[[
	The player's choices from SettingConfig. A choice counts at once; the server only keeps it for next time.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SettingConfig = require(Shared.Config.SettingConfig)
local Net = require(Shared.Net)
local ProgressView = require(script.Parent.ProgressView)

local Settings = {}

local chosen: { [string]: number } = {} -- since joining
local listeners: { () -> () } = {}

local function tell()
	for _, listener in listeners do
		listener()
	end
end

-- The number of the choice.
function Settings.get(id: string): number
	for _, setting in SettingConfig do
		if setting.Id == id then
			local saved = chosen[id] or ProgressView.profile().settings[id]
			return if saved and setting.Choices[saved] then saved else setting.Default
		end
	end
	error(`Unknown setting "{id}"`)
end

function Settings.choose(id: string, choice: number)
	if Settings.get(id) == choice then
		return
	end
	chosen[id] = choice
	Net.remote(Net.Names.SaveSetting):FireServer(id, choice)
	tell()
end

-- Calls back now, and whenever a choice changes.
function Settings.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

function Settings.start()
	ProgressView.onChanged(tell)
end

return Settings
