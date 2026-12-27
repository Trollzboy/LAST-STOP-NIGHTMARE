# Characters and movement

How everybody looks and moves, why, and how to change it. Nothing here changes the rules of the game: speeds, controls, reach and every decision of the server are as they were. `tests/motion.luau` plays the same night with and without this and compares every step.

**Not seen in Roblox Studio yet.** I judged the movement with pictures and clips that run the real code on simple block bodies. Real avatars have other shapes. The [checklist](#studio-checklist) at the end is what only you can do.

## What was wrong

| Found | Now |
|---|---|
| Every customer used the same standard walk, at a speed that did not fit, so feet slid over the floor | Steps follow the distance really walked. A foot that carries weight stays exactly where it is |
| Customers and the Attendant started, stopped and turned round in one frame | They lean into the first step, finish the last one, and turn with small steps |
| Waiting customers stood like statues | They breathe, shift their weight, look around, look at who serves them, and get impatient |
| Things vanished from shelves, and money appeared | They look, reach, hold what they took, put it on the counter, pay, and take it along |
| Customers were bare bodies in one colour with the same face | Six kinds of people with their own clothes, hair and faces that blink and talk |
| A teammate repairing the generator just stood there | You can see what everyone is doing |
| Being caught made a stiff body drop flat | They fall, and lie on the floor like a person |

## Who moves how

| | Walk | Waiting |
|---|---|---|
| **Trucker** | Heavy, wide feet, rolling shoulders | Hands on hips or belt, stretches |
| **Local** | In no hurry | Hands in pockets, arms crossed, yawns |
| **Traveler** | Quick and upright | Holds the straps of the backpack, looks at the time |
| **Earl** | Short steps, bent back, feet hardly leave the floor | Hands behind the back |
| **The stranger** | Arms hardly move | Hands clasped, very still, never blinks |
| **The Attendant** | Long steps, bent forward, arms that hang too far in front | Head on one side, and it never turns away from you |

Players keep the walk of their own avatar. On top of it they lean a little when they start, stop and turn, bend their knees when they land, look where their camera looks, and use their hands: both on a box, one on a pump, both on the generator, kneeling beside someone who is down. The four quick messages are gestures as well.

## Walking, once more

In Studio the walk looked broken. The reason: customers were pushed by Roblox's physics on the server, ten to twenty positions a second reached each player, and our leg movement was laid over bodies that jerked. My tests could not show it, because they have no slow connection between server and player.

Now nobody is pushed. The server decides the way and tells it piece by piece, with times (`Legs`, `Stroll`). Each device draws the walk from that by itself, in every frame (`Way`). Corners are rounded, speed goes up and down softly, and who changes their mind does so without stopping.

| Measured in 20 000 drawn frames of 10 customers, 14 000 of them walking | Result |
|---|---|
| Jumps | 0 |
| Speed that changes from one frame to the next | 0 |
| Fastest turn | 400 degrees a second, only for a moment in a corner |

The same holds for the guests of the motel, customers at the coffee counter and the Attendant. **Doors** swing away from whoever opens them, and the two entrance doors slide in front of the wall, not inside it.

## The clues still work

- **"Customers walk. Nobody slides across the floor."** An anomaly that slides never moves its legs, from the first moment you can see it. An ordinary customer never moves without stepping.
- **The one that faces away** never looks back over its shoulder.
- **The one that is wrong on camera** is black all over: clothes, face and what it holds.
- Clothes, faces and gestures are chosen in the same way for everybody, so they give nothing away.

## How it works

There are no uploaded animations. Everything is worked out on each player's own device, many times a second:

1. The server says a few simple things about a body: which kind of person, whether it walks, what it reaches for, what it has picked. Nothing on the server reads this back.
2. `Logic/Gait` decides where the feet go. `Logic/Limb` bends legs and arms so that they get there. `Logic/Figure` puts the rest of the body on top, with the numbers of that kind of person.
3. `client/Motion/Body` writes it to the joints, after Roblox has played its own animation.

If this ever stopped working, everyone would simply play the old standard animations, and the game would go on.

Roblox will [replace the joints of player bodies on 18 February 2027](https://devforum.roblox.com/t/action-required-avatar-joint-upgrade-on-february-18/5011479). This works with the old and the new kind, and the tests run both.

## Comfort

**Reduced Motion** on the player's device turns off the leaning and the knee bend of players. What moves the camera is in [FIRST_PERSON.md](FIRST_PERSON.md#the-camera).

**The own body** is worked out a little differently, because its owner looks out of it: the chest stays behind the eyes, and the hands work where the eyes can see them. Others do not see that. A pose can have its own places for this, `Eye` in `MotionConfig.Poses`.

## What it costs

- Bodies further than 95 studs away, or behind the camera, are not worked out at all.
- Each customer wears 27 to 51 small parts that nobody can bump into. With *Fog and dust* on **Fewer**, at least three in ten of them are left out, and everyone can still be recognised.
- The server sends less than 90 small changes for a whole customer visit.

Working out one walking body takes about 0.18 ms in my test program, on my computer. Roblox does this kind of math in another way, so its number will be different.

The real frame rate can only be measured on real devices.

## How to change it

| I want to… | Change |
|---|---|
| make a kind of person walk or wait differently | its entry under `Styles` in `src/shared/Config/MotionConfig.luau`. What it leaves out comes from `Base` |
| change a pose, such as reaching or a gesture | its entry under `Poses` in the same file |
| have less leaning for players | `LeanForward` and `LeanTurn` under `Player` in the same file |
| change clothes, hair or faces | `src/shared/Config/OutfitConfig.luau` |
| change what a product looks like in someone's hands | `src/shared/Config/GoodsConfig.luau` |
| make a kind of person taller, wider or less blocky | `Height`, `Width`, `Build` in `src/shared/Config/Customers.luau` |

After a change run `lune run tests/motion`. To look at a movement without Studio:

```
lune run tools/motion/film                       # lists the scenes
lune run tools/motion/film walk.json WalkEarl    # films one
node tools/motion/render.js walk.json out THREE side 0.4-2.4/16
```

`THREE` is the folder of the npm package `three` (`node_modules/three`). The last part means: 16 pictures between 0.4 and 2.4 seconds. The comment at the top of `render.js` explains the rest.

## Studio checklist

About 15 minutes. Open the new place file, keep **Output** open, and copy me any red text.

1. [ ] Start a shift and watch the first customer come in, from the side. Do the feet stay on the floor, not in it and not above it?
2. [ ] Stand in front of them at the counter. **Take a screenshot of the face.** Are the eyes, the hair and the clothes in the right place, and not inside the head or floating?
3. [ ] Watch one whole visit: look, reach, hold, put on the counter, pay, take along.
4. [ ] In the Test menu press `Tell:NoSteps`. The next customer slides in without moving their legs. Easy to see, compared with the others?
5. [ ] Press `Guest:Earl` and `Guest:Stranger`. **Take a screenshot of each.**
6. [ ] Run, stop and turn with your own character. It should feel like before, only smoother. Does the leaning disturb you?
7. [ ] Take a box, fill a shelf, repair the generator. Are your hands where they should be?
8. [ ] With two test players: send the four quick messages, and look at each other. (*Test* tab, *Clients and Servers*, 2 players.)
9. [ ] Press `Event:Attendant` and let him catch one of you. Does the fall look right? Do his cap and eyes fit?
10. [ ] Customers are less blocky now, and a little taller. Does anyone's head touch a door frame?
11. [ ] On a real phone: is it smooth with five or six customers in the store? If not, does *Fewer* help?
