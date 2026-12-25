--[[
	Every kind of quiet scare. Each has:
	  find(isUsed)            a place where it could happen right now, or nil
	  run(spot, isStill)      does it, in its own thread, and returns whether the player can have noticed. When
	                          isStill() says no (something real is happening), it has to be gone at once
]]
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local LookConfig = require(Shared.Config.LookConfig)
local UneaseConfig = require(Shared.Config.UneaseConfig)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Place = require(Client.Place)
local Ear = require(Client.Audio.Ear)
local Sounds = require(Client.Audio.Sounds)
local DoorController = require(Client.Controllers.DoorController)
local EyeController = require(Client.Controllers.EyeController)
local LightsController = require(Client.Controllers.LightsController)
local PropController = require(Client.Controllers.PropController)
local Shapes = require(script.Parent.Shapes)
local Sight = require(script.Parent.Sight)

local FRAME = 1 / 30
local CHEST = Vector3.new(0, 2.6, 0) -- above a spot on the ground

local Kinds = {}

export type Kind = {
	find: (isUsed: (any) -> boolean) -> any?,
	run: (spot: any, isStill: () -> boolean) -> boolean,
}

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

-- Waits, but not longer than it is still allowed. Returns whether it is.
local function pause(seconds: number, isStill: () -> boolean): boolean
	local left = seconds
	while left > 0 and isStill() do
		left -= task.wait(math.min(left, 0.25))
	end
	return isStill()
end

local function body(): BasePart?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isIndoors(): boolean
	local place = Place.main()
	return LookConfig.Indoors[place] == true and place ~= "Lobby"
end

---------------------------------------------------------------- somebody stands out there

Kinds.Figure = {
	find = function(isUsed)
		local config, good = UneaseConfig.Figure, {}
		local night = SharedState.get("Night") or 1
		for _, spot in Sight.spots("Figure") do
			local distance = Sight.distance(spot.Position)
			if
				not isUsed(spot)
				and night >= (spot:GetAttribute("FromNight") or 1)
				and distance > config.Near + 14
				and distance < config.Far
				and Sight.angle(spot.Position) > config.Hidden
				and Sight.isClear(spot.Position + CHEST) -- else nobody could ever see them
				and not Sight.isAnyoneNear(spot.Position, 20)
			then
				table.insert(good, spot)
			end
		end
		return Sight.any(good)
	end,

	run = function(spot, isStill)
		local config = UneaseConfig.Figure
		local most = config.Count[math.clamp(SharedState.get("Night") or 1, 1, #config.Count)]
		local count = math.min(spot:GetAttribute("Group") or 1, 1 + math.floor(math.random() * most))
		local shapes = Shapes.new(count)
		shapes:place(spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0))
		shapes:show(0)
		local chest = spot.Position + CHEST
		local seen, waited, stare = 0, 0, between(config.Stare)
		local isLeaving = false
		while waited < config.Waits do
			local dt = task.wait(FRAME)
			waited += dt
			if not isStill() or Sight.distance(chest) < config.Near then
				isLeaving = true
				break
			end
			local isLooked = Sight.angle(chest) < config.Seen and Sight.isClear(chest)
			if isLooked then
				if seen < config.Notice and seen + dt >= config.Notice then
					EyeController.kick("Glimpse")
				end
				seen += dt
				if seen > stare then
					isLeaving = true
					break
				end
			elseif seen >= config.Notice and Sight.angle(chest) > config.Hidden then
				break -- looked away: nobody there any more
			end
		end
		if isLeaving then
			local fade = if isStill() then config.Fade else config.Fade / 3
			local left = fade
			while left > 0 do
				left -= task.wait(FRAME)
				shapes:show(1 - math.max(left, 0) / fade)
			end
		end
		shapes:destroy()
		return seen >= config.Notice
	end,
}

---------------------------------------------------------------- something goes past a window

local function pathOf(spot: BasePart): (CFrame, CFrame)
	local half = CFrame.new(spot.Size.X / 2, -spot.Size.Y / 2, 0)
	local along = spot.CFrame.Rotation * CFrame.Angles(0, math.rad(-90), 0) -- looking down its X axis
	return CFrame.new((spot.CFrame * CFrame.new(-spot.Size.X / 2, -spot.Size.Y / 2, 0)).Position) * along,
		CFrame.new((spot.CFrame * half).Position) * along
end

Kinds.Passer = {
	find = function(isUsed)
		local config, good = UneaseConfig.Passer, {}
		if GuiService.ReducedMotionEnabled then
			return nil -- something that rushes past is just what they asked not to have
		end
		for _, spot in Sight.spots("Passer") do
			local chest = spot.Position + CHEST
			local angle = Sight.angle(chest)
			if
				not isUsed(spot)
				and spot:GetAttribute("From") == Place.main()
				and angle > config.Edge[1]
				and angle < config.Edge[2]
				and Sight.distance(spot.Position) < config.Reach
				and Sight.isClear(chest)
				and not Sight.isAnyoneNear(spot.Position, config.Alone)
			then
				table.insert(good, spot)
			end
		end
		return Sight.any(good)
	end,

	run = function(spot, isStill)
		local config = UneaseConfig.Passer
		local from, to = pathOf(spot)
		if math.random() < 0.5 then
			from, to = to * CFrame.Angles(0, math.pi, 0), from * CFrame.Angles(0, math.pi, 0)
		end
		local shapes = Shapes.new(1)
		local length, gone = (to.Position - from.Position).Magnitude, 0
		shapes:place(from)
		while gone < length and isStill() do
			gone += config.Speed * task.wait()
			-- It walks: a little up and down, twice for every two steps.
			local bob = 0.09 * math.abs(math.sin(gone / 4.6 * math.pi))
			local lean = CFrame.Angles(0, 0, math.rad(1.6) * math.sin(gone / 4.6 * math.pi))
			shapes:place(from * CFrame.new(0, bob, -math.min(gone, length)) * lean)
			-- Out of the dark, and into it.
			shapes:show(1 - math.clamp(math.min(gone, length - gone) / config.Fades, 0, 1))
		end
		shapes:destroy()
		return gone > length * 0.5
	end,
}

---------------------------------------------------------------- a lamp goes out

Kinds.Lamp = {
	find = function(isUsed)
		local config, good = UneaseConfig.Lamp, {}
		if isIndoors() and Place.main() ~= "Store" then
			return nil -- it cannot be seen from there
		end
		for _, lamp in CollectionService:GetTagged(MapTags.LampBeam) do
			local distance = Sight.distance(lamp.Position)
			-- Only the ones by the road: nobody works under them.
			if
				not isUsed(lamp)
				and not lamp:HasTag(MapTags.PowerLight)
				and distance > config.Near
				and distance < config.Far
				and Sight.angle(lamp.Position) < 75
			then
				table.insert(good, lamp)
			end
		end
		return Sight.any(good)
	end,

	run = function(lamp, isStill)
		local config = UneaseConfig.Lamp
		LightsController.sink(lamp, 0, config.Fade)
		Sounds.play("Dying", { at = lamp.Position })
		pause(config.Fade + between(config.Dark), isStill)
		LightsController.sink(lamp, 1, config.Fade)
		return true
	end,
}

---------------------------------------------------------------- a door stands ajar

Kinds.Door = {
	find = function(isUsed)
		local config, good = UneaseConfig.Door, {}
		for _, part in CollectionService:GetTagged(MapTags.Door) do
			local distance = Sight.distance(part.Position)
			if
				not isUsed(part)
				and not part:HasTag(MapTags.RearDoor)
				and not part:GetAttribute("IsOpen")
				and distance > config.Near
				and distance < config.Far
				and (Sight.angle(part.Position) > config.Unseen or not Sight.isClear(part.Position))
				and not Sight.isAnyoneNear(part.Position, config.Near)
			then
				table.insert(good, part)
			end
		end
		return if isIndoors() then Sight.any(good) else nil
	end,

	run = function(part, isStill)
		local config = UneaseConfig.Door
		DoorController.lean(part, between(config.Degrees))
		Sounds.play("Ajar", { at = part.Position })
		pause(between(config.Seconds), isStill)
		-- It is shut again when nobody looks, or is just a door again when somebody uses it.
		while isStill() and not part:GetAttribute("IsOpen") and Sight.sees(part.Position) do
			task.wait(0.3)
		end
		DoorController.lean(part, 0)
		return true
	end,
}

---------------------------------------------------------------- steps

local function stepAt(position: Vector3, isStone: boolean, level: number)
	Sounds.play(if isStone then "GhostStone" else "GhostTile", { at = position, level = level })
end

Kinds.Steps = {
	find = function(isUsed)
		local config, good = UneaseConfig.Steps, {}
		if not Sounds.has("GhostTile") then
			return nil
		end
		local own = Ear.room()
		for _, spot in Sight.spots("Steps") do
			local distance = Sight.distance(spot.Position)
			if
				not isUsed(spot)
				and distance > config.Near
				and distance < config.Far
				and string.find(spot:GetAttribute("From") or own, own, 1, true)
				and not Sight.sees(spot.Position)
				and not Sight.isAnyoneNear(spot.Position, config.Alone)
			then
				table.insert(good, spot)
			end
		end
		return Sight.any(good)
	end,

	run = function(spot, isStill)
		local config = UneaseConfig.Steps
		local from, to = pathOf(spot)
		local count = math.random(config.Count[1], config.Count[2])
		for i = 1, count do
			if not isStill() then
				return i > 2
			end
			local at = from.Position:Lerp(to.Position, (i - 0.5) / count)
			stepAt(at, spot:GetAttribute("Stone") == true, if i == count then 1 else 0)
			task.wait(between(config.Every))
		end
		return true
	end,
}

Kinds.Follower = {
	find = function()
		local root = body()
		if not root or not Sounds.has("GhostTile") then
			return nil
		end
		return if Sight.isAnyoneNear(root.Position, UneaseConfig.Follower.Alone) then nil else "Follower"
	end,

	run = function(_, isStill)
		local config = UneaseConfig.Follower
		local waited, walked, last = 0, 0, nil :: Vector3?
		while waited < config.Waits and isStill() do
			local dt = task.wait()
			waited += dt
			local root = body()
			if not root then
				return false
			end
			local speed = if last then ((root.Position - last) * Vector3.new(1, 0, 1)).Magnitude / dt else 0
			local before = last
			last = root.Position
			if speed > 5 then
				walked += dt
			elseif speed < 1 and before then
				if walked > config.Walked then
					if
						Sight.isAnyoneNear(root.Position, config.Alone) or not pause(config.Later, isStill)
					then
						return false
					end
					local behind = root.CFrame.LookVector * Vector3.new(1, 0, 1) * -config.Behind
					stepAt(root.Position + behind - Vector3.new(0, 2.8, 0), not isIndoors(), 2)
					return true
				end
				walked = 0
			end
		end
		return false
	end,
}

---------------------------------------------------------------- something lies somewhere else

local function thingOf(spot: BasePart): BasePart?
	local map = spot.Parent and spot.Parent.Parent
	local story = map and map:FindFirstChild("Story")
	return story and story:FindFirstChild(spot:GetAttribute("Thing")) :: BasePart?
end

Kinds.Moved = {
	find = function(isUsed)
		local config, good = UneaseConfig.Moved, {}
		for _, spot in Sight.spots("Moved") do
			local thing = thingOf(spot)
			local after = spot:GetAttribute("After") -- the name of the spot it has to be at before
			local first = after and spot.Parent:FindFirstChild(after)
			if
				isUsed(spot)
				or not thing
				or thing:GetAttribute("Away")
				or (after and not (first and isUsed(first)))
			then
				continue
			end
			local from = PropController.placeOf(thing)
			if not from then
				continue
			end
			local isUnseen = true
			for _, position in { from.Position, spot.Position } do
				isUnseen = isUnseen
					and Sight.distance(position) > config.Near
					and (Sight.angle(position) > config.Unseen or not Sight.isClear(position))
			end
			if isUnseen then
				table.insert(good, spot)
			end
		end
		return Sight.any(good)
	end,

	run = function(spot)
		PropController.shift(thingOf(spot) :: BasePart, spot.CFrame)
		return true
	end,
}

---------------------------------------------------------------- a sound

Kinds.Sound = {
	find = function(isUsed)
		local config, good = UneaseConfig.Sound, {}
		local own = Ear.room()
		for _, spot in Sight.spots("Sound") do
			local distance = Sight.distance(spot.Position)
			if
				not isUsed(spot)
				and Sounds.has(spot:GetAttribute("Sound"))
				and distance > config.Near
				and distance < config.Far
				and string.find(spot:GetAttribute("From") or own, own, 1, true)
				and not Sight.sees(spot.Position)
				and not Sight.isAnyoneNear(spot.Position, 24)
			then
				table.insert(good, spot)
			end
		end
		return Sight.any(good)
	end,

	run = function(spot)
		return Sounds.play(spot:GetAttribute("Sound"), { at = spot.Position })
	end,
}

return Kinds :: { [string]: Kind }
