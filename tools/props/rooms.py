"""Backroom, security room, doors, windows, lights and the lobby."""

import math
import random

import numpy as np
from PIL import Image, ImageFilter

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve, move, rounded
from shade import rgb, surface

WHITE, INK = (236, 230, 212, 255), (26, 25, 26, 255)
SPLIT = dict(under_metal=0)


# ---------------------------------------------------------------- generator


def generator():
    name = Card(2.6, 0.6, (0, 0, 0, 0), 200)
    name.rect(0, 0.08, 2.6, 0.44, fill=(26, 26, 28, 255))
    name.text(1.3, 0.31, "VOLT-MASTER 6500", 0.36, (232, 196, 62, 255), "Anton-Regular", fit=2.3)
    panel = Card(1.9, 1.3, (44, 46, 48, 255), 260)
    for i, (word, turn) in enumerate((("VOLTS", -40), ("FUEL", 55))):
        x = 0.4 + i * 0.62
        panel.circle(x, 0.36, 0.26, fill=(222, 218, 202, 255), outline=(20, 20, 20, 255), line=0.03)
        for a in range(-60, 61, 20):
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            panel.draw.line([((x + s * 0.17) * 260, (0.42 - c * 0.17) * 260), ((x + s * 0.21) * 260, (0.42 - c * 0.21) * 260)], fill=INK, width=4)
        s, c = math.sin(math.radians(turn)), math.cos(math.radians(turn))
        panel.draw.line([(x * 260, 0.42 * 260), ((x + s * 0.18) * 260, (0.42 - c * 0.18) * 260)], fill=(170, 34, 26, 255), width=6)
        panel.text(x, 0.52, word, 0.06, INK, "ArchivoBlack-Regular")
    panel.rect(1.4, 0.14, 0.4, 0.18, fill=(12, 12, 12, 255))
    panel.digits(1.45, 0.175, "0417", 0.1, (206, 60, 40, 255), (40, 16, 12, 255))
    panel.text(1.6, 0.39, "HOURS", 0.055, WHITE, "ArchivoBlack-Regular")
    for i, word in enumerate(("OFF", "RUN", "START")):
        panel.text(0.32 + i * 0.3, 0.84, word, 0.07, WHITE, "ArchivoBlack-Regular")
    for x in (1.3, 1.62):
        panel.circle(x, 0.94, 0.14, fill=(16, 16, 16, 255), outline=(120, 120, 118, 255), line=0.02)
        for dx, dy in ((-0.045, -0.03), (0.045, -0.03), (0, 0.05)):
            panel.rect(x + dx - 0.012, 0.94 + dy - 0.03, 0.024, 0.06, fill=(150, 130, 80, 255))
    panel.text(1.46, 1.17, "120 V  ·  20 A", 0.06, WHITE, "ArchivoBlack-Regular")
    warn = Card(1.0, 0.44, (226, 196, 52, 255), 220)
    warn.rect(0.02, 0.02, 0.96, 0.4, outline=INK, line=0.015)
    warn.text(0.5, 0.15, "DANGER", 0.19, INK, "Anton-Regular")
    warn.text(0.5, 0.32, "NEVER REFUEL WHILE RUNNING", 0.07, INK, "ArchivoBlack-Regular", fit=0.84)

    surface("gen_tank", rgb(176, 128, 34), rough=0.34, wear=0.5, rust=0.5, runs=0.45, grime=0.55, seed=101, pictures=[
        dict(image=name.finish("gen_name"), at=(0, 1.62, 1.66), size=(2.6, 0.6, 0.12)),
        dict(image=warn.finish("gen_warn"), at=(2.05, 1.6, 0.2), size=(1.0, 0.44, 0.12), facing="+x"),
    ])
    surface("gen_frame", rgb(38, 38, 40), rough=0.45, wear=0.55, rust=0.45, grime=0.5, seed=102)
    surface("gen_engine", rgb(92, 94, 96), rough=0.5, metal=0.7, wear=0.2, rust=0.35, grime=0.95, runs=0.5, grime_colour=rgb(22, 19, 16), seed=103)
    surface("gen_black", rgb(30, 30, 31), rough=0.6, wear=0.3, under=rgb(96, 96, 94), grime=0.4, dust=0.35, seed=104)
    surface("gen_hot", rgb(116, 92, 76), rough=0.6, metal=0.7, wear=0.2, rust=0.95, grime=0.6, seed=105)
    surface("gen_panel", rgb(44, 46, 48), rough=0.45, wear=0.2, grime=0.4, seed=106, pictures=[
        dict(image=panel.finish("gen_panel"), at=(1.2, 0.02, 1.98), size=(1.9, 1.3, 0.2)),
    ])
    surface("gen_wire", rgb(130, 36, 30), rough=0.5, wear=0, seed=107)

    m, d = Mesh(), Mesh()
    # Skid and roll cage
    for z in (-2.05, 2.05):
        m.box((0, -2.36, z), (4.96, 0.28, 0.4), "gen_frame", chamfer=0.04)
    for x in (-1.7, 0, 1.7):
        m.box((x, -2.28, 0), (0.3, 0.16, 3.8), "gen_frame")
    for x in (-2.36, 2.36):
        hoop = [(x, -2.3, -2.1), (x, 1.9, -2.1), (x, 2.28, -1.9), (x, 2.4, -1.5), (x, 2.4, 1.5), (x, 2.28, 1.9), (x, 1.9, 2.1), (x, -2.3, 2.1)]
        m.tube(hoop, 0.095, "gen_frame", n=8)
    for y, z in ((2.36, -1.72), (2.36, 1.72), (-0.9, -2.1)):
        m.cylinder((-2.36, y, z), (2.36, y, z), 0.085, "gen_frame", n=8)
    # Fuel tank
    m.box((0, 1.62, 0), (4.1, 1.05, 3.3), "gen_tank", chamfer=0.16)
    m.lathe([(0.36, 0), (0.36, 0.1), (0.3, 0.12), (0.3, 0.2), (0.12, 0.23)], "gen_black", c=(-1.1, 2.12, 0.3), n=14)
    m.box((0.6, 2.15, 0.3), (0.5, 0.05, 0.3), "gen_black")
    # Engine: crankcase, finned barrel, starter cover, air filter
    m.box((-1.15, -1.35, 0), (1.9, 1.5, 2.2), "gen_engine", chamfer=0.1)
    for i in range(6):
        m.box((-1.15, -0.48 + i * 0.2, -0.1), (1.7, 0.09, 1.9), "gen_engine")
    m.box((-1.15, 0.05, -0.1), (1.4, 1.2, 1.6), "gen_engine")
    with m.at(-1.15, -1.1, 1.1, rx=90):
        m.lathe([(0.98, 0), (0.98, 0.42), (0.86, 0.56), (0.3, 0.6)], "gen_black", n=22)
    for i in range(14):
        a = math.tau * i / 14
        with d.at(-1.15 + math.cos(a) * 0.62, -1.1 + math.sin(a) * 0.62, 1.68, rz=math.degrees(a)):
            d.box((0, 0, 0), (0.34, 0.07, 0.03), "gen_engine")
    d.cylinder((-1.15, -1.1, 1.68), (-1.15, -1.1, 1.715), 0.2, "gen_engine", n=18)
    m.tube(curve([(-0.55, -0.62, 1.62), (-0.42, -0.5, 1.78), (-0.3, -0.42, 1.84)], 2), 0.02, "gen_wire", n=5)
    m.box((-0.24, -0.4, 1.86), (0.34, 0.1, 0.1), "gen_black", chamfer=0.03)
    m.box((-1.75, 0.22, 1.12), (0.9, 0.7, 0.5), "gen_black", chamfer=0.08)
    # Silencer, with its guard, along the back
    m.cylinder((-1.9, 0.15, -1.45), (0.5, 0.15, -1.45), 0.48, "gen_hot", n=16)
    m.tube(curve([(0.45, 0.15, -1.45), (0.9, 0.15, -1.5), (1.15, 0.45, -1.75), (1.2, 0.8, -2.25)], 3), 0.13, "gen_hot", n=8)
    # Alternator
    with m.at(0, -1.15, 0, rz=-90):
        m.lathe([(0.95, -0.25), (1.0, -0.2), (1.0, 1.55), (0.9, 1.72), (0.62, 1.95)], "gen_engine", n=20)
    for i in range(18):
        a = math.tau * i / 18
        with d.at(0.7, -1.15 + math.sin(a) * 1.0, math.cos(a) * 1.0, rx=-math.degrees(a)):
            d.box((0, 0, 0), (1.35, 0.06, 0.05), "gen_engine")
    # Control panel
    m.box((1.2, 0.02, 1.78), (2.0, 1.42, 0.5), "gen_panel", chamfer=0.05)
    d.lathe([(0.1, 0), (0.1, 0.02)], "gen_black", c=(0.82, -0.36, 2.03), n=4)
    with m.at(0.82, -0.3, 2.03, rx=90):
        m.lathe([(0.13, 0), (0.11, 0.1)], "gen_black", n=10)
    m.box((0.82, -0.3, 2.14), (0.05, 0.22, 0.05), "gen_wire")
    screws(d, [(1.2 + x, 0.02 + y, 2.03) for x in (-0.9, 0.9) for y in (-0.62, 0.62)], mat="gen_engine")
    # Battery and its cables
    m.box((1.62, -1.86, 1.55), (1.1, 0.66, 0.7), "gen_black", chamfer=0.04)
    for x, name in ((1.3, "gen_wire"), (1.94, "gen_black")):
        m.cylinder((x, -1.54, 1.55), (x, -1.44, 1.55), 0.06, "gen_engine", n=8)
        m.tube(curve([(x, -1.46, 1.55), (x - 0.1, -1.1, 1.75), (x - 0.35, -0.75, 1.72)], 3), 0.035, name, n=5)
    return [Prop("Generator", Piece("Generator", m, d, reach=0.045))]


# ------------------------------------------------------------ security room


def camera_picture(kind, label):
    """A dim, noisy still from a security camera."""
    w, h = 300, 216
    c = Card(1.0, h / w, (52, 62, 56, 255), w)
    line, dark, light = (30, 38, 34, 255), (24, 30, 27, 255), (104, 120, 108, 255)
    H = h / w
    if kind == "aisle":
        c.poly([(0, H), (0.38, 0.3), (0.62, 0.3), (1, H)], (78, 90, 82, 255))
        c.poly([(0, 0.06), (0.36, 0.24), (0.36, 0.42), (0, H)], dark)
        c.poly([(1, 0.06), (0.64, 0.24), (0.64, 0.42), (1, H)], dark)
        for k in range(4):
            c.draw.line([(0, (0.16 + k * 0.13) * w), (0.36 * w, (0.27 + k * 0.045) * w)], fill=light, width=2)
            c.draw.line([(w, (0.16 + k * 0.13) * w), (0.64 * w, (0.27 + k * 0.045) * w)], fill=light, width=2)
    elif kind == "pumps":
        c.rect(0, 0, 1, 0.12, fill=light)
        c.rect(0, 0.46, 1, 0.3, fill=(70, 80, 74, 255))
        for x in (0.24, 0.62):
            c.rect(x, 0.26, 0.13, 0.3, fill=dark)
            c.rect(x + 0.02, 0.29, 0.09, 0.07, fill=light)
    elif kind == "door":
        c.rect(0, 0.56, 1, 0.2, fill=(74, 86, 78, 255))
        c.rect(0.36, 0.14, 0.28, 0.46, fill=dark)
        c.rect(0.38, 0.16, 0.24, 0.44, fill=(16, 20, 18, 255))
        c.circle(0.5, 0.245, 0.035, fill=(120, 134, 122, 255))
        c.poly([(0.44, 0.6), (0.45, 0.32), (0.55, 0.32), (0.56, 0.6)], (92, 106, 96, 255))
        c.circle(0.488, 0.242, 0.006, fill=(8, 10, 9, 255))
        c.circle(0.512, 0.242, 0.006, fill=(8, 10, 9, 255))
    else:
        c.rect(0, 0.5, 1, 0.26, fill=(74, 86, 78, 255))
        for x, y, s in ((0.1, 0.34, 0.2), (0.32, 0.38, 0.17), (0.14, 0.18, 0.16), (0.7, 0.3, 0.24)):
            c.rect(x, y, s, s, fill=dark, outline=light, line=0.004)
    rough = np.asarray(c.image.convert("RGB").filter(ImageFilter.GaussianBlur(1.6)), dtype=np.float32)
    dice = np.random.default_rng(len(label))
    rough += dice.normal(0, 9, (h, w, 1))
    rough *= np.where(np.arange(h) % 4 < 2, 0.82, 1.06)[:, None, None]
    y, x = np.mgrid[-1:1:h * 1j, -1:1:w * 1j]
    rough *= np.clip(1.15 - 0.55 * (x * x + y * y), 0.2, 1)[..., None]
    c.image = Image.fromarray(np.clip(rough, 0, 255).astype(np.uint8)).convert("RGBA")
    from PIL import ImageDraw

    c.draw = ImageDraw.Draw(c.image)
    c.text(0.07, 0.07, label, 0.075, (190, 214, 194, 255), "ArchivoBlack-Regular", "lm")
    c.text(0.93, H - 0.06, "03:33", 0.07, (190, 214, 194, 255), "ArchivoBlack-Regular", "rm")
    return c


def security():
    tape = Card(1.7, 0.3, (18, 18, 19, 255), 240)
    tape.rect(0.08, 0.05, 0.86, 0.12, fill=(8, 8, 8, 255), outline=(66, 66, 66, 255), line=0.008)
    tape.digits(1.12, 0.06, "0333", 0.1, (72, 206, 170, 255), (14, 34, 30, 255))
    for i in range(5):
        tape.rect(0.12 + i * 0.16, 0.21, 0.1, 0.04, fill=(70, 70, 70, 255))
    tape.text(1.35, 0.235, "VHS RECORDER", 0.05, (170, 170, 164, 255), "ArchivoBlack-Regular")
    board = Card(3.0, 0.9, (58, 60, 58, 255), 220)
    for r in range(3):
        for k in range(8):
            fill = ((150, 46, 36, 255), (176, 140, 52, 255), (190, 186, 170, 255), (190, 186, 170, 255))[(r * 5 + k * 3) % 4]
            board.rect(0.12 + k * 0.2, 0.12 + r * 0.24, 0.14, 0.14, fill=fill, r=0.02)
            board.text(0.19 + k * 0.2, 0.19 + r * 0.24, str(r * 8 + k + 1), 0.07, INK, "ArchivoBlack-Regular")
    board.text(2.35, 0.8, "PAN  /  TILT", 0.07, WHITE, "ArchivoBlack-Regular")
    board.circle(2.35, 0.42, 0.26, outline=(200, 196, 180, 255), line=0.012)
    note = Card(0.8, 1.05, (222, 214, 188, 255), 220)
    for i in range(12):
        note.rect(0.08, 0.14 + i * 0.075, 0.64, 0.008, fill=(120, 130, 150, 255))
    note.text(0.4, 0.42, "IF HE WAVES\nDO NOT\nWAVE BACK", 0.15, (30, 30, 60, 255), "PermanentMarker-Regular", fit=0.66, lines=1.2)

    surface("desk", rgb(84, 90, 88), rough=0.45, wear=0.42, rust=0.25, grime=0.5, runs=0.2, splash=(-1.5, 0.5), seed=111)
    surface("desk_top", rgb(74, 66, 56), rough=0.4, wear=0.32, under=rgb(140, 122, 98), scratches=0.8, dust=0.2, tone=0.2, seed=112, **SPLIT)
    surface("desk_dark", rgb(34, 35, 36), rough=0.5, wear=0.2, under=rgb(110, 110, 108), under_metal=0.6, seed=113, pictures=[
        dict(image=tape.finish("recorder"), at=(0, 0.16, 0.6), size=(1.7, 0.3, 0.05)),
    ])
    surface("handle", rgb(160, 160, 156), rough=0.3, metal=1, wear=0, grime=0.5, seed=114)
    surface("console", rgb(58, 60, 58), rough=0.5, wear=0.25, seed=115, pictures=[
        dict(image=board.finish("board"), at=(0, 0, 0.0), size=(3.0, 0.9, 9), facing="+y"),
    ])
    surface("note", rgb(222, 214, 188), rough=0.85, wear=0, grime=0.3, seed=116, pictures=[
        dict(image=note.finish("note"), at=(0, 0, 0), size=(0.8, 1.05, 9), facing="+y"),
    ])
    surface("mug", rgb(196, 186, 164), rough=0.25, wear=0.1, under=rgb(120, 100, 80), grime=0.5, seed=117, **SPLIT)
    surface("drink", rgb(36, 22, 14), rough=0.08, wear=0, seed=118)
    surface("tv", rgb(52, 51, 50), rough=0.5, wear=0.28, under=rgb(110, 106, 100), dust=0.6, grime=0.5, seed=119, **SPLIT)

    # Desk: a long top on three sets of drawers
    m, d = Mesh(), Mesh()
    m.box((0, 1.42, 0), (13.0, 0.16, 3.4), "desk_top", chamfer=0.03)
    m.box((0, 0.35, -1.5), (12.8, 1.9, 0.1), "desk")
    top = Piece("DeskTop", m, density=0.5)
    m = Mesh()
    m.box((0, -0.08, 0), (2.3, 2.84, 3.1), "desk", chamfer=0.03)
    for i, (y, h) in enumerate(((0.95, 0.62), (0.22, 0.72), (-0.78, 1.16))):
        m.box((0, y, 1.57), (2.12, h, 0.07), "desk", chamfer=0.02)
        m.tube([(-0.36, y + h * 0.22, 1.6), (-0.34, y + h * 0.22, 1.7), (0.34, y + h * 0.22, 1.7), (0.36, y + h * 0.22, 1.6)], 0.028, "handle", n=6)
        d.cylinder((0.86, y + h * 0.22, 1.6), (0.86, y + h * 0.22, 1.615), 0.05, "handle", n=14)
    drawers = Piece("Drawers", m, d, reach=0.02)
    m, d = Mesh(), Mesh()
    m.prism([(0.45, 0), (0.45, 0.1), (-0.45, 0.32), (-0.45, 0)], -1.55, 1.55, "console", axis="x")
    m.tube([(0.85, 0.2, 0.02), (0.87, 0.52, 0.03)], 0.035, "handle", n=6)
    m.lathe([(0.03, 0), (0.075, 0.05), (0.07, 0.12), (0.02, 0.15)], "desk_dark", c=(0.87, 0.5, 0.03), n=8)
    console = Piece("Console", m, d, density=1.3)
    m = Mesh()
    m.box((0, 0.16, 0), (1.7, 0.32, 1.2), "desk_dark", chamfer=0.015)
    recorder = Piece("Recorder", m, density=1.3)
    m = Mesh()
    m.box((0, 0.012, 0), (0.8, 0.024, 1.05), "note")
    paper = Piece("Note", m, density=1.3)
    m = Mesh()
    m.lathe([(0.13, 0), (0.15, 0.02), (0.15, 0.34), (0.125, 0.34), (0.125, 0.27)], "mug", n=12)
    m.lathe([(0.12, 0.2), (0.12, 0.275)], "drink", n=12)
    m.tube(curve([(0.14, 0.28, 0), (0.25, 0.26, 0), (0.25, 0.12, 0), (0.14, 0.08, 0)], 2), 0.022, "mug", n=5)
    mug = Piece("Mug", m)
    # Desk top is 1.5 up from its middle
    desk = [(top, move())] + [(drawers, move(x, 0, 0)) for x in (-5.2, 0, 5.2)]
    desk += [
        (console, move(-0.3, 1.5, 1.0, ry=2)),
        (paper, move(2.3, 1.5, 0.95, ry=-14)),
        (paper, move(-3.1, 1.5, 0.85, ry=22)),
        (mug, move(3.2, 1.5, 0.7, ry=40)),
        (recorder, move(4.6, 1.5, 0.75, ry=-3)),
        (recorder, move(4.63, 1.82, 0.74, ry=-1)),
        (recorder, move(-4.9, 1.5, 0.8, ry=4)),
    ]

    # Four old television monitors in a steel frame
    shots = (("pumps", "CAM 1"), ("aisle", "CAM 2"), ("door", "CAM 3"), ("store", "CAM 4"))
    m, d = Mesh(), Mesh()
    m.recess((0, 0, 0.62), (1.84, 1.36), ((-0.14, 0.02), 1.3, 1.02), 0.07, "tv", floor="desk_dark")
    m.loft([[(x, y, z) for x, y in ring] for z, ring in (
        (0.62, rounded(1.84, 1.36, 0.02, 1)), (0.25, rounded(1.84, 1.36, 0.02, 1)), (-0.5, rounded(1.2, 0.9, 0.1, 1)), (-0.75, rounded(1.0, 0.72, 0.1, 1)),
    )][::-1], "tv", caps=False)
    m.add([(x, y, -0.75) for x, y in rounded(1.0, 0.72, 0.1, 1)], [list(range(8))[::-1]], "tv", is_open=True)
    for y in (0.42, 0.18):
        m.cylinder((0.74, y, 0.6), (0.74, y, 0.68), 0.07, "desk_dark", n=8)
    for i in range(6):
        d.box((0.74, -0.1 - i * 0.07, 0.62), (0.16, 0.025, 0.015), "desk_dark")
    tv = Piece("Television", m, d, reach=0.02, density=0.9)
    tubes = []
    for i, (kind, label) in enumerate(shots):
        picture = camera_picture(kind, label)
        surface(f"tube{i}", rgb(40, 48, 44), rough=0.08, wear=0, grime=0.35, runs=0, dust=0, scratches=0.12, grain=0, tone=0.03, seed=120 + i, pictures=[
            dict(image=picture.finish(f"tube{i}"), at=(0, 0, 0), size=(1.3, 1.02, 9)),
        ])
        m = Mesh()
        n = 4  # the glass bulges a little
        verts = [((x / n - 0.5) * 1.3, (y / n - 0.5) * 1.02, 0.05 * (1 - (x / n * 2 - 1) ** 2) * (1 - (y / n * 2 - 1) ** 2)) for y in range(n + 1) for x in range(n + 1)]
        m.add(verts, [(y * 5 + x, y * 5 + x + 1, y * 5 + x + 6, y * 5 + x + 5) for y in range(n) for x in range(n)], f"tube{i}", is_open=True)
        tubes.append(Piece(f"Tube{i}", m, cut=False, density=1.3))
    m = Mesh()
    for x in (-1.9, 1.9):
        for z in (-0.4, 0.5):
            m.box((x, -0.2, z), (0.07, 3.2, 0.07), "desk")
    for y in (-1.44, -0.02):
        m.box((0, y, 0.05), (3.86, 0.06, 1.0), "desk")
    frame = Piece("MonitorFrame", m, density=0.6)
    bank = [(frame, move())]
    for i, tube in enumerate(tubes):
        x, y = (i % 2 - 0.5) * 1.88, 0.7 - (i // 2) * 1.42
        bank += [(tv, move(x, y, 0.1)), (tube, move(x - 0.14, y + 0.02, 0.1 + 0.555))]
    return [Prop("SecurityDesk", desk), Prop("Monitors", bank)]


# ------------------------------------------------- doors, windows and lights


def openings():
    staff = Card(1.9, 0.6, (222, 214, 192, 255), 220)
    staff.rect(0.03, 0.03, 1.84, 0.54, outline=(140, 36, 30, 255), line=0.025)
    staff.text(0.95, 0.22, "EMPLOYEES ONLY", 0.25, (140, 36, 30, 255), "Anton-Regular", fit=1.6)
    staff.text(0.95, 0.45, "KNOCK. WAIT. KNOCK AGAIN.", 0.1, INK, "ArchivoBlack-Regular", fit=1.6)
    exit_ = Card(3.4, 1.0, (0, 0, 0, 0), 180)
    exit_.text(1.7, 0.32, "KEEP CLOSED", 0.5, (196, 176, 60, 235), "Anton-Regular", fit=3.0)
    exit_.text(1.7, 0.76, "AFTER 2 AM", 0.32, (196, 176, 60, 235), "Anton-Regular")
    hours = Card(1.3, 1.0, (0, 0, 0, 0), 200)
    hours.rect(0, 0, 1.3, 1.0, fill=(150, 40, 32, 255), r=0.05)
    hours.text(0.65, 0.28, "OPEN", 0.4, WHITE, "Anton-Regular", fit=1.0)
    hours.text(0.65, 0.68, "24 HRS", 0.34, (240, 200, 90, 255), "Anton-Regular", fit=1.0)

    surface("door", rgb(98, 108, 112), rough=0.42, wear=0.36, rust=0.25, runs=0.35, grime=0.45, splash=(-4.45, 1.4), seed=131, pictures=[
        dict(image=staff.finish("staff"), at=(-0.2, 1.4, side * 0.17), size=(1.9, 0.6, 0.05), facing=f, rough=0.5)
        for side, f in ((1, "+z"), (-1, "-z"))
    ])
    surface("door_steel", rgb(158, 158, 154), rough=0.34, metal=1, wear=0.1, grime=0.6, scratches=0.9, seed=132)
    surface("door_glass", rgb(20, 24, 26), rough=0.12, wear=0, grime=0.5, seed=133, pattern=lambda g: (
        g.mix(rgb(20, 24, 26), rgb(84, 88, 86), g.smooth(g.math("MAXIMUM", g.math("ABSOLUTE", g.fract((g.x + g.y) * 5.0) - 0.5), g.math("ABSOLUTE", g.fract((g.x - g.y) * 5.0) - 0.5)), 0.44, 0.48)), None))
    surface("rear_door", rgb(92, 82, 74), rough=0.55, wear=0.5, rust=0.68, runs=0.7, grime=0.6, splash=(-4.45, 2.4), seed=134, pictures=[
        dict(image=exit_.finish("exit_in"), at=(0.0, 1.9, 0.17), size=(3.4, 1.0, 0.05)),
        dict(image=exit_.finish("exit_out"), at=(0.0, 1.9, -0.17), size=(3.4, 1.0, 0.05), facing="-z"),
    ])
    surface("door_casing", rgb(74, 78, 78), rough=0.45, wear=0.4, rust=0.25, grime=0.5, splash=(-11.0, 1.5), seed=135)
    surface("alloy", rgb(128, 128, 124), rough=0.36, metal=0.85, wear=0.15, grime=0.6, runs=0.3, dust=0.3, seed=136, pictures=[
        dict(image=hours.finish("hours"), at=(-0.9, 1.7, 0.1), size=(1.3, 1.0, 0.12), rough=0.4, metal=0.0),
    ])
    surface("sticker", rgb(150, 40, 32), rough=0.4, wear=0.1, under=rgb(210, 204, 190), seed=137, pictures=[
        dict(image=hours.finish("hours2"), at=(-0.9, 1.7, 0.1), size=(1.3, 1.0, 0.5)),
    ], **SPLIT)
    surface("housing", rgb(168, 166, 156), rough=0.5, wear=0.2, rust=0.3, grime=0.5, dust=0.5, seed=138)

    def lever(m, y, z):
        side = math.copysign(1, z)
        m.box((2.12, y, z + side * 0.03), (0.3, 0.95, 0.06), "door_steel", chamfer=0.015)
        m.cylinder((2.12, y + 0.16, z), (2.12, y + 0.16, z + side * 0.24), 0.05, "door_steel", n=8)
        m.tube([(2.15, y + 0.16, z + side * 0.22), (1.62, y + 0.15, z + side * 0.24)], 0.048, "door_steel", n=8)

    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (4.9, 8.9, 0.32), "door", chamfer=0.02)
    for side in (1, -1):
        m.box((0, -3.92, side * 0.165), (4.6, 0.86, 0.03), "door_steel")
        lever(m, -0.55, side * 0.16)
        # A narrow window with wire in the glass
        m.box((1.35, 2.35, side * 0.165), (0.86, 2.3, 0.05), "door_steel", chamfer=0.015)
        m.box((1.35, 2.35, side * 0.175), (0.6, 2.04, 0.04), "door_glass")
        screws(d, [(x, y, side * 0.18) for x in (-2.15, 0, 2.15) for y in (-4.25, -3.6)], mat="door_steel")
    for y in (-3.2, 0, 3.2):
        m.cylinder((-2.46, y - 0.3, 0.17), (-2.46, y + 0.3, 0.17), 0.06, "door_steel", n=8)
    door = Piece("Door", m, d, reach=0.03)

    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (4.9, 8.9, 0.3), "rear_door", chamfer=0.02)
    for side in (1, -1):
        for x in (-2.3, 2.3):
            m.box((x, 0, side * 0.17), (0.22, 8.8, 0.05), "rear_door")
        for y in (-4.3, -1.7, 0.75, 4.3):
            m.box((0, y, side * 0.17), (4.4, 0.22, 0.05), "rear_door")
        d_side = [(x, y, side * 0.19) for x in (-2.3, 2.3) for y in (-3.4, -2.4, -0.8, 0.2, 1.6, 2.6, 3.6)]
        for x, y, z in d_side:
            d.cylinder((x, y, z), (x, y, z + side * 0.02), 0.045, "rear_door", n=10)
    # Push bar inside (+Z), handle and hasp outside
    m.box((0, -0.5, 0.36), (4.0, 0.22, 0.14), "door_steel", chamfer=0.03)
    for x in (-1.9, 1.9):
        m.box((x, -0.5, 0.25), (0.3, 0.42, 0.26), "door_casing", chamfer=0.03)
    m.tube(curve([(1.95, -1.1, -0.18), (1.95, -1.0, -0.42), (1.95, 0.1, -0.42), (1.95, 0.2, -0.18)], 2), 0.055, "door_steel", n=8)
    for y in (-3.2, 0, 3.2):
        m.cylinder((-2.46, y - 0.35, 0.17), (-2.46, y + 0.35, 0.17), 0.07, "door_casing", n=8)
    rear = Piece("RearDoor", m, d, reach=0.035)

    # Casing around a doorway 5 wide and 9 high, measured from the wall above it
    m = Mesh()
    for x in (-2.68, 2.68):
        m.box((x, -6.5, 0), (0.36, 9.0, 1.16), "door_casing", chamfer=0.03)
    m.box((0, -1.82, 0), (5.72, 0.36, 1.16), "door_casing", chamfer=0.03)
    casing = Piece("DoorCasing", m, density=0.5)

    # Sliding entrance door: only the metal; the glass stays as it is
    m = Mesh()
    for x in (-1.86, 1.86):
        m.box((x, 0, 0), (0.28, 9.3, 0.3), "alloy", chamfer=0.02)
    for y, h in ((4.48, 0.34), (-4.32, 0.66), (-0.6, 0.2)):
        m.box((0, y, 0), (3.5, h, 0.28), "alloy", chamfer=0.02)
    for side in (1, -1):
        m.tube([(-1.5, -0.2, side * 0.14), (-1.46, -0.2, side * 0.32), (1.46, -0.2, side * 0.32), (1.5, -0.2, side * 0.14)], 0.05, "alloy", n=8)
    m.box((-0.9, 1.7, 0.115), (1.3, 1.0, 0.02), "sticker")
    entrance = Piece("EntranceFrame", m, density=0.7)

    # One pane's worth of shop window frame, 5 wide and 7 high
    m = Mesh()
    for x in (-2.42, 2.42):
        m.box((x, 0, 0), (0.16, 7.0, 1.14), "alloy")
    for y in (-3.4, 3.4):
        m.box((0, y, 0), (4.7, 0.2, 1.14), "alloy")
    m.box((0, -3.52, 0.62), (5.0, 0.12, 0.5), "alloy")
    m.box((0, -3.52, -0.62), (5.0, 0.12, 0.5), "alloy")
    window = Piece("WindowFrame", m, density=0.6)

    # Around a strip light 6 long, 1.2 wide: the glowing part stays as it is
    m = Mesh()
    m.box((0, 0.13, 0), (6.3, 0.1, 1.6), "housing")
    for z in (-1, 1):
        m.prism([(z * 0.6, 0.1), (z * 0.78, -0.14), (z * 0.82, -0.14), (z * 0.82, 0.12), (z * 0.6, 0.12)], -3.15, 3.15, "housing", axis="x")
        m.box((z * 3.08, -0.01, 0), (0.14, 0.27, 1.6), "housing")
    m.box((0, -0.15, 0), (0.07, 0.03, 1.2), "housing")
    light = Piece("LightHousing", m, density=0.5)
    return [
        Prop("Door", door), Prop("RearDoor", rear), Prop("DoorCasing", casing),
        Prop("EntranceFrame", entrance), Prop("WindowFrame", window), Prop("LightHousing", light),
    ]


# -------------------------------------------------------------------- lobby


def lobby():
    face = Card(1.7, 1.7, (0, 0, 0, 0), 220)
    face.circle(0.85, 0.85, 0.84, fill=(224, 218, 198, 255), outline=INK, line=0.03)
    for i in range(60):
        a = math.tau * i / 60
        long = 0.1 if i % 5 == 0 else 0.045
        s, c = math.sin(a), math.cos(a)
        face.draw.line([((0.85 + s * 0.76) * 220, (0.85 - c * 0.76) * 220), ((0.85 + s * (0.76 - long)) * 220, (0.85 - c * (0.76 - long)) * 220)], fill=INK, width=6 if i % 5 == 0 else 3)
    for i in range(1, 13):
        a = math.tau * i / 12
        face.text(0.85 + math.sin(a) * 0.56, 0.86 - math.cos(a) * 0.56, str(i), 0.2, INK, "Anton-Regular")
    for turn, long, wide in ((106.5, 0.36, 12), (198, 0.58, 8)):
        s, c = math.sin(math.radians(turn)), math.cos(math.radians(turn))
        face.draw.line([((0.85 - s * 0.1) * 220, (0.85 + c * 0.1) * 220), ((0.85 + s * long) * 220, (0.85 - c * long) * 220)], fill=INK, width=wide)
    face.circle(0.85, 0.85, 0.05, fill=(150, 36, 30, 255))
    plate = Card(1.7, 0.7, (0, 0, 0, 0), 220)
    plate.text(0.85, 0.14, "INSERT CARD", 0.16, (224, 216, 194, 255), "Anton-Regular")
    plate.text(0.85, 0.6, "ON TIME, EVERY TIME", 0.09, (224, 216, 194, 255), "ArchivoBlack-Regular", fit=1.4)
    card = Card(0.42, 0.7, (222, 210, 172, 255), 240)
    card.rect(0, 0, 0.42, 0.12, fill=(120, 60, 46, 255))
    for i in range(8):
        card.rect(0.04, 0.18 + i * 0.06, 0.34, 0.006, fill=(90, 80, 70, 255))
    numbers = []
    for i, n in enumerate(("04", "17")):
        c = Card(0.4, 0.26, (30, 30, 30, 255), 240)
        c.text(0.2, 0.14, n, 0.2, WHITE, "Anton-Regular")
        numbers.append(c.finish(f"locker{i}"))
    x_mark = Card(1.1, 1.6, (0, 0, 0, 0), 160)
    for i in range(4):
        x_mark.draw.line([((0.2 + i * 0.16) * 160, 0.3 * 160), ((0.18 + i * 0.17) * 160, 0.95 * 160)], fill=(210, 208, 196, 150), width=4)
    x_mark.draw.line([(0.1 * 160, 0.85 * 160), (0.82 * 160, 0.4 * 160)], fill=(210, 208, 196, 150), width=4)

    surface("locker", rgb(74, 92, 98), rough=0.42, wear=0.45, rust=0.42, runs=0.35, grime=0.5, splash=(-4.0, 1.2), seed=141, pictures=[
        dict(image=numbers[0], at=(-0.75, 3.25, 1.25), size=(0.4, 0.26, 0.05)),
        dict(image=numbers[1], at=(0.75, 3.25, 1.25), size=(0.4, 0.26, 0.05)),
        dict(image=x_mark.finish("tally"), at=(0.75, 0.6, 1.25), size=(1.1, 1.6, 0.05)),
    ])
    surface("locker_dark", rgb(20, 21, 22), rough=0.8, wear=0, seed=142)
    surface("bench_wood", rgb(120, 92, 62), rough=0.38, wear=0.4, under=rgb(160, 136, 104), under_rough=0.8, scratches=0.8, grime=0.4, seed=143, pattern=lambda g: (
        g.mix(rgb(82, 60, 40), rgb(140, 110, 76), g.noise(1.5, at=g.vector(g.x * 9.0, g.y * 9.0, g.z * 0.6), detail=7, bend=0.8)), g.noise(1.5, at=g.vector(g.x * 9.0, g.y * 9.0, g.z * 0.6), detail=7, bend=0.8)), pattern_depth=0.012, **SPLIT)
    surface("bench_iron", rgb(48, 50, 52), rough=0.5, wear=0.5, rust=0.45, seed=144)
    surface("clock", rgb(70, 76, 74), rough=0.4, wear=0.4, rust=0.15, grime=0.45, seed=145, pictures=[
        dict(image=face.finish("clock"), at=(0, 0.72, 0.36), size=(1.7, 1.7, 0.2), rough=0.18),
        dict(image=plate.finish("plate"), at=(0, -0.92, 0.36), size=(1.7, 0.7, 0.1)),
    ])
    surface("card", rgb(222, 210, 172), rough=0.8, wear=0, grime=0.4, seed=146, pictures=[
        dict(image=card.finish("card"), at=(0, 0, 0), size=(0.42, 0.7, 9)),
    ])
    surface("table_top", rgb(160, 152, 134), rough=0.3, wear=0.25, under=rgb(110, 90, 70), scratches=0.7, grime=0.4, seed=147, pattern=lambda g: (
        g.mix(rgb(166, 158, 140), rgb(140, 128, 108), g.smooth(g.cells(9.0), 0.1, 0.3)), None), **SPLIT)
    surface("chrome", rgb(176, 176, 172), rough=0.24, metal=1, wear=0.05, rust=0.2, grime=0.6, seed=148)

    # Two tall doors in a steel cabinet, 3 wide, 8 high, 2.5 deep
    m, d = Mesh(), Mesh()
    m.box((0, 0.1, -0.05), (3.0, 7.8, 2.4), "locker", chamfer=0.02)
    m.box((0, -3.9, -0.1), (2.8, 0.2, 2.1), "locker_dark")
    for x in (-0.745, 0.745):
        m.box((x, 0.1, 1.19), (1.42, 7.56, 0.1), "locker", chamfer=0.025)
        handle = x + (0.5 if x < 0 else -0.5)
        m.box((handle, -0.2, 1.26), (0.2, 0.62, 0.06), "bench_iron", chamfer=0.015)
        m.box((handle, -0.12, 1.32), (0.07, 0.3, 0.09), "chrome")
        for i in range(6):
            for y in (2.7, -3.2):
                with d.at(x, y - i * 0.13 + 0.3, 1.245, rx=35):
                    d.box((0, 0, 0), (0.86, 0.075, 0.02), "locker")
                d.box((x, y - i * 0.13 + 0.25, 1.24), (0.84, 0.02, 0.012), "locker_dark")
    unit = Piece("Locker", m, d, reach=0.035)

    m, d = Mesh(), Mesh()
    for x in (-0.84, 0, 0.84):
        m.box((x, 0.18, 0), (0.78, 0.2, 11.0), "bench_wood", chamfer=0.035)
    legs = Mesh()
    legs.box((0, 0.05, 0), (2.3, 0.08, 0.34), "bench_iron")
    legs.tube(curve([(-1.05, -1.66, 0), (-0.95, -1.5, 0), (-0.6, -0.4, 0), (-0.55, 0.02, 0)], 3), 0.09, "bench_iron", n=8)
    legs.tube(curve([(1.05, -1.66, 0), (0.95, -1.5, 0), (0.6, -0.4, 0), (0.55, 0.02, 0)], 3), 0.09, "bench_iron", n=8)
    legs.box((0, -0.85, 0), (1.5, 0.1, 0.1), "bench_iron")
    seat, leg = Piece("BenchSeat", m, density=0.45), Piece("BenchLeg", legs, density=0.7)

    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (2.1, 3.5, 0.66), "clock", chamfer=0.09)
    with m.at(0, 0.72, 0.32, rx=90):
        m.lathe([(0.98, 0), (0.98, 0.06), (0.92, 0.09), (0.88, 0.09), (0.87, 0.04)], "chrome", n=28)
        m.lathe([(0.87, 0.03), (0.87, 0.05)], "clock", n=28)
    m.box((0, -0.62, 0.36), (1.3, 0.12, 0.1), "locker_dark", chamfer=0.02)
    m.box((0.12, -0.42, 0.42), (0.42, 0.6, 0.02), "card")
    # Racks of time cards either side
    for x in (-1.3, 1.3):
        m.box((x, 0, -0.18), (0.46, 3.3, 0.3), "bench_iron")
    body = Piece("TimeClock", m, d, density=1.0)
    m = Mesh()
    m.box((0, 0, 0), (0.42, 0.5, 0.02), "card")
    slip = Piece("TimeCard", m)
    m = Mesh()
    m.prism([(0, -0.1), (0.12, 0.04), (0.12, 0.1), (0, 0)], -0.22, 0.22, "clock", axis="x")
    pocket = Piece("CardPocket", m, density=0.7)
    clock = [(body, move())]
    dice = random.Random(9)
    for side in (-1.3, 1.3):
        for i in range(6):
            y = 1.28 - i * 0.5
            clock.append((pocket, move(side, y - 0.2, -0.03)))
            if dice.random() < 0.7:
                clock.append((slip, move(side, y + 0.02 + dice.uniform(-0.03, 0.05), 0.02, rx=-8, rz=dice.uniform(-3, 3))))

    m, d = Mesh(), Mesh()
    m.prism(rounded(5.0, 3.5, 0.45, 4), -0.04, 0.2, "table_top", axis="y")
    m.prism(rounded(5.04, 3.54, 0.46, 4), 0.0, 0.15, "chrome", axis="y")
    m.lathe([(1.15, -2.8), (1.15, -2.74), (0.3, -2.56), (0.16, -2.4), (0.16, -0.3), (0.55, -0.1), (0.55, -0.02)], "chrome", n=18)
    table = Piece("BreakTable", m, d, density=0.8)
    return [Prop("Locker", unit), Prop("Bench", [(seat, move())] + [(leg, move(z=z)) for z in (-4.4, 0, 4.4)]), Prop("TimeClock", clock), Prop("BreakTable", table)]


ATLASES = {
    "Generator": dict(make=generator, size=1024),
    "Security": dict(make=security, size=1024),
    "Openings": dict(make=openings, size=1024),
    "Lobby": dict(make=lobby, size=1024),
}
