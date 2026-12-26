--[[
	Lets customers say aloud what their speech bubbles show. Roblox makes the voices while the game runs, from the
	text (AudioTextToSpeech); VoiceConfig says who sounds like what. See docs/SOUND.md.

	It is an extra: a line that Roblox cannot make, or that would come too late, is only shown. So nothing waits
	for a voice, and no voice tells more than the bubble.

	Roblox makes only a few new lines a minute, so every line is kept and used again, by everybody with the same
	voice, and the common ones, and those of the story, are made while nobody speaks.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local Customers = require(Shared.Config.Customers)
local ImpostorConfig = require(Shared.Config.ImpostorConfig)
local NightConfig = require(Shared.Config.NightConfig)
local OutfitConfig = require(Shared.Config.OutfitConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local VoiceConfig = require(Shared.Config.VoiceConfig)
local Allowance = require(Shared.Logic.Allowance)
local Impostors = require(Shared.Logic.Impostors)
local Outfit = require(Shared.Logic.Outfit)
local Residents = require(Shared.Logic.Residents)
local VoiceCast = require(Shared.Logic.VoiceCast)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Settings = require(Client.Settings)
local Focus = require(Client.UI.Focus)
local Skin = require(Client.Motion.Skin)
local Ear = require(script.Parent.Ear)
local Echo = require(script.Parent.Echo)
local Sounds = require(script.Parent.Sounds)

local GROUP = "Customers" -- only our own ear hears them, and not Roblox's for voice chat as well
local SHARES = { 0, 0.4, 1 } -- the choices of the option
local MINUTE = 60
local LOOK_AGAIN = 2 -- seconds between looking for a common line to make ready
local MANY_FAILURES = 3
local RESTS_TO_WARN = 2
local MOST_TRIES = 2 -- to make a line ready. Roblox may dislike a certain text
local MID, HIGH = -11, -40 -- dB that the dullest voice loses there, as in Sounds
local HARDLY = 0.03
local CURVE_POINTS = 10

local Voices = {}

-- A line in one voice, as Roblox made it.
type Take = {
	key: string,
	speech: any, -- AudioTextToSpeech
	wire: any,
	isReady: boolean,
	usedAt: number, -- math.huge for a line of the story that nobody has said yet, so it is not thrown away
	speaker: any, -- who said it last
	waiting: any, -- who wants to say it as soon as it is there
}

local isReady = false
local share = 1
local kept: { [string]: Take } = {}
local allowance = Allowance.new(VoiceConfig.PerMinute, MINUTE)
local folder: Folder
local ear: Attachment
local curve: { [number]: number } = {}
local lastEnds = 0
local failures, rests, rest, restUntil = 0, 0, VoiceConfig.RestSeconds, 0
local hasSpoken, hasWarned = false, false

local function gain(level: number): number
	return 10 ^ (level / 20)
end

local function join(from: Instance, to: Instance, parent: Instance): any
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = from, to
	wire.Parent = parent
	return wire
end

local function forget(take: Take)
	if kept[take.key] == take then
		kept[take.key] = nil
	end
	take.speech:Destroy() -- and its wire with it
end

local function onFailure(reason: string)
	failures += 1
	if failures < MANY_FAILURES then
		return
	end
	failures = 0
	restUntil = os.clock() + rest
	rests += 1
	rest = math.min(rest * 2, VoiceConfig.LongestRest)
	-- Once is normal: when players leave, Roblox allows less at once, and what they asked for still counts.
	if rests >= RESTS_TO_WARN and not hasSpoken and not hasWarned then
		hasWarned = true
		warn(
			`[Voices] Roblox makes no voices ({reason}), so customers are silent. Their speech bubbles still `
				.. "work. This can happen in Studio only: try the published game. See docs/SOUND.md"
		)
	end
end

local function isResting(): boolean
	return os.clock() < restUntil
end

local function countKept(): number
	local count = 0
	for _ in kept do
		count += 1
	end
	return count
end

-- Makes room for one more: what was not used for longest goes.
local function makeRoom()
	if countKept() < VoiceConfig.MostKept then
		return
	end
	local oldest = nil
	for _, take in kept do
		if take.isReady and not take.speech.IsPlaying and (not oldest or take.usedAt < oldest.usedAt) then
			oldest = take
		end
	end
	if oldest then
		forget(oldest)
	end
end

local function speak(take: Take, line: any)
	local speaker, speech = line.speaker, take.speech
	if speaker.serial ~= line.serial or not speaker.mouth.Parent or share == 0 or Focus.has("Menu") then
		return -- said something else since then, or left
	elseif speech.IsPlaying then
		return -- somebody with the same voice is saying the same thing
	end
	speaker:_prepare()
	speaker.filter.MidGain, speaker.filter.HighGain = MID * line.dull, HIGH * line.dull
	speaker.filter.Bypass = line.dull < HARDLY
	take.wire.TargetInstance = speaker.filter
	take.speaker, take.usedAt = speaker, os.clock()
	speaker.take = take
	speech.Volume = gain(line.level) * share
	speech.PlaybackSpeed = line.differs
	speech.TimePosition = 0
	speech:Play()
	local seconds = speech.TimeLength / line.differs
	lastEnds = math.max(lastEnds, os.clock() + seconds)
	line.onStart(seconds)
end

-- Asks Roblox for a line. Returns nil if it may not ask now, or if fewer than `leaves` would be left for others.
local function make(voice: VoiceCast.Voice, text: string, leaves: number): Take?
	local now = os.clock()
	if isResting() or allowance:left(now) <= leaves or not allowance:take(now) then
		return nil
	end
	makeRoom()
	local speech = Instance.new("AudioTextToSpeech")
	speech.Name = "Line"
	speech.AutoLocalize = false -- the bubbles are not translated either
	speech.VoiceId, speech.Pitch, speech.Speed = voice.id, voice.pitch, voice.speed
	speech.Text = text
	speech.Parent = folder
	local wire = Instance.new("Wire")
	wire.SourceInstance = speech
	wire.Parent = speech
	local take: Take = {
		key = VoiceCast.key(voice, text),
		speech = speech,
		wire = wire,
		isReady = false,
		usedAt = now,
		speaker = nil,
		waiting = nil,
	}
	kept[take.key] = take

	local function fail(reason: string)
		forget(take)
		onFailure(reason)
	end
	task.spawn(function()
		local isFine, status = pcall(function()
			return speech:LoadAsync()
		end)
		if kept[take.key] ~= take then
			return -- we gave up on it
		elseif not isFine or status ~= Enum.AssetFetchStatus.Success then
			fail(tostring(status))
			return
		end
		failures, rests, rest = 0, 0, VoiceConfig.RestSeconds
		if not hasSpoken then
			hasSpoken = true
			print("[Voices] Customers can speak")
		end
		take.isReady = true
		local line = take.waiting
		take.waiting = nil
		if line and os.clock() - line.at <= VoiceConfig.LateSeconds then
			speak(take, line)
		end
	end)
	task.delay(VoiceConfig.GiveUpSeconds, function()
		if kept[take.key] == take and not take.isReady then
			fail("no answer")
		end
	end)
	return take
end

local function find(voice: VoiceCast.Voice, text: string): Take?
	local take = kept[VoiceCast.key(voice, text)]
	if take and take.isReady and not take.speech.IsLoaded then
		forget(take) -- Roblox needed the memory
		return nil
	end
	return take
end

--------------------------------------------------------------------------- somebody who can speak

local Speaker = {}
Speaker.__index = Speaker

--[[
	  model   a customer or a resident: a body with a Style, or a car, whose driver nobody sees
	  mouth   the part the voice comes from
]]
function Voices.speaker(model: Model, mouth: BasePart): any
	return setmetatable({
		model = model,
		mouth = mouth,
		isResident = model:HasTag(RuntimeTags.Resident),
		serial = 0,
		filter = nil :: any,
		take = nil :: Take?,
	}, Speaker)
end

function Speaker:_voice(): VoiceCast.Voice?
	local model = self.model
	local style = model:GetAttribute("Style")
	if not style then
		return VoiceCast.of(
			VoiceConfig,
			"Motorist",
			nil,
			math.floor((model:GetAttribute("LegStartedAt") or 0) * 10)
		)
	end
	local seed = model:GetAttribute("VisitId") or 1
	local who = Skin.nameOf(model)
	if Skin.has(who) then -- everybody sees that this is a man, or a woman
		return VoiceCast.of(VoiceConfig, style, { who :: string }, seed)
	end
	local outfit = OutfitConfig.Outfits[style]
	return VoiceCast.of(VoiceConfig, style, outfit and Outfit.pieces(outfit.Wears, seed), seed)
end

-- What is needed to be heard from the mouth. It goes with the body.
function Speaker:_prepare()
	if self.filter then
		return
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "Voice"
	emitter.AudioInteractionGroup = GROUP
	emitter:SetDistanceAttenuation(curve)
	local filter = Instance.new("AudioEqualizer")
	filter.LowGain = 0
	filter.Parent = emitter
	join(filter, emitter, emitter)
	emitter.Parent = self.mouth
	self.filter = filter
end

function Speaker:hush()
	local take = self.take
	self.take = nil
	if take and take.speaker == self and take.speech.IsPlaying then
		take.speech:Pause()
	end
end

-- Says it if that is possible. `onStart` is told how many seconds it takes, when it can be heard.
function Speaker:say(text: string, onStart: (number) -> ())
	self.serial += 1
	self:hush() -- nobody says two things at once
	if not isReady or share == 0 or Focus.has("Menu") or not text:find("%a") then
		return
	end
	local at = self.mouth.Position
	local distance = (at - Ear.at().Position).Magnitude
	if distance >= VoiceConfig.Far then
		return
	end
	local leaves = if self.isResident
		then VoiceConfig.KeepForStory
		elseif distance < VoiceConfig.Close then 0
		else VoiceConfig.KeepForClose
	local loss, dull = Ear.loss(at)
	local voice = loss <= VoiceConfig.MostLoss and self:_voice()
	local take = voice and (find(voice, text) or make(voice, text, leaves))
	if not voice or not take then
		return
	end
	local line = {
		speaker = self,
		serial = self.serial,
		at = os.clock(),
		level = VoiceConfig.Level - loss,
		dull = dull,
		differs = voice.differs,
		onStart = onStart,
	}
	if take.isReady then
		speak(take, line)
	else
		take.waiting = line
	end
end

--------------------------------------------------------------------------- getting ready

-- Who of the regulars is here, at their place or in the store. Also remembers what each will say at the counter.
local function residentNames(counter: { [string]: { string } }): { string }
	local names = {}
	for _, tag in { RuntimeTags.Resident, RuntimeTags.Customer } do
		for _, model in CollectionService:GetTagged(tag) do
			local name = model:GetAttribute("Style")
			if ResidentConfig.People[name] and not table.find(names, name) then
				table.insert(names, name)
				local errand = model:GetAttribute("Errand")
				if errand then
					counter[name] =
						Residents.counterLines(ResidentConfig.People[name], errand, Customers[name])
				end
			end
		end
	end
	table.sort(names)
	return names
end

-- Makes lines before somebody says them: first those of tonight's guests, then in turn one of what the regulars can
-- be asked and one of the common ones.
local function makeReady()
	local common = VoiceCast.common(VoiceConfig, Customers)
	local story, storyOf = {}, nil
	local regulars, regularsOf = {}, ""
	local isTheirTurn = true
	local tries: { [string]: number } = {}

	local function makeOne(list: { any }): Take?
		for _, line in list do
			local key = VoiceCast.key(line.voice, line.text)
			if not kept[key] and (tries[key] or 0) < MOST_TRIES then
				local take = make(line.voice, line.text, VoiceConfig.KeepForNow)
				if take then
					tries[key] = (tries[key] or 0) + 1
				end
				return take
			end
		end
		return nil
	end

	while true do
		task.wait(LOOK_AGAIN)
		if share == 0 then
			continue
		end
		local night = SharedState.get("Night")
		if night ~= storyOf then
			storyOf = night
			story = VoiceCast.story(
				VoiceConfig,
				Customers,
				NightConfig[night] or {},
				StoryConfig.Finale,
				Impostors.lines(ImpostorConfig, night)
			)
		end
		local counter = {}
		local names = residentNames(counter)
		local who = `{night} {table.concat(names, " ")}`
		if who ~= regularsOf then
			regularsOf = who
			regulars = VoiceCast.residents(
				VoiceConfig,
				ResidentConfig.People,
				names,
				night,
				Residents.topics,
				counter
			)
		end
		local take = makeOne(story)
		if take then
			take.usedAt = math.huge
		elseif countKept() < VoiceConfig.MostReady then
			local first, second = common, regulars
			if isTheirTurn then
				first, second = regulars, common
			end
			if makeOne(first) or makeOne(second) then
				isTheirTurn = not isTheirTurn
			end
		end
	end
end

-- After Sounds.start(): without its ear nobody can hear anything.
function Voices.start()
	if not Sounds.isReady() then
		return
	end
	isReady = true
	folder = Instance.new("Folder")
	folder.Name = "Voices"
	folder.Parent = SoundService

	-- As loud at each distance as the other sounds of the game, which use InverseTapered.
	local near, far = VoiceConfig.Near, VoiceConfig.Far
	for i = 0, CURVE_POINTS do
		local distance = near * (far / near) ^ (i / CURVE_POINTS)
		curve[distance] = math.clamp(math.min(near / distance, ((far - distance) / (far - near)) ^ 2), 0, 1)
	end

	ear = Instance.new("Attachment")
	ear.Name = "Ear"
	ear.Parent = workspace.Terrain
	local listener = Instance.new("AudioListener")
	listener.AudioInteractionGroup = GROUP
	listener.Parent = ear
	local room = Instance.new("AudioReverb")
	Echo.add(room)
	room.Parent = folder
	local output = Instance.new("AudioDeviceOutput")
	output.Player = Players.LocalPlayer
	output.Parent = folder
	join(listener, room, folder)
	join(room, output, folder)
	RunService.RenderStepped:Connect(function()
		if os.clock() < lastEnds then
			ear.WorldCFrame = Ear.at()
		end
	end)

	Settings.onChanged(function()
		share = SHARES[Settings.get("Voices")]
		for _, take in kept do
			if share == 0 and take.speech.IsPlaying then
				take.speech:Pause()
			end
		end
	end)
	task.spawn(makeReady)
end

return Voices
