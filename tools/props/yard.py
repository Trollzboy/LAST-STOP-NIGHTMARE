"""Outside: the lot, the back of the store and the woods."""

import math
import random

from mathutils import Vector

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve, move, rounded
from shade import rgb, surface

WHITE, INK = (232, 226, 206, 255), (24, 24, 25, 255)


def yard():
    waste = Card(4.4, 1.2, (0, 0, 0, 0), 150)
    waste.text(2.2, 0.38, "HOLLOW CREEK", 0.56, (214, 208, 186, 235), "Anton-Regular", fit=3.8)
    waste.text(2.2, 0.92, "WASTE  ·  NO DUMPING", 0.28, (214, 208, 186, 235), "Anton-Regular", fit=3.4)
    scrawl = Card(3.0, 1.2, (0, 0, 0, 0), 150)
    scrawl.text(1.5, 0.6, "it knocks back", 0.56, (196, 188, 170, 215), "PermanentMarker-Regular", fit=2.8)
    number = Card(1.0, 1.0, (0, 0, 0, 0), 160)
    number.text(0.5, 0.5, "LS", 0.7, WHITE, "Lobster-Regular", fit=0.9)

    def concrete(g):
        spots = g.noise(6.0, detail=8, rough=0.75)
        crack = 1.0 - g.smooth(g.math("ABSOLUTE", g.noise(0.9, detail=5, rough=0.6, seed=3.0) - 0.5), 0.0, 0.007)
        return g.mix(g.mix(rgb(104, 101, 94), rgb(146, 142, 132), spots), rgb(48, 45, 42), crack * 0.8), spots * 0.4 - crack

    surface("bin", rgb(48, 74, 58), rough=0.5, wear=0.55, rust=0.75, runs=0.7, grime=0.7, splash=(-2.45, 1.6), seed=151, pictures=[
        dict(image=waste.finish("waste"), at=(0, -0.55, 2.2), size=(4.4, 1.2, 0.5)),
        dict(image=scrawl.finish("scrawl"), at=(0.6, -0.1, -2.3), size=(3.0, 1.2, 0.3), facing="-z"),
    ])
    surface("bin_lid", rgb(32, 33, 34), rough=0.6, wear=0.2, under=rgb(84, 84, 82), under_metal=0, dust=0.5, grime=0.4, seed=152)
    surface("bag", rgb(20, 20, 22), rough=0.24, wear=0, dust=0.3, seed=153, pattern=lambda g: (None, g.noise(5.0, detail=5, bend=1.5)), pattern_depth=0.12)
    surface("wheel", rgb(30, 30, 31), rough=0.8, wear=0.1, dust=0.6, seed=154)
    surface("pole", rgb(112, 114, 114), rough=0.5, metal=0.7, wear=0.2, rust=0.5, runs=0.5, grime=0.5, splash=(-9, 2.5), seed=155)
    surface("pillar", rgb(178, 172, 156), rough=0.42, wear=0.35, rust=0.35, runs=0.6, grime=0.5, splash=(-7.2, 2.0), seed=157)
    surface("pillar_red", rgb(134, 44, 36), rough=0.38, wear=0.4, rust=0.4, runs=0.5, splash=(-7.2, 1.5), seed=158, pictures=[
        dict(image=number.finish("ls"), at=(0, -3.6, side * 0.77), size=(1.0, 1.0, 0.1), facing=f) for side, f in ((1, "+z"), (-1, "-z"))
    ])
    surface("bucket", rgb(44, 74, 116), rough=0.45, wear=0.2, under=rgb(110, 128, 150), under_metal=0, grime=0.6, dust=0.3, seed=159)
    surface("grey_water", rgb(46, 46, 40), rough=0.06, wear=0, grain=0, seed=160)
    surface("curb", rgb(128, 124, 115), rough=0.85, wear=0, grime=0.6, dust=0.3, seed=161, pattern=concrete, pattern_depth=0.05)
    surface("curb_edge", rgb(186, 150, 42), rough=0.6, wear=0.95, under=rgb(120, 116, 108), under_metal=0, under_rough=0.9, rust=0.15, grime=0.6, splash=(-0.25, 0.3), seed=162)

    # Dumpster, drawn with its front towards +Z
    m, d = Mesh(), Mesh()
    m.prism([(-2.25, -2.0), (2.0, -2.0), (2.3, 1.0), (2.3, 1.25), (-2.25, 1.95)], -3.72, 3.72, "bin", axis="x")
    m.prism([(-2.36, 1.72), (2.42, 1.0), (2.42, 1.24), (-2.36, 1.98)], -3.82, 3.82, "bin", axis="x")
    for x in (-2.6, -0.9, 0.9, 2.6):
        m.prism([(2.0, -1.95), (2.14, -1.95), (2.42, 0.95), (2.28, 0.95)], x - 0.11, x + 0.11, "bin", axis="x")
        m.box((x, 0, -2.32), (0.22, 3.6, 0.14), "bin")
    for side in (-1, 1):
        m.box((side * 3.86, 0.1, -0.1), (0.3, 0.6, 3.7), "bin", chamfer=0.02)
        for z in (-1.7, 1.6):
            m.box((side * 3.76, -0.95, z), (0.12, 1.6, 0.2), "bin")
        for z in (-1.6, 1.5):
            m.cylinder((side * 3.1 - 0.12, -2.22, z), (side * 3.1 + 0.12, -2.22, z), 0.23, "wheel", n=12)
            m.box((side * 3.1, -2.05, z), (0.4, 0.12, 0.4), "bin")
    d.box((0, -1.72, 2.05), (7.3, 0.03, 0.05), "bin")
    slope = math.degrees(math.atan2(0.74, 4.78))
    for side, lift in ((-1, 0), (1, 9)):
        with m.at(side * 1.9, 2.0, -2.38, rx=slope - lift), d.at(side * 1.9, 2.0, -2.38, rx=slope - lift):
            m.box((0, 0.05, 2.44), (3.76, 0.1, 4.94), "bin_lid", chamfer=0.03)
            m.box((0, 0.02, 4.9), (3.76, 0.22, 0.1), "bin_lid")
            for x in (-1.3, 0, 1.3):
                m.box((x, 0.12, 2.4), (0.34, 0.07, 4.5), "bin_lid", taper=(0.7, 0.98))
    for x, z, s in ((1.2, 1.5, 0.62), (2.5, 1.62, 0.5)):  # rubbish holding one lid open
        with m.at(x, 1.42, z, s=(s * 1.25, s * 0.62, s)):
            m.lathe([(0.3, -0.95), (0.86, -0.6), (1.05, 0), (0.8, 0.6), (0.24, 0.92)], "bag", n=10)
    bin_ = Piece("Dumpster", m, d, reach=0.03)

    # Lamp post: 18 high, with a bracket for the strip light on top (which stays the map's own part)
    m, d = Mesh(), Mesh()
    m.box((0, -8.93, 0), (1.3, 0.14, 1.3), "pole", chamfer=0.03)
    m.lathe([(0.42, -8.86), (0.42, -8.5), (0.31, -8.35), (0.2, 8.95)], "pole", n=10)
    for x in (-0.5, 0.5):
        for z in (-0.5, 0.5):
            m.cylinder((x, -8.86, z), (x, -8.7, z), 0.07, "pole", n=6)
    d.box((0, -6.9, 0.3), (0.3, 0.7, 0.05), "pole")
    m.box((0, 9.0, 0), (0.7, 0.16, 1.5), "pole", chamfer=0.03)
    for side in (-1, 1):
        m.tube([(side * 0.15, 7.6, 0), (side * 0.7, 8.6, 0), (side * 2.3, 9.02, 0)], 0.075, "pole", n=6)
        m.box((side * 2.3, 9.02, 0), (0.16, 0.12, 1.62), "pole")
    lamp = Piece("LampPost", m, d, reach=0.04, density=0.5)

    # Canopy pillar, with the bucket every station has
    m, d = Mesh(), Mesh()
    m.box((0, 1.7, 0), (1.42, 11.0, 1.42), "pillar", chamfer=0.08)
    m.box((0, -4.9, 0), (1.54, 3.6, 1.54), "pillar_red", chamfer=0.06)
    m.box((0, -6.95, 0), (1.8, 0.5, 1.8), "curb", chamfer=0.08)
    m.box((0, 7.02, 0), (1.7, 0.36, 1.7), "pillar", chamfer=0.05)
    m.cylinder((0.5, -3.1, 0.76), (0.5, 7.0, 0.76), 0.05, "pole", n=6)
    m.box((0.5, -2.7, 0.8), (0.3, 0.44, 0.2), "pole", chamfer=0.03)
    for y in (0.2, 3.9):
        d.box((0, y, 0), (1.44, 0.02, 1.44), "bin_lid")
    pillar = Piece("CanopyPillar", m, d, density=0.6)
    m, d = Mesh(), Mesh()
    m.box((0, 0.62, 0), (0.9, 0.1, 0.62), "bucket", chamfer=0.02)
    m.prism([(x * 0.82, y * 0.82) for x, y in rounded(0.86, 0.6, 0.1, 2)], 0, 0.58, "bucket", axis="y", top=rounded(0.86, 0.6, 0.1, 2))
    m.box((0, 0.672, 0), (0.74, 0.012, 0.46), "grey_water")
    m.tube([(0.1, 0.4, 0.0), (0.34, 1.5, -0.12)], 0.035, "pole", n=6)
    m.box((0.35, 1.55, -0.125), (0.5, 0.09, 0.07), "bin_lid")
    bucket = Piece("SqueegeeBucket", m, d, density=1.1)

    # Pump island: a stretch 4 long
    m, d = Mesh(), Mesh()
    edge = [(1.5, -0.25), (1.5, 0.12), (1.4, 0.25), (-1.4, 0.25), (-1.5, 0.12), (-1.5, -0.25)]
    m.prism([(1.42, -0.25), (1.42, 0.25), (-1.42, 0.25), (-1.42, -0.25)], -2, 2, "curb", axis="x")
    for side in (1, -1):
        m.prism([(side * 1.1, 0.252), (side * 1.42, 0.252), (side * 1.51, 0.16), (side * 1.51, -0.25), (side * 1.3, -0.25), (side * 1.3, 0.2)], -2, 2, "curb_edge", axis="x")
    island = Piece("IslandBay", m, d, density=0.9)
    return [
        Prop("Dumpster", [(bin_, move(ry=180))]),
        Prop("LampPost", lamp),
        Prop("CanopyPillar", [(pillar, move()), (bucket, move(-1.2, -6.7, 0.1, ry=90))]),
        Prop("Island", island),
    ]


# -------------------------------------------------------- see-through things


def fence():
    surface("wire", rgb(150, 152, 150), rough=0.42, metal=0.8, wear=0, rust=0.5, grime=0.2, runs=0, grain=0.001, seed=171)
    surface("fence_post", rgb(132, 134, 132), rough=0.45, metal=0.7, wear=0.1, rust=0.55, runs=0.4, splash=(-4, 1.2), seed=172)
    cell, size = 0.25, 2.0
    d = Mesh()
    n = round(size / cell)
    for i in range(-1, n + 2):  # each wire zigzags up, hooking round its neighbours
        x = -size / 2 + i * cell
        points = []
        for j in range(-1, 2 * n + 2):
            side = 1 if (i + j) % 2 else -1  # neighbours go opposite ways, so they hook into diamonds
            points.append((x + side * cell * 0.52, -size / 2 + j * cell / 2, 0.016 * side))
        d.tube(points, 0.019, "wire", n=6)
    m = Mesh()
    m.sheet([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], "wire")
    mesh = Piece("ChainLink", m, d, reach=0.08, card=True, density=1.0)
    m = Mesh()
    m.cylinder((0, -4, 0), (0, 4.1, 0), 0.13, "fence_post", n=8)
    m.lathe([(0.15, 0), (0.15, 0.08), (0.06, 0.16)], "fence_post", c=(0, 4.06, 0), n=8)
    m.tube([(0, 4.1, 0), (0, 4.75, -0.55)], 0.05, "fence_post", n=6)
    post = Piece("FencePost", m, density=0.35)
    m = Mesh()
    m.cylinder((-4, 0, 0), (4, 0, 0), 0.075, "fence_post", n=6)
    rail = Piece("FenceRail", m, density=0.35)
    m = Mesh()
    m.cylinder((-4, 0, 0), (4, 0, 0), 0.022, "fence_post", n=3)
    strand = Piece("FenceStrand", m, density=0.2)
    panel = []
    for i in range(4):
        for j in range(4):
            at = (-3 + i * 2, -3 + j * 2)
            panel.append((mesh, move(*at, 0.12)))
    fence_ = [*panel, (post, move(x=-4)), (rail, move(y=3.95)), (rail, move(y=-3.8))]
    fence_ += [(strand, move(y=4.25 + k * 0.24, z=-0.13 - k * 0.2)) for k in range(3)]
    # Half of a double gate, 8 wide and 9 high, on wheels, chained shut in the middle
    m = Mesh()
    for a, b in (((-3.9, -4.3), (-3.9, 4.4)), ((3.9, -4.3), (3.9, 4.4)), ((-3.9, 4.4), (3.9, 4.4)), ((-3.9, -4.3), (3.9, -4.3)), ((-3.9, 0.05), (3.9, 0.05)), ((-3.9, -4.3), (3.9, 0.05))):
        m.cylinder((*a, 0), (*b, 0), 0.1, "fence_post", n=8)
    bars = Piece("GateFrame", m, density=0.35)
    leaf = [(bars, move())]
    for i in range(4):
        for j in range(4):
            at = move(-2.92 + i * 1.95, -3.2 + j * 2.17, 0.06, s=(0.975, 1.085, 1))
            leaf.append((mesh, at))
    gate = [(p, move(x=side * 4) @ t) for side in (-1, 1) for p, t in leaf]
    dice = random.Random(2)
    m = Mesh()
    ring = [(math.cos(a) * 0.13, math.sin(a) * 0.075, 0) for a in (math.tau * i / 8 for i in range(9))]
    m.tube(ring, 0.026, "fence_post", n=4)
    link = Piece("ChainRing", m, density=0.8)
    for i in range(9):
        a = math.tau * i / 9
        gate.append((link, move(math.cos(a) * 0.36, 0.3 + math.sin(a) * 0.2 - 0.1, math.sin(a) * 0.3, rx=90 * (i % 2), ry=dice.uniform(-20, 20), rz=math.degrees(a) + 90)))
    return [Prop("Fence", fence_), Prop("Gate", gate)]


def pine():
    def bark(g):
        n = g.noise(1.4, at=g.vector(g.x * 5.0, g.y * 0.8, g.z * 5.0), detail=8, rough=0.7, bend=0.7)
        return g.mix(rgb(38, 30, 25), rgb(104, 86, 70), n), n

    surface("bark", rgb(80, 64, 52), rough=0.95, wear=0, grime=0.2, runs=0, dust=0, scratches=0, seed=181, pattern=bark, pattern_depth=0.12)
    needles = lambda g: (g.mix(rgb(24, 38, 27), rgb(70, 88, 58), g.clamp(g.noise(2.2, detail=3) * 0.8 + g.math("ABSOLUTE", g.x) * 0.12)), None)
    surface("needles", rgb(48, 64, 44), rough=0.85, wear=0, grime=0, runs=0, dust=0, scratches=0, grain=0.001, seed=182, pattern=needles)

    # One bough, lying flat, 6 long and 3.4 wide, stem towards -Z ... tip at +Z
    dice = random.Random(12)
    d = Mesh()
    d.tube([(0, 0, -3), (0.04, 0, 0), (0, 0, 2.7)], [0.07, 0.05, 0.02], "bark", n=5)

    def spray(base, direction, long):
        """Needles all along a twig."""
        side = Vector((direction.z, 0, -direction.x)).normalized()
        count = int(long * 34)
        for k in range(count):
            at = base + direction * (long * k / count)
            for s in (-1, 1):
                lean = direction * dice.uniform(0.5, 0.9) + side * s + Vector((0, dice.uniform(-0.12, 0.35), 0))
                tip = at + lean.normalized() * dice.uniform(0.2, 0.34) * (1 - 0.35 * k / count)
                w = direction * 0.016
                d.add([tuple(at - w), tuple(at + w), tuple(tip)], [(0, 1, 2)], "needles", is_open=True)

    z = -2.7
    while z < 2.7:
        along = (z + 3) / 6  # widest a third of the way out, ragged all the way
        wide = min(along / 0.3, 1) ** 0.7 * (1 - max(along - 0.3, 0) / 0.78)
        for s in (-1, 1):
            long = 1.95 * max(wide, 0.14) * dice.uniform(0.55, 1.0)
            direction = Vector((s, 0, dice.uniform(0.5, 0.95))).normalized()
            base = Vector((0, 0, z + dice.uniform(-0.1, 0.1)))
            d.tube([tuple(base), tuple(base + direction * long)], [0.024, 0.008], "bark", n=3)
            spray(base, direction, long)
            for k in (0.35, 0.66):
                for turn in (-0.55, 0.6):
                    c, s_ = math.cos(turn), math.sin(turn)
                    a = Vector((direction.x * c - direction.z * s_, 0, direction.x * s_ + direction.z * c))
                    spray(base + direction * long * k, a, long * dice.uniform(0.25, 0.42))
        z += 0.31
    spray(Vector((0, 0, -1.8)), Vector((0, 0, 1)), 4.6)

    m = Mesh()
    verts = [(x * 1.85, 0, z) for z in (-3, 0, 3) for x in (-1, 1)]
    m.add(verts, [(0, 2, 3, 1), (2, 4, 5, 3)], "needles", is_open=True)
    droop = lambda v: (v[0], v[1] - ((v[2] + 3) / 6) ** 2 * 0.8, v[2])
    bough = Piece("Bough", m, d, reach=0.4, card=True, density=1.5, bend=droop)

    m = Mesh()
    m.tube([(0, 0, 0), (0.1, 9, 0.06), (0.03, 20, 0), (0, 34.5, 0)], [0.85, 0.62, 0.36, 0.06], "bark", n=8)
    m.lathe([(1.25, -0.2), (0.86, 0.9)], "bark", n=8)
    trunk = Piece("PineTrunk", m, density=0.3)

    def tree(name, seed, bare):
        dice = random.Random(seed)
        parts = [(trunk, move(y=-8.1))]
        y, spin = bare, dice.uniform(0, 360)
        while y < 34:
            k = (y - bare) / (34 - bare)
            long = (1 - k) ** 0.85 * 8.6 + 1.1
            if k < 0.12:
                long *= 0.72
            count = 6 if k < 0.55 else 5 if k < 0.8 else 4
            for i in range(count):
                if dice.random() < 0.07:
                    continue
                size = long * dice.uniform(0.82, 1.12) / 6
                lean = 24 - 44 * k + dice.uniform(-7, 7)  # low ones hang, high ones reach up
                a = spin + 360 * i / count + dice.uniform(-14, 14)
                at = move(0, y - 8.1 + dice.uniform(-0.3, 0.3), 0, ry=a) @ move(rx=lean) @ move(z=3 * size, rz=dice.uniform(-16, 16), s=(size * 1.18, 1, size))
                hang = at @ move(y=-0.25, rz=90 + dice.uniform(-20, 20), s=(0.62, 1, 0.94))  # needles hanging under it
                parts += [(bough, at), (bough, hang)]
            spin += 34
            y += 1.3 + (1 - k) * 0.75
        parts += [(bough, move(0, 25.7, 0, ry=t, rx=-90, s=(0.3, 0.2, 0.42))) for t in (0, 90, 180, 270)]
        return Prop(name, parts, round_from=(0, 0))

    return [tree("PineA", 5, 6.5), tree("PineB", 23, 10.5)]


ATLASES = {
    "Yard": dict(make=yard, size=1024),
    "Fence": dict(make=fence, size=512, cutout=True),
    "Pine": dict(make=pine, size=1024, cutout=True),
}
