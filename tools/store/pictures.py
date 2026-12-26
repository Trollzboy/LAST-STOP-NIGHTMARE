"""
The pictures for the page of the game: five thumbnails of 1920 x 1080 and the icon.

They use the stage, lamps, fog and people of the trailer (see docs/TRAILER.md), drawn again in the right shape and finer.

    PYTHON-WITH-BPY  tools/store/pictures.py draw   WORK OUT [name]   minutes for each, without a graphics card
    PYTHON-WITH-EXR  tools/store/pictures.py finish WORK OUT [name]
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "trailer"))
import shots  # noqa: E402

# lens: how much the picture sees from side to side, against the film. logo: middle x, y and width, as shares
PICTURES = {
    "1-station": {"shot": "road", "frame": 96, "lens": 1.0, "logo": (0.5, 0.2, 0.44), "exposure": 4.0},
    "2-customer": {"shot": "back", "frame": 36, "lens": 0.92, "text": "SHE WILL NOT TURN AROUND."},
    "3-guest": {"shot": "late", "frame": 26, "lens": 0.86, "text": "CHECK-IN WAS FORTY YEARS AGO."},
    "4-phone": {"shot": "carrier", "frame": 24, "lens": 0.86, "text": "DO NOT ANSWER IT."},
    "5-locker": {"shot": "search", "frame": 50, "lens": 0.9, "text": "HOLD YOUR BREATH."},
    "icon": {
        "shot": "late", "frame": 24, "size": (1024, 1024), "lens": 0.6, "logo": (0.5, 0.17, 0.84), "raise": 0.75,
        # a light in the fog behind the guest, so that the shape is clear when the icon is small
        "glow": [{"range": 15, "brightness": 9, "color": [0.72, 0.84, 1], "angle": 170, "blend": 1, "at": lambda t: ((-45.75, 5.2, 66), (-45.6, 5.2, 50))}],
    },
}
YARD = {"late": 0.4, "carrier": 0.4}  # the film stands them on the floor of the store. The ground outside is lower
WIDE = 1920 / 804  # the shape the shots were made for


def size(row):
    return row.get("size", (1920, 1080))


def shot_for(row):
    """The shot with a lens that sees as much from side to side as in the film, times `lens`."""
    shot = dict(shots.SHOTS[row["shot"]])
    film, (w, h) = shot["camera"], size(row)
    shape = WIDE / (w / h) * row["lens"]

    def camera(t):
        eye, look, fov, *roll = film(t)
        look = shots.plus(look, (0, row.get("raise", 0), 0))
        return (eye, look, math.degrees(2 * math.atan(math.tan(math.radians(fov) / 2) * shape)), *roll)

    def lower(actor):
        at, down = actor["at"], YARD.get(row["shot"], 0)
        return actor | {"at": lambda t: (lambda p: (p[0], p[1] - down, *p[2:]))(at(t) if callable(at) else at)}

    shot["camera"], shot["blur"] = camera, 0
    shot["actors"] = [lower(a) for a in shot.get("actors", [])]
    if "exposure" in row:
        shot["exposure"] = row["exposure"]
    shot["lamps"] = [*shot.get("lamps", []), *row.get("glow", [])]
    return shot


def draw(work, out, name):
    import stage

    row = PICTURES[name]
    target = os.path.join(os.path.abspath(out), f"{name}_{row['frame']:04d}")
    if os.path.exists(target + ".exr"):  # delete the file to draw it again
        return
    stage.WIDTH, stage.HEIGHT = size(row)
    s = stage.Stage(work, shot_for(row))
    s.prepare(int(os.environ.get("SAMPLES", 48)), float(os.environ.get("SCALE", 1)))
    for i in range(row["frame"] - 1, row["frame"] + 2):
        s.play(i)
    s.draw(row["frame"], target)


def finish(work, out, name):
    import grade
    import numpy as np
    import title
    from PIL import Image

    row = PICTURES[name]
    w, h = size(row)
    grade.WIDTH, grade.HEIGHT = w, h
    shots.SHOTS[name] = shot_for(row)
    c = np.asarray(Image.open(grade.frame((out, out, name, row["frame"]))), np.float32) / 255

    def lay(light, x, y, share):
        """Puts a picture of lights over this one: its middle at x, y, and as wide as a share of the picture."""
        ys, xs = np.where(light.max(-1) > 0.35)
        cx, cy, wide = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, xs.max() - xs.min()
        k = share * w / wide
        box = (cx - x * w / k, cy - y * h / k, cx + (1 - x) * w / k, cy + (1 - y) * h / k)
        ground = [np.asarray(Image.fromarray(light[..., i].astype(np.float32)).transform((w, h), Image.EXTENT, box, Image.BICUBIC)) for i in range(3)]
        return np.clip(np.stack(ground, -1), 0, 1)

    if "logo" in row:
        title.title(0, 60)
        title.STATE["tag"] = title.STATE["tag"] * 0  # the name alone
        light = lay(title.title(6.2, 60), *row["logo"])
        shade = title.glow(light.max(-1), h * 0.03)[..., None]
        c = c * (1 - 0.55 * np.clip(shade * 1.6, 0, 1))
        c = 1 - (1 - c) * (1 - light)
    if "text" in row:
        mask = title.spaced(row["text"], 84, 12)
        light = np.stack([mask] * 3, -1) * title.CREAM
        y = np.linspace(0, 1, h)[:, None, None]
        c = c * (1 - 0.6 * np.clip((y - 0.72) / 0.28, 0, 1))
        wide = np.where(mask > 0.35)[1]
        light = lay(light, 0.5, 0.9, (wide.max() - wide.min()) / title.W)
        c = c * (1 - light.max(-1, keepdims=True)) + light
    im = Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8))
    if name == "icon":
        im.save(os.path.join(out, "LastStop-icon.png"))
        im.resize((150, 150), Image.LANCZOS).save(os.path.join(out, "icon-small.png"))
    else:
        im.save(os.path.join(out, f"LastStop-thumbnail-{name}.jpg"), quality=93)


if __name__ == "__main__":
    what, work, out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    for name in names or PICTURES:
        {"draw": draw, "finish": finish}[what](work, out, name)
        print(what, name, flush=True)
