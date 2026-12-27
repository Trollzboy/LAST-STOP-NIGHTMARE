# Detailed props

199 models, eight people, twelve customers, the Attendant, three ghosts and three creatures made in Blender for this game, with wear, rust, dirt and labels baked into PBR textures. They come in twelve files:

| File | What is in it |
|---|---|
| `LastStopProps.fbx` (48) | The first pass: pumps, shelves, goods, coolers, counter, doors, generator, cars, trees, fence |
| `LastStopDetails.fbx` (51) | The second pass: road sign, canopy, roof edge, ceilings, wall panels, soda machine, ice chest, notice boards, posters, chairs, pallets, cameras, the story's papers, the old shed |
| `LastStopStory.fbx` (14) | What was left behind: road barrier, town sign, whiteboard, mugs, blanket, folded jacket, shoes, tapes, crew photos, the first clerk's picture, his lantern, suitcase and car. What each one means is in [CLUES.md](CLUES.md) |
| `LastStopNeglect.fbx` (23) | What nobody looks after: bus stop, the last bus, power poles and wires, weeds, creepers, leaves, stains, mould, rust, cracks, dirt on windows, puddles, a broken chair, and the dark shapes far away. See [ATMOSPHERE.md](ATMOSPHERE.md) |
| `LastStopMotel.fbx` (23) | The motel, its sign, office and walk, the coffee counter, Bay 3 and the tow truck. See [CAST.md](CAST.md) |
| `LastStopPeople.fbx` (136) | The eight people who live there: 15 limbs each, and two more heads for blinking and talking |
| `LastStopCustomers.fbx` (204) | The customers who only come by: three truckers, four locals, three travellers, Earl and the Stranger. Made like the eight |
| `LastStopGhosts.fbx` (45) | The three ghosts, 15 limbs each |
| `LastStopCreatures.fbx` (48) | The three creatures, 15 limbs each, and a clue to each of them |
| `LastStopWork.fbx` (13) | The bench with the car parts, a battery, a wheel, a can of oil, and the uniforms of the four jobs. See [MECHANIC.md](MECHANIC.md) and [JOBS.md](JOBS.md) |
| `LastStopForest.fbx` (24) | The forest around the station: whole and painted trees, dead trees, bushes, ferns, stumps, earth banks, broken slabs, cracks, potholes, moss, leaves, a guardrail and two wrecks |
| `LastStopAttendant.fbx` (34) | The Attendant, twice: as he hunts, with two more heads (talking, screaming), and as the tired man who may go home |

They replace the look of the simple blocks. The blocks stay underneath, invisible, and still do everything else: they stop players, block the Attendant's sight, carry prompts, lights and sounds. That is also the cheapest kind of collision there is.

**Until you import the files, the game plays exactly as before.** Each file works without the others. Without the fifth, the motel is plain walls. Without the sixth, its people have plain bodies, and without `LastStopCustomers.fbx` so do ordinary customers. Without the seventh, the ghosts are plain dark shapes. Without the eighth, the creatures are plain tall bodies. Without `LastStopAttendant.fbx`, the Attendant is a plain dark body with two lights for eyes. Without `LastStopWork.fbx`, the bench, the parts and the uniforms are plain blocks. Without `LastStopForest.fbx`, the land around the station is as empty as before. Without the fourth, there are no stains, cracks, weeds or dirt, and bus stop, bus and poles are plain blocks. Without the third, small things people left behind are missing. Without the second one, the new objects you can bump into (soda machine, chairs, pallets) are plain blocks, and everything that only hangs on a wall is missing.

## Import them (once, about 5 minutes for each file)

Only you can do this step: meshes and pictures have to be uploaded from your own Roblox account.

If you have already imported a file into an older version of the place, you need not do it again, except `LastStopPeople.fbx` and `LastStopCustomers.fbx`: their faces and mouths are new. Delete the old ones first. Copy its model, such as `LastStopProps`, from that place (Ctrl+C in the Explorer) and paste it into the new one. Then import only the files that are still missing.

1. Build and open the place as usual (`rojo build -o build/LastStop.rbxl`).
2. In Studio choose **File > Import** and pick the file from `assets/props`.
3. In the settings on the right:

   | Setting | Value |
   |---|---|
   | Import Only as a Model | On |
   | Upload to Roblox | On |
   | Creator | You, or the group that owns the game |
   | Insert Using Scene Position | On |
   | Anchored | On, so nothing falls before the game has collected it |
   | World Forward / World Up | Front / Top |
   | Scale Unit | Stud |

   White or grey around the pine branches, in the fence, and around weeds and stains is normal in the preview. The game makes it see-through.

4. Press **Import** and wait. A model with everything laid out in rows appears in Workspace. Leave it there and do not rename the pieces. It does not matter if the models overlap. They may also lie inside `Map` or another model: the game takes out only the imported pieces.
5. Press **Play**. The Output window should say

   ```
   [Props] LastStopProps: 48 of 48 in use
   [Props] LastStopDetails: 51 of 51 in use
   [Props] LastStopStory: 14 of 14 in use
   [Props] LastStopNeglect: 23 of 23 in use
   [Props] LastStopMotel: 23 of 23 in use
   [Props] LastStopPeople: 136 of 136 in use
   [Props] LastStopCustomers: 204 of 204 in use
   [Props] LastStopGhosts: 45 of 45 in use
   [Props] LastStopCreatures: 48 of 48 in use
   [Props] LastStopWork: 13 of 13 in use
   [Props] LastStopAttendant: 34 of 34 in use
   [Props] LastStopForest: 24 of 24 in use
   ```

   and the rows of props are gone from the world: each one now stands where it belongs.
6. Stop. Right-click each imported model in the Explorer and choose **Save to File**: `LastStopProps` as `assets/Props.rbxm`, `LastStopDetails` as `assets/Details.rbxm`, `LastStopStory` as `assets/Story.rbxm`, `LastStopNeglect` as `assets/Neglect.rbxm`, `LastStopMotel` as `assets/Motel.rbxm`, `LastStopPeople` as `assets/People.rbxm`, `LastStopCustomers` as `assets/Customers.rbxm`, `LastStopGhosts` as `assets/Ghosts.rbxm`, `LastStopCreatures` as `assets/Creatures.rbxm`, `LastStopWork` as `assets/Work.rbxm`, `LastStopAttendant` as `assets/Attendant.rbxm`, `LastStopForest` as `assets/Forest.rbxm`. From now on every build includes them, and you can delete the models from Workspace.

**Fewer imports.** `python tools/props/merge.py OUT.fbx` puts all twelve files into one, or only those you name after it. The game takes the pieces apart by their names, so everything else stays the same, and the Output window still lists each file. One large import takes longer, and if it stops halfway you have to begin again. I tested the joined files with the game's own import code, not in Studio.

If a file does not import, use the `.glb` of the same name instead: the same props in the other format Studio accepts. They are not in the repository because of their size. I sent them to you separately, and `build.py --join` writes them too.

## If something looks wrong

| What you see | What to do |
|---|---|
| `[Props] ... is not in the place` | That model is not in Workspace, or its pieces were renamed. Their names must start with `LSN_`. |
| `[Props] ... was imported more than once` | Harmless. Delete the extra model. |
| `[Props] The pieces have been moved` | Import again with *Insert Using Scene Position* on, and do not move single pieces. |
| `[Props] X is not the shape the game expects` | The file is older than the code. Import the newest one. |
| Right shape but plain grey | The pictures were not uploaded. Check the importer's warnings, and that *Upload to Roblox* was on. |
| You want the block back somewhere | Set that part's attribute `Prop` to `None`. |
| You do not want one of the new objects | Select it in `Map > Details`, `Map > Story`, `Map > Neglect` or `Map > Forest` and set `Prop` to `None`. For a solid one, move or delete the block instead. |

A wrong turn or scale in the import does not matter: the game works both out from where the pieces lie.

## What to check in Studio

I could not see any of this in Roblox, only in Blender, so please look at:

- [ ] Every prop stands on the floor, facing the right way, with nothing floating or sunk in.
- [ ] Stains, cracks and dirt lie on the surface like part of it, with soft edges and without flickering.
- [ ] Shelves and refrigerators show products, and fewer of them as customers buy.
- [ ] Doors, sliding doors and the box in your hands move together with their model.
- [ ] Cars arrive, park and leave in one piece, in different colours, with their lamps lit. The dark car is still dark.
- [ ] You can see through the fence, the gate and between the branches.
- [ ] The forest closes the view on every side, the road runs into fog, and no tree floats. Walking along all four edges shows no gap.
- [ ] You cannot walk through a prop, and never bump into something you cannot see.
- [ ] Text is readable and never mirrored: pump, register, handbook, time clock, labels.
- [ ] The road sign and the store sign show their lit letters on the new boards, and nothing flickers where the two meet.
- [ ] The ceilings, wall panels, canopy edge and roof edge run on without gaps or steps. Four ceiling panels are stained and have a tile missing: that is on purpose.
- [ ] The five security cameras hang on the walls (the fifth is in the motel office), and nothing blocks the picture on the monitors.
- [ ] The soda machines and the name plates on the canopy glow, and go dark in a blackout.
- [ ] A story page looks like paper and lies flat. Reading it works as before.
- [ ] The Attendant is a tall, thin man in a dark red uniform with a cracked grey face, and no Roblox avatar. His cap and name tag are part of the model.
- [ ] A phone or the device emulator still runs smoothly on the forecourt with two cars. If not, tell me the frame rate.

## How it works

| Part | Where |
|---|---|
| Models and textures, as code | `tools/props/` |
| The files to import, and the sizes of what is in them | `assets/props/` |
| Which block gets which prop | Attributes on the map's parts, added by `tools/patch-map-props.luau` and `tools/patch-map-details.luau` |
| What the second pass put into the map | `Map > Details`: unseen parts for what hangs or lies flat, plain blocks for what you can bump into |
| What the third one put there | `Map > Story`, added by `tools/patch-map-story.luau`. See [CLUES.md](CLUES.md) |
| What the fourth one put there | `Map > Neglect`, added by `tools/patch-map-neglect.luau`. Nothing in it can be touched or bumped into |
| The forest | `Map > Forest`, added by `tools/patch-map-forest.luau`. Nothing in it can be touched or bumped into |
| What the fifth one put there | `Map > Motel`, added by `tools/patch-map-motel.luau`. See [CAST.md](CAST.md) |
| What the creatures brought | `Map > Creatures`, added by `tools/patch-map-creatures.luau`. See [CAST.md](CAST.md#three-clues) |
| The bench with the car parts | `Map > Work`, added by `tools/patch-map-mechanic.luau`. See [MECHANIC.md](MECHANIC.md) |
| Papers | `PageService.luau`, with the same attributes |
| The Attendant | `tools/props/attendant.py`, put on by `client/Motion/Skin.luau` like all other people |
| Large signs, weaker lamps, the entrance doors | `tools/patch-map-feedback.luau`. Safe to run again |
| Size and position of each mesh | `src/shared/Config/PropManifest.luau`, written by the build |
| Finding the import and working out its scale and turn | `src/server/PropImport.luau`, `src/shared/Logic/PropFit.luau` |
| Drawing the props over the blocks | `src/client/Props.luau`, `src/client/Controllers/PropController.luau` |

To change where a prop goes, edit the attributes on the part in Studio:

| Attribute | Meaning |
|---|---|
| `Prop` | Which prop, or `None` |
| `PropTurn` | Degrees around the upright axis |
| `PropScale` | Stretch along the prop's own width, height and depth |
| `PropCount`, `PropStep` | Several in a row, and how far apart |
| `PropKeep` | The block itself stays visible, as glass and lights do |
| `PropShadow` | `false` for flat things whose shadow nobody would miss. Keeps phones fast |
| `PropExtra` | `true` for what is there in numbers, such as far trees. Phones and tablets leave it out |

A part you want hidden along with a prop gets the tag `PropCover` and the attribute `CoveredBy`.

## Changing or adding models

To add one, put it into `LastStopMotel` (`FILES` in `build.py`) or start another file there. The game takes the list of files from the manifest, so nobody has to import an unchanged file again. To save another import with the project, give it a line in `default.project.json` like the other seven.

Needs Python 3.11, nothing else: Blender itself comes as a Python package.

```
pip install -r tools/props/requirements.txt
python tools/props/get_fonts.py
python tools/props/get_base.py         # the shape the people are made from, public domain
python tools/props/build.py            # everything, about 35 minutes on 4 cores
python tools/props/build.py --file LastStopDetails  # only that file
python tools/props/build.py --only Cars # one set of textures
python tools/props/build.py --join     # put the file together from sets already baked
```

The build stops if a mesh is not fit to ship: more than 6,000 triangles, stray texture coordinates, a sign that stands in front of its own lit letters, or if the exported file does not read back exactly as it was written.
