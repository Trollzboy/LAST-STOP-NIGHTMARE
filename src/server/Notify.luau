-- Short on-screen messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Notify = {}

export type Tone = "Good" | "Bad" | "Info" | "Warning"

function Notify.player(player: Player, text: string, tone: Tone)
	Net.remote(Net.Names.Notice):FireClient(player, text, tone)
end

function Notify.everyone(text: string, tone: Tone)
	Net.remote(Net.Names.Notice):FireAllClients(text, tone)
end

-- Plays one of the sounds in SoundConfig for everyone. Always pair it with something they can see.
function Notify.cue(name: string)
	Net.remote(Net.Names.Cue):FireAllClients(name)
end

return Notify
