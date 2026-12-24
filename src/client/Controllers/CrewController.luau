--[[
	The crew list: where everyone is, what needs doing, and tonight's shared goals.
	The Crew button opens and closes it. It starts open on a wide screen. On a phone it only shows itself
	for a moment when a shift starts. Everything here is worked out from state every client already has.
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
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local UPDATE_SECONDS = 0.4
local WIDTH = 290
local WIDE_SCREEN = 1080 -- in UI units: room for this next to a panel in the middle
local INTRO_SECONDS = 9
local MOST_TASKS = 4
local JOBS = { Register = "at the register", Cameras = "on the cameras" }

local CrewController = {}

type Line = { text: string, color: Color3 }

-- What a teammate is doing.
local function describe(player: Player): Line
	if player:GetAttribute("Downed") then
		return { text = "is down", color = Theme.Bad }
	elseif player:GetAttribute("Hunted") then
		return { text = "is being chased", color = Theme.Bad }
	elseif player:GetAttribute("Hiding") then
		return { text = "hiding", color = Theme.Accent }
	elseif player:GetAttribute("Away") then
		return { text = "away", color = Theme.Muted }
	elseif JOBS[player:GetAttribute("Job")] then
		return { text = JOBS[player:GetAttribute("Job")], color = Theme.Text }
	elseif player:GetAttribute("BoxCount") then
		return { text = "carrying stock", color = Theme.Text }
	end
	return { text = "free", color = Theme.Text }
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
	local list = {}
	local function add(text: string, isUrgent: boolean)
		if #list < MOST_TASKS then
			table.insert(list, { text = text, color = if isUrgent then Theme.Accent else Theme.Text })
		end
	end
	if not SharedState.get("Power") then
		add("Reset the generator", true)
	end
	for _, door in CollectionService:GetTagged(MapTags.RearDoor) do
		if door:GetAttribute("IsOpen") then
			add("Close the rear exit", true)
		end
	end
	local queue = SharedState.get("Queue") or 0
	if queue > 0 then
		add(`Register: {queue} waiting`, not someoneAt("Register"))
	end
	local cars = 0
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		local phase = pump:GetAttribute("FuelPhase")
		cars += if phase == "Waiting" or phase == "Payment" then 1 else 0
	end
	if cars > 0 then
		add(`Pumps: {cars} waiting`, true)
	end
	if SharedState.get("CamerasDown") then
		add("Reset the cameras", false)
	end
	local empty = 0
	for _, shelf in CollectionService:GetTagged(MapTags.Shelf) do
		empty += if shelf:GetAttribute("Stock") == 0 then 1 else 0
	end
	if empty > 0 then
		add(if empty == 1 then "1 empty shelf" else `{empty} empty shelves`, false)
	end
	if #list == 0 then
		add("All caught up", false)
		list[1].color = Theme.Muted
	end
	return list
end

local function goalLine(goal: any): Line
	if goal.state == "Done" then
		return { text = `{goal.text}  done`, color = Theme.Good }
	elseif goal.state == "Failed" then
		return { text = `{goal.text}  missed`, color = Theme.Bad }
	elseif goal.kind == "Limit" and goal.need == 0 then
		return { text = goal.text, color = Theme.Text }
	elseif goal.kind == "Level" then
		return { text = `{goal.text}  now {goal.have}`, color = Theme.Text }
	end
	return { text = `{goal.text}  {goal.have}/{goal.need}`, color = Theme.Text }
end

function CrewController.start()
	local localPlayer = Players.LocalPlayer
	local gui, scale = Create.screen("Crew", 3)
	gui.Enabled = false
	local toggle = Create.button({
		Name = "Toggle",
		Text = "Crew",
		TextSize = 16,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 76),
		Size = UDim2.fromOffset(130, Theme.ButtonHeight),
		Parent = gui,
	})
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
		Visible = false,
		Parent = gui,
	})

	-- A heading and lines that are reused, so refreshing creates nothing.
	local order = 0
	local function section(name: string, title: string, count: number): ({ Line }) -> ()
		order += 1
		local heading = Create.label({
			Name = name,
			LayoutOrder = order,
			Text = title,
			FontFace = Theme.FontBold,
			TextColor3 = Theme.Muted,
			TextSize = 14,
			Size = UDim2.new(1, 0, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = panel,
		})
		local labels = {}
		for i = 1, count do
			order += 1
			labels[i] = Create.label({
				Name = `{name}{i}`,
				LayoutOrder = order,
				TextSize = 15,
				Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = panel,
			})
		end
		return function(lines: { Line })
			heading.Visible = #lines > 0
			for i, label in labels do
				local line = lines[i]
				label.Visible = line ~= nil
				if line then
					label.Text = line.text
					label.TextColor3 = line.color
				end
			end
		end
	end
	local showCrew = section("Mate", "CREW", 3)
	local showTasks = section("Task", "TO DO", MOST_TASKS)
	local showGoals = section("Goal", "GOALS TONIGHT", 3)

	local choice: boolean? = nil -- open or closed, once the player has pressed the button
	local isIntro = false
	local function place()
		local camera = workspace.CurrentCamera
		local isWide = camera ~= nil and camera.ViewportSize.X / scale.Scale >= WIDE_SCREEN
		-- Below the buttons. With little height: beside them, and below the clock.
		panel.Position = if isWide then UDim2.new(1, -12, 0, 212) else UDim2.new(1, -154, 0, 150)
		panel.Visible = if choice ~= nil then choice else isWide or isIntro
		toggle.Text = if panel.Visible then "Hide crew" else "Crew"
	end

	local function refresh()
		gui.Enabled = SharedState.get("State") == "Shift"
		if not gui.Enabled then
			return
		end
		place()
		if not panel.Visible then
			return
		end
		local mates = {}
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				local line = describe(player)
				line.text = `{shortName(player.DisplayName)}  {line.text}`
				table.insert(mates, line)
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

	toggle.Activated:Connect(function()
		choice = not panel.Visible
		refresh()
	end)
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

	Responsive.track(scale)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	task.spawn(function()
		while true do
			refresh()
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return CrewController
