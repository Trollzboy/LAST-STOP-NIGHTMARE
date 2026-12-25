# The coffee counter

A job for a player. Guests sit down, say what they want, and somebody of the crew brews, carries and serves it.
Nobody has to sign up: whoever is free walks behind the counter.

## What a player does

1. **Brew a pot** at the machine. It takes 9 seconds and holds 5 cups.
2. **Pour a cup**, or **take a slice** of pie, or both. They go on a tray, which the player carries in both hands.
3. **Serve** at the stool of the guest. The prompt says what that guest still wants, and what is missing.

| | |
|---|---|
| Coffee | $1.75 |
| Pie | $3.50 |
| A guest who gives up | The same as at the register: -8 reputation |

- **Two players can share one order:** one brings the coffee, the other the pie.
- **Both hands are full:** nobody runs with a tray, and a box of stock and a tray do not go together. Taking one puts the other away.
- **No power, no coffee.** A pot that was brewing goes on when the light is back. What is in the pot can still be poured.
- The crew list shows **Coffee counter, 1 waiting**, and what a teammate with a tray is doing.
- Who served the most at the counter can be named **Keeper of the pot** after the shift.

## The guests

Truckers, locals and travelers, the same people as in the store. A guest comes **instead of** a shopper, so a night does not get busier.

Guests come from Night 2 on: Night 1 is for learning the register.

| Players | Guests in a full night of 18 minutes | At once | They wait |
|---|---|---|---|
| 1 | 2 to 4 | 1 | twice as long as at the register |
| 2 | 7 to 10 | 2 | 1.3 times |
| 3 | 15 or 16 | 3 | 1.1 times |
| 4 | 24 to 31 | 3 | as long as at the register |

Counted in eight full test nights, played by the test bot. All of them ended with grade A or S, and a crew of one still has 44 to 46 customers in all, like before. Alone, a player who ignores the counter loses little: two nights gave A and S. On nights when Tomasz or Mr. Briggs sit there, their stools stay theirs, also while they are in the store.

## Not everybody at the counter is a person

The rules of the Handbook count here too, and they are reported the same way: walk up and press the prompt.

- One that **faces away** sits with its back to the counter.
- One that **makes no steps** slides to the stool.
- One that **knows your name** says it while it waits. First everybody hears what it wants.
- One that **looks wrong on camera** does so on a stool as well.

Serve it, and it pays and thanks you like anybody. You hear what it was after the shift.

## Maren

Maren does not work there any more. She stands at the store window with her cup, and says so: "Evening, hon. The counter is yours now." Ask her about the counter, and she explains the job in two sentences.

## How it is built

| File | What |
|---|---|
| `src/shared/Config/CoffeeConfig.luau` | Prices, times, how often guests come. **Change numbers here** |
| `src/shared/Logic/CoffeeJob.luau` | The pot and the order, without Roblox, so that tests can run them |
| `src/server/Services/CoffeeService.luau` | The machine, the pie, trays, stools and pay. All decisions are made here |
| `src/server/Behaviours/Diner.luau` | What a guest does, from the road to the stool and back |
| `src/server/Customers/CoffeeThings.luau` | The cup, the slice and the tray as parts |
| `src/server/Hands.luau` | One thing in both hands: a box or a tray |
| `src/client/Controllers/CoffeeController.luau` | Steam and sound of the machine |
| `tools/patch-map-coffee.luau` | Puts the marks into the map. Only adds, and moves Maren. Safe to run again |

Devices send nothing but the press of a prompt. The server checks the distance, that a shift is on, that the player is up, what is on their tray and what the guest still wants. An order is paid once.

There is nothing new to import or upload: the cup is the mug you have imported already, and the sounds are made of ones you have uploaded.

## Studio checklist

Open the test menu during a shift. **Coffee:Next** brings a guest at once.

- [ ] Sit-down: the guest walks round the stool and sits on it, not in it or over it.
- [ ] Brew, pour, take a slice, serve. The cup and the slice stand on the counter, in front of the guest.
- [ ] They drink with the cup upright, and it meets their mouth roughly.
- [ ] The tray in your own hands: you see what is on it and also where you walk.
- [ ] Aim at the machine and at the stool beside it, right next to each other: the prompt changes with where you look.
- [ ] On a phone: all three prompts can be tapped, and the run button is gone while you carry the tray.
- [ ] Take a box from the crate while you hold a tray, and the other way round.
- [ ] Two players: one brings the coffee, one the pie.
- [ ] `Tell:FacesAway`, then `Coffee:Next`: it sits the wrong way round. Report it from behind the counter.
- [ ] `Event:Blackout` while a pot brews.
- [ ] The machine can be heard from the register, but is not in the way of voices.
- [ ] Alone: is the counter a nice change, or one thing too many?

## Known limits

- **Nothing of this has been seen in Roblox Studio by me.** The rules ran in a simulated engine, and pictures were drawn from it.
- The pot, the pie on the counter and the tray are plain shapes. The pie on the stand never gets smaller.
- The brewing and pouring sounds are other sounds of the game, slower or faster. Real ones would need an upload.
- Guests do not speak with each other or with the regulars beside them.
