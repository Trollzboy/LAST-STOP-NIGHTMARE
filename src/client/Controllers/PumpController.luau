-- The floating counter above each fuel pump.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Theme = require(UI.Theme)

local UPDATE_SECONDS = 0.1

local PumpController = {}

local function decorate(pump: BasePart)
	local billboard = Create.board({
		Name = "Counter",
		Adornee = pump,
		Size = UDim2.fromOffset(180, 48),
		StudsOffsetWorldSpace = Vector3.new(0, 5, 0),
		MaxDistance = 90,
		Enabled = false,
		Parent = pump,
	})
	-- The dial of an old pump: amber figures on black, and a bar that fills with the tank.
	local dial = Create.instance("Frame", {
		Name = "Dial",
		BackgroundColor3 = Theme.Sunk,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		Parent = billboard,
	}, { Create.corner(Theme.CornerSmall), Create.stroke(Theme.Text, 0.6) })
	local label = Create.label({
		Name = "Text",
		Style = "Number",
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 1, -8),
		Parent = dial,
	})
	local tank = Create.meter({
		Name = "Tank",
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 5),
		Parent = dial,
	})

	local counting: thread? = nil
	local function refresh()
		if counting then
			task.cancel(counting)
			counting = nil
		end
		local phase = pump:GetAttribute("FuelPhase")
		local gallons = pump:GetAttribute("FuelGallons")
		-- A pump that has begun goes on in a blackout. Starting it and paying need power.
		local isStuck = (phase == "Waiting" or phase == "Payment") and SharedState.get("Power") == false
		billboard.Enabled = phase == "Waiting" or phase == "Fueling" or phase == "Payment"
		label.TextColor3 = if isStuck
			then Theme.Bad
			elseif phase == "Fueling" then Theme.Text
			else Theme.Accent
		Create.setMeter(tank, if phase == "Payment" then 1 else 0)
		if isStuck then
			label.Text = "No power"
		elseif phase == "Waiting" then
			label.Text = `Wants {gallons} gal`
		elseif phase == "Payment" then
			label.Text = "Take payment"
		elseif phase == "Fueling" then
			counting = task.spawn(function()
				while true do
					local startedAt = pump:GetAttribute("FuelStartedAt")
					local duration = pump:GetAttribute("FuelDuration")
					if startedAt and duration then
						local done = math.clamp((workspace:GetServerTimeNow() - startedAt) / duration, 0, 1)
						label.Text = string.format("%.1f / %d gal", done * gallons, gallons)
						Create.setMeter(tank, done)
					end
					task.wait(UPDATE_SECONDS)
				end
			end)
		end
	end
	pump:GetAttributeChangedSignal("FuelPhase"):Connect(refresh)
	pump:GetAttributeChangedSignal("FuelGallons"):Connect(refresh)
	SharedState.changed("Power"):Connect(refresh)
	refresh()
end

function PumpController.start()
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		decorate(pump)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.FuelPump):Connect(decorate)
end

return PumpController
