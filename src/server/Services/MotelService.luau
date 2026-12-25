--[[
	The motel desk and the rooms: the keys, the linen, the doors of rooms 11 to 13, and what each room needs. The
	guests themselves are in Behaviours/Lodger; whose key is where is Logic/MotelJob.

	What clients need to see is on the parts, and they only read it:
	  MotelDesk    Wants: the number of the room a guest waits for, or 0 for any
	  MotelKey     Room, State
	  MotelRoom    Room, State, and Needs: "Linen" while somebody has to come with some
	  RoomDoor     IsOpen
	  a player     Key: the number of the room whose key they hold. Linen: true while they carry some
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local MotelConfig = require(Shared.Config.MotelConfig)
local MotionConfig = require(Shared.Config.MotionConfig)
local MotelJob = require(Shared.Logic.MotelJob)
local Server = script.Parent.Parent
local MotelThings = require(Server.Customers.MotelThings)
local Hands = require(Server.Hands)
local Notify = require(Server.Notify)
local Staff = require(Server.Staff)
local AnomalyService = require(script.Parent.AnomalyService)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)

local SHIFT_ONLY = { Shift = true }
local KEY, LINEN = "Key", "Linen"
local ANY = 0
local NEAR_DESK = 14 -- studs: who works here, for somebody who knows names
local IN_FIST = CFrame.new(0, -0.34, -0.46) * CFrame.Angles(-math.pi / 2, 0, 0) -- the thumb is on top, and the tag over it

local MotelService = {}

type Room = {
	number: number,
	part: BasePart, -- its prompt
	leaf: BasePart,
	hook: BasePart,
	card: BasePart, -- hangs over the hook while the key is not there
	call: { isDone: boolean }?, -- the guest asked for towels
	shutting: thread?,
}
type Held = { kind: string, part: BasePart, room: number? }
type Stay = { customer: any, wish: number?, room: number? }

local list: { [number]: Room } = {}
local rooms: any = nil -- MotelJob, during a shift
local held: { [Player]: Held } = {}
local desk: BasePart
local atDesk: Stay? = nil

---------------------------------------------------------------- what everybody sees

local function publish(room: Room)
	local state = rooms and rooms:state(room.number)
	local needsLinen = state == "Used" or room.call ~= nil
	room.hook:SetAttribute("State", state)
	MotelThings.write(room.card, state)
	room.part:SetAttribute("State", state)
	room.part:SetAttribute("Needs", if needsLinen then "Linen" else nil)
	InteractionService.update(room.part, {
		ActionText = if room.call then "Hand over towels" else "Make up the room",
		ObjectText = if room.call then `Room {room.number} asks for towels` else `Room {room.number}`,
		Enabled = needsLinen,
	})
end

local function publishDesk()
	local isOpen = atDesk ~= nil and atDesk.room == nil
	local wish = isOpen and atDesk and atDesk.wish or nil
	desk:SetAttribute("Wants", if isOpen then wish or ANY else nil)
	InteractionService.update(desk, {
		ObjectText = if wish then `Wants room {wish}` else "Takes any room",
		Enabled = isOpen,
	})
end

---------------------------------------------------------------- in a player's hands

-- Whatever this player holds is gone. A key goes back on its hook, unless a guest has it now.
local function putAway(player: Player)
	local thing = held[player]
	if not thing then
		return
	end
	held[player] = nil
	Hands.free(player, thing.kind)
	player:SetAttribute(thing.kind, nil)
	if thing.room and rooms and rooms:hangBack(thing.room) then
		publish(list[thing.room])
	end
	thing.part:Destroy()
end

local function hold(player: Player, kind: string, part: BasePart, to: BasePart, at: CFrame, room: number?)
	putAway(player) -- one thing at a time, also from here
	Hands.take(player, kind, function()
		putAway(player)
	end)
	local weld = Instance.new("Weld")
	weld.C0 = at
	weld.Part0, weld.Part1 = to, part
	weld.Parent = part
	part.Parent = player.Character
	held[player] = { kind = kind, part = part, room = room }
	player:SetAttribute(kind, room or true)
	-- Falling, respawning or leaving destroys the character, and this with it.
	part.Destroying:Once(function()
		if held[player] and held[player].part == part then
			putAway(player)
		end
	end)
end

local function limb(player: Player, name: string): BasePart?
	return player.Character and player.Character:FindFirstChild(name) :: BasePart?
end

local function onKey(player: Player, hook: BasePart)
	local number = hook:GetAttribute("Room")
	local thing, hand = held[player], limb(player, "RightHand")
	local state = rooms:state(number)
	if thing and thing.room == number then
		putAway(player)
	elseif state == "Used" then
		Notify.player(player, `Room {number} needs clean linen first`, "Info")
	elseif state ~= "Ready" then
		Notify.player(player, `The key to room {number} is not here`, "Info")
	elseif hand and rooms:take(number) then
		hold(player, KEY, MotelThings.key(number), hand, IN_FIST, number)
		publish(list[number])
	end
end

local function onCart(player: Player)
	local root = limb(player, "HumanoidRootPart")
	if held[player] and held[player].kind == LINEN then
		putAway(player)
	elseif root then
		hold(player, LINEN, MotelThings.linen(), root, MotionConfig.TrayPlace)
	end
end

---------------------------------------------------------------- the desk

local function onDesk(player: Player)
	local stay, thing = atDesk, held[player]
	if not stay or stay.room then
		return
	end
	local number = thing and thing.room
	if not number then
		local wish = stay.wish
		Notify.player(
			player,
			if wish then `They want the key to room {wish}` else "They take any key",
			"Info"
		)
	elseif stay.wish and stay.wish ~= number then
		stay.customer:say("RoomWrong", { room = MotelConfig.Words[stay.wish] })
	elseif rooms:give(number) then
		stay.room = number
		putAway(player)
		publish(list[number])
		publishDesk()
		-- Like at the register: it says the same for everybody, whatever they are.
		AnomalyService.decide(stay.customer, "Serve", nil, MotelConfig.Price, player)
		TeamService.credit(player, "Hosted")
	end
end

-- Whether another guest can come now: nobody is at the desk or on the way there, and a room is empty.
function MotelService.hasRoom(): boolean
	return rooms ~= nil and atDesk == nil and rooms:free() > 0
end

-- The desk is theirs until they have a key, or leave without one.
function MotelService.reserve(customer: any): Stay?
	if not MotelService.hasRoom() then
		return nil
	end
	local stay: Stay = { customer = customer, wish = nil, room = nil }
	atDesk = stay
	return stay
end

-- They stand there and want a key. Sets stay.wish, and stay.room once they have one.
function MotelService.ask(stay: Stay)
	stay.wish = rooms:wish(math.random)
	publishDesk()
end

-- They have their key, or are gone: the desk is free for the next one.
function MotelService.leaveDesk(stay: Stay)
	if atDesk == stay then
		atDesk = nil
		publishDesk()
	end
end

function MotelService.staffName(): string
	return Staff.nameNear({ desk }, NEAR_DESK)
end

---------------------------------------------------------------- the rooms

local function setOpen(room: Room, isOpen: boolean)
	if room.shutting then
		task.cancel(room.shutting)
		room.shutting = nil
	end
	room.leaf:SetAttribute("IsOpen", isOpen)
end

function MotelService.open(number: number)
	setOpen(list[number], true)
end
function MotelService.shut(number: number)
	setOpen(list[number], false)
end

-- Where to stand in front of a room, and behind its wall. Feet on the floor.
function MotelService.places(number: number): (Vector3, Vector3)
	local part = list[number].part
	return part:GetAttribute("Outside"), part:GetAttribute("Inside")
end

-- The guest in this room asks for towels. The call says once they are there.
function MotelService.call(number: number): { isDone: boolean }
	local room = list[number]
	local call = { isDone = false }
	room.call = call
	publish(room)
	Notify.everyone(`Room {number} asks for clean towels`, "Info")
	return call
end

function MotelService.hangUp(number: number)
	list[number].call = nil
	publish(list[number])
end

-- The guest is gone for good, and has left the key.
function MotelService.vacate(number: number)
	local room = list[number]
	room.call = nil
	setOpen(room, false)
	if rooms then
		rooms:leave(number)
	end
	publish(room)
end

local function onRoom(player: Player, part: BasePart)
	local room = list[part:GetAttribute("Room")]
	local thing = held[player]
	if not thing or thing.kind ~= LINEN then
		Notify.player(player, "Clean linen is on the cart", "Info")
		return
	end
	if room.call then
		room.call.isDone = true
		room.call = nil
		putAway(player)
		publish(room)
		EconomyService.tip(MotelConfig.Tip)
		TeamService.credit(player, "Hosted")
	elseif rooms:makeUp(room.number) then
		putAway(player)
		publish(room)
		setOpen(room, true)
		room.shutting = task.delay(MotelConfig.DoorSeconds, function()
			room.shutting = nil
			setOpen(room, false)
		end)
		TeamService.credit(player, "Hosted")
	end
end

---------------------------------------------------------------- start

local function byRoom(tag: string): { [number]: BasePart }
	local found = {}
	for _, part in CollectionService:GetTagged(tag) do
		found[part:GetAttribute("Room")] = part
	end
	return found
end

function MotelService.start()
	InteractionService.register("MotelDesk", { states = SHIFT_ONLY, action = onDesk })
	InteractionService.register("MotelKey", { states = SHIFT_ONLY, action = onKey })
	InteractionService.register("MotelRoom", { states = SHIFT_ONLY, action = onRoom })
	InteractionService.register("LinenCart", { states = SHIFT_ONLY, action = onCart })
	desk = CollectionService:GetTagged(MapTags.MotelDesk)[1]
	InteractionService.attach(desk, {
		Kind = "MotelDesk",
		ActionText = "Hand over the key",
		Range = MotelConfig.KeyRange,
		Enabled = false,
	})
	for _, cart in CollectionService:GetTagged(MapTags.LinenCart) do
		InteractionService.attach(cart, {
			Kind = "LinenCart",
			ActionText = "Take clean linen",
			ObjectText = "Linen cart",
			HoldSeconds = 0.4,
			Range = MotelConfig.Range,
		})
	end
	local parts, leaves, hooks = byRoom(MapTags.MotelRoom), byRoom(MapTags.RoomDoor), byRoom(MapTags.MotelKey)
	for _, number in MotelConfig.Rooms do
		local room: Room = {
			number = number,
			part = parts[number],
			leaf = leaves[number],
			hook = hooks[number],
			card = MotelThings.card(hooks[number]),
			call = nil,
			shutting = nil,
		}
		list[number] = room
		InteractionService.attach(room.hook, {
			Kind = "MotelKey",
			ActionText = "Take the key",
			ObjectText = `Room {number}`,
			Range = MotelConfig.KeyRange,
		})
		InteractionService.attach(room.part, {
			Kind = "MotelRoom",
			ActionText = "Make up the room",
			ObjectText = `Room {number}`,
			HoldSeconds = MotelConfig.RoomSeconds,
			Range = MotelConfig.Range,
			Enabled = false,
		})
	end

	ShiftService.onShift(function(cleanup)
		rooms = MotelJob.rooms(MotelConfig)
		for _, room in list do
			publish(room)
		end
		cleanup:add(function()
			for player in table.clone(held) do
				putAway(player)
			end
			rooms, atDesk = nil, nil
			publishDesk()
			for _, room in list do
				room.call = nil
				setOpen(room, false)
				publish(room)
			end
		end)
	end)
end

return MotelService
