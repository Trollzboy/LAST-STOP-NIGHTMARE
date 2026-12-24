--[[
	World prompts that work with keyboard, touch and gamepad. Every use passes the request gate.

	A prompt can come from the map: a part tagged "Interactable" with these attributes
	  Kind (required), ActionText, ObjectText, HoldSeconds, Range
	or from code: InteractionService.attach(part, { Kind = ..., ... }).

	Services call register(kind, ...) first, then attach() or update().
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local Requests = require(script.Parent.Parent.Requests)

local DEFAULT_RANGE = 9
-- Players keep moving while the request travels, so allow a little more than the prompt's range.
local RANGE_SLACK = 5
local NO_ARGS = table.freeze({ n = 0 })

type Handler = { states: { [string]: boolean }, action: (Player, BasePart) -> () }
type Options = {
	Kind: string,
	ActionText: string?,
	ObjectText: string?,
	HoldSeconds: number?,
	Range: number?,
	Enabled: boolean?,
}
type Changes = { ActionText: string?, ObjectText: string?, Enabled: boolean? }

local InteractionService = {}

local handlers: { [string]: Handler } = {}
local entries: { [BasePart]: { prompt: ProximityPrompt, handler: Handler, enabled: boolean } } = {}

function InteractionService.register(kind: string, handler: Handler)
	assert(not handlers[kind], `Interaction "{kind}" registered twice`)
	handlers[kind] = handler
end

local function refresh(part: BasePart)
	local entry = entries[part]
	entry.prompt.Enabled = entry.enabled and entry.handler.states[SharedState.get("State")] == true
end

function InteractionService.attach(part: BasePart, options: Options)
	local handler = handlers[options.Kind]
	assert(handler, `{part:GetFullName()} has no usable interaction (Kind = {options.Kind})`)
	assert(not entries[part], `{part:GetFullName()} already has a prompt`)

	local range = options.Range or DEFAULT_RANGE
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = options.ActionText or "Use"
	prompt.ObjectText = options.ObjectText or ""
	prompt.HoldDuration = options.HoldSeconds or 0
	prompt.MaxActivationDistance = range
	prompt.RequiresLineOfSight = false
	local entry = { prompt = prompt, handler = handler, enabled = options.Enabled ~= false }
	entries[part] = entry
	refresh(part)

	local rule = { states = handler.states, needsAlive = true, maxDistance = range + RANGE_SLACK }
	prompt.Triggered:Connect(function(player)
		-- A prompt that was just switched off can still be triggered by a slow or hostile client.
		if entry.enabled and Requests.allow(player, "Interact", NO_ARGS, rule, part) then
			handler.action(player, part)
		end
	end)
	prompt.Parent = part
end

function InteractionService.update(part: BasePart, changes: Changes)
	local entry = entries[part]
	if not entry then
		return
	end
	entry.prompt.ActionText = changes.ActionText or entry.prompt.ActionText
	entry.prompt.ObjectText = changes.ObjectText or entry.prompt.ObjectText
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
end

return InteractionService
