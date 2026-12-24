-- Short on-screen messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Notify = {}

export type Tone = "Good" | "Bad" | "Info"

function Notify.player(player: Player, text: string, tone: Tone)
	Net.remote(Net.Names.Notice):FireClient(player, text, tone)
end

function Notify.everyone(text: string, tone: Tone)
	Net.remote(Net.Names.Notice):FireAllClients(text, tone)
end

return Notify
