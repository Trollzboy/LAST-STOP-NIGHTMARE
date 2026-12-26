--[[
	Two things about the people of the motel that are only heard. Both are soft, and only on this device.
	  Dale's radio crackles at each step this player takes near him, for a while, and then it stops. Also in the store.
	  The payphone behind Sienna is off the hook while she is there.
	Neither is heard while they are hushed. See ResidentConfig and server/Services/ResidentService.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local StepsController = require(script.Parent.StepsController)

local CRACKLE = 0.11 -- seconds

local ResidentController = {}

local radios: { [Model]: { loop: any, till: number } } = {}
local tones: { [Model]: { loop: any } } = {}

-- Whether it answers steps now. The same moment for everybody.
local function isListening(): boolean
	local seconds = ResidentConfig.RadioSeconds
	return workspace:GetServerTimeNow() % (seconds.On + seconds.Off) < seconds.On
end

local function onStep()
	if not isListening() then
		return
	end
	task.delay(ResidentConfig.RadioDelay, function()
		for _, radio in radios do
			radio.till = os.clock() + CRACKLE
		end
	end)
end

-- The nearest thing in the map that is drawn as this prop.
local function nearest(prop: string, position: Vector3): BasePart?
	local best, found = math.huge, nil
	for _, part in CollectionService:GetTagged(MapTags.Prop) do
		if part:IsA("BasePart") and part:GetAttribute("Prop") == prop then
			local distance = (part.Position - position).Magnitude
			if distance < best then
				best, found = distance, part
			end
		end
	end
	return found
end

local function remove(model: Instance)
	for _, list in { radios, tones } :: { any } do
		if list[model] then
			list[model].loop:destroy()
			list[model] = nil
		end
	end
end

local function add(model: Instance)
	local person = ResidentConfig.People[model:GetAttribute("Style")]
	if not person or not model:IsA("Model") then
		return
	end
	if person.Radio then
		local chest = model:WaitForChild("UpperTorso", 10)
		if chest then
			radios[model] = { loop = Sounds.from("Radio", chest), till = 0 }
		end
	end
	if person.DialTone and model:HasTag(RuntimeTags.Resident) then
		local root = model:WaitForChild("HumanoidRootPart", 10)
		local phone = root and nearest(person.DialTone, root.Position)
		if phone then
			tones[model] = { loop = Sounds.from("DialTone", phone) }
		end
	end
	if not model.Parent then
		remove(model) -- it left while we waited for its parts
	end
end

local function step()
	local now = os.clock()
	for model, radio in radios do
		local isOff = model:GetAttribute("Hushed") or model:GetAttribute("Silent")
		radio.loop:set(if now < radio.till and not isOff then 1 else 0)
	end
	for model, tone in tones do
		tone.loop:set(if model:GetAttribute("Hushed") then 0 else 1)
	end
end

function ResidentController.start()
	for _, tag in { RuntimeTags.Resident, RuntimeTags.Customer } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
		for _, model in CollectionService:GetTagged(tag) do
			task.spawn(add, model)
		end
	end
	StepsController.onOwnStep(onStep)
	RunService.RenderStepped:Connect(step)
end

return ResidentController
