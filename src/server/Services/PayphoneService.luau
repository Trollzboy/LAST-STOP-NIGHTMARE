--[[
	The payphone of the motel. It rings while the Payphone Carrier is about: that is the call he has waited for all this
	time. If somebody answers it, he goes. The attribute Rings of the part is true while it rings.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local MapTags = require(Shared.Config.MapTags)
local Server = script.Parent.Parent
local Creature = require(Server.Entities.Creature)
local Notify = require(Server.Notify)
local InteractionService = require(script.Parent.InteractionService)
local TeamService = require(script.Parent.TeamService)

local PayphoneService = {}

function PayphoneService.ring(rings: boolean)
	for _, phone in CollectionService:GetTagged(MapTags.Payphone) do
		if (phone:GetAttribute("Rings") == true) ~= rings then
			phone:SetAttribute("Rings", if rings then true else nil)
			InteractionService.update(phone, { Enabled = rings })
		end
	end
end

function PayphoneService.start()
	InteractionService.register("Payphone", {
		states = { Shift = true },
		action = function(player, phone)
			local creature = Creature.current()
			if phone:GetAttribute("Rings") and creature and creature.name == "PayphoneCarrier" then
				PayphoneService.ring(false)
				creature:finish()
				TeamService.credit(player, "Fixed")
				Notify.everyone(`{player.DisplayName} answered. He can stop waiting, for tonight`, "Good")
			end
		end,
	})
	for _, phone in CollectionService:GetTagged(MapTags.Payphone) do
		InteractionService.attach(phone, {
			Kind = "Payphone",
			ActionText = "Answer",
			ObjectText = "Payphone",
			HoldSeconds = CreatureConfig.Kinds.PayphoneCarrier.AnswerSeconds,
			Range = 8,
			Enabled = false,
		})
	end
end

return PayphoneService
