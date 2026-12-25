--[[
	The Keykeeper. He was told to wait for the next clerk, with every key of the place, and he still checks that all is
	locked. He goes from door to door: some of the motel's, then the store's. Those of the motel never open for him.

	He sees like the Attendant, but not while he tries a lock. Then anybody can walk past behind his back.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local MoveConfig = require(Shared.Config.MoveConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Server = script.Parent.Parent
local Creature = require(Server.Entities.Creature)
local DoorService = require(Server.Services.DoorService)
local UpgradeService = require(Server.Services.UpgradeService)

local FLAT = Vector3.new(1, 0, 1)
local IN_FRONT = 0.35 -- cosine of half of what he sees
local HEAD = Vector3.new(0, 1.4, 0)
local CROUCHED = HEAD - Vector3.new(0, MoveConfig.CrouchEyes, 0)
local LOCK = Vector3.new(0, 3.4, 0)
local THROUGH = 5 -- studs from where he stands to behind the door

local Keykeeper = {}
Keykeeper.__index = Keykeeper
Keykeeper.DoorPose = "TryKey"
Keykeeper.IsBlindAtDoors = true
Keykeeper.Watches = true

-- Room 14 is always one of them, and always the last there. Then every door of the store, the nearest first.
local function round(): { BasePart }
	local motel, store, last = {}, {}, nil
	for _, spot in Creature.spots("Keykeeper") do
		if spot:GetAttribute("Last") then
			last = spot
		elseif spot:GetAttribute("Motel") then
			table.insert(motel, spot)
		else
			table.insert(store, spot)
		end
	end
	local posts = {}
	while #motel > 0 and #posts < CreatureConfig.Kinds.Keykeeper.MotelDoors - 1 do
		table.insert(posts, table.remove(motel, math.random(#motel)))
	end
	if last then
		table.insert(posts, last)
	end
	while #store > 0 do
		local from = if posts[#posts] then posts[#posts].Position else Vector3.zero
		table.sort(store, function(a, b)
			return (a.Position - from).Magnitude < (b.Position - from).Magnitude
		end)
		table.insert(posts, table.remove(store, 1))
	end
	return posts
end

function Keykeeper.new(creature: any, _now: number)
	local posts = round()
	return setmetatable({
		first = posts[1].Position,
		_creature = creature,
		_posts = posts,
		_since = nil :: number?, -- when he began with the door he is at
		_looksTill = nil :: number?, -- into the room behind it
	}, Keykeeper)
end

function Keykeeper:notices(player: Player, isTarget: boolean): Vector3?
	local creature, sight = self._creature, self._creature.config.Sight
	if creature.isBusy then
		return nil -- his face is at the lock
	end
	local root = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	local gap = root.Position - creature.feet
	local distance = (gap * FLAT).Magnitude
	local isInFront = (gap * FLAT):Dot(creature.look) > distance * IN_FRONT
	if distance > sight.Range or not (isTarget or isInFront or distance <= sight.Behind) then
		return nil
	end
	-- Somebody who crouches is as low as they look, so a counter or a car can hide them.
	local head = if player:GetAttribute("Pace") == "Crouch" then CROUCHED else HEAD
	return if creature:canSee(root.Position + head) then root.Position else nil
end

-- One of the regulars stands there.
local function isTaken(post: BasePart): boolean
	for _, model in CollectionService:GetTagged(RuntimeTags.Resident) do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and ((root.Position - post.Position) * FLAT).Magnitude < CreatureConfig.Beside * 0.7 then
			return true
		end
	end
	return false
end

function Keykeeper:_next()
	table.remove(self._posts, 1)
	self._since, self._looksTill = nil, nil
	if #self._posts == 0 then
		self._posts = round()
	end
end

function Keykeeper:hunt(now: number)
	local creature, config = self._creature, self._creature.config
	local post = self._posts[1]
	if self._looksTill then
		if now >= self._looksTill then
			self:_next()
		end
		return
	end
	if not self._since then
		if isTaken(post) then
			self:_next()
			return
		end
		creature:go(post.Position, config.HuntSpeed, now)
		if creature:isThere() then
			self._since = now
			creature:halt(post.Position + post.CFrame.LookVector * 10)
			local door =
				DoorService.shutDoorBetween(post.Position, post.Position + post.CFrame.LookVector * THROUGH)
			if door or post:GetAttribute("Motel") then
				creature:hold("TryKey", creature.feet + post.CFrame.LookVector * 2 + LOCK, true)
			end
		end
		return
	end
	local seconds = math.max(config.TrySeconds, UpgradeService.value("Doors"))
	if creature.isBusy and now - self._since < seconds then
		return
	end
	creature:release()
	local door = DoorService.shutDoorBetween(post.Position, post.Position + post.CFrame.LookVector * THROUGH)
	if door and not post:GetAttribute("Motel") then
		DoorService.open(door)
	end
	self._looksTill = now + config.LookSeconds
end

-- Whatever he was doing at a door, he begins it again.
function Keykeeper:tick()
	if self._creature.model:GetAttribute("Moving") then
		self._since, self._looksTill = nil, nil
	end
end

return Keykeeper
