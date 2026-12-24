-- CollectionService tags. Code finds map objects by these, never by name or path,
-- so the map can be rearranged in Studio without breaking scripts.
return table.freeze({
	-- Used now
	LobbySpawn = "LobbySpawn",
	ShiftSpawn = "ShiftSpawn",
	Interactable = "Interactable",
	Door = "Door",

	-- Placed in the map now, used from Phase 2
	CustomerSpawn = "CustomerSpawn",
	Waypoint = "Waypoint",
	QueueSlot = "QueueSlot",
	Register = "Register",
	Shelf = "Shelf",
	FuelPump = "FuelPump",
	VehicleNode = "VehicleNode",
	Generator = "Generator",

	-- Placed in the map now, used from Phase 3
	CCTVCamera = "CCTVCamera",
	SecurityConsole = "SecurityConsole",
	Handbook = "Handbook",
	HidingSpot = "HidingSpot",
})
