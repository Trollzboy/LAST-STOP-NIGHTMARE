--[[
	What players hear of their own body, and nobody else does: hard breathing after a sprint or a chase, a caught
	breath when they are seen, and their clothes when they get low. The heart is in SoundController.
	It tells nothing the player does not know already.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local OwnView = require(Client.OwnView)
local MoveController = require(script.Parent.MoveController)

local HEARD_FROM = 0.06 -- of OwnView.winded
local GASP_AFTER = 0.16 -- seconds. The warning comes first

local BodySoundController = {}

function BodySoundController.start()
	if not Sounds.isReady() then
		return
	end
	local player = Players.LocalPlayer
	local pace = MoveController.pace()
	MoveController.onChanged(function()
		local now = MoveController.pace()
		if now ~= pace and (now == "Crouch" or pace == "Crouch") then
			Sounds.play("Cloth", { speed = if now == "Crouch" then 0.9 else 1.05 })
		end
		pace = now
	end)
	player:GetAttributeChangedSignal("Hunted"):Connect(function()
		if player:GetAttribute("Hunted") then
			task.delay(GASP_AFTER, Sounds.play, "Gasp")
		end
	end)
	RunService.RenderStepped:Connect(function()
		local winded = OwnView.winded
		local isQuiet = winded < HEARD_FROM or player:GetAttribute("Downed") ~= nil
		Sounds.loop("Winded", if isQuiet then 0 else 0.25 + 0.75 * winded, 0.82 + 0.26 * winded)
	end)
end

return BodySoundController
