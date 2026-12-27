"""The forest around the station: trees near and far, what grows and lies below them, and the ground itself.

Near the edge of where players can go stand whole trees. Further out they are painted on cards, and behind those a
wall of them closes the view: that is what makes a dense forest cheap enough for phones.
"""

import math
import random

import numpy as np
from PIL import Image, ImageDraw
from mathutils import Vector

import bake
from bake import Piece, Prop
from kit import Mesh, move
from neglect import cloud, fade, grid, step, tint
from shade import rgb, surface

QUIET = dict(wear=0, runs=0, dust=0, scratches=0)


def oval(d, x, z, turn, long, wide, mat, y):
    c, s = math.cos(turn), math.sin(turn)
    points = [(0, 0), (0.3, 0.5), (0.65, 0.42), (1, 0), (0.65, -0.42), (0.3, -0.5)]
    d.add([(x + c * p * long - s * q * wide, y, z + s * p * long + c * q * wide) for p, q in points], [(0, 1, 2, 3, 4, 5)], mat, is_open=True)


def card(name, w, h, fill, curl=0.35, density=1.0, mat="twig"):
    """A picture of what `fill` draws, lying flat with its roots at +Z."""
    d, m = Mesh(), Mesh()
    fill(d)
    m.add([(x * w / 2, 0, z * h / 2) for z in (-1, 0, 1) for x in (-1, 1)], [(0, 2, 3, 1), (2, 4, 5, 3)], mat, is_open=True)
    return Piece(name, m, d, reach=0.3, card=True, density=density, bend=lambda v: (v[0], v[1] + ((h / 2 - v[2]) / h) ** 2 * curl, v[2]))


def woods():
    def bark(a, b, high):
        def look(g):
            n = g.noise(1.2, at=g.vector(g.x * 4.5, g.y * high, g.z * 4.5), detail=8, rough=0.72, bend=0.8)
            return g.mix(a, b, n), n
        return look

    def rotten(g):
        n = g.noise(1.1, at=g.vector(g.x * 0.7, g.y * 4.0, g.z * 4.0), detail=8, rough=0.7, bend=0.6)
        moss = g.smooth(g.ny * 0.6 + g.noise(1.3, seed=8, detail=5), 0.62, 0.95)
        return g.mix(g.mix(rgb(34, 26, 21), rgb(96, 78, 60), n), rgb(58, 72, 34), moss), n

    leafy = lambda a, b, scale: (lambda g: (g.mix(a, b, g.clamp(g.noise(scale, detail=4))), None))
    surface("dead_bark", rgb(86, 78, 70), rough=0.95, grime=0.3, seed=1201, pattern=bark(rgb(40, 35, 32), rgb(126, 118, 106), 0.7), pattern_depth=0.12, **QUIET)
    surface("log_bark", rgb(72, 60, 48), rough=0.95, grime=0.4, seed=1202, pattern=rotten, pattern_depth=0.14, **QUIET)
    surface("heartwood", rgb(120, 92, 62), rough=0.9, grime=0.5, seed=1203, pattern=lambda g: (g.mix(rgb(62, 44, 30), rgb(140, 108, 74), g.noise(6, detail=6)), g.noise(6, detail=6)), pattern_depth=0.05, **QUIET)
    surface("twig", rgb(58, 50, 44), rough=0.95, grime=0, seed=1204, grain=0.001, **QUIET)
    surface("bush_leaf", rgb(50, 62, 36), rough=0.8, grime=0, seed=1205, grain=0.001, pattern=leafy(rgb(26, 36, 22), rgb(78, 88, 48), 1.7), **QUIET)
    surface("bush_dead", rgb(92, 66, 42), rough=0.9, grime=0, seed=1206, grain=0.001, pattern=leafy(rgb(48, 34, 24), rgb(122, 88, 52), 2.0), **QUIET)
    surface("frond", rgb(62, 76, 38), rough=0.8, grime=0, seed=1207, grain=0.001, pattern=leafy(rgb(32, 46, 24), rgb(92, 104, 52), 1.2), **QUIET)

    # ---- twigs without leaves, for the ends of dead branches
    def twigs(d):
        r = random.Random(4)

        def grow(x, z, turn, long, thick, depth):
            points = [(x, 0.0, z)]
            for _ in range(max(2, int(long / 0.28))):
                turn += r.uniform(-0.28, 0.28)
                x, z = x + math.cos(turn) * 0.28, z + math.sin(turn) * 0.28
                if abs(x) > 2.4 or z < -2.4:
                    break
                points.append((x, r.uniform(-0.03, 0.03), z))
                if depth < 4 and r.random() < 0.46:
                    grow(x, z, turn + r.choice((-1, 1)) * r.uniform(0.35, 0.95), long * r.uniform(0.35, 0.62), thick * 0.62, depth + 1)
            if len(points) > 1:
                d.tube(points, [max(0.016, thick * (1 - 0.75 * k / len(points))) for k in range(len(points))], "dead_bark", n=4)

        grow(0, 2.45, -math.pi / 2, 5.0, 0.12, 0)
        grow(0.02, 2.45, -math.pi / 2 - 0.35, 3.6, 0.08, 1)
        grow(-0.02, 2.45, -math.pi / 2 + 0.38, 3.8, 0.08, 1)

    twig = card("TwigCard", 5.0, 5.0, twigs, curl=0.5, density=1.3)

    def dead_tree(name, seed, tall, lean):
        """Bare, with a broken top. Nothing on it has been alive for years."""
        r = random.Random(seed)
        m, ends = Mesh(), []
        spine, x, z = [], 0.0, 0.0
        for k in range(8):
            t = k / 7
            spine.append(Vector((x, t * tall, z)))
            x += lean * tall / 7 * (0.4 + t) + r.uniform(-0.5, 0.5)
            z += r.uniform(-0.55, 0.55)
        base = tall * 0.032
        m.tube([(0, -0.4, 0), *[tuple(p) for p in spine]], [base * 1.75, base * 1.2, *[base * (1 - 0.1 * k) for k in range(1, 8)]], "dead_bark", n=8)
        for a in range(5):  # roots
            turn = a * math.tau / 5 + r.uniform(-0.3, 0.3)
            far = base * r.uniform(2.6, 4.0)
            m.tube([(math.cos(turn) * base * 0.6, base * 1.3, math.sin(turn) * base * 0.6), (math.cos(turn) * far * 0.6, 0.25, math.sin(turn) * far * 0.6), (math.cos(turn) * far, -0.25, math.sin(turn) * far)], [base * 0.6, base * 0.42, base * 0.12], "dead_bark", n=5)

        def branch(at, way, long, thick, depth):
            points, p = [at], at
            for k in range(3):
                way = (way + Vector((r.uniform(-0.32, 0.32), r.uniform(-0.12, 0.38), r.uniform(-0.32, 0.32)))).normalized()
                p = p + way * long / 3
                points.append(p)
                if depth < 1 and k < 2 and r.random() < 0.75:
                    side = Vector((-way.z, 0.35, way.x)) * r.choice((-1, 1))
                    branch(p, (way * 0.7 + side).normalized(), long * r.uniform(0.4, 0.6), thick * 0.55, depth + 1)
            m.tube([tuple(q) for q in points], [thick, thick * 0.78, thick * 0.55, thick * 0.32], "dead_bark", n=5)
            ends.append((p, way, long))

        for k in range(3, 8):
            for _ in range(2 if k < 7 else 3):
                turn, long = r.uniform(0, math.tau), tall * r.uniform(0.17, 0.3) * (1.15 - 0.07 * k)
                branch(spine[k] - Vector((0, 0.2, 0)), Vector((math.cos(turn), r.uniform(0.25, 0.8), math.sin(turn))).normalized(), long, base * (0.52 - 0.03 * k), 0)
        parts = [(Piece(name + "Wood", m, density=0.34), move())]
        for p, way, long in ends:
            s = max(0.55, long / 6.4)
            yaw = math.degrees(math.atan2(way.x, way.z)) + 180
            pitch = math.degrees(math.asin(max(-1, min(1, way.y))))
            for roll in (r.uniform(-20, 20), 80 + r.uniform(-20, 20)):
                parts.append((twig, move(p.x, p.y, p.z, ry=yaw) @ move(rx=pitch) @ move(rz=roll) @ move(z=-2.3 * s, s=s)))
        return Prop(name, parts)

    # ---- bushes: half their leaves are gone
    def bush(leaf, share, seed):
        def fill(d):
            r = random.Random(seed)
            for i in range(9):
                x, turn = r.uniform(-0.3, 0.3), -math.pi / 2 + r.uniform(-0.75, 0.75)
                z, points = 2.4, []
                for k in range(15):
                    points.append((x, r.uniform(-0.05, 0.05), z))
                    turn += r.uniform(-0.2, 0.2)
                    x, z = x + math.cos(turn) * 0.32, z + math.sin(turn) * 0.32
                    if abs(x) > 2.7 or z < -2.2:
                        break
                    if k > 2:
                        for _ in range(r.choice((2, 3, 4))):
                            a = turn + r.uniform(-1.5, 1.5)
                            if r.random() < share:
                                s = r.uniform(0.24, 0.44)
                                oval(d, x, z, a, s, s * 0.55, leaf if r.random() < 0.75 else "bush_dead", r.uniform(-0.1, 0.12))
                            else:
                                d.tube([(x, 0, z), (x + math.cos(a) * 0.4, 0.02, z + math.sin(a) * 0.4)], [0.018, 0.008], "twig", n=3)
                d.tube(points, [max(0.014, 0.05 * (1 - k / 16)) for k in range(len(points))], "twig", n=4)
        return fill

    green = card("BushCard", 6.0, 5.0, bush("bush_leaf", 0.82, 21), curl=0.8)
    bare = card("BushBareCard", 6.0, 5.0, bush("bush_dead", 0.3, 22), curl=0.8)

    def thicket(name, cards, count, seed, spread):
        r = random.Random(seed)
        parts = []
        for i in range(count):
            a, far = i * 2.399, spread * math.sqrt((i + 0.3) / count)
            s = r.uniform(0.7, 1.12) * (1.1 - 0.3 * far / spread)
            parts.append((cards[i % len(cards)], move(math.cos(a) * far, 2.42 * s - 0.15, math.sin(a) * far, ry=r.uniform(0, 360), s=s) @ move(rx=90 + r.uniform(-12, 12))))
        return Prop(name, parts, round_from=(0, 0))

    # ---- ferns: fronds that arch out of one point
    def frond(d):
        r = random.Random(6)
        for k in range(17):  # each leaflet stands on its own, with air between them
            t = k / 17
            z = 1.35 - 2.95 * t
            long = 0.78 * math.sin(math.pi * min(1, t * 0.84 + 0.15)) ** 0.8
            for s in (-1, 1):
                lean = 0.5 + r.uniform(-0.08, 0.08)
                turn = -lean if s > 0 else math.pi + lean
                oval(d, 0, z, turn, long, 0.13, "frond", r.uniform(-0.02, 0.05))
                for q in (0.3, 0.5, 0.7):
                    for up in (-1, 1):
                        oval(d, math.cos(turn) * long * q, z + math.sin(turn) * long * q, turn + up * 0.95, 0.15 * (1.15 - q), 0.06, "frond", 0.03)
        d.tube([(0, 0, 1.75), (0, 0, -1.6)], [0.03, 0.008], "twig", n=4)

    leaf = card("FrondCard", 1.7, 3.6, frond, curl=0, density=1.9)
    leaf.bend = lambda v: (v[0], -(((1.8 - v[2]) / 3.6) ** 2) * 1.5, v[2])

    def fern(name, plants, seed):
        """Several plants side by side: { x, z, how big, how many fronds }."""
        r = random.Random(seed)
        parts = []
        for x, z, size, count in plants:
            for i in range(count):
                parts.append((leaf, move(x, 0.1, z, ry=360 * i / count + r.uniform(-14, 14), s=size) @ move(rx=r.uniform(34, 60)) @ move(z=-1.8, rz=r.uniform(-15, 15), s=r.uniform(0.75, 1.05))))
        return Prop(name, parts, round_from=(0, 0))

    # ---- what fell down
    m = Mesh()
    r = random.Random(14)
    m.tube([(-9, 0.8, 0), (-5, 0.85, 0.15), (0, 0.92, -0.1), (5, 0.9, 0.2), (8.6, 1.0, 0.1)], [0.62, 0.78, 0.86, 0.95, 1.06], "log_bark", n=10)
    m.lathe([(0.96, 0), (0.7, 0.05)], "heartwood")
    m.verts[-32:] = [Vector((8.62 + v.y, 1.0 + v.x, 0.1 + v.z)) for v in m.verts[-32:]]
    for a in range(7):  # roots torn out of the ground
        turn, far = a * math.tau / 7 + r.uniform(-0.3, 0.3), r.uniform(1.7, 3.0)
        m.tube([(8.5, 1.0 + math.sin(turn) * 0.7, math.cos(turn) * 0.7), (9.2, 1.0 + math.sin(turn) * far * 0.7, math.cos(turn) * far * 0.7), (9.0 + r.uniform(0, 0.8), max(-0.2, 1.0 + math.sin(turn) * far), math.cos(turn) * far)], [0.34, 0.2, 0.05], "log_bark", n=5)
    for x, turn, long in ((-6.4, 0.7, 2.6), (-3.1, 2.2, 1.7), (1.6, 0.9, 1.3), (-7.8, 2.5, 2.2)):
        m.tube([(x, 0.95, 0), (x - 0.5, 0.95 + math.sin(turn) * long, math.cos(turn) * long)], [0.24, 0.05], "log_bark", n=5)
    log = Prop("FallenTrunk", Piece("FallenTrunk", m, density=0.42))

    m = Mesh()
    ring = [(1.62, -0.3), (1.2, 0.5), (1.06, 1.4), (1.0, 2.0)]
    m.lathe(ring, "log_bark", n=12)
    m.lathe([(0.99, 1.96), (0.93, 2.06)], "heartwood", n=12)
    for a in range(6):
        turn = a * math.tau / 6 + r.uniform(-0.2, 0.2)
        far = r.uniform(2.1, 3.0)
        m.tube([(math.cos(turn) * 0.9, 0.6, math.sin(turn) * 0.9), (math.cos(turn) * far * 0.7, 0.16, math.sin(turn) * far * 0.7), (math.cos(turn) * far, -0.2, math.sin(turn) * far)], [0.42, 0.26, 0.08], "log_bark", n=5)
    m.prism([(-0.7, -0.5), (0.35, -0.62), (0.1, 0.3)], 2.0, 2.75, "heartwood", axis="y", top=[(-0.55, -0.45), (-0.2, -0.5), (-0.35, -0.2)])
    stump = Prop("Stump", Piece("Stump", m, density=0.5))

    return [
        dead_tree("DeadTreeA", 31, 27, 0.05),
        dead_tree("DeadTreeB", 58, 21, -0.13),
        thicket("Bush", [green, bare, green], 11, 3, 2.3),
        thicket("BushBare", [bare], 9, 9, 2.2),
        fern("Fern", ((0, 0, 1.0, 9), (3.6, 1.6, 0.7, 7), (-2.4, 3.4, 0.8, 7), (-3.4, -2.6, 0.55, 6)), 2),
        log,
        stump,
    ]


# ------------------------------------------------- painted trees, for where nobody can go


def spruce(pen, lid, x0, floor, tall, wide, r, tone=1.0):
    """Draws one from the top down, bough by bough. All in pixels. `lid` gets the outline, `pen` the colours."""
    top = floor - tall
    lean = r.uniform(-0.02, 0.02) * tall
    at = lambda t: x0 + lean * (1 - t)
    trunk = max(1.5, tall * 0.011)
    for d, ink in ((pen, (int(46 * tone), int(38 * tone), int(32 * tone))), (lid, 255)):
        d.polygon([(at(0) - 0.6, top), (at(0) + 0.6, top), (x0 + trunk, floor), (x0 - trunk, floor)], fill=ink)
    bare = r.uniform(0.80, 0.93)  # no boughs below this
    t = 0.012
    while t < bare:
        reach = wide / 2 * (t ** 0.82) * r.uniform(0.72, 1.12) + 1
        if t > bare - 0.1:
            reach *= r.uniform(0.35, 0.8)
        y = top + t * tall
        for side in (-1, 1, 0):
            if r.random() < 0.06:
                continue
            far = reach * (r.uniform(0.75, 1.1) if side else r.uniform(0.1, 0.4) * r.choice((-1, 1)))
            droop = tall * r.uniform(0.012, 0.03) + abs(far) * 0.28
            n = max(4, int(abs(far) / 2.2))
            for k in range(n):
                p = k / n
                bx = at(t) + (side or 1) * far * p
                by = y + droop * p * p - tall * 0.004 * p
                light = tone * (0.5 + 0.55 * p + r.uniform(-0.14, 0.14))
                ink = (int(48 * light), int(62 * light), int(42 * light))
                hang = tall * r.uniform(0.008, 0.021) * (1.15 - 0.6 * p)
                for _ in range(2):
                    dx = (side or 1) * r.uniform(-0.1, 0.8) * hang
                    line = [bx, by, bx + dx, by + hang * r.uniform(0.6, 1.1)]
                    pen.line(line, fill=ink, width=2)
                    lid.line(line, fill=255, width=2)
        t += r.uniform(0.012, 0.02) * (0.7 + t)


def painted(h, w, trees, seed, haze=0.0):
    """trees: [(x, height, width, how light), ...] as shares of the picture, the furthest first."""
    more = 2 if h > 300 else 3
    H, W = h * more, w * more
    colour, lid = Image.new("RGB", (W, H), (18, 23, 18)), Image.new("L", (W, H), 0)
    pen, out = ImageDraw.Draw(colour), ImageDraw.Draw(lid)
    r = random.Random(seed)
    for x, tall, wide, tone in trees:
        spruce(pen, out, x * W, H - 1, tall * H, wide * H, r, tone)
    alpha = np.asarray(lid.resize((w, h), Image.LANCZOS), dtype=np.float64) / 255
    rgb_ = np.asarray(colour.resize((w, h), Image.LANCZOS), dtype=np.float64) / 255
    rgb_ = bake.grow(rgb_, alpha > 0.6) if (alpha > 0.6).any() else rgb_
    rgb_ = rgb_ * (1 - haze) + np.array([0.12, 0.145, 0.14]) * haze
    return rgb_, np.clip(alpha * 1.15, 0, 1), 0.95, None


def distance():
    def upright(name, w, h, paint, density, out=0.0):
        m = Mesh()  # `out`: how far the middle stands in front of the sides
        m.add([(x * w / 2, y * h / 2, out * (1 - abs(x))) for y in (-1, 1) for x in (-1, 0, 1)], [(0, 1, 4, 3), (1, 2, 5, 4)], "paint", is_open=True)
        return Piece(name, m, card=True, density=density, paint=(w, h, False, paint))

    surface("paint", rgb(50, 60, 44))
    r = random.Random(77)
    one = upright("SpruceA", 14.0, 36.0, lambda h, w: painted(h, w, [(0.5, 0.985, 0.36, 1.0)], 5), 1.5)
    two = upright("SpruceB", 12.0, 36.0, lambda h, w: painted(h, w, [(0.5, 0.985, 0.29, 0.92)], 9), 1.5)

    def wall(seed, gaps):
        def paint(h, w):
            q = random.Random(seed)
            trees = []
            for row, (tone, low, high) in enumerate(((0.5, 0.72, 0.98), (0.72, 0.62, 0.9), (0.95, 0.42, 0.72))):
                count = 11
                for i in range(count):
                    x = (i + 0.5 + q.uniform(-0.35, 0.35)) / count
                    if row == 2 and i in gaps:
                        continue
                    trees.append((0.06 + 0.88 * x, q.uniform(low, high), q.uniform(0.2, 0.32), tone))
            return painted(h, w, trees, seed, haze=0.12)
        return paint

    line_a = upright("WallA", 40.0, 30.0, wall(1, (3, 8)), 1.0, out=2.5)
    line_b = upright("WallB", 40.0, 30.0, wall(2, (5,)), 1.0, out=2.5)
    crossed = lambda name, piece: Prop(name, [(piece, move(0, 17.6, 0, ry=a)) for a in (0, 60, 120)], round_from=(0, 0))

    def stand(name, trees):
        """Some trees that always stand together, as one mesh: a phone would rather draw one thing than five."""
        parts = []
        for piece, x, z, size, turn in trees:
            parts += [(piece, move(x, 17.6 * size - 0.6, z, ry=turn + a, s=size)) for a in (0, 60, 120)]
        return Prop(name, parts, round_from=(0, 0))

    group_a = stand("SpruceGroupA", [(one, -9, 2, 1.0, 10), (two, 0.5, -8, 1.07, 40), (one, 10, 4, 0.84, 75), (two, 1, 9, 0.72, 20)])
    group_b = stand("SpruceGroupB", [(two, -11, -4, 0.92, 30), (one, -1, 6, 1.07, 55), (two, 8, -9, 1.0, 5), (one, 12, 7, 0.68, 80), (two, -8, 11, 0.6, 50)])
    bent = lambda name, piece: Prop(name, [(piece, move(0, 14.6, 0))])
    return [crossed("SpruceA", one), crossed("SpruceB", two), group_a, group_b, bent("TreeWallA", line_a), bent("TreeWallB", line_b)]


# ------------------------------------------------- the ground


def swell(u, v, seed=0.0):
    """How high a bank is, from 0 to 1. u and v go from -1 to 1. tools/patch-map-forest.luau has the same sum."""
    side = lambda q: max(0.0, 1 - q * q) ** 1.5
    return side(u) * side(v) * (0.82 + 0.18 * math.sin(2.6 * u + 1.7 * v + seed))


def earth():
    def floor(g):
        n = g.noise(2.6, detail=8, rough=0.7)
        moss = g.smooth(g.noise(0.35, seed=4, detail=5), 0.5, 0.66)
        needles = g.mix(rgb(44, 34, 26), rgb(104, 80, 54), n)
        return g.mix(needles, g.mix(rgb(34, 46, 26), rgb(74, 88, 46), n), moss), n

    def broken(a, b):
        return lambda g: (g.mix(a, b, g.noise(3.4, detail=8, rough=0.75)), g.noise(3.4, detail=8, rough=0.75))

    surface("forest_floor", rgb(74, 62, 44), rough=0.97, grime=0, seed=1301, grain=0.02, pattern=floor, pattern_depth=0.2, **QUIET)
    surface("concrete_top", rgb(120, 118, 110), rough=0.93, wear=0, grime=0.8, runs=0.3, dust=0.4, dust_colour=rgb(66, 72, 48), scratches=0.1, seed=1302, pattern=broken(rgb(92, 90, 84), rgb(142, 139, 130)), pattern_depth=0.03)
    surface("concrete_break", rgb(110, 104, 94), rough=0.97, wear=0, grime=0.9, runs=0, dust=0, scratches=0, seed=1303, grain=0.03)
    surface("tar_top", rgb(62, 63, 66), rough=0.92, wear=0, grime=0.5, runs=0, dust=0.3, dust_colour=rgb(74, 74, 58), scratches=0, seed=1304, grain=0.012, grain_scale=16.0, pattern=broken(rgb(46, 47, 50), rgb(82, 82, 84)), pattern_depth=0.02)
    surface("rail", rgb(150, 152, 148), rough=0.5, metal=0.6, wear=0.1, rust=0.75, runs=0.8, grime=0.6, seed=1305)
    surface("rail_post", rgb(104, 90, 72), rough=0.95, wear=0, grime=0.7, runs=0.5, dust=0, scratches=0, seed=1306, pattern=broken(rgb(66, 56, 44), rgb(124, 110, 90)), pattern_depth=0.05)

    n = 12
    m = Mesh()
    verts = [((i / n * 2 - 1) * 20, swell(i / n * 2 - 1, j / n * 2 - 1) * 7 - 0.35, (j / n * 2 - 1) * 20) for j in range(n + 1) for i in range(n + 1)]
    m.add(verts, [(j * (n + 1) + i, (j + 1) * (n + 1) + i, (j + 1) * (n + 1) + i + 1, j * (n + 1) + i + 1) for j in range(n) for i in range(n)], "forest_floor", is_open=True)
    bank = Prop("Bank", Piece("Bank", m, cut=False, density=0.085))

    def shards(w, d, count, seed, high, tilt, gap, top, side, edge=0.0):
        """A slab broken into pieces: the cells around `count` points. `edge` eats away the side at +Z."""
        r = random.Random(seed)
        mesh = Mesh()
        points = []
        while len(points) < count:
            p = (r.uniform(-w / 2, w / 2), r.uniform(-d / 2, d / 2))
            if all(math.dist(p, q) > math.sqrt(w * d / count) * 0.62 for q in points):
                points.append(p)
        for p in points:
            cell = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
            for q in points:
                if q == p:
                    continue
                nx, nz = q[0] - p[0], q[1] - p[1]
                long = math.hypot(nx, nz)
                nx, nz = nx / long, nz / long
                limit = ((p[0] + q[0]) * nx + (p[1] + q[1]) * nz) / 2 - gap / 2
                out = []
                for a, b in zip(cell, cell[1:] + cell[:1]):
                    da, db = a[0] * nx + a[1] * nz - limit, b[0] * nx + b[1] * nz - limit
                    if da <= 0:
                        out.append(a)
                    if da * db < 0:
                        k = da / (da - db)
                        out.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
                cell = out
                if len(cell) < 3:
                    break
            if len(cell) < 3 or edge and p[1] > d / 2 * (1 - edge * r.random()):
                continue
            cx, cz = sum(c[0] for c in cell) / len(cell), sum(c[1] for c in cell) / len(cell)
            rough = []
            for a, b in zip(cell, cell[1:] + cell[:1]):  # no straight edges
                rough.append(a)
                if math.dist(a, b) > 1.4:
                    push = r.uniform(-0.12, 0.04) * min(2, math.dist(a, b))
                    mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
                    away = math.dist((mx, mz), (cx, cz)) or 1
                    rough.append((mx + (mx - cx) / away * push, mz + (mz - cz) / away * push))
            with mesh.at(move(cx, r.uniform(-0.25, 0.25) * high, cz, rx=r.uniform(-tilt, tilt), rz=r.uniform(-tilt, tilt))):
                flat = [(x - cx, z - cz) for x, z in rough]
                inner = [(x * 0.985, z * 0.985) for x, z in flat]
                low, up = [(x, -0.5, z) for x, z in flat], [(x, high - 0.03, z) for x, z in flat]
                mesh.loft([low, up], side, caps=False)
                k = len(flat)
                mesh.add(up + [(x, high, z) for x, z in inner], [*[(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)], list(range(k, 2 * k))], top, is_open=True)
        # Loops may run either way round, so every top is turned upwards here.
        for i, f in enumerate(mesh.faces):
            if mesh.mats[i] == top:
                a, b, c = (mesh.verts[f[q]] for q in (0, 1, 2))
                if (b - a).cross(c - a).y < 0:
                    f.reverse()
        mesh.open_faces = {i for i in range(len(mesh.faces)) if mesh.mats[i] == top}
        return mesh

    slab_a = Prop("BrokenSlabA", Piece("BrokenSlabA", shards(16, 11, 9, 3, 0.3, 2.6, 0.22, "concrete_top", "concrete_break"), cut=False, density=0.7))
    slab_b = Prop("BrokenSlabB", Piece("BrokenSlabB", shards(12, 12, 13, 8, 0.24, 4.0, 0.3, "concrete_top", "concrete_break", edge=0.7), cut=False, density=0.7))
    edge = Prop("LotEdge", Piece("LotEdge", shards(20, 5, 24, 5, 0.13, 1.6, 0.16, "tar_top", "tar_top", edge=1.3), cut=False, density=0.8))

    m = Mesh()
    wave = [(0.0, 3.05), (0.22, 2.9), (0.05, 2.62), (0.05, 2.42), (0.24, 2.18), (0.0, 1.98)]
    rail = [*wave, *[(x - 0.07, y) for x, y in reversed(wave)]]
    bend = lambda x: (0.0 if x < 2 else -((x - 2) ** 2) * 0.03, 0.0 if x < 2 else -((x - 2) ** 2) * 0.012)
    m.loft([[(x, y + bend(x)[1], z + bend(x)[0]) for z, y in rail] for x in (-8, -4, 0, 2, 4, 6, 7.9)], "rail")
    for x, lean in ((-6.5, 2), (-0.5, -3), (5.4, 11)):
        with m.at(move(x, 0, bend(x)[0] - 0.32, rx=lean)):
            m.box((0, 1.3, 0), (0.5, 3.4, 0.5), "rail_post", chamfer=0.05)
            m.box((0, 2.5 + bend(x)[1], 0.28), (0.36, 0.62, 0.14), "rail", chamfer=0.03)
    guard = Prop("Guardrail", Piece("Guardrail", m, density=0.8))
    return [bank, slab_a, slab_b, edge, guard]


# ------------------------------------------------- painted on the ground


def pothole(h, w):
    x, y = grid(h, w)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2) + (cloud(h, w, 4, 131) - 0.5) * 0.55
    hole = 1 - step(far, 0.5, 0.58)
    rim = (1 - step(far, 0.6, 0.86)) * (1 - hole)
    stones = cloud(h, w, 42, 132, 0.3)
    rgb_ = tint(h, w, (34, 33, 32), (92, 88, 80), stones * hole)
    rgb_ = rgb_ * (1 - rim[..., None] * 0.35)
    height = -hole * 5 + stones * hole * 1.6 + cloud(h, w, 20, 133) * 0.4
    return rgb_, np.clip(hole * 0.97 + rim * 0.55 * cloud(h, w, 16, 134), 0, 0.97) * fade(x, y, 0.04), 0.95 - 0.25 * hole, height


def web(h, w):
    """Asphalt that has broken into scales: the lines between random points."""
    from scipy.spatial import cKDTree

    x, y = grid(h, w)
    r = np.random.default_rng(141)
    points = r.uniform(-1.1, 1.1, (150, 2))
    bend = (cloud(h, w, 14, 142) - 0.5) * 0.07
    near, _ = cKDTree(points).query(np.stack([(x + bend).ravel(), (y * 2 - 1 + bend.T[:h, :w].ravel().reshape(h, w) if h == w else y * 2 - 1 + bend).ravel()], axis=1), k=2)
    gap = (near[:, 1] - near[:, 0]).reshape(h, w)
    line = 1 - step(gap, 0.006, 0.03)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2) + (cloud(h, w, 3, 143) - 0.5) * 0.9
    here = 1 - step(far, 0.45, 0.95)
    alpha = line * here * 0.92 + here * 0.22 * cloud(h, w, 8, 144)
    return tint(h, w, (44, 43, 42), (12, 12, 13), line), np.clip(alpha, 0, 0.95) * fade(x, y, 0.04), 0.95, -line * 2


def moss(h, w):
    x, y = grid(h, w)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2) + (cloud(h, w, 3, 151) - 0.5) * 1.0
    tuft = cloud(h, w, 30, 152, 0.4)
    alpha = (1 - step(far, 0.2, 0.9)) * step(cloud(h, w, 9, 153) + 0.35 * tuft, 0.42, 0.72)
    return tint(h, w, (28, 36, 20), (84, 94, 46), tuft), np.clip(alpha, 0, 0.94) * fade(x, y), 0.98, tuft * alpha * 1.6


def leaves(h, w):
    """Wet leaves, blown together."""
    r = random.Random(161)
    more = 2
    colour, lid = Image.new("RGB", (w * more, h * more), (60, 42, 26)), Image.new("L", (w * more, h * more), 0)
    pen, out = ImageDraw.Draw(colour), ImageDraw.Draw(lid)
    k = w * more / 8.0
    for _ in range(560):
        a, far = r.uniform(0, math.tau), 3.8 * r.random() ** 0.75
        cx, cy = 4 + math.cos(a) * far, 4 + math.sin(a) * far * 0.8
        turn, long = r.uniform(0, math.tau), r.uniform(0.16, 0.32)
        points = []
        for p, q in ((0, 0), (0.3, 0.42), (0.6, 0.36), (1, 0), (0.6, -0.36), (0.3, -0.42)):
            points.append(((cx + (math.cos(turn) * p - math.sin(turn) * q) * long) * k, (cy + (math.sin(turn) * p + math.cos(turn) * q) * long) * k))
        t = r.uniform(0.55, 1.15)
        base = r.choice(((112, 72, 34), (88, 56, 32), (128, 92, 44), (64, 46, 30)))
        pen.polygon(points, fill=tuple(int(c * t) for c in base))
        pen.line([points[0], points[3]], fill=tuple(int(c * t * 0.6) for c in base), width=2)
        out.polygon(points, fill=255)
    alpha = np.asarray(lid.resize((w, h), Image.LANCZOS), dtype=np.float64) / 255
    rgb_ = np.asarray(colour.resize((w, h), Image.LANCZOS), dtype=np.float64) / 255
    return rgb_, np.clip(alpha, 0, 1), 0.55, alpha * 0.8


def paint():
    def flat(name, w, h, picture, density):
        out = 0.02
        verts = [(x * w / 2, out if x == 0 else 0, -y * h / 2) for y in (1, -1) for x in (-1, 0, 1)]
        m = Mesh()
        m.add(verts, [(0, 3, 4, 1), (1, 4, 5, 2)], "sheet", is_open=True)
        return Prop(name, Piece(name, m, density=density, paint=(w, h, True, picture)))

    surface("sheet", rgb(60, 60, 60))
    return [
        flat("Pothole", 6.0, 6.0, pothole, 1.0),
        flat("CrackWeb", 12.0, 12.0, web, 0.62),
        flat("Moss", 7.0, 7.0, moss, 0.7),
        flat("LeafDrift", 8.0, 8.0, leaves, 0.9),
    ]


ATLASES = {
    "Woods": dict(make=woods, size=1024, cutout=True),
    "Distance": dict(make=distance, size=1024, cutout=True, paint=True),
    "Earth": dict(make=earth, size=1024),
    "GroundPaint": dict(make=paint, size=1024, cutout=True, paint=True),
}
