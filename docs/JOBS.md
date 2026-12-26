# The four jobs, and the uniforms

Everybody in the crew has a job and wears its uniform. **Nobody is locked into one.** Everyone can do everything, always.

| Job | Uniform | Quicker at | Coins for |
|---|---|---|---|
| Clerk | Red vest, name of the station on the back | The register, supplies, shelves | A customer 0.5, a right report 1, an item on a shelf 0.1 |
| Coffee counter | Linen apron | Coffee machine, pie, stools | A guest served 1.5 |
| Motel desk | Dark waistcoat with a watch chain | Desk, keys, rooms, linen | A guest with a room 1.5 |
| Mechanic | Blue overalls | Pumps, broken cars, parts, generator | A full tank 0.5, a repaired car 2, the power back on 1 |

## Choosing one

In the lobby, press **Your job** above the ready button. The window shows all four and who has which. Several players can have the same one. The choice is saved and counts next time.

Whoever has not chosen gets one that nobody has: first clerk, then mechanic, coffee counter, motel desk. You can change it between nights, not during one.

Coffee starts on Night 2, broken cars too, and the motel on Night 3. Before that, the window says so. You can still wear the uniform.

## What your own job changes

- **You hold the button 0.6 times as long** for everything that belongs to it. What needs only a tap stays a tap.
- **It comes first on your to-do list.** Trouble for everybody, like a power cut, still comes before it.
- **A small bonus:** at most 12 coins for a full night, for what you did in your own job. A goal is worth 15, so nobody has a reason to stay in their place while the others need help. The results say when you got one.
- A call that was right pays the same whether it was obvious or not, and nothing on the screen changes during the shift. The bonus does not tell you what a customer was.

## The uniforms

**You keep your own avatar.** Its face, hair, arms, shoes and everything else stay. The uniform is hung over the chest, the hips and, for two of them, the legs, and is stretched to the size of your body.

You see it on everybody in the lobby and during the shift, and on yourself when you look down.

- They come with `LastStopWork.fbx`. Until you import it, everybody wears a plain version made of blocks in the same colours.
- **Thick clothes can stick out:** a puffy jacket, a big coat, a cape or wings from the avatar shop. I cannot test every item there. The uniform lies about 0.06 studs above the body.
- An old R6 avatar, with six body parts, gets no uniform, and does not see its own arms either. Check once in Studio that *Game Settings > Avatar* says **R15**.

## How it is built

| File | What |
|---|---|
| `src/shared/Config/JobConfig.luau` | The four jobs, what they are quicker at, the bonus. **Change numbers here** |
| `src/shared/Config/UniformConfig.luau` | Which piece hangs on which limb, and the plain version |
| `src/shared/Logic/Trades.luau` | The rules, without Roblox, so that tests can run them |
| `src/server/Services/JobService.luau` | Who has which job, and saving it |
| `src/client/Controllers/JobController.luau` | The window in the lobby |
| `src/client/Controllers/UniformController.luau` | Dresses everybody, on each device by itself |

The server knows each player's job as the attribute `Trade` and decides alone about the bonus. A device can only ask for one of the four, only in the lobby, and only for its own player.

**One thing is up to the device:** how long a button is held. Roblox measures that on the player's side for every prompt in every game, so a cheater could always press faster. They still cannot do anything from too far away, twice, or without what is needed.

## Studio checklist

- [ ] Import `LastStopWork.fbx` ([PROPS.md](PROPS.md)). The Output window says `[Props] LastStopWork: 13 of 13 in use`.
- [ ] Lobby: choose each job. Does the uniform change, and does it fit **your** avatar from the front, the side and behind?
- [ ] Walk, crouch, fall down and get up in it. Does anything stick out?
- [ ] Two players with different bodies, one of them tall or wide.
- [ ] As a mechanic, hold the button at the generator. It should take clearly less long than as a clerk. **This is the one thing here I could only simulate.**
- [ ] Leave, come back: you still have your job.
- [ ] On a phone: the window can be scrolled to the fourth job. On a computer all four fit.

## Known limits

- **Nothing of this has been seen in Roblox Studio by me.** The pictures were drawn in Blender on a plain avatar of the standard size.
- The register has only taps, so a clerk is quicker at supplies and shelves, not at scanning.
