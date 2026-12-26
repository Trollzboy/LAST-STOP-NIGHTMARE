# The announcement trailer

Two cuts from the same shots, both 1920 x 1080, 24 frames a second, H.264 with stereo sound:

| Cut | Length | For |
|---|---|---|
| `main` | 53 s | The full version, with two cards of text and the scene in the locker |
| `short` | exactly 30 s | The timeline that was asked for: 0-5 intro, 5-12 the job, 12-18.5 who else is there, 18.5-25 run, 25.5-30 the name |

**What it is, and is not.** The place, models, textures, lamps, texts, creature motion, hands, flashlight and most sounds come
from the game's own files. The picture is drawn by Blender from them, not recorded in Roblox Studio: shadows, reflections and
fog look better than Roblox can draw them. If a store page asks for footage of the game itself, record that in Studio.
Nothing under `src` or in `assets` was changed for it.

## Where each thing comes from

| In the film | From |
|---|---|
| Buildings, road, lamps, texts, monitors | `assets/Map.rbxm`, night 5, through `tools/trailer/map.luau` |
| Detailed models | `tools/props` (the same `.blend` files the FBX files are made from) |
| How creatures, ghosts and customers move | `Logic/Figure` and `MotionConfig`, through `tools/trailer/poses.luau` |
| The player's camera, hands and flashlight | the real game, played by `tools/motion/eyes.luau` with `tools/trailer/takes.luau` |
| Light falloff | Roblox's: even, and gone at the end of its range |
| Name at the end | the measures and colours of `src/first/Logo.luau`; its clock runs from 11:48 to midnight |
| Sounds | `assets/audio`, and music made in `tools/trailer/score.py`. No outside recordings |

Made for the film only: camera moves, a few head turns (`bends` in `shots.py`), extra lamps on creatures, the player's arms (a
person's, not a blocky avatar's; the closed hand is the game's own, its pieces melted into one skin), and a light that fails
once at Room 13. The lunge at the end is the film's too: the game has its own [jumpscare](CAST.md#the-jumpscare) since then.

## Rules it keeps

- Nothing flashes: a light fails slowly, once at a time; cuts in the chase are 0.75 s or longer.
- No gore, no real brands, and who the Attendant is stays untold.
- The crickets fall silent before anything is seen, as in the game.

## Making it again

`WORK` is an empty folder. `PY` is a Python with `bpy` 4.5, `GRADE` one with `numpy scipy pillow OpenEXR`, `SOUND` one with
`numpy scipy`.

```bash
python3 tools/props/get_fonts.py && python3 tools/trailer/get_fonts.py
# 1. The .blend files of tools/props/build.py, with their textures folder, go to WORK/models
NIGHT=5 lune run tools/trailer/map assets/Map.rbxm WORK/map.json
python3 tools/trailer/shots.py WORK/takes.json
lune run tools/trailer/poses WORK/takes.json WORK/poses.json
for t in TWalk TScan TRun TDash TLight THide; do
  FPS=24 SCENES=tools/trailer/takes.luau lune run tools/motion/eyes WORK/$t.json $t
done
# 2. Draw and grade. Can be stopped and started again; 877 frames take some hours on four cores without a graphics card
PY=... GRADE=... tools/trailer/render.sh WORK
# 3. Sound and film
SOUND tools/trailer/score.py main WORK/main.wav
GRADE tools/trailer/cut.py main WORK/graded WORK/main.wav trailer.mp4
```

| File | What to change there |
|---|---|
| `edit.py` | order and length of shots, texts on the cards |
| `shots.py` | camera, lamps, who is there, fog, rain |
| `grade.py` | fog, bloom, colour, grain |
| `score.py` | every sound; each hangs on a cut, so it follows `edit.py` |
| `title.py` | cards, name and tagline |

`cut.py --half` makes a small draft, also when only some frames are drawn.

## Known limits

- Drawn 1280 pixels wide (fast shots 1080) and enlarged to 1920; fog, rain, grain and texts are made at full size.
- Hair and cloth do not move by themselves, as in the game.
- The shelves of the store are empty: the shift has just begun.
- Fonts are downloaded from Google Fonts, free for commercial use, and not kept in this repository.
