-- Applies RequestGate to real players. Remotes and world prompts both go through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local RequestGate = require(Shared.Logic.RequestGate)
local SharedState = require(Shared.SharedState)

local Requests = {}

local gate = RequestGate.new()

-- Distance from a living player's character to a part, or nil if there is no living character.
function Requests.reach(player: Player, target: BasePart): number?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return (root.Position - target.Position).Magnitude
end

local function readFacts(player: Player, target: BasePart?): RequestGate.Facts
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return {
		state = SharedState.get("State"),
		alive = humanoid ~= nil and humanoid.Health > 0,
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
