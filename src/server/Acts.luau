--[[
	Tells every player's device what someone is doing with their hands, so it can show it. For looks only:
	nothing on the server ever reads these attributes, and they work the same on a customer's body and a Player.
	  Act, ActAt, ActSerial   something done once; the serial goes up each time
	  Doing, DoingAt          something that goes on until stop()
	Names are poses in MotionConfig. `at` is the thing they are doing it to.
]]
local Acts = {}

function Acts.play(who: Instance, pose: string, at: Vector3?)
	who:SetAttribute("Act", pose)
	who:SetAttribute("ActAt", at)
	who:SetAttribute("ActSerial", (who:GetAttribute("ActSerial") or 0) + 1)
end

function Acts.start(who: Instance, pose: string, at: Vector3?)
	who:SetAttribute("DoingAt", at)
	who:SetAttribute("Doing", pose)
end

function Acts.stop(who: Instance)
	who:SetAttribute("Doing", nil)
	who:SetAttribute("DoingAt", nil)
end

return Acts
