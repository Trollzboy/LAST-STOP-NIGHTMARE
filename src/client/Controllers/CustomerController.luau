-- What customers and residents say, aloud and in a bubble, and a patience bar above customers and their cars. See
-- RuntimeTags.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RuntimeTags = require(ReplicatedStorage.Shared.Config.RuntimeTags)
local Client = script.Parent.Parent
local Voices = require(Client.Audio.Voices)
local Create = require(Client.UI.Create)
local Theme = require(Client.UI.Theme)
local MotionController = require(script.Parent.MotionController)

local SPEECH_SECONDS = 4
local AFTER_VOICE = 0.6 -- the bubble stays so much longer than the voice
local NEARLY = 0.1 -- seconds. A timer may wake up a little early, and there is no other one after it
local PART_TIMEOUT = 10

local CustomerController = {}

local function decorate(model: Model)
	local part = model:WaitForChild(model:GetAttribute("BubblePart") or "Head", PART_TIMEOUT)
	if not part then
		return -- left before it finished loading
	end
	-- Parented to the body, so it is removed along with it.
	local billboard = Create.board({
		Name = "Bubble",
		Adornee = part,
		Size = UDim2.fromOffset(250, 72),
		StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
		MaxDistance = 70,
		Parent = part,
	})
	-- What people say is dark print on cream, so it never looks like a message from the game.
	local speech = Create.label({
		Name = "Speech",
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Ink,
		TextSize = 17,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.04,
		Size = UDim2.new(1, 0, 0, 48),
		Visible = false,
		Parent = billboard,
	})
	Create.corner(Theme.Corner).Parent = speech
	Create.instance("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = speech,
	})
	local bar = Create.instance("Frame", {
		Name = "Patience",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.Sunk,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.fromOffset(110, 10),
		Visible = false,
		Parent = billboard,
	}, {
		Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create.stroke(Theme.Sunk, 0, 2),
	})
	local fill = Create.instance("Frame", {
		Name = "Fill",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = bar,
	}, { Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })

	local function refreshPatience()
		local patience = model:GetAttribute("Patience")
		bar.Visible = patience ~= nil
		if patience then
			fill.Size = UDim2.fromScale(patience, 1)
			fill.BackgroundColor3 = if patience < 0.35
				then Theme.Bad
				elseif patience < 0.65 then Theme.Accent
				else Theme.Good
		end
	end
	local voice = Voices.speaker(model, part)
	local hidesAt = 0
	local function hideAfter(seconds: number)
		hidesAt = math.max(hidesAt, os.clock() + seconds)
		task.delay(seconds, function()
			if os.clock() >= hidesAt - NEARLY then
				speech.Visible = false
			end
		end)
	end
	local function showSpeech()
		speech.Text = model:GetAttribute("Speech") or ""
		speech.Visible = true
		hidesAt = 0
		hideAfter(SPEECH_SECONDS)
	end
	model:GetAttributeChangedSignal("Patience"):Connect(refreshPatience)
	model:GetAttributeChangedSignal("SpeechSerial"):Connect(function()
		showSpeech()
		voice:say(speech.Text, function(seconds)
			MotionController.talk(model, seconds)
			hideAfter(seconds + AFTER_VOICE)
		end)
	end)
	refreshPatience()
	if model:GetAttribute("SpeechSerial") then
		showSpeech() -- said before we came: too late to hear it
	end
end

function CustomerController.start()
	for _, tag in { RuntimeTags.Customer, RuntimeTags.Resident } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(decorate)
		for _, model in CollectionService:GetTagged(tag) do
			task.spawn(decorate, model)
		end
	end
end

return CustomerController
