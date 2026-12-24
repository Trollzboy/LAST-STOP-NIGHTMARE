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

	-- Placed in the map now, used from Phase 3
	Generator = "Generator",
	CCTVCamera = "CCTVCamera",
	SecurityConsole = "SecurityConsole",
	Handbook = "Handbook",
	HidingSpot = "HidingSpot",
})
