"""The Last Stop Motel beside the store, the coffee counter inside it, Bay Three behind it, and the tow truck."""

import math
import random

from art import Card
from bake import Piece, Prop
from cars import AXLE, body, cabin, fittings, wheel
from forecourt import screws
from kit import Mesh, carve, curve, move
from shade import rgb, surface

CREAM, INK, TEAL = (226, 218, 194, 255), (26, 26, 27, 255), (44, 92, 92, 255)
RED, AMBER = (150, 44, 36, 255), (222, 168, 84, 255)
WOODEN = dict(under=rgb(132, 118, 98), under_metal=0)


def clapboard(across="y", wide=0.62):
    """Horizontal boards that overlap."""

    def pattern(g):
        k = g.fract((g.y if across == "y" else g.x) / wide)
        return None, k * 0.7 + g.smooth(k, 0.0, 0.08) * 0.3

    return pattern


def grain(g):
    return None, g.noise(2.2, at=g.stretched(0.8, 9.0, 9.0), detail=5)


# --------------------------------------------------------------------------------------------- the front


def front():
    """Seven studs of wall for each room and twelve for the office, looking along +Z. Zero is the floor in the middle."""
    surface("wall", rgb(150, 142, 118), rough=0.85, wear=0.34, rust=0, runs=0.85, grime=0.6, splash=(0.0, 1.8), seed=1101, pattern=clapboard(), pattern_depth=0.08, **WOODEN)
    surface("trim", rgb(58, 98, 96), rough=0.6, wear=0.45, runs=0.6, grime=0.55, splash=(0.0, 1.2), seed=1102, **WOODEN)
    surface("door", rgb(118, 54, 42), rough=0.5, wear=0.38, runs=0.45, grime=0.6, splash=(0.0, 1.4), scratches=0.7, seed=1103, **WOODEN)
    surface("metal", rgb(142, 140, 132), rough=0.4, metal=0.75, wear=0.2, rust=0.6, runs=0.6, grime=0.5, seed=1104)
    surface("brass", rgb(156, 122, 62), rough=0.36, metal=0.9, wear=0.1, grime=0.5, seed=1105)
    surface("dark", rgb(14, 14, 15), rough=0.7, wear=0, seed=1106)
    surface("mat", rgb(64, 56, 46), rough=1, wear=0, grime=0.8, dust=0.6, seed=1107)
    surface("unit", rgb(150, 146, 130), rough=0.5, wear=0.2, rust=0.6, runs=0.8, grime=0.6, seed=1108)

    def boards(m, holes, wide):
        """A wall of boxes around holes: (x0, x1, y0, y1), from left to right."""
        x, half = -wide / 2, wide / 2
        for x0, x1, y0, y1 in [*holes, (half, half, 0, 0)]:
            if x0 > x:
                m.box(((x + x0) / 2, 4.8, -0.15), (x0 - x, 9.6, 0.3), "wall")
            if x1 > x0:
                m.box(((x0 + x1) / 2, (y1 + 9.6) / 2, -0.15), (x1 - x0, 9.6 - y1, 0.3), "wall")
                if y0 > 0:
                    m.box(((x0 + x1) / 2, y0 / 2, -0.15), (x1 - x0, y0, 0.3), "wall")
            x = x1

    def frame(m, x0, x1, y0, y1, sill=True, w=0.22):
        for x in (x0 - w / 2, x1 + w / 2):
            m.box((x, (y0 + y1) / 2, 0.03), (w, y1 - y0 + (0 if sill else w), 0.22), "trim", chamfer=0.02)
        m.box(((x0 + x1) / 2, y1 + w / 2, 0.04), (x1 - x0 + 2 * w + 0.08, w, 0.26), "trim", chamfer=0.02)
        if sill:
            m.box(((x0 + x1) / 2, y0 - 0.09, 0.1), (x1 - x0 + 2 * w + 0.2, 0.18, 0.42), "trim", chamfer=0.03)

    # ---- a room: the door on the left, the window on the right
    m, d = Mesh(), Mesh()
    boards(m, [(-2.95, 0.15, 0, 7.5), (0.85, 3.05, 2.7, 6.3)], 7)
    frame(m, -2.95, 0.15, 0, 7.5, sill=False)
    frame(m, 0.85, 3.05, 2.7, 6.3)
    m.box((-1.4, 3.75, -0.2), (3.1, 7.5, 0.16), "door")
    for y0, y1 in ((0.7, 2.9), (3.5, 6.8)):  # panels
        for x in (-2.12, -0.68):
            d.box((x, (y0 + y1) / 2, -0.115), (1.06, y1 - y0, 0.02), "door")
            d.box((x, (y0 + y1) / 2, -0.10), (0.82, y1 - y0 - 0.24, 0.03), "door")
    m.box((-0.2, 3.45, -0.1), (0.3, 0.62, 0.06), "brass", chamfer=0.01)
    m.cylinder((-0.2, 3.4, -0.08), (-0.2, 3.4, 0.08), 0.13, "brass", n=10)
    m.box((-1.4, 0.09, -0.02), (3.1, 0.18, 0.3), "metal")
    m.box((-1.4, 0.03, 0.95), (2.7, 0.06, 1.5), "mat")
    m.box((1.95, 1.55, 0.18), (2.0, 1.25, 0.6), "unit", chamfer=0.04)  # heating and cooling
    for i in range(9):
        d.box((1.95, 1.08 + i * 0.115, 0.485), (1.8, 0.05, 0.02), "dark")
    m.box((1.95, 4.5, -0.02), (0.1, 3.6, 0.1), "trim")
    m.box((1.95, 4.5, -0.24), (2.2, 3.6, 0.04), "dark")
    m.box((0.5, 6.7, 0.1), (0.34, 0.2, 0.2), "metal", chamfer=0.03)  # the lamp beside the door, long out
    m.lathe([(0.1, 6.18), (0.17, 6.26), (0.19, 6.52), (0.13, 6.64)], "metal", c=(0.5, 0, 0.16), n=8)
    screws(d, [(x, 1.02, 0.49) for x in (1.05, 2.85)], mat="metal")
    room = Piece("MotelRoom", m, d, reach=0.05, density=0.8)

    # ---- the office: a wide window and an open doorway
    word = Card(3.2, 0.72, TEAL, 200)
    word.text(1.6, 0.38, "OFFICE", 0.62, CREAM, "Anton-Regular")
    surface("office_sign", rgb(44, 92, 92), rough=0.5, wear=0.3, runs=0.5, grime=0.5, seed=1110, pictures=[
        dict(image=word.finish("office"), at=(3.65, 8.45, 0.17), size=(3.2, 0.72, 0.2))], **WOODEN)
    m, d = Mesh(), Mesh()
    boards(m, [(-5.3, 1.1, 2.3, 7.4), (1.9, 5.4, 0, 7.6)], 12)
    frame(m, -5.3, 1.1, 2.3, 7.4)
    frame(m, 1.9, 5.4, 0, 7.6, sill=False)
    for x in (-3.2, -1.0):
        m.box((x, 4.85, -0.02), (0.12, 5.1, 0.12), "trim")
    m.box((-2.1, 6.2, -0.02), (6.4, 0.1, 0.1), "trim")
    m.box((3.65, 8.45, 0.08), (3.3, 0.82, 0.18), "office_sign", chamfer=0.02)
    m.box((3.65, 0.04, 0.95), (3.0, 0.08, 1.5), "mat")
    office = Piece("MotelOffice", m, d, reach=0.05, density=0.8)

    # The door of the office, held open with a brick. Zero is its hinge, on the floor
    m, d = Mesh(), Mesh()
    for x in (0.14, 3.16):
        m.box((x, 3.7, 0), (0.28, 7.3, 0.14), "trim", chamfer=0.01)
    for y, h in ((0.45, 0.8), (3.3, 0.24), (7.2, 0.34)):
        m.box((1.65, y, 0), (2.8, h, 0.14), "trim")
    m.box((2.95, 3.4, 0.1), (0.12, 0.8, 0.14), "brass")
    m.box((3.1, 0.12, 0.34), (0.72, 0.24, 0.34), "door", chamfer=0.02)
    leaf = Piece("MotelDoor", m, d)

    # ---- numbers
    numbers = []
    for n in (11, 12, 13, 14):
        plate = Card(0.72, 0.56, (30, 30, 30, 255), 320)
        plate.rect(0.03, 0.03, 0.66, 0.5, outline=(176, 142, 78, 255), line=0.02)
        plate.text(0.36, 0.3, str(n), 0.46, (196, 160, 90, 255), "Anton-Regular")
        surface(f"number{n}", rgb(30, 30, 30), rough=0.45, wear=0.2, rust=0.15, grime=0.4, seed=1120 + n, pictures=[
            dict(image=plate.finish(f"number{n}"), at=(0, 0, 0.04), size=(0.72, 0.56, 0.1), metal=0.6, rough=0.4)])
        m = Mesh()
        with m.at(rz=0 if n != 13 else -13):  # one has lost a screw
            m.box((0, 0, 0.02), (0.74, 0.58, 0.05), f"number{n}", chamfer=0.01)
        numbers.append(Prop(f"MotelNumber{n}", Piece(f"MotelNumber{n}", m)))

    # ---- room 14 has been closed from outside
    notice = Card(1.1, 1.4, (214, 206, 180, 255), 260)
    notice.text(0.55, 0.26, "ROOM 14", 0.26, RED, "Anton-Regular", fit=0.95)
    notice.text(0.55, 0.62, "NOT TO BE LET.\nNOT TO BE CLEANED.", 0.12, INK, "ArchivoBlack-Regular", fit=0.95, lines=1.3)
    notice.text(0.55, 1.12, "3 NOV 1989", 0.13, INK, "ArchivoBlack-Regular", fit=0.8)
    surface("plank", rgb(112, 96, 74), rough=0.95, wear=0.2, grime=0.7, runs=0.5, seed=1131, pattern=grain, pattern_depth=0.05, **WOODEN)
    surface("notice", rgb(214, 206, 180), rough=0.95, wear=0, grime=0.6, runs=0.7, seed=1132, pictures=[dict(image=notice.finish("notice14"), at=(-1.4, 5.2, 0.2), size=(1.1, 1.4, 0.3))])
    m, d = Mesh(), Mesh()
    for y, turn in ((2.3, 4), (4.0, -3), (6.4, 2.5)):
        with m.at(-1.4, y, 0.2, rz=turn), d.at(-1.4, y, 0.2, rz=turn):
            m.box((0, 0, 0), (4.1, 0.62, 0.12), "plank", chamfer=0.02)
            for x in (-1.85, -1.7, 1.7, 1.86):
                d.cylinder((x, 0.1 * math.copysign(1, x), 0.05), (x, 0.1 * math.copysign(1, x), 0.085), 0.05, "metal", n=8)
    m.box((-1.4, 5.2, 0.19), (1.1, 1.4, 0.02), "notice")
    m.box((-0.15, 3.05, 0.12), (0.9, 0.16, 0.05), "metal")  # a hasp, and a padlock that is newer than the rest
    m.box((-0.15, 2.72, 0.2), (0.42, 0.42, 0.16), "brass", chamfer=0.04)
    m.tube(curve([(-0.28, 2.9, 0.2), (-0.27, 3.16, 0.2), (-0.03, 3.16, 0.2), (-0.02, 2.9, 0.2)], 3), 0.035, "metal", n=6)
    closed = Piece("MotelBoards", m, d, reach=0.04)

    # ---- curtains: shut, and not quite shut
    def cloth(g):
        fold = g.math("SINE", g.x * 15.0 + g.math("SINE", g.y * 0.8) * 0.5) * 0.5 + 0.5
        return g.mix(rgb(96, 84, 58), rgb(150, 132, 92), fold), fold

    surface("curtain", rgb(140, 122, 84), rough=1, tone=0.12, wear=0, grime=0.5, runs=0.4, scratches=0, seed=1141, pattern=cloth, pattern_depth=0.12)
    m = Mesh()
    m.box((0, 0, 0), (2.2, 3.6, 0.05), "curtain")
    shut = Piece("MotelCurtain", m, cut=False)
    m = Mesh()
    m.box((-0.66, 0, 0), (0.88, 3.6, 0.05), "curtain")
    m.box((0.5, 0, 0), (1.2, 3.6, 0.05), "curtain")
    parted = Piece("MotelCurtainParted", m, cut=False)
    return [Prop("MotelRoom", room), Prop("MotelOffice", office), Prop("MotelDoor", leaf), *numbers, Prop("MotelBoards", closed), Prop("MotelCurtain", shut), Prop("MotelCurtainParted", parted)]


# --------------------------------------------------------------------------------------------- roof and sign


def top():
    """Ten studs of the edge of the roof, a post, and the sign by the road."""

    def shingles(g):
        row = g.fract(g.z / 0.7)
        return None, row * 0.6 + g.noise(4, detail=2) * 0.4

    surface("fascia", rgb(58, 98, 96), rough=0.6, wear=0.4, runs=0.9, grime=0.6, seed=1201, **WOODEN)
    surface("soffit", rgb(138, 130, 108), rough=0.9, wear=0.25, runs=0.2, grime=0.7, seed=1202, pattern=clapboard("x", 0.9), pattern_depth=0.05, **WOODEN)
    surface("felt", rgb(58, 56, 54), rough=1, wear=0, dust=0.9, dust_colour=rgb(66, 74, 46), grime=0.5, seed=1203, pattern=shingles, pattern_depth=0.05)
    surface("post", rgb(150, 142, 118), rough=0.7, wear=0.4, runs=0.6, grime=0.55, splash=(0.0, 1.6), seed=1204, **WOODEN)
    surface("iron", rgb(86, 88, 84), rough=0.5, metal=0.6, wear=0.3, rust=0.75, runs=0.7, grime=0.5, seed=1205)
    m, d = Mesh(), Mesh()
    # Zero is the front edge of the roof, at its underside. The roof goes back to z = -5.8
    m.box((0, 0.36, -0.06), (10, 0.74, 0.14), "fascia")
    m.box((0, 0.05, -2.95), (10, 0.1, 5.7), "soffit")
    m.prism([(0.04, 0.74), (-5.8, 1.7), (-5.8, 1.56), (0.04, 0.6)], -5, 5, "felt", axis="x")
    d.box((0, 0.04, 0.02), (10, 0.05, 0.04), "fascia")
    edge = Piece("MotelRoofEdge", m, d, reach=0.05, density=0.7)

    m, d = Mesh(), Mesh()
    m.box((0, 4.75, 0), (0.42, 9.5, 0.42), "post", chamfer=0.05)
    m.box((0, 0.18, 0), (0.6, 0.36, 0.6), "post", chamfer=0.04)
    m.box((0, 9.2, 0), (0.6, 0.3, 0.6), "post", chamfer=0.04)
    for side in (-1, 1):
        with m.at(side * 0.62, 8.62, 0, rz=side * -45):
            m.box((0, 0, 0), (0.22, 1.5, 0.22), "post")
    post = Piece("MotelPost", m, d, density=0.7)

    # ---- the sign, the same from both sides
    face = Card(8.4, 3.0, (42, 86, 86, 255), 130)
    face.rect(0.1, 0.1, 8.2, 2.8, outline=CREAM, line=0.05, r=0.12)
    face.text(4.2, 1.5, "Last Stop", 2.0, CREAM, "Lobster-Regular", fit=7.2)
    letters = Card(8.4, 1.9, (26, 27, 28, 255), 130)
    for i, k in enumerate("MOTEL"):
        letters.rect(0.12 + i * 1.65, 0.14, 1.52, 1.62, fill=CREAM if k != "T" else (104, 98, 84, 255), r=0.08)
        letters.text(0.88 + i * 1.65, 1.0, k, 1.5, RED if k != "T" else (52, 24, 22, 255), "Anton-Regular")
    rooms = Card(5.0, 0.9, (20, 20, 21, 255), 150)
    rooms.text(0.9, 0.48, "NO", 0.7, (60, 26, 22, 255), "BebasNeue-Regular")
    rooms.text(3.2, 0.48, "VACANCY", 0.7, (236, 96, 64, 255), "BebasNeue-Regular", fit=3.2)

    def pictures(card, name, y, w, h, z):
        image = card.finish(name)
        return [dict(image=image, at=(0, y, s * z), size=(w, h, 0.16), facing=f, rough=0.35) for s, f in ((1, "+z"), (-1, "-z"))]

    look = dict(rough=0.45, wear=0.24, rust=0.5, runs=0.7, grime=0.5, under=rgb(150, 148, 140), under_metal=0.3)
    surface("sign_top", rgb(42, 86, 86), seed=1211, pictures=pictures(face, "motel_top", 12.3, 8.4, 3.0, 0.42), **look)
    surface("sign_mid", rgb(26, 27, 28), seed=1212, pictures=pictures(letters, "motel_mid", 9.75, 8.4, 1.9, 0.36), **look)
    surface("sign_low", rgb(20, 20, 21), seed=1213, pictures=pictures(rooms, "motel_low", 8.2, 5.0, 0.9, 0.3), **look)
    m, d = Mesh(), Mesh()
    for x in (-3.3, 3.3):
        m.cylinder((x, 0, 0), (x, 14.6, 0), 0.2, "iron", n=10)
        m.box((x, 0.12, 0), (0.9, 0.24, 0.9), "iron", chamfer=0.04)
    m.box((0, 12.3, 0), (8.5, 3.1, 0.84), "sign_top", chamfer=0.08)
    m.box((0, 9.75, 0), (8.5, 1.95, 0.72), "sign_mid", chamfer=0.05)
    m.box((0, 8.2, 0), (5.1, 0.95, 0.6), "sign_low", chamfer=0.04)
    # An arrow of bulbs, all of them out
    m.prism([(-4.2, 14.05), (3.2, 14.05), (3.2, 13.85), (4.9, 14.3), (3.2, 14.75), (3.2, 14.55), (-4.2, 14.55)], -0.12, 0.12, "iron", axis="z")
    for i in range(11):
        for z in (-0.14, 0.14):
            d.cylinder((-3.9 + i * 0.72, 14.3, z), (-3.9 + i * 0.72, 14.3, z * 1.35), 0.09, "post", n=8)
    sign = Piece("MotelSign", m, d, reach=0.06, density=0.85)
    return [Prop("MotelRoofEdge", edge), Prop("MotelPost", post), Prop("MotelSign", sign)]


# --------------------------------------------------------------------------------------------- behind the desk


def desk():
    surface("panel", rgb(92, 62, 40), rough=0.55, wear=0.4, runs=0.2, grime=0.6, scratches=0.5, seed=1301, pattern=lambda g: (g.mix(rgb(78, 50, 32), rgb(108, 74, 48), g.noise(1.5, at=g.stretched(8.0, 0.7, 8.0), detail=5)), None), **WOODEN)
    surface("slab", rgb(128, 98, 68), rough=0.42, wear=0.5, grime=0.5, scratches=0.9, seed=1302, **WOODEN)
    surface("brass", rgb(160, 126, 64), rough=0.3, metal=0.9, wear=0.1, grime=0.4, seed=1303)
    surface("steel", rgb(150, 150, 146), rough=0.35, metal=0.85, wear=0.1, rust=0.3, grime=0.4, seed=1304)
    surface("black", rgb(24, 24, 25), rough=0.4, wear=0.2, under=rgb(80, 78, 74), under_metal=0, grime=0.4, seed=1305)
    surface("linen", rgb(200, 196, 182), rough=1, wear=0, grime=0.35, runs=0, scratches=0, seed=1306, pattern=lambda g: (None, g.math("SINE", g.y * 60.0) * 0.5 + 0.5), pattern_depth=0.01)
    surface("sack", rgb(112, 112, 96), rough=1, wear=0, grime=0.6, runs=0.3, scratches=0, seed=1307)

    page = Card(1.9, 1.3, (216, 208, 182, 255), 330)
    page.rect(0.94, 0, 0.02, 1.3, fill=(150, 140, 114, 255))
    page.text(0.47, 0.12, "GUEST", 0.1, INK, "ArchivoBlack-Regular")
    page.text(1.42, 0.12, "ROOM        OUT", 0.1, INK, "ArchivoBlack-Regular")
    for i, (name, room) in enumerate((("Mr. Briggs", "11"), ("Tomasz K.", "12"), ("S., one bag", "13"), ("Hale", "14"))):
        y = 0.3 + i * 0.2
        page.rect(0.06, y + 0.09, 0.84, 0.008, fill=(120, 116, 130, 255))
        page.rect(1.0, y + 0.09, 0.84, 0.008, fill=(120, 116, 130, 255))
        page.text(0.08, y, name, 0.15, (40, 48, 92, 255), "PermanentMarker-Regular", anchor="lm", fit=0.8)
        page.text(1.1, y, room, 0.15, (40, 48, 92, 255), "PermanentMarker-Regular", anchor="lm")
    surface("register", rgb(216, 208, 182), rough=0.95, wear=0, grime=0.4, scratches=0, seed=1310, pictures=[
        dict(image=page.finish("guests"), at=(0.2, 3.62, 0.1), size=(1.9, 1.3, 0.3), facing="+y")])
    please = Card(1.0, 0.5, (222, 214, 190, 255), 300)
    please.text(0.5, 0.17, "RING ONCE", 0.17, INK, "ArchivoBlack-Regular", fit=0.85)
    please.text(0.5, 0.36, "HE HEARS IT", 0.11, RED, "ArchivoBlack-Regular", fit=0.8)
    surface("please", rgb(222, 214, 190), rough=0.9, wear=0, grime=0.4, seed=1311, pictures=[dict(image=please.finish("ring"), at=(-1.55, 3.86, 0.44), size=(1.0, 0.5, 0.3))])

    # The desk: guests stand on the side of +Z
    m, d = Mesh(), Mesh()
    m.box((0, 1.65, 0), (6.6, 3.3, 1.5), "panel")
    m.box((0, 3.41, 0.05), (6.9, 0.22, 1.9), "slab", chamfer=0.05)
    m.box((0, 0.14, 0.8), (6.6, 0.28, 0.12), "slab")
    for x in (-2.45, -0.82, 0.82, 2.45):
        d.box((x, 1.75, 0.75), (1.35, 2.3, 0.05), "panel")
        d.box((x, 1.75, 0.77), (1.1, 2.05, 0.05), "slab")
    front_desk = Piece("MotelDesk", m, d, reach=0.05)

    m, d = Mesh(), Mesh()
    with m.at(0.2, 3.56, 0.1, ry=180):  # the guest book
        m.box((0, 0, 0), (2.0, 0.07, 1.4), "black", chamfer=0.02)
        m.box((0, 0.045, 0), (1.9, 0.05, 1.3), "register")
    m.lathe([(0.2, 3.52), (0.2, 3.56), (0.18, 3.6), (0.16, 3.7), (0.08, 3.76), (0.03, 3.78), (0.03, 3.84)], "brass", c=(-1.55, 0, 0.05), n=12)
    m.box((-1.55, 3.83, 0.43), (1.0, 0.5, 0.03), "please")
    m.box((-1.55, 3.55, 0.46), (1.05, 0.06, 0.16), "slab")
    m.box((2.3, 3.62, -0.1), (0.9, 0.2, 0.75), "black", chamfer=0.05)  # a telephone
    m.box((2.3, 3.78, -0.12), (0.62, 0.14, 0.42), "black", chamfer=0.05)
    m.tube(curve([(1.82, 3.9, -0.12), (1.95, 3.97, -0.12), (2.65, 3.97, -0.12), (2.78, 3.9, -0.12)], 3), 0.075, "black", n=6)
    d.cylinder((2.3, 3.72, 0.16), (2.3, 3.735, 0.2), 0.2, "steel", n=16)
    m.lathe([(0.24, 3.52), (0.26, 3.56), (0.06, 3.62), (0.04, 4.3)], "brass", c=(-2.7, 0, -0.2), n=10)
    m.lathe([(0.5, 4.3), (0.5, 4.32), (0.28, 4.86), (0.27, 4.86)], "linen", c=(-2.7, 0, -0.2), n=12)
    things = Piece("MotelDeskThings", m, d, reach=0.03, density=1.5)

    # Pigeonholes and keys, on the wall behind. One hook has no key: 14
    rack = Card(4.4, 3.0, (74, 48, 32, 255), 170)
    for i, n in enumerate((11, 12, 13, 14)):
        rack.text(0.7 + i * 1.0, 2.0, str(n), 0.34, (206, 176, 112, 255), "Anton-Regular")
    surface("rack", rgb(74, 48, 32), rough=0.6, wear=0.3, grime=0.6, seed=1320, pictures=[dict(image=rack.finish("rack"), at=(0, 0, 0.2), size=(4.4, 3.0, 0.5))], **WOODEN)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.05), (4.4, 3.0, 0.1), "rack")
    for y in (-1.45, 0.1, 1.45):
        m.box((0, y, 0.25), (4.4, 0.1, 0.5), "slab")
    for i in range(5):
        m.box((-2.15 + i * 1.075, 0.78, 0.25), (0.08, 1.3, 0.5), "slab")
    for i in range(4):
        x = -1.5 + i
        m.cylinder((x, -0.72, 0.1), (x, -0.68, 0.26), 0.03, "brass", n=6)
        if i < 3:
            m.box((x, -0.98, 0.22), (0.07, 0.4, 0.03), "steel")
            m.box((x, -1.22, 0.22), (0.24, 0.26, 0.04), "brass", chamfer=0.01)
    r = random.Random(4)
    for i in range(4):  # post nobody has come for
        for k in range((2, 1, 3, 6)[i]):
            with m.at(-1.61 + i * 1.075, 0.2 + k * 0.06, 0.26, ry=r.uniform(-9, 9)):
                m.box((0, 0, 0), (0.8, 0.045, 0.42), "linen")
    keys = Piece("MotelKeys", m, d, reach=0.03)

    # A housekeeping cart, facing along X
    m, d = Mesh(), Mesh()
    for x in (-1.3, 1.3):
        for z in (-0.65, 0.65):
            m.cylinder((x, 0.3, z), (x, 3.2, z), 0.05, "steel", n=6)
            m.cylinder((x, 0.16, z - 0.05), (x, 0.16, z + 0.05), 0.16, "black", n=10)
    for y in (0.5, 1.7, 2.9):
        m.box((0, y, 0), (2.7, 0.08, 1.4), "steel")
    for x, y, n, w in ((-0.75, 0.55, 5, 1.0), (0.45, 0.55, 3, 1.1), (-0.6, 1.75, 6, 1.1), (0.7, 1.75, 4, 1.0), (-0.7, 2.95, 4, 1.0)):
        for k in range(n):
            with m.at(x, y + 0.08 + k * 0.15, 0, ry=r.uniform(-3, 3)):
                m.box((0, 0, 0), (w, 0.14, 1.1), "linen", chamfer=0.05)
    for i, x in enumerate((0.35, 0.65, 0.95)):
        m.lathe([(0.11, 2.94), (0.12, 3.3), (0.05, 3.42), (0.05, 3.55)], "sack" if i % 2 else "steel", c=(x, 0, 0.3), n=8)
    m.loft([[(1.4 + (0.1 + w) * math.cos(-math.tau * i / 10) + w * 0.6, y, w * 1.15 * math.sin(-math.tau * i / 10)) for i in range(10)] for y, w in ((0.7, 0.3), (1.2, 0.46), (2.4, 0.5), (3.1, 0.46))], "sack")
    m.tube([(-1.3, 3.15, -0.65), (-1.7, 3.4, -0.6), (-1.7, 3.4, 0.6), (-1.3, 3.15, 0.65)], 0.05, "steel", n=6)
    cart = Piece("LinenCart", m, d)
    return [Prop("MotelDesk", front_desk), Prop("MotelDeskThings", things), Prop("MotelKeys", keys), Prop("LinenCart", cart)]


# --------------------------------------------------------------------------------------------- coffee


def coffee():
    def ribbed(g):
        return None, g.math("ABSOLUTE", g.fract(g.x / 0.34) - 0.5) * 2.0

    surface("front", rgb(120, 126, 124), rough=0.32, metal=0.75, wear=0.2, rust=0.2, runs=0.3, grime=0.55, splash=(0.0, 0.9), scratches=0.5, seed=1401, pattern=ribbed, pattern_depth=0.06)
    # Pale, and hardly worn: a red top with dark wear looked like blood
    surface("top", rgb(152, 166, 152), rough=0.3, tone=0.05, wear=0.04, grime=0.22, scratches=0.4, seed=1402, under=rgb(120, 112, 98), under_metal=0)
    surface("chrome", rgb(168, 168, 164), rough=0.28, metal=0.75, wear=0, rust=0, grime=0.35, seed=1403)
    surface("seat", rgb(126, 34, 30), rough=0.38, wear=0.12, grime=0.5, seed=1404, under=rgb(170, 150, 122), under_metal=0)
    surface("glass", rgb(34, 24, 18), rough=0.06, wear=0, grime=0.3, runs=0.2, grain=0.0005, seed=1405)
    surface("china", rgb(206, 196, 172), rough=0.25, wear=0, grime=0.35, seed=1406)
    surface("black", rgb(26, 26, 27), rough=0.4, wear=0.15, under=rgb(80, 78, 74), under_metal=0, grime=0.4, seed=1407)
    surface("pie", rgb(168, 112, 58), rough=0.8, wear=0, grime=0.2, seed=1408, pattern=lambda g: (g.mix(rgb(120, 70, 36), rgb(196, 144, 82), g.noise(3.0)), g.noise(4.0)), pattern_depth=0.03)

    # The counter: ten studs, guests on the side of +Z
    m, d = Mesh(), Mesh()
    m.box((0, 1.62, 0), (10, 3.24, 1.2), "front")
    m.box((0, 3.33, 0.08), (10.3, 0.2, 1.75), "top", chamfer=0.05)
    m.box((0, 3.33, 0.965), (10.32, 0.13, 0.05), "chrome")
    m.box((0, 0.2, 0.62), (10, 0.4, 0.06), "black")
    m.cylinder((-4.8, 0.62, 1.0), (4.8, 0.62, 1.0), 0.07, "chrome", n=8)
    for x in (-4.4, 0, 4.4):
        m.cylinder((x, 0.62, 0.6), (x, 0.62, 1.0), 0.05, "chrome", n=6)
    bar = Piece("CoffeeCounter", m, d, density=0.9)

    m, d = Mesh(), Mesh()
    m.lathe([(0.78, 0), (0.78, 0.06), (0.5, 0.16), (0.13, 0.24), (0.12, 2.0), (0.3, 2.06)], "chrome", n=14)
    m.lathe([(0.72, 2.0), (0.76, 2.06), (0.76, 2.16), (0.72, 2.2)], "chrome", n=16)
    m.lathe([(0.74, 2.18), (0.77, 2.26), (0.7, 2.38), (0.3, 2.43), (0.01, 2.43)], "seat", n=16)
    stool = Piece("CoffeeStool", m, d)

    # What stands on it. Zero is the top of the counter
    m, d = Mesh(), Mesh()
    with m.at(3.6, 0, -0.1), d.at(3.6, 0, -0.1):  # the machine, with a pot on each plate
        m.box((0, 0.1, 0), (1.7, 0.2, 1.1), "chrome", chamfer=0.03)
        m.box((0, 0.95, -0.38), (1.7, 1.7, 0.34), "chrome", chamfer=0.03)
        m.box((0, 1.75, 0.0), (1.7, 0.42, 1.1), "chrome", chamfer=0.04)
        for x in (-0.42, 0.42):
            m.lathe([(0.27, 0.2), (0.3, 0.26), (0.31, 0.5), (0.2, 0.74), (0.2, 0.84)], "glass", c=(x, 0, 0.15), n=12)
            m.lathe([(0.21, 0.83), (0.22, 0.9), (0.1, 0.93)], "black", c=(x, 0, 0.15), n=10)
            m.tube(curve([(x, 0.84, 0.36), (x, 0.8, 0.62), (x, 0.42, 0.62), (x, 0.36, 0.46)], 3), 0.045, "black", n=5)
            m.cylinder((x, 1.36, 0.15), (x, 1.56, 0.15), 0.16, "black", r2=0.24, n=10)
        d.box((0, 1.75, 0.56), (0.9, 0.16, 0.03), "black")
    with m.at(-3.4, 0, -0.05):  # one piece of pie is gone
        m.lathe([(0.3, 0), (0.12, 0.08), (0.1, 0.3), (0.62, 0.34), (0.62, 0.38)], "china", n=16)
        points = [(0, 0), *[(0.52 * math.cos(math.radians(a)), 0.52 * math.sin(math.radians(a))) for a in range(0, 301, 25)]]
        m.prism(points, 0.38, 0.58, "pie", axis="y")
    for x, z, turn in ((-1.9, 0.4, 20), (-1.35, -0.35, 160), (-0.95, -0.3, 75), (1.7, 0.42, -30)):  # cups
        with m.at(x, 0, z, ry=turn):
            m.lathe([(0.1, 0), (0.125, 0.03), (0.13, 0.25), (0.115, 0.25), (0.11, 0.2), (0.01, 0.2)], "china", n=10)
            m.tube([(0.12, 0.2, 0), (0.21, 0.2, 0), (0.21, 0.07, 0), (0.12, 0.06, 0)], 0.022, "china", n=5)
    for x in (0.2, 0.5):  # sugar and salt
        m.lathe([(0.1, 0), (0.11, 0.3), (0.08, 0.34)], "china" if x > 0.3 else "glass", c=(x, 0, 0.45), n=8)
        m.lathe([(0.09, 0.33), (0.09, 0.4), (0.03, 0.43)], "chrome", c=(x, 0, 0.45), n=8)
    m.box((0.9, 0.17, 0.45), (0.3, 0.34, 0.34), "chrome", chamfer=0.03)  # napkins
    m.box((0.9, 0.3, 0.45), (0.2, 0.22, 0.28), "china")
    things = Piece("CoffeeThings", m, d, reach=0.03, density=1.25)
    return [Prop("CoffeeCounter", bar), Prop("CoffeeStool", stool), Prop("CoffeeThings", things)]


# --------------------------------------------------------------------------------------------- Bay Three


def bay():
    door = Card(8.6, 8.6, (0, 0, 0, 0), 110)
    door.text(4.3, 3.1, "BAY 3", 2.3, (214, 206, 180, 235), "Anton-Regular", fit=6.4)
    closed = Card(2.2, 1.1, (222, 214, 190, 255), 230)
    closed.text(1.1, 0.34, "OUT OF USE", 0.34, RED, "Anton-Regular", fit=1.9)
    closed.text(1.1, 0.76, "USE BAY 1 OR BAY 2", 0.17, INK, "ArchivoBlack-Regular", fit=1.9)

    def slats(g):
        k = g.math("ABSOLUTE", g.fract(g.y / 0.5) - 0.5)
        return None, g.smooth(k, 0.1, 0.46)

    surface("slats", rgb(98, 104, 100), rough=0.5, metal=0.3, wear=0.1, rust=0.45, runs=0.8, grime=0.5, splash=(0.0, 1.8), scratches=0.5, seed=1501, pattern=slats, pattern_depth=0.09, pictures=[
        dict(image=door.finish("bay3"), at=(0, 4.6, 0.1), size=(8.6, 8.6, 0.3))])
    surface("frame", rgb(150, 126, 44), rough=0.6, wear=0.45, rust=0.7, runs=0.7, grime=0.6, seed=1502, pattern=lambda g: (g.mix(rgb(168, 138, 42), rgb(34, 33, 32), g.math("GREATER_THAN", g.fract((g.y + g.x) / 1.1), 0.5)), None))
    surface("iron", rgb(84, 84, 80), rough=0.55, metal=0.65, wear=0.2, rust=0.85, runs=0.5, grime=0.5, seed=1503)
    surface("paper", rgb(222, 214, 190), rough=0.95, wear=0, runs=0.7, grime=0.5, seed=1504, pictures=[dict(image=closed.finish("outofuse"), at=(1.9, 6.6, 0.12), size=(2.2, 1.1, 0.3))])
    surface("weld", rgb(120, 112, 104), rough=0.5, metal=0.7, wear=0, rust=0.5, seed=1505)
    surface("box", rgb(138, 40, 34), rough=0.45, wear=0.4, rust=0.4, grime=0.6, scratches=0.8, seed=1506)
    m, d = Mesh(), Mesh()
    # Zero is the ground in the middle, at the wall, looking along +Z
    m.box((0, 4.3, 0.06), (8.2, 8.6, 0.1), "slats")
    for x in (-4.3, 4.3):
        m.box((x, 4.5, 0.14), (0.5, 9.0, 0.3), "frame", chamfer=0.03)
    m.box((0, 8.95, 0.3), (9.3, 0.8, 0.62), "iron", chamfer=0.12)
    m.box((0, 0.18, 0.16), (8.1, 0.36, 0.14), "iron")
    for x in (-3.6, 0, 3.6):  # welded shut from outside
        m.box((x, 0.22, 0.27), (0.7, 0.3, 0.08), "weld", chamfer=0.02)
        for i in range(7):
            d.cylinder((x - 0.34 + i * 0.11, 0.06, 0.3), (x - 0.3 + i * 0.11, 0.06, 0.34), 0.05, "weld", n=6)
    m.box((1.9, 6.6, 0.13), (2.2, 1.1, 0.02), "paper")
    for x in (-1.6, 1.6):
        m.box((x, 1.35, 0.16), (0.7, 0.14, 0.12), "iron", chamfer=0.02)
    shutter = Piece("BayDoor", m, d, reach=0.05, density=0.8)

    m, d = Mesh(), Mesh()
    m.box((0, 1.3, 0), (2.4, 2.3, 1.3), "box", chamfer=0.04)
    for x in (-0.95, 0.95):
        for z in (-0.45, 0.45):
            m.cylinder((x - 0.06, 0.12, z), (x + 0.06, 0.12, z), 0.12, "iron", n=8)
    for i, h in enumerate((0.28, 0.28, 0.4, 0.5, 0.6)):
        y = 2.24 - sum((0.28, 0.28, 0.4, 0.5, 0.6)[:i]) - h / 2 - i * 0.02
        d.box((0, y, 0.655), (2.2, h - 0.04, 0.05), "box")
        m.box((0, y + h * 0.18, 0.7), (1.5, 0.05, 0.07), "iron")
    with m.at(0, 2.45, -0.65, rx=-62):
        m.box((0, 0, 0.6), (2.4, 0.1, 1.2), "box", chamfer=0.03)
    for i, (x, long, turn) in enumerate(((-0.7, 0.9, 12), (-0.3, 1.1, -6), (0.2, 0.8, 24), (0.7, 0.7, -15))):
        with m.at(x, 2.49, 0.05, ry=90 + turn):
            m.box((0, 0, 0), (long, 0.05, 0.09), "weld")
            m.box((long / 2, 0, 0), (0.18, 0.06, 0.2), "weld")
    chest = Piece("ToolChest", m, d, reach=0.05)
    return [Prop("BayDoor", shutter), Prop("ToolChest", chest)]


# --------------------------------------------------------------------------------------------- the tow truck

TRUCK = (
    (-7.0, 2.6, -0.5, 0.5, 0.7),
    (-6.75, 2.8, -0.72, 0.8, 1.06),
    (-6.2, 2.92, -0.84, 1.0, 1.26),
    (-4.6, 3.0, -0.86, 1.1, 1.36),
    (-2.6, 3.0, -0.86, 1.14, 1.4),
    (0.0, 3.03, -0.86, 1.16, 1.42),
    (1.6, 3.03, -0.86, 1.16, 1.42),
    (2.0, 3.0, -0.3, 0.72, 0.8),
    (4.6, 3.0, -0.3, 0.72, 0.8),
    (6.6, 3.0, -0.3, 0.72, 0.8),
    (7.0, 2.9, -0.25, 0.66, 0.76),
)


def tow():
    """Facing -Z, and like the cars its road is 1.5 below its middle."""
    word = Card(2.6, 1.0, (0, 0, 0, 0), 200)
    word.text(1.3, 0.34, "DALE'S", 0.5, (214, 204, 176, 240), "Lobster-Regular", fit=1.7)
    word.text(1.3, 0.78, "NIGHT TOW", 0.36, (214, 204, 176, 240), "Anton-Regular", fit=2.3)
    plate = Card(1.3, 0.42, (222, 216, 194, 255), 260)
    plate.text(0.65, 0.24, "T0W · 0989", 0.24, INK, "Anton-Regular", fit=1.1)
    image = word.finish("nighttow")
    surface("paint", rgb(142, 84, 34), rough=0.34, tone=0.08, wear=0.36, under=rgb(118, 104, 94), under_metal=0.2, rust=0.5, grime=0.6, runs=0.5, dust=0.3, splash=(-0.9, 1.2), scratches=0.5, grain=0.0015, edge=0.06, seed=1601, pictures=[
        dict(image=image, at=(s * 3.0, 0.42, -0.45), size=(2.6, 1.0, 0.7), facing=f) for s, f in ((1, "+x"), (-1, "-x"))])
    surface("plastic", rgb(36, 36, 38), rough=0.6, wear=0.2, under=rgb(92, 92, 92), under_metal=0, dust=0.4, splash=(-0.9, 0.7), seed=1603)
    surface("chrome", rgb(150, 150, 148), rough=0.3, metal=1, wear=0, rust=0.35, grime=0.5, seed=1604)
    surface("mirror", rgb(120, 126, 130), rough=0.05, metal=1, wear=0, grime=0.3, seed=1605)
    surface("glass", rgb(13, 16, 19), rough=0.06, wear=0, grime=0.5, dust=0.35, runs=0.2, scratches=0.1, grain=0.0005, seed=1606)
    surface("under", rgb(18, 18, 18), rough=0.9, wear=0, rust=0.2, seed=1609)
    surface("arch", rgb(16, 16, 16), rough=0.95, wear=0, grime=0.3, seed=1610)
    surface("pipe", rgb(110, 96, 84), rough=0.6, metal=0.7, wear=0, rust=0.7, seed=1611)
    surface("tyre", rgb(28, 28, 29), rough=0.85, wear=0, dust=0.6, grime=0.3, dust_colour=rgb(92, 84, 74), seed=1612)
    surface("hub", rgb(140, 142, 144), rough=0.35, metal=0.8, wear=0.15, rust=0.45, grime=0.7, seed=1613)
    surface("boom", rgb(104, 100, 92), rough=0.5, metal=0.5, wear=0.35, rust=0.8, runs=0.5, grime=0.5, seed=1614)
    surface("beacon", rgb(170, 92, 24), rough=0.15, wear=0, grime=0.5, seed=1615)
    for name, z, f in (("plate_front", -7.3, "-z"), ("plate_rear", 7.3, "+z")):
        surface(name, rgb(222, 216, 194), rough=0.4, wear=0.1, grime=0.6, seed=1616, pictures=[dict(image=plate.finish(name), at=(0, -0.5, z), size=(1.3, 0.42, 0.1), facing=f)])

    shell = body(TRUCK)
    m, d = Mesh(), Mesh()
    cabin(shell, m, -2.7, 1.5, -1.5, 1.35, [(0.12, 0.88)])
    fittings(m, d, True)
    for x in (-2.86, 2.86):  # a low wall around the deck
        m.box((x, 0.98, 4.4), (0.14, 0.42, 5.0), "boom")
    # The boom, its cable and the hook
    for x in (-0.9, 0.9):
        m.tube([(x, 0.75, 2.2), (x * 0.55, 4.1, 5.6), (x * 0.2, 4.7, 7.6)], 0.14, "boom", n=6)
        m.tube([(x * 1.5, 0.75, 5.2), (x * 0.55, 4.1, 5.6)], 0.12, "boom", n=6)
    m.box((0, 2.4, 3.85), (1.6, 0.2, 0.2), "boom")
    m.cylinder((-0.6, 1.25, 2.9), (0.6, 1.25, 2.9), 0.42, "pipe", n=12)  # winch
    for x in (-0.68, 0.68):
        m.box((x, 1.15, 2.9), (0.14, 0.9, 1.0), "boom")
    m.cylinder((-0.12, 4.75, 7.6), (0.12, 4.75, 7.6), 0.26, "pipe", n=10)
    m.tube([(0, 1.6, 2.95), (0, 4.95, 7.45)], 0.03, "under", n=4)
    m.tube([(0, 4.75, 7.86), (0, 2.3, 7.86)], 0.03, "under", n=4)
    m.box((0, 2.2, 7.86), (0.26, 0.4, 0.2), "pipe", chamfer=0.04)
    m.tube(curve([(0, 2.0, 7.86), (0, 1.72, 7.92), (0, 1.52, 7.8), (0, 1.6, 7.62), (0, 1.74, 7.6)], 3), 0.065, "pipe", n=6)
    m.box((0, 3.32, -0.1), (2.7, 0.12, 0.5), "plastic", chamfer=0.03)  # two warning lamps, off
    for x in (-0.95, 0.95):
        m.lathe([(0.28, 3.38), (0.27, 3.68), (0.18, 3.8), (0.02, 3.83)], "beacon", c=(x, 0, -0.1), n=10)
    m.box((0, 0.84, 6.4), (0.9, 0.1, 0.7), "boom")

    dark = Mesh()
    for i, mat in enumerate(shell.mats):
        if mat == "arch":
            dark.add([tuple(shell.verts[v]) for v in shell.faces[i]], [list(range(len(shell.faces[i])))], "arch", is_open=True)
    painted = Mesh()
    keep = [i for i, mat in enumerate(shell.mats) if mat != "arch"]
    painted.verts, painted.faces, painted.mats = shell.verts, [shell.faces[i] for i in keep], ["paint"] * len(keep)
    painted.open_faces = set(range(len(keep)))
    base = len(m.verts)
    m.verts += dark.verts
    m.open_faces |= {len(m.faces) + i for i in range(len(dark.faces))}
    m.faces += [[base + v for v in f] for f in dark.faces]
    m.mats += dark.mats
    rolling = wheel()
    wheels = [(rolling, move(side * 2.66, -0.41, z, ry=0 if side > 0 else 180)) for side in (-1, 1) for z in (-AXLE, AXLE)]
    return [Prop("TowTruck", [(Piece("TowPaint", painted, density=0.9), move()), (Piece("TowRest", m, d, density=0.8), move()), *wheels])]


ATLASES = {
    "MotelFront": dict(make=front, size=1024),
    "MotelTop": dict(make=top, size=1024),
    "MotelInside": dict(make=desk, size=1024),
    "Coffee": dict(make=coffee, size=1024),
    "Bay": dict(make=bay, size=1024),
    "Tow": dict(make=tow, size=1024),
}
