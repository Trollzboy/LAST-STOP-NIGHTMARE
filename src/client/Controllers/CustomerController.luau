-- Speech and a patience bar above customers and their cars. See RuntimeTags for the attributes used.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RuntimeTags = require(ReplicatedStorage.Shared.Config.RuntimeTags)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Theme = require(UI.Theme)

local SPEECH_SECONDS = 4
local PART_TIMEOUT = 10

local CustomerController = {}

local function decorate(model: Model)
	local part = model:WaitForChild(model:GetAttribute("BubblePart") or "Head", PART_TIMEOUT)
	if not part then
		return -- left before it finished loading
	end
	-- Parented to the body, so it is removed along with it.
	local billboard = Create.instance("BillboardGui", {
		Name = "Bubble",
		Adornee = part,
		Size = UDim2.fromOffset(230, 64),
		StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
		MaxDistance = 70,
		Parent = part,
	})
	local speech = Create.label({
		Name = "Speech",
		TextSize = 16,
		TextWrapped = true,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		Size = UDim2.new(1, 0, 0, 46),
		Visible = false,
		Parent = billboard,
	})
	Create.instance("UICorner", { CornerRadius = Theme.Corner, Parent = speech })
	local bar = Create.instance("Frame", {
		Name = "Patience",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(100, 8),
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Visible = false,
		Parent = billboard,
	})
	local fill = Create.instance("Frame", {
		Name = "Fill",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = bar,
	})

	local function refreshPatience()
		local patience = model:GetAttribute("Patience")
		bar.Visible = patience ~= nil
		if patience then
			fill.Size = UDim2.fromScale(patience, 1)
			fill.BackgroundColor3 = Theme.Bad:Lerp(Theme.Good, patience)
		end
	end
	local function refreshSpeech()
		local serial = model:GetAttribute("SpeechSerial")
		if not serial then
			return
		end
		speech.Text = model:GetAttribute("Speech") or ""
		speech.Visible = true
		task.delay(SPEECH_SECONDS, function()
			if model:GetAttribute("SpeechSerial") == serial then
				speech.Visible = false
			end
		end)
	end
	model:GetAttributeChangedSignal("Patience"):Connect(refreshPatience)
	model:GetAttributeChangedSignal("SpeechSerial"):Connect(refreshSpeech)
	refreshPatience()
	refreshSpeech()
end

function CustomerController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Customer):Connect(decorate)
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		task.spawn(decorate, model)
	end
end

return CustomerController
