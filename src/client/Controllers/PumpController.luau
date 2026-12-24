-- The floating counter above each fuel pump.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Theme = require(UI.Theme)

local UPDATE_SECONDS = 0.1

local PumpController = {}

local function decorate(pump: BasePart)
	local billboard = Create.instance("BillboardGui", {
		Name = "Counter",
		Adornee = pump,
		Size = UDim2.fromOffset(170, 40),
		StudsOffsetWorldSpace = Vector3.new(0, 5, 0),
		MaxDistance = 90,
		Enabled = false,
		Parent = pump,
	})
	local label = Create.label({
		Name = "Text",
		FontFace = Theme.FontClock,
		TextSize = 20,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		Size = UDim2.fromScale(1, 1),
		Parent = billboard,
	})
	Create.instance("UICorner", { CornerRadius = Theme.Corner, Parent = label })

	local counting: thread? = nil
	local function refresh()
		if counting then
			task.cancel(counting)
			counting = nil
		end
		local phase = pump:GetAttribute("FuelPhase")
		local gallons = pump:GetAttribute("FuelGallons")
		billboard.Enabled = phase == "Waiting" or phase == "Fueling" or phase == "Payment"
		label.TextColor3 = if phase == "Fueling" then Theme.Text else Theme.Accent
		if phase == "Waiting" then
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
					end
					task.wait(UPDATE_SECONDS)
				end
			end)
		end
	end
	pump:GetAttributeChangedSignal("FuelPhase"):Connect(refresh)
	pump:GetAttributeChangedSignal("FuelGallons"):Connect(refresh)
	refresh()
end

function PumpController.start()
	for _, pump in CollectionService:GetTagged(MapTags.FuelPump) do
		decorate(pump)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.FuelPump):Connect(decorate)
end

return PumpController
