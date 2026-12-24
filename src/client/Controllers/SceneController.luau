--[[
	The things in the map's Story folder that change: what is there tonight, what is written tonight, and the
	lantern that is out while the Attendant is out. For looks only, and each player's own. Attributes of a part
	tagged "Scene":
	  FromNight, ToNight, NotNight, Crew   when it is there; see Logic/Scenes
	  Shows   "Board", "Town" or "Tally": the words to fill in
	  Calm    lit only while the Attendant is not about
	Nothing changes while a shift is running, or while its results are on the screen: a mug that vanishes in
	front of someone is a bug, not a story.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SceneConfig = require(Shared.Config.SceneConfig)
local Scenes = require(Shared.Logic.Scenes)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)

local UNLIT = Color3.fromRGB(46, 48, 50)
local FADE = TweenInfo.new(SceneConfig.Lantern.FadeSeconds)

local SceneController = {}

type Tonight = { night: number, crew: number, strokes: number, people: string }
local tonight: Tonight
local brightness: { [Light]: number } = {}
local colors: { [BasePart]: Color3 } = {}

local function look(leaving: Player?)
	local crew = 0
	for _, player in Players:GetPlayers() do
		crew += if player ~= leaving then 1 else 0 -- who leaves may still be in the list
	end
	tonight = {
		night = SharedState.get("Night") or 1,
		crew = crew,
		strokes = Scenes.strokes(SharedState.get("Unlocked") or 1),
		people = Scenes.people(ProgressView.profile()),
	}
end

---------------------------------------------------------------- words

local FILL: { [string]: (Instance) -> () } = {}

function FILL.Board(gui)
	gui.Night.Text, gui.Line.Text = Scenes.board(tonight.night)
end

function FILL.Town(gui)
	gui.Count.Text = tonight.people
end

function FILL.Tally(gui)
	for _, mark in gui:GetChildren() do
		local number = tonumber(mark.Name:match("^Mine(%d+)$"))
		if number then
			mark.Visible = number <= tonight.strokes
		end
	end
end

---------------------------------------------------------------- lanterns

local function isLit(part: BasePart): boolean
	return not (part:GetAttribute("Away") or part:GetAttribute("Calm") and SharedState.get("Danger"))
end

local function light(part: BasePart, isAtOnce: boolean)
	local lamp = part:FindFirstChildWhichIsA("Light")
	if not lamp then
		return
	end
	brightness[lamp] = brightness[lamp] or lamp.Brightness
	colors[part] = colors[part] or part.Color
	lamp.Enabled = not part:GetAttribute("Away") -- one that is off costs nothing
	local level = if isLit(part) then 1 else 0
	local goal = { Brightness = brightness[lamp] * level }
	local color = { Color = UNLIT:Lerp(colors[part], level) }
	if isAtOnce then
		lamp.Brightness, part.Color = goal.Brightness, color.Color
	else
		TweenService:Create(lamp, FADE, goal):Play()
		TweenService:Create(part, FADE, color):Play()
	end
end

---------------------------------------------------------------- everything

local function dress(part: BasePart)
	local isThere = Scenes.isThere(part:GetAttributes() :: any, tonight.night, tonight.crew)
	part:SetAttribute("Away", if isThere then nil else true)
	if part.Transparency < 1 then
		part.LocalTransparencyModifier = if isThere then 0 else 1
	end
	light(part, true)
	local gui = part:FindFirstChildWhichIsA("SurfaceGui")
	if gui then
		gui.Enabled = isThere
		local fill = FILL[part:GetAttribute("Shows")]
		if fill then
			fill(gui)
		end
	end
end

local function forget(part: BasePart)
	local lamp = part:FindFirstChildWhichIsA("Light")
	if lamp then
		brightness[lamp] = nil
	end
	colors[part] = nil
end

local function settle(leaving: Player?)
	local state = SharedState.get("State")
	if state == "Shift" or state == "Results" then
		return
	end
	look(leaving)
	for _, part in CollectionService:GetTagged(MapTags.Scene) do
		dress(part)
	end
end

function SceneController.start()
	look()
	for _, part in CollectionService:GetTagged(MapTags.Scene) do
		dress(part)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.Scene):Connect(dress)
	CollectionService:GetInstanceRemovedSignal(MapTags.Scene):Connect(forget)
	for _, name in { "State", "Night", "Unlocked" } do
		SharedState.changed(name):Connect(function()
			settle()
		end)
	end
	Players.PlayerAdded:Connect(function()
		settle()
	end)
	Players.PlayerRemoving:Connect(settle)
	ProgressView.onChanged(function()
		settle()
	end)
	SharedState.changed("Danger"):Connect(function()
		for _, part in CollectionService:GetTagged(MapTags.Scene) do
			if part:GetAttribute("Calm") then
				light(part, false)
			end
		end
	end)
end

return SceneController
