"""Everything the store sells. One package of each is modelled; a shelf slot shows a group of them."""

import math
import random

from art import Card
from bake import Piece, Prop
from kit import Mesh, move, rounded
from shade import rgb, surface

WHITE, INK = (240, 234, 220, 255), (28, 24, 24, 255)
CLEAN = dict(wear=0, grime=0.25, runs=0, dust=0.25, scratches=0.05, grain=0.0015, edge=0.015)


def group(piece, wide, deep, high, across, along, up, turn=4, seed=1, missing=0):
    """A shelf slot's worth, facing +X: `wide` side by side, `deep` rows, `high` in a stack."""
    dice = random.Random(seed)
    parts = []
    for i in range(wide):
        for j in range(deep):
            shift = dice.uniform(-0.02, 0.02)
            for k in range(high):
                spin = 90 + dice.uniform(-turn, turn)
                x = -(j - (deep - 1) / 2) * along + dice.uniform(-0.03, 0.03)
                parts.append((piece, move(x, k * up, (i - (wide - 1) / 2) * across + shift, ry=spin)))
    return parts


def bag(mesh, w, h, thick, mat, seal=0.07, steps=(5, 6)):
    """A filled bag: flat and crimped at both ends, puffed in the middle."""
    nx, ny = steps
    dice = random.Random(w * 100 + h)
    dents = [[dice.uniform(-0.12, 0.12) for _ in range(nx + 1)] for _ in range(ny + 1)]
    for side in (1, -1):
        verts, faces = [], []
        for j in range(ny + 1):
            v = j / ny
            for i in range(nx + 1):
                u = i / nx * 2 - 1
                puff = max(0.0, math.sin(math.pi * v)) ** 0.55 * max(0.0, 1 - u * u) ** 0.5
                edge = 0 if i in (0, nx) or j in (0, ny) else 1
                z = thick / 2 * puff * (1 + dents[j][i] * edge)
                pinch = 1 - 0.07 * math.sin(math.pi * v)
                verts.append((u * w / 2 * pinch, v * h, side * max(z, 0.008)))
        for j in range(ny):
            for i in range(nx):
                a = j * (nx + 1) + i
                face = (a, a + 1, a + nx + 2, a + nx + 1)
                faces.append(face if side > 0 else face[::-1])
        mesh.add(verts, faces, mat, is_open=True)


def starburst(card, x, y, r, fill, spikes=14):
    card.poly(
        [
            (x + math.cos(math.pi * i / spikes) * r * (1 if i % 2 else 0.78), y + math.sin(math.pi * i / spikes) * r * (1 if i % 2 else 0.78))
            for i in range(spikes * 2)
        ],
        fill,
    )


def chips():
    c = Card(1.0, 1.3, (206, 124, 36, 255), 260)
    c.rect(0, 0, 1, 0.09, fill=(150, 78, 24, 255))
    c.rect(0, 1.21, 1, 0.09, fill=(150, 78, 24, 255))
    c.poly([(0, 0.62), (1, 0.42), (1, 0.98), (0, 1.12)], (236, 182, 62, 255))
    starburst(c, 0.5, 0.45, 0.42, (120, 34, 26, 255))
    c.text(0.5, 0.36, "RIDGE", 0.27, WHITE, "Bangers-Regular", fit=0.62)
    c.text(0.5, 0.56, "CHIPS", 0.2, (246, 200, 84, 255), "Bangers-Regular", fit=0.5)
    for i, (x, y) in enumerate(((0.3, 0.84), (0.52, 0.92), (0.72, 0.82))):
        c.circle(x, y, 0.13, fill=(214, 156, 66, 255), outline=(150, 96, 34, 255), line=0.012)
        for k in range(-2, 3):
            c.draw.line([((x + k * 0.05) * 260, (y - 0.09) * 260), ((x + k * 0.05) * 260, (y + 0.09) * 260)], fill=(176, 116, 44, 255), width=4)
    c.text(0.5, 1.12, "NOW WITH MORE RIDGE", 0.07, INK, "ArchivoBlack-Regular", fit=0.8)
    back = Card(1.0, 1.3, (190, 110, 32, 255), 200)
    back.rect(0.12, 0.3, 0.76, 0.6, fill=WHITE)
    for i in range(9):
        back.rect(0.18, 0.36 + i * 0.055, 0.64 - (i % 3) * 0.12, 0.018, fill=(90, 80, 70, 255))
    surface("chips", rgb(196, 118, 40), rough=0.28, metal=0.25, seed=11, pattern=lambda g: (None, g.noise(5.0, detail=4) ), pattern_depth=0.035, **CLEAN, pictures=[
        dict(image=c.finish("chips"), at=(0, 0.65, 0), size=(1.0, 1.3, 9)),
        dict(image=back.finish("chips_b"), at=(0, 0.65, 0), size=(1.0, 1.3, 9), facing="-z"),
    ])
    m = Mesh()
    bag(m, 1.0, 1.3, 0.42, "chips")
    return Prop("Chips", group(Piece("ChipBag", m, cut=False), 3, 2, 1, 1.06, 0.5, 0, seed=2))


def jerky():
    c = Card(0.62, 0.92, (92, 32, 26, 255), 300)
    c.rect(0, 0, 0.62, 0.12, fill=(36, 24, 22, 255))
    c.circle(0.31, 0.06, 0.03, fill=(150, 140, 120, 255))
    c.rect(0.05, 0.5, 0.52, 0.26, fill=(58, 24, 18, 255), r=0.04)
    for i in range(5):
        c.rect(0.08 + i * 0.095, 0.53 + (i % 2) * 0.02, 0.07, 0.19, fill=(118 + i * 8, 50, 34, 255), r=0.02)
    c.text(0.31, 0.24, "BIG BUCK", 0.16, WHITE, "Anton-Regular", fit=0.54)
    c.text(0.31, 0.38, "BEEF JERKY", 0.1, (222, 164, 72, 255), "Anton-Regular", fit=0.5)
    c.text(0.31, 0.84, "PEPPERED  3 OZ", 0.055, WHITE, "ArchivoBlack-Regular", fit=0.5)
    surface("jerky", rgb(70, 28, 24), rough=0.34, seed=12, pattern=lambda g: (None, g.noise(8.0, detail=3)), pattern_depth=0.02, **CLEAN, pictures=[
        dict(image=c.finish("jerky"), at=(0, 0.46, 0), size=(0.62, 0.92, 9)),
    ])
    m = Mesh()
    bag(m, 0.62, 0.92, 0.17, "jerky", steps=(3, 4))
    return Prop("Jerky", group(Piece("JerkyBag", m, cut=False), 5, 3, 1, 0.66, 0.34, 0, seed=3))


def candy():
    top = Card(0.98, 0.3, (170, 44, 96, 255), 260)
    top.text(0.49, 0.16, "NOUGAT NELL", 0.22, WHITE, "Lobster-Regular", fit=0.85)
    bar = Card(0.86, 0.22, (196, 62, 116, 255), 260)
    bar.rect(0, 0, 0.05, 0.22, fill=(230, 214, 190, 255))
    bar.rect(0.81, 0, 0.05, 0.22, fill=(230, 214, 190, 255))
    bar.text(0.43, 0.12, "Nougat Nell", 0.17, WHITE, "Lobster-Regular", fit=0.7)
    surface("candy_box", rgb(170, 44, 96), rough=0.55, seed=13, **{**CLEAN, "wear": 0.12}, under=rgb(196, 176, 150), under_metal=0, pictures=[
        dict(image=top.finish("candy_box"), at=(0, 0.15, 0.55), size=(0.98, 0.3, 0.1)),
    ])
    surface("candy_bar", rgb(196, 62, 116), rough=0.24, metal=0.2, seed=14, **CLEAN, pictures=[
        dict(image=bar.finish("candy_bar"), at=(0, 0, 0), size=(0.86, 0.22, 9), facing="+y"),
        dict(image=bar.finish("candy_bar2"), at=(0, 0, 0), size=(0.86, 0.22, 9)),
    ])
    tray = Mesh()
    t = 0.02
    tray.prism([(-0.55, 0), (0.55, 0), (0.55, 0.3), (0.3, 0.34), (-0.4, 0.62), (-0.55, 0.62)], -0.5, -0.5 + t, "candy_box", axis="x")
    tray.prism([(-0.55, 0), (0.55, 0), (0.55, 0.3), (0.3, 0.34), (-0.4, 0.62), (-0.55, 0.62)], 0.5 - t, 0.5, "candy_box", axis="x")
    tray.box((0, 0.15, 0.54), (0.96, 0.3, t), "candy_box")
    tray.box((0, 0.31, -0.54), (0.96, 0.62, t), "candy_box")
    tray.box((0, 0.02, 0), (0.96, 0.04, 1.06), "candy_box")
    one = Mesh()
    one.box((0, 0, 0), (0.86, 0.1, 0.21), "candy_bar", chamfer=0.03)
    tray, one = Piece("CandyTray", tray), Piece("CandyBar", one)
    dice, parts = random.Random(4), []
    for i in range(3):
        at = move(0, 0, (i - 1) * 1.08, ry=90 + dice.uniform(-3, 3))
        parts.append((tray, at))
        for row in range(4):
            for k in range(2 if row == 0 else 4 if row == 3 else 3):
                parts.append(
                    (one, at @ move(dice.uniform(-0.02, 0.02), 0.1 + k * 0.1, 0.38 - row * 0.25, ry=dice.uniform(-4, 4)))
                )
    return Prop("Candy", parts)


def noodles():
    c = Card(1.5, 0.6, (232, 222, 190, 255), 260)
    c.rect(0, 0, 1.5, 0.1, fill=(186, 44, 36, 255))
    c.rect(0, 0.48, 1.5, 0.12, fill=(186, 44, 36, 255))
    c.text(0.75, 0.24, "CUP", 0.2, (186, 44, 36, 255), "Anton-Regular", fit=0.5)
    c.text(0.75, 0.39, "NOODLES", 0.15, INK, "Anton-Regular", fit=0.6)
    c.text(0.2, 0.3, "HOT", 0.12, (206, 130, 40, 255), "Bangers-Regular")
    c.text(1.3, 0.3, "3 MIN", 0.12, (206, 130, 40, 255), "Bangers-Regular")
    lid = Card(0.56, 0.56, (0, 0, 0, 0), 260)
    lid.circle(0.28, 0.28, 0.27, fill=(196, 60, 46, 255))
    lid.circle(0.28, 0.28, 0.2, fill=(234, 224, 196, 255))
    lid.text(0.28, 0.28, "CHICKEN", 0.1, (150, 40, 32, 255), "Anton-Regular")
    surface("noodles", rgb(232, 222, 190), rough=0.45, seed=15, **CLEAN, pictures=[
        dict(image=c.finish("noodles"), at=(0, 0.33, 0), size=(1.5, 0.6), facing="round"),
        dict(image=lid.finish("noodles_lid"), at=(0, 0.66, 0), size=(0.56, 0.56, 0.1), facing="+y"),
    ])
    m = Mesh()
    m.lathe([(0.19, 0), (0.265, 0.62), (0.285, 0.63), (0.285, 0.66)], "noodles", n=12)
    return Prop("Noodles", group(Piece("NoodleCup", m), 5, 2, 2, 0.64, 0.6, 0.665, turn=30, seed=5))


def batteries():
    c = Card(0.52, 0.8, (34, 52, 48, 255), 300)
    c.rect(0, 0, 0.52, 0.28, fill=(196, 132, 40, 255))
    c.circle(0.26, 0.05, 0.03, fill=(60, 60, 60, 255))
    c.text(0.26, 0.17, "EVERLAST", 0.12, INK, "Anton-Regular", fit=0.46)
    c.text(0.26, 0.74, "AA  ·  4 PACK", 0.06, WHITE, "ArchivoBlack-Regular", fit=0.44)
    cell = Card(0.4, 0.4, (0, 0, 0, 0), 300)
    for i in range(4):
        cell.rect(0.01 + i * 0.1, 0.0, 0.08, 0.4, fill=(28, 30, 30, 255), r=0.01)
        cell.rect(0.01 + i * 0.1, 0.0, 0.08, 0.13, fill=(202, 140, 46, 255), r=0.01)
    surface("battery_card", rgb(34, 52, 48), rough=0.5, seed=16, **CLEAN, pictures=[
        dict(image=c.finish("battery"), at=(0, 0.4, 0), size=(0.52, 0.8, 0.02)),
    ])
    surface("battery_cell", rgb(70, 74, 72), rough=0.14, seed=17, **CLEAN, pictures=[
        dict(image=cell.finish("cells"), at=(0, 0.33, 0.1), size=(0.4, 0.4, 0.1), metal=0.7),
    ])
    m = Mesh()
    m.box((0, 0.4, 0), (0.52, 0.8, 0.02), "battery_card")
    m.box((0, 0.33, 0.05), (0.42, 0.42, 0.09), "battery_cell", chamfer=0.035)
    return Prop("Batteries", group(Piece("BatteryPack", m), 6, 4, 1, 0.55, 0.25, 0, seed=6))


def oil():
    c = Card(0.6, 0.6, (206, 164, 52, 255), 260)
    c.rect(0, 0.36, 0.6, 0.24, fill=(40, 48, 66, 255))
    c.text(0.3, 0.2, "PISTON PETE", 0.16, INK, "Anton-Regular", fit=0.54)
    c.text(0.3, 0.45, "10W-30", 0.14, WHITE, "Anton-Regular")
    c.text(0.3, 0.55, "MOTOR OIL", 0.06, WHITE, "ArchivoBlack-Regular")
    surface("oil", rgb(52, 62, 84), rough=0.38, seed=18, **CLEAN, pictures=[
        dict(image=c.finish("oil"), at=(-0.05, 0.42, 0.2), size=(0.6, 0.6, 0.1)),
    ])
    surface("oil_cap", rgb(196, 150, 44), rough=0.4, seed=19, **CLEAN)
    m = Mesh()
    body = rounded(0.78, 0.4, 0.09, 2)
    ring = lambda k, y, dx=0.0, kz=1.0: [(x * k + dx, y, -z * kz) for x, z in body]
    m.loft([ring(0.94, 0), ring(1, 0.04), ring(1, 0.78), ring(0.72, 0.98, 0.08, 0.8), ring(0.3, 1.08, 0.16, 0.55)], "oil")
    m.cylinder((0.16, 1.06, 0), (0.16, 1.22, 0), 0.1, "oil_cap", n=10)
    m.box((-0.25, 0.98, 0), (0.08, 0.2, 0.12), "oil")
    m.box((-0.06, 1.06, 0), (0.42, 0.07, 0.12), "oil")
    return Prop("MotorOil", group(Piece("OilJug", m, reach=0.02), 4, 2, 1, 0.84, 0.5, 0, seed=7))


def bottle(profile, name, mat, n=10):
    m = Mesh()
    for part, points in profile:
        m.lathe(points, part, n=n)
    return Piece(name, m)


def water():
    c = Card(1.1, 0.34, (60, 118, 168, 255), 260)
    c.poly([(0, 0.34), (0.3, 0.12), (0.5, 0.26), (0.75, 0.08), (1.1, 0.34)], (228, 238, 244, 255))
    c.text(0.55, 0.13, "PINE RIDGE", 0.15, WHITE, "BebasNeue-Regular")
    c.text(0.55, 0.27, "SPRING WATER", 0.08, (30, 60, 96, 255), "ArchivoBlack-Regular", fit=0.6)
    ribs = lambda g: (None, g.math("SINE", g.y * 46.0) * 0.5 + 0.5)
    surface("water", rgb(146, 184, 204), rough=0.12, seed=20, tone=0.16, pattern=ribs, pattern_depth=0.02, **CLEAN, pictures=[
        dict(image=c.finish("water"), at=(0, 0.62, 0), size=(1.1, 0.34), facing="round", rough=0.35),
    ])
    surface("water_cap", rgb(226, 232, 236), rough=0.4, seed=21, **CLEAN)
    p = bottle(
        [("water", [(0.17, 0), (0.185, 0.05), (0.185, 0.82), (0.15, 0.98), (0.07, 1.1), (0.07, 1.14)]), ("water_cap", [(0.085, 1.12), (0.085, 1.22)])],
        "WaterBottle", "water",
    )
    return Prop("Water", group(p, 4, 3, 1, 0.45, 0.44, 0, turn=25, seed=8))


def soda():
    c = Card(1.0, 0.5, (168, 28, 40, 255), 300)
    c.poly([(0, 0.4), (0.3, 0.28), (0.7, 0.36), (1.0, 0.22), (1.0, 0.36), (0.7, 0.48), (0.3, 0.4), (0, 0.5)], WHITE)
    c.text(0.5, 0.2, "Cherry", 0.24, WHITE, "Pacifico-Regular", fit=0.42)
    c.text(0.5, 0.42, "SODA", 0.09, (168, 28, 40, 255), "Anton-Regular")
    surface("soda", rgb(168, 28, 40), rough=0.22, metal=0.55, seed=22, **CLEAN, pictures=[
        dict(image=c.finish("soda"), at=(0, 0.28, 0), size=(1.0, 0.42), facing="round"),
    ])
    surface("tin", rgb(186, 186, 184), rough=0.28, metal=1.0, seed=23, **CLEAN)
    m = Mesh()
    m.lathe([(0.13, 0.0), (0.16, 0.05), (0.16, 0.5), (0.13, 0.55)], "soda", n=8)
    m.lathe([(0.135, 0.54), (0.13, 0.565)], "tin", n=8)
    d = Mesh()
    d.lathe([(0.135, 0.56), (0.12, 0.575), (0.108, 0.555)], "tin", n=20)
    d.box((0, 0.555, 0.03), (0.05, 0.01, 0.1), "tin")
    return Prop("Soda", group(Piece("SodaCan", m, d), 5, 3, 2, 0.37, 0.42, 0.575, turn=60, seed=9))


def coffee():
    c = Card(1.0, 0.42, (70, 44, 30, 255), 280)
    c.rect(0, 0.0, 1.0, 0.05, fill=(206, 170, 110, 255))
    c.rect(0, 0.37, 1.0, 0.05, fill=(206, 170, 110, 255))
    c.text(0.5, 0.17, "Night Owl", 0.17, WHITE, "Lobster-Regular", fit=0.46)
    c.text(0.5, 0.31, "ICED COFFEE", 0.08, (206, 170, 110, 255), "ArchivoBlack-Regular", fit=0.44)
    surface("coffee", rgb(122, 84, 56), rough=0.08, seed=24, **CLEAN, pictures=[
        dict(image=c.finish("coffee"), at=(0, 0.38, 0), size=(1.0, 0.42), facing="round", rough=0.5),
    ])
    surface("coffee_cap", rgb(40, 32, 28), rough=0.35, metal=0.6, seed=25, **CLEAN)
    p = bottle(
        [("coffee", [(0.16, 0), (0.175, 0.04), (0.175, 0.64), (0.11, 0.84), (0.105, 0.93)]), ("coffee_cap", [(0.125, 0.91), (0.125, 1.0)])],
        "CoffeeBottle", "coffee",
    )
    return Prop("Coffee", group(p, 4, 3, 1, 0.45, 0.44, 0, turn=25, seed=10))


def milk():
    c = Card(0.46, 0.8, (232, 232, 224, 255), 300)
    c.rect(0, 0.5, 0.46, 0.3, fill=(52, 88, 140, 255))
    c.poly([(0, 0.52), (0.14, 0.42), (0.28, 0.5), (0.4, 0.4), (0.46, 0.46), (0.46, 0.56), (0, 0.56)], (74, 118, 84, 255))
    c.text(0.23, 0.14, "MILK", 0.2, (52, 88, 140, 255), "Anton-Regular", fit=0.38)
    c.text(0.23, 0.3, "VITAMIN D", 0.055, INK, "ArchivoBlack-Regular", fit=0.36)
    c.text(0.23, 0.66, "HOLLOW CREEK\nDAIRY", 0.07, WHITE, "ArchivoBlack-Regular", fit=0.4, lines=1.1)
    lost = Card(0.46, 0.8, (232, 232, 224, 255), 300)
    lost.text(0.23, 0.1, "MISSING", 0.13, (150, 30, 26, 255), "Anton-Regular", fit=0.4)
    lost.rect(0.09, 0.2, 0.28, 0.32, fill=(120, 116, 108, 255))
    lost.circle(0.23, 0.33, 0.065, fill=(70, 66, 62, 255))
    lost.rect(0.14, 0.41, 0.18, 0.11, fill=(70, 66, 62, 255), r=0.04)
    lost.text(0.23, 0.58, "LAST SEEN: NIGHT SHIFT", 0.04, INK, "ArchivoBlack-Regular", fit=0.4)
    lost.text(0.23, 0.66, "HIGHWAY 9", 0.05, INK, "ArchivoBlack-Regular", fit=0.4)
    surface("milk", rgb(230, 230, 222), rough=0.5, seed=26, **CLEAN, pictures=[
        dict(image=c.finish("milk"), at=(0, 0.4, 0), size=(0.46, 0.8, 9)),
        dict(image=lost.finish("milk_side"), at=(0, 0.4, 0), size=(0.46, 0.8, 9), facing="+x"),
        dict(image=c.finish("milk_back"), at=(0, 0.4, 0), size=(0.46, 0.8, 9), facing="-z"),
        dict(image=lost.finish("milk_side2"), at=(0, 0.4, 0), size=(0.46, 0.8, 9), facing="-x"),
    ])
    m = Mesh()
    m.box((0, 0.4, 0), (0.46, 0.8, 0.46), "milk")
    m.prism([(0.23, 0.8), (0.02, 1.08), (0.02, 1.2), (-0.02, 1.2), (-0.02, 1.08), (-0.23, 0.8)], -0.23, 0.23, "milk", axis="x")
    return Prop("Milk", group(Piece("MilkCarton", m), 4, 3, 1, 0.49, 0.49, 0, turn=3, seed=11))


def goods():
    return [f() for f in (chips, jerky, candy, noodles, batteries, oil, water, soda, coffee, milk)]


ATLASES = {"Goods": dict(make=goods, size=1024)}
