--[[
	World prompts that work with keyboard, touch and gamepad. Every use passes the request gate.

	A prompt can come from the map: a part tagged "Interactable" with these attributes
	  Kind (required), ActionText, ObjectText, HoldSeconds, Range, SecondKey
	or from code: InteractionService.attach(part, { Kind = ..., ... }).

	Services call register(kind, ...) first, then attach() or update().
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Handles = require(Shared.Logic.Handles)
local SharedState = require(Shared.SharedState)
local Acts = require(script.Parent.Parent.Acts)
local Requests = require(script.Parent.Parent.Requests)

local DEFAULT_RANGE = 9
-- Players keep moving while the request travels, so allow a little more than the prompt's range.
local RANGE_SLACK = 5
local NO_ARGS = table.freeze({ n = 0 })
-- What someone looks like while they hold the button: poses in MotionConfig. Anything else is one hand.
local HOLDS = table.freeze({
	Generator = "Generator",
	Repair = "Repair",
	Revive = "Revive",
	Shelf = "Shelf",
	SupplyCrate = "SupplyCrate",
})
local OTHER_HOLD = "FuelPump"

type Handler = { states: { [string]: boolean }, action: (Player, BasePart) -> () }
type Options = {
	Kind: string,
	ActionText: string?,
	ObjectText: string?,
	HoldSeconds: number?,
	Range: number?,
	Enabled: boolean?,
	SecondKey: boolean?, -- R or gamepad Y, so it can show next to another prompt
	NeedsSight: boolean?, -- not offered through a wall
	HandsFree: boolean?, -- nobody reaches out for it: talking
}
type Changes = { ActionText: string?, ObjectText: string?, HoldSeconds: number?, Enabled: boolean? }

local InteractionService = {}

local handlers: { [string]: Handler } = {}
type Entry = {
	prompt: ProximityPrompt,
	handler: Handler,
	enabled: boolean,
	holders: { [Player]: boolean }, -- who holds the button now
	destroying: RBXScriptConnection?,
}
local entries: { [BasePart]: Entry } = {}

function InteractionService.register(kind: string, handler: Handler)
	assert(not handlers[kind], `Interaction "{kind}" registered twice`)
	handlers[kind] = handler
end

local function refresh(part: BasePart)
	local entry = entries[part]
	entry.prompt.Enabled = entry.enabled and entry.handler.states[SharedState.get("State")] == true
end

-- Where their hand goes. For looks only.
local function handOf(player: Player, part: BasePart): Vector3
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root then Handles.of(part, root.Position) else part.Position
end

local function letGo(entry: Entry, player: Player)
	if entry.holders[player] then
		entry.holders[player] = nil
		Acts.stop(player)
	end
end

local function letAllGo(entry: Entry)
	for player in table.clone(entry.holders) do
		letGo(entry, player)
	end
end

-- The same for everybody. A player whose own job it is holds it shorter: their device does that. See PromptController.
local function setHold(prompt: ProximityPrompt, seconds: number)
	prompt.HoldDuration = seconds
	prompt:SetAttribute("HoldSeconds", seconds)
end

function InteractionService.attach(part: BasePart, options: Options)
	local handler = handlers[options.Kind]
	assert(handler, `{part:GetFullName()} has no usable interaction (Kind = {options.Kind})`)
	assert(not entries[part], `{part:GetFullName()} already has a prompt`)

	local range = options.Range or DEFAULT_RANGE
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = options.ActionText or "Use"
	prompt.ObjectText = options.ObjectText or ""
	setHold(prompt, options.HoldSeconds or 0)
	prompt.MaxActivationDistance = range
	prompt.RequiresLineOfSight = options.NeedsSight == true
	if options.SecondKey then
		prompt.KeyboardKeyCode = Enum.KeyCode.R -- F is the flashlight
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.UIOffset = Vector2.new(0, 80)
	end
	local pose = HOLDS[options.Kind] or OTHER_HOLD
	prompt:SetAttribute("Pose", pose)
	prompt:SetAttribute("Kind", options.Kind) -- for what clients add to the words. See Logic/PromptHints
	prompt:SetAttribute("HandsFree", options.HandsFree)
	local entry: Entry = {
		prompt = prompt,
		handler = handler,
		enabled = options.Enabled ~= false,
		holders = {},
		destroying = nil,
	}
	entries[part] = entry
	refresh(part)

	local rule = { states = handler.states, needsAlive = true, maxDistance = range + RANGE_SLACK }
	-- Only so that others see it. Whether it counts is decided when the button has been held long enough.
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if entry.enabled and Requests.isAble(player) then
			entry.holders[player] = true
			Acts.start(player, pose, handOf(player, part))
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		letGo(entry, player)
	end)
	prompt.Triggered:Connect(function(player)
		-- A prompt that was just switched off can still be triggered by a slow or hostile client.
		if
			entries[part] == entry
			and entry.enabled
			and Requests.allow(player, "Interact", NO_ARGS, rule, part)
		then
			letGo(entry, player)
			if prompt.HoldDuration == 0 and not options.HandsFree then
				Acts.play(player, if options.Kind == "Door" then "Door" else "Use", handOf(player, part))
			end
			handler.action(player, part)
		end
	end)
	prompt.Parent = part
	-- Prompts on characters go when the character does.
	entry.destroying = part.Destroying:Once(function()
		entries[part] = nil
		letAllGo(entry)
	end)
end

-- Takes away a prompt added with attach().
function InteractionService.detach(part: BasePart)
	local entry = entries[part]
	if entry then
		entries[part] = nil
		letAllGo(entry)
		entry.destroying:Disconnect()
		entry.prompt:Destroy()
	end
end

function InteractionService.update(part: BasePart, changes: Changes)
	local entry = entries[part]
	if not entry then
		return
	end
	entry.prompt.ActionText = changes.ActionText or entry.prompt.ActionText
	entry.prompt.ObjectText = changes.ObjectText or entry.prompt.ObjectText
	if changes.HoldSeconds then
		setHold(entry.prompt, changes.HoldSeconds)
	end
	if changes.Enabled ~= nil then
		entry.enabled = changes.Enabled
		refresh(part)
	end
end

local function attachFromMap(part: Instance)
	local kind = part:GetAttribute("Kind")
	if not part:IsA("BasePart") or not handlers[kind] then
		warn(`[InteractionService] {part:GetFullName()} has no usable interaction (Kind = {kind})`)
		return
	end
	InteractionService.attach(part, {
		Kind = kind,
		ActionText = part:GetAttribute("ActionText"),
		ObjectText = part:GetAttribute("ObjectText"),
		HoldSeconds = part:GetAttribute("HoldSeconds"),
		Range = part:GetAttribute("Range"),
		SecondKey = part:GetAttribute("SecondKey"),
	})
end

function InteractionService.start()
	for _, part in CollectionService:GetTagged(MapTags.Interactable) do
		attachFromMap(part)
	end
	SharedState.changed("State"):Connect(function()
		for part in entries do
			refresh(part)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, entry in entries do
			letGo(entry, player)
		end
	end)
end

return InteractionService
