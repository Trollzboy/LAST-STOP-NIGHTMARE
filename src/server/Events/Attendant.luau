-- The Attendant visits. See server/Entities/Attendant.
local Attendant = require(script.Parent.Parent.Entities.Attendant)

return { canRun = Attendant.isReady, run = Attendant.run }
