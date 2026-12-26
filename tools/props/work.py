"""What the crew works with: the bench with the car parts, the parts themselves, and the uniforms.

A uniform is made for the plain body: a chest of 2 by 1.6 by 1 stud, hips of 2 by 0.4 by 1, legs of 1 by 1.2 by 1. The game
stretches each piece to the limb it hangs on, so it fits every avatar. They look along -Z.
"""

import math

from art import Card
from bake import Piece, Prop
from kit import Mesh, move
from shade import rgb, surface

CREAM, INK, RED = (228, 220, 196, 255), (28, 27, 26, 255), (150, 44, 36, 255)

# --------------------------------------------------------------------------------------------- the parts


def repairs():
    front = Card(6.6, 0.6, (0, 0, 0, 0), 180)
    front.text(1.5, 0.31, "CAR PARTS", 0.46, (222, 212, 184, 235), "Anton-Regular", fit=2.6)
    front.text(4.7, 0.2, "TAKE WHAT YOU NEED.", 0.17, (222, 212, 184, 225), "ArchivoBlack-Regular", fit=3.2)
    front.text(4.7, 0.43, "WRITE IT DOWN.  RAY", 0.17, (222, 212, 184, 225), "ArchivoBlack-Regular", fit=3.2)
    cell = Card(1.1, 0.5, (0, 0, 0, 0), 300)
    cell.rect(0, 0, 1.1, 0.5, fill=(206, 176, 62, 255), r=0.03)
    cell.text(0.55, 0.19, "LONG HAUL", 0.22, INK, "Anton-Regular", fit=0.96)
    cell.text(0.55, 0.39, "12 VOLT  STARTS IN THE COLD", 0.08, INK, "ArchivoBlack-Regular", fit=0.96)
    can = Card(0.76, 0.66, (0, 0, 0, 0), 300)
    can.rect(0, 0, 0.76, 0.66, fill=(36, 34, 32, 255), r=0.03)
    can.text(0.38, 0.2, "BLACK GOLD", 0.2, (222, 178, 74, 255), "Anton-Regular", fit=0.66)
    can.text(0.38, 0.42, "MOTOR OIL", 0.12, CREAM, "ArchivoBlack-Regular", fit=0.62)
    can.text(0.38, 0.55, "10W-40", 0.1, CREAM, "ArchivoBlack-Regular", fit=0.4)

    def planks(g):
        k = g.fract(g.z / 0.42)
        return None, g.smooth(k, 0.0, 0.06) * g.smooth(1.0 - k, 0.0, 0.06) * 0.7 + g.noise(2.0, at=g.stretched(0.6, 8, 8), detail=5) * 0.3

    def tread(g):
        a = g.math("ARCTAN2", g.z, g.x)
        k = g.math("ABSOLUTE", g.fract(a * (30 / math.tau) + g.math("ABSOLUTE", g.y) * 1.2) - 0.5)
        r = g.math("SQRT", g.x * g.x + g.z * g.z)
        return None, 1.0 - g.smooth(k, 0.34, 0.42) * g.smooth(r, 0.98, 1.03)

    surface("wood", rgb(104, 80, 56), rough=0.8, wear=0.35, grime=0.7, runs=0.2, splash=(0.0, 0.8), scratches=0.7, seed=2101, pattern=planks, pattern_depth=0.03, under=rgb(140, 116, 86), under_metal=0)
    surface("board", rgb(48, 70, 66), rough=0.65, wear=0.45, grime=0.5, scratches=0.8, seed=2102, under=rgb(112, 90, 66), under_metal=0,
            pictures=[dict(image=front.finish("partsfront"), at=(0, 2.42, 0.86), size=(6.6, 0.6, 0.3))])
    surface("iron", rgb(82, 82, 80), rough=0.55, metal=0.65, wear=0.25, rust=0.7, grime=0.5, seed=2103)
    surface("rubber", rgb(30, 30, 31), rough=0.86, wear=0.08, under=rgb(70, 68, 66), under_metal=0, dust=0.4, grime=0.3, scratches=0.1, seed=2104, pattern=tread, pattern_depth=0.05)
    surface("rim", rgb(142, 140, 134), rough=0.36, metal=0.85, wear=0.2, rust=0.35, grime=0.6, seed=2105)
    surface("case", rgb(34, 35, 38), rough=0.5, wear=0.2, under=rgb(82, 82, 84), under_metal=0, grime=0.4, seed=2106,
            pictures=[dict(image=cell.finish("cellside"), at=(0, -0.12, 0.4), size=(1.1, 0.5, 0.2)), dict(image=cell.finish("cellback"), at=(0, -0.12, -0.4), size=(1.1, 0.5, 0.2), facing="-z")])
    surface("lid", rgb(126, 36, 30), rough=0.5, wear=0.25, under=rgb(150, 90, 80), under_metal=0, grime=0.5, seed=2107)
    surface("lead", rgb(150, 148, 142), rough=0.5, metal=0.8, wear=0.1, grime=0.5, seed=2108)
    surface("tin", rgb(184, 134, 38), rough=0.42, metal=0.2, wear=0.35, rust=0.25, grime=0.5, seed=2109,
            pictures=[dict(image=can.finish("oilfront"), at=(0, -0.14, 0.275), size=(0.76, 0.66, 0.16)), dict(image=can.finish("oilback"), at=(0, -0.14, -0.275), size=(0.76, 0.66, 0.16), facing="-z")])

    # ---- a battery
    m, d = Mesh(), Mesh()
    m.box((0, -0.11, 0), (1.3, 0.78, 0.8), "case", chamfer=0.03)
    m.box((0, 0.3, 0), (1.34, 0.1, 0.84), "lid", chamfer=0.02)
    for x in (-0.42, 0.42):
        m.cylinder((x, 0.34, 0.18), (x, 0.5, 0.18), 0.09, "lead", r2=0.08, n=10)
    for i in range(6):
        d.cylinder((-0.5 + i * 0.2, 0.34, -0.16), (-0.5 + i * 0.2, 0.375, -0.16), 0.07, "lid", n=10)
    m.box((0, 0.42, -0.16), (1.1, 0.05, 0.1), "case", chamfer=0.015)
    battery = Piece("Battery", m, d, reach=0.05)

    # ---- a wheel, lying down
    m, d = Mesh(), Mesh()
    m.lathe([(0.62, -0.32), (0.74, -0.39), (0.98, -0.38), (1.08, -0.3), (1.1, 0), (1.08, 0.3), (0.98, 0.38), (0.74, 0.39), (0.62, 0.32)], "rubber", n=28)
    m.lathe([(0.02, 0.2), (0.24, 0.24), (0.3, 0.16), (0.5, 0.14), (0.58, 0.3), (0.64, 0.36), (0.66, 0.33), (0.6, 0.0)], "rim", n=20)
    m.lathe([(0.6, 0.0), (0.66, -0.33), (0.6, -0.36), (0.5, -0.1), (0.02, -0.12)][::-1], "rim", n=20)
    for i in range(5):
        a = math.tau * i / 5
        d.cylinder((0.2 * math.cos(a), 0.2, 0.2 * math.sin(a)), (0.2 * math.cos(a), 0.29, 0.2 * math.sin(a)), 0.04, "lead", n=6)
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        d.box((0.4 * math.cos(a), 0.15, 0.4 * math.sin(a)), (0.09, 0.05, 0.09), "case", chamfer=0.015)
    rolling = Piece("Wheel", m, d, reach=0.08)

    # ---- a can of oil
    m, d = Mesh(), Mesh()
    m.box((0, -0.14, 0), (0.9, 1.02, 0.55), "tin", chamfer=0.05)
    m.cylinder((-0.26, 0.36, 0), (-0.26, 0.6, 0), 0.13, "case", n=10)
    m.tube([(-0.02, 0.36, 0), (0.0, 0.56, 0), (0.3, 0.56, 0), (0.36, 0.36, 0)], 0.045, "tin", n=6)
    for y in (0.34, -0.62):
        d.box((0, y, 0), (0.94, 0.04, 0.59), "tin", chamfer=0.015)
    oil = Piece("Oil", m, d, reach=0.04)

    # ---- the bench. Zero is the ground in the middle, looking along +Z
    m, d = Mesh(), Mesh()
    m.box((0, 2.82, 0), (7, 0.16, 1.7), "wood", chamfer=0.02)
    m.box((0, 2.42, 0.8), (6.7, 0.62, 0.1), "board", chamfer=0.015)
    m.box((0, 0.72, -0.04), (6.6, 0.1, 1.4), "wood", chamfer=0.015)
    for x in (-3.25, 3.25):
        for z in (-0.68, 0.68):
            m.box((x, 1.37, z), (0.26, 2.74, 0.26), "wood", chamfer=0.025)
    for z in (-0.68,):
        m.box((0, 1.7, z), (6.3, 0.24, 0.1), "wood", chamfer=0.015)
    for x in (-3.25, 3.25):
        for z in (-0.68, 0.68):
            d.box((x, 0.1, z), (0.3, 0.2, 0.3), "iron", chamfer=0.02)
    for x in (-3.1, -1.05, 1.05, 3.1):
        for y in (2.2, 2.64):
            d.cylinder((x, y, 0.84), (x, y, 0.88), 0.045, "iron", n=8)
    # On the board below: a crate of rags, a jack, a funnel
    m.box((-2.2, 1.12, 0), (1.3, 0.7, 0.95), "board", chamfer=0.02)
    m.box((2.45, 0.9, 0.05), (1.1, 0.26, 0.6), "iron", chamfer=0.04)
    m.tube([(2.2, 1.0, 0.05), (2.7, 1.42, 0.05)], 0.06, "iron", n=6)
    m.lathe([(0.05, 0.0), (0.07, 0.25), (0.3, 0.6)], "lid", c=(1.35, 0.78, 0.25), n=12)
    # The edges things stand in, so that nothing rolls off
    for x in (-3.42, 3.42):
        m.box((x, 2.97, 0), (0.1, 0.16, 1.6), "wood", chamfer=0.01)
    bench = Piece("BenchWood", m, d, reach=0.05, density=0.8)
    top = 2.9
    lying = [(bench, move())]
    lying += [(battery, move(x, top + 0.5, z, ry=turn)) for x, z, turn in ((-2.75, -0.1, 4), (-1.75, 0.15, -11))]
    lying += [(rolling, move(-0.02, top + 0.4, 0.08, ry=20)), (rolling, move(0.06, 1.17, 0.08, ry=61))]
    lying += [(oil, move(x, top + 0.65, z, ry=turn)) for x, z, turn in ((1.62, -0.25, 8), (2.35, 0.14, -6), (3.0, -0.2, 14))]
    return [Prop("PartsBench", lying), Prop("CarBattery", battery), Prop("SpareWheel", rolling), Prop("OilCan", oil)]


# --------------------------------------------------------------------------------------------- the uniforms

CORNER = 0.08  # how round the corners of a body are


def around(hx, hz, gap=0.0):
    """Points around a body, from the front past its left side (+X) and its back to the front again, with its corners
    kept: a body underneath has them too. gap: how far from the middle of the front it starts and ends."""
    x, z, points = hx - CORNER, hz - CORNER, []

    def side(a, b, n):
        points.extend((a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n))

    def corner(cx, cz, start):
        turns = [math.radians(start + 22.5 * i) for i in range(1, 4)]
        points.extend((cx + CORNER * math.sin(t), cz - CORNER * math.cos(t)) for t in turns)

    side((gap, -hz), (x, -hz), 4)
    points.append((x, -hz))
    corner(x, -z, 0)
    side((hx, -z), (hx, z), 2)
    points.append((hx, z))
    corner(x, z, 90)
    side((x, hz), (-x, hz), 8)
    points.append((-x, hz))
    corner(-x, z, 180)
    side((-hx, z), (-hx, -z), 2)
    points.append((-hx, -z))
    corner(-x, -z, 270)
    side((-x, -hz), (-gap, -hz), 4)
    points.append((-gap, -hz))
    return points


def shell(m, rows, mat):
    """Cloth around a body: rows of (height, half width, half depth, gap at the front), from the bottom up."""
    rings = [[(x, y, z) for x, z in around(hx, hz, gap)] for y, hx, hz, gap in rows]
    m.loft([ring[::-1] for ring in rings], mat, caps=False, closed=False)
    return rings


def inside(m, rows, mat):
    """The back of a loose sheet: the game draws only one side of a face."""
    m.loft([[(x * 0.99, y, z + 0.012) for x, y, z in row][::-1] for row in rows], mat, caps=False, closed=False)


def ribbon(m, points, out, wide, thick, mat):
    """A flat strap along points. out: which way its face looks at each of them."""
    rings = []
    for i, p in enumerate(points):
        a, b = points[max(i - 1, 0)], points[min(i + 1, len(points) - 1)]
        f = [b[k] - a[k] for k in range(3)]
        o = out[i]
        s = [f[1] * o[2] - f[2] * o[1], f[2] * o[0] - f[0] * o[2], f[0] * o[1] - f[1] * o[0]]
        long = math.sqrt(sum(c * c for c in s)) or 1
        s = [c / long * wide / 2 for c in s]
        far = math.sqrt(sum(c * c for c in o)) or 1
        o = [c / far * thick for c in o]
        rings.append([tuple(p[k] + u * s[k] + v * o[k] for k in range(3)) for u, v in ((-1, 0), (1, 0), (1, 1), (-1, 1))])
    m.loft(rings, mat)


def weave(size, deep=0.8):
    def pattern(g):
        a = g.math("ABSOLUTE", g.fract((g.x + g.z) / size) - 0.5)
        b = g.math("ABSOLUTE", g.fract((g.y + (g.x + g.z) * 0.5) / size) - 0.5)
        folds = g.noise(1.4, at=g.stretched(1.6, 0.8, 1.6), detail=4)
        return None, (a + b) * (1 - deep) + folds * deep

    return pattern


CHEST_X, CHEST_Z, TOP = 1.07, 0.555, 0.8


def bodice(low, deep, cloth, trim, back, bottom=-0.86, closes=0.012):
    """A sleeveless vest. deep: how far down its opening goes."""
    rows = []
    for y, sx, sz in ((bottom, 1.0, 1.02), (-0.5, 1.0, 1.0), (-0.1, 1.0, 1.0), (0.2, 1.0, 1.0), (0.46, 1.0, 1.0), (0.66, 0.99, 0.99), (TOP - 0.02, 0.985, 0.985), (TOP + 0.05, 0.93, 0.92), (TOP + 0.075, 0.5, 0.66)):
        up = min(max((y - deep) / (TOP - deep), 0), 1)
        rows.append((y, CHEST_X * sx, CHEST_Z * sz, closes + 0.44 * up ** 0.85))
    rings = shell(low, rows, cloth)
    for side in (0, -1):  # a hem along the opening, over the shoulders and around the neck
        edge = [ring[side] for ring in rings]
        ribbon(low, edge, [(p[0] * 0.2, 0.3 if i > 6 else 0, -1) for i, p in enumerate(edge)], 0.1, 0.035, trim)
    neck = rings[-1]
    ribbon(low, neck, [(0, 1, 0)] * len(neck), 0.1, 0.035, trim)
    low.loft([[(x * k, y + h, z * k) for x, y, z in rings[0][::-1]] for k, h in ((1.0, 0.0), (1.02, 0.0), (1.02, 0.1), (1.0, 0.1))], trim, caps=False, closed=False)
    return rings


def uniforms():
    # Whoever works here has no name on it: it is stitched on, and new people get old vests.
    tag = Card(0.5, 0.2, (232, 226, 206, 255), 420)
    tag.rect(0, 0, 0.5, 0.07, fill=RED)
    tag.text(0.25, 0.035, "LAST STOP", 0.05, CREAM, "ArchivoBlack-Regular", fit=0.4)
    tag.text(0.25, 0.135, "NIGHT SHIFT", 0.09, INK, "Anton-Regular", fit=0.42)
    back = Card(1.5, 0.7, (0, 0, 0, 0), 300)
    back.text(0.75, 0.24, "Last Stop", 0.4, (226, 214, 184, 235), "Lobster-Regular", fit=1.3)
    back.text(0.75, 0.56, "HIGHWAY 9", 0.15, (226, 214, 184, 225), "ArchivoBlack-Regular", fit=0.95)
    cup = Card(0.9, 0.5, (0, 0, 0, 0), 340)
    cup.text(0.45, 0.17, "Last Stop", 0.26, (122, 44, 34, 240), "Lobster-Regular", fit=0.82)
    cup.text(0.45, 0.39, "COFFEE AND PIE", 0.1, (60, 44, 34, 235), "ArchivoBlack-Regular", fit=0.8)
    patch = Card(0.56, 0.26, (226, 214, 184, 255), 420)
    patch.rect(0.02, 0.02, 0.52, 0.22, outline=RED, line=0.015, r=0.03)
    patch.text(0.28, 0.1, "BAY 1", 0.12, RED, "Anton-Regular", fit=0.46)
    patch.text(0.28, 0.2, "PUMPS AND REPAIRS", 0.05, INK, "ArchivoBlack-Regular", fit=0.46)
    cloth = dict(rough=0.92, under_metal=0, under_rough=0.95, wear=0.12, scratches=0, grain=0.003, edge=0.02)

    surface("vest", rgb(124, 38, 34), under=rgb(158, 92, 80), grime=0.35, runs=0.1, seed=2201, pattern=weave(0.03), pattern_depth=0.007,
            pictures=[dict(image=back.finish("vestback"), at=(0, 0.2, CHEST_Z), size=(1.5, 0.7, 0.2), facing="+z")], **cloth)
    surface("hem", rgb(74, 26, 24), under=rgb(120, 66, 58), grime=0.4, runs=0.1, seed=2202, **cloth)
    surface("tag", rgb(232, 226, 206), rough=0.4, wear=0.1, under=rgb(150, 146, 136), under_metal=0, grime=0.2, seed=2203,
            pictures=[dict(image=tag.finish("nametag"), at=(-0.55, 0.32, -CHEST_Z - 0.04), size=(0.5, 0.2, 0.2), facing="-z")])
    surface("waist", rgb(38, 54, 50), under=rgb(84, 98, 92), grime=0.3, runs=0.1, seed=2204, pattern=weave(0.025), pattern_depth=0.006, **cloth)
    surface("lining", rgb(26, 36, 34), under=rgb(70, 82, 78), grime=0.3, runs=0.1, seed=2205, **cloth)
    surface("gold", rgb(176, 140, 70), rough=0.34, metal=0.9, wear=0.15, grime=0.4, seed=2206)
    surface("linen", rgb(206, 194, 164), under=rgb(226, 218, 196), grime=0.55, grime_colour=rgb(84, 58, 38), runs=0.3, seed=2207, pattern=weave(0.03), pattern_depth=0.008,
            pictures=[dict(image=cup.finish("apronfront"), at=(0, 0.06, -CHEST_Z), size=(0.9, 0.5, 0.2), facing="-z")], **cloth)
    surface("skirt", rgb(206, 194, 164), under=rgb(226, 218, 196), grime=0.6, grime_colour=rgb(84, 58, 38), runs=0.35, seed=2213, pattern=weave(0.03), pattern_depth=0.008, **cloth)
    surface("strap", rgb(128, 96, 62), rough=0.7, wear=0.3, under=rgb(162, 132, 96), under_metal=0, grime=0.5, seed=2208)
    surface("denim", rgb(44, 58, 82), under=rgb(108, 122, 144), grime=0.75, grime_colour=rgb(24, 22, 22), runs=0.35, seed=2209, pattern=weave(0.03), pattern_depth=0.008,
            **{**cloth, "wear": 0.3})
    surface("seam", rgb(170, 128, 70), rough=0.9, wear=0, seed=2210)
    surface("patch", rgb(226, 214, 184), rough=0.9, wear=0.1, under=rgb(180, 170, 150), under_metal=0, seed=2211,
            pictures=[dict(image=patch.finish("baypatch"), at=(-0.05, -0.12, -CHEST_Z - 0.07), size=(0.56, 0.26, 0.2), facing="-z")])
    surface("rag", rgb(150, 58, 44), under=rgb(176, 96, 80), grime=0.8, grime_colour=rgb(30, 26, 24), seed=2212, **{**cloth, "wear": 0.05})
    face = -CHEST_Z

    # ---- the clerk: a red vest with a badge, and the name of the place on the back
    m, d = Mesh(), Mesh()
    bodice(m, -0.05, "vest", "hem", None)
    m.box((-0.55, 0.32, face - 0.03), (0.5, 0.2, 0.03), "tag", chamfer=0.008)
    for x in (-0.56, 0.56):
        d.box((x, -0.46, face - 0.012), (0.56, 0.5, 0.03), "vest", chamfer=0.01)
        d.box((x, -0.2, face - 0.02), (0.58, 0.07, 0.04), "hem", chamfer=0.01)
    for y in (-0.16, -0.38, -0.6):
        d.cylinder((0.0, y, face - 0.03), (0.0, y, face - 0.06), 0.045, "tag", n=10)
    vest = Piece("Vest", m, d, reach=0.07, cut=False)

    # ---- the motel desk: a dark waistcoat with gold buttons, a watch chain, and a small key on it
    m, d = Mesh(), Mesh()
    bodice(m, -0.3, "waist", "lining", None, bottom=-0.94)
    for side in (-1, 1):  # points below the waist
        m.prism([(side * 0.02, -0.92), (side * 0.52, -0.92), (side * 0.24, -1.12)][:: side], face - 0.02, face - 0.07, "waist")
        d.box((side * 0.58, -0.42, face - 0.012), (0.46, 0.06, 0.04), "lining", chamfer=0.01)
    for y in (-0.38, -0.56, -0.74):
        m.cylinder((0, y, face - 0.02), (0, y, face - 0.065), 0.05, "gold", n=8)
    chain = [(0.02 + 0.5 * t, -0.56 - 0.2 * math.sin(math.pi * t) + 0.12 * t, face - 0.045) for t in (0, 0.2, 0.4, 0.6, 0.8, 1)]
    m.tube(chain, 0.016, "gold", n=5)
    m.cylinder((-0.6, 0.3, face - 0.02), (-0.6, 0.3, face - 0.05), 0.075, "gold", n=10)
    m.box((-0.6, 0.12, face - 0.035), (0.045, 0.24, 0.03), "gold")
    m.box((-0.56, 0.04, face - 0.035), (0.07, 0.045, 0.03), "gold")
    waistcoat = Piece("Waistcoat", m, d, reach=0.05, cut=False)

    # ---- the straps of an apron and of overalls: from the bib over the shoulders to the back
    def straps(m, mat, x, start, wide, crossed, end=-0.8):
        for side in (-1, 1):
            far = -side if crossed else side
            path = [(side * x, start, face - 0.02), (side * x, 0.62, face - 0.02), (side * x, TOP + 0.03, face * 0.86), (side * x, TOP + 0.07, face * 0.4), (side * x, TOP + 0.07, -face * 0.4), (side * x, TOP + 0.03, -face * 0.86), (side * x * 0.92, 0.6, -face + 0.02),
                    (far * x * (0.1 if crossed else 0.8), 0.05, -face + 0.02), (far * x * (0.8 if crossed else 0.7), end, -face + 0.02)]
            out = [(0, 0, -1), (0, 0.2, -1), (0, 1, -1), (0, 1, 0), (0, 1, 0), (0, 1, 1), (0, 0.2, 1), (0, 0, 1), (0, 0, 1)]
            ribbon(m, path, out, wide, 0.035, mat)

    def bib(m, mat, low, high, wide, narrow, trim):
        rows = []
        for i in range(4):
            t = i / 3
            w = wide + (narrow - wide) * t
            y = low + (high - low) * t
            rows.append([(w * (1 - 2 * k / 8), y, face - 0.012 - 0.03 * (1 - (2 * k / 8 - 1) ** 2)) for k in range(9)])
        m.loft(rows, mat, caps=False, closed=False)
        inside(m, rows, mat)
        ribbon(m, rows[-1], [(0, 0, -1)] * 9, 0.09, 0.03, trim)
        for k in (0, -1):
            ribbon(m, [r[k] for r in rows], [(0, 0, -1)] * 4, 0.06, 0.03, trim)

    # ---- the coffee counter: a linen apron that has seen a lot of coffee
    m, d = Mesh(), Mesh()
    bib(m, "linen", -0.86, 0.5, 0.92, 0.6, "strap")
    straps(m, "strap", 0.52, 0.42, 0.13, True)
    for x in (-0.52, 0.52):
        m.cylinder((x, 0.42, face - 0.03), (x, 0.42, face - 0.075), 0.055, "gold", n=8)
    apron = Piece("ApronTop", m, d, reach=0.04, cut=False)

    # Its skirt is split, so that whoever wears it can walk: a band around the hips, and a flap on each leg.
    def front(rows, back):
        """The front half around a body, and its sides as far back as `back`. Rows of (height, half width, depth)."""
        made = []
        for y, wide, z in rows:
            left = [p for p in around(wide, z)[:8]]  # the front from its middle, and its corner
            line = [(wide, back), *left[:0:-1], *((-x, d) for x, d in left), (-wide, back)]
            made.append([(x, y, d) for x, d in line])
        return made

    m, d = Mesh(), Mesh()
    rows = front(((-0.4, 1.1, 0.66), (-0.1, 1.09, 0.62), (0.26, 1.075, 0.56)), 0.12)
    m.loft(rows, "skirt", caps=False, closed=False)
    inside(m, rows, "skirt")
    m.loft([[(x, y, z) for x, z in around(1.1, 0.59)][::-1] for y in (0.1, 0.22)], "strap", caps=False, closed=False)
    m.box((0.35, 0.14, 0.62), (0.5, 0.16, 0.07), "strap", chamfer=0.02)  # the bow at the back
    m.box((-0.05, 0.14, 0.63), (0.3, 0.2, 0.09), "strap", chamfer=0.03)
    for x in (-0.1, 0.16):
        m.box((x, -0.18, 0.62), (0.13, 0.56, 0.03), "strap", chamfer=0.008)
    skirt = Piece("ApronSkirt", m, d, reach=0.05, cut=False)

    m, d = Mesh(), Mesh()
    rows = front(((-0.8, 0.6, 0.62), (-0.3, 0.58, 0.6), (0.2, 0.565, 0.575), (0.56, 0.55, 0.55)), -0.05)
    m.loft(rows, "skirt", caps=False, closed=False)
    inside(m, rows, "skirt")
    ribbon(m, rows[0], [(q[0], 0, q[2] * 2) for q in rows[0]], 0.07, 0.025, "strap")
    d.box((0, -0.2, -0.6), (0.72, 0.5, 0.03), "skirt", chamfer=0.01)
    d.box((0, 0.04, -0.59), (0.74, 0.05, 0.05), "strap", chamfer=0.01)
    flap = Piece("ApronFlap", m, d, reach=0.08, cut=False)

    # ---- the mechanic: blue overalls, dark with oil
    m, d = Mesh(), Mesh()
    bib(m, "denim", -0.86, 0.46, 1.0, 0.62, "denim")
    straps(m, "denim", 0.5, 0.4, 0.2, False)
    shell(m, [(-0.86, CHEST_X, CHEST_Z, 0), (-0.42, CHEST_X, CHEST_Z, 0)], "denim")
    for x in (-0.5, 0.5):
        m.box((x, 0.36, face - 0.065), (0.17, 0.15, 0.035), "gold", chamfer=0.012)
    m.box((-0.02, -0.1, face - 0.05), (0.74, 0.42, 0.03), "denim", chamfer=0.01)
    m.box((-0.05, -0.12, face - 0.07), (0.56, 0.26, 0.015), "patch")
    m.box((0.24, 0.13, face - 0.06), (0.05, 0.3, 0.05), "gold")
    d.box((0, 0.1, face - 0.055), (0.76, 0.03, 0.04), "seam")
    bibbed = Piece("OverallBib", m, d, reach=0.07, cut=False)

    m, d = Mesh(), Mesh()
    shell(m, [(-0.3, 1.02, 0.53, 0), (-0.22, 1.075, 0.56, 0), (0.1, 1.075, 0.56, 0), (0.27, 1.07, 0.555, 0)], "denim")
    m.loft([[(x * k, y, z * k) for x, z in around(1.02, 0.53)][::-1] for k, y in ((0.05, -0.31), (1.0, -0.3))], "denim", caps=False, closed=False)
    m.loft([[(x, y, z) for x, z in around(1.095, 0.58)][::-1] for y in (0.08, 0.24)], "strap", caps=False, closed=False)
    m.box((0, 0.16, -0.595), (0.26, 0.2, 0.05), "gold", chamfer=0.015)
    # A rag out of the back pocket
    ribbon(m, [(0.55, 0.14, 0.59), (0.57, -0.1, 0.62), (0.52, -0.38, 0.63), (0.58, -0.62, 0.62)], [(0, 0, 1)] * 4, 0.36, 0.05, "rag")
    hips = Piece("OverallHips", m, d, reach=0.04, cut=False)

    def leg(name, rows, extra=None):
        m, d = Mesh(), Mesh()
        shell(m, rows, "denim")
        for x in (-1, 1):
            d.box((x * rows[1][1], 0, 0), (0.03, rows[-1][0] - rows[0][0] - 0.02, 0.04), "seam")
        if extra:
            extra(m, d)
        return Piece(name, m, d, reach=0.04, cut=False, density=0.8)

    def knee(m, d):
        d.box((0, -0.42, -0.55), (0.7, 0.4, 0.03), "denim", chamfer=0.01)

    def cuff(m, d):
        m.loft([[(x, y, z) for x, z in around(0.6, 0.6)][::-1] for y in (-0.62, -0.42)], "denim", caps=False, closed=False)

    thigh = leg("OverallThigh", [(-0.68, 0.545, 0.545, 0), (-0.2, 0.55, 0.55, 0), (0.3, 0.55, 0.55, 0), (0.64, 0.535, 0.535, 0)], knee)
    shin = leg("OverallShin", [(-0.6, 0.58, 0.58, 0), (-0.2, 0.56, 0.56, 0), (0.3, 0.55, 0.55, 0), (0.66, 0.535, 0.535, 0)], cuff)
    return [
        Prop("UniformVest", vest), Prop("UniformWaistcoat", waistcoat), Prop("UniformApron", apron), Prop("UniformSkirt", skirt), Prop("UniformFlap", flap),
        Prop("UniformBib", bibbed), Prop("UniformHips", hips), Prop("UniformThigh", thigh), Prop("UniformShin", shin),
    ]


ATLASES = {
    "Repairs": dict(make=repairs, size=1024),
    "Uniforms": dict(make=uniforms, size=1024),
}
