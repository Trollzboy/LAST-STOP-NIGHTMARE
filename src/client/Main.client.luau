-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
require(Client.UI.Modal).start()
require(Client.UI.Dock).start()
require(Client.UI.Curtain).start()
require(Client.UI.Chat).start()
require(Client.ProgressView).start()
require(Client.Settings).start()
require(Client.Tasks).start() -- before what shows them
require(Client.Props).start() -- before anything that draws the world
require(Client.Place).start() -- before anything that looks or sounds different in another place
require(Client.Audio.Sounds).start() -- before anything that is heard
for _, name in
	{
		"AtmosphereController",
		"TransitionController",
		"MarkController",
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
		"SceneController",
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
		"AmbienceController",
		"StepsController",
		"WorldSoundController",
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
