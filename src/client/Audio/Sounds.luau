--[[
	Plays the sounds in SoundConfig: everywhere, at a place, or from a thing. See docs/SOUND.md.

	Until the files are in Studio, nothing here does anything, and no caller needs to know.
	A "file" can also be a part of a longer one: see SoundConfig.Regions.
]]
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local SoundConfig = require(Shared.Config.SoundConfig)
local SoundBag = require(Shared.Logic.SoundBag)
local Client = script.Parent.Parent
local Settings = require(Client.Settings)
local Ear = require(script.Parent.Ear)
local Echo = require(script.Parent.Echo)

local MOST_COPIES = 3 -- of one file at the same time
local LOOK_AGAIN = 0.2 -- seconds between looking what is between a machine and the ear
local BACKGROUND = { 0, 0.4, 1 } -- the choices of the option
local SOFTER, CAPTIONS = 2, 2 -- the choices that switch these on
local DUCKS_IN, DUCKS_OUT = 0.06, 0.9 -- seconds
local DUCKED = { Music = 1, Ambience = 1, Machines = 1, World = 0.6, Steps = 0.6, Self = 0.5 } -- share of a duck
local PRESS_WAITS = 0.03 -- seconds
local TOO_SOFT = { World = -36, Steps = -34 } -- dB. Nobody would hear these, so they are not played
local SILENT = 0.0008
local SIDE = Vector3.new(14, 0, -4) -- studs from the ear to the right one of a sound that is all around
local BOTH = 3 -- dB. Two of them are louder than one
local HARDLY = 0.0015 -- a change of volume too small to send to the engine
local MID, HIGH = -11, -40 -- dB that the dullest sound loses there

local Sounds = {}

type Voice = {
	sound: Sound,
	spot: Attachment?,
	filter: EqualizerSoundEffect?,
	startedAt: number,
}
export type Options = {
	at: Vector3?, -- where, for sounds that have a Near
	level: number?, -- dB more or less than usual
	speed: number?,
}

local ids: { [string]: string } = {}
local isReady = false
local groups: { [string]: SoundGroup } = {}
local groupLevels: { [string]: number } = {}
local voices: { [string]: { Voice } } = {} -- by file, and " here" for those with a place
local bags: { [string]: any } = {}
local playedAt: { [string]: number } = {}
local groupAt: { [string]: number } = {}
local loops: { any } = {}
local everywhere: { [string]: any } = {}
local listeners: { (string, Vector3?) -> () } = {}
local duckGoal, duckUntil, duck = 0, 0, 0

local function idOf(file: string): string?
	local region = SoundConfig.Regions[file]
	return ids[if region then region.File else file]
end

-- Where a file begins and how long it is, in seconds.
local function lengthOf(sound: Sound, file: string): (number, number)
	local region = SoundConfig.Regions[file]
	if region then
		return region.From, region.To - region.From
	end
	return 0, sound.TimeLength
end

local function gain(level: number): number
	return 10 ^ (level / 20)
end

-- What distance takes from a sound in dB, as Roblox's InverseTapered does it.
local function lostOnTheWay(distance: number, near: number, far: number): number
	if distance <= near then
		return 0
	end
	return -20 * math.log10(math.min(near / distance, ((far - distance) / (far - near)) ^ 2))
end

local function setVolume(target: any, volume: number)
	if math.abs(target.Volume - volume) > HARDLY or (volume == 0 and target.Volume ~= 0) then
		target.Volume = volume
	end
end

local function makeDull(voice: Voice, amount: number)
	local filter = voice.filter
	if amount < 0.03 then
		if filter then
			filter.Enabled = false
		end
		return
	end
	if not filter then
		filter = Instance.new("EqualizerSoundEffect")
		filter.LowGain = 0
		filter.Parent = voice.sound
		voice.filter = filter
	end
	filter.MidGain, filter.HighGain = MID * amount, HIGH * amount
	filter.Enabled = true
end

local function newVoice(file: string, spec: any, parent: Instance?): Voice
	local sound = Instance.new("Sound")
	sound.Name = file
	sound.SoundId = idOf(file) :: string
	local region = SoundConfig.Regions[file]
	if region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(region.From, region.To)
		sound.LoopRegion = sound.PlaybackRegion
	end
	sound.SoundGroup = groups[spec.Group]
	local spot = nil
	if spec.Wide then
		spot = Instance.new("Attachment")
		spot.Name = "Sound"
		spot.Parent = workspace.Terrain
		sound.RollOffMinDistance = SIDE.X * 4 -- never softer from so near
	end
	if spec.Near then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance, sound.RollOffMaxDistance = spec.Near, spec.Far
		if not parent then
			spot = Instance.new("Attachment")
			spot.Name = "Sound"
			spot.Parent = workspace.Terrain
		end
	end
	sound.Parent = parent or spot or SoundService
	return { sound = sound, spot = spot, filter = nil, startedAt = -math.huge }
end

-- One that is free, or a new one, or else the one that has been playing for longest.
local function freeVoice(file: string, spec: any): Voice
	local key = if spec.Near then file .. " here" else file
	local list = voices[key]
	if not list then
		list = {}
		voices[key] = list
	end
	local oldest = nil
	for _, voice in list do
		if not voice.sound.IsPlaying then
			return voice
		elseif not oldest or voice.startedAt < oldest.startedAt then
			oldest = voice
		end
	end
	if #list < MOST_COPIES then
		oldest = newVoice(file, spec)
		table.insert(list, oldest :: Voice)
	end
	return oldest :: Voice
end

local function isFull(group: string): boolean
	local most = SoundConfig.Groups[group].Most
	if not most then
		return false
	end
	local count = 0
	for _, list in voices do
		for _, voice in list do
			if voice.sound.SoundGroup == groups[group] and voice.sound.IsPlaying then
				count += 1
			end
		end
	end
	return count >= most
end

-- One of its files that is there.
local function chooseFile(name: string, spec: any): string?
	local list = spec.Files
	if #list == 1 then
		return if idOf(list[1]) then list[1] elseif spec.Until and idOf(spec.Until) then spec.Until else nil
	end
	if not bags[name] then
		local have = {}
		for _, file in list do
			if idOf(file) then
				table.insert(have, file)
			end
		end
		bags[name] = { files = have, bag = SoundBag.new(#have, math.random) }
	end
	local files = bags[name].files
	return if #files > 0 then files[bags[name].bag:next()] else nil
end

-- The middle of all things with this tag.
local function middleOf(tag: string): Vector3?
	local sum, count = Vector3.zero, 0
	for _, part in CollectionService:GetTagged(tag) do
		sum += part.Position
		count += 1
	end
	return if count > 0 then sum / count else nil
end

function Sounds.isReady(): boolean
	return isReady
end

-- Whether a file for it is there.
function Sounds.has(name: string): boolean
	for _, file in SoundConfig.Sounds[name].Files do
		if idOf(file) then
			return true
		end
	end
	return false
end

-- For the captions.
local function tell(name: string, spec: any, at: Vector3?)
	if spec.Caption then
		for _, listener in listeners do
			listener(name, at)
		end
	end
end

-- Returns whether it can be heard.
function Sounds.play(name: string, options: Options?): boolean
	local spec = assert(SoundConfig.Sounds[name], `Unknown sound "{name}"`)
	if not isReady then
		return false
	end
	local wanted: Options = options or {}
	local now = os.clock()
	if spec.Gap and now - (playedAt[name] or -math.huge) < spec.Gap then
		return false
	end
	local at = if spec.Near then wanted.at or (spec.Where and middleOf(spec.Where)) else nil
	local level, dull = spec.Level + (wanted.level or 0), 0
	if at then
		local distance = (at - Ear.at().Position).Magnitude
		if distance >= spec.Far then
			return false
		end
		local loss
		loss, dull = Ear.loss(at)
		local through = spec.Through or 1
		level -= loss * through
		dull *= through
		if level - lostOnTheWay(distance, spec.Near, spec.Far) < (TOO_SOFT[spec.Group] or -math.huge) then
			return false
		end
	elseif spec.Near then
		return false -- it has to be somewhere, and nobody said where
	end
	local isSofter = spec.IsSudden and Settings.get("Sudden") == SOFTER
	if isSofter then
		level += SoundConfig.SofterSudden
	end
	if isFull(spec.Group) then
		return false
	end
	local file = chooseFile(name, spec)
	if not file then
		return false
	end
	playedAt[name], groupAt[spec.Group] = now, now

	local voice = freeVoice(file, spec)
	local sound = voice.sound
	if voice.spot then
		voice.spot.WorldPosition = at :: Vector3
	end
	local vary = spec.Pitch or 0
	sound.PlaybackSpeed = (spec.Speed or 1) * (wanted.speed or 1) * (1 + vary * (2 * math.random() - 1))
	sound.Volume = gain(level)
	makeDull(voice, dull)
	voice.startedAt = now
	sound.TimePosition = lengthOf(sound, file)
	sound:Play()

	if spec.Ducks and not isSofter then
		local _, length = lengthOf(sound, file)
		duckGoal = math.min(duckGoal, spec.Ducks)
		duckUntil = math.max(duckUntil, now + length * 0.6)
	end
	tell(name, spec, at)
	return true
end

-- Seconds since it was last heard.
function Sounds.since(name: string): number
	return os.clock() - (playedAt[name] or -math.huge)
end

-- Seconds since any sound of a group was last heard.
function Sounds.sinceGroup(group: string): number
	return os.clock() - (groupAt[group] or -math.huge)
end

-- A button was pressed. If that does something with a sound of its own, such as opening a window, that is enough.
function Sounds.press()
	task.delay(PRESS_WAITS, function()
		if Sounds.sinceGroup("Interface") > 2 * PRESS_WAITS then
			Sounds.play("Press")
		end
	end)
end

--------------------------------------------------------------------------- sounds that go on

local Loop = {}
Loop.__index = Loop

local function positionOf(parent: any): Vector3
	return if parent:IsA("Attachment") then parent.WorldPosition else parent.Position
end

-- `side` is -1 or 1 for the left and the right one of a sound that is all around.
local function newLoop(name: string, parent: Instance?, side: number?): any
	local spec = assert(SoundConfig.Sounds[name], `Unknown sound "{name}"`)
	assert(spec.Loop or parent, `{name} is not a loop`)
	local self = setmetatable({
		name = name,
		spec = spec,
		parent = parent,
		side = side,
		voice = nil :: Voice?,
		goal = 0,
		level = 0,
		speed = 1,
		_speed = 1,
		loss = 0,
		dull = 0,
		_loss = 0,
		_isNear = true,
		_lookAt = 0,
	}, Loop)
	table.insert(loops, self)
	return self
end

--[[
	  level   0 is silent and 1 as loud as in SoundConfig. It gets there within the sound's Fade
	  speed   its pitch; 1 is as in SoundConfig
]]
function Loop:set(level: number, speed: number?)
	self.goal = level
	self.speed = speed or 1
end

function Loop:destroy()
	local index = table.find(loops, self)
	if index then
		table.remove(loops, index)
	end
	if self.voice then
		self.voice.sound:Destroy()
		self.voice = nil
	end
end

function Loop:_update(dt: number, now: number)
	local spec, goal = self.spec, self.goal
	local parent = self.parent
	if parent then
		if goal > 0 and now >= self._lookAt then
			self._lookAt = now + LOOK_AGAIN * (0.8 + 0.4 * math.random())
			local position = positionOf(parent)
			self._isNear = (position - Ear.at().Position).Magnitude < spec.Far
			if self._isNear then
				local through = spec.Through or 1
				local loss, dull = Ear.loss(position)
				self.loss, self.dull = loss * through, dull * through
			end
		end
		if not self._isNear then
			goal = 0
		end
	end
	if goal == 0 and self.level == 0 then
		return
	end
	local most = dt / (spec.Fade or 0.35)
	self.level += math.clamp(goal - self.level, -most, most)
	if self.level <= SILENT and goal == 0 then
		self.level = 0
		if self.voice then
			self.voice.sound:Stop()
		end
		return
	end
	local voice = self.voice
	if not voice then
		local file = chooseFile(self.name, spec)
		if not file then
			return
		end
		voice = newVoice(file, spec, parent)
		voice.sound.Looped = true
		voice.sound.Volume = 0
		self.voice = voice
	end
	local sound = voice.sound
	if self.side then
		(voice.spot :: Attachment).WorldPosition = Ear.at() * (SIDE * Vector3.new(self.side, 1, 1))
	end
	if not sound.IsPlaying then
		self._loss, self._speed = self.loss, self.speed
		sound:Play()
		local from, length = lengthOf(sound, sound.Name)
		sound.TimePosition = from + math.random() * length -- two of the same must not run in step
		if parent then
			tell(self.name, spec, positionOf(parent))
		end
	end
	local quick = 1 - math.exp(-7 * dt)
	self._loss += (self.loss - self._loss) * quick
	self._speed += (self.speed - self._speed) * quick
	setVolume(sound, self.level * gain(spec.Level - self._loss - (if self.side then BOTH else 0)))
	local speed = self._speed * (spec.Speed or 1)
	if math.abs(sound.PlaybackSpeed - speed) > 0.004 then
		sound.PlaybackSpeed = speed
	end
	if self._dull ~= self.dull then
		self._dull = self.dull
		makeDull(voice, self.dull)
	end
end

-- Starts, changes or stops something that is heard everywhere. `loss` and `dull` are what walls take from it.
function Sounds.loop(name: string, level: number, speed: number?, loss: number?, dull: number?)
	if not isReady then
		return
	end
	local pair = everywhere[name]
	if not pair then
		if level == 0 then
			return
		end
		pair = if SoundConfig.Sounds[name].Wide
			then { newLoop(name, nil, -1), newLoop(name, nil, 1) }
			else { newLoop(name) }
		everywhere[name] = pair
	end
	for _, loop in pair do
		loop:set(level, speed)
		loop.loss, loop.dull = loss or 0, dull or 0
	end
end

-- Something that goes on and comes from a part or an attachment. Silent until set() is called.
function Sounds.from(name: string, parent: Instance): any
	return newLoop(name, parent)
end

--------------------------------------------------------------------------- every frame

local function step(dt: number)
	local now = os.clock()
	Ear.update()

	if now >= duckUntil then
		duckGoal = 0
	end
	local takes = if duckGoal < duck then DUCKS_IN else DUCKS_OUT
	duck += (duckGoal - duck) * (1 - math.exp(-dt / takes))
	for name, group in groups do
		setVolume(group, groupLevels[name] * gain(duck * (DUCKED[name] or 0)))
	end
	for i = #loops, 1, -1 do
		loops[i]:_update(dt, now)
	end
end

-- Calls back with the name and the place of everything that has a caption, when it is heard.
function Sounds.onHeard(listener: (string, Vector3?) -> ())
	table.insert(listeners, listener)
end

function Sounds.wantsCaptions(): boolean
	return Settings.get("Captions") == CAPTIONS
end

function Sounds.start()
	for name, id in ReplicatedStorage:WaitForChild("Sounds"):GetAttributes() do
		ids[name] = id
	end
	isReady = next(ids) ~= nil
	if not isReady then
		return
	end
	for name in SoundConfig.Groups do
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
		groups[name] = group
	end
	Settings.onChanged(function()
		for name, spec in SoundConfig.Groups do
			local share = if spec.IsBackground then BACKGROUND[Settings.get("Background")] else 1
			groupLevels[name] = gain(spec.Level) * share
		end
	end)
	Ear.start()
	Echo.start(groups)
	RunService.RenderStepped:Connect(step)

	-- So that the first time is not late: a sound that has to be fetched starts when it has arrived.
	task.spawn(function()
		local first = {}
		for _, spec in SoundConfig.Sounds do
			for _, file in spec.Files do
				if idOf(file) and not (spec.Loop or first[file]) then
					first[file] = freeVoice(file, spec).sound
				end
			end
		end
		local list = {}
		for _, sound in first do
			table.insert(list, sound)
		end
		ContentProvider:PreloadAsync(list)
	end)
end

return Sounds
