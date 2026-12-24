# Phase 1: Studio test checklist (approved)

Keep the **Output** window open. Any red text is a bug: please copy it to me.
Test shifts last 5 minutes in Studio, so 50 seconds is one in-game hour.

**Before publishing:** in Game Settings, set the maximum players per server to **4**. This cannot be set from code.

## Solo (press Play)

- [ ] You appear in the staff bunkhouse. Output says `LAST STOP: NIGHTMARE is running`.
- [ ] The Ready button starts a 5-second countdown. Pressing it again cancels.
- [ ] The time clock on the wall does the same.
- [ ] The screen fades and you are in the backroom. The clock reads 12:00 AM and counts up.
- [ ] Every door opens and closes, and you never get stuck in one.
- [ ] Walk everywhere: store, storage, security room, pumps, parking, rear lot. No gaps, no getting out.
- [ ] It feels like night, but you can always see where you are going.
- [ ] The sky brightens towards 6 AM.
- [ ] At 6 AM the results appear, then you return to the bunkhouse.
- [ ] Play three shifts in a row.
- [ ] Reset your character mid-shift: you come back in the backroom after about 5 seconds.

## Two players (Test tab, Local Server, 2 players)

- [ ] Both names are listed, and the shift waits for both.
- [ ] Both arrive at the station, not on top of each other.
- [ ] A door opened by one player is open for the other.
- [ ] Both clocks show the same time.
- [ ] Close one window mid-shift: the other keeps playing normally.

## Phone and tablet (Test tab, Device emulator)

- [ ] The Ready button is easy to press, and nothing overlaps the thumbstick or jump button.
- [ ] Doors and the time clock work by tapping the prompt.
- [ ] Try a small phone and a tablet, in landscape.

## Tell me how it feels

- Is the store too big, too small, or right?
- Too dark, too bright, or right?
- Is 14 a good walking speed? (Roblox's default is 16.)
