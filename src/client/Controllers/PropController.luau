--[[
	Draws the detailed props over the map's simple blocks. Attributes of a part tagged "Prop":
	  Prop       which prop
	  PropTurn   degrees around the upright axis
	  PropScale  stretch along the prop's own axes, before turning
	  PropCount, PropStep   several in a row, this far apart, centred on the part
	  PropKeep   true if the part itself stays visible (glass, lights, walls)
	  PropShadow false for flat things whose shadow nobody would miss, which keeps phones fast
	  PropExtra  true for what is there in numbers, such as far trees: phones and tablets leave it out
	SceneController sets the attribute Away on parts that are not there tonight, and takes it off again.
	Parts tagged "PropCover" disappear along with the blocks of the prop named in CoveredBy.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local PropGlow = require(Shared.Config.PropGlow)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Props = require(script.Parent.Parent.Props)

local GLOW_TRANSPARENCY = 0.92 -- fainter than it sounds: more would wash out the picture behind it

local PropController = {}

type Piece = { mesh: BasePart, offset: CFrame }
local dressed: { [BasePart]: { Piece } } = {}
local moving: { [BasePart]: { Piece } } = {} -- doors, and boxes in someone's hands
local shifted: { [BasePart]: CFrame } = {} -- small things that lie somewhere else than they should
local swaying: { [BasePart]: { Piece } } = {} -- trees and weeds: WindController moves them

local function glow(spec): Part
	local sheet = Instance.new("Part")
	sheet.Name = "ScreenGlow"
	sheet.Anchored = true
	sheet.CanCollide = false
	sheet.CanQuery = false
	sheet.CanTouch = false
	sheet.CastShadow = false
	sheet.Material = Enum.Material.Neon
	sheet.Transparency = spec.Clear or GLOW_TRANSPARENCY
	sheet.Color = spec.Color
	sheet.Size = spec.Size
	if spec.Light then
		sheet.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = spec.Color
		light.Range = spec.Light.Range
		light.Brightness = spec.Light.Brightness
		light.Shadows = false
		light.Parent = sheet
	end
	return sheet
end

local function isPhone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function dress(part: BasePart)
	local name = part:GetAttribute("Prop")
	if part:GetAttribute("PropExtra") and isPhone() then
		return
	end
	if dressed[part] or part:GetAttribute("Away") or not Props.has(name) then
		return
	end
	local turn = CFrame.Angles(0, math.rad(part:GetAttribute("PropTurn") or 0), 0)
	local count, step = part:GetAttribute("PropCount") or 1, part:GetAttribute("PropStep") or Vector3.zero
	local pieces = {}
	local function add(mesh: BasePart, offset: CFrame)
		mesh.CFrame = part.CFrame * (shifted[part] or CFrame.identity) * offset
		mesh.Parent = part
		table.insert(pieces, { mesh = mesh, offset = offset })
	end
	for i = 1, count do
		local origin = CFrame.new(step * (i - (count + 1) / 2)) * turn
		local mesh, middle = Props.clone(name, part:GetAttribute("PropScale"))
		if part:GetAttribute("PropShadow") == false then
			mesh.CastShadow = false
		end
		add(mesh, origin * middle)
		for _, spec in PropGlow[name] or {} do
			local sheet = glow(spec)
			add(sheet, origin * CFrame.new(spec.At))
			CollectionService:AddTag(sheet, MapTags.PowerLight)
		end
	end
	if not part:GetAttribute("PropKeep") then
		Props.hide(part)
	end
	dressed[part] = pieces
	if WeatherConfig.Wind.Sway[name] then
		swaying[part] = pieces
	end
	if not part.Anchored or part:HasTag(MapTags.Door) or part:HasTag(MapTags.AutoDoor) then
		moving[part] = pieces
	end
end

-- Parts far away are taken out of the game and can come back later.
local function undress(part: BasePart)
	for _, piece in dressed[part] or {} do
		piece.mesh:Destroy()
	end
	dressed[part], moving[part], swaying[part] = nil, nil, nil
end

local function follow(part: BasePart)
	if part:HasTag(MapTags.Scene) then
		part:GetAttributeChangedSignal("Away"):Connect(function()
			if part:GetAttribute("Away") then
				undress(part)
			else
				dress(part)
			end
		end)
	end
	dress(part)
end

local function cover(part: BasePart)
	if Props.has(part:GetAttribute("CoveredBy")) then
		Props.hide(part)
	end
end

local function step()
	for part, pieces in moving do
		for _, piece in pieces do
			piece.mesh.CFrame = part.CFrame * piece.offset
		end
	end
end

-- The copies of everything in WeatherConfig.Wind.Sway, by the part they stand on.
function PropController.swaying(): { [BasePart]: { Piece } }
	return swaying
end

-- Where a thing is drawn now, or nil if its prop is not there.
function PropController.placeOf(part: BasePart): CFrame?
	local pieces = dressed[part]
	return if pieces and pieces[1] then part.CFrame * (shifted[part] or CFrame.identity) else nil
end

-- Draws a small thing somewhere else: as if its part were at this place. For looks only; the part stays.
function PropController.shift(part: BasePart, place: CFrame)
	shifted[part] = part.CFrame:ToObjectSpace(place)
	for _, piece in dressed[part] or {} do
		piece.mesh.CFrame = place * piece.offset
	end
end

-- Puts everything back.
function PropController.unshift()
	for part in shifted do
		shifted[part] = nil
		for _, piece in dressed[part] or {} do
			piece.mesh.CFrame = part.CFrame * piece.offset
		end
	end
end

function PropController.start()
	CollectionService:GetInstanceAddedSignal(MapTags.Prop):Connect(follow)
	CollectionService:GetInstanceRemovedSignal(MapTags.Prop):Connect(undress)
	CollectionService:GetInstanceAddedSignal(MapTags.PropCover):Connect(cover)
	for _, part in CollectionService:GetTagged(MapTags.Prop) do
		follow(part)
	end
	for _, part in CollectionService:GetTagged(MapTags.PropCover) do
		cover(part)
	end
	RunService.RenderStepped:Connect(step)
end

return PropController
