-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
require(Client.UI.Modal).start()
require(Client.UI.Dock).start()
require(Client.UI.Chat).start()
require(Client.ProgressView).start()
require(Client.Props).start() -- before anything that draws the world
for _, name in
	{
		"AtmosphereController",
		"PromptController",
		"HudController",
		"NoticeController",
		"UpgradeController",
		"RecordController",
		"PagesController",
		"LobbyController",
		"ResultsController",
		"TitleController",
		"EndingController",
		"RegisterController",
		"PropController",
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
