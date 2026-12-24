--[[
	Loads and saves player progress. Rules it keeps:
	  - Nothing is written unless this server read it first and still owns it (Logic/SaveRecord).
	  - While someone's progress is loading they can play. What they earn is added once it has loaded.
	  - Someone who leaves is saved at once, and a server that shuts down waits for that.
	  - If saving fails it keeps trying, and the player is told.

	Status of a player, for the client:
	  "Loading"   not read yet
	  "Ready"     read, and saving works
	  "Retrying"  read, but the last saves failed
	  "Unsaved"   nothing they do now will be kept
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CONFIG = require(Shared.Config.ProgressConfig).Save
local Profile = require(Shared.Logic.Profile)
local SaveRecord = require(Shared.Logic.SaveRecord)

local CHECK_SECONDS = 0.5
local LONGEST_PAUSE = 30
local TELL_AFTER_FAILURES = 2

local DataService = {}

type Session = {
	player: Player,
	userId: number,
	key: string,
	lock: string, -- a new one for every visit, so a quick rejoin waits for the last save of the visit before
	status: string,
	profile: Profile.Profile?,
	waiting: { (Profile.Profile) -> any }, -- changes made before the profile was there
	isLeaving: boolean,
	failures: number,
	saveAt: number,
}
local sessions: { [Player]: Session } = {}
local listeners: { (Player, Profile.Profile?, string) -> () } = {}

-- Calls back when a player's progress or its status changes.
function DataService.onChanged(listener: (Player, Profile.Profile?, string) -> ())
	table.insert(listeners, listener)
end

local function publish(session: Session)
	if not session.isLeaving then
		for _, listener in listeners do
			listener(session.player, session.profile, session.status)
		end
	end
end

local function setStatus(session: Session, status: string)
	if session.status ~= status then
		session.status = status
		publish(session)
	end
end

-- Calls UpdateAsync. Returns whether the request itself worked.
local function request(session: Session, transform: (any) -> any): boolean
	local ok, message = pcall(function()
		local name = if RunService:IsStudio() then CONFIG.StudioStore else CONFIG.Store
		DataStoreService:GetDataStore(name):UpdateAsync(session.key, function(record)
			-- The UserId lets Roblox find the data if the player asks for it to be erased.
			return transform(record), { session.userId }
		end)
	end)
	if not ok then
		warn(`[DataService] request for {session.key} failed: {message}`)
	end
	return ok
end

-- Waits, but not if the player leaves.
local function pause(session: Session, seconds: number)
	local endsAt = os.clock() + seconds
	while os.clock() < endsAt and not session.isLeaving do
		task.wait(CHECK_SECONDS)
	end
end

-- Makes a change to a copy, so that a change that goes wrong halfway leaves nothing behind.
local function apply(session: Session, change: (Profile.Profile) -> any): any
	local copy = Profile.copy(session.profile)
	local result = change(copy)
	if result ~= false then
		session.profile = Profile.copy(copy)
		session.saveAt = math.min(session.saveAt, os.clock() + CONFIG.SoonSeconds)
	end
	return result
end

local function begin(session: Session, profile: Profile.Profile, status: string)
	session.profile = profile
	for _, change in session.waiting do
		apply(session, change)
	end
	table.clear(session.waiting)
	session.status = status
	publish(session)
end

-- Returns whether this server now owns the player's data.
local function load(session: Session): boolean
	local lockSeconds = if RunService:IsStudio() then CONFIG.StudioLockSeconds else CONFIG.LockSeconds
	local wait = 2
	while not session.isLeaving do
		local result, profile
		local ok = request(session, function(record)
			local newRecord
			result, newRecord, profile = SaveRecord.claim(record, session.lock, os.time(), lockSeconds)
			return newRecord
		end)
		if ok and result == "Claimed" then
			begin(session, profile, "Ready")
			return true
		elseif ok and result ~= "Locked" then
			-- Left as it is, so that it can be repaired.
			warn(`[DataService] {session.key} cannot be used: {result}`)
			setStatus(session, "Unsaved")
			return false
		elseif not ok and RunService:IsStudio() then
			-- Progress then works, but only until the test ends.
			warn(
				"[DataService] Studio is not allowed to save. To test saving, publish the game and turn on "
					.. "Enable Studio Access to API Services"
			)
			begin(session, Profile.new(), "Unsaved")
			return false
		end
		pause(session, wait)
		wait = math.min(wait * 2, LONGEST_PAUSE)
	end
	return false
end

-- Returns whether there is nothing left to try.
local function save(session: Session): boolean
	-- Both are decided now. If the player leaves while this save runs, it must not give up the lock: something
	-- newer than the snapshot may still have to be saved.
	local snapshot, isLast = Profile.copy(session.profile), session.isLeaving
	-- Set before the request: a change made while it runs must bring the next save forward again.
	session.saveAt = os.clock() + CONFIG.EverySeconds
	local isOurs = false
	local ok = request(session, function(record)
		local newRecord = SaveRecord.store(record, session.lock, os.time(), snapshot, isLast)
		isOurs = newRecord ~= nil
		return newRecord
	end)
	if not ok then
		session.failures += 1
		session.saveAt = math.min(session.saveAt, os.clock() + CONFIG.RetrySeconds)
		if session.failures >= TELL_AFTER_FAILURES then
			setStatus(session, "Retrying")
		end
		return false
	end
	session.failures = 0
	if isOurs then
		setStatus(session, "Ready")
	elseif not isLast then
		-- Another server took over, because this one could not save for a long time.
		warn(`[DataService] {session.key} now belongs to another server`)
		setStatus(session, "Unsaved")
	end
	return true
end

-- One thread for each visit, so there is never more than one request at a time for it.
local function work(session: Session)
	if load(session) then
		while not session.isLeaving and session.status ~= "Unsaved" do
			if os.clock() >= session.saveAt then
				save(session)
			end
			task.wait(CHECK_SECONDS)
		end
		if session.status ~= "Unsaved" then
			for _, seconds in CONFIG.LeaveTries do
				task.wait(seconds)
				if save(session) then
					break
				end
			end
		end
	end
	while not session.isLeaving do
		task.wait(CHECK_SECONDS)
	end
	sessions[session.player] = nil
end

function DataService.profile(player: Player): Profile.Profile?
	return sessions[player] and sessions[player].profile
end

--[[
	Changes a player's progress. `change` gets the profile and may return false to call the change off.
	If the profile is still loading, it runs once it has loaded. Returns what `change` returned, or nil.
]]
function DataService.change(player: Player, change: (Profile.Profile) -> any): any
	local session = sessions[player]
	if not session or session.isLeaving then
		return nil
	elseif not session.profile then
		table.insert(session.waiting, change)
		return nil
	end
	local result = apply(session, change)
	if result ~= false then
		publish(session)
	end
	return result
end

local function onPlayerAdded(player: Player)
	local session: Session = {
		player = player,
		userId = player.UserId,
		key = `Player_{player.UserId}`,
		lock = HttpService:GenerateGUID(false),
		status = "Loading",
		profile = nil,
		waiting = {},
		isLeaving = false,
		failures = 0,
		saveAt = os.clock() + CONFIG.EverySeconds,
	}
	sessions[player] = session
	publish(session)
	task.spawn(work, session)
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if sessions[player] then
			sessions[player].isLeaving = true
		end
	end)
	game:BindToClose(function()
		for _, session in sessions do
			session.isLeaving = true
		end
		local endsAt = os.clock() + CONFIG.ShutdownSeconds
		while next(sessions) and os.clock() < endsAt do
			task.wait(0.1)
		end
	end)
end

return DataService
