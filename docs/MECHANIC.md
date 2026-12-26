# The mechanic

A job for a player. Now and then a car that stops at the pumps does not want fuel: something is broken. Somebody of the crew finds out what, gets the part from the bench in front of the store and fits it.

## What a player does

1. **A car rolls up and the driver says what happened.** The crew list says **Broken car, look at it**, and a mark hangs over the car.
2. **Look at it.** Now the list and the prompt say what it needs.
3. **Get the part** from the bench in front of the store, under the window beside the door.
4. **Fit it.** The driver pays and drives off.

| What is wrong | What you can see from afar | Part | Pay |
|---|---|---|---|
| The battery is dead | The headlights are weak | Battery | $55.00 |
| A flat tire | The car leans over one wheel | Wheel | $65.00 |
| No oil left | Smoke from under the hood | Oil | $35.00 |

- Whoever sees what is wrong can take the part along on the first walk. The car still has to be looked at.
- **A wrong part** costs nothing but the walk.
- A part fills both hands, so nobody runs with it. Taking a box, a tray, linen or a key puts it away.
- A repair takes 1 second to look and 4 seconds to fit. The [mechanic](JOBS.md) is quicker.
- Every repair gives 3 reputation. A driver who gives up costs 8, like everywhere, and drives off with the car as it was.
- It counts towards the goal **Send off 8 cars**, like a full tank. Who did it most can be named **Roadside saver** after the shift.
- The pumps and the generator are the mechanic's work too. They have not changed.

**The rule about dark cars still holds.** A broken car always has its headlights on, even with a dead battery: then they are weak, but they are on. A car without any light is not broken. Leave it alone.

You stand outside, in the light of the canopy, with your back to the road and a wheel in your arms. That is the scary part of this job, and nothing extra was built for it.

## The cars

They come from Night 2 on, **instead of** a car that wants fuel, so a night does not get busier. There is never more than one at a time, because it keeps its pump until it is repaired. The other pump goes on.

Measured with robots, three nights of 18 minutes for each size of crew:

| Players | Cars that are broken | How long drivers wait | Broken in a night | Repaired | Customers who left | Grade |
|---|---|---|---|---|---|---|
| 1 | 10% | 2.4 times as long | 0 to 2 | all | 0 or 1 | S |
| 2 | 16% | 1.8 times | 1 or 2 | all | 0 or 1 | A, A, S |
| 3 | 20% | 1.5 times | 4 or 5 | all | 0 or 1 | S |
| 4 | 22% | 1.4 times | 5 to 7 | all | 0 | S |

These are robots that never get lost or distracted. Real players will let more drivers leave.

## Ray and Dale

They do not repair anything. Ray says where the parts are, and Dale how it is done, if you ask them.

In my proposal, Sienna wanted help with her car and Dale wanted fuel for his truck. **Both are not in the game yet.** Sienna's car stands half a mile away in her story, and a repair would end that story. That should be your decision.

## How it is built

| File | What |
|---|---|
| `src/shared/Config/RepairConfig.luau` | Parts, faults, prices, times, how often. **Change numbers here** |
| `src/shared/Logic/RepairJob.luau` | One broken car, without Roblox, so that tests can run it |
| `src/server/Services/RepairService.luau` | The bench, what players carry, the work on the car, and pay. All decisions are made here |
| `src/server/Behaviours/Breakdown.luau` | What a broken car does, from the road to the pump and back |
| `src/server/Customers/RepairThings.luau` | The three parts in a player's hands |
| `src/client/Controllers/RepairController.luau` | The smoke |
| `tools/patch-map-mechanic.luau` | Puts the bench into the map: the folder `Map > Work`. Safe to run again |
| `tools/props/work.py` | The bench, the parts and the uniforms in Blender |

Devices send nothing but the press of a prompt. The server checks the distance, that a shift is on, that the player is up, which part they really carry and what the car needs. A car is paid once, even if two players finish in the same moment.

## Studio checklist

Import `LastStopWork.fbx` first: see [PROPS.md](PROPS.md). Without it everything works, with plain blocks. Then open the test menu during a shift. **Mechanic:Next** brings a broken car at once.

- [ ] The bench stands in front of the store, not in the way of the door, and its things lie on it.
- [ ] The three faults can be told apart before you look: weak lights, leaning, smoke.
- [ ] The prompt at the car: can you reach it from where you naturally stop? For a flat tire it is at the front left wheel.
- [ ] Take each part once and look down at it: does it sit in your hands?
- [ ] Take a wrong part first, then the right one.
- [ ] The sound of the wrench while you work, and that it stops when you let go.
- [ ] Let a driver wait until they give up.
- [ ] Two players at one car.
- [ ] On a phone: the prompts can be tapped, and the run button is grey while you carry a part.

## Known limits

- **Nothing of this has been seen in Roblox Studio by me.** The rules ran in a simulated engine, and pictures were drawn in Blender.
- The hood does not open, and the wheel on the car does not change: the cars are one model each.
- What the bench holds never runs out. The crew does not pay for parts.
- The sound of the wrench is the crank of the generator, played faster. There is nothing to upload.
