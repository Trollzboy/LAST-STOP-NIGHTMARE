-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
for _, name in { "AtmosphereController", "HudController", "LobbyController", "ResultsController" } do
	require(Client.Controllers[name]).start()
end
