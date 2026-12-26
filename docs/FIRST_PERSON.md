# First person

How the game feels through the player's own eyes: the camera, the arms, moving, the flashlight, what is on the screen, and what can be heard. The numbers are in `EyeConfig`, `MoveConfig`, `DoorConfig` and `FlashlightConfig`.

> **None of this ran in Roblox Studio or on a real device yet.** The tests run the real place file in a program of mine that behaves like Roblox, and the pictures and the film are drawn from it with simple blocks. How it *feels* in the hand only you can tell: see the [checklist](#studio-checklist).

## What was wrong

| Before | Now |
|---|---|
| Players could zoom out to third person | First person only. No key, wheel or script changes that, and the camera always comes back after the monitors and hiding places |
| The view glided along like a camera on rails | Each step, start, stop, landing and breath moves it a little |
| No arms. A box floated in front of the player | The own body, with arms that do what the player does |
| One speed | Walk, sprint and crouch, with breath |
| No light of your own | A flashlight for everybody |
| Doors turned in small jerks, sent by the server | Each device swings them smoothly |
| Hiding, falling and getting up were cuts | The eyes move there |
| A page, a box, stock on a shelf: there or not there | They come to the hand, are lifted, slide in |
| A wide clock, a crew list that was always open, prompts that hung in the world | A narrow bar, small buttons, one fixed place for prompts |
| Every room sounded the same | Each room has its own echo |

## Controls

| | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Sprint | Shift | Left stick pressed | Round button |
| Crouch | Ctrl | B | Round button |
| Flashlight | F | D-pad up | Round button |
| Use, second button | E, **R** | X, Y | Tap |
| Let the mouse go | Tab | | |
| Call out | Q, then 1 to 4 | | Dock button |

**Reporting a customer moved from F to R**, because F is the flashlight in nearly every game of this kind.

The lower corner shows the keys at the beginning of the first shift. Each goes when it was used once. The Handbook has them under *Getting around*.

## The camera

One script moves the camera: `EyeController`. Everything else asks it. So two systems can never pull at it at the same time.

1. Before Roblox reads where the player looks, whatever was added in the last frame is taken off again. So nothing adds up, and the view never drifts.
2. Roblox turns the camera with the mouse, the thumb or the stick, as always. **Nothing here ever turns the view for the player.**
3. Then `Logic/EyeMotion` adds the small movements.

| | Up and down | Tilt |
|---|---|---|
| A step while walking | 0.045 studs | 0.2° |
| Sprinting | 0.075 studs | 0.3° |
| Crouching | 0.03 studs | 0.1° |
| Breathing | 0.012 studs | 0.1° |
| Out of breath | 0.035 studs | 0.4° |
| It has seen you | | 1°, and the view gets 5° narrower for a moment |
| A blackout, a crash | | 1° |
| It has caught you | | 3°, once |

While sprinting, the view is 4° wider.

**No constant shaking.** A reaction comes once, is over in about a second, and the view ends where it was. Only his heavy steps close by are felt one by one, 0.16° each. The seen, caught and chased ones are felt only by the player they happen to.

**Walls.** The eyes stay 0.72 studs away from anything solid and move back if they must. That is far enough that no corner of the picture can cut into a wall, also with the widest view.

## The body

The hands are the player's own avatar's, moved by the same `Logic/Figure` as everybody else's, so they always match what the others see.

- Arms come in from the sides and from below. A test measures every corner of them: nothing ever comes closer to the middle of the view than 30% of the way to its lower edge.
- Hands do things at the moment they happen: they push the door and stay on it, turn the crank, scan, lift the box, hold the page by its corner.
- Looking down shows the chest and the legs, walking with the steps you hear.
- Very thick block arms are drawn slimmer, for their owner only. Their hair, hats and backpacks are hidden for them too, or they would hang in front of the eyes.

## Moving

| | Speed | |
|---|---|---|
| Walk | 14 | As before |
| Sprint | 18 | 7 seconds of breath, 9 to get it all back. Not with a box |
| Crouch | 7 | The eyes go down 1.2 studs, and a counter or a car hides you from the Attendant |

The Attendant runs at 12.5, so **nobody is ever caught because they ran out of breath**.

**The server decides.** A device only says which pace it wants, by number. The server checks whether that player may, counts their breath itself, and sets the speed. The device starts a moment earlier, so it feels quick, and gives in if the server says no. Holding or pressing once is an option.

## The flashlight

- Two beams: a bright one of 44° that reaches 50 studs, and a dim ring of 100°.
- It follows the eyes with a little delay, never more than 9°, and points at what the player looks at.
- Walls close by get less light, so they are never white.
- It glows up in 0.14 and down in 0.2 seconds, and the switch waits 0.4. So it can never flash, not even when somebody hammers on the key.
- With a box in both arms it is clipped to the chest.
- **A closed hand holds it:** four fingers around the handle, the thumb behind the button, a wrist that goes on into the arm. The hand of an avatar is one flat block that cannot close, and the flashlight used to stick to it. So while somebody holds one, that block is not drawn, and `Motion/Fist` draws a hand in the same colour, for yourself and for everybody who looks at you. It is made of 40 small round pieces that touch nothing and throw no shadow.
- **Shadows:** only your own light casts them, and one lamp of the station gives up its own for that. There are never more than four at once, as before.

**There is no battery, on purpose.** You called it optional. A light that dies during a blackout would leave the player who needs it most with nothing to do. No place needs the flashlight: `tests/light.luau` still makes sure that everything that matters can be seen without it.

## Things that move

| | |
|---|---|
| Doors | The lever goes down first, then they swing in about half a second and a little past the end. The hand stays on them. Not solid while they move, so they push nobody |
| Generator | The crank turns with the hand, and a switch goes from OFF to RUN |
| Box | Is lifted from the crate |
| Shelves | Items slide in one after another |
| Pages | Come to the hand, and are read there |
| Hiding places | The eyes go in and out, and the dark edges slide in |

**There are no keys in this game**, so there is no key animation. Doors have no locks. If you want locked doors, that is a new rule for the game, and I would ask you first.

## On the screen

| | Before | Now |
|---|---|---|
| Clock, reputation, money | One wide panel with captions | A bar of 336 × 40. Its words come only with news |
| Handbook, Crew, Call out, Options | Four large buttons with names | Small ones with pictures during a shift |
| Crew list | Always open on a computer | All of it for 15 seconds, then only what is urgent. Nothing on a phone, only a number |
| Prompts | Hung in the world, at any place and size | Always at the same place under the middle, with a ring at the thing itself |
| Middle of the view | | A small dot |
| Breath | | A thin line, only while it is not full |

With no message showing, the interface covers less than 5% of a monitor, 9% of a tablet and 16% of a small phone, and nothing in the middle.

**The mouse** turns the view while you work, and is free where there is something to click: windows, the register, the monitors, hiding places, the lobby. There, the right button still turns the view.

## What is heard

- **Echo.** The store, the backroom, the storage room and the outside answer differently.
- **Your own steps** follow the feet you see. Sprinting is louder, crouching nearly silent.
- **Breath** when it runs short, or after a chase. A gasp when you are seen. Cloth when you crouch and stand up.
- As before, nothing is told by sound alone, and nothing gives an impostor away.

## Comfort

| Option | |
|---|---|
| *Camera motion* | Full, Less, Off. Off means that nothing moves the view but the player |
| *View width* | Narrow 60°, Normal 70°, Wide 80°, measured up and down |
| *Run and crouch keys* | Hold, or press once |

Whoever has **Reduced Motion** switched on in Roblox gets *Off* by itself, and pages, hiding places and shelves change at once instead of moving.

## What it costs

Measured in my test program, for four players on a busy night. Only good for comparing.

| | Before | Now | All four with a flashlight on |
|---|---|---|---|
| Work of my scripts in each frame | 4.9 ms | 4.5 ms | 4.9 ms |
| Written to objects per second | 12,100 | 10,500 | 11,000 |

It got cheaper because joints that do not move are no longer written again.

## Studio checklist

Use a small shift first: open the place, press Play, press **Ready**.

1. [ ] Turn the mouse wheel. Nothing happens: you stay in first person.
2. [ ] Walk for a minute, then sprint with Shift. Is the movement of the view pleasant? If it is too much: *Options*, *Camera motion*, **Less**. **Tell me which one you like.**
3. [ ] Look down while you walk. You see your legs. Is anything of your body in front of your eyes when you look straight ahead?
4. [ ] Hold Ctrl behind the counter.
5. [ ] Press **F** in the storage room. Look down at your hand: do the fingers go around the flashlight, and is it the colour of your avatar? Look at a teammate's too. Turn quickly. Go close to a wall. **Take a screenshot for me:** in Studio I cannot see how bright it really is.
6. [ ] Open and close a door. Does your hand meet it?
7. [ ] Take a box. Can you see where you are going? Put things on a shelf.
8. [ ] Test menu, `Event:Blackout`. Turn the crank of the generator.
9. [ ] Hide in the locker, and come out again.
10. [ ] Stand with your face against walls, shelves and doors. Can you see through one? **Tell me where.**
11. [ ] Press Tab and click on a small button at the top right. Press Tab again.
12. [ ] Device emulator, a phone: run, crouch and light with the round buttons, and jump. Do your thumbs cover anything important?
13. [ ] With a gamepad, if you have one: left stick pressed, B, D-pad up.

**Before you publish:** Roblox asks for a description of the content. For a game that is locked to first person, its question about how close violence is seen is answered with *Often and close up*. That can change the age rating.

## Not done

| | Why |
|---|---|
| Fingers, for everything but the flashlight | Avatars have hands without fingers. They cannot close around things. The flashlight has a hand of its own, see [above](#the-flashlight) |
| Gloves and other things worn on the left hand | They are not on the hand that holds the flashlight |
| The nozzle at the pumps | It stays where it is. The hand does something at the pump, but does not hold the nozzle |
| A moving picture between the player and the monitors | It is a cut, like changing a channel |
| Arms on a very unusual avatar | Hidden if the avatar has not the usual 15 parts |

## Changing it

| Too… | Change |
|---|---|
| much movement when walking | `Comfort.Walk` in `EyeConfig` |
| little or much light | `Own` in `FlashlightConfig`, `Brightness` |
| fast or slow | `Speeds` in `MoveConfig`. Keep Walk above 12.5, or nobody gets away from the Attendant |
| short of breath | `SprintSeconds` in `MoveConfig` |

## Checking it

```
rojo build -o build/LastStop.rbxl
lune run tests/firstperson               # everything on this page
lune run tools/motion/eyes               # lists the scenes that can be filmed
lune run tools/motion/eyes film.json Light Door
node tools/motion/look.js film.json out THREE 0-3/9 640 360 dark     # draws them. THREE is the folder of three.js
```
