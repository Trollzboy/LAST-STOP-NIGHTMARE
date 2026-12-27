# Atmosphere: weather, light, neglect and quiet scares

What makes the station feel alone at night, how it works and how to change it. Nothing here changes the work, the customers or the Attendant.

**Not seen or heard in Roblox Studio yet.** Everything was tested in my copy of Roblox, measured, and judged in pictures that I drew from the real map with the real numbers of the game. The [checklist](#studio-checklist) is what only you can do.

**Two things need you** before all of it is there:

1. **`NightSounds.ogg`**: one sound file with everything new to hear. See [the one upload](#the-one-upload).
2. **`LastStopNeglect.fbx`**: one import with 23 models, as with the other three. See [PROPS.md](PROPS.md).

Without them the game works, only without those sounds, and with plain shapes for the bus stop, the bus and the poles.

## The idea

Fear needs something to look at and something missing. So three rules held for everything:

1. **Dark, never black.** The ground, the trees and the way are always there to see. What you cannot make out is far away, not in front of your feet.
2. **Quiet is the loudest thing.** Sounds stop now and then for no reason. A scare that happens every minute is only noise, so most minutes have none.
3. **Never unfair.** No scare looks like a sign that a customer is not human, hides a warning, or happens while a player is busy, hunted or in a blackout.

## What was wrong

| Found | Now |
|---|---|
| Far from the lamps the picture was black: on the road 39% of it, beside the store 60% | The road, the grass and the trees can be made out: see [the night](#the-night) |
| Every night had the same weather | Seven kinds of weather, one for each night, that change while you work |
| The ground was a flat dark plane | It gets wet, and the lamps are mirrored in it |
| Nothing moved but the fog | Trees and weeds sway, gusts run through them, and cars pass far away |
| A clean, new station on a clean, new road | Cracks, weeds, stains, rust, mould, dirty windows, dead power lines, a bus that never arrived |
| Across the road there was nothing | A bus stop called *Last Stop*, with a lamp that still burns |
| Between the big events nothing happened at all | Eight kinds of quiet scares |
| Lamps were either on or off | Old tubes get weaker and stronger, and the whole station sags a little now and then |
| Walking in and out changed nothing for the eyes | They take a moment to get used to it |

## Jumpscares

Somebody is suddenly there, screams, and is gone. Two on Nights 1 and 2, up to three on later nights. They hurt nobody and change nothing.

| Kind | What happens |
|---|---|
| Door | You open a door, and he stands right behind it |
| Camera | His face fills the picture of a security camera while you watch |
| Window | He looks in from outside. When you see him, he comes |
| Behind | One step behind you. You turn round. If you do not, he comes into your view by himself |

- **Only on one player's screen.** Friends wonder why you screamed.
- **When:** `HauntConfig.Nights` has the hours, by chance between two. The first moment that fits is taken, so nobody can learn it.
- **Never** while a player serves, hides, reads or is hunted, in a blackout, right after a warning, or near dawn.
- **Off with one button:** *Options*, *Jumpscares*, **Off**. *Sudden sounds*, **Softer**, and *Reduced Motion* work here too.
- **It never flashes:** one cut into the dark, one fade out of it. No blood.
- **To try them in Studio:** the test menu has `Scare:Behind`, `Scare:Window`, `Scare:Door` (then open a door) and `Scare:Camera` (while you watch one).

Quiet scares were raised too: six instead of three on Night 1, the first after 40 seconds instead of 70, and figures far away from the first night on.

When: `Logic/Haunt`. What: `Controllers/HauntController`.

## The night

Away from the lamps the picture is a little brighter and softer than before, and the road and the lots are worn grey instead of nearly black. Measured in my pictures of the same views at 1:30 AM, before and after this work:

| View | Pure black before | Now | How bright the middle of the picture is now (255 is white) |
|---|---|---|---|
| Road, towards the station | 39% | 0% | 29 |
| Across the road | 31% | 0% | 29 |
| Beside the store | 60% | 9% | 14 |
| Pumps | 9% | 9% | 57 |
| Yard | 1% | 1% | 42 |

So it is still a dark night, and the lamps are still by far the brightest things in it.

*Brightness* in the options still comes on top, in four steps.

## Weather

| Night | Weather | What it does |
|---|---|---|
| 1 | Clear | Cold and clear. Fog creeps in towards the end |
| 2 | Drizzle | Around 3 it starts to rain, and does not stop |
| 3 | Fog | It comes from the road and stays |
| 4 | Storm | Heavy rain, wind and far thunder |
| 5 | After | It has just stopped. Everything drips, and nothing else moves |
| 6 | Still | Thick fog, and not a breath of wind |
| 7 | Clearing | A storm that ends just before dawn |
| later | one of the seven | |

- **Rain** falls only where there is no roof, drips from the edges, splashes on the ground and runs down the big windows.
- **The ground** gets wet while it rains and dries slowly. It turns darker and shines, puddles grow, and each lamp nearby has a long smear of light in it.
- **Fog** gives depth. What is within 60 studs stays easy to see at every hour, which a test checks.
- **Wind** bends trees and weeds. You can watch a gust run through them, and hear it.
- **Lightning is left out on purpose.** Nothing in this game flashes.

To change it: `src/shared/Config/WeatherConfig.luau`. Each plan is a short list of hours, with rain, fog, wind and wetness from 0 to 1.

In Studio you can tag anything in the map: `Roof` keeps the rain out, `Wet` is ground that gets wet, `Puddle` a flat disc that grows, `Window` a pane that rain runs down, `Mirror` a lamp that shows in the wet ground.

## Light

- **Old tubes** never flicker fast. They get a little weaker and stronger over many seconds, each in its own time (attribute `Worn` on the lamp, 0 to 0.3).
- **The supply sags** now and then: every lamp of the station sinks a little for a moment, and comes back.
- **Eyes adapt.** Whoever comes out into the night sees less for about two seconds. The shop is dazzling at first. `Eyes` in `LookConfig.luau`.
- **The flashlight** shows its beam in fog and rain, less on a clear night, and hardly any indoors.
- **Breath** can be seen outside, faster after a sprint. Only players have it. Customers have none, person or not, because it would look like a rule.

## Neglect

Everything here has one reason to be there. What it tells is in [CLUES.md](CLUES.md) (which gives the story away).

| Where | What |
|---|---|
| Across the road | The bus stop, its sign, the last bus in the grass, a line of power poles that lean more and more, a torn wire |
| Road and lots | Cracks, weeds in the edges, old needles where the wind leaves them |
| Outer walls | Water runs under the gutters, rust under the arms of cameras and lamps, mould near the ground, creepers |
| Windows | Dirt in the corners of each pane, clear enough in the middle to look through |
| Inside | Stains under the leaks in the ceiling, mould in the corners, floors worn along the paths people take, a broken chair at the rear exit |

**None of it can be touched, stood on or bumped into**, so nothing can block a way or be mistaken for something to use. All of it is in `Map > Neglect`. Delete whatever you do not like.

## The forest

The station used to stand on an empty plain with 46 pines. Now a forest closes in from every side. Each ring outwards is cheaper than the one before it, which is why phones can draw it:

| Ring | What stands there | Triangles each |
|---|---|---|
| Where a flashlight reaches | Whole pines, dead trees, bushes, ferns, stumps, fallen trunks | 70 to 1,600 |
| From 110 studs | Trees painted on three crossed cards, alone or in groups | 24 to 120 |
| From 165 studs | A wall of forest, painted on bent cards 40 studs wide | 8 |

- The ground rises behind the trees, so there is no straight horizon any more.
- The road runs between two walls of trees until the fog has it. A gap across the road still shows the lights of the new highway.
- **Two cars nobody came back for**: a pickup that met a tree north-east of the lot, and a saloon behind the west fence, bonnet and door open.
- **Broken ground**: slabs of the first station at the ends of the lot, crumbling edges, potholes, cracks, moss, wet leaves. The highest of them is hardly over a shoe. All other models stand outside the places players can reach.
- Bushes and ferns move in the wind near the camera. Phones leave out every second one (attribute `PropExtra`).
- All of it is in `Map > Forest`, added by `tools/patch-map-forest.luau`, with models from `LastStopForest.fbx`.

## Quiet scares

Small things that may have been nothing. Each player sees their own, so a crew can disagree about what was there.

| Kind | What happens | From night |
|---|---|---|
| Sound | Metal in the yard, a knock, something that rattles | 1 |
| Steps | A few steps where nobody is, and then none | 1 |
| Lamp | A lamp out there sinks slowly, and comes back | 1 |
| Door | A door that was shut stands open a hand's breadth | 2 |
| Figure | Somebody stands far away with their back to you, and is gone at the second look. One at first, four in the end | 2 |
| Moved | A small thing lies somewhere else than before | 3 |
| Passer | Something dark goes past a window at the edge of your view | 4 |
| Follower | One step too many behind you after you have stopped | 5 |

**How often.** The first comes after 70 seconds of quiet at the earliest. Then between 80 and 165 seconds pass until the next, a little less late in the night and when alone. Night 1 has at most 3, the last nights 9. The same kind waits at least 2 to 5 minutes, and never comes twice in a row.

**Never:**
- during a blackout, a hunt or within 45 seconds after one, or within 14 seconds of any warning;
- while the player serves somebody, reads, hides or uses the cameras;
- where a camera could show it, or near another player who could be taken for it;
- at the rear exit, whose open door means something real;
- as something that looks or sounds like one of the rules in the Handbook.

With **Reduced Motion** nothing rushes past a window. Steps, knocks and rattles have captions, as all other sounds.

To change it: `src/shared/Config/UneaseConfig.luau`. `Most = 0` turns them off for a night. The places are boxes in `Map > Unease`, which you can move in Studio.

## Sounds

| | |
|---|---|
| Rain | All around outside, on the roof inside, against the windows when you stand near them |
| After the rain | Dripping |
| Wind | In the trees, as strong as it blows |
| Thunder | Far away, only in heavy rain |
| The far highway | Now and then one car, fewer at 3 AM. Everybody hears and sees the same one |
| The building | A groan in the roof, the hum of the tubes |
| Silence | Now and then the background sinks away for some seconds, and comes back |

**Crickets and birds are never part of a silence like that.** When they stop, it means only one thing.

Every warning still stands out: in the heaviest rain a blackout's signals are 9 to 11 dB above everything else, the Attendant's 5 to 17.

### The one upload

All new sounds are in one file, `assets/audio/NightSounds.ogg` (1.7 MB, three minutes and 45 seconds). The dial tone of the motel's payphone and the sounds of the [three ghosts](CAST.md#the-three-ghosts) and the [three creatures](CAST.md#the-three-creatures) are in it too, and so are the new engine, horn and ignition of the customers' cars. The game plays only the seconds it needs. I did it this way because your account has one free upload left this month.

**With the upload tool**, in this folder in PowerShell, with a new key as described in [SOUND.md](SOUND.md#way-1-with-the-upload-tool-recommended):

```
$env:ROBLOX_API_KEY = "paste the key here"
lune run tools/audio/upload user 12345 NightSounds
```

Instead of `12345`, write the number in the address of your profile page.

**Or by hand in Studio:** import it in the Asset Manager and insert it anywhere in Workspace. Keep the name `NightSounds`. The game finds it by itself.

Then the Output window says `[Sounds] 100 of 100 in use`.

## Graphics settings and cost

| | Limit | Now |
|---|---|---|
| Lamps lit at once | 30 | 30. The new one is at the bus stop |
| Lamps with shadows | 4 | 4, as before |
| Particles, computer | 560 | reached only in a storm with everything else at once |
| Particles, phone or tablet | half | |
| New models | | 23, of 7,848 triangles together. In the map 150 pieces with 15,800 triangles |

Players choose in **Options**: *Brightness* in four steps, and *Fog and dust* on Full or Fewer. **Fewer** and the device's **Reduced Motion** turn off falling rain, moving fog, swaying trees and the cars far away. The haze, the wet ground, the mirrored lamps and all sounds stay. Weeds move only within 80 studs.

The real frame rate can only be measured on real devices.

## Studio checklist

Open the new place file and keep **Output** open. **First set Studio to its best quality** (Studio Settings, Rendering, Editor Quality Level). The commands are in the Test menu.

**The night** (10 minutes)
1. [ ] Walk from the pumps across the lot to the road. Can you make out the ground, the trees and the bus? Is it still dark enough to feel alone? **Take a screenshot.**
2. [ ] Look across the road. The bus stop is lit, and nothing else is.
3. [ ] Go in and out of the store. Do your eyes need a moment, without it being annoying?
4. [ ] Switch the flashlight on outside, on a clear night and in fog.

**Weather**
5. [ ] `Weather:Storm`, then wait half a minute. Rain in front of you, none under the canopy or indoors, drops on the windows. **Take a screenshot of the wet lot.**
6. [ ] Is the rain smooth on your phone? If not, does *Fewer* help?
7. [ ] `Weather:Fog`: can you still find the shed and the bus stop?
8. [ ] `Weather:Still`: no tree moves. `Weather:Storm`: they bend, and none tears loose from the ground. `Weather:Own` brings back the night's own.

**Quiet scares**. A command needs a place where it fits, so it may do nothing. Try again somewhere else.
9. [ ] `Quiet:Figure` at the front window, looking away from the road. Then turn around.
10. [ ] `Quiet:Door` in the backroom, `Quiet:Steps` alone in the store, `Quiet:Passer` in the aisles, `Quiet:Lamp` outside.
11. [ ] Then play a whole shift on `TestNight` 4 without any command. What did you notice? Was it too much, too little, or did it annoy you while working?

**Neglect** (after the import)
12. [ ] The Output window says `[Props] LastStopNeglect: 23 of 23 in use`.
13. [ ] Stains, cracks and dirt look like part of the surface, not like stickers. Nothing flickers where they lie on it.
14. [ ] You can look out of every window easily.
15. [ ] `TestNight` 3: two small hand prints on the front window, low, near the phone.

**Sounds** (after the upload)
16. [ ] Heavy rain: outside, inside the store and near a window. Do they differ?
17. [ ] `Event:Attendant` in a storm: do you hear and notice everything as before?

Tell me what bothers you by its name here, and whether it is too much, too little or wrong. Each can be changed alone.

## Not done

- **No lightning**, on purpose.
- **Wet ground mirrors only lamps**, not the whole scene. Roblox has no true mirrors for a floor, and the imitation costs nearly nothing.
- **Rain does not bounce off players or cars**, and cars leave no spray.
- **Roblox's own light and fog can look different** from my pictures. If a whole night is too dark or too bright, one number helps: `ExposureCompensation` under `Outside` in `LookConfig.luau`. 0.2 is a clear step.
