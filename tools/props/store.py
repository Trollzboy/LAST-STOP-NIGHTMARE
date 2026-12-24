"""Shelving, refrigerator, counter and register."""

import math
import random

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve, move, rounded
from shade import rgb, surface

WHITE, INK = (236, 230, 212, 255), (28, 26, 26, 255)
CREAM, STEEL = rgb(186, 182, 168), rgb(150, 152, 154)


# ----------------------------------------------------------------- shelving


def cardboard(name="cardboard", **more):
    """Brown board with its ribs just showing."""

    def pattern(g):
        ribs = g.math("SINE", g.x * 70.0 + g.z * 70.0) * 0.5 + 0.5
        fibres = g.noise(9.0, at=g.stretched(1.0, 6.0, 1.0), detail=6)
        return g.mix(rgb(134, 108, 80), rgb(160, 132, 100), fibres), ribs * 0.35 + fibres * 0.4

    return surface(
        name, rgb(160, 122, 82), rough=0.82, wear=0.24, under=rgb(196, 162, 120), under_metal=0, under_rough=0.9,
        grime=0.35, runs=0.12, dust=0.3, scratches=0.1, pattern=pattern, pattern_depth=0.008, **more,
    )


def carton(name, w, h, d, words):
    """A taped cardboard box, w wide (X), h high, d deep (Z), standing on 0."""
    face = Card(w, h, (0, 0, 0, 0), 200)
    dark = (74, 46, 30, 230)
    face.text(w * 0.5, h * 0.3, words[0], h * 0.24, dark, "Anton-Regular", fit=w * 0.8)
    face.text(w * 0.5, h * 0.53, words[1], h * 0.13, dark, "ArchivoBlack-Regular", fit=w * 0.7)
    for i, mark in enumerate(("up", "glass", "up")):
        x, y, k = w * 0.5 + (i - 1) * h * 0.24, h * 0.8, h * 0.075
        face.rect(x - k * 1.2, y - k * 1.2, k * 2.4, k * 2.4, outline=dark, line=0.012)
        if mark == "up":
            face.poly([(x, y - k), (x + k * 0.8, y), (x - k * 0.8, y)], dark)
            face.rect(x - k * 0.25, y, k * 0.5, k * 0.9, fill=dark)
        else:
            face.poly([(x - k * 0.7, y - k), (x + k * 0.7, y - k), (x + k * 0.2, y), (x - k * 0.2, y)], dark)
            face.rect(x - k * 0.1, y, k * 0.2, k * 0.8, fill=dark)
            face.rect(x - k * 0.5, y + k * 0.75, k, k * 0.2, fill=dark)
    tape = Card(w, d, (0, 0, 0, 0), 120)
    tape.rect(0, d / 2 - 0.13, w, 0.26, fill=(178, 142, 92, 235))
    tag = Card(0.5, 0.34, (226, 220, 204, 255), 260)
    for i in range(22):
        tag.rect(0.04 + i * 0.019, 0.04, 0.007 + (i * 7 % 3) * 0.003, 0.15, fill=INK)
    tag.text(0.25, 0.26, "LS-0417", 0.07, INK, "ArchivoBlack-Regular")
    cardboard(name, seed=len(words[0]), pictures=[
        dict(image=face.finish(name + "_face"), at=(0, h / 2, d / 2), size=(w, h, 0.05)),
        dict(image=face.finish(name + "_face2"), at=(0, h / 2, -d / 2), size=(w, h, 0.05), facing="-z"),
        dict(image=tape.finish(name + "_tape"), at=(0, h, 0), size=(w, d, 0.05), facing="+y", rough=0.3),
        dict(image=tag.finish(name + "_tag"), at=(w / 2, h * 0.62, 0), size=(0.5, 0.34, 0.05), facing="+x", rough=0.4),
    ])
    m, det = Mesh(), Mesh()
    m.box((0, h / 2, 0), (w, h, d), name, chamfer=0.018)
    det.box((0, h, 0), (w * 0.99, 0.006, 0.012), name)
    return Piece(name, m, det, reach=0.015)


def shelving():
    tag = Card(4.0, 0.2, (206, 200, 184, 255), 200)
    for i, price in enumerate(("2.25", "2.25", "5.50", "1.50", "2.75", "1.50")):
        x = 0.12 + i * 0.66
        tag.rect(x, 0.03, 0.42, 0.14, fill=WHITE if i != 2 else (226, 190, 60, 255))
        tag.text(x + 0.27, 0.1, price, 0.12, INK, "Anton-Regular")
        for k in range(7):
            tag.rect(x + 0.03 + k * 0.014, 0.06, 0.006, 0.08, fill=INK)
    strip = tag.finish("price_strip")
    rails = [
        dict(image=strip, at=(side * 1.5, y - 0.1, 0), size=(4.0, 0.2, 0.08), facing=facing, rough=0.35)
        for y in (0.5, 1.9, 3.7, 5.5)
        for side, facing in ((1, "+x"), (-1, "-x"))
    ]

    def holes(g):
        d = g.vector(g.fract(g.y / 0.2) - 0.5, g.fract(g.z / 0.2) - 0.5, 0.0)
        r = g.math("SQRT", g.dot(d, d))
        hole = 1.0 - g.smooth(r, 0.14, 0.2)
        return g.mix(rgb(176, 172, 158), rgb(24, 23, 22), hole), 1.0 - hole

    surface("shelf_metal", CREAM, rough=0.42, wear=0.42, rust=0.22, grime=0.5, runs=0.2, seed=31, pictures=rails)
    surface("shelf_dark", rgb(52, 50, 50), rough=0.6, wear=0.4, rust=0.2, splash=(-0.6, 0.7), seed=32)
    surface("pegboard", rgb(176, 172, 158), rough=0.62, wear=0.1, under=rgb(120, 96, 70), under_metal=0, grime=0.55, runs=0.3, seed=33, pattern=holes, pattern_depth=0.05)

    m, d = Mesh(), Mesh()
    m.box((0, -0.12, 0), (2.66, 0.76, 4.0), "shelf_dark")
    m.box((0, 3.0, 0), (0.16, 5.0, 3.86), "pegboard")
    for z in (-1.95, 1.95):
        m.box((0, 2.98, z), (0.3, 5.06, 0.1), "shelf_metal")
    for y in (0.5, 1.9, 3.7, 5.5):
        for side in (1, -1):
            # One pressed shelf: flat, with a lip hanging down at the front
            m.prism([(-1.995, y - 0.05), (1.995, y - 0.05), (1.995, y), (-1.995, y)], side * 0.08, side * 1.47, "shelf_metal", axis="x")
            m.box((side * 1.475, y - 0.1, 0), (0.05, 0.2, 3.99), "shelf_metal")
            if y > 1:
                for z in (-1.86, 1.86):
                    m.prism([(side * 0.1, y - 0.42), (side * 0.1, y - 0.05), (side * 1.3, y - 0.05), (side * 1.3, y - 0.12)], z - 0.02, z + 0.02, "shelf_metal")
    for y in range(24):
        for z in (-1.95, 1.95):
            for side in (1, -1):
                d.box((side * 0.15, 0.7 + y * 0.2, z), (0.012, 0.1, 0.03), "shelf_dark")
    bay = Piece("ShelfBay", m, d, reach=0.02)

    big = carton("carton_wide", 2.6, 0.98, 1.05, ("LAST STOP SUPPLY CO.", "24 COUNT  ·  THIS SIDE UP"))
    tall = carton("carton_tall", 1.5, 1.3, 1.3, ("HOLLOW CREEK", "KEEP DRY"))
    dice, row = random.Random(8), []
    for i in range(4):
        row.append((big, move(dice.uniform(-0.03, 0.03), -0.5, (i - 1.5) * 2.87 + dice.uniform(-0.05, 0.05), ry=90 + 180 * (i % 2) + dice.uniform(-2, 2))))
    props = [Prop("Shelf", bay), Prop("ShelfCartons", row)]
    return props + storage(big, tall)


# ------------------------------------------------------------------ storage


def planks(g, across, along, width):
    """Boards side by side: each its own colour, with grain running along them."""
    n = g.math("FLOOR", across / width)
    own = g.math("FRACT", g.math("SINE", n * 12.9898) * 43758.5453)
    gap = g.math("ABSOLUTE", g.fract(across / width) - 0.5)
    crack = g.smooth(gap, 0.455, 0.49)
    at = g.vector(across * 9.0, along * 0.7, n * 3.1)
    grain = g.noise(1.6, at=at, detail=7, rough=0.6, bend=0.8)
    colour = g.mix(rgb(78, 62, 48), rgb(146, 122, 94), grain * 0.75 + own * 0.3)
    return g.mix(colour, rgb(26, 20, 16), crack), (1.0 - crack) * 0.7 + grain * 0.3


def storage(big, tall):
    stamp = Card(2.2, 1.0, (0, 0, 0, 0), 160)
    ink = (34, 26, 22, 225)
    stamp.text(1.1, 0.3, "LAST STOP", 0.42, ink, "Anton-Regular", fit=1.9)
    stamp.text(1.1, 0.66, "STOCK  ·  HWY 9", 0.24, ink, "Anton-Regular", fit=1.7)
    stamp.text(1.1, 0.88, "DO NOT OPEN AFTER DARK", 0.12, ink, "ArchivoBlack-Regular", fit=1.7)
    picture = stamp.finish("crate_stamp")
    old = dict(rough=0.8, wear=0.3, under=rgb(150, 118, 82), under_metal=0, under_rough=0.9, grime=0.6, runs=0.35, dust=0.4, scratches=0.3, grain=0.006)
    surface("crate_side", rgb(140, 104, 70), pattern=lambda g: planks(g, g.y, g.x + g.z, 0.52), pattern_depth=0.05, seed=41, **old, pictures=[
        dict(image=picture, at=(0, 0.0, 1.4), size=(2.2, 1.0, 0.1)),
        dict(image=picture, at=(0, 0.0, -1.4), size=(2.2, 1.0, 0.1), facing="-z"),
    ])
    surface("crate_top", rgb(140, 104, 70), pattern=lambda g: planks(g, g.x, g.z, 0.52), pattern_depth=0.05, seed=42, **old)

    def frame(g):
        # Grain along each board: up the posts, along the rails
        rail = g.smooth(g.math("ABSOLUTE", g.y), 1.16, 1.18) * g.math("LESS_THAN", g.math("MINIMUM", g.math("ABSOLUTE", g.x), g.math("ABSOLUTE", g.z)), 1.16)
        a = g.noise(1.6, at=g.vector((g.x + g.z) * 0.6, g.y * 9.0, 0.0), detail=7, bend=0.8)
        b = g.noise(1.6, at=g.vector((g.x + g.z) * 9.0, g.y * 0.6, 4.0), detail=7, bend=0.8)
        grain = g.blend(b, a, rail)
        return g.mix(rgb(84, 68, 52), rgb(152, 128, 98), grain), grain

    surface("crate_frame", rgb(150, 112, 76), pattern=frame, pattern_depth=0.02, seed=43, **old)
    surface("nail", rgb(90, 84, 80), rough=0.5, metal=1, rust=0.6, seed=44)

    def crate(is_open):
        m, d = Mesh(), Mesh()
        k, t = 1.5, 0.09
        for turn in range(4):
            with m.at(ry=turn * 90), d.at(ry=turn * 90):
                name = "crate_side" if turn % 2 == 0 else "crate_side"
                m.box((0, 0, k - 0.13), (2.8, 2.8, 0.08), name)
                for x in (-1, 1):
                    m.box((x * (k - 0.17), 0, k - 0.045), (0.32, 2.98, t), "crate_frame")
                for y in (-1, 1):
                    m.box((0, y * (k - 0.17), k - 0.05), (2.36, 0.32, t - 0.01), "crate_frame")
                for x in (-1, 1):
                    for y in (-1.38, -1.26, 1.26, 1.38):
                        d.cylinder((x * (k - 0.17) + (y % 0.2) * 0.4 - 0.04, y, k), (x * (k - 0.17) + (y % 0.2) * 0.4 - 0.04, y, k + 0.012), 0.022, "nail", n=8)
        m.box((0, -k + 0.06, 0), (2.8, 0.1, 2.8), "crate_top")
        if not is_open:
            m.box((0, k - 0.07, 0), (2.86, 0.1, 2.86), "crate_top")
            for x in (-0.9, 0.9):
                m.box((x, k - 0.02, 0), (0.34, 0.04, 2.9), "crate_frame")
        return Piece("CrateOpen" if is_open else "Crate", m, d, reach=0.03)

    shut, opened = crate(False), crate(True)
    supply = [
        (opened, move()),
        (tall, move(-0.55, 0.35, -0.4, ry=4)),
        (tall, move(0.62, 0.28, 0.35, ry=94)),
        (tall, move(-0.62, -0.1, 0.75, ry=-7)),
    ]

    # Storage rack: angle-iron posts, steel shelves, and what was put on them
    surface("rack", rgb(96, 104, 108), rough=0.45, wear=0.5, rust=0.55, grime=0.6, seed=45)
    surface("rack_shelf", rgb(120, 122, 122), rough=0.4, metal=0.8, wear=0.2, rust=0.35, grime=0.55, seed=46)
    m, d = Mesh(), Mesh()
    for x in (-1.42, 1.42):
        for z in (-2.68, 2.68):
            sx, sz = math.copysign(1, x), math.copysign(1, z)
            m.box((x, 0, z), (0.05, 8, 0.2), "rack")
            m.box((x - sx * 0.09, 0, z + sz * 0.08), (0.2, 8, 0.05), "rack")
            for i in range(26):
                d.box((x + sx * 0.027, -3.8 + i * 0.3, z), (0.012, 0.13, 0.05), "nail")
    for y in (-3.5, -1.45, 0.9, 3.2):
        m.box((0, y - 0.03, 0), (2.86, 0.06, 5.4), "rack_shelf")
        for x in (-1.42, 1.42):
            m.box((x, y - 0.09, 0), (0.05, 0.18, 5.4), "rack_shelf")
    m.tube([(1.44, -3.4, -2.6), (1.44, 3.1, 2.6)], 0.03, "rack", n=6)
    m.tube([(1.45, -3.4, 2.6), (1.45, 3.1, -2.6)], 0.03, "rack", n=6)
    rack = Piece("RackBay", m, d, density=0.75)

    label = Card(1.5, 0.5, (214, 206, 186, 255), 200)
    label.rect(0, 0, 1.5, 0.12, fill=(60, 86, 70, 255))
    label.text(0.75, 0.3, "WALL PAINT", 0.2, INK, "Anton-Regular", fit=0.55)
    label.text(0.75, 0.44, "OLD CREAM", 0.08, INK, "ArchivoBlack-Regular")
    surface("paint_tin", rgb(150, 150, 146), rough=0.3, metal=0.9, rust=0.3, seed=47, pictures=[
        dict(image=label.finish("paint_label"), at=(0, 0.35, 0), size=(1.5, 0.44), facing="round", rough=0.6, metal=0.0),
    ])
    m, d = Mesh(), Mesh()
    m.lathe([(0.29, 0), (0.29, 0.68), (0.31, 0.69), (0.31, 0.74), (0.27, 0.74), (0.26, 0.7)], "paint_tin", n=14)
    d.lathe([(0.25, 0.69), (0.25, 0.712), (0.2, 0.712)], "paint_tin", n=24)
    tin = Piece("PaintTin", m, d, reach=0.02, density=0.8)

    dice, load = random.Random(21), [(rack, move(z=-2.75)), (rack, move(z=2.75))]
    for y in (-3.5, -1.45, 0.9, 3.2):
        z = -4.6
        while z < 4.9:
            kind = dice.choice((0, 0, 1, 1, 2, 3))
            if abs(z) < 0.7 or abs(z + 0.6) < 0.7:
                z = max(z, 0.85)
            if kind == 0:
                load.append((big, move(dice.uniform(-0.1, 0.15), y, z + 0.1, ry=dice.uniform(-6, 6) + 180 * dice.randint(0, 1))))
                if dice.random() < 0.5:
                    load.append((big, move(dice.uniform(-0.1, 0.1), y + 0.98, z + 0.1, ry=dice.uniform(-9, 9))))
                z += 1.35
            elif kind == 1:
                load.append((tall, move(dice.uniform(-0.3, 0.3), y, z + 0.3, ry=90 * dice.randint(0, 3) + dice.uniform(-8, 8))))
                z += 1.75
            elif kind == 2:
                for k in range(dice.randint(2, 3)):
                    load.append((tin, move(-0.7 + k * 0.72, y, z + dice.uniform(-0.1, 0.1), ry=dice.uniform(0, 360))))
                z += 0.95
            else:
                z += 1.2
    return [Prop("Crate", shut), Prop("SupplyCrate", supply), Prop("StockBox", [(tall, move(0, -0.7, 0, s=(2 / 1.5, 1.4 / 1.3, 1.4 / 1.3)))]), Prop("Rack", load)]


# ------------------------------------------------------------- refrigerator


def cooler():
    head = Card(4.6, 0.62, (24, 60, 92, 255), 170)
    head.rect(0, 0.5, 4.6, 0.12, fill=(206, 214, 214, 255))
    # The door frame covers the lower part of the banner
    head.text(2.3, 0.205, "ICE COLD DRINKS", 0.27, (226, 236, 238, 255), "Anton-Regular", fit=3.4)
    for x in (0.35, 4.25):
        for a in range(3):
            c, s = math.cos(a * math.pi / 3) * 0.12, math.sin(a * math.pi / 3) * 0.12
            head.draw.line([((x - c) * 170, (0.205 - s) * 170), ((x + c) * 170, (0.205 + s) * 170)], fill=(170, 206, 222, 255), width=5)
    pull = Card(0.4, 0.22, (196, 44, 36, 255), 220)
    pull.text(0.2, 0.12, "PULL", 0.16, WHITE, "Anton-Regular")
    surface("fridge", rgb(150, 154, 154), rough=0.38, wear=0.3, rust=0.3, runs=0.4, grime=0.5, splash=(-4.25, 1.2), seed=51)
    surface("fridge_in", rgb(206, 208, 202), rough=0.5, wear=0.1, rust=0.25, runs=0.5, grime=0.6, seed=52)
    surface("fridge_dark", rgb(34, 34, 36), rough=0.5, wear=0.2, rust=0.1, dust=0.5, seed=53)
    surface("door_frame", rgb(60, 62, 64), rough=0.36, metal=0.7, wear=0.35, under=rgb(170, 170, 168), seed=54, pictures=[
        dict(image=pull.finish("pull"), at=(1.7, 0.95, -2.17), size=(0.26, 0.16, 0.1), facing="+x"),
    ])
    surface("head", rgb(24, 60, 92), rough=0.24, wear=0.1, under=rgb(180, 180, 176), under_metal=0, grime=0.4, seed=55, pictures=[
        dict(image=head.finish("fridge_head"), at=(1.5, 3.98, 0), size=(4.6, 0.5, 0.2), facing="+x"),
    ])
    surface("wire", rgb(196, 198, 196), rough=0.35, metal=0.6, wear=0.2, rust=0.4, seed=56)
    m, d = Mesh(), Mesh()
    for z in (-2.32, 2.32):
        m.box((-0.03, 0, z), (2.94, 8.5, 0.16), "fridge", chamfer=0.02)
    m.box((-1.43, 0, 0), (0.14, 8.5, 4.6), "fridge")
    m.box((-1.33, 0.25, 0), (0.06, 7.0, 4.46), "fridge_in")
    for z in (-2.21, 2.21):
        m.box((0, 0.25, z), (2.6, 7.0, 0.06), "fridge_in")
    m.box((0.02, 3.99, 0), (2.92, 0.52, 4.5), "head", chamfer=0.03)
    m.box((0, 3.7, 0), (2.6, 0.06, 4.46), "fridge_in")
    m.box((-0.05, -3.72, 0), (2.8, 1.02, 4.5), "fridge_dark")
    m.box((0, -3.18, 0), (2.7, 0.08, 4.46), "fridge_in")
    # Grille at the bottom
    for i in range(6):
        with d.at(1.36, -4.05 + i * 0.13, 0, rz=30):
            d.box((0, 0, 0), (0.03, 0.09, 3.9), "fridge")
    # Door
    for z in (-2.24, 2.24):
        m.box((1.6, 0.25, z), (0.2, 7.16, 0.28), "door_frame", chamfer=0.03)
    for y in (-3.27, 3.77):
        m.box((1.6, y, 0), (0.2, 0.2, 4.3), "door_frame")
    m.tube(curve([(1.7, -0.9, -2.16), (1.92, -0.72, -2.16), (1.92, 0.7, -2.16), (1.7, 0.88, -2.16)], 3), 0.05, "wire", n=8)
    # Wire shelves
    for y in (-1.45, 0.25, 1.95):
        m.box((1.28, y - 0.03, 0), (0.05, 0.1, 4.36), "wire")
        m.box((0.0, y - 0.02, 0), (2.5, 0.025, 4.36), "wire")
        for i in range(30):
            d.box((0, y - 0.005, -2.1 + i * 0.145), (2.5, 0.02, 0.05), "fridge_dark")
    return [Prop("Cooler", Piece("Cooler", m, d, reach=0.03))]


# ------------------------------------------------------ counter and register


def laminate(g):
    grain = g.noise(1.2, at=g.vector(g.z * 8.0 + g.x * 8.0, g.y * 0.5, 0.0), detail=7, rough=0.62, bend=1.6)
    return g.mix(rgb(72, 46, 30), rgb(126, 86, 54), g.smooth(grain, 0.3, 0.7)), grain


def counter():
    sign = Card(1.5, 0.9, (226, 218, 196, 255), 220)
    sign.rect(0.04, 0.04, 1.42, 0.82, outline=(140, 36, 30, 255), line=0.025)
    sign.text(0.75, 0.24, "NO REFUNDS", 0.26, (140, 36, 30, 255), "Anton-Regular", fit=1.25)
    sign.text(0.75, 0.5, "AFTER MIDNIGHT", 0.2, INK, "Anton-Regular", fit=1.25)
    sign.text(0.75, 0.72, "EXACT CHANGE ONLY", 0.1, INK, "ArchivoBlack-Regular", fit=1.2)
    surface("panel", rgb(110, 74, 46), rough=0.4, wear=0.3, under=rgb(150, 124, 92), under_metal=0, under_rough=0.8, grime=0.5, runs=0.25, pattern=laminate, pattern_depth=0.004, splash=(-1.7, 0.8), seed=61, pictures=[
        dict(image=sign.finish("refunds"), at=(-1.4, 0.35, 0), size=(1.5, 0.9, 0.2), facing="-x", rough=0.5),
    ])
    surface("top", rgb(150, 144, 128), rough=0.28, wear=0.3, under=rgb(88, 74, 58), under_metal=0, tone=0.16, scratches=0.8, grime=0.35, dust=0.0, seed=62,
            pattern=lambda g: (g.mix(rgb(158, 152, 136), rgb(92, 88, 80), g.smooth(g.cells(16.0), 0.0, 0.32) * -1.0 + 1.0), None))
    surface("trim", rgb(150, 150, 148), rough=0.3, metal=1, wear=0.1, grime=0.5, seed=63)
    surface("kick", rgb(34, 32, 32), rough=0.6, wear=0.3, under=rgb(110, 104, 98), under_metal=0, splash=(-1.75, 0.5), seed=64)
    w = 12.5 / 3
    m, d = Mesh(), Mesh()
    m.box((0.02, -1.55, 0), (2.62, 0.32, w), "kick")
    m.box((-1.33, 0.02, 0), (0.1, 2.84, w), "panel")
    m.box((0.0, -1.36, 0), (2.7, 0.08, w), "panel")
    m.box((0.05, 0.0, 0), (2.5, 0.06, w), "panel")
    for z in (-w / 2 + 0.05, w / 2 - 0.05):
        m.box((0, 0.02, z), (2.7, 2.84, 0.1), "panel")
    edge = [(1.5, 1.44), (1.53, 1.5), (1.53, 1.64), (1.48, 1.7), (-1.48, 1.7), (-1.53, 1.64), (-1.53, 1.5), (-1.5, 1.44)]
    m.prism(edge, -w / 2, w / 2, "top")
    for x in (-1.535, 1.535):
        m.box((x, 1.57, 0), (0.02, 0.09, w), "trim")
    m.box((-1.395, -1.33, 0), (0.03, 0.08, w), "trim")
    for y in (-0.45, 1.28):
        d.box((-1.381, y, 0), (0.01, 0.014, w), "kick")
    for z in (-w / 4 - 0.35, w / 4 + 0.35):
        d.box((-1.381, 0.02, z), (0.01, 2.8, 0.014), "kick")
    bay = Piece("CounterBay", m, d, reach=0.02, density=0.8)
    return [Prop("Counter", bay), register(), handbook(), clutter(), back_shelf()]


def register():
    lcd = Card(1.1, 0.8, (10, 22, 16, 255), 260)
    green = (96, 196, 122, 255)
    for i, line in enumerate(("LAST STOP #0417", "----------------", "NO SALE", "", "03:33")):
        lcd.text(0.07, 0.12 + i * 0.14, line, 0.11, green, "ArchivoBlack-Regular", "lm")
    keys = Card(1.3, 0.62, (0, 0, 0, 0), 260)
    names = "7 8 9 X CLR 4 5 6 - VOID 1 2 3 + SUB 0 00 . = CASH".split()
    for i, name in enumerate(names):
        keys.text(0.13 + (i % 5) * 0.26, 0.08 + (i // 5) * 0.155, name, 0.075, INK if i % 5 != 4 else WHITE, "ArchivoBlack-Regular", fit=0.2)
    pole = Card(0.9, 0.26, (8, 14, 14, 255), 240)
    pole.digits(0.2, 0.05, "0.00", 0.16, (110, 220, 200, 255), (14, 30, 28, 255))
    turned = move(rx=-28)
    surface("till", rgb(184, 178, 158), rough=0.5, wear=0.22, under=rgb(140, 134, 118), under_metal=0, tone=0.14, grime=0.6, scratches=0.4, seed=71)
    surface("till_dark", rgb(40, 40, 42), rough=0.5, wear=0.24, under=rgb(110, 110, 108), under_metal=0.5, seed=72, pictures=[
        dict(image=pole.finish("pole"), at=(0, 0.62, -0.72), size=(0.9, 0.26, 0.2), facing="-z", rough=0.12),
    ])
    surface("till_screen", rgb(10, 22, 16), rough=0.1, wear=0, grime=0.4, runs=0, seed=73, pictures=[
        dict(image=lcd.finish("lcd"), at=(0.0, 0.42, 0.0), size=(1.0, 0.62, 9)),
    ])
    surface("key", rgb(206, 200, 184), rough=0.5, wear=0.1, under=rgb(150, 144, 130), under_metal=0, grime=0.7, seed=74, pictures=[
        dict(image=keys.finish("keys"), at=(-0.18, 0, 0.45), size=(1.3, 0.62, 9), facing="+y"),
    ])
    surface("key_red", rgb(150, 44, 36), rough=0.5, wear=0.1, under=rgb(150, 144, 130), under_metal=0, grime=0.6, seed=75, pictures=[
        dict(image=keys.finish("keys2"), at=(-0.18, 0, 0.45), size=(1.3, 0.62, 9), facing="+y"),
    ])
    surface("paper", rgb(226, 224, 214), rough=0.8, wear=0, grime=0.3, seed=76)
    # Built facing +Z, 2 wide and 1.6 deep, then turned to face whoever is behind the counter
    m, d = Mesh(), Mesh()
    m.box((0, -0.6, 0.0), (1.96, 0.4, 1.56), "till_dark", chamfer=0.03)
    m.prism([(0.76, -0.4), (0.76, -0.28), (0.1, 0.04), (-0.74, 0.12), (-0.74, -0.4)], -0.92, 0.92, "till", axis="x")
    m.box((-0.12, 0.42, -0.3), (1.3, 0.86, 0.5), "till", chamfer=0.05, taper=(0.94, 0.8))
    m.recess((-0.12, 0.42, 0.02), (1.16, 0.74), ((0, 0), 1.0, 0.58), 0.05, "till_dark", floor="till_screen")
    m.box((0.72, 0.2, -0.36), (0.36, 0.42, 0.66), "till", chamfer=0.04)
    m.prism([(-0.36, 0.41), (-0.38, 0.62), (-0.44, 0.74), (-0.46, 0.73), (-0.4, 0.6), (-0.38, 0.41)], 0.6, 0.84, "paper", axis="x")
    m.cylinder((0.72, 0.4, -0.6), (0.72, 0.52, -0.6), 0.035, "till_dark", n=8)
    m.box((0, 0.62, -0.64), (0.98, 0.32, 0.16), "till_dark", chamfer=0.03)
    slope = math.degrees(math.atan2(0.32, 0.66))
    for row in range(4):
        for col in range(5):
            z = 0.22 + row * 0.14
            y = 0.04 - (z - 0.1) * 0.32 / 0.66
            with m.at(-0.7 + col * 0.26, y + 0.03, z, rx=slope):
                m.box((0, 0, 0), (0.21, 0.07, 0.115), "key_red" if col == 4 else "key", taper=(0.88, 0.85))
    d.box((0, -0.58, 0.785), (1.7, 0.02, 0.02), "till")
    d.box((0, -0.62, 0.79), (0.5, 0.05, 0.03), "till")
    d.cylinder((0.7, -0.62, 0.78), (0.7, -0.62, 0.8), 0.045, "trim", n=14)
    piece = Piece("Register", m, d, reach=0.025, density=2.0)
    return Prop("Register", [(piece, move(ry=90))])


def handbook():
    cover = Card(1.14, 1.54, (132, 48, 38, 255), 240)
    cover.rect(0.08, 0.12, 0.98, 0.62, fill=WHITE)
    cover.text(0.57, 0.28, "NIGHT SHIFT", 0.22, INK, "Anton-Regular", fit=0.86)
    cover.text(0.57, 0.5, "HANDBOOK", 0.2, (132, 48, 38, 255), "Anton-Regular", fit=0.86)
    cover.text(0.57, 0.66, "READ BEFORE CLOCKING IN", 0.055, INK, "ArchivoBlack-Regular", fit=0.8)
    cover.text(0.57, 1.05, "RULE 1: COUNT\nTHE FINGERS", 0.13, (30, 26, 30, 220), "PermanentMarker-Regular", fit=0.8, lines=1.15)
    surface("book", rgb(132, 48, 38), rough=0.45, wear=0.5, under=rgb(176, 150, 122), under_metal=0, under_rough=0.9, scratches=0.5, seed=77, pictures=[
        dict(image=cover.finish("cover"), at=(0, 0.1, 0), size=(1.14, 1.54, 0.05), facing="+y"),
    ])
    pages = lambda g: (None, g.math("SINE", g.y * 420.0))
    surface("pages", rgb(214, 204, 178), rough=0.9, wear=0, grime=0.4, pattern=pages, pattern_depth=0.006, seed=78)
    m = Mesh()
    m.box((0, 0.085, 0), (1.18, 0.03, 1.58), "book", chamfer=0.01)
    m.box((0, -0.085, 0), (1.18, 0.03, 1.58), "book", chamfer=0.01)
    m.box((-0.575, 0, 0), (0.03, 0.2, 1.58), "book")
    m.box((0.01, 0, 0), (1.1, 0.14, 1.5), "pages")
    return Prop("Handbook", [(Piece("Handbook", m, density=1.5), move(ry=90))])


def clutter():
    """Small things on the counter, away from the register and the handbook."""
    jar = Card(1.2, 0.36, (226, 218, 196, 255), 220)
    jar.text(0.6, 0.18, "TIPS (PLEASE)", 0.16, INK, "PermanentMarker-Regular", fit=0.5)
    front = Card(1.0, 0.34, (44, 92, 62, 255), 220)
    front.text(0.5, 0.17, "BEEF STICKS  .75", 0.2, WHITE, "Anton-Regular", fit=0.85)
    surface("jar", rgb(126, 138, 134), rough=0.08, wear=0, grime=0.4, seed=79, pictures=[
        dict(image=jar.finish("tips"), at=(0, 0.24, 0), size=(1.2, 0.3), facing="round", rough=0.7),
    ])
    surface("coins", rgb(150, 110, 62), rough=0.4, metal=0.8, seed=80, pattern=lambda g: (g.mix(rgb(120, 80, 44), rgb(176, 160, 132), g.cells(16.0, output="Color")), g.cells(16.0)), pattern_depth=0.02)
    surface("rack_card", rgb(44, 92, 62), rough=0.5, wear=0.2, under=rgb(180, 160, 130), under_metal=0, seed=81, pictures=[
        dict(image=front.finish("sticks"), at=(0, 0.17, 0.24), size=(1.0, 0.34, 0.06)),
    ])
    surface("stick", rgb(96, 34, 26), rough=0.25, seed=82, pattern=lambda g: (g.mix(rgb(96, 34, 26), rgb(206, 160, 60), g.smooth(g.math("SINE", g.y * 22.0), 0.5, 0.6)), None))
    m = Mesh()
    m.lathe([(0.2, 0), (0.22, 0.04), (0.22, 0.46), (0.18, 0.54), (0.18, 0.58)], "jar", n=12)
    m.lathe([(0.16, 0.5), (0.16, 0.585)], "coins", n=12)
    tips = Piece("TipJar", m, density=1.3)
    m = Mesh()
    m.box((0, 0.17, 0), (1.0, 0.34, 0.48), "rack_card")
    m.box((0, 0.42, -0.2), (1.0, 0.84, 0.06), "rack_card")
    dice = random.Random(3)
    for i in range(14):
        x, z = -0.42 + (i % 7) * 0.14, 0.1 - (i // 7) * 0.16
        m.tube([(x, 0.3, z), (x + dice.uniform(-0.04, 0.04), 0.62 + dice.uniform(0, 0.12), z - 0.05)], 0.036, "stick", n=6)
    sticks = Piece("StickBox", m, density=1.2)
    # Measured from the middle of the counter; its top is 1.7 up
    return Prop("CounterClutter", [(tips, move(-0.9, 1.7, 2.6, ry=-80)), (sticks, move(-0.85, 1.7, 4.4, ry=-94))])


def back_shelf():
    """Behind the counter: boxes of small goods nobody has bought for years."""
    kinds = (
        ("COLD RELIEF", "TABLETS", (54, 92, 128, 255), rgb(54, 92, 128)),
        ("FILM", "35 MM  ·  24 EXP", (206, 150, 44, 255), rgb(206, 150, 44)),
        ("BULBS", "60 WATT", (176, 168, 146, 255), rgb(176, 168, 146)),
        ("ROAD MAP", "HWY 9 AND AREA", (70, 104, 74, 255), rgb(70, 104, 74)),
        ("FUSES", "15 AMP", (150, 52, 40, 255), rgb(150, 52, 40)),
    )
    boxes = []
    for i, (word, small, ink_fill, colour) in enumerate(kinds):
        c = Card(0.62, 0.46, ink_fill, 240)
        light = sum(ink_fill[:3]) > 380
        c.rect(0, 0.33, 0.62, 0.13, fill=(30, 28, 28, 200) if light else (232, 226, 208, 255))
        c.text(0.31, 0.17, word, 0.16, INK if light else WHITE, "Anton-Regular", fit=0.52)
        c.text(0.31, 0.395, small, 0.06, WHITE if light else INK, "ArchivoBlack-Regular", fit=0.5)
        surface(f"small{i}", colour, rough=0.5, wear=0.12, under=rgb(196, 180, 156), under_metal=0, dust=0.55, seed=90 + i, pictures=[
            dict(image=c.finish(f"small{i}"), at=(0, 0.23, 0.2), size=(0.62, 0.46, 0.05)),
        ])
        m = Mesh()
        m.box((0, 0.23, 0), (0.62, 0.46, 0.4), f"small{i}")
        boxes.append(Piece(f"SmallBox{i}", m, density=1.1))
    surface("shelf_wood", rgb(96, 66, 42), rough=0.5, wear=0.3, under=rgb(150, 122, 88), under_metal=0, dust=0.4, grime=0.55, pattern=laminate, pattern_depth=0.006, seed=96)
    w = 14 / 3
    m = Mesh()
    m.box((0, 0, -0.93), (w, 7, 0.1), "shelf_wood")
    m.box((0, -3.25, 0), (w, 0.5, 1.9), "shelf_wood")
    for x in (-w / 2 + 0.06, w / 2 - 0.06):
        m.box((x, 0, 0), (0.12, 7, 1.98), "shelf_wood")
    levels = (-1.6, -0.2, 1.2, 2.5)
    for y in (*levels, 3.46):
        m.box((0, y - 0.05, 0.0), (w - 0.2, 0.1, 1.86), "shelf_wood")
    # Closed cupboards underneath
    for x in (-w / 4, w / 4):
        m.box((x, -2.33, 0.92), (w / 2 - 0.12, 1.32, 0.08), "shelf_wood", chamfer=0.02)
        m.cylinder((x * 0.18, -2.1, 0.95), (x * 0.18, -2.1, 1.02), 0.06, "trim", n=10)
    unit = Piece("BackShelfBay", m, density=0.55)
    dice, parts = random.Random(17), []
    for bay in range(3):
        at = move((bay - 1) * w, 0, 0)
        parts.append((unit, at))
        for y in levels:
            x = -w / 2 + 0.5
            while x < w / 2 - 0.45:
                kind = dice.choice(boxes)
                for k in range(dice.choice((1, 2, 2))):
                    parts.append((kind, at @ move(x + dice.uniform(-0.03, 0.03), y + k * 0.46, 0.5 + dice.uniform(-0.12, 0.1), ry=dice.uniform(-6, 6))))
                x += 0.66 if dice.random() < 0.8 else 1.2
    return Prop("BackShelf", [(piece, move(ry=-90) @ t) for piece, t in parts])


ATLASES = {
    "Shelving": dict(make=shelving, size=1024),
    "Cooler": dict(make=cooler, size=1024),
    "Counter": dict(make=counter, size=1024),
}
