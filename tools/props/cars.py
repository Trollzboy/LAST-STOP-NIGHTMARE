"""Two worn cars, a saloon and a pickup, facing -Z. The road is 1.5 below their middle.

Each is two meshes: the painted body, which the game tints any colour, and everything else.
"""

import math

from art import Card
from bake import Piece, Prop
from kit import Mesh, carve, curve, move, rounded
from shade import rgb, surface

WHITE, INK = (232, 228, 214, 255), (24, 26, 34, 255)
AXLE = 4.4

# Along the car: z, half width, underside, shoulder, top
SHAPE = (
    (-7.0, 2.56, -0.55, 0.42, 0.56),
    (-6.75, 2.72, -0.72, 0.56, 0.74),
    (-6.2, 2.86, -0.84, 0.68, 0.9),
    (-4.6, 2.98, -0.86, 0.82, 1.08),
    (-2.6, 3.0, -0.86, 0.98, 1.26),
    (0.0, 3.03, -0.86, 1.04, 1.32),
    (2.6, 3.03, -0.86, 1.08, 1.36),
    (4.6, 3.0, -0.86, 1.1, 1.4),
    (6.2, 2.9, -0.82, 1.06, 1.36),
    (6.8, 2.76, -0.74, 0.96, 1.28),
    (7.0, 2.6, -0.55, 0.84, 1.12),
)


def body(shape=SHAPE):
    m = Mesh()
    rings = []
    for z, w, low, shoulder, top in shape:
        half = [
            (w * 0.84, low),
            (w * 0.965, low + 0.26),
            (w, (low + shoulder) / 2 + 0.12),
            (w * 0.99, shoulder - 0.12),
            (w * 0.955, shoulder + 0.06),
            (w * 0.87, top - 0.04),
            (w * 0.5, top + 0.05),
        ]
        ring = [(0, low), *half, (0, top + 0.08), *[(-x, y) for x, y in reversed(half)]]
        rings.append([(x, y, z) for x, y in ring])
    m.loft(rings, "paint")
    c = Mesh()
    for side in (-1, 1):
        for z in (-AXLE, AXLE):
            arc = [(z + math.cos(math.pi * i / 12) * 1.34, -0.42 + math.sin(math.pi * i / 12) * 1.34) for i in range(13)]
            c.prism([*arc, (z - 1.34, -2), (z + 1.34, -2)], side * 1.85, side * 3.6, "arch", axis="x")
    return carve(m, c)


def cabin(m, glass, z0, z1, top0, top1, splits):
    """The roof and pillars go in m; the windows, laid just proud of them, go in glass."""
    low, high, wide, narrow = 1.18, 3.08, 2.66, 2.12
    corner = 0.16
    ring = lambda w, a, b, y: [(-w, y, a), (w, y, a), (w, y, b), (-w, y, b)][::-1]
    m.loft([ring(wide, z0, z1, low), ring(narrow, top0, top1, high), ring(narrow - corner, top0 + 0.22, top1 - 0.22, high + 0.13), ring(narrow * 0.5, top0 + 0.8, top1 - 0.7, high + 0.18)], "paint")

    def pane(corners, across, up):
        """A window covering part of a sloping side. corners: bottom two then top two."""
        a, b, c, d = corners
        at = lambda u, v: tuple((a[i] * (1 - u) + b[i] * u) * (1 - v) + (d[i] * (1 - u) + c[i] * u) * v for i in range(3))
        p = [at(across[0], up[0]), at(across[1], up[0]), at(across[1], up[1]), at(across[0], up[1])]
        e1, e2 = [p[1][i] - p[0][i] for i in range(3)], [p[3][i] - p[0][i] for i in range(3)]
        n = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
        k = math.sqrt(sum(v * v for v in n))
        out = lambda q, t: tuple(q[i] + n[i] / k * t for i in range(3))
        glass.add([out(q, -0.03) for q in p] + [out(q, 0.022) for q in p], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "glass")

    front = [(wide, low, z0), (-wide, low, z0), (-narrow, high, top0), (narrow, high, top0)]
    rear = [(-wide, low, z1), (wide, low, z1), (narrow, high, top1), (-narrow, high, top1)]
    right = [(wide, low, z1), (wide, low, z0), (narrow, high, top0), (narrow, high, top1)]
    left = [(-wide, low, z0), (-wide, low, z1), (-narrow, high, top1), (-narrow, high, top0)]
    pane(front, (0.05, 0.95), (0.1, 0.93))
    pane(rear, (0.07, 0.93), (0.16, 0.9))
    for a, b in splits:
        pane(right, (1 - b, 1 - a), (0.12, 0.88))
        pane(left, (a, b), (0.12, 0.88))


def fittings(m, d, tail):
    """Bumpers, lamps' surrounds, mirrors, handles, plates and the rest."""
    for s, end in ((1, "front"), (-1, "rear")):  # drawn at the front, turned around for the back
        with m.at(ry=0 if s > 0 else 180), d.at(ry=0 if s > 0 else 180):
            bar = [(-2.98, -5.95), (-2.92, -6.7), (-2.6, -7.12), (-1.9, -7.28), (1.9, -7.28), (2.6, -7.12), (2.92, -6.7), (2.98, -5.95)]
            m.prism(bar, -0.86, -0.18, "plastic", axis="y")
            m.box((0, -0.5, -7.29), (1.3, 0.42, 0.04), "plate_front" if s > 0 else "plate_rear")
            d.box((0, -0.24, -7.2), (5.0, 0.03, 0.2), "plastic")
    m.box((0, 0.16, -7.0), (2.9, 0.42, 0.1), "plastic", chamfer=0.02)
    for i in range(5):
        d.box((0, 0.02 + i * 0.075, -7.05), (2.7, 0.028, 0.03), "chrome")
    d.box((0, 0.17, -7.06), (0.34, 0.2, 0.03), "chrome")
    for x in (-2.1, 2.1):
        m.box((x, 0.1, -6.93), (1.06, 0.74, 0.16), "chrome", chamfer=0.03)
        m.box((x, 0.3, 6.95), (1.06, 0.64, 0.14), "plastic", chamfer=0.03)
        side = math.copysign(1, x)
        m.box((side * 3.02, 0.24, -0.15), (0.07, 0.16, 5.9), "plastic")
        with m.at(side * 2.86, 1.52, -1.92, ry=side * -8):
            m.box((side * 0.2, 0, 0), (0.62, 0.4, 0.26), "plastic", chamfer=0.06)
            m.box((side * 0.2, 0, 0.14), (0.5, 0.29, 0.03), "mirror")
        m.tube([(side * 0.3, 1.33, -2.75), (side * 1.4, 1.62, -2.24)], 0.025, "plastic", n=4)
    m.cylinder((-1.7, -0.92, 6.4), (-1.7, -0.92, 7.3), 0.12, "pipe", n=8)
    m.box((0, -0.8, 0), (4.4, 0.24, 12.4), "under")


def wheel():
    m, d = Mesh(), Mesh()
    with m.at(rz=-90), d.at(rz=-90):
        m.lathe([(0.7, -0.36), (0.98, -0.37), (1.09, -0.28), (1.09, 0.28), (0.98, 0.37), (0.72, 0.36), (0.68, 0.28)], "tyre", n=20)
        m.lathe([(0.7, 0.24), (0.68, 0.33), (0.6, 0.29), (0.3, 0.33), (0.24, 0.4), (0.08, 0.42)], "hub", n=20)
        for i in range(10):
            a = math.tau * i / 10
            with d.at(math.cos(a) * 0.47, 0.32, math.sin(a) * 0.47, ry=-math.degrees(a)):
                d.box((0, 0, 0), (0.2, 0.03, 0.1), "under")
        for i in range(5):
            a = math.tau * (i + 0.5) / 5
            d.cylinder((math.cos(a) * 0.2, 0.36, math.sin(a) * 0.2), (math.cos(a) * 0.2, 0.415, math.sin(a) * 0.2), 0.035, "chrome", n=6)
        for y in (-0.16, 0, 0.16):
            d.lathe([(1.0, y - 0.018), (1.096, y - 0.018), (1.096, y + 0.018), (1.0, y + 0.018)], "under", n=40)
    return Piece("Wheel", m, d, reach=0.03, density=0.9)


def cars():
    front = Card(1.3, 0.42, (222, 216, 194, 255), 260)
    front.rect(0.02, 0.02, 1.26, 0.38, outline=(40, 60, 100, 255), line=0.012)
    front.text(0.65, 0.24, "4H7 · 0417", 0.24, INK, "Anton-Regular", fit=1.1)
    front.text(0.65, 0.07, "HOLLOW COUNTY", 0.06, (150, 40, 34, 255), "ArchivoBlack-Regular")
    gate = Card(3.0, 0.6, (0, 0, 0, 0), 200)
    gate.text(1.5, 0.3, "RIDGEBACK", 0.42, (60, 58, 56, 235), "Anton-Regular", fit=2.6)

    def line(g, across, at, along, low, high, width=0.016):
        inside = g.math("GREATER_THAN", along, low) * g.math("LESS_THAN", along, high)
        return (1.0 - g.smooth(g.math("ABSOLUTE", across - at), width * 0.55, width)) * inside

    def seams(doors, bed):
        def pattern(g):
            side = g.math("GREATER_THAN", g.math("ABSOLUTE", g.x), 2.55)
            total = 0.0
            for i, z in enumerate(doors):
                total = g.math("MAXIMUM", line(g, g.z, z, g.y, -0.52, 3.2) * side, total)
            total = g.math("MAXIMUM", line(g, g.y, -0.52, g.z, doors[0], doors[-1]) * side, total)
            on_top = 1.0 - side
            wide = g.math("ABSOLUTE", g.x)
            total = g.math("MAXIMUM", line(g, wide, 2.42, g.z, -6.9, -2.7), total)
            total = g.math("MAXIMUM", line(g, g.z, -6.55, wide, -1, 2.42) * on_top, total)
            if bed:
                total = g.math("MAXIMUM", line(g, wide, 2.3, g.y, -0.1, 1.5) * g.math("GREATER_THAN", g.z, 6.6), total)
            else:
                total = g.math("MAXIMUM", line(g, wide, 2.36, g.z, 4.7, 7.2), total)
                total = g.math("MAXIMUM", line(g, g.z, 4.75, wide, -1, 2.36), total)
            return g.mix(rgb(218, 217, 214), rgb(26, 24, 23), total), 1.0 - total

        return pattern

    paint = dict(rough=0.26, tone=0.05, wear=0.26, under=rgb(118, 104, 94), under_metal=0.2, rust=0.26, grime=0.5, runs=0.3, dust=0.3, dust_colour=rgb(150, 142, 130), splash=(-0.9, 0.9), scratches=0.35, grain=0.0015, edge=0.06, pattern_depth=0.03)
    surface("saloon_paint", rgb(218, 217, 214), seed=201, pattern=seams((-1.95, 0.95, 3.45), False), **paint)
    surface("pickup_paint", rgb(218, 217, 214), seed=202, pattern=seams((-2.2, 1.2), True), **paint, pictures=[
        dict(image=gate.finish("tailgate"), at=(0, 0.72, 7.0), size=(3.0, 0.6, 0.3)),
    ])
    surface("plastic", rgb(36, 36, 38), rough=0.6, wear=0.2, under=rgb(92, 92, 92), under_metal=0, dust=0.4, splash=(-0.9, 0.7), seed=203)
    surface("chrome", rgb(150, 150, 148), rough=0.25, metal=1, wear=0, rust=0.2, grime=0.5, seed=204)
    surface("mirror", rgb(120, 126, 130), rough=0.05, metal=1, wear=0, grime=0.3, seed=205)
    surface("glass", rgb(13, 16, 19), rough=0.06, wear=0, grime=0.5, dust=0.35, runs=0.12, scratches=0.1, grain=0.0005, seed=206)
    surface("plate_front", rgb(222, 216, 194), rough=0.4, wear=0.1, seed=207, pictures=[dict(image=front.finish("plate_f"), at=(0, -0.5, -7.3), size=(1.3, 0.42, 0.1), facing="-z")])
    surface("plate_rear", rgb(222, 216, 194), rough=0.4, wear=0.1, seed=208, pictures=[dict(image=front.finish("plate_r"), at=(0, -0.5, 7.3), size=(1.3, 0.42, 0.1))])
    surface("under", rgb(18, 18, 18), rough=0.9, wear=0, rust=0.2, seed=209)
    surface("arch", rgb(16, 16, 16), rough=0.95, wear=0, grime=0.3, seed=210)
    surface("pipe", rgb(110, 96, 84), rough=0.6, metal=0.7, wear=0, rust=0.7, seed=211)
    surface("tyre", rgb(28, 28, 29), rough=0.85, wear=0, dust=0.6, grime=0.3, dust_colour=rgb(92, 84, 74), seed=212)
    surface("hub", rgb(140, 142, 144), rough=0.35, metal=0.8, wear=0.15, rust=0.35, grime=0.7, seed=213)

    rolling = wheel()
    wheels = []
    for side in (-1, 1):
        for z in (-AXLE, AXLE):
            wheels.append((rolling, move(side * 2.66, -0.41, z, ry=0 if side > 0 else 180)))

    out = []
    for name, tail in (("Saloon", False), ("Pickup", True)):
        shell = body()
        if tail:
            bed = Mesh()
            bed.box((0, 1.7, 4.45), (4.76, 2.9, 4.5), "arch")
            shell = carve(shell, bed)
        rest, d = Mesh(), Mesh()
        if tail:
            cabin(shell, rest, -2.95, 1.75, -1.35, 1.35, ((0.2, 0.93),))
        else:
            cabin(shell, rest, -2.6, 4.75, -0.85, 3.05, ((0.17, 0.5), (0.535, 0.86)))
        fittings(rest, d, tail)
        for side in (-1, 1):
            for z in ((0.62,) if tail else (0.55, 3.05)):
                rest.box((side * 3.0, 0.78, z), (0.1, 0.12, 0.5), "plastic", chamfer=0.02)
        # The carved surfaces are not paint, so they go with the rest
        dark = Mesh()
        for faces, target in (([i for i, mat in enumerate(shell.mats) if mat == "arch"], dark),):
            for i in faces:
                target.add([tuple(shell.verts[v]) for v in shell.faces[i]], [list(range(len(shell.faces[i])))], "arch", is_open=True)
        painted = Mesh()
        painted.verts = shell.verts
        keep = [i for i, mat in enumerate(shell.mats) if mat != "arch"]
        painted.faces = [shell.faces[i] for i in keep]
        painted.mats = [f"{name.lower()}_paint"] * len(keep)
        painted.open_faces = set(range(len(keep)))
        base = len(rest.verts)
        rest.verts += dark.verts
        rest.open_faces |= {len(rest.faces) + i for i in range(len(dark.faces))}
        rest.faces += [[base + v for v in f] for f in dark.faces]
        rest.mats += dark.mats
        extra = list(wheels)
        if tail:
            extra.append((rolling, move(1.1, 0.75, 5.0, rz=90, ry=20)))
        out.append(Prop(name + "Body", Piece(name + "Paint", painted, density=0.95)))
        out.append(Prop(name + "Trim", [(Piece(name + "Rest", rest, d, reach=0.03, density=0.8), move()), *extra]))
    return out


ATLASES = {"Cars": dict(make=cars, size=1024)}
