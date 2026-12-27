# LAST STOP: NIGHTMARE

A 1-4 player co-op horror simulation for Roblox: work the night shift at a roadside store, and work out which customers are not people.

**Status: Phase 5 (Progression) built, including the campaign, and the interface redesigned, with a loading and a title screen, the light and fog redone, new characters and movement, sound, customers who speak, a station that tells its own story, clearer answers to everything a player does, and a first-person view with arms, a flashlight, sprinting and crouching, and weather, neglect and quiet scares around it, and a small motel and a coffee counter with eight people who are always there, three ghosts who are not, and three creatures who hunt. The crew has four jobs now, with uniforms: the store, the coffee counter, the motel desk and broken cars. All of it waits for testing in Studio and on real devices: see the [QA report](docs/QA.md).** See [docs/PLAN.md](docs/PLAN.md) for the design and task list, [docs/CAMPAIGN_TESTING.md](docs/CAMPAIGN_TESTING.md) and [docs/UI_TESTING.md](docs/UI_TESTING.md) for what to test, [docs/UI.md](docs/UI.md) for the design system, [docs/LIGHTING.md](docs/LIGHTING.md) for light, fog and effects and how to test them, [docs/ANIMATION.md](docs/ANIMATION.md) for the same about characters and movement, [docs/FIRST_PERSON.md](docs/FIRST_PERSON.md) for the first-person view and the controls, [docs/SOUND.md](docs/SOUND.md) for the sound, [docs/ATMOSPHERE.md](docs/ATMOSPHERE.md) for weather, neglect and quiet scares, [docs/CAST.md](docs/CAST.md) for the motel and its people, [docs/JOBS.md](docs/JOBS.md), [docs/COFFEE.md](docs/COFFEE.md), [docs/MOTEL.md](docs/MOTEL.md) and [docs/MECHANIC.md](docs/MECHANIC.md) for the jobs, [docs/TRAILER.md](docs/TRAILER.md) for the trailer and how to make it again, [docs/STORY.md](docs/STORY.md) for the story and [docs/CLUES.md](docs/CLUES.md) for the clues in the world (the last three give everything away).

**99 of the 100 sound files are uploaded.** The last one, `NightSounds.ogg` with the weather in it, is waiting for you: see [docs/ATMOSPHERE.md](docs/ATMOSPHERE.md#the-one-upload). They play in games that belong to the account that uploaded them. For another owner: see [docs/SOUND.md](docs/SOUND.md#bringing-the-sounds-in).

**The detailed props are imported in Studio, not in this folder.** A place built from here shows the simple blocks until the ten imports are saved here too: see [docs/PROPS.md](docs/PROPS.md).

**Before you publish:** [docs/PUBLISH.md](docs/PUBLISH.md). Press Play in Studio, and the Output window lists what is still to do.

## Open the game

**With Rojo (recommended)**

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
2. Build and open the place: `rojo build -o build/LastStop.rbxl`
3. For live updates while Studio is open, run `rojo serve` and press Connect in the Rojo plugin (`rojo plugin install`).

**Without Rojo:** open a place file someone has built for you.

## Useful settings

| Setting | Where |
|---|---|
| Length of a full night, countdown, respawn time | `src/shared/Config/ShiftConfig.luau` |
| What letting impostors in does to the grade | `GradeCeilings` in `src/shared/Config/StationConfig.luau` |
| Products and prices | `src/shared/Config/Products.luau` |
| Customers: patience, dialogue, looks, how common | `src/shared/Config/Customers.luau` |
| How everybody walks, waits and uses their hands | `src/shared/Config/MotionConfig.luau` |
| Clothes, hair and faces of customers | `src/shared/Config/OutfitConfig.luau` |
| How the camera moves, and how much | `src/shared/Config/EyeConfig.luau` |
| Walking, sprinting, crouching, breath | `src/shared/Config/MoveConfig.luau` |
| The flashlight | `src/shared/Config/FlashlightConfig.luau` |
| Night look: darkness, fog, colour by hour | `src/shared/Config/MoodConfig.luau` |
| How places and events change that look | `src/shared/Config/LookConfig.luau` |
| Mist, dust, light in the fog, the most particles | `src/shared/Config/EffectConfig.luau` |
| Weather: which night has which, rain, wind, wet ground | `src/shared/Config/WeatherConfig.luau` |
| Quiet scares: how many, how often, how near | `src/shared/Config/UneaseConfig.luau` |
| The people of the motel: who comes when, what they say, what is odd | `src/shared/Config/ResidentConfig.luau` |
| The false regulars: which nights, what is wrong with each, what happens | `src/shared/Config/ImpostorConfig.luau` |
| The three ghosts: which nights, how often, how near, what light does | `src/shared/Config/GhostConfig.luau` |
| The three creatures: what each notices, how far, how fast, what players are told | `src/shared/Config/CreatureConfig.luau` |
| What players can choose in Options | `src/shared/Config/SettingConfig.luau` |
| The coffee counter: prices, brewing, how many guests | `src/shared/Config/CoffeeConfig.luau` |
| The motel: prices, how long guests stay, how many come | `src/shared/Config/MotelConfig.luau` |
| Broken cars: what can be wrong, prices, how often | `src/shared/Config/RepairConfig.luau` |
| The four jobs: what each is quicker at, and its bonus | `src/shared/Config/JobConfig.luau` |
| Arrival rate, stock, fuel, reputation | `src/shared/Config/StationConfig.luau` |
| Handbook rules, odd habits, how often anomalies come | `src/shared/Config/AnomalyConfig.luau` |
| Events: when, how often, warnings | `src/shared/Config/EventConfig.luau` |
| The jumpscare: how long, how near, how bright | `src/shared/Config/ScareConfig.luau` |
| The Attendant's speed and sight, being caught and waking | `src/shared/Config/EntityConfig.luau` |
| Shared goals and how big they are | `src/shared/Config/GoalConfig.luau` |
| Call-outs, pay, titles, when someone counts as away | `src/shared/Config/TeamConfig.luau` |
| XP, levels, how often progress is saved | `src/shared/Config/ProgressConfig.luau` |
| Station upgrades: effect, price, level needed | `src/shared/Config/UpgradeConfig.luau` |
| Achievements | `src/shared/Config/AchievementConfig.luau` |
| The nights: length, rules, events, special customers | `src/shared/Config/NightConfig.luau` |
| The pages players find | `src/shared/Config/PageConfig.luau` |
| Endings, the last customer, word from town | `src/shared/Config/StoryConfig.luau` |
| The whiteboard's lines, the number on the town sign | `src/shared/Config/SceneConfig.luau` |
| Colours, letters, spacing of the interface | `src/client/UI/Theme.luau` |
| Sounds: how loud, how far, captions | `src/shared/Config/SoundConfig.luau`; their ids in `SoundIds.luau` |
| Skip the title screen (also in the live game) | Workspace attribute `SkipTitle` |
| No anomalies or events by themselves (Studio only) | Workspace attribute `TestCalm` |
| Short test shift (Studio only) | Workspace attribute `TestShiftSeconds`; set to 0 for each night's own length |
| Always the same night (Studio only) | Workspace attribute `TestNight`; 0 turns it off |

## Checks

```
rojo build -o build/LastStop.rbxl
lune run tests/all       # everything, in parallel (about two minutes)
lune run tests/logic     # only the rules
lune run tests/map       # only the map: it has everything the code needs
lune run tests/firstperson # only the view through the eyes: camera, arms, moving, flashlight, mouse
lune run tests/game      # only full shifts, played in the built place by simulated players
lune run tests/horror    # only the horror systems, one at a time
lune run tests/team      # only playing together: goals, call-outs, leaving and coming back
lune run tests/progress  # only saving, rewards and upgrades
lune run tests/publish   # only what is left to do before publishing, and that no test switch works in the live game
lune run tests/story     # only the campaign: nights, pages, special customers, endings
lune run tests/props     # only the detailed props: finding the import, and covering the blocks exactly
lune run tests/scenes    # only the clues in the world: true to the story, readable, in nobody's way
lune run tests/feedback  # only what the game answers when a player does something
lune run tests/monkey    # only four players who press everything, on slow connections
lune run tests/title     # only the loading screen, the title screen and the curtain
lune run tests/ui        # only the interface: every screen on every device, windows, keys, prompts
lune run tests/motion    # only how bodies move, what they wear and hold, and that it changes nothing else
lune run tests/sound     # only the sounds: that they fit place and moment, repeat nothing and give nothing away
lune run tests/voice     # only the voices of customers: who has which, Roblox's limit, and what happens without them
lune run tests/light     # only the light: can everything be seen, does nothing flash, what does it cost
lune run tests/weather   # only rain, fog, wind and wet ground: the same for all, never under a roof
lune run tests/unease    # only the quiet scares: rare, never unfair, and nothing left behind
lune run tests/cast      # only the eight people: who, when, how they sit and talk, what is odd about each
lune run tests/impostors # only the false regulars: when, what is wrong, and what each decision leads to
lune run tests/customers # only the bodies of ordinary customers: whole, no twins, and the right voice
lune run tests/ghosts    # only the three ghosts: when they come, that nobody sees them move, what sends them away
lune run tests/coffee    # only the coffee counter: brewing, serving, cheating, whole nights with one and four
lune run tests/motel     # only the motel: keys, linen, rooms, doors, cheating, whole nights with one and four
lune run tests/mechanic  # only broken cars: looking, parts, fitting, giving up, cheating, whole nights with one to four
lune run tests/jobs      # only the four jobs: choosing, saving, the bonus, cheating, uniforms
lune run tests/creatures # only the three creatures: what each notices, that nobody is caught without a warning
lune run tests/scare     # only the jumpscare: for whom, how long, the setting, and that nothing is left of it
stylua --check src tests tools
selene src
```

## The map

`assets/Map.rbxm` was generated by `tools/generate-map.luau`. **Once you edit the map in Studio, do not run the generator again; it overwrites the file.**
When a phase needs something new in the map, it comes as a patch that only adds things, such as `lune run tools/patch-map-phase2`, `lune run tools/patch-map-look` for the lighting and materials, `lune run tools/patch-map-phase3`, `lune run tools/patch-map-props`, `lune run tools/patch-map-campaign` for the places where pages can lie, `lune run tools/patch-map-details` for the second art pass, `lune run tools/patch-map-title` for the camera shots of the title screen, `lune run tools/patch-map-light` for the second lighting pass, `lune run tools/patch-map-story` for the clues, `lune run tools/patch-map-neglect` for the weather, the neglect and the quiet scares, `lune run tools/patch-map-motel` for the motel and the coffee counter, `lune run tools/patch-map-ghosts` for the places of the ghosts, `lune run tools/patch-map-creatures` for those of the creatures and their clues, `lune run tools/patch-map-coffee` for the work at the coffee counter, `lune run tools/patch-map-rooms` for the work at the motel, and `lune run tools/patch-map-feedback` for weaker lamps, large signs and the entrance doors. All are safe to run on an edited map: parts you have recoloured keep your colours. To save your edits, right-click `Workspace.Map`, choose *Save to File*, and replace `assets/Map.rbxm`. Then run `lune run tests/map`.

Code finds objects by tag (`src/shared/Config/MapTags.luau`), so you can move and rename things freely as long as the tags stay.
