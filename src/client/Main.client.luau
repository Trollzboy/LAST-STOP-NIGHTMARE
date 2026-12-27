-- Client entry point.
local Client = script.Parent

require(Client.UI.Responsive).start()
require(Client.UI.Modal).start()
require(Client.UI.Dock).start()
require(Client.UI.Curtain).start()
require(Client.UI.Chat).start()
require(Client.UI.Cursor).start()
require(Client.ProgressView).start()
require(Client.Settings).start()
require(Client.Tasks).start() -- before what shows them
require(Client.Props).start() -- before anything that draws the world
require(Client.Place).start() -- before anything that looks or sounds different in another place
require(Client.Roofs).start()
require(Client.Weather).start() -- before anything that looks or sounds different in it
require(Client.Audio.Sounds).start() -- before anything that is heard
require(Client.Audio.Voices).start()
for _, name in
	{
		"EyeController", -- before anything that takes the camera, or shakes it
		"AtmosphereController",
		"TransitionController",
		"MarkController",
		"PromptController",
		"ReticleController",
		"KeyHintsController",
		"HudController",
		"NoticeController",
		"UpgradeController",
		"JobController",
		"RecordController",
		"PaperController",
		"PagesController",
		"LobbyController",
		"ResultsController",
		"NightTitleController",
		"EndingController",
		"RegisterController",
		"DoorController", -- before the props, which follow the doors
		"AutoDoorController", -- the same
		"CarryController",
		"PropController",
		"SceneController",
		"StockController",
		"PumpController",
		"MachineController",
		"CoffeeController",
		"MotelController",
		"RepairController",
		"UniformController",
		"CustomerController",
		"MoveController",
		"MotionController",
		"OwnBodyController",
		"FlashlightController",
		"TouchController",
		"VehicleController",
		"LightsController",
		"EffectsController",
		"RainController",
		"GroundController",
		"WindController",
		"ViewPoint",
		"SoundController",
		"AmbienceController",
		"StepsController",
		"BodySoundController",
		"WorldSoundController",
		"ResidentController",
		"GhostController",
		"CreatureController",
		"DangerController",
		"ScareController",
		"HidingController",
		"CameraController",
		"ReportController",
		"HandbookController",
		"CrewController",
		"CallOutController",
		"OptionsController",
		"BreathController",
		"HighwayController",
		"UneaseController",
		"HauntController",
		"DebugController",
		"TitleScreenController", -- last: it takes the loading screen away
	}
do
	require(Client.Controllers[name]).start()
end
