-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
require(Client.UI.Modal).start()
require(Client.UI.Dock).start()
require(Client.UI.Curtain).start()
require(Client.UI.Chat).start()
require(Client.ProgressView).start()
require(Client.Settings).start()
require(Client.Props).start() -- before anything that draws the world
for _, name in
	{
		"AtmosphereController",
		"TransitionController",
		"PromptController",
		"HudController",
		"NoticeController",
		"UpgradeController",
		"RecordController",
		"PagesController",
		"LobbyController",
		"ResultsController",
		"NightTitleController",
		"EndingController",
		"RegisterController",
		"PropController",
		"StockController",
		"PumpController",
		"CustomerController",
		"MotionController",
		"VehicleController",
		"AutoDoorController",
		"LightsController",
		"EffectsController",
		"ViewPoint",
		"SoundController",
		"DangerController",
		"HidingController",
		"CameraController",
		"ReportController",
		"HandbookController",
		"CrewController",
		"CallOutController",
		"OptionsController",
		"DebugController",
		"TitleScreenController", -- last: it takes the loading screen away
	}
do
	require(Client.Controllers[name]).start()
end
