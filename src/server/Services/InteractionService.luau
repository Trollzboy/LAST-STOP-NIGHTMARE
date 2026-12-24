--[[
	Turns every part tagged "Interactable" into a prompt that works with keyboard, touch and gamepad.

	Part attributes:
	  Kind         which handler runs (required)
	  ActionText   e.g. "Open"
	  ObjectText   e.g. "Storage Door"
	  HoldSeconds  optional
	  Range        optional, in studs

	Services call register(kind, ...) before start().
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

local InteractionService = {}

local handlers: { [string]: Handler } = {}
local prompts: { [BasePart]: ProximityPrompt } = {}

function InteractionService.register(kind: string, handler: Handler)
	assert(not handlers[kind], `Interaction "{kind}" registered twice`)
	handlers[kind] = handler
end

function InteractionService.setActionText(part: BasePart, text: string)
	local prompt = prompts[part]
	if prompt then
		prompt.ActionText = text
	end
end

local function refresh(part: BasePart, prompt: ProximityPrompt)
	local handler = handlers[part:GetAttribute("Kind")]
	prompt.Enabled = handler.states[SharedState.get("State")] == true
end

local function add(part: Instance)
	local kind = part:GetAttribute("Kind")
	local handler = handlers[kind]
	if not part:IsA("BasePart") or not handler or prompts[part] then
		warn(`[InteractionService] {part:GetFullName()} has no usable interaction (Kind = {kind})`)
		return
	end

	local range = part:GetAttribute("Range") or DEFAULT_RANGE
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = part:GetAttribute("ActionText") or "Use"
	prompt.ObjectText = part:GetAttribute("ObjectText") or ""
	prompt.HoldDuration = part:GetAttribute("HoldSeconds") or 0
	prompt.MaxActivationDistance = range
	prompt.RequiresLineOfSight = false
	prompts[part] = prompt
	refresh(part, prompt)

	local rule = { states = handler.states, needsAlive = true, maxDistance = range + RANGE_SLACK }
	prompt.Triggered:Connect(function(player)
		if Requests.allow(player, "Interact", NO_ARGS, rule, part) then
			handler.action(player, part)
		end
	end)
	prompt.Parent = part
end

local function remove(part: Instance)
	local prompt = prompts[part]
	if prompt then
		prompts[part] = nil
		prompt:Destroy()
	end
end

function InteractionService.start()
	for _, part in CollectionService:GetTagged(MapTags.Interactable) do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Interactable):Connect(add)
	CollectionService:GetInstanceRemovedSignal(MapTags.Interactable):Connect(remove)
	SharedState.changed("State"):Connect(function()
		for part, prompt in prompts do
			refresh(part, prompt)
		end
	end)
end

return InteractionService
