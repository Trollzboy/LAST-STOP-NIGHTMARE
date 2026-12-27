--[[
	Runs the quiet scares: looks whether the night is calm for this player, lets Logic/Unease decide when it is
	time, and asks each kind in Client/Unease whether it fits where the player is.

	Nothing here changes the game. When something real happens, everything of it is gone at once.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EventConfig = require(Shared.Config.EventConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local UneaseConfig = require(Shared.Config.UneaseConfig)
local Unease = require(Shared.Logic.Unease)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Focus = require(Client.UI.Focus)
local Modal = require(Client.UI.Modal)
local Kinds = require(Client.Unease.Kinds)
local Sight = require(Client.Unease.Sight)
local GhostController = require(script.Parent.GhostController)
local PropController = require(script.Parent.PropController)
local ShiftClock = require(script.Parent.ShiftClock)

local UPDATE_SECONDS = 0.5
local HUSH_SECONDS = EventConfig.Events.Attendant.Warning.Seconds + 8
local COMPANY = 45 -- studs. Nobody nearer than this is alone

local UneaseController = {}

local night: any = nil -- of Logic/Unease
local playing: string? = nil
local dangerAt, hushedAt = -math.huge, -math.huge

-- Something real is happening.
function UneaseController.isDisturbed(): boolean
	local player = Players.LocalPlayer
	return SharedState.get("State") ~= "Shift"
		or SharedState.danger() ~= nil
		or SharedState.get("Power") == false
		or SharedState.get("CamerasDown") == true
		or GhostController.isAnyThere()
		or player:GetAttribute("Downed") ~= nil
		or player:GetAttribute("Hiding") ~= nil
		or os.clock() - hushedAt < HUSH_SECONDS
end

-- Or the player is not looking at the world.
function UneaseController.isBusy(): boolean
	return UneaseController.isDisturbed()
		or Focus.has() -- serving somebody, looking through a camera
		or Modal.isAnyOpen() -- reading
end

local function isStill(): boolean
	return not UneaseController.isBusy()
end

local function isAlone(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and not Sight.isAnyoneNear(root.Position, COMPANY)
end

local function begin(name: string, spot: any)
	playing = name
	local own = night
	task.spawn(function()
		local wasNoticed = Kinds[name].run(spot, isStill)
		playing = nil
		if own then
			own:done(name, spot, wasNoticed, ShiftClock.hour() or 6, isAlone())
		end
	end)
end

-- For the test menu: this kind, if it fits anywhere from here.
function UneaseController.force(name: string): boolean
	if playing or UneaseController.isBusy() or not Kinds[name] then
		return false
	end
	local spot = Kinds[name].find(function()
		return false
	end)
	if spot then
		begin(name, spot)
	end
	return spot ~= nil
end

function UneaseController.start()
	Net.remote(Net.Names.Cue).OnClientEvent:Connect(function(name: string)
		if name == "Hush" then
			hushedAt = os.clock()
		end
	end)
	local function watchState()
		if SharedState.get("State") == "Shift" then
			night = Unease.new(SharedState.get("Night") or 1, math.random)
		else
			night = nil
			PropController.unshift()
		end
	end
	SharedState.changed("State"):Connect(watchState)
	watchState()

	local since = 0
	RunService.RenderStepped:Connect(function(seconds: number)
		since += seconds
		if since < UPDATE_SECONDS then
			return
		end
		local passed = since
		since = 0
		if not night or workspace:GetAttribute(ShiftConfig.CalmAttribute) then
			return
		end
		if SharedState.danger() or SharedState.get("Power") == false then
			dangerAt = os.clock()
		end
		night:hush(UneaseConfig.AfterDanger - (os.clock() - dangerAt))
		night:hush(UneaseConfig.AfterAlert - Sounds.sinceGroup("Alerts"))
		local hour = ShiftClock.hour() or 6
		if not night:update(passed, not playing and isStill(), hour) or playing then
			return
		end
		local spots, fitting = {}, {}
		for _, name in night:kinds() do
			spots[name] = Kinds[name].find(function(spot)
				return night:isUsed(spot)
			end)
			if spots[name] ~= nil then
				table.insert(fitting, name)
			end
		end
		local name = night:pick(fitting)
		if name then
			begin(name, spots[name])
		else
			night:nothing()
		end
	end)
end

return UneaseController
