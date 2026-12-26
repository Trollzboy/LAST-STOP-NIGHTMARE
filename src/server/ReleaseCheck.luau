-- Studio only: some seconds after Play, the Output window says what is still missing before the game can be published.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ShiftConfig = require(ReplicatedStorage.Shared.Config.ShiftConfig)
local Release = require(ReplicatedStorage.Shared.Logic.Release)
local PropImport = require(script.Parent.PropImport)
local SoundImport = require(script.Parent.SoundImport)
local DataService = require(script.Parent.Services.DataService)

local WAIT = 8 -- by then somebody has a body, and saving has worked or not

local ReleaseCheck = {}

local canSave: boolean? = nil

function ReleaseCheck.facts(): Release.Facts
	local player = Players:GetPlayers()[1]
	local humanoid = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return {
		isPublished = game.PlaceId ~= 0,
		isGroup = game.CreatorType == Enum.CreatorType.Group,
		maxPlayers = Players.MaxPlayers,
		wantedPlayers = ShiftConfig.MaxPlayers,
		isR15 = if humanoid then humanoid.RigType == Enum.HumanoidRigType.R15 else nil,
		canSave = canSave,
		skipsTitle = workspace:GetAttribute("SkipTitle") == true,
		props = PropImport.counts,
		missingSounds = SoundImport.missing,
	}
end

function ReleaseCheck.start()
	if not RunService:IsStudio() then
		return
	end
	DataService.onChanged(function(_, _, status: string)
		if status == "Ready" or status == "Unsaved" then
			canSave = status == "Ready"
		end
	end)
	task.delay(WAIT, function()
		print(Release.report(ReleaseCheck.facts()))
	end)
end

return ReleaseCheck
