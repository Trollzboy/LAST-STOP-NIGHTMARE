--[[
	The Meter-Watcher. It came to read the meter on a night the counter was empty, was asked to come back at sunrise,
	and waited beside the meter for a sunrise that never came. It goes to the generator and reads it, and when it has
	done so the power stops.

	It sees nothing but light: any flashlight that is on, near enough and with nothing in between. Somebody in the dark
	could stand beside it.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoveConfig = require(ReplicatedStorage.Shared.Config.MoveConfig)
local Server = script.Parent.Parent
local Creature = require(Server.Entities.Creature)
local Notify = require(Server.Notify)
local PowerService = require(Server.Services.PowerService)

local FLAT = Vector3.new(1, 0, 1)
local HAND = Vector3.new(0, 1, 0) -- where a flashlight is held, over the middle of a body
local CROUCHED = HAND - Vector3.new(0, MoveConfig.CrouchEyes, 0)
local METER = Vector3.new(0, 4.6, 0)

local MeterWatcher = {}
MeterWatcher.__index = MeterWatcher
MeterWatcher.DoorPose = "Reach"

function MeterWatcher.new(creature: any, _now: number)
	local post = Creature.spots("MeterWatcher")[1]
	return setmetatable({
		first = post.Position,
		_creature = creature,
		_post = post,
		_readsSince = nil :: number?,
	}, MeterWatcher)
end

function MeterWatcher:notices(player: Player): Vector3?
	if player:GetAttribute("Flashlight") ~= true then
		return nil
	end
	local creature = self._creature
	local root = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	if ((root.Position - creature.feet) * FLAT).Magnitude > creature.config.Sight.Range then
		return nil
	end
	local hand = if player:GetAttribute("Pace") == "Crouch" then CROUCHED else HAND
	return if creature:canSee(root.Position + hand) then root.Position else nil
end

function MeterWatcher:hunt(now: number)
	local creature, post = self._creature, self._post
	if not self._readsSince then
		creature:go(post.Position, creature.config.HuntSpeed, now)
		if creature:isThere() then
			self._readsSince = now
			local look = post.CFrame.LookVector
			creature:halt(post.Position + look * 10)
			creature:hold("ReadMeter", creature.feet + look * 2.4 + METER, true)
		end
	elseif now - self._readsSince >= creature.config.ReadSeconds then
		creature:release()
		PowerService.set(false)
		Notify.everyone("The meter has stopped. Reset the generator", "Warning")
		creature:finish()
	end
end

-- A light somewhere else, and it has to begin again.
function MeterWatcher:tick()
	if not self._creature.isBusy then
		self._readsSince = nil
	end
end

return MeterWatcher
