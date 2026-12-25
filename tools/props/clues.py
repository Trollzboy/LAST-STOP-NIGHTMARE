"""What the three creatures left in the places where they waited: empty hooks, blind meters, a post without its telephone.

One set of textures for all three. docs/CLUES.md says which fact each of them carries.
"""

import math
import random

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve
from shade import rgb, surface

INK, PAPER, GHOST = (30, 28, 26, 255), (206, 198, 172, 255), (0, 0, 0, 0)
SPLIT = dict(under_metal=0)
KEYS = ("STORE", "STORAGE", "OFFICE", "REAR DOOR", "ROOM 11", "ROOM 12", "ROOM 13", "ROOM 14")


def key_board():
    """Every lock of the station had a key here. The hooks that are left are empty, and the others were pulled out with it."""
    w, h = 3.4, 2.1
    r = random.Random(31)
    words = Card(w, h, GHOST, 300)
    words.text(w / 2, 0.24, "MASTER KEYS", 0.26, (222, 210, 170, 255), "Anton-Regular")
    words.text(w / 2, 0.47, "SIGN THEM OUT. BRING THEM BACK.", 0.1, (206, 194, 156, 255), "ArchivoBlack-Regular", fit=3.0)
    spots = [(0.5 + (i % 4) * 0.8, 0.98 + (i // 4) * 0.66) for i in range(8)]
    for name, (x, y) in zip(KEYS, spots):
        words.rect(x - 0.33, y - 0.32, 0.66, 0.17, fill=PAPER, r=0.02)
        words.text(x, y - 0.232, name, 0.115, INK, "ArchivoBlack-Regular", fit=0.58)
    for x, y in spots:  # where the keys swung for years, and where the wood split
        for _ in range(12):
            a = r.uniform(-0.5, 0.5)
            words.draw.line([(x * 300, (y + 0.06) * 300), ((x + math.sin(a) * 0.3) * 300, (y + 0.06 + math.cos(a) * r.uniform(0.14, 0.27)) * 300)], fill=(168, 132, 92, 90), width=2)
    out = (1, 2, 4, 7)
    for i in out:
        x, y = spots[i]
        words.poly([(x - 0.03, y - 0.12), (x + 0.05, y - 0.09), (x + 0.07, y + 0.02), (x + 0.03, y + 0.17), (x - 0.02, y + 0.05), (x - 0.07, y - 0.01)], (172, 134, 92, 255))
        words.circle(x, y, 0.032, fill=(16, 12, 10, 255))
    surface("key_wood", rgb(72, 46, 30), rough=0.5, wear=0.45, under=rgb(150, 112, 76), grime=0.5, scratches=0.5, seed=1301, **SPLIT, pictures=[
        dict(image=words.finish("master_keys"), at=(0, 0, 0.06), size=(w, h, 0.1))])
    surface("clue_brass", rgb(150, 118, 62), rough=0.4, metal=0.85, wear=0.2, grime=0.5, seed=1302)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.03), (w, h, 0.09), "key_wood", chamfer=0.02)
    for y in (-h / 2, h / 2):
        m.box((0, y, 0.05), (w + 0.12, 0.1, 0.14), "key_wood", chamfer=0.02)
    for x in (-w / 2, w / 2):
        m.box((x, 0, 0.05), (0.1, h, 0.14), "key_wood", chamfer=0.02)
    for i, (x, y) in enumerate(spots):
        if i not in out:
            x, y = x - w / 2, h / 2 - y
            bent = 0.05 if i == 3 else 0.0
            m.tube(curve([(x, y, 0.06), (x + bent, y - 0.01, 0.19), (x + bent, y - 0.09, 0.22), (x + bent * 2, y - 0.1, 0.29), (x + bent * 2, y - 0.02, 0.31)], 2), 0.018, "clue_brass", n=5)
    screws(d, [(x, y, 0.075) for x in (-1.6, 1.6) for y in (-0.93, 0.93)], r=0.04, mat="clue_brass")
    return Prop("MasterKeys", Piece("MasterKeys", m, d, density=1.5))


def meter_board():
    """Two meters, and both have been blinded: the round glasses are gone, and so is the pipe that led to them."""
    surface("meter_grey", rgb(104, 110, 106), rough=0.5, metal=0.2, wear=0.35, under=rgb(126, 122, 114), rust=0.5, grime=0.6, runs=0.6, seed=1311)
    surface("meter_back", rgb(58, 60, 58), rough=0.7, wear=0.2, rust=0.4, grime=0.6, seed=1312)
    surface("meter_ring", rgb(92, 112, 92), rough=0.7, metal=0.4, wear=0.4, under=rgb(150, 92, 58), grime=0.5, seed=1313)

    def dial(number, hand):
        c = Card(0.9, 0.9, GHOST, 340)
        c.circle(0.45, 0.45, 0.43, fill=(196, 190, 168, 255))
        for i in range(31):
            a = math.radians(-120 + 8 * i)
            k = 0.3 if i % 5 == 0 else 0.34
            c.draw.line([((0.45 + math.sin(a) * k) * 340, (0.45 - math.cos(a) * k) * 340), ((0.45 + math.sin(a) * 0.38) * 340, (0.45 - math.cos(a) * 0.38) * 340)], fill=INK, width=3)
        c.rect(0.27, 0.53, 0.36, 0.12, fill=(20, 20, 20, 255))
        c.digits(0.29, 0.55, number, 0.08, (206, 196, 160, 255))
        c.text(0.45, 0.32, "KILOWATT HOURS", 0.055, INK, "ArchivoBlack-Regular")
        c.draw.line([(0.45 * 340, 0.45 * 340), ((0.45 + math.sin(hand) * 0.3) * 340, (0.45 - math.cos(hand) * 0.3) * 340)], fill=(28, 26, 24, 255), width=5)
        for _ in range(3):  # soot
            c.circle(0.45 + 0.3 * math.sin(hand * 3), 0.72, 0.1, fill=(40, 34, 30, 60))
        return c

    surface("meter_dial", rgb(196, 190, 168), rough=0.6, wear=0, grime=0.5, dust=0.3, seed=1314, pictures=[
        dict(image=dial("41989", -1.9).finish("dial_a"), at=(-0.62, 0.35, 0.3), size=(0.9, 0.9, 0.3)),
        dict(image=dial("00000", 2.09).finish("dial_b"), at=(0.62, 0.35, 0.3), size=(0.9, 0.9, 0.3))])
    note = Card(0.62, 0.94, PAPER, 340)
    note.text(0.31, 0.13, "METER READ", 0.1, INK, "ArchivoBlack-Regular", fit=0.54)
    note.rect(0.05, 0.21, 0.52, 0.008, fill=INK)
    for i, line in enumerate(("29 AUG", "30 SEP", "31 OCT")):
        note.text(0.08, 0.32 + i * 0.13, line, 0.095, (40, 50, 90, 255), "PermanentMarker-Regular", "lm")
    note.text(0.31, 0.74, "too dark.\ncome back at sunrise", 0.082, (40, 50, 90, 255), "PermanentMarker-Regular", fit=0.55)
    surface("meter_note", rgb(206, 198, 172), rough=0.85, wear=0, grime=0.45, seed=1315, pictures=[dict(image=note.finish("meter_note"), at=(0.62, -0.95, 0.2), size=(0.62, 0.94, 0.2))])
    burnt = Card(0.3, 0.5, (186, 172, 136, 255), 340)
    burnt.text(0.15, 0.2, "FUSE", 0.1, INK, "ArchivoBlack-Regular")
    burnt.text(0.15, 0.33, "BLOWN", 0.075, (30, 26, 24, 255), "ArchivoBlack-Regular")
    burnt.poly([(0, 0.42), (0.1, 0.38), (0.18, 0.44), (0.3, 0.36), (0.3, 0.5), (0, 0.5)], (30, 24, 20, 255))
    tags = [(-0.98, -0.98, -8), (-0.6, -1.03, 5), (-0.22, -0.96, 12)]
    surface("fuse_tag", rgb(186, 172, 136), rough=0.85, wear=0, grime=0.5, seed=1316, pictures=[dict(image=burnt.finish("fuse_tag"), at=(x, y, 0.3), size=(0.3, 0.5, 0.2)) for x, y, _ in tags])
    surface("fuse_china", rgb(180, 172, 152), rough=0.25, wear=0.1, under=rgb(90, 80, 70), grime=0.7, seed=1317, **SPLIT)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.0), (2.9, 3.1, 0.12), "meter_back", chamfer=0.03)
    for x in (-0.62, 0.62):
        m.box((x, 0.35, 0.16), (1.1, 1.3, 0.24), "meter_grey", chamfer=0.05)
        with m.at(x, 0.35, 0.28, rx=90):
            m.lathe([(0.52, -0.02), (0.54, 0.05), (0.54, 0.14), (0.47, 0.16), (0.45, 0.13), (0.45, 0.02)], "meter_ring", n=18)
        with m.at(x, 0.35, 0.32, rx=90):
            m.lathe([(0.455, 0.0), (0.01, 0.004)], "meter_dial", n=18)
    m.box((-0.6, -0.56, 0.14), (1.2, 0.42, 0.18), "meter_grey", chamfer=0.03)
    for x, y, turn in tags:
        with m.at(x, -0.56, 0.22, rx=90):
            m.lathe([(0.11, 0.0), (0.11, 0.07), (0.08, 0.1), (0.01, 0.1)], "fuse_china", n=10)
        with m.at(x, y, 0.24, rz=turn):
            m.box((0, 0, 0), (0.3, 0.5, 0.012), "fuse_tag")
        m.tube([(x, -0.6, 0.32), (x - math.sin(math.radians(turn)) * 0.2, y + 0.24, 0.25)], 0.008, "meter_back", n=3)
    m.box((0.62, -0.95, 0.075), (0.62, 0.94, 0.02), "meter_note")
    # Brackets, and what is left of the conduit: two short stumps, wrenched open
    for x, y in ((-0.62, 1.25), (0.62, 1.25), (1.32, 0.9), (1.32, -0.6), (-1.32, 0.2)):
        m.box((x, y, 0.1), (0.24, 0.07, 0.07), "meter_ring", chamfer=0.015)
    for x, top in ((-0.62, 1.52), (0.62, 1.34)):
        m.tube([(x, 0.98, 0.16), (x, top - 0.12, 0.16), (x + 0.05, top, 0.2)], 0.075, "meter_ring", n=8)
        for k in range(3):
            m.tube(curve([(x + 0.05, top - 0.02, 0.2), (x + 0.1 * (k - 1), top + 0.12, 0.26), (x + 0.2 * (k - 1), top + 0.06 + 0.08 * k, 0.36)], 2), 0.012, "meter_back", n=3)
    screws(d, [(x, y, 0.06) for x in (-1.34, 1.34) for y in (-1.44, 1.44)], r=0.05, mat="meter_ring")
    return Prop("BlindMeters", Piece("BlindMeters", m, d, density=1.5))


def phone_post():
    """The emergency telephone of the highway. Its box was torn off its post, cable and all."""
    sign = Card(1.5, 1.5, GHOST, 220)
    sign.rect(0, 0, 1.5, 1.5, fill=(38, 72, 116, 255))
    sign.rect(0.05, 0.05, 1.4, 1.4, outline=(214, 210, 192, 255), line=0.03, r=0.06)
    sign.text(0.75, 0.42, "HELP", 0.46, (214, 210, 192, 255), "Anton-Regular")
    sign.text(0.75, 0.82, "PICK UP AND WAIT", 0.16, (214, 210, 192, 255), "ArchivoBlack-Regular", fit=1.22)
    sign.poly([(0.6, 1.02), (0.9, 1.02), (0.9, 1.14), (1.02, 1.14), (0.75, 1.36), (0.48, 1.14), (0.6, 1.14)], (214, 210, 192, 255))
    surface("post_blue", rgb(46, 66, 90), rough=0.5, metal=0.1, wear=0.4, under=rgb(132, 128, 120), under_metal=0.3, rust=0.7, grime=0.6, runs=0.6, splash=(0, 1.4), seed=1321)
    surface("post_sign", rgb(38, 72, 116), rough=0.5, wear=0.25, under=rgb(150, 148, 140), rust=0.35, grime=0.5, runs=0.6, seed=1322, pictures=[dict(image=sign.finish("help_sign"), at=(0, 7.0, 0.12), size=(1.5, 1.5, 0.12))])
    surface("post_foot", rgb(116, 112, 104), rough=0.95, wear=0.4, under=rgb(150, 146, 136), grime=0.7, seed=1323, **SPLIT)
    surface("post_bare", rgb(126, 118, 108), rough=0.5, metal=0.6, wear=0.1, rust=0.85, grime=0.4, seed=1324)
    surface("post_cable", rgb(26, 26, 28), rough=0.5, wear=0.2, under=rgb(80, 78, 74), dust=0.4, grime=0.4, seed=1325, **SPLIT)
    m, d = Mesh(), Mesh()
    m.box((0, 0.2, 0), (1.7, 0.5, 1.7), "post_foot", chamfer=0.08)
    m.box((0, 4.0, 0), (0.3, 7.8, 0.3), "post_blue", chamfer=0.03)
    with m.at(0, 7.0, 0, rz=-1.5):
        m.box((0, 0, 0.19), (1.5, 1.5, 0.06), "post_sign")
    # The plate it hung on is bent outwards, with four holes where the bolts were
    m.loft([[(-0.62, y, 0.19 + z), (0.62, y, 0.19 + z * 1.5), (0.62, y, 0.13 + z * 1.5), (-0.62, y, 0.13 + z)] for y, z in ((3.7, 0.12), (4.2, 0.02), (5.0, 0.0), (5.5, 0.05), (5.75, 0.24))], "post_bare")
    for x in (-0.45, 0.45):
        for y in (4.15, 5.35):
            d.cylinder((x, y, 0.2), (x, y, 0.225), 0.06, "post_cable", n=8)
    # What it was fed by: a hose from the ground, torn at the end, and one loose turn of the coiled cord
    m.tube(curve([(0.2, 0.42, 0.2), (0.24, 1.6, 0.26), (0.18, 3.0, 0.3), (0.22, 3.9, 0.42), (0.4, 4.3, 0.75), (0.55, 4.1, 1.05), (0.6, 3.75, 1.12)], 3), 0.055, "post_cable", n=6)
    for k in range(4):
        a = k * 1.7
        m.tube(curve([(0.6, 3.78, 1.12), (0.6 + 0.08 * math.cos(a), 3.6, 1.14 + 0.08 * math.sin(a)), (0.6 + 0.2 * math.cos(a), 3.46 - 0.04 * k, 1.16 + 0.18 * math.sin(a))], 2), 0.014, "post_bare", n=3)
    turns = [(-0.3 + 0.09 * math.cos(i * 1.26), 4.0 - i * 0.045, 0.32 + 0.09 * math.sin(i * 1.26)) for i in range(44)]
    m.tube(turns, 0.024, "post_cable", n=4)
    for x in (-0.6, 0.6):
        for z in (-0.6, 0.6):
            d.cylinder((x, 0.44, z), (x, 0.52, z), 0.07, "post_bare", n=6)
    return Prop("PhonePost", Piece("PhonePost", m, d, density=0.9))


def clues():
    return [key_board(), meter_board(), phone_post()]


ATLASES = {"Clues": dict(make=clues, size=1024)}
