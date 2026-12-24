"""The station from the road: its signs, the canopy, the edge of the roof, and what is bolted on outside."""

import math

from art import Card
from bake import Piece, Prop
from forecourt import CREAM, RED, screws
from kit import Mesh, curve
from shade import rgb, surface

WHITE, INK = (232, 226, 206, 255), (24, 24, 25, 255)
STEEL, ENAMEL = rgb(120, 122, 122), rgb(40, 42, 48)
OLD = dict(under=rgb(150, 148, 142), under_metal=0.2)


def price_board():
    """Prices nobody has changed since 1989."""
    c = Card(8, 4.2, (214, 206, 182, 255), 90)
    c.rect(0, 0, 8, 0.78, fill=(134, 44, 36, 255))
    c.text(4, 0.4, "FUEL  ·  FOOD  ·  NO CREDIT", 0.5, WHITE, "Anton-Regular", fit=7.4)
    for i, (name, price) in enumerate((("REGULAR", "1.02"), ("PLUS", "1.0 "), ("DIESEL", ".97"))):
        y = 1.36 + i * 1.08
        c.rect(0.15, y - 0.46, 7.7, 0.94, fill=(224, 217, 194, 255), outline=(120, 112, 96, 255), line=0.02)
        c.text(0.35, y, name, 0.5, INK, "Anton-Regular", "lm")
        for j, ch in enumerate(price.rjust(4)):
            x = 3.9 + j * 0.82
            if ch == " " and name == "PLUS":  # this one fell down
                c.rect(x, y - 0.42, 0.72, 0.84, fill=(176, 168, 146, 255))
                c.circle(x + 0.36, y - 0.34, 0.03, fill=(70, 60, 50, 255))
                continue
            if ch == " ":
                continue
            c.rect(x, y - 0.42, 0.72, 0.84, fill=(238, 232, 212, 255), outline=(150, 142, 122, 255), line=0.015)
            c.text(x + 0.36, y, ch, 0.84, INK, "Anton-Regular")
        c.text(7.35, y - 0.18, "9", 0.36, (150, 36, 28, 255), "Anton-Regular")
        c.rect(7.18, y + 0.02, 0.34, 0.03, fill=(150, 36, 28, 255))
        c.text(7.35, y + 0.22, "10", 0.28, (150, 36, 28, 255), "Anton-Regular")
    return c.finish("prices")


def signs():
    plate = Card(5, 1, (38, 74, 58, 255), 110)
    plate.rect(0.05, 0.05, 4.9, 0.9, outline=WHITE, line=0.035, r=0.08)
    plate.text(2.5, 0.52, "NEXT SERVICES 84 MI", 0.56, WHITE, "Anton-Regular", fit=4.4)
    prices, near = price_board(), plate.finish("next")

    both = lambda image, y, size, x: [
        dict(image=image, at=(s * x, y, 0), size=(*size, 0.12), facing=f) for s, f in ((1, "+x"), (-1, "-x"))
    ]
    ground = dict(splash=(-10, 2.4))
    surface("rs_post", rgb(96, 98, 98), rough=0.5, metal=0.6, wear=0.35, rust=0.72, runs=0.6, grime=0.5, seed=201, **ground)
    surface("rs_frame", RED, rough=0.42, wear=0.5, rust=0.55, runs=0.6, grime=0.5, edge=0.05, seed=202)
    surface("rs_face", ENAMEL, rough=0.32, wear=0.2, rust=0.12, runs=0.75, grime=0.5, scratches=0.4, seed=203, **OLD)
    surface("rs_arrow", rgb(170, 128, 44), rough=0.42, wear=0.45, rust=0.5, runs=0.6, seed=204, under=rgb(150, 144, 130))
    surface("rs_dark", rgb(40, 38, 38), rough=0.6, wear=0.3, rust=0.4, seed=205)
    surface("rs_price", rgb(206, 198, 174), rough=0.4, wear=0.16, rust=0.2, runs=0.75, grime=0.5, seed=206, **OLD, pictures=both(prices, 5.35, (8, 4.2), 0.5) + both(near, 2.35, (5, 1), 0.2))
    surface("rs_concrete", rgb(118, 114, 105), rough=0.9, wear=0, grime=0.7, dust=0.3, seed=207)

    m, d = Mesh(), Mesh()
    m.lathe([(1.15, -10.1), (1.1, -9.72), (1.0, -9.62)], "rs_concrete", n=14)
    m.box((0, -9.55, 0), (1.5, 0.14, 1.5), "rs_post", chamfer=0.02)
    for x in (-0.58, 0.58):
        for z in (-0.58, 0.58):
            m.cylinder((x, -9.5, z), (x, -9.32, z), 0.08, "rs_post", n=6)
    # A wide-flange column with stiffeners at its foot
    for x in (-0.42, 0.42):
        m.box((x, -0.6, 0), (0.12, 18.0, 0.92), "rs_post")
    m.box((0, -0.6, 0), (0.74, 18.0, 0.12), "rs_post")
    for z in (-1, 1):
        m.prism([(-0.36, -9.48), (0.36, -9.48), (0.36, -8.7), (-0.36, -9.0)], z * 0.1, z * 0.46, "rs_post")
    # The cable to the light, clipped to the column
    m.tube(curve([(0.2, -9.5, 0.4), (0.24, -7, 0.36), (0.2, 0, 0.36), (0.2, 3.2, 0.3)], 2), 0.05, "rs_dark", n=6)
    m.box((0.24, -6.2, 0.44), (0.34, 0.6, 0.26), "rs_dark", chamfer=0.03)
    # Main box: the lit letters are drawn by the game, just in front of its faces
    m.box((0, 12, 0), (1.08, 6.9, 12.0), "rs_face")
    for y in (8.42, 15.58):
        m.box((0, y, 0), (1.56, 0.36, 12.7), "rs_frame", chamfer=0.05)
    for z in (-6.17, 6.17):
        m.box((0, 12, z), (1.56, 6.84, 0.36), "rs_frame", chamfer=0.05)
    for s in (-1, 1):
        for z in (-2, 2):
            d.box((s * 0.545, 12, z), (0.02, 6.8, 0.04), "rs_dark")
        screws(d, [(s * 0.545, y, z) for y in (8.8, 12, 15.2) for z in (-5.8, -2.3, -1.7, 1.7, 2.3, 5.8)], r=0.05, facing="x", mat="rs_post")
        screws(d, [(s * 0.78, y, z) for y in (8.42, 15.58) for z in (-5, -2.5, 0, 2.5, 5)], r=0.06, facing="x", mat="rs_post")
    # The arrow over the top, pointing in towards the pumps
    path = curve([(6.75, 9.4), (7.5, 12.5), (7.2, 15.6), (5.4, 17.2), (2, 17.55), (-3.4, 17.55), (-6.3, 16.9), (-7.7, 15.2), (-7.95, 13.4)], 3)
    rings = []
    for i, p in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        along = (b - a).normalized()
        side = (-along.y * 0.42, along.x * 0.42)
        rings.append([(x, p.y + side[1] * k, p.x + side[0] * k) for x, k in ((-0.24, -1), (0.24, -1), (0.24, 1), (-0.24, 1))])
    m.loft(rings, "rs_arrow")
    m.prism([(-9.35, 13.4), (-6.55, 13.4), (-7.95, 11.2)], -0.26, 0.26, "rs_arrow", axis="x")
    for z, y0 in ((3.4, 15.7), (-3.4, 15.7), (0, 15.7)):
        m.cylinder((0, y0, z), (0, 17.2, z), 0.07, "rs_post", n=6)
    # Price board, and what is left to drive
    m.box((0, 5.35, 0), (0.98, 4.2, 8.0), "rs_price")
    for y in (3.18, 7.52):
        m.box((0, y, 0), (1.2, 0.2, 8.3), "rs_frame", chamfer=0.03)
    for z in (-4.08, 4.08):
        m.box((0, 5.35, z), (1.2, 4.2, 0.2), "rs_frame", chamfer=0.03)
    m.box((0, 2.35, 0), (0.38, 1.0, 5.0), "rs_price", chamfer=0.02)
    for s in (-1, 1):  # the number that fell
        with d.at(s * 0.5, 3.62, -s * 1.6, rx=24 * s):
            d.box((0, 0, 0), (0.03, 0.8, 0.7), "rs_price")
    road = Piece("RoadSign", m, d, reach=0.05, density=0.75)

    # Store sign: a third of it. Three stand side by side on the roof
    surface("ss_face", ENAMEL, rough=0.32, wear=0.2, rust=0.1, runs=0.85, grime=0.5, scratches=0.4, seed=211, **OLD)
    surface("ss_frame", RED, rough=0.42, wear=0.5, rust=0.55, runs=0.6, edge=0.05, seed=212)
    surface("ss_steel", STEEL, rough=0.5, metal=0.6, wear=0.3, rust=0.7, runs=0.5, seed=213)
    surface("ss_shade", rgb(58, 74, 66), rough=0.36, wear=0.45, rust=0.4, grime=0.5, dust=0.4, seed=214, under=rgb(190, 186, 176))
    surface("ss_inside", rgb(214, 206, 184), rough=0.4, wear=0, grime=0.4, seed=215)
    m, d = Mesh(), Mesh()
    m.box((0, 0, -0.1), (10, 4.5, 0.68), "ss_face")
    for y in (-2.22, 2.22):
        m.box((0, y, -0.03), (10, 0.3, 0.9), "ss_frame", chamfer=0.04)
    for x in (-4.93, 4.93):
        m.box((x, 0, 0.19), (0.14, 4.16, 0.14), "ss_frame")  # behind the lit letters, which cross it
    d.box((0, 0, 0.243), (0.04, 4.1, 0.02), "ss_steel")
    screws(d, [(x, y, 0.24) for x in (-4.6, -2.3, -0.25, 0.25, 2.3, 4.6) for y in (-1.8, 1.8)], r=0.045, mat="ss_steel")
    screws(d, [(x, y, 0.42) for x in (-4, -2, 0, 2, 4) for y in (-2.22, 2.22)], r=0.05, mat="ss_steel")
    for x in (-3.2, 3.2):  # props down to the roof behind it
        m.cylinder((x, 1.7, -0.42), (x, -2.55, -3.1), 0.07, "ss_steel", n=6)
        m.box((x, -2.6, -3.1), (0.5, 0.08, 0.5), "ss_steel")
        m.cylinder((x, -2.3, -0.4), (x, -2.6, -0.4), 0.09, "ss_steel", n=6)
    for x in (-2.5, 2.5):  # a lamp on a swan neck
        m.tube(curve([(x, 2.3, -0.1), (x, 3.0, 0.0), (x, 3.35, 0.6), (x, 3.25, 1.3), (x, 2.98, 1.62)], 3), 0.05, "ss_steel", n=6)
        with m.at(x, 2.66, 1.72, rx=-24):
            m.lathe([(0.5, -0.12), (0.47, -0.06), (0.2, 0.16), (0.11, 0.36)], "ss_shade", n=14)
            m.lathe([(0.4, -0.125), (0.3, -0.13)], "ss_inside", n=14)
    store = Piece("StoreSign", m, d, reach=0.04)

    # On the roof: an old air conditioner
    surface("ac_case", rgb(148, 146, 136), rough=0.5, metal=0.3, wear=0.35, rust=0.6, runs=0.7, grime=0.6, dust=0.3, seed=221)
    surface("ac_dark", rgb(34, 35, 36), rough=0.7, wear=0.1, rust=0.3, grime=0.4, seed=222)
    m, d = Mesh(), Mesh()
    m.box((0, -2.05, 0), (5.6, 0.4, 3.8), "ac_dark")
    m.box((0, 0, 0), (6, 3.7, 4), "ac_case", chamfer=0.06)
    m.lathe([(1.45, 1.8), (1.45, 2.15), (1.32, 2.15), (1.28, 1.9), (0.1, 1.9)], "ac_case", c=(-1.2, 0, 0), n=18)
    for i in range(6):
        with m.at(-1.2, 2.0, 0, ry=i * 60):
            m.box((0.7, 0, 0), (1.1, 0.03, 0.34), "ac_dark")
    for a in range(0, 180, 30):
        with d.at(-1.2, 2.12, 0, ry=a):
            d.box((0, 0, 0), (2.7, 0.03, 0.03), "ac_case")
    m.box((1.9, 2.2, 0.1), (1.5, 0.75, 1.5), "ac_case", chamfer=0.05)
    m.tube(curve([(3.0, -0.4, 1.2), (3.4, -0.45, 1.2), (3.5, -1.0, 1.2), (3.5, -2.2, 1.2)], 3), 0.12, "ac_dark", n=8)
    for s in (-1, 1):
        for i in range(12):
            with d.at(-1.2, -1.3 + i * 0.22, s * 2.0, rx=s * 30):
                d.box((0, 0, 0), (2.9, 0.15, 0.03), "ac_case")
        d.box((1.75, 0, s * 2.005), (0.02, 3.2, 0.02), "ac_dark")
        d.box((2.4, 0.2, s * 2.01), (0.1, 0.4, 0.05), "ac_dark")
        screws(d, [(x, y, s * 2.0) for x in (-2.8, 0.45, 2.8) for y in (-1.6, 1.6)], mat="ac_dark")
    roof_unit = Piece("RoofUnit", m, d, reach=0.05, density=0.6)

    # Security camera: the lens is at the middle and looks towards -Z, everything else is behind it
    surface("cam_case", rgb(172, 168, 156), rough=0.45, wear=0.25, rust=0.25, runs=0.4, grime=0.5, seed=231, under=rgb(140, 140, 138))
    surface("cam_dark", rgb(26, 26, 28), rough=0.35, wear=0.1, grime=0.3, seed=232)
    surface("cam_lens", rgb(10, 12, 18), rough=0.05, wear=0, grime=0.1, scratches=0, grain=0, seed=233)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.58), (0.52, 0.5, 1.0), "cam_case", chamfer=0.04)
    m.box((0, 0.3, 0.56), (0.62, 0.05, 1.08), "cam_case", chamfer=0.015)
    m.box((0, 0, 0.07), (0.4, 0.38, 0.06), "cam_dark")
    m.cylinder((0, 0, 0.06), (0, 0, 0.02), 0.15, "cam_dark", n=16)
    d.cylinder((0, 0, 0.022), (0, 0, 0.008), 0.11, "cam_lens", n=20)
    d.box((0.27, 0, 0.6), (0.02, 0.3, 0.6), "cam_dark")
    m.lathe([(0.1, -0.12), (0.13, 0), (0.1, 0.12)], "cam_dark", c=(0, 0, 1.12), n=10)
    camera = Piece("SecurityCamera", m, d, reach=0.03, density=1.6)

    m = Mesh()  # its arm: one stud long, stretched to reach the wall
    m.cylinder((0, 0, -0.5), (0, 0, 0.5), 0.05, "cam_case", n=8)
    with m.at(0, 0, 0.5, rx=-90):
        m.lathe([(0.22, -0.02), (0.2, 0.05), (0.1, 0.1)], "cam_case", n=12)
    arm = Piece("CameraArm", m, density=1.2)

    # A cage around the emergency light. The light itself stays the map's own part
    surface("em_case", rgb(150, 146, 132), rough=0.45, wear=0.4, rust=0.35, grime=0.55, seed=241)
    surface("em_wire", rgb(92, 92, 90), rough=0.45, metal=0.7, wear=0.2, rust=0.4, seed=242)
    m, d = Mesh(), Mesh()
    for y in (-0.4, 0.4):
        m.box((0, y, 0), (2.5, 0.14, 0.42), "em_case", chamfer=0.02)
    for x in (-1.17, 1.17):
        m.box((x, 0, 0), (0.16, 0.7, 0.42), "em_case", chamfer=0.02)
    for x in (-0.72, -0.24, 0.24, 0.72):
        m.tube([(x, -0.4, 0.2), (x, -0.3, 0.29), (x, 0.3, 0.29), (x, 0.4, 0.2)], 0.022, "em_wire", n=5)
    m.cylinder((-1.17, 0, 0.29), (1.17, 0, 0.29), 0.022, "em_wire", n=5)
    m.cylinder((0.9, 0.45, 0), (0.9, 0.95, 0), 0.06, "em_wire", n=6)
    screws(d, [(x, y, 0.21) for x in (-1.17, 1.17) for y in (-0.4, 0.4)], mat="em_wire")
    emergency = Piece("EmergencyLight", m, d, density=1.4)

    # Name plate for the edge of the canopy
    plate = Card(9, 1.7, (222, 213, 188, 255), 90)
    plate.rect(0.12, 0.12, 8.76, 1.46, outline=(134, 44, 36, 255), line=0.07)
    plate.text(4.5, 0.86, "Last Stop", 1.35, (134, 44, 36, 255), "Lobster-Regular", fit=6)
    for x in (1.05, 7.95):
        plate.text(x, 0.88, "24 / 7", 0.5, INK, "Anton-Regular")
    surface("badge", rgb(212, 203, 178), rough=0.38, wear=0.18, rust=0.22, runs=0.85, grime=0.5, seed=251, **OLD, pictures=[
        dict(image=plate.finish("badge"), at=(0, 0, 0.2), size=(9, 1.7, 0.12)),
    ])
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.06), (9, 1.7, 0.28), "badge", chamfer=0.03)
    for y in (-0.9, 0.9):
        m.box((0, y, 0.06), (9.2, 0.12, 0.36), "ss_steel", chamfer=0.02)
    for x in (-4.55, 4.55):
        m.box((x, 0, 0.06), (0.12, 1.7, 0.36), "ss_steel", chamfer=0.02)
    screws(d, [(x, y, 0.2) for x in (-4.3, 0, 4.3) for y in (-0.7, 0.7)], r=0.04, mat="ss_steel")
    badge = Piece("CanopyBadge", m, d, density=1.2)

    return [
        Prop("CanopyBadge", badge),
        Prop("RoadSign", road), Prop("StoreSign", store), Prop("RoofUnit", roof_unit),
        Prop("SecurityCamera", camera), Prop("CameraArm", arm), Prop("EmergencyLight", emergency),
    ]


# ------------------------------------------------------- pieces that repeat


def stains(spots, w, h):
    """Water marks: brown rings, darker at the edge."""
    import random

    r = random.Random(7)
    c = Card(w, h, scale=70)
    for x, y, size in spots:
        for k, alpha in ((1.0, 70), (0.93, 26), (0.7, 34), (0.62, 14)):
            points = []
            for i in range(26):
                a = math.tau * i / 26
                rr = size * k * (0.86 + 0.2 * math.sin(a * 3 + x) + 0.1 * r.random())
                points.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
            layer = Card(w, h, scale=70)
            layer.poly(points, (112, 80, 40, alpha))
            c.image.alpha_composite(layer.image)
    return c.finish("stains")


def rim(m, w, l, low, high, mat):
    """Short sides for a flat panel. Importers do not like meshes with no thickness at all."""
    x, z = w / 2, l / 2
    corners = [(-x, -z), (x, -z), (x, z), (-x, z)]
    for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
        m.sheet([(ax, high, az), (bx, high, bz), (bx, low, bz), (ax, low, az)], mat)


def shell():
    def band(g):
        """Red below, a cream stripe, red above, in ribbed metal."""
        rib = g.smooth(g.math("ABSOLUTE", g.fract(g.x * 2.0) - 0.5), 0.36, 0.46)
        stripe = g.smooth(g.y, -0.24, -0.22) * (1.0 - g.smooth(g.y, 0.3, 0.32))
        return g.mix(RED, CREAM, stripe), rib

    def tall_band(g):
        rib = g.smooth(g.math("ABSOLUTE", g.fract(g.x * 1.2973 + 0.5) - 0.5), 0.43, 0.48)
        stripe = g.smooth(g.y, -0.72, -0.7) * (1.0 - g.smooth(g.y, -0.02, 0.0))
        return g.mix(RED, CREAM, stripe), rib

    def planks(g):
        groove = g.smooth(g.math("ABSOLUTE", g.fract(g.x / 1.1) - 0.5), 0.455, 0.485)
        return g.mix(rgb(176, 172, 158), rgb(70, 66, 58), groove * 0.7), 1.0 - groove

    def tiles(g):
        """Acoustic tiles: pits, worm-like holes, and a dark gap around each one."""
        pits = g.smooth(g.cells(9.0), 0.1, 0.16)
        worms = g.smooth(g.math("ABSOLUTE", g.noise(4.0, detail=3) - 0.5), 0.004, 0.016)
        holes = pits * worms
        gap = None
        for along, long in ((g.x, 8.875 / 4), (g.z, 2.25)):
            side = g.smooth(g.math("ABSOLUTE", g.fract(along / long) - 0.5), 0.5 - 0.12 / long, 0.5 - 0.07 / long)
            gap = side if gap is None else g.math("MAXIMUM", gap, side)
        colour = g.mix(rgb(148, 143, 128), rgb(190, 186, 171), holes)
        return g.mix(colour, rgb(70, 66, 58), gap), holes * 0.5 + (1.0 - gap) * 0.5

    leaks = stains([(1.4, 1.2, 0.8), (6.9, 5.6, 1.15), (7.7, 6.5, 0.6), (3.0, 7.6, 0.5)], 8.875, 9)
    runs = stains([(1.6, 1.1, 0.5), (8.4, 4.9, 0.7)], 11, 6.5)

    surface("edge_metal", RED, rough=0.4, wear=0.35, rust=0.45, runs=0.85, grime=0.55, pattern=band, pattern_depth=0.05, seed=301)
    surface("fascia_metal", RED, rough=0.4, wear=0.35, rust=0.4, runs=0.85, grime=0.5, pattern=tall_band, pattern_depth=0.06, seed=302)
    surface("trim", rgb(88, 86, 82), rough=0.45, metal=0.5, wear=0.35, rust=0.5, runs=0.5, grime=0.5, seed=303)
    surface("deck", rgb(176, 172, 158), rough=0.55, wear=0.12, rust=0.36, grime=0.35, runs=0, dust=0, pattern=planks, pattern_depth=0.06, seed=304, pictures=[
        dict(image=runs, at=(0, -0.05, 0), size=(11, 6.5, 0.2), facing="-y"),
    ])
    wet = [dict(image=leaks, at=(0, -0.03, 0), size=(8.875, 9, 0.2), facing="-y")]
    for name, pictures, seed in (("tile", [], 305), ("tile_wet", wet, 306)):
        surface(name, rgb(188, 184, 168), rough=0.95, wear=0, grime=0.2, runs=0, dust=0, scratches=0, tone=0.05, pattern=tiles, pattern_depth=0.03, seed=seed, pictures=pictures)
    surface("tbar", rgb(206, 203, 192), rough=0.4, wear=0.15, rust=0.2, grime=0.35, seed=307)
    surface("void", rgb(16, 15, 14), rough=1.0, wear=0, seed=308)
    surface("insulation", rgb(150, 108, 92), rough=1.0, wear=0, grime=0.6, seed=309, pattern=lambda g: (None, g.noise(6.0, detail=8)), pattern_depth=0.1)
    surface("wall_low", rgb(74, 92, 86), rough=0.42, wear=0.2, under=rgb(156, 150, 132), under_metal=0, runs=0.3, grime=0.6, splash=(-1.5, 0.9), scratches=0.6, seed=310)
    surface("rail", rgb(104, 78, 54), rough=0.45, wear=0.55, under=rgb(154, 124, 90), under_metal=0, grime=0.4, dust=0.3, seed=311)
    surface("vinyl", rgb(34, 33, 32), rough=0.42, wear=0.3, under=rgb(96, 92, 86), under_metal=0, grime=0.4, dust=0.4, splash=(-1.5, 0.3), scratches=0.7, seed=312)

    # Edge of the canopy: 5.5 long, its back on the edge of the roof
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.16), (5.5, 1.86, 0.32), "edge_metal")
    m.box((0, 0.98, 0.14), (5.5, 0.1, 0.5), "trim", chamfer=0.02)
    m.box((0, -0.98, 0.14), (5.5, 0.12, 0.46), "trim", chamfer=0.02)
    d.box((2.74, 0, 0.325), (0.03, 1.86, 0.02), "trim")
    screws(d, [(x, y, 0.32) for x in (-2.5, -0.5, 1.5) for y in (-0.8, 0.8)], mat="trim")
    canopy_edge = Piece("CanopyEdge", m, d)

    m, d = Mesh(), Mesh()  # what the pumps stand under, 11 by 6.5
    m.sheet([(-5.5, -0.05, -3.25), (5.5, -0.05, -3.25), (5.5, -0.05, 3.25), (-5.5, -0.05, 3.25)], "deck")
    rim(m, 11, 6.5, -0.05, 0, "deck")
    d.box((0, -0.06, 3.2), (11, 0.05, 0.1), "trim")
    d.box((5.45, -0.06, 0), (0.1, 0.05, 6.5), "trim")
    for x in (-4.4, -2.2, 0, 2.2, 4.4):
        for z in (-2.9, 0, 2.9):
            d.cylinder((x, -0.05, z), (x, -0.075, z), 0.05, "trim", n=8)
    deck = Piece("CanopyDeck", m, d, reach=0.05, cut=False, density=0.75)

    # Front edge of the store's roof
    m, d = Mesh(), Mesh()
    long = 74 / 12
    m.box((0, 0, 0.02), (long, 3.5, 0.5), "fascia_metal")
    m.box((0, 1.8, 0.05), (long, 0.14, 0.76), "trim", chamfer=0.03)
    m.box((0, -1.78, 0.04), (long, 0.12, 0.62), "trim", chamfer=0.02)
    d.box((long / 2 - 0.01, 0, 0.275), (0.03, 3.5, 0.02), "trim")
    screws(d, [(x, y, 0.27) for x in (-2.7, -0.4, 1.9) for y in (-1.5, 1.5)], mat="trim")
    roof_edge = Piece("RoofEdge", m, d)

    m, d = Mesh(), Mesh()  # the same below the sign, which covers its top
    m.box((0, -0.35, 0.02), (long, 2.8, 0.5), "fascia_metal")
    m.box((0, -1.78, 0.04), (long, 0.12, 0.62), "trim", chamfer=0.02)
    d.box((long / 2 - 0.01, 0, 0.275), (0.03, 3.5, 0.02), "trim")
    screws(d, [(x, -1.5, 0.27) for x in (-2.7, -0.4, 1.9)], mat="trim")
    roof_edge_low = Piece("RoofEdgeLow", m, d)

    # Gutter for the other three sides, 6.25 long
    m = Mesh()
    m.box((0, 0.5, 0.1), (6.25, 0.16, 0.36), "trim", chamfer=0.02)
    m.prism([(0, -0.5), (0.34, -0.5), (0.52, -0.1), (0.52, 0.22), (0.44, 0.22), (0.44, -0.06), (0.3, -0.42), (0, -0.42)], -3.125, 3.125, "trim", axis="x")
    for x in (-2.1, 0, 2.1):
        m.box((x, 0.2, 0.26), (0.08, 0.04, 0.5), "trim")
    gutter = Piece("Gutter", m, density=0.8)

    m = Mesh()  # downpipe, 13.4 high
    pipe = [(0, 6.7, 0.42), (0, 6.2, 0.4), (0, 5.7, 0.2), (0, -5.9, 0.2), (0, -6.4, 0.34), (0, -6.62, 0.8)]
    m.tube(pipe, 0.17, "trim", n=8)
    for y in (4.6, 0, -4.8):
        m.box((0, y, 0.12), (0.5, 0.12, 0.22), "trim")
    downpipe = Piece("Downpipe", m, density=0.5)

    # Ceiling: four by four tiles in a metal grid
    def grid(d, skip=None):
        for i in range(5):
            x, z = -8.875 / 2 + i * 8.875 / 4, -4.5 + i * 2.25
            for c, size in (((x, -0.045, 0), (0.12, 0.05, 9)), ((0, -0.045, z), (8.875, 0.05, 0.12))):
                d.box(c, size, "tbar")

    flat = [(-8.875 / 2, -0.03, -4.5), (8.875 / 2, -0.03, -4.5), (8.875 / 2, -0.03, 4.5), (-8.875 / 2, -0.03, 4.5)]
    m, d = Mesh(), Mesh()
    m.sheet(flat, "tile")
    rim(m, 8.875, 9, -0.03, 0.03, "tbar")
    grid(d)
    ceiling = Piece("CeilingPanel", m, d, reach=0.05, cut=False)

    # The same with leaks, a vent, and one tile gone
    m, d = Mesh(), Mesh()
    x0, z0 = -8.875 / 4, 0.0  # the missing one: its corner
    x1, z1, e = x0 + 8.875 / 4, z0 + 2.25, 0.62
    X, Z = 8.875 / 2, 4.5
    for a, b, c, f in ((-X, x0, -Z, Z), (x1, X, -Z, Z), (x0, x1, -Z, z0), (x0, x1, z1, Z)):
        m.sheet([(a, -0.03, c), (b, -0.03, c), (b, -0.03, f), (a, -0.03, f)], "tile_wet")
    # Shallow, because the roof is right above. The dark does the rest
    m.sheet([(x0, 0.0, z0), (x1, 0.0, z0), (x1, 0.0, z1), (x0, 0.0, z1)], "void")
    m.prism([(x1 - 0.02, z0 + 0.1), (x1 - 0.02, z0 + 1.3), (x1 - 0.5, z0 + 1.0), (x1 - 0.36, z0 + 0.4)], -0.3, -0.02, "insulation", axis="y")
    m.tube(curve([(x0 + 0.5, -0.0, z0 + 0.5), (x0 + 0.62, -0.7, z0 + 0.7), (x0 + 0.5, -1.05, z0 + 1.0), (x0 + 0.7, -0.75, z0 + 1.4), (x0 + 0.9, 0, z0 + 1.7)], 3), 0.03, "void", n=5)
    grid(d)
    for i in range(7):  # a vent
        with d.at(X - 8.875 / 8, -0.05, -Z + 1.125 + (i - 3) * 0.24, rx=35):
            d.box((0, 0, 0), (1.7, 0.02, 0.2), "tbar")
    worn = Piece("CeilingWorn", m, d, reach=0.05, cut=False)

    # Lower part of a wall: painted panel, wooden rail, vinyl skirting. 4 long, 3 high
    m, d = Mesh(), Mesh()
    m.box((0, -0.05, 0.03), (4, 2.9, 0.06), "wall_low")
    m.box((0, 1.4, 0.07), (4, 0.2, 0.14), "rail", chamfer=0.025)
    m.box((0, -1.26, 0.05), (4, 0.48, 0.1), "vinyl")
    m.box((0, -1.47, 0.08), (4, 0.06, 0.16), "vinyl")
    d.box((1.985, 0, 0.062), (0.02, 2.6, 0.008), "vinyl")
    screws(d, [(x, 1.4, 0.14) for x in (-1.3, 1.3)], r=0.04, mat="tbar")
    wall = Piece("WallBase", m, d)

    m = Mesh()  # only the skirting, for the back rooms; its middle is as high up as WallBase's
    m.box((0, 0.02, 0.05), (4, 0.46, 0.1), "vinyl")
    m.box((0, -0.22, 0.08), (4, 0.06, 0.16), "vinyl")
    skirting = Piece("Skirting", m, density=0.8)

    return [
        Prop("CanopyEdge", canopy_edge), Prop("CanopyDeck", deck), Prop("RoofEdge", roof_edge), Prop("RoofEdgeLow", roof_edge_low), Prop("Gutter", gutter),
        Prop("Downpipe", downpipe), Prop("CeilingPanel", ceiling), Prop("CeilingWorn", worn), Prop("WallBase", wall),
        Prop("Skirting", skirting),
    ]


ATLASES = {"Signs": dict(make=signs, size=1024), "Shell": dict(make=shell, size=1024)}
