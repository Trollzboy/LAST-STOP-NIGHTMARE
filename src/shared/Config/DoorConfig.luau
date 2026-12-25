-- How doors swing. The server uses it to know how long they are not solid, every device to move them.
return table.freeze({
	Seconds = 0.62, -- not solid for this long, so a door never shoves or traps anyone
	LatchSeconds = 0.09, -- the lever goes down first
	Speed = 8.5,
	Settle = 0.35, -- how much it swings past the end when it opens: 0 not at all
})
