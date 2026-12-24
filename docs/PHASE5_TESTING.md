# Phase 5: Studio test checklist

Keep the **Output** window open. Copy me any red text, and any orange line that starts with a name in brackets, such as `[DataService]`.

**New since the campaign:** a new player starts at Night 1, which has only two rules and no events. For the tests below, open the **Test menu** in the lobby, press `Nights`, and choose *Endless night*: it has everything.

## Before you start: let Studio save

Without this everything works, but the lobby says *Your progress is not being saved* and it is gone when you press Stop.

1. Publish the place to Roblox as a **private** experience (File, Publish to Roblox).
2. In File, Experience Settings, Security, turn on **Enable Studio Access to API Services** and press Save.

Roblox advises against this setting on a game that is already public. Keep this private copy for testing.

Studio also saves to its own data store, called `ProgressStudio`, so testing never touches the progress of real players.

The **Test menu** (bottom right; bottom left on a phone) now also works in the lobby. Its **Coins** button gives you 1000 coins and 1000 XP.

## Saving

- [ ] Finish a shift. The results say what you earned, and the lobby shows the same coins.
- [ ] Press Stop, then Play. Your level and coins are still there.
- [ ] Buy something and press Stop at once. It is still bought next time.
- [ ] With 2 clients: close one window mid-shift. The results show *left* for that player, without pay.
- [ ] Turn the API setting off and play again. The lobby says it is not saving, and nothing else breaks.

## Upgrades

- [ ] Open *Upgrades* in the lobby. What you can buy is yellow. The rest shows its price or the level you need.
- [ ] *Bigger boxes*: a box from storage holds 18, then 24.
- [ ] *Emergency lights*: start `Blackout`. The red light is clearly brighter than without it. **Is it still scary?**
- [ ] *Generator*: a blackout ends by itself after 60, then 30 seconds.
- [ ] *Camera signal*: `CameraInterference` ends after 35, then 15 seconds.
- [ ] *Rear exit closer*: the rear exit shuts itself after 22, then 9 seconds.
- [ ] *Reinforced doors*: start `Attendant` and hide behind a closed door. It takes 5, then 8 seconds to get through.
- [ ] With 2 clients: one player owns an upgrade, and both have it in the shift.

## Achievements and screens

- [ ] *Achievements* in the lobby lists all 18, with your progress.
- [ ] A new one appears in the results, and only once.
- [ ] On the phone emulator: the lobby, both lists and the results fit, and the lists scroll with a finger.

## With a published test, if you can

- [ ] Leave, and join another server right away. Your progress is there within a few seconds.

## Tell me how it feels

- Is the first upgrade within reach after one or two nights? Is that too fast or too slow?
- Which upgrade did you want first? Is there one you would never buy?
- Does the game stay scary with everything bought?
