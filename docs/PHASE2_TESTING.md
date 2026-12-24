# Phase 2: Studio test checklist

**Approved.** Kept for reference.

Keep the **Output** window open. Any red text, or an orange line starting with `[Customer]`, `[Rig]` or `[CustomerService]`, is worth copying to me.
Test shifts last 5 minutes in Studio. For a full 18-minute shift, set the Workspace attribute `TestShiftSeconds` to 0.

## Customers

- [ ] Customers walk in from the road, and the entrance doors slide open for them.
- [ ] They look like proper Roblox characters, and their legs move when they walk.
- [ ] They go to shelves, queue in a line, and shuffle forward.
- [ ] Nobody gets stuck. Output shows no `Stuck` messages.
- [ ] Speech bubbles are readable. The patience bar shrinks while they wait.
- [ ] Ignore one: they complain, walk out, and reputation drops by 8.

## Register

- [ ] From behind the counter, "Work the register" opens the panel.
- [ ] Tap every item, then take a card or choose the right change.
- [ ] Choose the wrong change once: the customer complains and you can try again.
- [ ] Walk away: the panel closes by itself.

## Shelves

- [ ] Items disappear from shelves and refrigerators as customers take them.
- [ ] Take a box from the crate in the storage room. You can see yourself carrying it.
- [ ] Refill a shelf. The box count at the top of the screen goes down.

## Fuel

- [ ] Cars drive in smoothly, stop beside a pump, and drive off again.
- [ ] Start the pump, watch the counter, and take payment when it stops.
- [ ] You can serve someone inside while a pump is running.

## Results

- [ ] The numbers match what happened in the shift.
- [ ] Do nothing for a full-length shift: it fails after about 5 minutes.

## Look (lighting and materials pass)

- [ ] Floors, walls and asphalt show texture, not flat colour. If they look flat, select **MaterialService** in Explorer and tick **Use2022Materials**. Opening the `.rbxl` file sets it; syncing into your own place with Rojo may not.
- [ ] **Lighting > LightingStyle** says Realistic. Pumps and cars cast shadows under the canopy.
- [ ] You can still find your way in the darkest spots: behind the store and at the edges of the lot.
- [ ] Fog thickens towards 3 AM, and the last hour turns warm.
- [ ] Four faulty lights dip now and then, never two together: refrigerator aisle, backroom, canopy, west lamp post.
- [ ] Puddles on the lot and oil stains by the pumps lie flat and do not shimmer.
- [ ] Phone emulator and a real phone: still smooth, and not too dark.

Too dark or too bright overall? Change `ExposureCompensation` in all five entries of `src/shared/Config/MoodConfig.luau`. The light was redone since: see [LIGHTING.md](LIGHTING.md) for the newer checklist.

## Two players, and phone emulator

- [ ] One player works the register, the other runs pumps and shelves.
- [ ] If both try the register, the second is told who is using it.
- [ ] On a small phone, the register panel is easy to tap and does not cover the clock.

## Tell me how it feels

- Too busy, too quiet, or right, for one player?
- Is anything boring after three shifts?
- Is it clear what to do next without being told?
