--[[
	The Payphone Carrier. Somebody told him to stay by the telephone until they called back. He stayed so long that he
	took it with him, and now he listens for anyone who is in a hurry.

	He hears running and nothing else, and only out in the open. He goes to where he heard it and follows the way that
	was run, to its end. Whoever has walked away from there is safe, even beside him. While he is here the payphone of
	the motel rings, now and then. If somebody answers it, he goes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local MoveConfig = require(Shared.Config.MoveConfig)
local RunTrail = require(Shared.Logic.RunTrail)
local Server = script.Parent.Parent
local Creature = require(Server.Entities.Creature)
local HuntMap = require(Server.Entities.HuntMap)
local Watch = require(Server.Ghosts.Watch)
local Requests = require(Server.Requests)
local PayphoneService = require(Server.Services.PayphoneService)

local CONFIG = CreatureConfig.Kinds.PayphoneCarrier
local FLAT = Vector3.new(1, 0, 1)
local MOVES = 4 -- studs a second. Whoever stands still with the button held does not run
-- Faster than anybody walks, whatever their device says about it. More than Fastest is a fall or a jump in place.
local RUNS, FASTEST = (MoveConfig.Speeds.Walk + MoveConfig.Speeds.Sprint) / 2, 60
local PASSED = 2.5 -- studs
local REPLAN_SECONDS = 0.5
local RECENT = 0.35 -- seconds

local PayphoneCarrier = {}
PayphoneCarrier.__index = PayphoneCarrier
PayphoneCarrier.DoorPose = "Reach"

function PayphoneCarrier.new(creature: any, now: number)
	local spots = Creature.spots("PayphoneCarrier")
	local first = spots[math.random(#spots)]
	return setmetatable({
		first = first.Position,
		_creature = creature,
		_spots = spots,
		_spot = first :: BasePart?,
		_listensTill = nil :: number?,
		_trails = {} :: { [Player]: any },
		_passed = 0, -- the number of the last point he has been to
		_plannedAt = -math.huge,
		_ringsAt = now,
		_isOnTrail = false,
	}, PayphoneCarrier)
end

local function isRunning(player: Player, root: BasePart): boolean
	local velocity = root.AssemblyLinearVelocity * FLAT
	if player:GetAttribute("Pace") == "Sprint" then
		return velocity.Magnitude > MOVES
	end
	return velocity.Magnitude > RUNS and velocity.Magnitude < FASTEST
end

function PayphoneCarrier:tick(now: number)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local trail = self._trails[player]
		if not trail then
			trail = RunTrail.new(CONFIG.Trail)
			self._trails[player] = trail
		end
		if
			root
			and Requests.isAble(player)
			and isRunning(player, root)
			and Watch.isOutside(root.Position)
		then
			trail:hear(root.Position, now)
		end
		trail:forget(now)
	end
	if now >= self._ringsAt then
		PayphoneService.ring(true)
		if now >= self._ringsAt + CONFIG.Rings.For then
			PayphoneService.ring(false)
			self._ringsAt = now + CONFIG.Rings.Again
		end
	end
end

function PayphoneCarrier:stop()
	self._ringsAt = math.huge
	PayphoneService.ring(false)
	table.clear(self._trails)
end

function PayphoneCarrier:notices(player: Player, isTarget: boolean, now: number): Vector3?
	local trail, feet = self._trails[player], self._creature.feet
	local root = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	if not trail or not trail.points[1] then
		return nil
	end
	if not isTarget then
		local gap = (root.Position - feet) * FLAT
		return if now - trail.heardAt < RECENT and gap.Magnitude < CONFIG.Sight.Range
			then root.Position
			else nil
	end
	-- He goes to the end of it. Then he either has them, or knows nothing.
	local rest = trail:from(self._passed)
	if rest[1] then
		return rest[1].at
	end
	local gap = (root.Position - feet) * FLAT
	return if gap.Magnitude <= CONFIG.Reach and Watch.isOutside(root.Position) then root.Position else nil
end

function PayphoneCarrier:chase(now: number)
	local creature = self._creature
	local trail = self._trails[creature:target()]
	if not trail then
		return
	end
	if not self._isOnTrail then
		-- From the nearest place on it, not from where it began.
		self._isOnTrail = true
		local nearest = trail:nearest(creature.feet)
		self._passed = if nearest then nearest.n - 1 else 0
		self._plannedAt = -math.huge
	end
	for _, point in trail:from(self._passed) do
		if ((point.at - creature.feet) * FLAT).Magnitude < PASSED then
			self._passed = point.n
		end
	end
	if now - self._plannedAt < REPLAN_SECONDS then
		return
	end
	self._plannedAt = now
	local rest = trail:from(self._passed)
	if rest[1] then
		local way = HuntMap.route(creature.feet, rest[1].at)
		for i = 2, #rest do
			table.insert(way, rest[i].at)
		end
		creature:follow(way, CONFIG.ChaseSpeed, now)
	end
end

-- He stays where the way ends, and listens.
function PayphoneCarrier:search()
	self._isOnTrail, self._passed = false, 0
end

-- From one dark place to the next, never straight to anybody.
function PayphoneCarrier:hunt(now: number)
	local creature = self._creature
	self._isOnTrail, self._passed = false, 0
	if self._listensTill then
		if now < self._listensTill then
			return
		end
		self._listensTill, self._spot = nil, nil
	end
	if not self._spot then
		local others = {}
		for _, spot in self._spots do
			if ((spot.Position - creature.feet) * FLAT).Magnitude > PASSED * 2 then
				table.insert(others, spot)
			end
		end
		self._spot = others[math.random(math.max(#others, 1))] or self._spots[1]
	end
	creature:go(self._spot.Position, CONFIG.HuntSpeed, now)
	if creature:isThere() then
		self._listensTill = now + CONFIG.Listens[1] + math.random() * (CONFIG.Listens[2] - CONFIG.Listens[1])
	end
end

return PayphoneCarrier
