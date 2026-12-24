--[[
	The one list of remotes. The server creates them at startup; clients wait for them.
	Server code should receive requests through server/Requests, never by connecting directly.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER = "Remotes"

local Net = {}

Net.Names = table.freeze({
	SetReady = "SetReady", -- client -> server: (ready: boolean)
	ShiftResults = "ShiftResults", -- server -> client: (summary)
})

function Net.createRemotes()
	assert(RunService:IsServer(), "Only the server creates remotes")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, name in Net.Names do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.remote(name: string): RemoteEvent
	assert(Net.Names[name], `Unknown remote "{name}"`)
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteEvent
end

return Net
