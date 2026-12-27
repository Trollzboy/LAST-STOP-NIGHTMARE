"""Two cars nobody came back for. They have the shapes of the cars that still drive by. Their wheels stand at y = 0."""

import math
import random

from mathutils import Vector

from bake import Piece, Prop
from cars import AXLE, body, cabin, fittings
from kit import Mesh, carve, move
from shade import rgb, surface

FLOOR = 1.32  # the middle of the body above the ground: the tyres are flat


def teeth(glass, out, dice, most):
    """What is left in the frame of a broken window. Every pane of cabin() is eight corners, the last four outside."""
    for k in range(0, len(glass.verts), 8):
        a, b, c, d = (glass.verts[k + 4 + i] for i in range(4))
        middle = (a + b + c + d) / 4
        away = (b - a).cross(d - a).normalized()
        for p, q in ((a, b), (b, c), (c, d), (d, a)):
            long = (q - p).length
            for _ in range(dice.randint(1, max(1, int(long * most)))):
                t, wide = dice.uniform(0.08, 0.92), dice.uniform(0.06, 0.24) / long
                one, two = p.lerp(q, max(0, t - wide)), p.lerp(q, min(1, t + wide))
                tip = one.lerp(two, dice.uniform(0.2, 0.8)).lerp(middle, dice.uniform(0.08, 0.2) if dice.random() < 0.75 else dice.uniform(0.25, 0.5))
                out.add([v + away * 0.015 for v in (one, two, tip)], [(0, 1, 2)], "shard", is_open=True)
                out.add([v + away * 0.012 for v in (one, tip, two)], [(0, 1, 2)], "shard", is_open=True)


def flat_wheel(m, side, z, tyre=True):
    x = side * 2.62
    if tyre:
        # Thirty years flat: the bottom has spread out on the ground
        t = Mesh()
        t.tube([(-0.36, 0.86, 0), (-0.33, 0.86, 0), (-0.2, 0.86, 0), (0.2, 0.86, 0), (0.33, 0.86, 0), (0.36, 0.86, 0)], [0.7, 0.9, 1.0, 1.0, 0.9, 0.7], "tyre", n=22)
        for i, v in enumerate(t.verts):
            low = max(0.0, 0.42 - v.y) / 0.56
            t.verts[i] = Vector((v.x * (1 + 0.55 * low), max(v.y, 0.03), v.z * (1 + 0.16 * low)))
        m.add([(x + v.x, v.y, z + v.z) for v in t.verts], t.faces, "tyre")
    m.tube([(x - 0.3, 0.86, z), (x + 0.32, 0.86, z), (x + 0.4, 0.86, z)], [0.66, 0.66, 0.2], "hub", n=14)
    m.tube([(x + 0.33 * side, 0.86, z), (x + 0.37 * side, 0.86, z)], [0.5, 0.42], "under", n=14)


def dent(verts, at, reach, push):
    for i, v in enumerate(verts):
        far = (v - Vector(at)).length / reach
        if far < 1:
            verts[i] = v + Vector(push) * (1 - far * far) ** 2


def wrecks():
    moss = dict(dust=1.0, dust_colour=rgb(62, 72, 40))
    base = dict(rough=0.75, tone=0.2, wear=0.5, under=rgb(96, 62, 44), under_metal=0.05, under_rough=0.9, rust=0.74, grime=0.85, runs=0.85, splash=(0.2, 1.8), scratches=0.2, grain=0.006, edge=0.07, **moss)

    def seams(doors, colour):
        def look(g):
            line = lambda across, at, along, low, high, wide=0.02: (1.0 - g.smooth(g.math("ABSOLUTE", across - at), wide * 0.55, wide)) * g.math("GREATER_THAN", along, low) * g.math("LESS_THAN", along, high)
            side = g.math("GREATER_THAN", g.math("ABSOLUTE", g.x), 2.55)
            total = 0.0
            for z in doors:
                total = g.math("MAXIMUM", line(g.z, z, g.y, 0.8, 4.5) * side, total)
            total = g.math("MAXIMUM", line(g.math("ABSOLUTE", g.x), 2.42, g.z, 4.75, 6.9), total)
            return g.mix(colour, rgb(20, 16, 14), total), 1.0 - total
        return look

    surface("saloon_rot", rgb(104, 112, 92), seed=1401, pattern=seams((-1.95, 0.95, 3.45), rgb(104, 112, 92)), pattern_depth=0.03, **base)
    surface("pickup_rot", rgb(132, 70, 46), seed=1402, pattern=seams((-2.2, 1.2), rgb(122, 66, 46)), pattern_depth=0.03, **base)
    surface("hole", rgb(7, 7, 8), rough=0.97, wear=0, grime=0, runs=0, dust=0, scratches=0, seed=1403)
    surface("shard", rgb(56, 64, 62), rough=0.12, wear=0, grime=0.4, runs=0, dust=0, scratches=0.3, seed=1404)
    surface("plastic", rgb(50, 48, 46), rough=0.9, wear=0.4, under=rgb(104, 100, 94), under_metal=0, grime=0.7, seed=1405, **moss)
    surface("chrome", rgb(126, 120, 110), rough=0.55, metal=0.6, wear=0.1, rust=0.95, grime=0.7, seed=1406)
    surface("mirror", rgb(70, 72, 70), rough=0.6, metal=0.4, wear=0, grime=0.8, seed=1407)
    surface("plate_front", rgb(150, 142, 118), rough=0.8, wear=0.2, rust=0.8, grime=0.8, seed=1408)
    surface("plate_rear", rgb(150, 142, 118), rough=0.8, wear=0.2, rust=0.8, grime=0.8, seed=1409)
    surface("under", rgb(26, 21, 17), rough=0.97, wear=0, rust=0.7, seed=1410)
    surface("arch", rgb(16, 14, 13), rough=0.97, wear=0, grime=0.3, seed=1411)
    surface("pipe", rgb(92, 66, 50), rough=0.9, metal=0.2, wear=0, rust=1.0, seed=1412)
    surface("tyre", rgb(42, 41, 40), rough=0.97, wear=0.15, under=rgb(78, 74, 68), under_metal=0, grime=0.7, seed=1413, **moss)
    surface("hub", rgb(104, 88, 76), rough=0.85, metal=0.2, wear=0.1, rust=1.0, grime=0.7, seed=1414)
    surface("engine", rgb(48, 42, 38), rough=0.9, metal=0.2, wear=0.2, rust=0.8, grime=0.8, seed=1415)
    surface("lamp_dead", rgb(112, 108, 94), rough=0.5, wear=0, grime=0.8, runs=0.5, dust=0.3, seed=1416)

    out = []
    for name, paint, tail in (("WreckSaloon", "saloon_rot", False), ("WreckPickup", "pickup_rot", True)):
        dice = random.Random(name)
        shell = body()
        hollow = Mesh()
        hollow.box((0, 1.0, -4.55), (4.5, 1.5, 3.5), "arch")  # where the engine is
        if tail:
            hollow.box((0, 1.7, 4.45), (4.76, 2.9, 4.5), "arch")
        shell = carve(shell, hollow)
        m, glass = Mesh(), Mesh()
        with m.at(y=FLOOR), glass.at(y=FLOOR):
            top = Mesh()
            if tail:
                cabin(top, glass, -2.95, 1.75, -1.35, 1.35, ((0.2, 0.93),))
            else:
                cabin(top, glass, -2.6, 4.75, -0.85, 3.05, ((0.17, 0.5), (0.535, 0.86)))
            for part in (shell, top):
                m.add([tuple(v) for v in part.verts], part.faces, paint)
                m.mats[-len(part.faces):] = [paint if q == "paint" else q for q in part.mats]
            trim = Mesh()
            fittings(trim, trim, tail)
            m.add([tuple(v) for v in trim.verts], trim.faces, "plastic")
            m.mats[-len(trim.faces):] = trim.mats
            m.box((0, 0.35, -4.5), (2.2, 0.9, 2.2), "engine", chamfer=0.12)
            m.box((0.1, 0.95, -4.4), (0.8, 0.4, 1.5), "engine", chamfer=0.08)
            m.lathe([(0.55, 0.9), (0.62, 0.98), (0.62, 1.15), (0.5, 1.22)], "engine", c=(0.1, 0.22, -4.6), n=12)
            for x in (-2.1, 2.1):
                m.box((x, 0.12, -7.02), (0.9, 0.56, 0.06), "hole" if x < 0 else "lamp_dead")
                m.box((x, 0.3, 7.03), (0.94, 0.5, 0.06), "lamp_dead")
        glass.mats = ["hole"] * len(glass.mats)
        m.add([tuple(v) for v in glass.verts], glass.faces, "hole")
        teeth(glass, m, dice, 2.2)
        if tail:
            # It met a tree with its left front corner, and the bonnet folded up in the middle
            dent(m.verts, (-2.6, 1.6, -7.4), 3.6, (0.7, 0.1, 2.0))
            for a, b in (((1.75, 2.62), (3.05, 4.7)), ((3.05, 4.7), (2.2, 6.7))):
                (y0, z0), (y1, z1) = a, b
                m.loft([[(-2.3, y0 + FLOOR - 0.35 + q, -z0), (2.3, y0 + FLOOR - 0.35 + q, -z0), (2.2, y1 + FLOOR - 0.35 + q, -z1), (-1.9, y1 + FLOOR - 0.6 + q, -z1 + 0.4)] for q in (0, 0.06)], paint)
            for side, z, has in ((-1, AXLE, True), (1, AXLE, True), (1, -AXLE, True), (-1, -AXLE, False)):
                flat_wheel(m, side, z, has)
            for x, z, turn in ((-1.2, 3.4, 20), (0.7, 5.2, -35), (1.4, 3.2, 70)):  # planks in the bed
                with m.at(x, FLOOR + 0.5, z, ry=turn, rz=6):
                    m.box((0, 0, 0), (0.6, 0.12, 2.4), "pipe")
        else:
            with m.at(0, FLOOR + 1.3, -2.75, rx=52):  # the bonnet stands open
                m.loft([[(-2.3, q, 0), (2.3, q, 0), (2.25, q + 0.02, -3.9), (-2.25, q + 0.02, -3.9)] for q in (0, 0.07)], paint)
            m.tube([(1.9, FLOOR + 1.1, -5.0), (1.9, FLOOR + 3.0, -4.4)], 0.04, "chrome", n=4)
            with m.at(-2.98, FLOOR, -1.95, ry=-58):  # so does the driver's door
                m.box((0, 0.28, 1.45), (0.16, 1.7, 2.84), paint, chamfer=0.05)
                m.tube([(0, 1.1, 0.12), (0.12, 2.86, 0.95), (0.12, 2.86, 2.62), (0, 1.1, 2.8)], 0.08, paint, n=4)
            for side in (-1, 1):
                for z in (-AXLE, AXLE):
                    flat_wheel(m, side, z)
            dent(m.verts, (0.6, 4.6, 1.4), 2.6, (0, -0.5, 0))  # a bough came down on the roof
        out.append(Prop(name, Piece(name, m, cut=False, density=0.62)))
    return out


ATLASES = {"Wrecks": dict(make=wrecks, size=1024)}
