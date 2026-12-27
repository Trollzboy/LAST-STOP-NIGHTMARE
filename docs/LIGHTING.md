# Light, fog and effects

What the picture looks like, why, and how to change it. **Weather, eyes that adapt, worn lamps and the neglected look came later: see [ATMOSPHERE.md](ATMOSPHERE.md).** Nothing here changes the rules of the game, and all of it runs on each player's own device.

**Not seen in Roblox Studio yet.** The numbers below come from a rough copy of Roblox's light that I wrote, and so do my pictures. They are good for comparing old with new, not for judging the final look. The [checklist](#studio-checklist) at the end is what only you can do.

## What was wrong

| Found | Now |
|---|---|
| Every room had nearly the same white light | Warm over the counter, cold over the aisles and the coolers, one tired bulb in the hall, green screens in security, orange street lamps, one safe warm lobby |
| Storage, the hall and security had corners with almost no light | No room has a black corner. See the table below |
| The pumps were nearly four times as bright as the store, which made the store look dull | About two and a half times |
| Only 4 of 30 lamps ever cast shadows, always the same ones | Still 4 at once, but they follow the player: up to 4 for each place |
| Fog and colour changed only with the hour | Six places have their own as well, and it blends as you walk |
| A blackout, a hunt and hiding looked like any other minute | Each changes the picture, slowly, and never makes it darker |
| Nothing in the air | Mist, dust, light in the fog, moths, exhaust, smoke |

**Light on the floor**, where 1 is a bright shop floor. "Dark corners" is what the darkest tenth of the floor gets.

| Place | Average, before → now | Dark corners, before → now |
|---|---|---|
| Store | 0.66 → 0.75 | 0.39 → 0.47 |
| Hall | 0.32 → 0.56 | 0.05 → 0.18 |
| Storage | 0.16 → 0.31 | 0.04 → 0.17 |
| Security | 0.12 → 0.26 | 0.02 → 0.14 |
| Pumps | 2.47 → 1.80 | 1.42 → 1.03 |
| Yard | 0.12 → 0.29 | 0 → 0 |
| Lobby | 0.51 → 0.61 | 0.29 → 0.35 |
| Store in a blackout | 0.12 → 0.27 | 0 → 0.02 |
| Hall in a blackout | 0.37 → 0.54 | 0.19 → 0.40 |

The corners of the yard get no lamp light on purpose. There the fog behind things is lighter than the things themselves, so you still see shapes.

### Darker, after the first evening in Studio

It was too bright, and nobody was afraid in it. The lamps are weaker, two tubes over the shelves are nearly dead, and the whole picture is a step darker (`MoodConfig`, exposure -0.3). Everybody has a flashlight.

| Place | Average | Dark corners |
|---|---|---|
| Store | 0.21 | 0.07 |
| Hall | 0.17 | 0.04 |
| Storage | 0.12 | 0.08 |
| Security | 0.09 | 0.06 |
| Pumps | 0.63 | 0.45 |
| Lobby | 0.41 | 0.24 |

The farther back, the darker. The strength of each lamp is in `tools/patch-map-feedback.luau`; in Studio it is `Brightness` of the light in each `LightFixture`. Too dark for somebody? *Brightness* in the options has four steps.

## How it works

Four layers are added up, many times a second when something changes and twice a second when nothing does:

1. **The hour** (`MoodConfig`): five moments from midnight to dawn. The fog is thickest at 3 AM, and dawn is warm.
2. **The place** (`LookConfig.Places`): Store, Back, Security, Canopy, Yard, Lobby. They are invisible boxes in the map under `LightZones`. Outside is everywhere else.
3. **The weather** (`LookConfig.Weather`): fog and rain. See [ATMOSPHERE.md](ATMOSPHERE.md#weather).
4. **What is going on** (`LookConfig.Moments`): title, blackout, hunted, down, hiding, security camera.

The player's own **Brightness** comes on top.

### The power

In a blackout the lamps go out one after another, from the pumps to the generator, in just over a second. Then the red lamps come on. When the power is back it runs the other way. So the light itself tells you where the generator is, and smoke stands over it.

### The Attendant

Lamps sink slowly to about half when he is near, and a dark haze hangs around him. This is never the only warning: the messages and the sounds stay as they were.

## Safe for the eyes

- **Nothing flashes.** Each lamp changes once in a blackout. No lamp gets darker and brighter more than twice a second, whatever happens at the same time.
- **No scare hides what you have to do.** At every hour, in every place and during every event, a lit floor stays readable.
- **Options, for every player:** *Brightness* in four steps, and *Fog and dust* on Full or Fewer. The button is at the top right on the title screen and in the game (key **O**). Both are saved with their progress.
- **Reduced Motion** on the player's device turns off moving fog and dust, the faulty lamps, and the lamps that react to the Attendant.

`tests/light.luau` checks all of this, so a later change cannot break it without anyone noticing.

## What it costs

| | Limit | Now |
|---|---|---|
| Lamps lit at once | 30 | 30. There are 34 in the map: 3 are emergency lamps, off while there is power, and one lantern is always elsewhere |
| Lamps with shadows at once | 4 | 4, as before. The own flashlight takes the place of one |
| Flashlights | 2 lights for the own, 1 for each other player | 5 with a full crew that all have one on |
| Particles at once, computer | 560 | about 350 on a busy night. More only in heavy rain, whose drops are thin and cheap |
| Particles at once, phone or tablet | 280 | half of the above |

The real frame rate can only be measured on real devices.

## How to change it

| I want to… | Change |
|---|---|
| make everything brighter or darker | `ExposureCompensation` in all five entries of `src/shared/Config/MoodConfig.luau`. 0.3 is a small step |
| change one room | its entry under `Places` in `src/shared/Config/LookConfig.luau` |
| change the look of a blackout or a hunt | its entry under `Moments` in the same file |
| have less fog | `Density` in `MoodConfig`. 0.05 is a clear step |
| have less mist or dust | `Rate` in `src/shared/Config/EffectConfig.luau` |
| change one lamp | the lamp in Studio, then save the map. My patches leave it alone afterwards |
| move where a look begins | the box in `Workspace.Map.LightZones`. Make it visible for a moment by setting Transparency to 0.5 |
| choose which lamps cast shadows in a place | the attributes `ShadowStore`, `ShadowBack` and so on, on the lamp. 1 to 4 |
| change the light in the air under a lamp | the attributes `BeamLength` and `BeamWidth` on the lamp |

After a change run `lune run tests/light`. It says which place, hour and event became unreadable.

### Softer pictures for mist and light (optional)

The game uses two pictures that come with Roblox. They are not promised to stay forever, and they are not made for this. I drew three softer ones, in `assets/effects`: `Mist.png`, `Beam.png` and `Speck.png`. To use them:

1. In Studio, open the **Asset Manager** and import the three files.
2. Copy the id of each and send them to me, or put them at the top of `EffectConfig.luau` as `"rbxassetid://123"`.

## Studio checklist

About 15 minutes. Open the new place file, keep **Output** open, and copy me any red text.

**First set Studio to its best quality**: open Studio Settings, Rendering, and set the Editor Quality Level to the highest. On a low level Roblox leaves out shadows and particles.

1. [ ] Title screen: the station stands out, and the background is a little soft. In the lobby it is sharp again.
2. [ ] Start a shift. Walk from the pumps through the store to the back yard. Every place has its own light, and no door makes the picture jump. **Take a screenshot in each: pumps, counter, hall, security, back yard.**
3. [ ] Look at the lamps over the pumps. There is a soft cone of light in the fog. If you see hard edges or squares instead, tell me: then we use my own pictures.
4. [ ] Look at the mist outside and the dust inside. Both should be hard to notice. Too much?
5. [ ] In the Test menu press `Event:Blackout`. The lamps go out towards the back, then the red ones come on. Can you find the generator without help? **Take a screenshot in the store.**
6. [ ] Repair it. The light comes back from the generator outwards.
7. [ ] Press `Event:Attendant`. The lamps near him sink slowly.
8. [ ] Sit at the security screens. The picture is green and you can see people clearly.
9. [ ] Press **O**. Try all four steps of Brightness: the picture changes behind the window. Stop and play again: your choice is still there (only if *Studio Access to API Services* is on).
10. [ ] On a real phone: is it smooth, and bright enough in a lit room? If not smooth, does *Fewer* help?
