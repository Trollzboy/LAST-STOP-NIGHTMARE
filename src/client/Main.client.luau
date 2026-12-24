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
		"LightsController",
		"ViewPoint",
		"SoundController",
		"DangerController",
		"HidingController",
		"CameraController",
		"ReportController",
		"HandbookController",
		"CrewController",
		"CallOutController",
		"DebugController",
	}
do
	require(Client.Controllers[name]).start()
end
