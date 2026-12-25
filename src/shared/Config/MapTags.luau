-- CollectionService tags. Code finds map objects by these, never by name or path,
-- so the map can be rearranged in Studio without breaking scripts.
return table.freeze({
	-- In use
	LobbySpawn = "LobbySpawn",
	ShiftSpawn = "ShiftSpawn",
	Interactable = "Interactable",
	Door = "Door",
	AutoDoor = "AutoDoor", -- slides open for anyone nearby; visual only
	FlickerLight = "FlickerLight", -- a faulty light; needs a FlickerId from 1 to 8, each used once
	Boundary = "Boundary", -- keeps players in; customers walk through
	SupplyCrate = "SupplyCrate",
	CustomerSpawn = "CustomerSpawn",
	Waypoint = "Waypoint",
	QueueSlot = "QueueSlot",
	Register = "Register",
	Shelf = "Shelf",
	FuelPump = "FuelPump",
	VehicleNode = "VehicleNode",
	Generator = "Generator",
	PowerLight = "PowerLight", -- a part whose lights and lit signs go out in a blackout
	EmergencyLight = "EmergencyLight", -- a part whose light comes on in a blackout
	RearDoor = "RearDoor", -- the door that can open by itself
	SecurityConsole = "SecurityConsole",
	CCTVCamera = "CCTVCamera",
	Handbook = "Handbook",
	HidingSpot = "HidingSpot",
	PageSpot = "PageSpot", -- where a page may lie, as the part is turned; Area is "Store", "Back" or "Outside"
	HuntNode = "HuntNode", -- somewhere the Attendant can walk to; links are worked out by the game
	Prop = "Prop", -- drawn as a detailed prop; see Controllers/PropController
	PropCover = "PropCover", -- hidden once the prop named in its CoveredBy attribute is there
	TitleShot = "TitleShot", -- a camera shot for the title screen; see Controllers/TitleScreenController
	ResidentSpot = "ResidentSpot", -- where one of the regulars is; Who, To, Seat. See ResidentConfig
	CoffeeMachine = "CoffeeMachine",
	PieStand = "PieStand",
	CoffeeSeat = "CoffeeSeat", -- where a guest's things go; Stool is where they sit, Seat how high. See CoffeeConfig
	GhostSpot = "GhostSpot", -- where a ghost can stand; Who says which. See GhostConfig
	CreatureSpot = "CreatureSpot", -- where a creature goes; Who says which. See server/Creatures
	Payphone = "Payphone", -- a telephone that can ring and be answered. Rings is true while it does
	LightZone = "LightZone", -- a box; Place says which look in LookConfig it has inside
	AirZone = "AirZone", -- a box; Effect ("Mist" or "Dust") says what drifts there; see EffectConfig
	LampBeam = "LampBeam", -- a lamp with light in the air under it: BeamLength, BeamWidth, Moths
	PlaceShadow = "PlaceShadow", -- a lamp that casts shadows in some places: Shadow<Place> is its turn, 1 first
	Roof = "Roof", -- keeps the rain out. It drips from its edges, unless Drips is false
	Wet = "Wet", -- ground that gets dark and shines when it rains
	Puddle = "Puddle", -- a flat disc that grows with the rain
	Mirror = "Mirror", -- shows in the wet ground, MirrorWidth studs wide; lamps with a LampBeam do anyway
	Window = "Window", -- a pane that rain runs down
	Highway = "Highway", -- the deck of the new highway, along X, that cars pass on far away
	UneaseSpot = "UneaseSpot", -- where a quiet scare can happen: Kind says which; see Controllers/UneaseController
	Scene = "Scene", -- tells a bit of the story and changes with the nights; see Controllers/SceneController
	HuntSpawn = "HuntSpawn", -- where the Attendant first appears; must also be a HuntNode
})
