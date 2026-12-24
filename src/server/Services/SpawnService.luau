--[[
	Owns where characters are. Roblox's automatic spawning is off (Players.CharacterAutoLoads = false),
	so every spawn happens here, in either the "Lobby" or the "Station".
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local MapTags = require(Shared.Config.MapTags)
local Collisions = require(script.Parent.Parent.Collisions)
local Presence = require(script.Parent.Parent.Presence)

local STANDING_HEIGHT = 3.5

export type Area = "Lobby" | "Station"

local SpawnService = {}

local area: Area = "Lobby"
local spawns: { [Area]: { SpawnLocation } } = {}
local slots: { [Player]: number } = {}

local function spawnFor(player: Player): SpawnLocation
	local list = spawns[area]
	return list[(slots[player] - 1) % #list + 1]
end

local function moveToArea(player: Player)
	player.RespawnLocation = spawnFor(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		humanoid.Sit = false
		humanoid.Health = humanoid.MaxHealth
		character:PivotTo(spawnFor(player).CFrame + Vector3.new(0, STANDING_HEIGHT, 0))
		Presence.settle(player)
	end
end

local function spawnCharacter(player: Player)
	if not slots[player] then
		return -- left the game
	end
	local spawnedIn = area
	player.RespawnLocation = spawnFor(player)
	local ok, message = pcall(player.LoadCharacterAsync, player)
	if not slots[player] then
		return
	end
	if not ok then
		warn(`[SpawnService] Could not spawn {player.Name}, retrying: {message}`)
		task.delay(1, spawnCharacter, player)
	elseif spawnedIn ~= area then
		-- The shift started or ended while the character was loading.
		moveToArea(player)
	end
end

local function onCharacter(player: Player, character: Model)
	Collisions.apply(character, "Players")
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		task.wait(ShiftConfig.RespawnSeconds)
		if player.Character == character then
			spawnCharacter(player)
		end
	end)
end

function SpawnService.addPlayer(player: Player)
	local used = {}
	for _, slot in slots do
		used[slot] = true
	end
	local slot = 1
	while used[slot] do
		slot += 1
	end
	slots[player] = slot
	if slot > ShiftConfig.MaxPlayers then
		warn(
			`[SpawnService] More than {ShiftConfig.MaxPlayers} players. Set the server size in Game Settings.`
		)
	end

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	task.spawn(spawnCharacter, player)
end

-- Moves a living player to their spawn in the current area.
function SpawnService.bringBack(player: Player)
	if slots[player] then
		moveToArea(player)
	end
end

function SpawnService.removePlayer(player: Player)
	slots[player] = nil
end

function SpawnService.setArea(newArea: Area)
	if area == newArea then
		return
	end
	area = newArea
	for player in slots do
		moveToArea(player)
	end
end

local function findSpawns(tag: string): { SpawnLocation }
	local found = CollectionService:GetTagged(tag)
	assert(#found > 0, `The map has no part tagged {tag}`)
	table.sort(found, function(a, b)
		return a.Name < b.Name
	end)
	return found
end

function SpawnService.start()
	Players.CharacterAutoLoads = false
	spawns.Lobby = findSpawns(MapTags.LobbySpawn)
	spawns.Station = findSpawns(MapTags.ShiftSpawn)
end

return SpawnService
