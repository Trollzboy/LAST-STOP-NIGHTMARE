--[[
	Moves cars smoothly along their lanes. The server only says when each leg started and how long it takes.
	Also draws the detailed car over the simple blocks, in the same paint.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local LanePath = require(Shared.Logic.LanePath)
local VehicleLanes = require(Shared.VehicleLanes)
local Props = require(script.Parent.Parent.Props)

local VehicleController = {}

-- Cars that are moving.
local moving: { [Model]: boolean } = {}

local BLOCKS = { Chassis = true, Windows = true, Roof = true, Wheel = true } -- the lamps stay: they shine
local BARE_PAINT = 0.85 -- how bright the unpainted body's texture is
local bodies: { [Model]: { at: CFrame?, pieces: { { mesh: MeshPart, offset: CFrame } } } } = {}

local function dress(model: Model)
	local body = model:GetAttribute("Body")
	if bodies[model] or not (Props.has(`{body}Body`) and Props.has(`{body}Trim`)) then
		return
	end
	local pieces = {}
	bodies[model] = { at = nil, pieces = pieces }
	for _, name in { `{body}Body`, `{body}Trim` } do
		local mesh, offset = Props.clone(name)
		mesh.Parent = model
		table.insert(pieces, { mesh = mesh, offset = offset })
	end
	local paint = model.PrimaryPart.Color
	local surface = pieces[1].mesh:FindFirstChildWhichIsA("SurfaceAppearance")
	if surface then
		surface.Color = Color3.new(
			math.min(paint.R / BARE_PAINT, 1),
			math.min(paint.G / BARE_PAINT, 1),
			math.min(paint.B / BARE_PAINT, 1)
		)
	end
	for _, part in model:GetChildren() do
		if BLOCKS[part.Name] then
			Props.hide(part)
		end
	end
end

local function watch(model: Model)
	local function legChanged()
		moving[model] = true
	end
	model:GetAttributeChangedSignal("LegStartedAt"):Connect(legChanged)
	legChanged()
end

local function step()
	local now = workspace:GetServerTimeNow()
	for model in moving do
		local leg, startedAt = model:GetAttribute("Leg"), model:GetAttribute("LegStartedAt")
		local duration = model:GetAttribute("LegDuration")
		-- PrimaryPart is missing until the car has fully loaded.
		if not leg or not startedAt or not duration or not model.PrimaryPart then
			continue
		end
		local path = VehicleLanes.get(model:GetAttribute("Lane"))[leg]
		local t = (now - startedAt) / duration
		local position, forward = path:at(LanePath.ease(leg, t) * path.length)
		model:PivotTo(CFrame.lookAt(position, position + forward))
		if t >= 1 then
			moving[model] = nil
		end
	end
	for _, model in CollectionService:GetTagged(RuntimeTags.Vehicle) do
		if not model.PrimaryPart then
			continue
		end
		dress(model)
		local body, at = bodies[model], model.PrimaryPart.CFrame
		if body and body.at ~= at then -- most cars stand still most of the time
			body.at = at
			for _, piece in body.pieces do
				piece.mesh.CFrame = at * piece.offset
			end
		end
	end
end

function VehicleController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Vehicle):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(RuntimeTags.Vehicle):Connect(function(model)
		moving[model] = nil
		for _, piece in if bodies[model] then bodies[model].pieces else {} do
			piece.mesh:Destroy()
		end
		bodies[model] = nil
	end)
	for _, model in CollectionService:GetTagged(RuntimeTags.Vehicle) do
		watch(model)
	end
	RunService.RenderStepped:Connect(step)
end

return VehicleController
