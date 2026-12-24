"""What stands around the store: machines along its walls, and the shed behind the fence."""

import math
import random

from art import Card
from bake import Piece, Prop
from forecourt import CREAM, RED, screws
from kit import Mesh, curve
from shade import rgb, surface

WHITE, INK, BRICK = (232, 226, 206, 255), (24, 24, 25, 255), (134, 44, 36, 255)
OLD = dict(under=rgb(150, 148, 142), under_metal=0.2)


def machines():
    # ---------------------------------------------------------------- soda machine, front towards +Z
    front = Card(2.7, 5.6, (150, 38, 34, 255), 170)
    for i in range(40):
        front.rect(0, i * 0.14, 2.7, 0.14, fill=(150 - i, 38 - i // 3, 34 - i // 4, 255))
    front.poly([(0, 3.5), (2.7, 1.9), (2.7, 2.35), (0, 3.95)], (222, 212, 188, 255))
    front.poly([(0, 4.05), (2.7, 2.45), (2.7, 2.6), (0, 4.2)], (222, 212, 188, 255))
    front.text(1.35, 1.25, "Cherry", 1.05, (240, 230, 208, 255), "Lobster-Regular", fit=2.4)
    front.text(1.35, 2.0, "SODA", 0.42, (240, 230, 208, 255), "Anton-Regular")
    front.text(1.35, 4.8, "ICE COLD", 0.62, (240, 230, 208, 255), "Anton-Regular", fit=2.3)
    front.text(1.35, 5.3, "NO REFUNDS. NO EXCEPTIONS.", 0.13, (224, 190, 170, 255), "ArchivoBlack-Regular")
    keys = Card(0.8, 5.6, (52, 53, 55, 255), 170)
    for i, name in enumerate(("CHERRY", "CHERRY", "CHERRY", "WATER", "SOLD OUT", "CHERRY")):
        y = 0.35 + i * 0.38
        keys.rect(0.08, y, 0.64, 0.3, fill=(214, 206, 184, 255) if name != "SOLD OUT" else (90, 30, 26, 255), r=0.03)
        keys.text(0.4, y + 0.16, name, 0.13, INK if name != "SOLD OUT" else (230, 150, 120, 255), "ArchivoBlack-Regular", fit=0.56)
    keys.rect(0.12, 2.85, 0.56, 0.3, fill=(14, 14, 14, 255))
    keys.digits(0.18, 2.91, "0.75", 0.18, (206, 60, 40, 255), (40, 16, 12, 255))
    keys.text(0.4, 3.35, "COINS", 0.11, WHITE, "ArchivoBlack-Regular")
    keys.rect(0.36, 3.45, 0.08, 0.34, fill=(10, 10, 10, 255))
    keys.text(0.4, 4.1, "EXACT\nCHANGE", 0.12, (232, 196, 62, 255), "ArchivoBlack-Regular")
    keys.rect(0.2, 4.6, 0.4, 0.36, fill=(12, 12, 12, 255), outline=(140, 140, 138, 255), line=0.02)
    side = Card(3, 3, (0, 0, 0, 0), 90)
    side.text(1.5, 1.4, "Cherry", 1.3, (226, 214, 190, 235), "Lobster-Regular", fit=2.7)

    surface("vend", rgb(134, 36, 32), rough=0.36, wear=0.35, rust=0.4, runs=0.5, grime=0.55, scratches=0.5, splash=(-3.7, 1.4), seed=401, pictures=[
        dict(image=side.finish("vend_side"), at=(s * 1.8, 0.8, 0), size=(3, 3, 0.2), facing=f) for s, f in ((1, "+x"), (-1, "-x"))
    ])
    surface("vend_front", rgb(134, 36, 32), rough=0.16, wear=0.05, grime=0.4, scratches=0.5, seed=402, pictures=[
        dict(image=front.finish("vend_front"), at=(-0.35, 0.75, 1.5), size=(2.7, 5.6, 0.3), rough=0.14),
    ])
    surface("vend_keys", rgb(52, 53, 55), rough=0.4, metal=0.3, wear=0.25, rust=0.15, grime=0.4, seed=403, pictures=[
        dict(image=keys.finish("vend_keys"), at=(1.4, 0.75, 1.5), size=(0.8, 5.6, 0.3)),
    ])
    surface("vend_trim", rgb(140, 140, 136), rough=0.3, metal=0.85, wear=0.2, rust=0.35, grime=0.45, seed=404)
    surface("vend_dark", rgb(20, 20, 21), rough=0.5, wear=0.1, grime=0.3, seed=405)
    m, d = Mesh(), Mesh()
    m.box((0, 0.05, -0.1), (3.7, 7.5, 2.9), "vend", chamfer=0.06)
    m.box((-0.35, 0.75, 1.38), (2.7, 5.6, 0.14), "vend_front", chamfer=0.04)
    m.box((1.4, 0.75, 1.36), (0.8, 5.6, 0.1), "vend_keys")
    for x in (-1.74, 1.0, 1.84):
        m.box((x, 0.75, 1.42), (0.07, 5.7, 0.14), "vend_trim")
    for y in (-2.1, 3.6):
        m.box((0.05, y, 1.42), (3.65, 0.09, 0.14), "vend_trim")
    m.box((-0.35, -2.75, 1.36), (2.3, 0.86, 0.1), "vend_trim", chamfer=0.03)
    m.box((-0.35, -2.75, 1.4), (2.0, 0.6, 0.1), "vend_dark")
    with m.at(-0.35, -2.52, 1.44, rx=-14):
        m.box((0, 0, 0), (1.96, 0.34, 0.03), "vend_trim")
    for i in range(6):
        d.box((0, -3.3 - i * 0.06, 1.352), (3.0, 0.025, 0.01), "vend_dark")
    for i in range(6):
        d.box((1.4, 2.92 - i * 0.38, 1.415), (0.62, 0.02, 0.02), "vend_dark")
    screws(d, [(x, y, 1.35) for x in (-1.7, 1.7) for y in (-3.1, -2.4)], mat="vend_trim")
    for x in (-1.5, 1.5):
        m.box((x, -3.75, 0), (0.4, 0.1, 2.4), "vend_dark")
    soda = Piece("SodaMachine", m, d, reach=0.04, density=1.15)

    # ---------------------------------------------------------------- ice chest, sloping doors
    ice = Card(5, 1.5, (0, 0, 0, 0), 130)
    ice.text(2.5, 0.75, "ICE", 1.5, (56, 104, 140, 255), "Anton-Regular")
    for x in (0.7, 4.3):
        for a in range(0, 180, 60):
            s, c = math.sin(math.radians(a)) * 0.5, math.cos(math.radians(a)) * 0.5
            ice.draw.line([((x - c) * 130, (0.75 - s) * 130), ((x + c) * 130, (0.75 + s) * 130)], fill=(56, 104, 140, 255), width=12)
    price = Card(1.3, 0.8, (232, 226, 206, 255), 200)
    price.text(0.65, 0.26, "BAGGED ICE", 0.2, INK, "ArchivoBlack-Regular", fit=1.15)
    price.text(0.65, 0.56, "ASK CLERK FOR KEY", 0.12, BRICK, "ArchivoBlack-Regular", fit=1.15)
    surface("ice", rgb(192, 192, 184), rough=0.4, wear=0.3, rust=0.55, runs=0.7, grime=0.5, scratches=0.4, splash=(-1.8, 1.2), seed=411, **OLD, pictures=[
        dict(image=ice.finish("ice"), at=(0, -0.75, 1.36), size=(5, 1.5, 0.12)),
        dict(image=price.finish("ice_price"), at=(1.9, 0.12, 1.36), size=(0.9, 0.5, 0.12)),
    ])
    surface("ice_door", rgb(170, 172, 168), rough=0.32, metal=0.6, wear=0.2, rust=0.3, runs=0.6, grime=0.45, scratches=0.6, seed=412)
    surface("ice_black", rgb(28, 28, 29), rough=0.6, wear=0.2, grime=0.3, seed=413)
    m, d = Mesh(), Mesh()
    m.prism([(-1.35, -1.6), (1.35, -1.6), (1.35, 0.62), (-0.45, 1.75), (-1.35, 1.75)], -2.72, 2.72, "ice", axis="x")
    m.box((0, -1.7, -0.05), (5.2, 0.2, 2.4), "ice_black")
    slope = math.degrees(math.atan2(1.13, 1.8))
    for x in (-1.32, 1.32):
        with m.at(x, 1.2, 0.47, rx=slope), d.at(x, 1.2, 0.47, rx=slope):
            m.box((0, 0.05, 0), (2.5, 0.12, 1.96), "ice_door", chamfer=0.03)
            m.box((0, 0.15, 0.72), (0.9, 0.06, 0.09), "ice_black")
            for dx in (-0.4, 0.4):
                m.box((dx, 0.11, 0.72), (0.08, 0.1, 0.09), "ice_black")
            for dx in (-0.85, 0.85):
                d.box((dx, 0.12, -0.9), (0.3, 0.05, 0.14), "ice_black")
            d.box((0, 0.112, 0.1), (2.1, 0.012, 1.2), "ice_door")
    m.box((0, 0.36, 1.4), (0.24, 0.34, 0.08), "ice_black", chamfer=0.02)  # padlock
    m.tube(curve([(-0.07, 0.5, 1.42), (-0.06, 0.66, 1.42), (0.06, 0.66, 1.42), (0.07, 0.5, 1.42)], 3), 0.022, "ice_door", n=5)
    screws(d, [(x, y, 1.35) for x in (-2.55, 2.55) for y in (-1.4, 0.4)], mat="ice_door")
    freezer = Piece("IceChest", m, d, reach=0.04)

    # ---------------------------------------------------------------- pay phone on a wall, facing +Z
    top = Card(1.7, 0.4, (40, 62, 92, 255), 260)
    top.text(0.85, 0.21, "PHONE", 0.32, WHITE, "Anton-Regular")
    card = Card(1.0, 0.8, (222, 214, 192, 255), 300)
    card.text(0.5, 0.14, "LOCAL CALLS 25¢", 0.1, INK, "ArchivoBlack-Regular")
    card.text(0.5, 0.34, "OUT OF ORDER", 0.15, BRICK, "Anton-Regular")
    card.text(0.5, 0.6, "it still rings", 0.14, (40, 44, 90, 255), "PermanentMarker-Regular")
    pad = Card(0.6, 0.7, (96, 98, 98, 255), 300)
    for i, k in enumerate("123456789*0#"):
        x, y = 0.12 + (i % 3) * 0.18, 0.1 + (i // 3) * 0.165
        pad.rect(x - 0.07, y - 0.06, 0.14, 0.12, fill=(170, 172, 168, 255), r=0.02)
        pad.text(x, y, k, 0.09, INK, "ArchivoBlack-Regular")
    surface("phone_hood", rgb(66, 88, 112), rough=0.4, wear=0.35, rust=0.35, runs=0.5, grime=0.5, scratches=0.5, seed=421, **OLD, pictures=[
        dict(image=top.finish("phone_top"), at=(0, 1.48, 0.92), size=(1.7, 0.4, 0.12)),
    ])
    surface("phone_body", rgb(98, 100, 100), rough=0.34, metal=0.75, wear=0.25, rust=0.25, grime=0.5, scratches=0.8, seed=422, pictures=[
        dict(image=card.finish("phone_card"), at=(-0.18, 0.94, 0.45), size=(0.8, 0.6, 0.1)),
        dict(image=pad.finish("phone_pad"), at=(0.22, 0.12, 0.45), size=(0.6, 0.7, 0.1)),
    ])
    surface("phone_black", rgb(20, 20, 21), rough=0.35, wear=0.2, under=rgb(70, 70, 68), under_metal=0, grime=0.3, seed=423)
    m, d = Mesh(), Mesh()
    for x in (-0.95, 0.95):
        m.prism([(-0.02, -1.5), (0.5, -1.5), (0.92, 0.9), (0.92, 1.7), (-0.02, 1.7)], x - 0.04, x + 0.04, "phone_hood", axis="x")
    m.box((0, 1.48, 0.44), (1.86, 0.44, 0.92), "phone_hood")
    m.box((0, 0.1, 0.0), (1.86, 3.2, 0.06), "phone_hood")
    m.box((0, 0.12, 0.24), (1.24, 2.3, 0.42), "phone_body", chamfer=0.04)
    m.box((0.42, 0.98, 0.47), (0.22, 0.4, 0.06), "phone_black")
    m.box((-0.05, -0.72, 0.47), (0.5, 0.36, 0.05), "phone_black", chamfer=0.02)
    m.box((-0.44, 0.42, 0.5), (0.18, 0.1, 0.14), "phone_black")
    m.tube(curve([(-0.45, 0.72, 0.55), (-0.45, 0.6, 0.62), (-0.45, 0.1, 0.64), (-0.45, -0.38, 0.62), (-0.45, -0.5, 0.55)], 2), 0.07, "phone_black", n=8)
    for y in (0.72, -0.5):
        m.cylinder((-0.45, y, 0.6), (-0.45, y, 0.44), 0.13, "phone_black", n=12)
    m.tube(curve([(-0.45, -0.58, 0.56), (-0.42, -1.1, 0.62), (-0.1, -1.55, 0.5), (0.25, -1.3, 0.42), (0.35, -0.9, 0.4)], 4), 0.035, "vend_trim", n=6)
    m.box((0, -1.42, 0.34), (1.86, 0.06, 0.66), "phone_hood")
    screws(d, [(x, y, 0.45) for x in (-0.55, 0.55) for y in (-0.9, 1.18)], mat="vend_trim")
    phone = Piece("PayPhone", m, d, reach=0.03, density=1.5)

    # ---------------------------------------------------------------- gas bottles behind bars, facing +Z
    warn = Card(3, 0.8, (224, 216, 192, 255), 170)
    warn.rect(0, 0, 3, 0.3, fill=BRICK)
    warn.text(1.5, 0.16, "DANGER", 0.27, WHITE, "Anton-Regular")
    warn.text(1.5, 0.45, "PROPANE  ·  NO SMOKING", 0.17, INK, "ArchivoBlack-Regular", fit=2.8)
    warn.text(1.5, 0.67, "RETURN YOUR EMPTIES", 0.13, INK, "ArchivoBlack-Regular", fit=2.6)
    surface("cage", rgb(108, 110, 106), rough=0.45, metal=0.65, wear=0.3, rust=0.7, runs=0.5, grime=0.45, seed=431)
    surface("cage_sign", rgb(214, 206, 184), rough=0.4, wear=0.15, rust=0.25, runs=0.6, seed=432, **OLD, pictures=[
        dict(image=warn.finish("propane"), at=(0, 1.85, 1.38), size=(3, 0.8, 0.1)),
    ])
    surface("bottle", rgb(182, 180, 170), rough=0.42, wear=0.4, rust=0.55, runs=0.4, grime=0.6, scratches=0.6, seed=433, **OLD)
    surface("brass", rgb(150, 118, 62), rough=0.4, metal=0.9, wear=0.1, grime=0.5, seed=434)
    m, d = Mesh(), Mesh()
    for x in (-2.4, 2.4):
        for z in (-1.2, 1.2):
            m.box((x, 0, z), (0.14, 5.5, 0.14), "cage")
    for y in (-2.62, 0.05, 2.68):
        for z in (-1.2, 1.2):
            m.box((0, y, z), (4.8, 0.12, 0.12), "cage")
        for x in (-2.4, 2.4):
            m.box((x, y, 0), (0.12, 0.12, 2.4), "cage")
    m.box((0, 2.74, 0), (5.0, 0.06, 2.6), "cage")
    for y in (-2.56, 0.12):
        m.box((0, y, 0), (4.7, 0.05, 2.3), "cage")
    for i in range(1, 12):
        x = -2.4 + i * 0.4
        m.cylinder((x, -2.6, 1.2), (x, 2.65, 1.2), 0.026, "cage", n=5)
    for i in range(1, 6):
        for x in (-2.4, 2.4):
            m.cylinder((x, -2.6, -1.2 + i * 0.4), (x, 2.65, -1.2 + i * 0.4), 0.026, "cage", n=5)
    m.box((0, 1.85, 1.29), (3.0, 0.8, 0.06), "cage_sign")
    m.box((0.1, -0.2, 1.3), (0.3, 0.5, 0.14), "cage", chamfer=0.03)
    bottles = Mesh()
    bottles.lathe([(0.42, 0), (0.42, 0.14), (0.4, 0.15), (0.52, 0.3), (0.55, 0.45), (0.55, 1.2), (0.5, 1.42), (0.3, 1.58), (0.1, 1.62)], "bottle", n=14)
    bottles.lathe([(0.34, 1.52), (0.36, 2.0)], "bottle", n=10)
    bottles.lathe([(0.12, 1.6), (0.12, 1.86), (0.2, 1.88), (0.2, 1.96)], "brass", n=8)
    bottle = Piece("GasBottle", bottles)
    cage = Piece("PropaneCage", m, d)
    from kit import move

    spots = [(-1.7, -2.53, 0.2), (-0.55, -2.53, 0.3), (0.6, -2.53, 0.1), (1.72, -2.53, 0.3), (-1.7, 0.15, 0.1), (0.6, 0.15, 0.3)]
    gas = Prop("PropaneCage", [(cage, move())] + [(bottle, move(x, y, z, ry=i * 67)) for i, (x, y, z) in enumerate(spots)])

    # ---------------------------------------------------------------- newspaper box, facing +Z
    paper = Card(1.2, 1.2, (206, 198, 174, 255), 260)
    paper.text(0.6, 0.12, "HOLLOW CREEK HERALD", 0.13, INK, "Anton-Regular", fit=1.1)
    paper.rect(0.05, 0.21, 1.1, 0.012, fill=INK)
    paper.text(0.6, 0.38, "HIGHWAY 9\nCLOSES", 0.21, INK, "Anton-Regular", fit=1.05, lines=1.05)
    paper.rect(0.06, 0.74, 0.5, 0.4, fill=(120, 116, 104, 255))
    for i in range(7):
        paper.rect(0.62, 0.75 + i * 0.058, 0.5 if i % 3 else 0.4, 0.02, fill=(90, 86, 76, 255))
    band = Card(1.5, 0.36, (212, 172, 62, 255), 200)
    band.text(0.75, 0.19, "HERALD  50¢", 0.27, INK, "Anton-Regular", fit=1.35)
    surface("news", rgb(180, 140, 44), rough=0.42, wear=0.45, rust=0.5, runs=0.5, grime=0.5, splash=(-2, 1.2), scratches=0.5, seed=441, under=rgb(140, 138, 130), under_metal=0.3, pictures=[
        dict(image=band.finish("news_band"), at=(0, 0.18, 0.71), size=(1.5, 0.36, 0.1)),
    ])
    surface("news_window", rgb(60, 58, 52), rough=0.12, wear=0, grime=0.5, scratches=0.6, seed=442, pictures=[
        dict(image=paper.finish("news_paper"), at=(0, 1.05, 0.7), size=(1.2, 1.2, 0.2), rough=0.14),
    ])
    m, d = Mesh(), Mesh()
    m.prism([(-0.7, -1.0), (0.7, -1.0), (0.7, 1.75), (0.3, 1.98), (-0.7, 1.98)], -0.8, 0.8, "news", axis="x")
    m.box((0, 1.05, 0.71), (1.36, 1.36, 0.08), "news", chamfer=0.02)
    m.box((0, 1.05, 0.72), (1.2, 1.2, 0.08), "news_window")
    m.box((0, 0.44, 0.8), (0.7, 0.07, 0.1), "vend_trim")
    m.box((0.45, 2.02, 0.0), (0.42, 0.36, 0.5), "news", chamfer=0.03)
    for x in (-0.6, 0.6):
        for z in (-0.5, 0.5):
            m.box((x, -1.45, z), (0.12, 0.95, 0.12), "news")
    m.box((0, -1.94, 0), (1.5, 0.08, 1.3), "news", chamfer=0.02)
    screws(d, [(x, y, 0.7) for x in (-0.72, 0.72) for y in (-0.9, 1.65)], mat="vend_trim")
    news = Piece("NewsBox", m, d, reach=0.03, density=1.2)
    return [Prop("SodaMachine", soda), Prop("IceChest", freezer), Prop("PayPhone", phone), gas, Prop("NewsBox", news)]


def shed():
    r = random.Random(11)
    keep = Card(3, 1.6, (0, 0, 0, 0), 110)
    keep.text(1.5, 0.5, "NOT IN", 0.7, (206, 196, 172, 220), "PermanentMarker-Regular", fit=2.6)
    keep.text(1.5, 1.15, "THE HANDBOOK", 0.45, (206, 196, 172, 220), "PermanentMarker-Regular", fit=2.8)

    def boards(axis):
        def pattern(g):
            across = g.x if axis == "x" else g.z
            gap = g.smooth(g.math("ABSOLUTE", g.fract(across / 0.95) - 0.5), 0.455, 0.485)
            tone = g.noise(0.9, detail=2)
            return g.mix(g.mix(rgb(62, 54, 46), rgb(108, 98, 84), tone), rgb(10, 9, 8), gap), 1.0 - gap

        return pattern

    def ribs(g):
        wave = g.math("ABSOLUTE", g.fract(g.z / 0.5) - 0.5)
        return None, wave * 2.0

    look = dict(rough=0.9, wear=0.25, under=rgb(128, 118, 102), under_metal=0, grime=0.75, runs=0.75, splash=(-5.5, 2.6), scratches=0.4, pattern_depth=0.09)
    surface("shed_front", rgb(88, 78, 66), pattern=boards("x"), seed=451, **look, pictures=[
        dict(image=keep.finish("shed_words"), at=(5.4, -0.6, 8), size=(3, 1.6, 0.5)),
    ])
    surface("shed_side", rgb(88, 78, 66), pattern=boards("z"), seed=452, **look)
    surface("shed_beam", rgb(74, 64, 54), rough=0.9, wear=0.4, under=rgb(120, 108, 92), under_metal=0, grime=0.6, splash=(-5.5, 2), seed=453)
    surface("shed_roof", rgb(112, 108, 102), rough=0.6, metal=0.5, wear=0.2, rust=0.95, runs=0.6, grime=0.5, pattern=ribs, pattern_depth=0.1, seed=454)
    surface("shed_dark", rgb(6, 6, 7), rough=1.0, wear=0, seed=455)
    surface("shed_iron", rgb(60, 58, 56), rough=0.6, metal=0.6, wear=0.2, rust=0.9, seed=456)
    m, d = Mesh(), Mesh()
    # Walls: the gable ends face the station
    for z0, z1 in ((7.8, 8.0), (-8.0, -7.8)):
        m.prism([(-8.9, -5.5), (8.9, -5.5), (8.9, 4.3), (0, 8.3), (-8.9, 4.3)], z0, z1, "shed_front")
    for x in (-8.85, 8.85):
        m.box((x, -0.6, 0), (0.2, 9.8, 15.7), "shed_side")
    for x in (-8.85, 8.85):
        for z in (-7.95, 7.95):
            m.box((x, -0.6, z), (0.5, 9.8, 0.4), "shed_beam")
    m.box((0, 4.15, 8.05), (17.6, 0.45, 0.2), "shed_beam")
    # Roof, sagging a little, with a sheet that has come loose
    pitch = math.degrees(math.atan2(4.0, 8.9))
    for side in (-1, 1):
        with m.at(side * 4.7, 6.35, 0, rz=-side * pitch):
            m.box((0, 0.1, 0), (10.7, 0.12, 17.4), "shed_roof")
    with m.at(6.6, 5.75, 6.6, rz=-pitch - 7, ry=6):
        m.box((0, 0.1, 0), (5.4, 0.08, 2.9), "shed_roof")
    m.box((0, 8.45, 0), (0.8, 0.12, 17.4), "shed_roof")
    # A double door, one half hanging open onto nothing
    m.box((0, -1.4, 8.02), (7.2, 8.0, 0.06), "shed_dark")
    for x in (-3.75, 3.75):
        m.box((x, -1.4, 8.14), (0.4, 8.2, 0.3), "shed_beam")
    m.box((0, 2.75, 8.14), (7.9, 0.45, 0.34), "shed_beam")
    with m.at(-1.8, -1.45, 8.14), d.at(-1.8, -1.45, 8.14):
        m.box((0, 0, 0), (3.5, 7.9, 0.16), "shed_front")
        for y in (-3, 0, 3):
            m.box((0, y, 0.13), (3.4, 0.4, 0.12), "shed_beam")
        with m.at(0, -1.5, 0.12, rz=38):
            m.box((0, 0, 0), (4.0, 0.36, 0.1), "shed_beam")
        d.box((-1.1, 3, 0.2), (1.2, 0.14, 0.05), "shed_iron")
        d.box((-1.1, -3, 0.2), (1.2, 0.14, 0.05), "shed_iron")
    with m.at(3.6, -1.55, 8.2, ry=-52, rz=-2.5):
        m.box((-1.75, 0, 0), (3.5, 7.8, 0.16), "shed_front")
        for y in (-3, 0, 3):
            m.box((-1.75, y, 0.13), (3.4, 0.4, 0.12), "shed_beam")
    # A boarded window
    m.box((-6.2, 0.3, 8.02), (2.2, 2.4, 0.06), "shed_dark")
    for x, y, w, h in ((-6.2, 1.6, 2.7, 0.25), (-6.2, -1.0, 2.7, 0.25), (-7.4, 0.3, 0.25, 2.6), (-5.0, 0.3, 0.25, 2.6)):
        m.box((x, y, 8.1), (w, h, 0.2), "shed_beam")
    for y, turn in ((0.9, 9), (0.1, -6), (-0.5, 3)):
        with m.at(-6.2, y, 8.2, rz=turn):
            m.box((0, 0, 0), (3.1, 0.42, 0.08), "shed_beam")
    for _ in range(26):
        x, y = r.uniform(-8.5, 8.5), r.uniform(-5, 3.5)
        d.cylinder((x, y, 8.0), (x, y, 8.03), 0.05, "shed_iron", n=6)
    return [Prop("Shed", Piece("Shed", m, d, reach=0.08))]


ATLASES = {"Machines": dict(make=machines, size=1024), "Shed": dict(make=shed, size=1024)}
