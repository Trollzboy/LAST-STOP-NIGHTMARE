--[[
	The pages of the story. Each night leaves its own at random spots of the right kind. Whoever finds one
	reads it, and everyone in the server keeps it. See Config/PageConfig.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local Notify = require(script.Parent.Parent.Notify)
local DataService = require(script.Parent.DataService)
local InteractionService = require(script.Parent.InteractionService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local PAPER = Color3.fromRGB(214, 202, 170)
local GLOW = Color3.fromRGB(255, 226, 170)

local PageService = {}

local lying: { [BasePart]: any } = {} -- the pages still out there tonight
local found: { string } = {} -- tonight

local function keep(player: Player, id: string)
	DataService.change(player, function(profile)
		return Story.addPage(profile, id)
	end)
end

local function pickUp(player: Player, part: BasePart)
	local page = lying[part]
	if not page then
		return
	end
	lying[part] = nil
	part:Destroy()
	table.insert(found, page.Id)
	for _, other in Players:GetPlayers() do
		keep(other, page.Id)
	end
	local total = #Story.pagesOf(page.Night)
	Notify.everyone(`Page {#found} of {total} found: {page.Title}`, "Good")
	Net.remote(Net.Names.PageOpen):FireClient(player, page.Id)
end

-- A sheet of paper with a faint light of its own, so it can be found in the dark.
local function lay(page: any, spot: BasePart): BasePart
	local part = Instance.new("Part")
	part.Name = "Page"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(0.95, 0.04, 1.25)
	part.Color = PAPER
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = spot.CFrame
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Brightness = 0.7
	light.Range = 5
	light.Parent = part
	part:SetAttribute("Prop", "Page" .. page.Look)
	CollectionService:AddTag(part, MapTags.Prop)
	part.Parent = workspace
	lying[part] = page
	InteractionService.attach(part, {
		Kind = "Page",
		ActionText = "Read",
		ObjectText = "A page",
		Range = 7,
		NeedsSight = true,
	})
	return part
end

local function leavePages(cleanup: any)
	local free: { [string]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged(MapTags.PageSpot) do
		local area = spot:GetAttribute("Area")
		free[area] = free[area] or {}
		table.insert(free[area], spot)
	end
	for _, page in Story.pagesOf(NightService.number()) do
		local spots = free[page.Area]
		if spots and #spots > 0 then
			cleanup:add(lay(page, table.remove(spots, math.random(#spots))))
		else
			warn(`[PageService] The map has no spot left for {page.Id} (Area = {page.Area})`)
		end
	end
end

function PageService.start()
	InteractionService.register("Page", { states = { Shift = true }, action = pickUp })
	ShiftService.onShift(function(cleanup)
		leavePages(cleanup)
		-- Someone who joins late gets what the crew has found so far.
		cleanup:add(Players.PlayerAdded:Connect(function(player)
			task.defer(function() -- once their progress has begun to load
				for _, id in found do
					keep(player, id)
				end
			end)
		end))
		cleanup:add(function()
			table.clear(lying)
			table.clear(found)
		end)
	end)
end

return PageService
