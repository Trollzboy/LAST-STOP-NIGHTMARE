--[[
	Marks in the world over what is wrong: the generator in a blackout, the open rear exit, the lost cameras. And
	for a moment over something a player needs first, such as the boxes. They can be seen through walls, and go
	when the player is there. The option "Guide marks" switches them off.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Client = script.Parent.Parent
local Settings = require(Client.Settings)
local Tasks = require(Client.Tasks)
local Create = require(Client.UI.Create)
local Focus = require(Client.UI.Focus)
local Theme = require(Client.UI.Theme)

local UPDATE_SECONDS = 0.25
local NEAR = 12 -- studs: from here on the prompt says it
local POINT_SECONDS = 12
local ABOVE = 1.5 -- studs over the top of the thing
local ON = 1 -- the choice in SettingConfig
-- What can be pointed at on request, by its name for Tasks.place.
local THINGS = { Crate = { mark = "Boxes", icon = "Box" }, Bench = { mark = "Car parts", icon = "Wrench" } }

type Mark = { gui: BillboardGui, part: BasePart }

local MarkController = {}

local marks: { [string]: Mark } = {}
local pointedUntil: { [string]: number } = {}
local isWatching = false

local function remove(id: string)
	marks[id].gui:Destroy()
	marks[id] = nil
end

local function add(id: string, text: string, icon: string)
	local part = Tasks.place(id)
	if marks[id] and marks[id].part ~= part then
		remove(id)
	end
	if part and not marks[id] then
		local gui = Create.marker(
			"GuideMark",
			part,
			Theme.Accent,
			part.Size.Y / 2 + ABOVE,
			icon,
			50 + 10 * #text -- no letter of this size is wider
		)
		gui:FindFirstChild("Text").Text = text
		marks[id] = { gui = gui, part = part }
	end
end

-- Not over what the player is standing at, and not in the picture of a camera or a hiding place.
local function place()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local isLooking = not (Focus.has("Cameras") or Focus.has("Hiding") or Focus.has("Menu"))
	for _, mark in marks do
		local isFar = root ~= nil and (mark.part.Position - root.Position).Magnitude > NEAR
		mark.gui.Enabled = isLooking and isFar
	end
end

local function refresh()
	local wanted: { [string]: boolean } = {}
	if SharedState.get("State") == "Shift" and Settings.get("Guide") == ON then
		for _, objective in Tasks.list() do
			if objective.mark then
				wanted[objective.id] = true
				add(objective.id, objective.mark, objective.icon)
			end
		end
		for id, untilTime in pointedUntil do
			if os.clock() < untilTime then
				wanted[id] = true
				add(id, THINGS[id].mark, THINGS[id].icon)
			else
				pointedUntil[id] = nil
			end
		end
	end
	for id in table.clone(marks) do
		if not wanted[id] then
			remove(id)
		end
	end
	place()
	if next(marks) and not isWatching then
		isWatching = true
		task.spawn(function()
			while next(marks) do
				task.wait(UPDATE_SECONDS)
				place()
			end
			isWatching = false
		end)
	end
end

-- Shows for a moment where something is.
function MarkController.point(id: string)
	pointedUntil[id] = os.clock() + POINT_SECONDS
	refresh()
	task.delay(POINT_SECONDS + UPDATE_SECONDS, refresh) -- a little later, when it is surely over
end

function MarkController.start()
	Tasks.onChanged(refresh)
	Settings.onChanged(refresh)
	Focus.onChanged(place)
	Players.LocalPlayer:GetAttributeChangedSignal("BoxCount"):Connect(function()
		pointedUntil.Crate = nil -- found it
		refresh()
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Part"):Connect(function()
		pointedUntil.Bench = nil
		refresh()
	end)
end

return MarkController
