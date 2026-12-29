# QA report: PC, tablet and phone

What was tested, what was found and fixed, and what is still open.

> **Nothing here ran in Roblox Studio or on a real device.** The tests run the real place file, with all its scripts, in a program of mine that behaves like Roblox: players join, press, walk and leave. It cannot measure frames per second, heat, battery, real touch or how Roblox draws. Those need you: see the [checklist](UI_TESTING.md#4-what-only-a-real-device-can-tell).

## Results

| Area | Tested | Result |
|---|---|---|
| Whole suite | All systems, in 126 parts | 773 passed, 0 failed |
| Whole nights | 12 nights played to the end by 1, 2, 3 and 4 robots | No errors. Grade S eight times, A four times |
| Screens | 30 screens on 8 devices: 3 phones, tablet, laptop, monitor, small window, console with a gamepad | 0 faults |
| More screen sizes | 29 of them on 11 more sizes, from a 4-inch phone to a wide monitor | 0 faults on 10. The 4-inch phone is too small: see below |
| Touch | What lies under the jump button, and what catches the thumb that walks | 0 faults after two fixes |
| Doing everything wrong | 12 evenings of 7 minutes, two shifts each, with the new keys for running, crouching and light: four players press any button, use anything, turn their phones, leave and return, with up to 0.4 s delay. 27 more evenings before the first-person work | No error, nobody stuck, nothing left behind |
| Memory | 1, 3 and 5 nights in a row with four players | 40 MB each time, for the server and four players together. It does not grow. Before the first-person work it was 37 |
| Leftovers | 7 nights in a row | Same number of connections (3,925) and of running threads (27) after each |
| Collisions | 203 solid parts, walking and jumping from every spawn, 125,000 spots | Nobody gets off the map, onto the roof, out of the lobby or stuck |
| First person | Camera, walls, arms, doors, box, pages, flashlight, moving, breath, mouse, keys: 29 tests | 0 failed |
| Deliberate breaks | 75 faults put in on purpose, to test the tests. 25 of them in the atmosphere work | 74 noticed. The last one changes nothing that a player can see. Four were missed at first, so the tests got stricter |

## Found and fixed

| Fault | Where | Now |
|---|---|---|
| **The arrow to the next night was covered by the Options button.** It was already so in the last version you got | Every device | The panel stands beside the buttons |
| The crew list in the lobby caught the thumb on up to 61% of the area where walking starts. A thumb that landed there did not walk | Small phones most | Touches go through it |
| The level bar reached under the jump button | Phones | Moved clear of it |
| Parts of screens were cut off on low screens | Screens lower than 360 pixels | Everything gets a little smaller there |
| The chat covered other things | Small windows on a computer | It adapts its width, and goes to the top |
| The register made new buttons for each customer | All | The same few are used again |

Why the covered arrow was missed before: the check left out buttons that are switched off, and the arrow is off until a second night is open. It now counts them.

### In the first-person work

| Fault | Where | Now |
|---|---|---|
| Who joined during a shift never saw the whole crew list | All | They get the same 15 seconds as the others |
| Nothing told players about the new keys | Computer, gamepad | Hints at the first shift, and a page in the Handbook |
| The hand covered the page it held | All | It holds the page by a corner |
| The box floated in front of a player with no hands on it in view | All | A hand on each side |
| Flashlights wrote the same values again in every frame | All | Only what changed: a fifth less work with four of them on |

### In the atmosphere work

| Fault | Where | Now |
|---|---|---|
| Nearly half of the picture on the open road was pure black | All | The ground can be made out: see [the numbers](ATMOSPHERE.md#the-night) |
| A chase of a minute was loud enough to crackle | All | The background steps back, and the peak stays below the limit |
| A quiet scare could happen behind an open window, seen by nobody | All | An open window counts as busy |
| The Test menu no longer fitted a phone | Studio only | Four columns |

### In the final check

| Fault | Where | Now |
|---|---|---|
| The fifth call-out lay partly under the jump button | Phones | The list stands further left |
| The fifth reason to report was cut off | The lowest phones | The reasons stand closer together |
| Nothing said when a setting for publishing was forgotten | Studio | The Output window lists it. See [PUBLISH.md](PUBLISH.md) |

### After the first evening in Studio

These were found by a person, not by my tests. **The tests ran the game but nobody looked at it on a real screen.**

| Fault | Where | Now |
|---|---|---|
| Customers walked in jerks | All, worse on a slow connection | Each device draws the walk by itself: [ANIMATION.md](ANIMATION.md#walking-once-more) |
| Doors swung through whoever opened them, and the entrance doors flickered inside the wall | All | They swing away, and slide in front of the wall |
| The Attendant was a Roblox avatar with a cap | All | A modelled person |
| Too bright to be afraid | All | [LIGHTING.md](LIGHTING.md#darker-after-the-first-evening-in-studio) |
| The name of the station was too small to read | All | Larger, and a second one on the canopy |
| No fright on the first nights | All | [Jumpscares](ATMOSPHERE.md#jumpscares) from Night 1 |
| Found on the way: the dark inside every mouth lay behind the nose, so people who talked had a see-through mouth | All 21 people | In place |
| Found on the way: **the Attendant saw a player and then paced on the spot.** Each new plan sent him back to the point he had just passed. In 12 hunts he caught 6 players who only stood there. Now he comes to everybody he notices, in 3 to 8 seconds, and caught 23 of 24 | All, since Phase 3 | The way begins with the farthest point that can be reached in a straight line. Creatures and ghosts use the same |
| Found on the way: customers slipped half a stud at some corners | All | Evened out |
| Found on the way: the customer who slides moved their legs once, after two studs | All | They never move them |
| Found on the way: a regular who got up faced the wrong way for one frame | All | They keep looking where they looked |

## Speed

Work that changed nothing is gone:

| Written to objects per second, by all four players | Before | Now |
|---|---|---|
| Crew list and goals | 668 | 80 |
| Danger screen, while there is no danger | 140 | 0 |
| Clock and messages | 52 | 34 |

Parked cars are no longer moved to the place where they already are.

The first-person work made each frame a little cheaper, not more expensive: the numbers are in [FIRST_PERSON.md](FIRST_PERSON.md#what-it-costs).

By far the most work on a player's device is the movement of bodies: about 80% of what my scripts did in each frame, measured before the first-person work. It is already limited to bodies within 95 studs and in front of the camera. If a phone struggles, look there first: lower `Near` and `Far` in `src/shared/Config/MotionConfig.luau`.

## What has to be drawn and loaded

| | Amount |
|---|---|
| Parts in the map | 1,542, all anchored. 569 of them are drawn or solid; the rest are unseen places for models and events |
| Lights | 34. At most 30 lit at once, and at most 4 with shadows. Flashlights add up to 5, for four players |
| Detailed props, when imported | 1097 meshes of 159 different models, 279,000 triangles in all. 91,000 of them are the forest around the station; phones leave out some of it |
| Their pictures | 136, nearly all 1024 × 1024 |
| Sounds | 100 files, 7.4 MB |
| Place file | 0.5 MB, without props and sounds |

- **Only what is near is loaded.** Roblox's streaming is on, and the game waits for the parts it needs. The map itself can arrive after the scripts have started: in Studio this once stopped the whole game, because the jumpscares asked for it at once ("Map is not a valid member of Workspace"). Client code looks for walls and floors through `src/client/Walls.luau` only, and a test now starts a player without a map.
- **The loading screen needs no picture**, and a quick connection waits less than 3 seconds. Sounds load in the background.
- **The pictures of the props are the largest item**: about 180 MB if Roblox kept all of them at full size. That is my estimate. Roblox lowers them by itself on weak devices.

## Still open

| Limit | What it means |
|---|---|
| Never run in Studio or on a device | Frame rate, memory on a phone, real touch and the look of text are unknown |
| 4-inch phones (568 × 320) | Everything works and is on the screen, but text is 10.7 pixels high instead of 12, buttons are 40 pixels instead of 44, and the lowest call-out button lies partly under the jump button |
| How it feels | Whether the movement of the view is pleasant, and how bright the flashlight is, only a person can tell |
| The register on a small phone | Its panel covers up to 40% of the area where the thumb starts to walk. The rest is free, and there is a Leave button |
| Collision test | It does not try running jumps over gaps |
| Only four players at once were tested | That is the most the game allows |
| Simple blocks | Until the twelve prop files are saved in this folder |
| Voices of customers never heard | The tests use an imitation of Roblox's service. How the voices sound, how fast they arrive and whether they work in Studio is unknown. Without them the speech bubbles work as before. In busy nights about 79% of the lines close to a player are spoken, because Roblox makes only so many new lines a minute |

## Run it yourself

```
rojo build -o build/LastStop.rbxl
lune run tests/all                            # everything
lune run tests/monkey                         # four evenings of doing everything wrong
EVENINGS="20 26" lune run tests/monkey        # other evenings
lune run tools/ui/audit More "" brief         # the 11 other screen sizes
lune run tests/map                            # also where players can get to
```
