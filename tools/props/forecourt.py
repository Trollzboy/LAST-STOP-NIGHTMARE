"""Fuel pump and the other things outside the store."""

import math

from art import Card
from bake import Piece, Prop
from kit import Mesh, curve, move, rounded
from shade import rgb, surface

RED, CREAM = rgb(134, 44, 36), rgb(198, 190, 168)
INK, PAPER, AMBER = (24, 24, 26, 255), (226, 216, 190, 255), (255, 176, 64, 255)


def screws(mesh, points, r=0.035, facing="z", mat="steel"):
    """Small domed screw heads."""
    for x, y, z in points:
        a, b = ((x, y, z - 0.02), (x, y, z + 0.018)) if facing == "z" else ((x - 0.02, y, z), (x + 0.018, y, z))
        mesh.cylinder(a, b, r, mat, r2=r * 0.7, n=10)


def pump():
    sign = Card(2.8, 0.86, (150, 40, 32, 255))
    sign.rect(0, 0.62, 2.8, 0.24, fill=PAPER)
    sign.text(1.4, 0.31, "LAST STOP", 0.52, PAPER, "Anton-Regular", fit=2.5)
    sign.text(1.4, 0.74, "FUEL  ·  FOOD  ·  24 / 7", 0.19, (120, 34, 28, 255))

    screen = Card(1.5, 1.3, (12, 16, 15, 255))
    for i, (label, value) in enumerate((("THIS SALE $", "00.00"), ("GALLONS", "0.000"))):
        y = 0.08 + i * 0.44
        screen.rect(0.06, y, 1.38, 0.38, fill=(74, 84, 66, 255), r=0.02)
        screen.text(0.12, y + 0.07, label, 0.09, (20, 26, 20, 255), "ArchivoBlack-Regular", "lm")
        screen.digits(0.62, y + 0.13, value, 0.2, (14, 18, 14, 255), (68, 77, 61, 255))
    screen.text(0.75, 1.1, "PAY INSIDE AFTER 10 PM", 0.13, (214, 150, 60, 255), fit=1.3)

    grades = Card(1.5, 0.62)
    for i, (n, word, fill) in enumerate(
        (("87", "REGULAR", (178, 52, 40, 255)), ("89", "PLUS", (190, 140, 44, 255)), ("93", "PREMIUM", (46, 82, 58, 255)))
    ):
        x = 0.03 + i * 0.5
        grades.rect(x, 0.02, 0.44, 0.58, fill=fill, r=0.03)
        grades.rect(x + 0.05, 0.2, 0.34, 0.24, fill=(236, 230, 212, 255), r=0.02)
        grades.text(x + 0.22, 0.325, n, 0.22, INK, "Anton-Regular")
        grades.text(x + 0.22, 0.11, word, 0.1, (244, 238, 222, 255), "ArchivoBlack-Regular", fit=0.38)
        grades.text(x + 0.22, 0.52, "PUSH", 0.08, (244, 238, 222, 255), "ArchivoBlack-Regular")

    warn = Card(0.9, 0.5, (222, 196, 60, 255))
    warn.rect(0.02, 0.02, 0.86, 0.46, outline=INK, line=0.015)
    warn.text(0.45, 0.13, "WARNING", 0.17, INK, "Anton-Regular")
    warn.text(0.45, 0.29, "NO SMOKING · STOP ENGINE", 0.075, INK, "ArchivoBlack-Regular", fit=0.78)
    warn.text(0.45, 0.39, "DO NOT LEAVE PUMP UNATTENDED", 0.075, INK, "ArchivoBlack-Regular", fit=0.78)

    number = Card(0.5, 0.5)
    number.circle(0.25, 0.25, 0.24, fill=PAPER, outline=INK, line=0.02)
    number.text(0.25, 0.26, "S", 0.34, INK, "Lobster-Regular")

    dirty = dict(splash=(-3.2, 1.5))
    surface("red", RED, rough=0.36, wear=0.42, rust=0.5, runs=0.4, seed=1, **dirty, pictures=[
        dict(image=warn.finish("warn"), at=(-0.62, -1.05, 0.86), size=(0.9, 0.5), rough=0.5),
    ])
    surface("cream", CREAM, rough=0.4, wear=0.32, rust=0.3, runs=0.5, seed=2, **dirty)
    surface("steel", rgb(150, 150, 148), rough=0.34, metal=1.0, wear=0.1, grime=0.5, seed=3)
    surface("dark", rgb(38, 38, 40), rough=0.55, wear=0.16, under=rgb(92, 92, 92), under_metal=0.6, seed=4, pictures=[
        dict(image=grades.finish("grades"), at=(-0.33, -0.12, 0.86), size=(1.5, 0.62), rough=0.4),
    ])
    surface("base", rgb(58, 58, 60), rough=0.6, wear=0.4, rust=0.5, grime=0.7, seed=5, **dirty)
    surface("screen", rgb(12, 14, 14), rough=0.1, wear=0, grime=0.5, runs=0.12, scratches=0.35, grain=0, seed=6, pictures=[
        dict(image=screen.finish("screen"), at=(-0.33, 1.05, 0.8), size=(1.5, 1.3, 0.3)),
    ])
    surface("sign", rgb(150, 40, 32), rough=0.3, wear=0.12, under=rgb(180, 170, 150), under_metal=0, grime=0.5, runs=0.45, seed=7, pictures=[
        dict(image=sign.finish("sign"), at=(0, 2.66, 0.98), size=(2.8, 0.86)),
    ])
    surface("rubber", rgb(26, 26, 27), rough=0.72, wear=0, tone=0.2, dust=0.4, scratches=0.1, seed=8)
    surface("grip", rgb(38, 62, 48), rough=0.5, wear=0.3, under=rgb(140, 140, 140), seed=9, pictures=[
        dict(image=number.finish("number"), at=(0.83, 0.32, 1.1), size=(0.3, 0.3, 0.05)),
    ])

    # The front half. The back is the same thing turned around.
    m = Mesh()
    m.box((0, -3.08, 0.47), (2.96, 0.24, 0.94), "base", chamfer=0.03)
    m.box((0, -1.76, 0.43), (2.34, 2.4, 0.86), "red", chamfer=0.035)
    for x in (-1.31, 1.31):
        m.box((x, -0.4, 0.44), (0.3, 5.12, 0.88), "cream", chamfer=0.045)
    m.box((0, 2.02, 0.36), (2.34, 0.3, 0.72), "dark")
    # The working face: a screen on the left, the nozzle's holder on the right
    with m.at(0, 0, 0):
        m.recess((-0.33, 0.68, 0.86), (1.68, 2.44), ((0, 0.37), 1.42, 1.26), 0.07, "dark", floor="screen")
        m.recess((0.84, 0.68, 0.86), (0.66, 2.44), ((0, 0.1), 0.5, 1.5), 0.42, "dark", inside="steel")
        m.add(
            [(-1.17, 1.9, 0), (1.17, 1.9, 0), (1.17, 1.9, 0.86), (-1.17, 1.9, 0.86)], [(3, 2, 1, 0)], "dark", is_open=True
        )
    # A small hood over the screen
    m.prism([(0.84, 1.78), (1.0, 1.74), (1.0, 1.79), (0.84, 1.9)], -1.14, 0.5, "steel", axis="x")
    # Sign box
    m.box((0, 2.69, 0.49), (3.02, 1.04, 0.98), "sign", chamfer=0.05)
    m.box((0, 3.17, 0.44), (2.8, 0.06, 0.88), "base")

    # Nozzle, hanging with its spout up inside the holder
    m.tube(curve([(0.84, 0.35, 0.86), (0.84, 0.85, 0.8), (0.84, 1.2, 0.66)], 3), 0.05, "steel", n=8)
    m.tube([(0.84, 0.02, 1.0), (0.84, 0.12, 0.99), (0.84, 0.36, 0.89), (0.84, 0.46, 0.86)], [0.085, 0.12, 0.13, 0.07], "grip", n=10)
    m.tube(curve([(0.84, 0.06, 1.0), (0.84, -0.18, 1.06), (0.84, -0.5, 1.02)], 2), 0.085, "grip", n=8)
    guard = curve([(0.84, 0.2, 1.06), (0.84, 0.12, 1.24), (0.84, -0.22, 1.27), (0.84, -0.48, 1.1)], 3)
    m.tube(guard, 0.028, "steel", n=6)
    m.box((0.84, -0.12, 1.16), (0.07, 0.4, 0.03), "steel")
    # Hose: down from the nozzle, round, and up the side to the top
    hose = curve(
        [
            (0.84, -0.46, 1.03), (0.86, -0.95, 1.1), (1.0, -1.62, 1.16), (1.3, -1.92, 1.12),
            (1.56, -1.55, 0.98), (1.6, -0.4, 0.8), (1.58, 1.0, 0.66), (1.56, 1.9, 0.56), (1.42, 2.3, 0.5),
        ],
        4,
    )
    m.tube(hose, 0.062, "rubber", n=7)
    m.cylinder((0.84, -0.42, 1.03), (0.845, -0.62, 1.05), 0.085, "steel", n=8)
    m.cylinder((1.58, 1.98, 0.55), (1.36, 2.36, 0.48), 0.085, "steel", n=8)

    d = Mesh()
    # Lower door: a seam, louvres, screws and a lock
    for i in range(7):
        with d.at(0.55, -2.55 + i * 0.12, 0.86, rx=-32):
            d.box((0, 0, 0), (0.95, 0.075, 0.03), "red")
    for a, b in (((-1.05, -0.72), (1.05, -0.72)), ((-1.05, -2.78), (1.05, -2.78))):
        d.box(((a[0] + b[0]) / 2, a[1], 0.857), (b[0] - a[0], 0.014, 0.012), "base")
    for x in (-1.05, 1.05):
        d.box((x, -1.75, 0.857), (0.014, 2.06, 0.012), "base")
    screws(d, [(x, y, 0.86) for x in (-0.97, 0.97) for y in (-0.81, -2.69)])
    d.cylinder((0.88, -1.6, 0.85), (0.88, -1.6, 0.885), 0.07, "steel", n=16)
    d.box((0.88, -1.6, 0.888), (0.02, 0.07, 0.01), "base")
    # Screen edge, buttons, receipt slot
    for y in (0.4, 1.7):
        d.box((-0.33, y, 0.868), (1.5, 0.04, 0.025), "rubber")
    for x in (-1.06, 0.4):
        d.box((x, 1.05, 0.868), (0.04, 1.34, 0.025), "rubber")
    d.box((-0.33, -0.47, 0.866), (0.6, 0.1, 0.03), "steel")
    d.box((-0.33, -0.47, 0.878), (0.48, 0.028, 0.012), "rubber")
    screws(d, [(x, y, 0.86) for x in (-1.1, 0.43) for y in (-0.46, 1.8)], r=0.026)
    for x in (-1.31, 1.31):
        screws(d, [(x, y, 0.88) for y in (-2.75, -0.55, 1.95)], r=0.03)
        d.box((x, -0.42, 0.877), (0.3, 0.012, 0.012), "base")
    for x in (-1.5, 1.5):
        d.box((x, 2.69, 0.5), (0.02, 0.9, 0.02), "steel")
    d.box((0, 2.2, 0.985), (2.86, 0.03, 0.02), "steel")
    d.box((0, 3.17, 0.985), (2.86, 0.03, 0.02), "steel")

    half = Piece("PumpHalf", m, d, beside=[move(ry=180)])
    return [Prop("FuelPump", [(half, move()), (half, move(ry=180))])]


ATLASES = {"Pump": dict(make=pump, size=1024)}
