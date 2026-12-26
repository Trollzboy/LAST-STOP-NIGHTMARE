--[[
	The crew list: where everyone is, what needs doing, and tonight's shared goals.
	All of it shows for a moment when a shift starts, and whenever the player presses the Crew button. Otherwise it
	keeps out of their sight: on a wide screen only who needs help and what needs doing stay, and on a phone
	nothing. There the button says how many urgent things there are. It makes way for the register and the cameras.
	Everything here is worked out from state every client already has, and only when something changes.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local Clock = require(Shared.Logic.Clock)
local Objectives = require(Shared.Logic.Objectives)
local Trades = require(Shared.Logic.Trades)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Tasks = require(Client.Tasks)
local UI = Client.UI
local Create = require(UI.Create)
local Dock = require(UI.Dock)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local WIDTH, BRIEF_WIDTH = 290, 250
local TOP = 94 -- under the clock and its alert
local ROW, GOAL_ROW = 23, 29 -- a goal has a bar under it
local CHANGE_SECONDS = 1.2 -- a goal that moved keeps its colour this long
local WIDE_SCREEN = 1080 -- in UI units: room for this next to a panel in the middle
local BESIDE_JUMP = 210 -- on a phone, this far from the right edge is clear of the round buttons
local INTRO_SECONDS = 15 -- of which the name of the night takes the first 6
local MOST_TASKS = 4
local JOBS = { Register = "at the register", Cameras = "on the cameras" }

local CrewController = {}

-- What a teammate does that shows here. Each is an attribute of the player.
local WATCHED =
	{ "Downed", "Hunted", "Hiding", "Away", "Job", "BoxCount", "Tray", "Linen", "Key", "Part", "Trade" }

-- One row: an icon, a text and something at the right end. `share` fills the bar of a goal, from 0 to 1.
type Line = { text: string, value: string?, icon: string, color: Color3, share: number?, have: number? }

local FIELDS = { "text", "value", "icon", "color", "share", "have" }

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
	elseif player:GetAttribute("Tray") then
		return line("serving coffee", "Cup", Theme.Text)
	elseif player:GetAttribute("Linen") then
		return line("carrying linen", "Bed", Theme.Text)
	elseif player:GetAttribute("Part") then
		return line("repairing a car", "Wrench", Theme.Text)
	elseif player:GetAttribute("Key") then
		return line(`has key {player:GetAttribute("Key")}`, "Bed", Theme.Text)
	end
	local job = Trades.get(player:GetAttribute("Trade"))
	return line(if job then job.Name:lower() else "free", if job then job.Icon else "Person", Theme.Text)
end

local function taskLines(): { Line }
	local lines: { Line } = {}
	for i, objective in Tasks.list() do
		if i <= MOST_TASKS then
			lines[i] = {
				text = objective.text,
				value = objective.value,
				icon = objective.icon,
				color = if objective.isUrgent then Theme.Accent else Theme.Text,
			}
		end
	end
	if #lines == 0 then
		lines[1] = { text = "All caught up", icon = "Check", color = Theme.Muted }
	end
	return lines
end

local function goalLine(goal: any): Line
	if goal.state == "Done" then
		return { text = goal.text, value = "done", icon = "Check", color = Theme.Good, share = 1 }
	elseif goal.state == "Failed" then
		return { text = goal.text, value = "missed", icon = "Cross", color = Theme.Bad }
	elseif goal.kind == "Limit" then
		-- Not something to fill. At the limit it asks for care.
		local isLast = goal.need > 0 and goal.have >= goal.need
		return {
			text = goal.text,
			value = if goal.need == 0 then nil else `{goal.have}/{goal.need}`,
			icon = if isLast then "Warning" else "Target",
			color = if isLast then Theme.Accent else Theme.Text,
			have = goal.have,
		}
	end
	return {
		text = goal.text,
		value = if goal.kind == "Level" then `now {goal.have}` else `{goal.have}/{goal.need}`,
		icon = "Target",
		color = Theme.Text,
		share = goal.have / math.max(goal.need, 1),
		have = goal.have,
	}
end

-- One row that is used again and again, so refreshing creates nothing.
local function createRow(name: string, order: number, parent: Frame, isGoal: boolean): (Line?) -> ()
	local row = Create.box({
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, if isGoal then GOAL_ROW else ROW),
		Parent = parent,
	})
	local meter = if isGoal
		then Create.meter({
			Name = "Reached",
			Position = UDim2.new(0, 24, 0, ROW),
			Size = UDim2.new(1, -24, 0, 3),
			Parent = row,
		})
		else nil
	local icon = Icons.new("Dot", 16, Theme.Text, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(0, ROW / 2),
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
	local last: Line? = nil
	return function(line: Line?)
		row.Visible = line ~= nil
		local isUnchanged = line ~= nil and last ~= nil
		for _, key in FIELDS do
			isUnchanged = isUnchanged and (line :: any)[key] == (last :: any)[key]
		end
		if line and not isUnchanged then
			-- The text gets what the value leaves: about 8 units for each of its letters.
			local room = if line.value then 8 * #line.value + 8 else 0
			text.Text, text.TextColor3 = line.text, line.color
			text.Size = UDim2.new(1, -24 - room, 0, ROW)
			value.Text = line.value or ""
			value.TextColor3 = if line.color == Theme.Text then Theme.Muted else line.color
			value.Size = UDim2.new(0, room, 0, ROW)
			Icons.set(icon, line.icon, if line.color == Theme.Text then Theme.Muted else line.color)
			local isSame = last ~= nil and last.text == line.text
			if meter then
				meter.Visible = line.share ~= nil
				local size = UDim2.fromScale(math.clamp(line.share or 0, 0, 1), 1)
				local fill = meter:FindFirstChild("Fill") :: Frame
				fill.BackgroundColor3 = if (line.share or 0) >= 1 then Theme.Good else Theme.Accent
				Motion.to(fill, if isSame then Theme.Smooth else 0, { Size = size })
			end
			-- The crew got further: the number says so in colour for a moment.
			if isSame and last and last.have and line.have and last.have ~= line.have then
				local normal = value.TextColor3
				value.TextColor3 = if line.have > last.have and line.share then Theme.Good else Theme.Accent
				Motion.to(value, CHANGE_SECONDS, { TextColor3 = normal })
			end
		end
		last = line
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
		BackgroundTransparency = Create.hudTransparency(),
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
		Visible = false,
		Parent = gui,
	})

	local shiftLabel = Create.label({
		Name = "Shift",
		Style = "Small",
		TextColor3 = Theme.Accent,
		LayoutOrder = 0,
		Parent = panel,
	})
	local order = 0
	local function section(
		name: string,
		title: string,
		count: number,
		isGoal: boolean
	): ({ Line }, boolean?) -> ()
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
			rows[i] = createRow(`{name}{i}`, order, panel, isGoal)
		end
		return function(lines: { Line }, isBrief: boolean?)
			heading.Visible = #lines > 0 and not isBrief
			for i, row in rows do
				row(lines[i])
			end
		end
	end
	local showCrew = section("Mate", "Crew", 3, false)
	local showTasks = section("Task", "To do", MOST_TASKS, false)
	local showGoals = section("Goal", "Goals tonight", 3, true)

	local function needsHelp(): boolean
		for _, player in Tasks.players() do
			if player ~= localPlayer and (player:GetAttribute("Downed") or player:GetAttribute("Hunted")) then
				return true
			end
		end
		return false
	end

	local toggle: TextButton
	local choice: boolean? = nil -- open or closed, once the player has pressed the button
	local isIntro = false
	local isBrief = false -- only what needs doing
	local function place()
		local isCompact = Responsive.isCompact()
		local isWide = not isCompact and Responsive.room(gui).X >= WIDE_SCREEN
		panel.Position = UDim2.new(1, -(if isCompact then BESIDE_JUMP else Dock.WorkWidth), 0, TOP)
		local isWhole = if choice ~= nil then choice else isIntro
		isBrief = not isWhole
		panel.Size = UDim2.new(0, if isBrief then BRIEF_WIDTH else WIDTH, 0, panel.Size.Y.Offset) -- as high as it is
		local isWanted = isWhole or (isWide and (#Tasks.list() > 0 or needsHelp()))
		-- The buttons for calling out open in the same place. On a small screen everything else is near it too.
		local makesWay = Focus.has("CallOuts") or (not isWide and Focus.has())
		panel.Visible = isWanted and not makesWay
		Create.setKind(toggle, if panel.Visible and not isBrief then "Selected" else "Secondary")
		Dock.setBadge(toggle, if panel.Visible then 0 else Objectives.countUrgent(Tasks.list()))
	end

	local goals: { any } = {} -- as last sent by the server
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
		for _, player in Tasks.players() do
			if player ~= localPlayer then
				local mate = describe(player)
				if not isBrief or mate.color == Theme.Bad then -- only who needs help
					table.insert(mates, mate)
				end
			end
		end
		showCrew(mates, isBrief)
		showTasks(taskLines(), isBrief)
		shiftLabel.Visible = not isBrief
		local number, ends = SharedState.get("Night") or 1, `ends {Clock.format(ShiftConfig.EndHour)}`
		shiftLabel.Text = if number <= StoryConfig.LastNight
			then `Night {number}, {ends}`
			else `Night shift {ends}`
		local lines = {}
		for i, goal in if isBrief then {} else goals do
			lines[i] = goalLine(goal)
		end
		showGoals(lines)
	end
	-- Several things often change at once: look once, after all of them.
	local isWaiting = false
	local function refreshSoon()
		if not isWaiting then
			isWaiting = true
			task.defer(function()
				isWaiting = false
				refresh()
			end)
		end
	end
	local function readGoals()
		local encoded = SharedState.get("Goals")
		goals = if encoded then HttpService:JSONDecode(encoded) else {}
		refreshSoon()
	end

	toggle = Dock.add({
		Name = "Crew",
		Label = "Crew",
		Icon = "Crew",
		Order = 2,
		Key = Enum.KeyCode.C,
		press = function()
			choice = not (panel.Visible and not isBrief)
			refresh()
		end,
	})
	Responsive.onResize(refreshSoon, gui)
	Focus.onChanged(refresh)
	Tasks.onChanged(refresh)
	SharedState.changed("Goals"):Connect(readGoals)
	readGoals()
	local function watch(player: Player)
		for _, name in WATCHED do
			player:GetAttributeChangedSignal(name):Connect(refreshSoon)
		end
		refreshSoon()
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- Also for whoever joins in the middle of a shift.
	local function begin()
		isIntro = SharedState.get("State") == "Shift"
		refresh()
		if isIntro then
			task.delay(INTRO_SECONDS, function()
				isIntro = false
				refresh()
			end)
		end
	end
	SharedState.changed("State"):Connect(begin)
	begin()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return CrewController
