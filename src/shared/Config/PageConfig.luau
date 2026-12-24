--[[
	The pages players find during the story nights, in the order the lobby lists them.

	Id     saved with the player's progress, so never change or reuse one
	Night  the night it can be found on
	Area   which kind of spot it is left at: the Area of a map part tagged PageSpot
	Look   the detailed prop: PageNews, PageNote, PageForm, PageCard, PageBlank or PagePhoto
	Lines  short enough to read while scared
]]
return table.freeze({
	{
		Id = "JobAd",
		Night = 1,
		Area = "Back",
		Look = "News",
		Title = "A job ad",
		Lines = {
			"NIGHT CLERK WANTED. Last Stop, Highway 9. Midnight to six. Good pay, quiet work.",
			"We have had trouble keeping people.",
			"Someone has circled it in red pen. The newspaper is from 9 October 1989.",
		},
	},
	{
		Id = "InsideCover",
		Night = 1,
		Area = "Store",
		Look = "Note",
		Title = "Torn from the Handbook",
		Lines = {
			"I wrote these rules down so that you do not have to learn them the way I did.",
			"There were two at first. There are more now.",
			"Keep the counter. Someone always has to keep the counter.",
			"W. H.",
		},
	},
	{
		Id = "ShiftNotes",
		Night = 2,
		Area = "Back",
		Look = "Form",
		Title = "Shift notes",
		Lines = {
			"1:15  Shelf fell over. Nobody near it.",
			"2:40  Rear exit open again. Dana locked it.",
			"3:05  Man in a red uniform by the dumpster. Dana says ours were never red.",
			"3:20  He is at the back door. He is not trying to get in, he is",
		},
	},
	{
		Id = "DeliverySlip",
		Night = 2,
		Area = "Store",
		Look = "Form",
		Title = "A delivery slip",
		Lines = {
			"NOT DELIVERED: 14 crates for Last Stop, Highway 9.",
			"Driver's note: drove the whole road twice. There is no station.",
			"The slip is from this week. The crates are in the storage room.",
		},
	},
	{
		Id = "TapeLog",
		Night = 3,
		Area = "Back",
		Look = "Form",
		Title = "The tape log",
		Lines = {
			"Crew 12: four nights. Crew 13: six nights. Crew 14: one night. Crew 15: four nights.",
			"Crew 16: that is you.",
			"Every line is in the same handwriting, in the same red pen.",
		},
	},
	{
		Id = "CameraNote",
		Night = 3,
		Area = "Back",
		Look = "Note",
		Title = "A note from a monitor",
		Lines = {
			"If you see yourself on camera four, do not wave.",
			"It is learning to wave back.",
		},
	},
	{
		Id = "Letter",
		Night = 3,
		Area = "Outside",
		Look = "Note",
		Title = "A letter, never sent",
		Lines = {
			"I have watched every crew that came here.",
			"I count you in at midnight and I count you out at six.",
			"I like it best when the numbers match.",
		},
	},
	{
		Id = "RoadNotice",
		Night = 4,
		Area = "Outside",
		Look = "News",
		Title = "A road notice",
		Lines = {
			"HIGHWAY 9 IS CLOSED FROM 1 NOVEMBER 1989. Use the new road, 11 miles north.",
			"The old road will not be lit, signed or repaired.",
			"There is nothing here to stop for.",
		},
	},
	{
		Id = "TimeCard",
		Night = 4,
		Area = "Back",
		Look = "Card",
		Title = "An old time card",
		Lines = {
			"WALTER HALE, night clerk.",
			"IN: 12:00 AM, 3 November 1989.",
			"OUT: nothing was ever printed here.",
		},
	},
	{
		Id = "Postcard",
		Night = 4,
		Area = "Store",
		Look = "Photo",
		Title = "A postcard",
		Lines = {
			"Dear Walt, we got home, and I still do not know how. We were lost for good, and then there was your light.",
			"You sold us coffee and pointed, and there was the road.",
			"Thank you for being open. 2 November 1989.",
		},
	},
	{
		Id = "Incident",
		Night = 5,
		Area = "Back",
		Look = "Form",
		Title = "An incident report",
		Lines = {
			"It caught me behind the pumps. I remember being carried. A cold sleeve. Someone humming.",
			"I woke up in the backroom with my jacket folded under my head. Injuries: none.",
			"Added below in red pen: None. Fifteen crews, and never any.",
		},
	},
	{
		Id = "RedPen",
		Night = 5,
		Area = "Outside",
		Look = "Note",
		Title = "A page in red pen",
		Lines = {
			"An empty counter is worse than a frightened clerk.",
			"If they hide, leave them be. If they run, bring them back.",
			"Whatever they think of me, get them inside.",
		},
	},
	{
		Id = "Photograph",
		Night = 5,
		Area = "Store",
		Look = "Photo",
		Title = "A photograph",
		Lines = {
			"Five people behind the counter. On the back: Crew 9. All four of us made it!",
			"You count again.",
			"The fifth wears a red uniform. Everyone smiles at the camera. He is watching the door for them.",
		},
	},
	{
		Id = "LastPage",
		Night = 6,
		Area = "Store",
		Look = "Note",
		Title = "The last page of the Handbook",
		Lines = {
			"5. A sale is permission. Whatever you serve may drive on, and the town is at the end of the road.",
			"People who are lost need it to get home. The others only want it.",
			"If one of them ever asks you not to, believe it.",
		},
	},
	{
		Id = "Newspaper",
		Night = 6,
		Area = "Back",
		Look = "News",
		Title = "The Hollow Creek Courier",
		Lines = {
			"4 November 1989. FAMILY OF FOUR 'NOT THEMSELVES'",
			"The Abbotts came home late on Friday, by the old highway. They have not turned around since.",
			"The sheriff asks everyone to stay indoors.",
		},
	},
	{
		Id = "Confession",
		Night = 6,
		Area = "Outside",
		Look = "Note",
		Title = "A confession",
		Lines = {
			"There were four of them, and it was late, and I was tired.",
			"They waited with their backs to me. I served them anyway. I was polite.",
			"That morning the clock would not take my card. It has not taken it since.",
			"Walter Hale",
		},
	},
	{
		Id = "Roster",
		Night = 7,
		Area = "Store",
		Look = "Form",
		Title = "Tonight's roster",
		Lines = {
			"Register: you. Cameras: you. The door: W. Hale, as always.",
			"Relief at 6 AM: W. Hale, if someone will let him.",
		},
	},
	{
		Id = "BlankCard",
		Night = 7,
		Area = "Back",
		Look = "Blank",
		Title = "A blank time card",
		Lines = {
			"OUT needs another clerk's hand. It always did.",
			"It is the one rule I never wrote down. There was nobody left to read it.",
		},
	},
})
