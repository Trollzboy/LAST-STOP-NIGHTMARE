# Detailed props

48 models made in Blender for this game, with wear, rust, dirt and labels baked into PBR textures. They replace the look of the simple blocks. The blocks stay underneath, invisible, and still do everything else: they stop players, block the Attendant's sight, carry prompts, lights and sounds.

**Until you import the file, the game looks and plays exactly as before.**

## Import them (once, about 5 minutes)

Only you can do this step: meshes and pictures have to be uploaded from your own Roblox account.

1. Build and open the place as usual (`rojo build -o build/LastStop.rbxl`).
2. In Studio choose **File > Import** and pick `assets/props/LastStopProps.fbx`.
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

   White or grey around the pine branches and in the fence is normal in the preview. The game makes it see-through.

4. Press **Import** and wait. A model with everything laid out in rows appears in Workspace. Leave it there and do not rename the pieces.
5. Press **Play**. The Output window should say `[Props] 48 of 48 props in use`, and the rows of props are gone from the world: each one now stands where it belongs.
6. Stop. Right-click the imported model in the Explorer, choose **Save to File**, and save it as `assets/Props.rbxm`. From now on every build includes it, and you can delete the model from Workspace.

If that file does not import, use `LastStopProps.glb` instead: the same props in the other format Studio accepts. It is not in the repository because of its size. I sent it to you separately, and `build.py --join` writes it too.

## If something looks wrong

| What you see | What to do |
|---|---|
| `[Props] No imported props` | The model is not in Workspace, or the pieces were renamed. Their names must start with `LSN_`. |
| `[Props] The pieces have been moved` | Import again with *Insert Using Scene Position* on, and do not move single pieces. |
| `[Props] X is not the shape the game expects` | The file is older than the code. Import the newest one. |
| Right shape but plain grey | The pictures were not uploaded. Check the importer's warnings, and that *Upload to Roblox* was on. |
| You want the block back somewhere | Set that part's attribute `Prop` to `None`. |

A wrong turn or scale in the import does not matter: the game works both out from where the pieces lie.

## What to check in Studio

I could not see any of this in Roblox, only in Blender, so please look at:

- [ ] Every prop stands on the floor, facing the right way, with nothing floating or sunk in.
- [ ] Shelves and refrigerators show products, and fewer of them as customers buy.
- [ ] Doors, sliding doors and the box in your hands move together with their model.
- [ ] Cars arrive, park and leave in one piece, in different colours, with their lamps lit. The dark car is still dark.
- [ ] You can see through the fence, the gate and between the branches.
- [ ] You cannot walk through a prop, and never bump into something you cannot see.
- [ ] Text is readable and never mirrored: pump, register, handbook, time clock, labels.
- [ ] A phone or the device emulator still runs smoothly on the forecourt with two cars. If not, tell me the frame rate.

## How it works

| Part | Where |
|---|---|
| Models and textures, as code | `tools/props/` |
| The file to import | `assets/props/LastStopProps.fbx` |
| Which block gets which prop | Attributes on the map's parts, added by `tools/patch-map-props.luau` |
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

A part you want hidden along with a prop gets the tag `PropCover` and the attribute `CoveredBy`.

## Changing or adding models

Needs Python 3.11, nothing else: Blender itself comes as a Python package.

```
pip install -r tools/props/requirements.txt
python tools/props/get_fonts.py
python tools/props/build.py            # everything, about 20 minutes on 4 cores
python tools/props/build.py --only Cars # one set of textures
python tools/props/build.py --join     # put the file together from sets already baked
```

The build stops if a mesh is not fit to ship: more than 6,000 triangles, stray texture coordinates, or if the exported file does not read back exactly as it was written.
