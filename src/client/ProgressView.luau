-- The local player's saved progress, as last sent by the server. For showing only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Logic.Profile)
local Net = require(Shared.Net)

local PROBLEMS = {
	Loading = "Loading your progress",
	Retrying = "Saving is not working. Still trying",
	Unsaved = "Your progress is not being saved",
}

local BLANK = Profile.new()

local ProgressView = {}

local status = "Loading"
local profile: Profile.Profile? = nil
local listeners: { () -> () } = {}

-- A blank one until the real one has arrived. Check isLoaded() before showing amounts.
function ProgressView.profile(): Profile.Profile
	return profile or BLANK
end

function ProgressView.isLoaded(): boolean
	return profile ~= nil
end

-- What to tell the player if their progress is not safely saved.
function ProgressView.problem(): string?
	return PROBLEMS[status]
end

-- Calls back now, and whenever something changes.
function ProgressView.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

function ProgressView.start()
	Net.remote(Net.Names.Progress).OnClientEvent:Connect(function(view)
		status = view.status
		profile = view.profile or profile
		for _, listener in listeners do
			listener()
		end
	end)
end

return ProgressView
