-- Applies RequestGate to real players. Remotes and world prompts both go through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local RequestGate = require(Shared.Logic.RequestGate)
local SharedState = require(Shared.SharedState)
local Presence = require(script.Parent.Presence)

local Requests = {}

local gate = RequestGate.new()

-- Alive, not lying on the floor after being caught, and not hiding.
-- CrewService sets the Downed attribute, and HidingService sets Hiding.
function Requests.isAble(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and not player:GetAttribute("Downed")
		and not player:GetAttribute("Hiding")
end

-- Distance from an able player's character to a part, or nil if they cannot do anything.
function Requests.reach(player: Player, target: BasePart): number?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not Requests.isAble(player) then
		return nil
	end
	return (root.Position - target.Position).Magnitude
end

local function readFacts(player: Player, target: BasePart?): RequestGate.Facts
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return {
		state = SharedState.get("State"),
		alive = Requests.isAble(player),
		distance = if root and target then (root.Position - target.Position).Magnitude else nil,
	}
end

function Requests.allow(
	player: Player,
	action: string,
	args: { [any]: any },
	rule: RequestGate.Rule,
	target: BasePart?
): boolean
	local allowed, reason = gate:check(player, action, args, rule, readFacts(player, target), os.clock())
	if not allowed and RunService:IsStudio() then
		print(`[Requests] refused {action} from {player.Name}: {reason}`)
	end
	if allowed then
		Presence.note(player)
	end
	return allowed
end

-- `target` is the part the player must be near, for rules with maxDistance.
function Requests.listen(
	name: string,
	rule: RequestGate.Rule,
	handler: (Player, ...any) -> (),
	target: BasePart?
)
	Net.remote(name).OnServerEvent:Connect(function(player, ...)
		if Requests.allow(player, name, table.pack(...), rule, target) then
			handler(player, ...)
		end
	end)
end

function Requests.forget(player: Player)
	gate:forget(player)
end

return Requests
