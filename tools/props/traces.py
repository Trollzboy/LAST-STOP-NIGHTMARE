"""What the crews and the first clerk left behind. Each thing says one fact of docs/STORY.md; docs/CLUES.md lists them.

No paper lies about loose here: loose paper in this game is always a page to pick up.
"""

import math
import random

from art import Card
from bake import Piece, Prop
from cars import AXLE, body, cabin, fittings, wheel
from forecourt import screws
from kit import Mesh, curve, move
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from shade import rgb, surface

WHITE, INK, BRICK = (232, 226, 206, 255), (24, 24, 25, 255), (134, 44, 36, 255)
RED_PEN, HAIR = (160, 32, 26, 255), ((40, 30, 24), (88, 60, 36), (24, 22, 24), (128, 96, 58), (70, 66, 62))
SKIN = ((196, 154, 124), (146, 104, 76), (222, 184, 156), (112, 78, 58), (206, 166, 132))
VEST = (56, 96, 90)  # what the crews wear. Never red
SPLIT = dict(under_metal=0)
MARKER = "PermanentMarker-Regular"


# ------------------------------------------------------------- photographs


def darker(colour, k):
    return tuple(round(c * k) for c in colour)


def person(d, x, floor, tall, skin, hair, top, k=1.0, flat=None):
    """Someone standing, from the front, drawn in pixels. `flat` draws only their outline, in that colour."""
    head = tall * 0.13
    pick = lambda c: flat if flat is not None else c
    grow = 0 if flat is None else tall * 0.02
    wide = tall * 0.17 * k
    y = floor - tall
    for s in (-1, 1):
        d.rectangle([x + s * wide * 0.5 - wide * 0.36 - grow, floor - tall * 0.42, x + s * wide * 0.5 + wide * 0.36 + grow, floor + grow], fill=pick((44, 46, 56)))
        d.line([(x + s * wide * 0.95, y + head * 2.7), (x + s * wide * 1.25, floor - tall * 0.42)], fill=pick(darker(top, 0.86)), width=round(wide * 0.5 + grow * 2))
    d.rounded_rectangle([x - wide - grow, y + head * 2.05 - grow, x + wide + grow, floor - tall * 0.38], radius=wide * 0.5, fill=pick(top))
    if flat is None:
        d.rectangle([x - wide * 0.28, y + head * 2.05, x + wide * 0.28, y + head * 3.0], fill=(206, 200, 186))
    d.rectangle([x - head * 0.32, y + head * 1.5, x + head * 0.32, y + head * 2.4], fill=pick(darker(skin, 0.85)))
    d.ellipse([x - head * 0.95 - grow, y - head * 0.08 - grow, x + head * 0.95 + grow, y + head * 1.95 + grow], fill=pick(hair))
    d.ellipse([x - head * 0.76, y + head * 0.28, x + head * 0.76, y + head * 2.0], fill=pick(skin))
    if flat is None:
        shade = darker(skin, 0.62)
        d.chord([x - head * 0.76, y + head * 0.28, x + head * 0.76, y + head * 2.0], 40, 140, fill=darker(skin, 0.84))
        for s in (-1, 1):
            d.ellipse([x + s * head * 0.31 - head * 0.17, y + head * 0.94, x + s * head * 0.31 + head * 0.17, y + head * 1.16], fill=shade)
        d.line([(x - head * 0.2, y + head * 1.58), (x + head * 0.2, y + head * 1.58)], fill=shade, width=2)
        d.pieslice([x - head * 0.86, y - head * 0.02, x + head * 0.86, y + head * 1.3], 180, 360, fill=hair)


def backdrop(d, w, h, kind, r):
    if kind == "counter":
        d.rectangle([0, 0, w, h], fill=(168, 160, 136))
        for i in range(3):
            y = h * (0.12 + i * 0.17)
            d.rectangle([0, y, w, y + h * 0.13], fill=(74, 50, 34))
            for j in range(11):
                x = j * w / 11
                d.rectangle([x + 2, y + h * 0.03, x + w / 13, y + h * 0.13], fill=r.choice([(190, 150, 60), (70, 100, 130), (150, 50, 44), (96, 120, 84), (180, 174, 156)]))
        d.rectangle([0, h * 0.78, w, h], fill=(104, 104, 98))
    elif kind == "pumps":
        d.rectangle([0, 0, w, h], fill=(26, 32, 46))
        d.rectangle([0, h * 0.1, w, h * 0.2], fill=(140, 44, 38))
        d.rectangle([0, h * 0.2, w, h * 0.23], fill=(232, 226, 200))
        for x in (0.1, 0.8):
            d.rectangle([w * x, h * 0.4, w * (x + 0.13), h * 0.84], fill=(206, 200, 184))
            d.rectangle([w * x, h * 0.62, w * (x + 0.13), h * 0.84], fill=(140, 40, 34))
        d.rectangle([0, h * 0.8, w, h], fill=(62, 64, 68))
    else:  # in front of the store, first light
        d.rectangle([0, 0, w, h], fill=(196, 156, 126))
        d.rectangle([0, h * 0.16, w, h * 0.8], fill=(150, 144, 130))
        d.rectangle([0, h * 0.16, w, h * 0.27], fill=(146, 46, 38))
        for x in (0.06, 0.62):
            d.rectangle([w * x, h * 0.38, w * (x + 0.32), h * 0.66], fill=(222, 200, 142))
        d.rectangle([0, h * 0.8, w, h], fill=(92, 90, 88))


def crew_photo(number, people, kind, gone, sleeve=False):
    """An instant photo. Whoever stood at `gone`, from 0 to 1 across, has been cut out of it with scissors."""
    r = random.Random(number * 7)
    W, H, w, h = 190, 222, 166, 166
    picture = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(picture)
    backdrop(d, w, h, kind, r)
    spots = [(i + 0.5) / (people + 1) for i in range(people + 1)]
    empty = min(range(people + 1), key=lambda i: abs(spots[i] - gone))
    floor = h * 0.93
    for i, x in enumerate(spots):
        if i != empty:
            person(d, x * w + r.uniform(-3, 3), floor + r.uniform(-3, 3), h * r.uniform(0.6, 0.72), r.choice(SKIN), r.choice(HAIR), VEST, r.uniform(0.9, 1.1))
    if sleeve:  # one hand was left: a red sleeve on somebody's shoulder
        near = spots[empty + 1 if empty + 1 < len(spots) else empty - 1] * w
        d.line([(spots[empty] * w, floor - h * 0.44), (near + w * 0.05, floor - h * 0.47)], fill=(150, 30, 24), width=18)
        d.ellipse([near + w * 0.03, floor - h * 0.52, near + w * 0.12, floor - h * 0.42], fill=(214, 200, 186))
    picture = picture.filter(ImageFilter.GaussianBlur(1.1))
    grain = Image.effect_noise((w, h), 26).convert("RGB")
    picture = Image.blend(picture, ImageChops.overlay(picture, grain), 0.6)
    faded = Image.blend(picture, Image.new("RGB", (w, h), (176, 146, 104)), 0.2 + 0.016 * (15 - number))
    edge = Image.new("L", (w, h), 0)
    ImageDraw.Draw(edge).ellipse([-w * 0.2, -h * 0.2, w * 1.2, h * 1.2], fill=255)
    faded = Image.composite(faded, Image.eval(faded, lambda v: round(v * 0.55)), edge.filter(ImageFilter.GaussianBlur(26)))
    card = Image.new("RGBA", (W, H), (226, 220, 200, 255))
    card.paste(faded, (12, 12))
    cut = Image.new("L", (W, H), 255)
    person(ImageDraw.Draw(cut), 12 + spots[empty] * w, 12 + floor, h * 0.7, SKIN[0], HAIR[0], VEST, 1.15, flat=0)
    ImageDraw.Draw(cut).rectangle([0, 12 + h, W, H], fill=255)  # the caption is left whole
    rim = ImageChops.subtract(cut.filter(ImageFilter.MaxFilter(5)), cut)
    card.paste((240, 236, 222, 255), (0, 0), rim)  # the white edge of cut paper
    card.putalpha(cut)
    return card


NIGHTS = (2, 1, 3, 5, 2, 4, 1, 3, 7, 2, 5, 4, 6, 1, 4)  # of crews 1 to 15. The tape log says the last four


def crews():
    K = 190
    board = Card(7.2, 4.4, (92, 62, 38, 255), K)
    grain = random.Random(2)
    for _ in range(420):  # wood
        y, x = grain.uniform(0, 4.4), grain.uniform(-1, 7)
        board.rect(x, y, grain.uniform(0.6, 3.2), 0.012, fill=grain.choice([(80, 52, 32, 255), (104, 72, 45, 255), (86, 57, 35, 255)]))
    board.text(3.6, 0.33, "OUR NIGHT CREWS", 0.42, (214, 190, 132, 255), "Anton-Regular")

    def pinned(image, x, y, turn):
        turned = image.rotate(turn, expand=True, resample=Image.BICUBIC)
        shade = Image.new("RGBA", turned.size, (14, 8, 4, 0))
        shade.putalpha(turned.split()[3].filter(ImageFilter.GaussianBlur(4)).point(lambda v: v // 2))
        at = (round(x * K - turned.width / 2), round(y * K - turned.height / 2))
        board.image.alpha_composite(shade, (at[0] + 5, at[1] + 7))
        board.image.alpha_composite(turned, at)
        board.circle(x, y - 0.5, 0.045, fill=(186, 158, 84, 255))

    r = random.Random(16)
    people = (3, 2, 3, 2, 4, 3, 1, 4, 4, 3, 2, 4, 3, 2, 3)
    kinds = ("counter", "pumps", "dawn")
    for i in range(15):
        x, y = 0.72 + (i % 6) * 1.15, 1.2 + (i // 6) * 1.27
        turn = r.uniform(-4, 4)
        if i + 1 == 9:  # taken down: it is the photograph found on Night 5
            board.rect(x - 0.48, y - 0.55, 0.96, 1.1, fill=(124, 92, 60, 255))
            board.circle(x, y - 0.5, 0.045, fill=(186, 158, 84, 255))
            board.text(x, y + 0.42, "9", 0.24, RED_PEN, MARKER)
            continue
        image = crew_photo(i + 1, people[i], kinds[(i * 2 + i // 3) % 3], (0.9, 0.1, 0.9, 0.5)[i % 4], sleeve=i + 1 == 12)
        words = Card(1.0, 1.17, (0, 0, 0, 0), K)
        words.text(0.5, 1.03, f"Crew {i + 1}", 0.16, RED_PEN, MARKER)
        image.alpha_composite(words.image.resize(image.size))
        pinned(image, x, y, turn)
    # The next one: a brass frame, already on the wall
    x, y = 0.72 + 4 * 1.15, 3.74
    board.rect(x - 1.56, y - 0.6, 3.12, 1.2, fill=(150, 122, 62, 255), r=0.04)
    board.rect(x - 1.47, y - 0.51, 2.94, 1.02, fill=(30, 26, 22, 255))
    board.text(x, y + 0.02, "Crew 16", 0.44, RED_PEN, MARKER)
    surface("crew_board", rgb(92, 62, 38), rough=0.45, wear=0, grime=0.3, scratches=0.15, dust=0.1, edge=0.01, grain=0.0015, seed=801, pictures=[
        dict(image=board.finish("crews"), at=(0, 0, 0.05), size=(7.2, 4.4, 0.2))])
    surface("crew_frame", rgb(66, 42, 26), rough=0.4, wear=0.35, under=rgb(130, 96, 62), grime=0.4, dust=0.4, seed=802, **SPLIT)
    surface("brass", rgb(168, 138, 70), rough=0.32, metal=0.95, wear=0.1, grime=0.4, scratches=0.4, seed=803)
    m, d = Mesh(), Mesh()
    m.box((0, 0, -0.02), (7.2, 4.4, 0.1), "crew_board")
    for y0 in (-2.26, 2.26):
        m.box((0, y0, 0), (7.56, 0.2, 0.18), "crew_frame", chamfer=0.03)
    for x0 in (-3.68, 3.68):
        m.box((x0, 0, 0), (0.2, 4.4, 0.18), "crew_frame", chamfer=0.03)
    photos = Piece("CrewPhotos", m, d, density=1.0)

    # The first clerk. The sun has taken his face; someone took his name; and somebody still dusts the glass
    K = 420
    c = Card(1.6, 2.3, (222, 212, 184, 255), K)
    c.rect(0, 0, 1.6, 0.42, fill=BRICK)
    c.text(0.8, 0.14, "EMPLOYEE", 0.2, WHITE, "Anton-Regular", fit=1.3)
    c.text(0.8, 0.32, "OF THE MONTH", 0.13, WHITE, "Anton-Regular", fit=1.3)
    face = Image.new("RGB", (round(1.2 * K), round(1.3 * K)), (150, 148, 132))
    d2 = ImageDraw.Draw(face)
    w, h = face.size
    for i in range(6):
        d2.rectangle([0, h * i / 6, w, h * i / 6 + 4], fill=(134, 132, 118))
    d2.rounded_rectangle([w * 0.1, h * 0.64, w * 0.9, h * 1.3], radius=w * 0.16, fill=(146, 34, 28))  # ours were never red
    d2.polygon([(w * 0.36, h * 0.63), (w * 0.64, h * 0.63), (w * 0.5, h * 0.86)], fill=(216, 208, 190))
    d2.polygon([(w * 0.47, h * 0.72), (w * 0.53, h * 0.72), (w * 0.55, h), (w * 0.45, h)], fill=(30, 28, 30))
    d2.rectangle([w * 0.42, h * 0.5, w * 0.58, h * 0.68], fill=(190, 152, 126))
    d2.ellipse([w * 0.31, h * 0.17, w * 0.69, h * 0.6], fill=(206, 168, 140))
    d2.ellipse([w * 0.27, h * 0.09, w * 0.73, h * 0.3], fill=(142, 32, 27))
    d2.rectangle([w * 0.3, h * 0.22, w * 0.7, h * 0.28], fill=(28, 26, 27))
    d2.polygon([(w * 0.28, h * 0.27), (w * 0.72, h * 0.27), (w * 0.66, h * 0.33), (w * 0.34, h * 0.33)], fill=(20, 19, 20))
    d2.rectangle([w * 0.62, h * 0.82, w * 0.82, h * 0.89], fill=(224, 218, 200))
    face = face.filter(ImageFilter.GaussianBlur(2.2))
    sun = Image.new("L", face.size, 0)
    ImageDraw.Draw(sun).ellipse([w * 0.27, h * 0.27, w * 0.73, h * 0.66], fill=250)
    face = Image.composite(Image.new("RGB", face.size, (240, 232, 208)), face, sun.filter(ImageFilter.GaussianBlur(24)))
    face = Image.blend(face, Image.new("RGB", face.size, (214, 186, 140)), 0.16)
    c.image.paste(face, (round(0.2 * K), round(0.5 * K)))
    c.rect(0.2, 1.86, 1.2, 0.3, fill=(160, 132, 70, 255), r=0.02)
    c.text(0.28, 2.02, "W. H", 0.2, (44, 32, 18, 255), "Anton-Regular", "lm")
    for _ in range(44):
        x, y = r.uniform(0.62, 1.32), r.uniform(1.92, 2.12)
        c.draw.line([(x * K, y * K), ((x + r.uniform(-0.16, 0.16)) * K, (y + r.uniform(-0.05, 0.05)) * K)], fill=r.choice([(196, 170, 104, 255), (120, 96, 48, 255), (208, 184, 120, 255)]), width=4)
    c.text(0.8, 2.24, "OCTOBER 1989", 0.1, INK, "ArchivoBlack-Regular")
    surface("clerk", rgb(222, 212, 184), rough=0.08, wear=0, grime=0.04, runs=0, dust=0, scratches=0, grain=0, tone=0.03, edge=0.01, seed=811, pictures=[
        dict(image=c.finish("clerk"), at=(0, 0, 0.02), size=(1.6, 2.3, 0.2), rough=0.08)])
    m = Mesh()
    m.box((0, 0, -0.03), (1.6, 2.3, 0.08), "clerk")
    for y0 in (-1.24, 1.24):
        m.box((0, y0, 0), (1.9, 0.18, 0.15), "brass", chamfer=0.03)
    for x0 in (-0.875, 0.875):
        m.box((x0, 0, 0), (0.15, 2.3, 0.15), "brass", chamfer=0.03)
    clerk = Piece("ClerkFrame", m, density=1.5)
    return [Prop("CrewPhotos", photos), Prop("ClerkFrame", clerk)]


# --------------------------------------------------------------- belongings


def shoe():
    """A canvas shoe, its toe towards -Z, its middle at the origin."""
    m, d = Mesh(), Mesh()
    # Along the shoe: z, half width, how high the cloth goes
    shape = ((-0.6, 0.09, -0.06), (-0.55, 0.15, 0.0), (-0.42, 0.2, 0.03), (-0.24, 0.205, 0.07), (-0.06, 0.18, 0.15), (0.08, 0.165, 0.2), (0.3, 0.17, 0.21), (0.48, 0.15, 0.24), (0.57, 0.1, 0.23))
    sole = [(w + 0.018, z * 1.02) for z, w, _ in shape]
    ring = lambda k, y: [(x * k, y, z) for x, z in sole] + [(-x * k, y, z) for x, z in reversed(sole)]
    m.loft([ring(0.96, -0.24), ring(1, -0.21), ring(1, -0.12), ring(0.97, -0.1)], "shoe_sole")
    rings = []
    for z, w, t in shape:
        low = -0.13
        side = lambda s: [(s * w, low), (s * w * 1.0, low + (t - low) * 0.45), (s * w * 0.86, low + (t - low) * 0.8), (s * w * 0.5, t)]
        rings.append([(x, y, z) for x, y in side(1) + side(-1)[::-1]])
    m.loft(rings, "shoe_cloth")
    cap = [[(x * 1.02, y + 0.008, z - 0.008) for x, y, z in r] for r in rings[:3]]
    m.loft(cap, "shoe_sole")
    # Where the foot went in
    oval = lambda k, y: [(math.cos(a) * 0.125 * k, y + 0.035 * math.sin(a) + 0.02 * math.cos(a) ** 2, 0.27 + math.sin(a) * 0.235 * k) for a in [math.tau * i / 14 for i in range(14)]][::-1]
    m.loft([oval(1.0, 0.18), oval(1.1, 0.225), oval(1.0, 0.24), oval(0.86, 0.222)], "shoe_cloth", caps=False)
    m.loft([oval(0.92, 0.19), oval(0.9, 0.224)], "shoe_dark")
    with m.at(0, 0.17, 0.02, rx=-24):
        m.box((0, 0.03, 0.0), (0.17, 0.035, 0.24), "shoe_cloth", chamfer=0.01)
    for i in range(4):
        z, y = -0.27 + i * 0.08, 0.085 + i * 0.036
        d.tube([(-0.12, y - 0.015, z), (0, y + 0.012, z + 0.012), (0.12, y - 0.015, z)], 0.014, "shoe_lace", n=5)
    m.tube(curve([(0.02, 0.2, -0.02), (0.13, 0.17, -0.06), (0.22, 0.0, -0.1), (0.25, -0.2, -0.04), (0.36, -0.235, 0.08)], 2), 0.013, "shoe_lace", n=4)
    m.tube(curve([(-0.02, 0.2, -0.02), (-0.12, 0.17, 0.0), (-0.2, 0.02, 0.05), (-0.22, -0.2, 0.12)], 2), 0.013, "shoe_lace", n=4)
    return Piece("Shoe", m, d, reach=0.05, density=2.4)


def belongings():
    cloth = lambda size, deep: dict(pattern=lambda g: (None, g.noise(size, detail=3)), pattern_depth=deep)
    surface("shoe_sole", rgb(206, 198, 176), rough=0.7, wear=0.1, under=rgb(150, 140, 120), grime=0.6, seed=821, **SPLIT)
    surface("shoe_cloth", rgb(184, 140, 52), rough=0.95, wear=0.2, under=rgb(206, 180, 120), grime=0.45, dust=0.2, scratches=0, seed=822, **SPLIT, **cloth(60.0, 0.008))
    surface("shoe_dark", rgb(26, 24, 24), rough=1.0, wear=0, seed=823)
    surface("shoe_lace", rgb(214, 208, 190), rough=0.9, wear=0, grime=0.4, seed=824)
    pair = shoe()

    # Somebody's jacket, folded with great care
    patch = Card(0.62, 0.2, (206, 198, 176, 255), 600)
    patch.rect(0.015, 0.015, 0.59, 0.17, outline=(150, 44, 36, 255), line=0.012)
    patch.text(0.31, 0.105, "DANA", 0.15, (34, 40, 74, 255), "Pacifico-Regular")
    surface("denim", rgb(86, 110, 144), rough=0.95, wear=0.28, under=rgb(128, 146, 168), grime=0.3, dust=0.1, scratches=0, seed=831, **SPLIT, pictures=[
        dict(image=patch.finish("patch"), at=(0.36, 0.1, -0.1), size=(0.56, 0.18, 0.2), facing="+y")], **cloth(70.0, 0.006))
    surface("lining", rgb(150, 122, 84), rough=1.0, wear=0, grime=0.3, seed=832, **cloth(26.0, 0.03))
    m, d = Mesh(), Mesh()

    def fold(w, l, y0, y1, at=(0, 0), turn=0.0, mat="denim", sag=0.02, seed=0):
        """One layer of cloth: square-ish, its edge rolled round and never quite straight."""
        r = random.Random(seed)
        off = [r.uniform(-0.022, 0.022) for _ in range(28)]
        rings = []
        for y, k in ((y0, 0.93), (y0 + (y1 - y0) * 0.25, 1.0), (y0 + (y1 - y0) * 0.75, 1.0), (y1, 0.92)):
            loop = []
            for i in range(28):
                a = math.tau * i / 28
                x = math.copysign(abs(math.cos(a)) ** 0.42, math.cos(a)) * (w * k + off[i])
                z = math.copysign(abs(math.sin(a)) ** 0.42, math.sin(a)) * (l * k + off[-i])
                loop.append((x, y - sag * (abs(x) / w) ** 3 + 0.012 * math.sin(x * 5 + seed) * math.cos(z * 6), z))
            rings.append(loop[::-1])
        with m.at(at[0], 0, at[1], ry=turn):
            m.loft(rings, mat)

    fold(0.8, 0.56, -0.2, -0.09, seed=1)
    fold(0.77, 0.55, -0.095, 0.0, at=(0.02, 0.01), turn=2, seed=2)
    fold(0.79, 0.53, -0.005, 0.09, at=(-0.01, 0), turn=-1.5, seed=3)
    # The sleeves, laid across the front, and the collar with its lining showing
    fold(0.42, 0.15, 0.075, 0.145, at=(-0.3, 0.24), turn=8, seed=4, sag=0.01)
    fold(0.42, 0.15, 0.08, 0.155, at=(0.3, 0.22), turn=-9, seed=5, sag=0.01)
    fold(0.33, 0.14, 0.075, 0.125, at=(0, -0.36), mat="lining", seed=6, sag=0.0)
    for x in (-1, 1):
        with m.at(x * 0.27, 0.135, -0.3, ry=x * 38, rz=x * -6):
            m.prism([(-0.13, -0.15), (0.13, -0.15), (0.1, 0.1), (0.0, 0.18), (-0.12, 0.08)], -0.022, 0.022, "denim", axis="y")
    d.tube([(0.0, 0.1, -0.2), (0.0, 0.105, 0.0), (0.0, 0.1, 0.1)], 0.014, "brass_small", n=4)
    for x, z in ((-0.62, 0.28), (0.62, 0.27)):
        d.cylinder((x, 0.13, z), (x, 0.155, z), 0.03, "brass_small", n=8)
    surface("brass_small", rgb(150, 124, 66), rough=0.35, metal=0.9, wear=0, grime=0.5, seed=833)
    jacket = Piece("FoldedJacket", m, d, density=1.7)

    # A blanket on the floor, its end thrown back by whoever got up. Pale wool, or it is a dark patch in that corner.
    # Ridges and a thick edge, or the light of a room that is lit from the side slides right over it.
    WOOL, BAND = rgb(206, 196, 166), rgb(70, 92, 96)

    def stripes(g):
        band = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", g.z, 2.05)), 0.16, 0.18)
        thin = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", g.z, 1.62)), 0.04, 0.055)
        weave = g.noise(46.0, detail=2)
        return g.mix(BAND, WOOL, band * thin), weave

    surface("blanket", WOOL, rough=1.0, wear=0, grime=0.2, dust=0.1, scratches=0, seed=841, pattern=stripes, pattern_depth=0.02)
    surface("blanket_back", rgb(164, 152, 122), rough=1.0, wear=0, grime=0.3, seed=842, **cloth(46.0, 0.02))
    m = Mesh()

    def ridge(x, z, at, lean, tall, wide):
        """A fold running along the blanket, higher towards the end that was thrown back."""
        away = (x - at - lean * z) / wide
        return tall * math.exp(-away * away) * (0.45 + 0.55 * min(1, max(0, (2.4 - z) / 3.4)))

    def cloth_y(x, z):
        flat = 0.055 + 0.012 * math.sin(x * 4.1 + z * 1.3) + 0.014 * math.sin(z * 2.3 - x * 1.7)
        return flat + ridge(x, z, -0.55, 0.16, 0.13, 0.13) + ridge(x, z, 0.12, -0.12, 0.1, 0.11) + ridge(x, z, 0.8, 0.1, 0.15, 0.14)

    N, L = 27, 13
    side = lambda i: -1.3 + 2.6 * i / (N - 1)
    rows = []
    for j in range(L):
        z = -1.7 + 4.6 * j / (L - 1)
        row = [(side(i) + 0.05 * math.sin(z * 2.2), cloth_y(side(i), z), z + 0.05 * math.sin(i * 0.5)) for i in range(N)]
        # The edge turns down to the floor on both sides, so it has a thickness
        rows.append([(row[0][0] - 0.03, 0.0, row[0][2])] + row + [(row[-1][0] + 0.03, 0.0, row[-1][2])])
    foot = [(x, 0.0, z + 0.03) for x, _, z in rows[-1]]
    m.loft((rows + [foot])[::-1], "blanket", caps=False, closed=False)
    # The end that was thrown back: over itself in a soft roll, showing the other side
    thrown = []
    for z, up in ((-1.62, 0.02), (-1.86, 0.06), (-1.93, 0.16), (-1.8, 0.24), (-1.45, 0.2), (-1.05, 0.13), (-0.8, 0.07), (-0.78, 0.0)):
        thrown.append([(side(i) + 0.05 * math.sin(z * 2.2) + 0.03 * math.sin(i * 0.8), up + max(0, cloth_y(side(i), z) - 0.055) * (0.9 if up > 0.05 else 0.4), z + 0.12 * math.sin(i * 0.33 + 1)) for i in range(N)])
    m.loft(thrown, "blanket_back", caps=False, closed=False)
    blanket = Piece("Blanket", m, density=0.7, cut=False)

    # Mugs. The station's, and one that is older than all of them
    logo = Card(0.4, 0.3, (0, 0, 0, 0), 500)
    logo.text(0.2, 0.085, "LAST", 0.105, BRICK, "Anton-Regular")
    logo.text(0.2, 0.215, "STOP", 0.105, BRICK, "Anton-Regular")
    surface("mug_white", rgb(214, 208, 192), rough=0.2, wear=0.05, under=rgb(150, 130, 110), grime=0.35, dust=0, seed=851, **SPLIT, pictures=[
        dict(image=logo.finish("mug"), at=(0, 0, 0.23), size=(0.3, 0.24, 0.12), facing="+z")])
    surface("mug_red", rgb(122, 30, 25), rough=0.22, wear=0.55, under=rgb(30, 28, 30), grime=0.4, dust=0, seed=852, **SPLIT)
    surface("mug_rim", rgb(34, 32, 36), rough=0.3, wear=0.3, under=rgb(110, 106, 102), seed=853, **SPLIT)
    surface("coffee", rgb(34, 20, 12), rough=0.06, wear=0, grain=0, dust=0, grime=0, seed=854)
    mugs = []
    for name, side, rim in (("Mug", "mug_white", "mug_white"), ("MugRed", "mug_red", "mug_rim")):
        m = Mesh()
        m.lathe([(0.17, -0.24), (0.2, -0.22), (0.215, 0.2)], side, n=16)
        m.lathe([(0.212, 0.195), (0.225, 0.22), (0.215, 0.24), (0.19, 0.225), (0.185, 0.14)], rim, n=16)
        m.lathe([(0.187, 0.135), (0.186, 0.145), (0.01, 0.146)], "coffee", n=16)
        m.tube(curve([(0.2, 0.13, 0), (0.34, 0.14, 0), (0.37, 0.0, 0), (0.33, -0.12, 0), (0.19, -0.14, 0)], 3), 0.032, side, n=6)
        mugs.append(Prop(name, Piece(name, m, density=2.6)))

    # An oil lantern. Its glass is a part of the map, because that is what glows
    surface("lantern_tin", rgb(52, 60, 56), rough=0.5, metal=0.3, wear=0.4, rust=0.55, grime=0.5, seed=861)
    m = Mesh()
    m.lathe([(0.3, -0.75), (0.34, -0.72), (0.34, -0.5), (0.28, -0.42), (0.13, -0.38), (0.13, -0.3), (0.2, -0.28), (0.2, -0.24)], "lantern_tin", n=14)
    m.lathe([(0.2, 0.3), (0.22, 0.34), (0.14, 0.4), (0.13, 0.52), (0.18, 0.55), (0.1, 0.62)], "lantern_tin", n=14)
    for s in (-1, 1):
        m.tube(curve([(s * 0.3, -0.5, 0), (s * 0.38, -0.2, 0), (s * 0.38, 0.25, 0), (s * 0.16, 0.5, 0)], 3), 0.035, "lantern_tin", n=6)
    for a in range(4):
        x, z = math.cos(math.tau * (a + 0.5) / 4) * 0.23, math.sin(math.tau * (a + 0.5) / 4) * 0.23
        m.cylinder((x, -0.27, z), (x, 0.33, z), 0.014, "lantern_tin", n=4)
    m.tube(curve([(-0.38, 0.2, 0), (-0.36, 0.6, 0.02), (0, 0.78, 0.04), (0.36, 0.6, 0.02), (0.38, 0.2, 0)], 4), 0.016, "lantern_tin", n=5)
    lantern = Piece("Lantern", m, density=1.8)

    # Packed, on the last night
    tag = Card(0.62, 0.36, (212, 196, 154, 255), 500)
    tag.circle(0.07, 0.18, 0.03, fill=(60, 44, 30, 255))
    tag.text(0.36, 0.12, "W. HALE", 0.13, INK, MARKER)
    tag.text(0.36, 0.26, "home", 0.14, RED_PEN, MARKER)
    surface("leather", rgb(104, 66, 40), rough=0.5, wear=0.4, under=rgb(160, 122, 84), grime=0.5, dust=0.15, scratches=0.8, seed=871, **SPLIT, **cloth(24.0, 0.01))
    surface("strap", rgb(62, 40, 26), rough=0.45, wear=0.4, under=rgb(126, 92, 62), grime=0.4, scratches=0.4, seed=872, **SPLIT)
    surface("tag_card", rgb(212, 196, 154), rough=0.8, wear=0, grime=0.3, dust=0, seed=873, pictures=[
        dict(image=tag.finish("home"), at=(0.0, 0.0, 0.0), size=(0.62, 0.36, 0.7))])
    m, d = Mesh(), Mesh()
    m.box((0, -0.08, 0), (2.4, 1.6, 0.7), "leather", chamfer=0.07)
    d.box((0, -0.08, 0.02), (2.42, 1.62, 0.03), "strap")
    for x in (-0.68, 0.68):
        m.box((x, -0.08, 0), (0.2, 1.64, 0.74), "strap", chamfer=0.02)
        d.box((x, 0.32, 0.38), (0.28, 0.24, 0.03), "brass_small")
    for x in (-1.12, 1.12):
        for y in (-0.8, 0.64):
            for z in (-0.28, 0.28):
                m.box((x, y, z), (0.22, 0.22, 0.2), "strap", chamfer=0.04)
    m.tube(curve([(-0.3, 0.72, 0), (-0.26, 0.86, 0), (0.26, 0.86, 0), (0.3, 0.72, 0)], 4), 0.045, "strap", n=6)
    case = Piece("SuitcaseBody", m, d, density=1.2)
    t = Mesh()
    t.box((0, 0, 0), (0.62, 0.36, 0.02), "tag_card")
    label = Piece("SuitcaseTag", t, density=3.0)
    suitcase = Prop("Suitcase", [(case, move()), (label, move(0.1, 0.4, 0.4, rz=-8))])

    # Everything the cameras saw, kept in order, with room for one more
    surface("tape_box", rgb(26, 26, 28), rough=0.4, wear=0.2, under=rgb(80, 80, 82), dust=0.45, grime=0.3, seed=881, **SPLIT)
    surface("tape_wood", rgb(84, 60, 40), rough=0.55, wear=0.35, under=rgb(140, 108, 76), grime=0.45, dust=0.5, seed=882, **SPLIT)
    m, d = Mesh(), Mesh()
    for y in (-0.8, 0.8):
        m.box((0, y, 0), (5.9, 0.12, 0.8), "tape_wood", chamfer=0.015)
    for x in (-2.89, -1.445, 0, 1.445, 2.89):
        m.box((x, 0, 0), (0.12, 1.5, 0.78), "tape_wood")
    m.box((0, 0, -0.37), (5.8, 1.5, 0.05), "tape_wood")
    pushed = random.Random(8)
    for i in range(16):
        x, y, out = -2.17 + (i // 4) * 1.445, 0.43 - (i % 4) * 0.33, pushed.uniform(-0.03, 0.05)
        c = Card(1.2, 0.25, (214, 206, 184, 255), 300)
        if i == 15:  # tonight's
            c.text(0.6, 0.13, "CREW 16", 0.2, RED_PEN, MARKER)
        else:
            nights = NIGHTS[i]
            c.rect(0, 0, 1.2, 0.035, fill=(60, 84, 120, 255))
            c.text(0.04, 0.145, f"CREW {i + 1}", 0.155, RED_PEN, MARKER, "lm")
            c.text(1.17, 0.15, f"{nights} night{'s' if nights > 1 else ''}", 0.105, INK, MARKER, "rm")
        # Each label is its own thin sheet, so one material need not hold sixteen pictures
        surface(f"tape_label{i}", rgb(214, 206, 184), rough=0.7, wear=0, grime=0.35, dust=0.1, scratches=0.1, grain=0, seed=890 + i, pictures=[
            dict(image=c.finish(f"tape{i}"), at=(x, y, 0.36), size=(1.2, 0.25, 0.12))])
        m.box((x, y, 0.02 + out), (1.26, 0.3, 0.68), "tape_box", chamfer=0.012)
        m.box((x, y, 0.363 + out), (1.2, 0.25, 0.012), f"tape_label{i}")
    shelf = Piece("TapeShelf", m, d, density=2.0)
    return [
        Prop("Shoe", pair), Prop("FoldedJacket", jacket), Prop("Blanket", blanket), *mugs, Prop("Lantern", lantern), suitcase, Prop("TapeShelf", shelf),
    ]


# ------------------------------------------------ boards without their words: those are written by the map or the game


def roadside():
    def slanted(g):
        k = g.fract((g.x + g.y) / 1.3)
        return g.mix(rgb(206, 198, 180), rgb(190, 92, 34), g.smooth(g.math("ABSOLUTE", k - 0.5), 0.23, 0.26)), None

    surface("barrier_stripe", rgb(200, 150, 100), rough=0.5, wear=0.35, under=rgb(140, 124, 104), rust=0.12, grime=0.6, runs=0.7, scratches=0.5, seed=901, pattern=slanted, **SPLIT)
    surface("barrier_steel", rgb(120, 122, 120), rough=0.5, metal=0.6, wear=0.2, rust=0.7, grime=0.5, splash=(0, 1.2), seed=902)
    surface("barrier_plate", rgb(206, 200, 184), rough=0.5, wear=0.2, under=rgb(140, 136, 128), rust=0.4, grime=0.5, runs=0.7, seed=903, **SPLIT)
    surface("barrier_lamp", rgb(196, 150, 40), rough=0.5, wear=0.3, under=rgb(110, 100, 80), grime=0.5, seed=904, **SPLIT)
    surface("bag", rgb(150, 128, 92), rough=1.0, wear=0, grime=0.7, seed=905, pattern=lambda g: (None, g.noise(30.0, detail=2)), pattern_depth=0.02)
    m, d = Mesh(), Mesh()
    for x in (-3.3, 3.3):
        m.box((x, 2.6, 0), (0.24, 5.0, 0.24), "barrier_steel", chamfer=0.02)
        m.box((x, 0.12, 0), (0.24, 0.22, 2.5), "barrier_steel", chamfer=0.02)
        for s in (-1, 1):
            m.tube([(x, 1.3, 0), (x, 0.2, s * 0.95)], 0.05, "barrier_steel", n=5)
        with m.at(x, 0.36, 0.72 * (1 if x > 0 else -1), ry=20):  # what is left of the sandbags
            m.loft([[(math.cos(a) * 0.52 * k, y, math.sin(a) * 0.3 * k) for a in [math.tau * i / 10 for i in range(10)]][::-1] for y, k in ((-0.14, 0.8), (-0.06, 1), (0.06, 0.98), (0.14, 0.7))], "bag")
    for y in (1.1, 2.35):
        m.box((0, y, 0.16), (8.4, 0.72, 0.1), "barrier_stripe", chamfer=0.02)
        m.box((0, y, -0.16), (8.4, 0.72, 0.1), "barrier_stripe", chamfer=0.02)
    m.box((0, 4.15, 0), (6.8, 2.1, 0.44), "barrier_plate", chamfer=0.03)
    screws(d, [(x, y, 0.22) for x in (-3.1, 3.1) for y in (3.35, 4.95)], r=0.06, mat="barrier_steel")
    m.box((3.0, 5.36, 0), (0.44, 0.32, 0.44), "barrier_lamp", chamfer=0.03)
    barrier = Piece("RoadBarrier", m, d)

    surface("town_green", rgb(34, 78, 58), rough=0.5, wear=0.22, under=rgb(150, 152, 146), under_metal=0.5, rust=0.35, grime=0.45, runs=0.6, scratches=0.4, seed=911)
    surface("town_back", rgb(126, 128, 124), rough=0.45, metal=0.7, wear=0.1, rust=0.4, grime=0.5, runs=0.4, seed=912)
    surface("town_edge", rgb(206, 202, 186), rough=0.5, wear=0.3, under=rgb(140, 138, 130), grime=0.45, seed=913, **SPLIT)
    surface("town_post", rgb(112, 92, 68), rough=0.9, wear=0.35, under=rgb(150, 128, 98), grime=0.6, splash=(0, 1.4), seed=914, **SPLIT, pattern=lambda g: (None, g.noise(2.0, at=g.stretched(9.0, 0.6, 9.0), detail=5)), pattern_depth=0.05)
    m, d = Mesh(), Mesh()
    for x in (-2.9, 2.9):
        m.box((x, 3.7, -0.24), (0.5, 7.5, 0.36), "town_post", chamfer=0.04)
    m.box((0, 5.4, 0.0), (8.4, 3.6, 0.1), "town_green")
    m.box((0, 5.4, -0.055), (8.36, 3.56, 0.02), "town_back")
    for y in (3.72, 7.08):
        d.box((0, y, 0.055), (8.1, 0.1, 0.01), "town_edge")
    for x in (-4.0, 4.0):
        d.box((x, 5.4, 0.055), (0.1, 3.4, 0.01), "town_edge")
    r = random.Random(4)
    for x, y in ((-3.3, 4.2), (3.4, 6.7), (2.6, 4.1)):  # hunters shoot at signs everywhere
        d.cylinder((x, y, 0.04), (x, y, 0.066), 0.09 * r.uniform(0.8, 1.2), "town_back", n=9)
    screws(d, [(x, y, 0.05) for x in (-2.9, 2.9) for y in (4.2, 6.6)], r=0.08, mat="town_back")
    town = Piece("TownSign", m, d)

    # A whiteboard in the backroom. What was written for fifteen crews before never quite came off
    ghosts = Card(5.0, 2.9, (0, 0, 0, 0), 150)
    for line, x, y, tall in (("CREW 15", 1.2, 0.5, 0.4), ("Crew 13. Well done.", 2.9, 1.15, 0.36), ("four nights", 3.6, 0.55, 0.3), ("I am sorry.", 1.5, 1.8, 0.34), ("keep the counter", 3.1, 2.4, 0.36)):
        ghosts.text(x, y, line, tall, (176, 60, 52, 34), MARKER)
    for _ in range(26):  # wiped with a sleeve
        x, y = r.uniform(0.2, 4.2), r.uniform(0.3, 2.6)
        ghosts.draw.line([(x * 150, y * 150), ((x + r.uniform(0.4, 1.1)) * 150, (y + r.uniform(-0.12, 0.12)) * 150)], fill=(150, 120, 116, 12), width=26)
    surface("white", rgb(206, 206, 198), rough=0.16, wear=0, grime=0.25, runs=0.05, dust=0.05, scratches=0.35, grain=0, edge=0.01, seed=921, pictures=[
        dict(image=ghosts.finish("ghosts"), at=(0, 0, 0.05), size=(5.0, 2.9, 0.2))])
    surface("alloy", rgb(150, 152, 150), rough=0.4, metal=0.85, wear=0, grime=0.4, scratches=0.5, seed=922)
    surface("pen", rgb(150, 30, 26), rough=0.4, wear=0.05, under=rgb(90, 60, 60), seed=923, **SPLIT)
    surface("felt", rgb(70, 66, 62), rough=1.0, wear=0, grime=0.6, seed=924)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (5.0, 2.9, 0.08), "white")
    for y in (-1.5, 1.5):
        m.box((0, y, 0.01), (5.24, 0.12, 0.14), "alloy", chamfer=0.02)
    for x in (-2.56, 2.56):
        m.box((x, 0, 0.01), (0.12, 2.9, 0.14), "alloy", chamfer=0.02)
    m.box((0, -1.53, 0.17), (2.6, 0.04, 0.28), "alloy")
    m.cylinder((0.35, -1.475, 0.18), (0.95, -1.475, 0.2), 0.045, "pen", n=8)
    m.box((-0.55, -1.44, 0.18), (0.62, 0.13, 0.22), "felt", chamfer=0.02)
    board = Piece("NightBoard", m, d, density=1.3)
    return [Prop("RoadBarrier", barrier), Prop("TownSign", town), Prop("NightBoard", board)]


# ------------------------------------------------- the first clerk's car, where he parked it on 3 November 1989


def clerks_car():
    plate = Card(1.3, 0.42, (214, 206, 180, 255), 260)
    plate.rect(0.02, 0.02, 1.26, 0.38, outline=(40, 60, 100, 255), line=0.012)
    plate.text(0.65, 0.25, "W HALE", 0.25, INK, "Anton-Regular", fit=1.0)
    plate.text(0.56, 0.07, "HOLLOW COUNTY", 0.06, (150, 40, 34, 255), "ArchivoBlack-Regular")
    plate.rect(1.04, 0.03, 0.2, 0.1, fill=(196, 150, 40, 255))
    plate.text(1.14, 0.08, "NOV 89", 0.05, INK, "ArchivoBlack-Regular", fit=0.18)

    r = random.Random(1989)

    def dirt(w, h, wiped):
        """Thirty years of dust on a window. Someone has rubbed a patch clear to look inside."""
        c = Card(w, h, (128, 118, 96, 226), 120)
        for _ in range(500):
            x, y = r.uniform(0, w), r.uniform(0, h)
            v = r.randint(-18, 18)
            c.circle(x, y, r.uniform(0.02, 0.12), fill=(128 + v, 118 + v, 96 + v, r.randint(190, 246)))
        c.image = c.image.filter(ImageFilter.GaussianBlur(3))
        if wiped:
            hole = Image.new("L", c.image.size, 255)
            hd = ImageDraw.Draw(hole)
            for i in range(9):
                a = i / 8 * math.pi * 0.9
                x, y = (wiped[0] + math.cos(a) * 0.34) * 120, (wiped[1] - math.sin(a) * 0.2) * 120
                hd.ellipse([x - 30, y - 24, x + 30, y + 24], fill=0)
            c.image.putalpha(ImageChops.multiply(c.image.split()[3], hole.filter(ImageFilter.GaussianBlur(4))))
        return c

    def seams(g):
        line = lambda across, at, along, low, high, width=0.016: (1.0 - g.smooth(g.math("ABSOLUTE", across - at), width * 0.55, width)) * g.math("GREATER_THAN", along, low) * g.math("LESS_THAN", along, high)
        side = g.math("GREATER_THAN", g.math("ABSOLUTE", g.x), 2.55)
        total = 0.0
        for z in (-1.95, 0.95, 3.45):
            total = g.math("MAXIMUM", line(g.z, z, g.y, -0.52, 3.2) * side, total)
        wide = g.math("ABSOLUTE", g.x)
        total = g.math("MAXIMUM", line(wide, 2.42, g.z, -6.9, -2.7), total)
        total = g.math("MAXIMUM", line(g.z, 4.75, wide, -1, 2.36), total)
        return g.mix(rgb(150, 164, 160), rgb(26, 24, 23), total), 1.0 - total

    needles = dict(dust=1.0, dust_colour=rgb(112, 92, 62))  # what the pines dropped, turned to earth
    surface("hale_paint", rgb(150, 164, 160), rough=0.6, tone=0.14, wear=0.4, under=rgb(104, 82, 66), under_metal=0.1, rust=0.54, grime=0.7, runs=0.7, splash=(-1.0, 1.5), scratches=0.3, grain=0.003, edge=0.06, seed=921, pattern=seams, pattern_depth=0.03, **needles)
    side = dirt(3.0, 1.7, (1.0, 0.95)).finish("dirt_side")
    front, rear, far = dirt(5, 2, None).finish("dirt_front"), dirt(5, 2, None).finish("dirt_rear"), dirt(6, 1.7, None).finish("dirt_far")
    surface("hale_glass", rgb(12, 14, 16), rough=0.1, wear=0, grime=0.3, dust=0.6, dust_colour=rgb(112, 96, 70), runs=0, scratches=0, grain=0.0005, seed=922, pictures=[
        dict(image=side, at=(-2.4, 2.1, -0.5), size=(3.0, 1.8, 0.9), facing="-x", rough=0.9),
        dict(image=far, at=(-2.4, 2.1, 2.7), size=(3.3, 1.8, 0.9), facing="-x", rough=0.9),
        dict(image=far, at=(2.4, 2.1, 0.6), size=(7, 1.8, 0.9), facing="+x", rough=0.9),
        dict(image=front, at=(0, 2.4, -2.0), size=(5, 1.4, 1.5), facing="+y", rough=0.9),
        dict(image=rear, at=(0, 2.4, 4.0), size=(5, 1.4, 1.5), facing="+y", rough=0.9),
    ])
    rough_trim = dict(under_metal=0, dust=0.6, dust_colour=rgb(104, 88, 62), splash=(-1.0, 0.9))
    surface("plastic", rgb(44, 44, 44), rough=0.8, wear=0.3, under=rgb(104, 102, 98), grime=0.5, seed=923, **rough_trim)
    surface("chrome", rgb(126, 122, 114), rough=0.5, metal=0.8, wear=0, rust=0.75, grime=0.6, seed=924)
    surface("mirror", rgb(80, 82, 80), rough=0.5, metal=0.5, wear=0, grime=0.7, seed=925)
    surface("plate_front", rgb(214, 206, 180), rough=0.6, wear=0.1, grime=0.5, seed=926)
    surface("plate_rear", rgb(214, 206, 180), rough=0.5, wear=0.05, grime=0.3, runs=0.2, seed=927, pictures=[dict(image=plate.finish("hale_plate"), at=(0, -0.5, 7.3), size=(1.3, 0.42, 0.1))])
    surface("under", rgb(26, 22, 18), rough=0.95, wear=0, rust=0.6, seed=928)
    surface("arch", rgb(20, 18, 16), rough=0.95, wear=0, grime=0.4, seed=929)
    surface("pipe", rgb(96, 72, 54), rough=0.8, metal=0.3, wear=0, rust=0.95, seed=930)
    surface("tyre", rgb(44, 42, 40), rough=0.95, wear=0.1, under=rgb(86, 82, 76), dust=0.8, grime=0.6, dust_colour=rgb(96, 84, 62), seed=931, **SPLIT)
    surface("hub", rgb(112, 104, 94), rough=0.7, metal=0.4, wear=0.1, rust=0.85, grime=0.7, seed=932)
    surface("lamp_dead", rgb(150, 146, 130), rough=0.4, wear=0, grime=0.7, runs=0.4, dust=0.6, seed=933)
    surface("weed", rgb(84, 92, 48), rough=0.95, wear=0, grime=0.2, tone=0.3, dust=0, seed=934)

    shell = body()
    shell.mats = ["hale_paint" if m == "paint" else m for m in shell.mats]
    m, d = Mesh(), Mesh()
    top, glass = Mesh(), Mesh()
    cabin(top, glass, -2.75, 4.75, -1.0, 3.2, ((0.08, 0.5), (0.54, 0.93)))
    top.mats = ["hale_paint"] * len(top.mats)
    glass.mats = ["hale_glass"] * len(glass.mats)
    fittings(m, d, False)
    for x in (-2.1, 2.1):
        m.box((x, 0.12, -7.02), (0.9, 0.56, 0.06), "lamp_dead")
        m.box((x, 0.3, 7.03), (0.94, 0.5, 0.06), "lamp_dead")
    for part in (shell, top, glass):
        base = len(m.verts)
        m.open_faces |= {len(m.faces) + i for i in (range(len(part.faces)) if part is shell else part.open_faces)}
        m.verts += part.verts
        m.faces += [[base + v for v in f] for f in part.faces]
        m.mats += part.mats
    whole = Piece("HaleBody", m, d, reach=0.03, density=1.0)
    # All four tyres are flat, so it lies lower than it was made to, and not quite level
    low = -0.24
    parts = [(whole, move(0, low, 0, rz=1.1, rx=0.7))]
    rolling = wheel()
    for x in (-1, 1):
        for i, z in enumerate((-AXLE, AXLE)):
            parts.append((rolling, move(x * 2.62, -0.42 + low * 0.9, z, rz=90 * (1 - x) + x * 3, rx=37 * i + 20 * x)))
    weeds = Mesh()
    for _ in range(150):
        side_ = r.choice((-1, 1))
        if r.random() < 0.6:
            x, z = side_ * r.uniform(2.5, 3.35), r.choice((-AXLE, AXLE)) + r.uniform(-1.5, 1.5)
        else:
            x, z = side_ * r.uniform(2.7, 3.3), r.uniform(-6.6, 6.6)
        tall, lean, turn = r.uniform(0.35, 1.25), r.uniform(-0.3, 0.3), r.uniform(0, 360)
        with weeds.at(x, -1.5, z, ry=turn):
            weeds.loft([[(-0.075, 0, -0.018), (0.075, 0, -0.018), (0, 0, 0.035)][::-1], [(-0.055 + lean * 0.4, tall * 0.55, -0.012), (0.055 + lean * 0.4, tall * 0.55, -0.012), (lean * 0.4, tall * 0.55, 0.02)][::-1], [(lean - 0.004, tall, 0), (lean + 0.004, tall, 0), (lean, tall, 0.006)][::-1]], "weed")
    parts.append((Piece("Weeds", weeds, density=0.5, cut=False), move()))
    return [Prop("HaleCar", parts)]


ATLASES = {
    "Crews": dict(make=crews, size=1024),
    "Belongings": dict(make=belongings, size=1024),
    "Roadside": dict(make=roadside, size=1024),
    "HaleCar": dict(make=clerks_car, size=1024),
}
