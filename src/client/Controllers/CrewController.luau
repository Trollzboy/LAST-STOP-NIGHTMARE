--[[
	The crew list: where everyone is, what needs doing, and tonight's shared goals.
	The Crew button opens and closes it. It starts open on a wide screen. On a phone it only shows itself
	for a moment when a shift starts, and makes way for the register and the cameras.
	Everything here is worked out from state every client already has.
]]
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Dock = require(UI.Dock)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local UPDATE_SECONDS = 0.4
local WIDTH = 290
local TOP = 126 -- under the clock and its alert
local ROW = 23
local WIDE_SCREEN = 1080 -- in UI units: room for this next to a panel in the middle
local BESIDE_JUMP = 136 -- on a phone, this far from the right edge is clear of the jump button
local INTRO_SECONDS = 15 -- of which the name of the night takes the first 6
local MOST_TASKS = 4
local JOBS = { Register = "at the register", Cameras = "on the cameras" }

local CrewController = {}

-- One row: an icon, a text and something at the right end.
type Line = { text: string, value: string?, icon: string, color: Color3 }

-- What a teammate is doing.
local function describe(player: Player): Line
	local name = shortName(player.DisplayName)
	local function line(value: string, icon: string, color: Color3): Line
		return { text = name, value = value, icon = icon, color = color }
	end
	if player:GetAttribute("Downed") then
		return line("is down", "Aid", Theme.Bad)
	elseif player:GetAttribute("Hunted") then
		return line("is being chased", "Warning", Theme.Bad)
	elseif player:GetAttribute("Hiding") then
		return line("hiding", "Eye", Theme.Accent)
	elseif player:GetAttribute("Away") then
		return line("away", "Clock", Theme.Muted)
	elseif JOBS[player:GetAttribute("Job")] then
		return line(JOBS[player:GetAttribute("Job")], "Person", Theme.Text)
	elseif player:GetAttribute("BoxCount") then
		return line("carrying stock", "Box", Theme.Text)
	end
	return line("free", "Person", Theme.Text)
end

local function someoneAt(job: string): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Job") == job then
			return true
		end
	end
	return false
end

-- What needs doing, most urgent first.
local function tasks(): { Line }
	local list: { Line } = {}
	local function add(text: string, icon: string, isUrgent: boolean, value: string?)
		if #list < MOST_TASKS then
			local color = if isUrgent then Theme.Accent else Theme.Text
			table.insert(list, { text = text, value = value, icon = icon, color = color })
		end
	end
	if not SharedState.get("Power") then
		add("Reset the generator", "Bolt", true)
	end
	for _, door in CollectionService:GetTagged(MapTags.RearDoor) do
		if door:GetAttribute("IsOpen") then
			add("Close the rear exit", "Warning", true)
		end
	end
	local queue = SharedState.get("Queue") or 0
	if queue > 0 then
		add("Register", "Barcode", not someoneAt("Register"), `{queue} waiting`)
	end
	local cars = 0
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		local phase = pump:GetAttribute("FuelPhase")
		cars += if phase == "Waiting" or phase == "Payment" then 1 else 0
	end
	if cars > 0 then
		add("Pumps", "Cash", true, `{cars} waiting`)
	end
	if SharedState.get("CamerasDown") then
		add("Reset the cameras", "Camera", false)
	end
	local empty = 0
	for _, shelf in CollectionService:GetTagged(MapTags.Shelf) do
		empty += if shelf:GetAttribute("Stock") == 0 then 1 else 0
	end
	if empty > 0 then
		add(if empty == 1 then "1 empty shelf" else `{empty} empty shelves`, "Box", false)
	end
	if #list == 0 then
		add("All caught up", "Check", false)
		list[1].color = Theme.Muted
	end
	return list
end

local function goalLine(goal: any): Line
	if goal.state == "Done" then
		return { text = goal.text, value = "done", icon = "Check", color = Theme.Good }
	elseif goal.state == "Failed" then
		return { text = goal.text, value = "missed", icon = "Cross", color = Theme.Bad }
	elseif goal.kind == "Limit" and goal.need == 0 then
		return { text = goal.text, icon = "Target", color = Theme.Text }
	elseif goal.kind == "Level" then
		return { text = goal.text, value = `now {goal.have}`, icon = "Target", color = Theme.Text }
	end
	return { text = goal.text, value = `{goal.have}/{goal.need}`, icon = "Target", color = Theme.Text }
end

-- One row that is used again and again, so refreshing creates nothing.
local function createRow(name: string, order: number, parent: Frame): (Line?) -> ()
	local row = Create.box({
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW),
		Parent = parent,
	})
	local icon = Icons.new("Dot", 16, Theme.Text, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Parent = row,
	})
	local value = Create.label({
		Name = "Value",
		Style = "Small",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	local text = Create.label({
		Name = "Text",
		TextSize = 16,
		Position = UDim2.fromOffset(24, 0),
		Parent = row,
	})
	return function(line: Line?)
		row.Visible = line ~= nil
		if line then
			-- The text gets what the value leaves: about 8 units for each of its letters.
			local room = if line.value then 8 * #line.value + 8 else 0
			text.Text, text.TextColor3 = line.text, line.color
			text.Size = UDim2.new(1, -24 - room, 1, 0)
			value.Text = line.value or ""
			value.TextColor3 = if line.color == Theme.Text then Theme.Muted else line.color
			value.Size = UDim2.new(0, room, 1, 0)
			Icons.set(icon, line.icon, if line.color == Theme.Text then Theme.Muted else line.color)
		end
	end
end

function CrewController.start()
	local localPlayer = Players.LocalPlayer
	local gui = Create.screen("Crew", Theme.Layer.Crew, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		Gap = 2,
		Active = false, -- nothing to press, so taps go through
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
		Visible = false,
		Parent = gui,
	})

	local order = 0
	local function section(name: string, title: string, count: number): ({ Line }) -> ()
		order += 1
		local heading = Create.label({
			Name = name,
			Style = "Label",
			LayoutOrder = order,
			Text = title,
			Parent = panel,
		})
		local rows = {}
		for i = 1, count do
			order += 1
			rows[i] = createRow(`{name}{i}`, order, panel)
		end
		return function(lines: { Line })
			heading.Visible = #lines > 0
			for i, row in rows do
				row(lines[i])
			end
		end
	end
	local showCrew = section("Mate", "Crew", 3)
	local showTasks = section("Task", "To do", MOST_TASKS)
	local showGoals = section("Goal", "Goals tonight", 3)

	local toggle: TextButton
	local choice: boolean? = nil -- open or closed, once the player has pressed the button
	local isIntro = false
	local function place()
		local isCompact = Responsive.isCompact()
		local isWide = not isCompact and Responsive.room(gui).X >= WIDE_SCREEN
		panel.Position = UDim2.new(1, -(if isCompact then BESIDE_JUMP else Dock.Width), 0, TOP)
		local isWanted = if choice ~= nil then choice else isWide or isIntro
		-- The buttons for calling out open in the same place. On a small screen everything else is near it too.
		local makesWay = Focus.has("CallOuts") or (not isWide and Focus.has())
		panel.Visible = isWanted and not makesWay
		Create.setKind(toggle, if panel.Visible then "Selected" else "Secondary")
	end

	local function refresh()
		local isShift = SharedState.get("State") == "Shift"
		gui.Enabled = isShift
		toggle.Visible = isShift
		if not isShift then
			return
		end
		place()
		if not panel.Visible then
			return
		end
		local mates = {}
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				table.insert(mates, describe(player))
			end
		end
		showCrew(mates)
		showTasks(tasks())
		local goals = {}
		local encoded = SharedState.get("Goals")
		for i, goal in if encoded then HttpService:JSONDecode(encoded) else {} do
			goals[i] = goalLine(goal)
		end
		showGoals(goals)
	end

	toggle = Dock.add({
		Name = "Crew",
		Label = "Crew",
		Icon = "Crew",
		Order = 2,
		Key = Enum.KeyCode.C,
		press = function()
			choice = not panel.Visible
			refresh()
		end,
	})
	Responsive.onResize(refresh, gui)
	Focus.onChanged(refresh)
	SharedState.changed("Goals"):Connect(refresh)
	SharedState.changed("State"):Connect(function()
		isIntro = SharedState.get("State") == "Shift"
		refresh()
		if isIntro then
			task.delay(INTRO_SECONDS, function()
				isIntro = false
				refresh()
			end)
		end
	end)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	task.spawn(function()
		while true do
			refresh()
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return CrewController
