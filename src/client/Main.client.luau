-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
for _, name in
	{
		"AtmosphereController",
		"HudController",
		"NoticeController",
		"LobbyController",
		"ResultsController",
		"RegisterController",
		"StockController",
		"PumpController",
		"CustomerController",
		"VehicleController",
		"AutoDoorController",
		"FlickerController",
	}
do
	require(Client.Controllers[name]).start()
end
