"""What thirty years without anybody do to a road stop: across the road, on the walls and on the ground."""

import math
import random

import numpy as np
from mathutils import Vector
from PIL import Image, ImageDraw, ImageFilter

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve, move
from shade import rgb, surface

SPLIT = dict(under_metal=0)
INK = (26, 26, 27, 255)
CREAM = (222, 214, 190, 255)


def ring(rx, rz, y, n=10, x=0.0, z=0.0):
    """An ellipse lying at a height, the way round that loft() wants."""
    return [(x + math.cos(-math.tau * i / n) * rx, y, z + math.sin(-math.tau * i / n) * rz) for i in range(n)]


# ------------------------------------------------- the bus stop across the road, and the poles beside it


def shelter():
    timetable = Card(1.7, 2.3, (212, 204, 180, 255), 220)
    timetable.rect(0, 0, 1.7, 0.42, fill=(38, 78, 62, 255))
    timetable.text(0.85, 0.22, "ROUTE 9", 0.3, CREAM, "Anton-Regular")
    timetable.text(0.85, 0.56, "TO HOLLOW CREEK", 0.15, INK, "ArchivoBlack-Regular", fit=1.4)
    for i, hour in enumerate(("6:10", "8:40", "12:15", "4:50", "7:30")):
        timetable.text(0.5, 0.85 + i * 0.2, hour, 0.15, INK, "ArchivoBlack-Regular")
        timetable.text(1.2, 0.85 + i * 0.2, ("9:55", "10:40", "11:20", "11:50", "")[i], 0.15, INK, "ArchivoBlack-Regular")
    timetable.text(0.85, 1.98, "11:50 IS THE LAST BUS", 0.13, (150, 40, 34, 255), "ArchivoBlack-Regular", fit=1.4)
    closed = Card(1.9, 0.9, (206, 198, 172, 255), 220)
    closed.text(0.95, 0.26, "THIS STOP IS CLOSED", 0.22, (150, 40, 34, 255), "Anton-Regular", fit=1.7)
    closed.text(0.95, 0.62, "FROM 1 NOVEMBER 1989", 0.17, INK, "ArchivoBlack-Regular", fit=1.7)
    name = Card(4.6, 0.72, (38, 78, 62, 255), 180)
    name.text(2.3, 0.38, "LAST STOP", 0.56, CREAM, "Anton-Regular", fit=3.6)
    round_sign = Card(1.5, 1.5, (0, 0, 0, 0), 200)
    round_sign.circle(0.75, 0.75, 0.72, fill=(206, 198, 172, 255))
    round_sign.circle(0.75, 0.75, 0.6, fill=(38, 78, 62, 255))
    round_sign.text(0.75, 0.66, "BUS", 0.5, CREAM, "Anton-Regular")
    round_sign.text(0.75, 1.06, "9", 0.32, CREAM, "Anton-Regular")

    def panel(g):  # ribbed steel sheet
        k = g.math("ABSOLUTE", g.fract(g.x / 0.9) - 0.5)
        return None, g.smooth(k, 0.2, 0.3)

    def rippled(g):
        return None, g.math("SINE", g.x * 14.0) * 0.5 + 0.5

    surface("stop_frame", rgb(54, 78, 66), rough=0.5, wear=0.4, rust=0.75, runs=0.7, grime=0.6, splash=(0, 1.4), seed=1001)
    surface("stop_wall", rgb(156, 160, 142), rough=0.55, wear=0.2, rust=0.42, runs=0.95, grime=0.7, splash=(0.2, 2.2), scratches=0.5, seed=1002, pattern=panel, pattern_depth=0.05, pictures=[
        dict(image=timetable.finish("timetable"), at=(3.2, 4.9, 2.03), size=(1.7, 2.3, 0.1), facing="-z", rough=0.6, metal=0),
        dict(image=closed.finish("closed"), at=(3.12, 4.55, 2.03), size=(1.9, 0.9, 0.1), facing="-z", rough=0.8, metal=0)])
    surface("stop_roof", rgb(96, 98, 92), rough=0.6, metal=0.4, wear=0.1, rust=0.95, runs=0.5, grime=0.7, dust=0.9, dust_colour=rgb(66, 74, 46), seed=1003, pattern=rippled, pattern_depth=0.05)
    surface("stop_name", rgb(38, 78, 62), rough=0.5, wear=0.25, rust=0.35, runs=0.7, grime=0.5, seed=1004, pictures=[
        dict(image=name.finish("name"), at=(0, 7.98, -2.92), size=(4.6, 0.72, 0.4), facing="-z")])
    surface("stop_wood", rgb(94, 76, 58), rough=0.95, wear=0.2, under=rgb(132, 116, 94), grime=0.6, runs=0.4, dust=0.4, seed=1005, **SPLIT, pattern=lambda g: (None, g.noise(2.0, at=g.stretched(0.7, 9.0, 9.0), detail=5)), pattern_depth=0.05)
    surface("stop_lamp", rgb(196, 192, 160), rough=0.4, wear=0, grime=0.6, runs=0.3, seed=1006)
    surface("stop_slab", rgb(118, 114, 106), rough=0.92, wear=0, grime=0.7, dust=0.4, seed=1007)
    surface("stop_disc", rgb(120, 122, 120), rough=0.45, metal=0.5, wear=0.2, rust=0.6, grime=0.5, seed=1008, pictures=[
        dict(image=round_sign.finish("bus"), at=(0, 7.2, s * 0.07), size=(1.5, 1.5, 0.1), facing=f) for s, f in ((1, "+z"), (-1, "-z"))])

    # Open towards -Z, where the road is. The wall behind the bench is pale, so whoever stands inside is dark
    m, d = Mesh(), Mesh()
    m.box((0, 0.1, 0), (10.4, 0.3, 4.8), "stop_slab", chamfer=0.03)
    for x in (-4.9, 4.9):
        m.box((x, 4.1, -1.9), (0.24, 7.8, 0.24), "stop_frame", chamfer=0.02)
        m.box((x, 4.1, 2.1), (0.24, 7.8, 0.24), "stop_frame", chamfer=0.02)
        m.box((x, 1.0, 0.1), (0.14, 0.16, 3.8), "stop_frame")
        m.box((x, 7.0, 0.1), (0.14, 0.16, 3.8), "stop_frame")
    m.box((0, 4.2, 2.1), (9.6, 6.2, 0.14), "stop_wall")
    for x in (-1.65, 1.65):
        m.box((x, 4.1, 2.02), (0.16, 7.6, 0.16), "stop_frame")
    m.box((-4.9, 4.0, 0.1), (0.1, 5.8, 3.7), "stop_wall")
    # The other side panel is torn: only its lower corner is left
    m.prism([(-1.75, 1.08), (1.95, 1.08), (1.95, 4.4), (1.2, 3.1), (0.1, 2.9), (-0.9, 1.7), (-1.75, 1.9)], 4.85, 4.95, "stop_wall", axis="x")
    m.prism([(-2.75, 7.95), (2.6, 8.35), (2.6, 8.5), (-2.75, 8.1)], -5.3, 5.3, "stop_roof", axis="x")
    m.box((0, 7.98, -2.86), (4.9, 0.8, 0.12), "stop_name", chamfer=0.02)
    m.box((0.6, 7.86, 0.7), (3.2, 0.2, 0.55), "stop_lamp", chamfer=0.04)
    for x in (-3.6, 0.0, 3.6):
        m.box((x, 1.0, 1.3), (0.16, 1.6, 1.1), "stop_frame", chamfer=0.02)
    for z in (0.86, 1.28, 1.7):  # the middle one is broken off
        if z == 1.28:
            m.box((-2.9, 1.86, z), (2.6, 0.1, 0.36), "stop_wood")
            with m.at(1.9, 0.62, 0.75, rz=17, ry=24):
                m.box((0, 0, 0), (4.4, 0.1, 0.36), "stop_wood")
        else:
            m.box((0, 1.86, z), (8.2, 0.1, 0.36), "stop_wood")
    screws(d, [(x, y, 2.03) for x in (-4.6, 4.6) for y in (1.4, 4.0, 6.9)], r=0.06, mat="stop_frame")
    stop = Piece("BusShelter", m, d)

    m = Mesh()
    m.cylinder((0, 0, 0), (0, 7.9, 0), 0.09, "stop_frame", n=7)
    m.tube([(0, 7.2, -0.06), (0, 7.2, 0.06)], 0.75, "stop_disc", n=18)
    m.lathe([(0.4, -0.1), (0.34, 0.12), (0.09, 0.16)], "stop_slab", n=9)
    flag = Piece("BusSign", m)

    # ------------------------- poles
    def grain(g):
        n = g.noise(1.2, at=g.vector(g.x * 8.0, g.y * 0.35, g.z * 8.0), detail=8, rough=0.7)
        return g.mix(rgb(46, 38, 32), rgb(112, 98, 82), n), n

    surface("pole_wood", rgb(80, 68, 56), rough=0.95, wear=0, grime=0.4, runs=0.5, dust=0.2, splash=(0, 3), scratches=0, seed=1021, pattern=grain, pattern_depth=0.09)
    surface("pole_steel", rgb(110, 112, 110), rough=0.5, metal=0.6, wear=0.1, rust=0.8, runs=0.7, grime=0.5, seed=1022)
    surface("pole_glass", rgb(66, 104, 98), rough=0.15, wear=0, grime=0.4, seed=1023)
    surface("wire", rgb(24, 24, 25), rough=0.7, wear=0, grime=0.2, dust=0.2, seed=1024)
    m = Mesh()
    m.tube([(0, -0.3, 0), (0.05, 9, 0.02), (0.0, 25, 0)], [0.52, 0.45, 0.33], "pole_wood", n=9)
    for y in (22.6, 20.2):
        m.box((0, y, -0.42), (6.2 if y > 21 else 4.6, 0.44, 0.36), "pole_wood", chamfer=0.03)
        for s in (-1, 1):
            m.tube([(s * 1.5, y - 0.2, -0.42), (s * 0.2, y - 1.5, -0.36)], 0.06, "pole_steel", n=4)
    for x in (-2.8, -1.4, 1.4, 2.8):
        m.lathe([(0.05, 0), (0.05, 0.16), (0.17, 0.18), (0.13, 0.34), (0.16, 0.36), (0.08, 0.52)], "pole_glass", c=(x, 22.82, -0.42), n=7)
    for x in (-2.0, 2.0):
        m.lathe([(0.05, 0), (0.05, 0.16), (0.17, 0.18), (0.13, 0.34), (0.08, 0.46)], "pole_glass", c=(x, 20.42, -0.42), n=7)
    m.lathe([(0.6, 0), (0.64, 0.1), (0.64, 2.0), (0.66, 2.1), (0.5, 2.3)], "pole_steel", c=(0.0, 15.6, -1.05), n=10)
    for y in (16.0, 17.2):
        m.box((0, y, -0.45), (0.3, 0.14, 0.5), "pole_steel")
    m.box((0, 7.0, -0.5), (0.9, 0.6, 0.04), "pole_steel")
    pole = Piece("PowerPole", m, density=0.6)

    def hanging(points, r=0.05):
        w = Mesh()
        w.tube(curve(points, steps=5), r, "wire", n=3)
        return w

    # Between two poles 38 studs apart: four wires. The origin is on the ground, in the middle
    w = Mesh()
    r = random.Random(7)
    for x, y in ((-2.8, 23.3), (-1.4, 23.3), (1.4, 23.3), (2.8, 23.3), (-2.0, 20.8)):
        sag = r.uniform(1.5, 2.7)
        steps = 10
        line = [(-19 + 38 * i / steps, y - sag * (1 - (2 * i / steps - 1) ** 2), x) for i in range(steps + 1)]
        w.tube(line, 0.045, "wire", n=3)
    lines = Piece("PowerLines", w, density=0.12, cut=False)
    # Torn from the last pole: hangs down and lies in the grass
    w = hanging([(0, 23.3, 0), (0.7, 17, 0.4), (1.1, 10, 0.2), (1.6, 4, -0.2), (2.4, 0.5, -0.3), (4.4, 0.12, 0.6), (6.6, 0.1, -0.5), (8.4, 0.12, 0.4)])
    for points in (
        [(0, 20.8, 1.2), (-0.5, 15, 1.5), (-0.4, 9.6, 1.2)],
        [(0, 23.3, -1.4), (0.5, 18, -1.8), (1.0, 13.4, -1.4), (0.8, 12.6, -1.2)],
    ):
        w.tube(curve(points, steps=4), 0.05, "wire", n=3)
    torn = Piece("TornWire", w, density=0.15, cut=False)
    return [Prop("BusShelter", stop), Prop("BusSign", flag), Prop("PowerPole", pole), Prop("PowerLines", lines), Prop("TornWire", torn)]


# ------------------------------------------------- the last bus, sixty steps from its stop


def bus():
    side = Card(12.0, 0.9, (0, 0, 0, 0), 120)
    side.text(6.0, 0.48, "HOLLOW COUNTY TRANSIT", 0.7, (206, 198, 172, 235), "Anton-Regular", fit=8.4)
    where = Card(4.6, 0.86, (17, 17, 17, 255), 200)
    where.text(0.55, 0.46, "9", 0.7, (214, 190, 110, 255), "Anton-Regular")
    where.text(2.65, 0.46, "HOLLOW CREEK", 0.6, (214, 190, 110, 255), "Anton-Regular", fit=3.2)
    plate = Card(1.3, 0.42, (206, 198, 172, 255), 220)
    plate.text(0.65, 0.23, "HC 009", 0.32, INK, "Anton-Regular", fit=1.0)

    def livery(g):
        low = g.smooth(g.y, 3.42, 3.44)
        band = low * (1.0 - g.smooth(g.y, 4.16, 4.18))
        c = g.mix(rgb(44, 84, 66), rgb(196, 186, 158), low)
        return g.mix(c, rgb(150, 54, 40), band), None

    words = [dict(image=side.finish("side"), at=(s * 4.0, 2.5, 0), size=(12.0, 0.9, 0.4), facing=f) for s, f in ((1, "+x"), (-1, "-x"))]
    surface("coach", rgb(196, 186, 158), rough=0.45, wear=0.3, rust=0.62, runs=0.9, grime=0.7, splash=(0.6, 2.6), dust=0.9, dust_colour=rgb(62, 70, 44), scratches=0.4, seed=1041, pattern=livery, pictures=words)
    surface("coach_glass", rgb(20, 24, 26), rough=0.16, wear=0, grime=0.95, grime_colour=rgb(98, 92, 76), runs=0.95, dust=0, scratches=0.2, grain=0.001, edge=0.02, seed=1042)
    surface("coach_hole", rgb(5, 5, 6), rough=0.95, wear=0, grime=0, runs=0, dust=0, scratches=0, seed=1043)
    surface("coach_shard", rgb(46, 54, 54), rough=0.12, wear=0, grime=0.3, runs=0, seed=1044)
    surface("coach_rubber", rgb(26, 26, 27), rough=0.85, wear=0, grime=0.5, dust=0.5, seed=1045)
    surface("coach_steel", rgb(136, 138, 134), rough=0.4, metal=0.7, wear=0.1, rust=0.6, runs=0.5, grime=0.6, seed=1046)
    surface("coach_lamp", rgb(150, 144, 122), rough=0.35, wear=0, grime=0.7, runs=0.4, seed=1047)
    surface("coach_red", rgb(96, 26, 22), rough=0.35, wear=0, grime=0.6, runs=0.4, seed=1048)
    surface("coach_blind", rgb(17, 17, 17), rough=0.3, wear=0, grime=0.4, runs=0.5, seed=1049, pictures=[
        dict(image=where.finish("where"), at=(0, 8.25, s * 15.05), size=(4.6, 0.86, 0.6), facing=f) for s, f in ((-1, "-z"), (1, "+z"))]
        + [dict(image=where.finish("where_side"), at=(-4.05, 7.95, 8.2), size=(3.2, 0.6, 0.6), facing="-x")])
    surface("coach_plate", rgb(206, 198, 172), rough=0.5, wear=0.1, rust=0.3, grime=0.5, seed=1050, pictures=[dict(image=plate.finish("plate"), at=(0, 1.75, s * 15.2), size=(1.3, 0.42, 0.6), facing=f) for s, f in ((-1, "-z"), (1, "+z"))])

    m, d = Mesh(), Mesh()
    half = [(3.7, 1.0), (4.0, 1.35), (4.0, 7.7), (3.82, 8.35), (3.2, 8.85), (1.8, 9.12)]
    outline = [(x, y) for x, y in half] + [(-x, y) for x, y in reversed(half)]
    rings = []
    for z, wide, low, tall in ((-15.0, 0.93, 0.25, -0.18), (-14.5, 0.985, 0.05, -0.04), (-13.8, 1, 0, 0), (-5, 1, 0, 0), (5, 1, 0, 0), (13.9, 1, 0, 0), (14.6, 0.985, 0.05, -0.04), (15.0, 0.94, 0.2, -0.16)):
        rings.append([(x * wide, y + (low if y < 4 else tall), z) for x, y in outline][::-1])
    m.loft(rings, "coach")
    broken = {(-1, 1), (-1, 4), (1, 2)}
    dice = random.Random(9)
    for s in (-1, 1):
        for i in range(7):
            z = -9.6 + i * 3.55
            m.box((s * 4.0, 6.05, z), (0.12, 2.7, 3.2), "coach_rubber", chamfer=0.03)
            if (s, i) in broken:
                m.box((s * 4.03, 6.05, z), (0.1, 2.44, 2.94), "coach_hole")
                for _ in range(9):  # teeth of glass around the edge
                    a = dice.uniform(0, math.tau)
                    ez, ey = max(-1.47, min(1.47, math.cos(a) * 2.2)), max(-1.22, min(1.22, math.sin(a) * 1.9))
                    long = dice.uniform(0.2, 0.62)
                    tip = (ez * (1 - long / 1.6), ey * (1 - long / 1.4))
                    side_ = (-math.sin(a) * 0.22, math.cos(a) * 0.22)
                    points = [(ez + side_[0], ey + side_[1]), (ez - side_[0], ey - side_[1]), tip]
                    d.prism([(z + p, 6.05 + q) for p, q in points], s * 4.075, s * 4.095, "coach_shard", axis="x")
            else:
                m.box((s * 4.03, 6.05, z), (0.1, 2.44, 2.94), "coach_glass")
                d.box((s * 4.09, 6.75, z), (0.02, 0.07, 2.94), "coach_rubber")
        m.box((s * 4.02, 3.2, 0.6), (0.1, 0.12, 27.5), "coach_steel")
        for z in (-9.4, 8.6):  # arches, and tyres long flat
            m.prism([(z + math.cos(a) * 1.85, max(1.0, 1.2 + math.sin(a) * 1.75)) for a in [math.pi * k / 9 for k in range(10)]], s * 3.98, s * 4.05, "coach_hole", axis="x")
            m.tube([(s * 3.3, 1.18, z), (s * 4.0, 1.18, z)], 1.4, "coach_rubber", n=14)
            m.tube([(s * 3.9, 1.18, z), (s * 4.08, 1.18, z)], [0.86, 0.7], "coach_steel", n=12)
            m.box((s * 3.7, 0.12, z), (0.86, 0.26, 2.3), "coach_rubber", chamfer=0.08)
    m.box((-3.99, 6.0, -12.85), (0.14, 2.8, 2.0), "coach_glass", chamfer=0.02)
    m.box((3.99, 4.6, -12.6), (0.14, 6.3, 2.5), "coach_hole")  # the door is open
    for z, turn in ((-13.8, 62), (-11.4, -62)):
        with m.at(4.5, 4.6, z, ry=turn):
            m.box((0, 0, 0), (0.12, 6.1, 1.15), "coach_steel", chamfer=0.02)
            m.box((0.0, 0.6, 0), (0.14, 3.8, 0.85), "coach_glass")
    for x in (-1.86, 1.86):
        m.box((x, 5.75, -14.98), (3.5, 3.1, 0.12), "coach_rubber", chamfer=0.03)
        m.box((x, 5.75, -15.02), (3.26, 2.86, 0.1), "coach_glass")
    m.box((0, 5.95, 14.98), (5.6, 2.3, 0.12), "coach_rubber", chamfer=0.03)
    m.box((0, 5.95, 15.02), (5.36, 2.06, 0.1), "coach_glass")
    for s in (-1, 1):
        m.box((0, 8.25, s * 14.93), (4.8, 1.0, 0.2), "coach_blind", chamfer=0.03)
        m.box((0, 1.35, s * 15.1), (7.5, 0.75, 0.4), "coach_steel", chamfer=0.1)
        m.box((0, 1.75, s * 15.3), (1.34, 0.46, 0.05), "coach_plate")
        for x in (-2.9, 2.9):
            m.tube([(x, 2.75, s * 14.9), (x, 2.75, s * 15.08)], 0.42 if s < 0 else 0.3, "coach_lamp" if s < 0 else "coach_red", n=12)
    m.box((-4.0, 7.95, 8.2), (0.14, 0.72, 3.3), "coach_blind", chamfer=0.02)
    for y in (2.1, 2.5, 2.9, 3.3):
        m.box((0, y, -15.02), (3.9, 0.16, 0.1), "coach_steel")
        m.box((0, y + 0.1, 15.0), (3.2, 0.14, 0.08), "coach_steel")
    for z in (-8, 1, 10):
        m.box((0, 9.2, z), (1.8, 0.3, 1.8), "coach_steel", chamfer=0.08)
    m.tube([(-3.7, 7.4, -14.8), (-4.7, 7.3, -15.5), (-4.75, 6.6, -15.5)], 0.05, "coach_steel", n=4)
    m.box((-4.75, 6.2, -15.5), (0.5, 0.95, 0.1), "coach_steel", chamfer=0.03)
    whole = Piece("LastBus", m, d, reach=0.05, density=0.5)
    return [Prop("LastBus", whole)]


# ------------------------------------------------- what grows where nobody walks


def growth():
    def leafy(a, b, scale):
        return lambda g: (g.mix(a, b, g.clamp(g.noise(scale, detail=4))), None)

    plain = dict(rough=0.9, wear=0, grime=0, runs=0, dust=0, scratches=0, grain=0.001)
    surface("blade", rgb(72, 86, 44), seed=1061, pattern=leafy(rgb(38, 50, 26), rgb(98, 108, 58), 1.4), **plain)
    surface("leaf", rgb(60, 78, 42), seed=1062, pattern=leafy(rgb(34, 48, 28), rgb(82, 96, 52), 1.8), **plain)
    surface("straw", rgb(140, 122, 82), seed=1063, pattern=leafy(rgb(88, 74, 48), rgb(158, 140, 98), 1.4), **plain)
    surface("dead", rgb(82, 62, 44), seed=1064, pattern=leafy(rgb(48, 36, 27), rgb(112, 82, 54), 2.0), **plain)
    surface("ivy", rgb(44, 58, 36), seed=1065, pattern=leafy(rgb(26, 36, 24), rgb(66, 80, 46), 1.1), **plain)
    surface("vine", rgb(62, 50, 40), seed=1066, **{**plain, "grime": 0.3})
    dice = random.Random(31)

    def blade(d, x, root, tall, lean, wide, mat, y):
        """One leaf of grass on the card: roots at +Z, tips at -Z."""
        points, n = [], 4
        for k in range(n + 1):
            t = k / n
            points.append((x + lean * t * t, root - tall * t * (1 - 0.12 * abs(lean) * t), wide * (1 - t) ** 0.7))
        for (x0, z0, w0), (x1, z1, w1) in zip(points, points[1:]):
            d.add([(x0 - w0, y, z0), (x0 + w0, y, z0), (x1 + w1, y, z1), (x1 - w1, y, z1)], [(0, 1, 2, 3)], mat, is_open=True)

    def oval(d, x, z, turn, long, wide, mat, y):
        """One broad leaf."""
        c, s = math.cos(turn), math.sin(turn)
        points = [(0, 0), (0.3, 0.5), (0.65, 0.42), (1, 0), (0.65, -0.42), (0.3, -0.5)]
        verts = [(x + c * p * long - s * q * wide, y, z + s * p * long + c * q * wide) for p, q in points]
        d.add(verts, [(0, 1, 2, 3, 4, 5)], mat, is_open=True)

    def card(name, w, h, fill, curl=0.35, density=1.0):
        d = Mesh()
        fill(d)
        m = Mesh()
        m.add([(x * w / 2, 0, z * h / 2) for z in (-1, 0, 1) for x in (-1, 1)], [(0, 2, 3, 1), (2, 4, 5, 3)], "blade", is_open=True)
        bend = lambda v: (v[0], v[1] + ((h / 2 - v[2]) / h) ** 2 * curl, v[2])
        return Piece(name, m, d, reach=0.2, card=True, density=density, bend=bend)

    def grass(mat, other, w, h, count, stalks):
        def fill(d):
            for i in range(count):
                x = max(-w * 0.36, min(w * 0.36, dice.gauss(0, w * 0.12)))
                tall = h * dice.uniform(0.18, 0.93) * (1 - 0.6 * abs(x) / (w / 2))
                lean = max(-w * 0.48 - x, min(w * 0.48 - x, x * 1.5 + dice.uniform(-0.6, 0.6)))
                blade(d, x, h / 2, tall, lean, dice.uniform(0.022, 0.045), other if dice.random() < 0.22 else mat, dice.uniform(-0.06, 0.06))
            for i in range(stalks):  # tall ones with seeds
                x, tall, lean = dice.uniform(-0.25, 0.25) * w, h * dice.uniform(0.8, 0.96), dice.uniform(-0.3, 0.3)
                blade(d, x, h / 2, tall, lean, 0.022, "straw", 0.08)
                for k in range(16):
                    t = 1 - k * 0.018
                    sx, sz = x + lean * t * t, h / 2 - tall * t * (1 - 0.12 * abs(lean) * t)
                    side = 1 if k % 2 else -1
                    oval(d, sx, sz, -math.pi / 2 + side * 0.6, 0.13, 0.05, "dead", 0.09)
        return fill

    def broad(d):
        for i in range(17):  # dock: a rosette of long leaves
            turn = -math.pi / 2 + dice.uniform(-1.15, 1.15)
            long = dice.uniform(0.7, 1.25)
            mat = "dead" if dice.random() < 0.3 else "leaf"
            oval(d, dice.uniform(-0.12, 0.12), 0.95, turn, long, 0.34, mat, 0.02 * i / 17)
        blade(d, 0.05, 1.0, 1.8, 0.12, 0.03, "dead", 0.08)
        for k in range(60):
            t = dice.uniform(0.45, 0.99)
            oval(d, 0.05 + 0.12 * t * t, 1.0 - 1.8 * t, dice.uniform(0, math.tau), 0.1, 0.07, "dead", 0.1)

    green = card("GrassCard", 2.4, 2.0, grass("blade", "straw", 2.4, 2.0, 80, 1))
    dock = card("DockCard", 2.2, 2.0, broad)
    dry = card("DryCard", 2.6, 3.0, grass("straw", "dead", 2.6, 3.0, 70, 3))

    def patch(name, cards, count, seed, spread, sizes):
        r = random.Random(seed)
        parts = []
        for i in range(count):
            piece, h = cards[i % len(cards)]
            a, far = i * 2.399 + r.uniform(-0.3, 0.3), spread * math.sqrt((i + 0.3) / count)
            s = r.uniform(*sizes)
            parts.append((piece, move(math.cos(a) * far, h / 2 * s - 0.06, math.sin(a) * far, ry=r.uniform(0, 360), s=s) @ move(rx=90)))
        return Prop(name, parts, round_from=(0, 0))

    # Creepers on a wall. The card stands against it, roots down; the wall is behind, at -Z
    def creeper(d):
        w, h = 7.0, 9.0
        r = random.Random(77)

        def grow(x, z, turn, long, thick, depth):
            points = [(x, 0.0, z)]
            steps = max(2, int(long / 0.3))
            for k in range(steps):
                turn += r.uniform(-0.42, 0.42) + (-math.pi / 2 - turn) * 0.05 + x * 0.03 * math.copysign(1, math.sin(turn))
                x, z = x + math.cos(turn) * 0.3, z + math.sin(turn) * 0.3
                if abs(x) > w / 2 - r.uniform(0.35, 0.9) or z < -h / 2 + 0.25:
                    break
                points.append((x, r.uniform(0, 0.03), z))
                share = 1 - (h / 2 - z) / h * 0.45
                if r.random() < 0.85 * share:
                    for _ in range(r.choice((2, 3, 4))):
                        size = r.uniform(0.1, 0.25)
                        mat = "dead" if r.random() < 0.2 else "ivy"
                        oval(d, x + r.uniform(-0.22, 0.22), z + r.uniform(-0.22, 0.22), r.uniform(0, math.tau), size, size * 0.95, mat, r.uniform(0.05, 0.12))
                if depth < 3 and r.random() < 0.24:
                    grow(x, z, turn + r.choice((-1, 1)) * r.uniform(0.5, 1.1), long * r.uniform(0.35, 0.6), thick * 0.6, depth + 1)
            if len(points) > 1:
                d.tube(points, [max(0.012, thick * (1 - 0.8 * k / len(points))) for k in range(len(points))], "vine", n=4)

        for x, long in ((-2.2, 7.0), (-1.1, 9.5), (-0.4, 8.0), (0.5, 9.0), (1.4, 6.0), (2.3, 4.5)):
            grow(x, h / 2 - 0.02, -math.pi / 2 + r.uniform(-0.25, 0.25), long, 0.07, 0)

    def climb(name, w, h, fill):
        d, m = Mesh(), Mesh()
        fill(d)
        m.add([(x * w / 2, 0, z * h / 2) for z in (-1, 1) for x in (-1, 1)], [(0, 2, 3, 1)], "blade", is_open=True)
        return Piece(name, m, d, reach=0.2, card=True, density=0.62, bend=lambda v: (v[0], v[1] + (0.12 if v[2] > 0 else 0.0), v[2]))

    wall = climb("CreeperCard", 7.0, 9.0, creeper)

    def litter(d):
        r = random.Random(5)
        for _ in range(520):
            a, far = r.uniform(0, math.tau), 2.7 * math.sqrt(r.random()) * r.uniform(0.6, 1)
            x, z = math.cos(a) * far, math.sin(a) * far
            if r.random() < 0.4:
                size = r.uniform(0.13, 0.24)
                oval(d, x, z, r.uniform(0, math.tau), size, size * 0.6, r.choice(("dead", "dead", "straw", "leaf")), r.uniform(0.02, 0.08))
            else:  # needles
                turn = r.uniform(0, math.tau)
                c, s = math.cos(turn) * 0.16, math.sin(turn) * 0.16
                d.add([(x - c - s * 0.05, 0.03, z - s + c * 0.05), (x - c + s * 0.05, 0.03, z - s - c * 0.05), (x + c, 0.03, z + s)], [(0, 1, 2)], r.choice(("dead", "straw")), is_open=True)

    ground = climb("LitterCard", 5.6, 5.6, litter)
    return [
        patch("Weeds", [(green, 2.0), (dock, 2.0), (green, 2.0)], 13, 3, 1.7, (0.45, 0.95)),
        patch("WeedsDry", [(dry, 3.0), (green, 2.0), (dry, 3.0)], 13, 8, 1.7, (0.5, 1.0)),
        Prop("Creeper", [(wall, move(0, 4.5, 0.1) @ move(rx=90))]),
        Prop("Litter", [(ground, move(0, 0.03, 0))]),
    ]


# ------------------------------------------------- stains, painted by numbers because they fade at the edges


def cloud(h, w, size, seed, rough=1.0):
    """Even noise from 0 to 1. size: how many of its biggest blotches fit across."""
    r = np.random.default_rng(seed)
    fy, fx = np.meshgrid(np.fft.fftfreq(h) * h, np.fft.rfftfreq(w) * w * h / w, indexing="ij")
    f = np.sqrt(fy**2 + fx**2)
    strength = np.where(f < size * 0.5, 0, 1.0 / np.maximum(f, 1e-6) ** (1 + rough))
    field = np.fft.irfft2(np.fft.rfft2(r.standard_normal((h, w))) * strength, (h, w))
    order = np.argsort(np.argsort(field, axis=None)).reshape(h, w)
    return order / (h * w - 1.0)


def step(x, low, high):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def grid(h, w):
    """x from -1 to 1 to the right, y from 0 at the top to 1 at the bottom."""
    return np.meshgrid(np.linspace(-1, 1, w), np.linspace(0, 1, h))


def tint(h, w, a, b, t):
    a, b = np.array(a) / 255, np.array(b) / 255
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def blurred(draw, h, w, softness, more=1):
    """A drawing in white on black, as numbers."""
    image = Image.new("L", (w * more, h * more), 0)
    draw(ImageDraw.Draw(image))
    image = image.resize((w, h), Image.LANCZOS)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(softness)), dtype=np.float64) / 255


def fade(x, y, edge=0.12):
    """Nothing at the borders, so that no stain ends in a straight line."""
    return step(1 - np.abs(x), 0, edge * 2) * step(y, 0, edge) * step(1 - y, 0, edge)


def runs(h, w):
    x, y = grid(h, w)
    r = np.random.default_rng(3)
    alpha = np.zeros((h, w))
    bend = (cloud(h, w, 3, 4) - 0.5) * 0.05
    for _ in range(34):
        at, wide, long, strong = r.uniform(-0.94, 0.94), r.uniform(0.008, 0.05), r.uniform(0.25, 0.97), r.uniform(0.25, 0.85)
        reach = np.exp(-(((x + bend - at) / wide) ** 2))
        alpha = np.maximum(alpha, reach * strong * (1 - step(y / long, 0.35, 1)))
    broad = (1 - step(y, 0.02, 0.42)) * (0.25 + 0.5 * cloud(h, w, 5, 6))
    alpha = np.maximum(alpha, broad) * (0.55 + 0.6 * cloud(h, w, 14, 8)) * step(1 - np.abs(x), 0, 0.16)
    return tint(h, w, (30, 27, 22), (58, 52, 40), cloud(h, w, 6, 9)), np.clip(alpha, 0, 0.72), 0.86, None


def mould(h, w):
    x, y = grid(h, w)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2) * 1.12 + (cloud(h, w, 3, 11) - 0.5) * 0.6
    body = 1 - step(far, 0.25, 0.92)
    dots = step(cloud(h, w, 26, 12, 0.5), 0.5, 0.78) * (1 - step(far, 0.55, 1.0))
    alpha = np.maximum(body * (0.2 + 0.5 * cloud(h, w, 9, 13)), dots * 0.62) * fade(x, y)
    return tint(h, w, (28, 32, 26), (70, 74, 56), cloud(h, w, 7, 14)), np.clip(alpha, 0, 0.75), 0.95, None


def grime(h, w):
    x, y = grid(h, w)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2) + (cloud(h, w, 3, 21) - 0.5) * 0.8
    alpha = (1 - step(far, 0.15, 0.95)) * (0.12 + 0.42 * cloud(h, w, 6, 22))
    streaks = step(cloud(h, w, 4, 23), 0.62, 0.9) * (1 - step(far, 0.5, 1.0)) * 0.22
    return tint(h, w, (34, 30, 25), (66, 58, 46), cloud(h, w, 8, 24)), np.clip(np.maximum(alpha, streaks) * fade(x, y), 0, 0.55), 0.8, None


def crack(h, w):
    more, dice = 2, random.Random(17)
    lines = []

    def walk(x, y, way, long, thick, depth):
        points, turn = [(x, y)], way
        while long > 0:
            part = dice.uniform(0.012, 0.035)
            turn += dice.uniform(-0.55, 0.55) + (way - turn) * 0.25
            x, y, long = x + math.cos(turn) * part, y + math.sin(turn) * part * (w / h), long - part
            points.append((x, y))
            if not (0.03 < x < 0.97 and 0.06 < y < 0.94):
                break
            if depth < 3 and dice.random() < 0.17:
                walk(x, y, way + dice.choice((-1, 1)) * dice.uniform(0.6, 1.2), min(long, 0.5) * dice.uniform(0.3, 0.7), thick * 0.6, depth + 1)
        lines.append((points, thick))

    walk(0.05, 0.52, 0.0, 1.0, 5.0, 0)
    walk(0.62, 0.14, 1.9, 0.3, 3.5, 1)

    def draw(size):
        def do(d):
            for points, thick in lines:
                n = len(points)
                for k, (a, b) in enumerate(zip(points, points[1:])):
                    width = max(1, round(thick * size * more * (1 - 0.6 * k / n) * w / 700))
                    d.line([a[0] * w * more, a[1] * h * more, b[0] * w * more, b[1] * h * more], fill=255, width=width)
        return do

    thin, wide = blurred(draw(1.0), h, w, 0.7, more), blurred(draw(5.0), h, w, w / 90, more)
    x, y = grid(h, w)
    alpha = np.maximum(thin * 0.95, wide * 0.42 * (0.4 + 0.9 * cloud(h, w, 12, 31))) * fade(x, y, 0.05)
    return tint(h, w, (30, 29, 28), (8, 8, 9), thin * 1.4), np.clip(alpha, 0, 0.95), 0.95, -thin


def dirt(h, w):
    """On a pane: thick in the corners, thin in the middle, so that one can still look out."""
    x, y = grid(h, w)
    edge = np.maximum(np.abs(x), np.abs(y * 2 - 1))
    corner = (np.abs(x) ** 3 + np.abs(y * 2 - 1) ** 3) ** (1 / 3) + (cloud(h, w, 4, 41) - 0.5) * 0.3
    film = 0.05 + 0.07 * cloud(h, w, 3, 42) + 0.42 * step(corner, 0.82, 1.18) + 0.16 * step(edge, 0.95, 1.0)
    low = 0.3 * step(y + (cloud(h, w, 5, 43) - 0.5) * 0.2, 0.86, 1.02)
    r = np.random.default_rng(44)
    dried = np.zeros((h, w))
    for _ in range(26):  # where rain ran through the dust and dried
        at, top, long = r.uniform(-0.95, 0.95), r.uniform(0, 0.5), r.uniform(0.2, 0.8)
        path = at + (cloud(h, 1, 6, int(r.integers(1, 9999)))[:, 0:1] - 0.5) * 0.05
        inside = step(y, top, top + 0.02) * (1 - step(y, top + long * 0.8, top + long))
        dried = np.maximum(dried, np.exp(-(((x - path) / 0.012) ** 2)) * inside * r.uniform(0.06, 0.2))
    return tint(h, w, (98, 92, 78), (136, 128, 108), cloud(h, w, 7, 45)), np.clip(film + low + dried, 0, 0.7), 0.9, None


def rust(h, w):
    x, y = grid(h, w)
    r = np.random.default_rng(51)
    alpha = np.zeros((h, w))
    bend = (cloud(h, w, 2, 52) - 0.5) * 0.14
    for _ in range(9):
        at, wide, long, strong = r.normal(0, 0.24), r.uniform(0.05, 0.14), r.uniform(0.35, 0.98), r.uniform(0.4, 0.9)
        alpha = np.maximum(alpha, np.exp(-(((x + bend * y - at) / wide) ** 2)) * strong * (1 - step(y / long, 0.3, 1)))
    alpha *= (0.5 + 0.7 * cloud(h, w, 9, 53)) * step(1 - np.abs(x), 0, 0.2) * step(y, 0, 0.02)
    return tint(h, w, (70, 36, 20), (146, 80, 36), cloud(h, w, 6, 54)), np.clip(alpha, 0, 0.8), 0.9, None


def puddle(h, w):
    x, y = grid(h, w)
    far = np.sqrt(x**2 + (y * 2 - 1) ** 2)
    turn = np.arctan2(y * 2 - 1, x)
    edge = 0.72 + 0.1 * np.sin(turn * 2 + 1.1) + 0.07 * np.sin(turn * 3 - 0.6) + 0.045 * np.sin(turn * 5 + 2.0) + (cloud(h, w, 9, 61) - 0.5) * 0.07
    deep = 1 - step(far / edge, 0.8, 1.0)
    damp = 1 - step(far / edge, 0.98, 1.2)
    colour = tint(h, w, (30, 31, 33), (15, 17, 21), deep)
    return colour, np.clip(np.maximum(deep * 0.86, damp * 0.4), 0, 1), 0.75 - 0.71 * deep, None


def prints(h, w):
    """Two small hands that leaned on the glass from outside, and slid down."""
    more = 3

    def draw(d):
        k = w * more / 2.4
        for x, y, lean in ((0.78, 0.55, -0.16), (1.62, 0.62, 0.12)):
            def at(p, q):
                c, s = math.cos(lean), math.sin(lean)
                return (x + p * c - q * s) * k, (y + p * s + q * c) * k
            for p, q, r in ((0, 0.05, 0.135), (-0.06, 0.12, 0.1), (0.07, 0.13, 0.1)):
                a, b = at(p, q)
                d.ellipse([a - r * k, b - r * k, a + r * k, b + r * k], fill=205)
            side = 1 if x < 1.2 else -1
            for p, q, long, turn in ((-0.13, -0.08, 0.19, -0.2), (-0.045, -0.11, 0.24, -0.05), (0.045, -0.11, 0.23, 0.07), (0.125, -0.07, 0.18, 0.22), (side * 0.17, 0.08, 0.15, side * 0.95)):
                for step_ in range(9):
                    t = step_ / 8
                    a, b = at(p + math.sin(turn) * long * t, q - math.cos(turn) * long * t)
                    r = 0.04 * k
                    d.ellipse([a - r, b - r, a + r, b + r], fill=205)

    hands = blurred(draw, h, w, w / 260, more)
    down = np.zeros_like(hands)
    fall = int(h * 0.36)
    for i in range(1, fall):  # the smear below them
        down[i:] = np.maximum(down[i:], hands[: h - i] * (1 - i / fall) * 0.42)
    x, y = grid(h, w)
    alpha = np.maximum(hands, down) * (0.7 + 0.4 * cloud(h, w, 40, 71)) * fade(x, y, 0.06)
    return tint(h, w, (120, 114, 100), (164, 158, 142), cloud(h, w, 8, 72)), np.clip(alpha * 0.95, 0, 0.7), 0.7, None


def stains():
    def flat(name, w, h, paint, floor=False, density=1.0, both=False):
        """A sheet that stands out in the middle by a hair, so that it has a size in every direction."""
        out = 0.02
        spots = [(x * w / 2, y * h / 2, out if x == 0 else 0) for y in (1, -1) for x in (-1, 0, 1)]
        verts = [(x, z, -y) for x, y, z in spots] if floor else spots
        m = Mesh()
        m.add(verts, [(0, 3, 4, 1), (1, 4, 5, 2)], "stain", is_open=True)
        return Prop(name, Piece(name, m, card=both, density=density, paint=(w, h, floor, paint)))

    surface("stain", rgb(40, 36, 30))
    return [
        flat("StainRuns", 8.0, 6.0, runs, density=0.8),
        flat("StainMould", 5.0, 5.0, mould, density=0.8),
        flat("StainFloor", 6.0, 6.0, grime, floor=True, density=0.6),
        flat("Crack", 12.0, 5.0, crack, floor=True, density=0.9),
        flat("WindowDirt", 4.7, 6.7, dirt, both=True, density=0.8),
        flat("RustRun", 1.6, 4.0, rust, density=1.3),
        flat("Puddle", 1.0, 1.0, puddle, floor=True, density=5.0),
        flat("HandPrints", 2.4, 1.6, prints, both=True, density=2.6),
    ]


# ------------------------------------------------- whoever waits over there, and a chair


def shapes():
    surface("dark", rgb(10, 11, 13), rough=1.0, wear=0, grime=0, runs=0, dust=0, scratches=0, seed=1081)

    def person(name, tall, skirt, hat, wide):
        """Feet at the origin. Only the outline is ever seen, so it is all in the outline."""
        m = Mesh()
        k = tall / 5.7
        w = wide
        for s in (-1, 1):
            m.tube([(s * 0.3 * w, 0.0, 0.0), (s * 0.3 * w, 0.22 * k, 0.0), (s * 0.27 * w, 2.0 * k, 0.02), (s * 0.24 * w, 2.9 * k, 0)], [0.19 * k, 0.16 * k, 0.2 * k, 0.26 * k], "dark", n=7)
            m.box((s * 0.3 * w, 0.1 * k, -0.14 * k), (0.3 * k, 0.2 * k, 0.72 * k), "dark", chamfer=0.05 * k)
            arm = [(0.3, 4.7, 0.0, 0.1), (0.52, 4.6, 0.0, 0.2), (0.66, 4.3, 0.01, 0.2), (0.74, 3.7, 0.04, 0.17), (0.77, 3.15, 0.03, 0.15), (0.75, 2.6, -0.04, 0.14), (0.73, 2.45, -0.06, 0.09), (0.73, 2.2, -0.08, 0.1), (0.71, 1.98, -0.08, 0.04)]
            m.tube([(s * x * w, y * k, z) for x, y, z, _ in arm], [r * k for *_, r in arm], "dark", n=8)
        hem = {"coat": (1.75, 0.62, 0.36), "dress": (1.5, 0.86, 0.6), "jacket": (2.35, 0.52, 0.32)}[skirt]
        m.loft([
            ring(hem[1] * w, hem[2] * k, hem[0] * k),
            ring(0.52 * w, 0.33 * k, 3.2 * k),
            ring(0.6 * w, 0.36 * k, 4.1 * k),
            ring(0.62 * w, 0.32 * k, 4.5 * k),
            ring(0.4 * w, 0.24 * k, 4.8 * k),
            ring(0.17 * k, 0.17 * k, 4.95 * k),
        ], "dark")
        big = 1.0 if tall > 5 else 1.22  # children have bigger heads
        neck = 4.9 * k
        head = lambda r, y: (r * k * big, neck + y * k * big)
        m.lathe([head(0.15, -0.06), head(0.17, 0.1), head(0.29, 0.26), head(0.33, 0.5), head(0.29, 0.72), head(0.14, 0.84), head(0.01, 0.86)], "dark", n=10)
        if hat == "hat":
            m.lathe([head(0.52, 0.56), head(0.53, 0.6), head(0.35, 0.65), head(0.31, 0.92), head(0.18, 0.96)], "dark", n=12)
        elif hat == "bob":
            m.lathe([head(0.36, 0.08), head(0.43, 0.22), head(0.42, 0.6), head(0.3, 0.86), head(0.05, 0.92)], "dark", n=10)
        elif hat == "cap":
            m.lathe([head(0.36, 0.56), head(0.34, 0.76), head(0.12, 0.9)], "dark", n=10)
            m.box((0, neck + 0.58 * k * big, -0.42 * k), (0.5 * k, 0.06 * k, 0.5 * k), "dark")
        elif hat == "tails":
            for s in (-1, 1):
                m.tube([(s * 0.3 * k, neck + 0.6 * k, 0.05), (s * 0.5 * k, neck + 0.45 * k, 0.08), (s * 0.52 * k, neck + 0.02 * k, 0.08)], [0.1 * k, 0.15 * k, 0.05 * k], "dark", n=6)
        return Prop(name, Piece(name, m, density=0.2, cut=False))

    people = [
        person("ShapeMan", 5.55, "coat", "hat", 1.0),
        person("ShapeWoman", 5.2, "dress", "bob", 0.86),
        person("ShapeBoy", 3.75, "jacket", "cap", 0.72),
        person("ShapeGirl", 3.3, "dress", "tails", 0.66),
    ]

    # Somebody held the rear exit shut with it. It lies as it fell
    surface("seat", rgb(150, 74, 44), rough=0.45, wear=0.35, under=rgb(170, 120, 96), grime=0.7, dust=0.6, scratches=0.8, seed=1091, **SPLIT)
    surface("legs", rgb(132, 134, 132), rough=0.35, metal=0.8, wear=0, rust=0.6, grime=0.5, seed=1092)
    m = Mesh()
    pan = [(-0.95, -0.9), (0.95, -0.9), (1.0, 0.7), (0.8, 0.95), (-0.8, 0.95), (-1.0, 0.7)]
    m.prism([(x, -z) for x, z in pan][::-1], 1.72, 1.82, "seat", axis="y")
    m.loft([[(x * w, y, z), (x * w * 0.98, y, z + 0.09), (-x * w * 0.98, y, z + 0.09), (-x * w, y, z)] for x, w, y, z in ((0.9, 1.0, 1.95, 0.92), (0.98, 1.0, 2.7, 1.05), (0.98, 0.95, 3.5, 1.22), (0.98, 0.7, 3.72, 1.26))], "seat")
    for s in (-1, 1):
        m.tube([(s * 0.86, 0.02, -0.95), (s * 0.8, 1.7, -0.7)], 0.055, "legs", n=6)
        if s < 0:
            m.tube([(s * 0.86, 0.02, 1.1), (s * 0.78, 1.7, 0.72)], 0.055, "legs", n=6)
        else:  # this leg gave way
            m.tube([(s * 1.5, 0.75, 1.3), (s * 0.98, 1.05, 0.95), (s * 0.78, 1.7, 0.72)], 0.055, "legs", n=6)
        m.tube([(s * 0.78, 1.7, 0.72), (s * 0.74, 2.2, 1.02), (s * 0.72, 3.0, 1.18)], 0.055, "legs", n=6)
    chair = Piece("BrokenChair", m, density=0.7)
    # On its side
    return [*people, Prop("BrokenChair", [(chair, move(0, 0.98, 0, rz=90) @ move(0, -1.8, 0))])]


ATLASES = {
    "Shelter": dict(make=shelter, size=1024),
    "Bus": dict(make=bus, size=1024),
    "Growth": dict(make=growth, size=1024, cutout=True),
    "Stains": dict(make=stains, size=1024, cutout=True, paint=True),
    "Shapes": dict(make=shapes, size=512),
}
