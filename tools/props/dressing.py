"""What people hung on the walls, left on the floor and wrote down."""

import math
import random

from art import Card
from bake import Piece, Prop
from forecourt import screws
from kit import Mesh, curve, move
from shade import rgb, surface

WHITE, INK, BRICK = (232, 226, 206, 255), (24, 24, 25, 255), (134, 44, 36, 255)
PAPER, PEN = (214, 206, 182, 255), (38, 44, 92, 255)
SPLIT = dict(under_metal=0)


def writing(c, x, y, w, rows, step, colour, seed=1, rough=0.35):
    """Handwriting too far away to read."""
    r = random.Random(seed)
    k = c.k
    for i in range(rows):
        at, end = x, x + w * (r.uniform(0.75, 1) if i < rows - 1 else r.uniform(0.3, 0.6))
        while at < end:
            long = r.uniform(0.05, 0.13) * w
            points, px = [], at
            while px < min(at + long, end):
                points.append((px * k, (y + i * step + r.uniform(-rough, rough) * step) * k))
                px += step * 0.2
            if len(points) > 1:
                c.draw.line(points, fill=colour, width=max(1, round(step * 0.09 * k)))
            at += long + step * 0.35


def print_lines(c, x, y, w, rows, step, colour):
    for i in range(rows):
        c.rect(x, y + i * step, w * (1 if i % 4 != 3 else 0.7), step * 0.42, fill=colour)


# ----------------------------------------------------------------- walls. Backs at z = 0, facing +Z


def face(c, x, y, w, h, seed=4):
    """A head and shoulders in a bad photocopy."""
    c.rect(x, y, w, h, fill=(150, 146, 132, 255))
    c.circle(x + w * 0.5, y + h * 0.42, w * 0.21, fill=(74, 70, 64, 255))
    c.poly([(x + w * 0.12, y + h), (x + w * 0.26, y + h * 0.72), (x + w * 0.74, y + h * 0.72), (x + w * 0.88, y + h)], (58, 55, 50, 255))


def walls():
    dial = Card(1.7, 1.7, (224, 217, 196, 255), 220)
    for i in range(60):
        a, k = math.tau * i / 60, 0.7 if i % 5 else 0.64
        dial.draw.line([(220 * (0.85 + math.sin(a) * k), 220 * (0.85 - math.cos(a) * k)), (220 * (0.85 + math.sin(a) * 0.75), 220 * (0.85 - math.cos(a) * 0.75))], fill=INK, width=3 if i % 5 else 7)
    for i in range(1, 13):
        a = math.tau * i / 12
        dial.text(0.85 + math.sin(a) * 0.53, 0.86 - math.cos(a) * 0.53, str(i), 0.2, INK, "ArchivoBlack-Regular")
    dial.text(0.85, 1.12, "LAST STOP", 0.11, BRICK, "Anton-Regular")
    for turn, long, wide in ((97.5, 0.36, 10), (90, 0.58, 7)):  # a quarter past three
        a = math.radians(turn)
        dial.draw.line([(220 * (0.85 - math.sin(a) * 0.1), 220 * (0.85 + math.cos(a) * 0.1)), (220 * (0.85 + math.sin(a) * long), 220 * (0.85 - math.cos(a) * long))], fill=INK, width=wide)
    surface("clock_face", rgb(224, 217, 196), rough=0.14, wear=0, grime=0.45, scratches=0.4, seed=501, pictures=[
        dict(image=dial.finish("dial"), at=(0, 0, 0.16), size=(1.7, 1.7, 0.15), rough=0.12)])
    surface("clock_rim", rgb(60, 58, 54), rough=0.4, wear=0.25, under=rgb(120, 116, 106), grime=0.4, dust=0.4, seed=502, **SPLIT)
    m, d = Mesh(), Mesh()
    with m.at(0, 0, 0, rx=90):
        m.lathe([(0.9, 0), (0.98, 0.06), (0.98, 0.18), (0.92, 0.24), (0.84, 0.22), (0.83, 0.15), (0.05, 0.15)], "clock_rim", n=28)
    with d.at(0, 0, 0, rx=90):
        d.lathe([(0.835, 0.13), (0.83, 0.155), (0.01, 0.155)], "clock_face", n=28)
    clock = Piece("WallClock", m, d, reach=0.04, density=1.4)

    label = Card(0.7, 0.9, (226, 220, 200, 255), 300)
    label.rect(0, 0, 0.7, 0.24, fill=BRICK)
    label.text(0.35, 0.125, "FIRE", 0.2, WHITE, "Anton-Regular")
    print_lines(label, 0.08, 0.34, 0.54, 7, 0.05, (90, 86, 78, 255))
    label.text(0.35, 0.78, "INSPECTED: 1989", 0.08, BRICK, "ArchivoBlack-Regular", fit=0.6)
    sign = Card(1.0, 1.0, (170, 40, 32, 255), 220)
    sign.text(0.5, 0.36, "FIRE", 0.36, WHITE, "Anton-Regular")
    sign.text(0.5, 0.7, "EXTINGUISHER", 0.17, WHITE, "Anton-Regular", fit=0.86)
    surface("ext_red", rgb(158, 34, 28), rough=0.26, wear=0.25, rust=0.2, grime=0.35, scratches=0.4, seed=503, pictures=[
        dict(image=label.finish("ext_label"), at=(0, -0.35, 0.72), size=(0.62, 0.8, 0.22))])
    surface("ext_sign", rgb(170, 40, 32), rough=0.5, wear=0.12, grime=0.4, seed=504, **SPLIT, pictures=[
        dict(image=sign.finish("ext_sign"), at=(0, 1.75, 0.04), size=(1, 1, 0.1))])
    surface("ext_black", rgb(26, 26, 27), rough=0.5, wear=0.15, under=rgb(90, 90, 88), grime=0.3, seed=505, **SPLIT)
    surface("ext_metal", rgb(150, 148, 140), rough=0.32, metal=0.9, wear=0.1, grime=0.35, seed=506)
    m, d = Mesh(), Mesh()
    m.lathe([(0.34, -1.05), (0.38, -1.0), (0.38, 0.35), (0.32, 0.52), (0.14, 0.64), (0.12, 0.72)], "ext_red", c=(0, 0, 0.42), n=16)
    m.box((0, 0.78, 0.42), (0.24, 0.16, 0.24), "ext_metal", chamfer=0.03)
    m.box((0, 0.88, 0.56), (0.12, 0.07, 0.6), "ext_black")
    with m.at(0, 0.98, 0.54, rx=-12):
        m.box((0, 0, 0), (0.12, 0.06, 0.62), "ext_black")
    m.tube(curve([(0.1, 0.76, 0.42), (0.34, 0.74, 0.46), (0.46, 0.4, 0.46), (0.44, -0.35, 0.46)], 3), 0.05, "ext_black", n=6)
    m.cylinder((0.44, -0.3, 0.46), (0.44, -0.66, 0.46), 0.05, "ext_black", r2=0.09, n=8)
    m.box((0, -0.1, 0.05), (0.24, 1.6, 0.06), "ext_metal")
    m.box((0, 0.1, 0.06), (0.86, 0.08, 0.1), "ext_metal")
    m.box((0, 1.75, 0.02), (1.0, 1.0, 0.04), "ext_sign")
    fire = Piece("Extinguisher", m, d, density=1.4)

    # Cork board with the schedule, warnings, and people nobody has found
    board = Card(5, 3.2, (148, 110, 72, 255), 180)
    r = random.Random(3)
    for _ in range(2600):
        x, y, s = r.uniform(0, 5), r.uniform(0, 3.2), r.uniform(0.008, 0.026)
        board.circle(x, y, s, fill=(r.choice([112, 128, 168]), r.choice([80, 92, 126]), r.choice([48, 58, 82]), 255))
    notes = []

    def note(w, h, fill, x, y, turn, draw):
        c = Card(w, h, fill, 180)
        draw(c)
        c.circle(w / 2, 0.08, 0.045, fill=r.choice([(170, 40, 34, 255), (60, 90, 140, 255), (200, 170, 60, 255)]))
        image = c.image.rotate(turn, expand=True, resample=3)
        shade = Card(1, 1, (0, 0, 0, 0), 180).image.resize(image.size)
        shade.paste((20, 12, 6, 110), (0, 0), image.split()[3])
        board.image.alpha_composite(shade, (round(x * 180) + 5, round(y * 180) + 7))
        board.image.alpha_composite(image, (round(x * 180), round(y * 180)))
        notes.append((x, y))

    def missing(name, seen, seed):
        def draw(c):
            c.text(0.55, 0.22, "MISSING", 0.24, BRICK, "Anton-Regular", fit=1.0)
            face(c, 0.2, 0.36, 0.7, 0.66, seed)
            c.text(0.55, 1.12, name, 0.12, INK, "ArchivoBlack-Regular", fit=0.95)
            c.text(0.55, 1.27, seen, 0.085, INK, "ArchivoBlack-Regular", fit=0.95)

        return draw

    def rota(c):
        c.text(0.85, 0.2, "NIGHT SHIFT", 0.2, INK, "Anton-Regular")
        for i in range(7):
            y = 0.36 + i * 0.16
            c.rect(0.08, y, 1.54, 0.008, fill=(120, 114, 100, 255))
            c.text(0.12, y + 0.085, "MTWTFSS"[i], 0.11, INK, "ArchivoBlack-Regular", "lm")
            if i < 6:
                writing(c, 0.32, y + 0.09, 0.5, 1, 0.09, PEN, i)
                if i in (0, 1, 3, 4):
                    c.draw.line([(0.3 * 180, (y + 0.09) * 180), (0.95 * 180, (y + 0.08) * 180)], fill=(170, 34, 28, 255), width=3)

    note(1.7, 1.55, PAPER, 0.2, 0.22, 2, rota)
    note(1.1, 1.4, (226, 220, 202, 255), 2.15, 0.2, -4, missing("DANA R.", "LAST SEEN: NIGHT SHIFT", 1))
    note(1.1, 1.4, (214, 206, 186, 255), 3.45, 0.3, 3, missing("CREW 15", "LAST SEEN: CAMERA 4", 2))
    note(0.9, 0.8, (224, 206, 116, 255), 0.5, 2.05, -6, lambda c: (c.text(0.45, 0.32, "COUNT THE\nFINGERS", 0.17, PEN, "PermanentMarker-Regular", fit=0.78), None))
    note(1.5, 0.85, (196, 206, 204, 255), 1.75, 1.95, 3, lambda c: (c.text(0.75, 0.2, "LOST PROPERTY", 0.15, INK, "Anton-Regular"), writing(c, 0.12, 0.38, 1.2, 4, 0.11, PEN, 9)))
    note(0.95, 0.85, (222, 214, 194, 255), 3.7, 2.0, -3, lambda c: (c.text(0.47, 0.42, "who is\nW. H.?", 0.22, (150, 32, 26, 255), "PermanentMarker-Regular", fit=0.8), None))
    surface("cork", rgb(148, 110, 72), rough=0.95, wear=0, grime=0.35, scratches=0, dust=0.2, seed=511, pictures=[
        dict(image=board.finish("cork"), at=(0, 0, 0.1), size=(5, 3.2, 0.2))])
    surface("cork_frame", rgb(96, 70, 46), rough=0.5, wear=0.45, under=rgb(150, 118, 84), grime=0.4, dust=0.4, seed=512, **SPLIT)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.05), (5, 3.2, 0.08), "cork")
    for y in (-1.66, 1.66):
        m.box((0, y, 0.08), (5.3, 0.16, 0.16), "cork_frame", chamfer=0.02)
    for x in (-2.57, 2.57):
        m.box((x, 0, 0.08), (0.16, 3.2, 0.16), "cork_frame", chamfer=0.02)
    for (x, y), (w, h) in zip(notes, ((1.7, 1.55), (1.1, 1.4), (1.1, 1.4), (0.9, 0.8), (1.5, 0.85), (0.95, 0.85))):
        d.cylinder((x + w / 2 - 2.5, 1.6 - y - 0.1, 0.08), (x + w / 2 - 2.5, 1.6 - y - 0.1, 0.13), 0.04, "ext_red", n=8)
    cork = Piece("Noticeboard", m, d, reach=0.05, density=1.3)

    danger = Card(1.0, 0.7, (226, 196, 52, 255), 260)
    danger.poly([(0.5, 0.06), (0.76, 0.46), (0.24, 0.46)], INK)
    danger.poly([(0.53, 0.14), (0.44, 0.31), (0.5, 0.31), (0.46, 0.43), (0.57, 0.26), (0.51, 0.26)], (226, 196, 52, 255))
    danger.text(0.5, 0.58, "HIGH VOLTAGE", 0.12, INK, "Anton-Regular", fit=0.9)
    tags = Card(1.1, 1.7, (52, 54, 54, 255), 240)
    for i, name in enumerate(("PUMPS", "COOLER", "SIGN", "LIGHTS", "CAMERAS", "?")):
        y = 0.06 + i * 0.275
        tags.rect(0.05, y, 0.3, 0.2, fill=(16, 16, 17, 255), r=0.03)
        tags.rect(0.16 if i != 5 else 0.07, y + 0.04, 0.12, 0.12, fill=(150, 146, 134, 255))
        tags.rect(0.42, y + 0.02, 0.62, 0.17, fill=(222, 214, 190, 255))
        tags.text(0.73, y + 0.11, name, 0.12, PEN if i < 5 else (160, 34, 28, 255), "PermanentMarker-Regular", fit=0.56)
    surface("breaker", rgb(108, 112, 110), rough=0.42, wear=0.35, rust=0.4, runs=0.4, grime=0.5, scratches=0.5, seed=521, pictures=[
        dict(image=danger.finish("volts"), at=(1.4, 0.4, 0.9), size=(0.84, 0.74, 1.2), facing="+z")])
    surface("breaker_in", rgb(52, 54, 54), rough=0.5, wear=0.15, grime=0.45, seed=522, pictures=[
        dict(image=tags.finish("breakers"), at=(0, 0.05, 0.3), size=(1.1, 1.7, 0.2))])
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0.22), (1.6, 2.6, 0.44), "breaker", chamfer=0.03)
    m.box((0, 0, 0.44), (1.34, 2.3, 0.02), "breaker_in")
    d.box((0, 0.05, 0.452), (1.16, 1.76, 0.02), "breaker_in")
    for i in range(6):
        m.box((-0.38 + (0.07 if i != 5 else -0.05), 0.75 - i * 0.275, 0.5), (0.13, 0.12, 0.1), "ext_black")
    with m.at(0.8, 0, 0.44, ry=-38):  # its door, open
        m.box((0.75, 0, 0.03), (1.5, 2.5, 0.06), "breaker", chamfer=0.015)
    for x in (-0.4, 0.0, 0.4):
        m.cylinder((x, 1.3, 0.2), (x, 2.6, 0.2), 0.09, "ext_metal", n=8)
        m.box((x, 2.2, 0.1), (0.3, 0.08, 0.2), "ext_metal")
    breaker = Piece("BreakerBox", m, d, density=1.2)

    # Posters and signs: thin sheets
    owl = Card(2.6, 3.6, (28, 34, 52, 255), 170)
    owl.circle(1.3, 1.25, 0.86, fill=(214, 176, 84, 255))
    owl.poly([(0.62, 1.0), (0.72, 0.5), (1.02, 0.78), (1.58, 0.78), (1.88, 0.5), (1.98, 1.0), (1.9, 1.9), (1.3, 2.2), (0.7, 1.9)], (58, 44, 38, 255))
    for x in (1.0, 1.6):
        owl.circle(x, 1.14, 0.24, fill=(240, 232, 206, 255), outline=(150, 96, 40, 255), line=0.05)
        owl.circle(x + 0.03, 1.14, 0.1, fill=INK)
    owl.poly([(1.22, 1.3), (1.38, 1.3), (1.3, 1.52)], (214, 140, 50, 255))
    owl.text(1.3, 2.5, "Night Owl", 0.66, (240, 230, 204, 255), "Lobster-Regular", fit=2.3)
    owl.text(1.3, 2.95, "ICED COFFEE", 0.34, (214, 176, 84, 255), "Anton-Regular")
    owl.text(1.3, 3.3, "SOMEBODY HAS TO STAY AWAKE", 0.13, (200, 196, 180, 255), "ArchivoBlack-Regular", fit=2.3)
    smile = Card(3.2, 2.2, (226, 196, 62, 255), 170)
    smile.rect(0.08, 0.08, 3.04, 2.04, outline=INK, line=0.05, r=0.1)
    smile.circle(0.72, 1.1, 0.46, fill=(240, 226, 150, 255), outline=INK, line=0.05)
    for x in (0.56, 0.88):
        smile.circle(x, 0.98, 0.06, fill=INK)
    smile.draw.arc([0.44 * 170, 0.82 * 170, 1.0 * 170, 1.38 * 170], 20, 160, fill=INK, width=8)
    smile.text(2.1, 0.62, "SMILE!", 0.62, INK, "Anton-Regular", fit=1.7)
    smile.text(2.1, 1.22, "YOU ARE ON\nCAMERA", 0.34, INK, "Anton-Regular", fit=1.7)
    smile.text(2.1, 1.92, "so is it", 0.24, (150, 32, 26, 255), "PermanentMarker-Regular")
    creek = Card(2.6, 3.6, (196, 188, 162, 255), 170)
    creek.poly([(0, 1.9), (0.5, 1.2), (0.95, 1.7), (1.5, 0.9), (2.1, 1.6), (2.6, 1.3), (2.6, 2.4), (0, 2.4)], (74, 96, 92, 255))
    creek.poly([(1.1, 2.4), (1.24, 1.75), (1.36, 1.75), (1.7, 2.4)], (60, 58, 56, 255))
    creek.text(1.3, 0.42, "HIGHWAY 9", 0.5, BRICK, "Anton-Regular", fit=2.3)
    creek.text(1.3, 0.8, "THE SCENIC WAY HOME", 0.18, INK, "ArchivoBlack-Regular", fit=2.3)
    creek.text(1.3, 2.75, "Hollow Creek", 0.56, BRICK, "Lobster-Regular", fit=2.3)
    creek.text(1.3, 3.2, "COME FOR THE NIGHT. STAY.", 0.16, INK, "ArchivoBlack-Regular", fit=2.3)
    staff = Card(3.4, 0.8, (134, 44, 36, 255), 200)
    staff.rect(0.05, 0.05, 3.3, 0.7, outline=WHITE, line=0.03, r=0.06)
    staff.text(1.7, 0.42, "EMPLOYEES ONLY", 0.46, WHITE, "Anton-Regular", fit=3.0)
    secure = Card(3.4, 0.8, (40, 56, 74, 255), 200)
    secure.rect(0.05, 0.05, 3.3, 0.7, outline=WHITE, line=0.03, r=0.06)
    secure.text(1.7, 0.42, "SECURITY", 0.46, WHITE, "Anton-Regular", fit=3.0)
    out = [Prop("WallClock", clock), Prop("Extinguisher", fire), Prop("Noticeboard", cork), Prop("BreakerBox", breaker)]
    sheets = (("PosterOwl", owl, 0.5, 0.35, 1), ("PosterHighway", creek, 0.5, 0.4, 1), ("SignSmile", smile, 0.45, 0.25, 1), ("SignStaff", staff, 0.4, 0.3, 1), ("SignSecurity", secure, 0.4, 0.3, 1))
    for i, (name, c, rough, wear, density) in enumerate(sheets):
        surface(name, rgb(*c.image.getpixel((4, 4))[:3]), rough=rough, wear=wear, under=rgb(206, 200, 184), grime=0.45, runs=0.5, dust=0.2, scratches=0.5, seed=531 + i, **SPLIT, pictures=[
            dict(image=c.finish(name), at=(0, 0, 0.04), size=(c.w, c.h, 0.1))])
        m, d = Mesh(), Mesh()
        m.box((0, 0, 0.02), (c.w, c.h, 0.05), name)
        if name.startswith("Sign"):
            screws(d, [(x, y, 0.045) for x in (-c.w / 2 + 0.14, c.w / 2 - 0.14) for y in (-c.h / 2 + 0.14, c.h / 2 - 0.14)], r=0.03, mat="ext_metal")
        out.append(Prop(name, Piece(name, m, d, density=density)))

    # An enamel board in a frame. Its words are the map's own
    surface("board", rgb(196, 180, 150), rough=0.4, wear=0.25, rust=0.45, runs=0.7, grime=0.5, seed=541, under=rgb(150, 148, 142), under_metal=0.2)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (7, 2.4, 0.16), "board")
    for y in (-1.2, 1.2):
        m.box((0, y, 0.02), (7.16, 0.14, 0.26), "cork_frame", chamfer=0.02)
    for x in (-3.5, 3.5):
        m.box((x, 0, 0.02), (0.14, 2.3, 0.26), "cork_frame", chamfer=0.02)
    screws(d, [(x, y, 0.08) for x in (-3.25, 0, 3.25) for y in (-0.98, 0.98)], r=0.05, mat="ext_metal")
    out.append(Prop("SignBoard", Piece("SignBoard", m, d, density=0.8)))
    return out


# ------------------------------------------------------------------ floor. Undersides at y = 0


def clutter():
    # Litter bin
    waste = Card(1.3, 0.5, (0, 0, 0, 0), 200)
    waste.text(0.65, 0.25, "LITTER", 0.4, WHITE, "Anton-Regular")
    surface("litter", rgb(66, 78, 70), rough=0.45, wear=0.4, rust=0.45, runs=0.5, grime=0.6, splash=(0, 1.2), scratches=0.4, seed=601, pictures=[
        dict(image=waste.finish("litter"), at=(0, 1.75, 0.8), size=(1.3, 0.5, 0.8))])
    surface("bin_dark", rgb(26, 26, 27), rough=0.5, wear=0.25, under=rgb(84, 84, 82), dust=0.4, grime=0.4, seed=602, **SPLIT)
    surface("liner", rgb(22, 22, 24), rough=0.24, wear=0, dust=0.3, seed=603)
    m, d = Mesh(), Mesh()
    m.lathe([(0.8, 0), (0.86, 0.06), (0.92, 2.5), (0.98, 2.54), (0.98, 2.66), (0.9, 2.7)], "litter", n=18)
    m.lathe([(0.95, 2.6), (0.97, 2.68), (0.9, 2.76)], "liner", n=18)
    m.lathe([(0.94, 2.72), (0.9, 2.95), (0.66, 3.28), (0.3, 3.42)], "bin_dark", n=18)
    with m.at(0, 3.02, 0.66, rx=-36):
        m.box((0, 0, 0), (0.86, 0.5, 0.1), "liner")
        m.box((0, 0.02, 0.06), (0.8, 0.44, 0.03), "bin_dark")
    for i in range(18):
        a = math.tau * i / 18
        with d.at(math.sin(a) * 0.885, 1.0, math.cos(a) * 0.885, ry=math.degrees(a)):
            d.box((0, 0, 0), (0.05, 1.4, 0.03), "litter")
    litter = Piece("LitterBin", m, d, reach=0.04)

    # Mop, bucket and wringer
    surface("mop_yellow", rgb(196, 158, 44), rough=0.42, wear=0.35, under=rgb(226, 204, 130), grime=0.65, splash=(0, 0.8), scratches=0.6, seed=611, **SPLIT)
    surface("mop_wood", rgb(150, 122, 86), rough=0.6, wear=0.4, under=rgb(186, 164, 130), grime=0.5, seed=612, **SPLIT)
    surface("mop_hair", rgb(126, 118, 102), rough=0.95, wear=0, grime=0.7, seed=613, pattern=lambda g: (None, g.noise(9.0, detail=6, bend=1.0)), pattern_depth=0.1)
    surface("mop_water", rgb(40, 32, 26), rough=0.05, wear=0, grain=0, seed=614)
    m, d = Mesh(), Mesh()
    outline = ((-0.8, -0.5), (0.8, -0.5), (0.95, 0), (0.8, 0.5), (-0.8, 0.5), (-0.95, 0))
    rings = [[(x * k, y, z * k) for x, z in outline] for y, k in ((0.28, 0.82), (1.4, 1.0), (1.46, 1.05), (1.52, 1.05), (1.52, 0.96), (1.2, 0.93))]
    m.loft(rings, "mop_yellow")
    m.loft([[(x * k, y, z * k) for x, z in outline] for y, k in ((1.21, 0.93), (1.22, 0.5))], "mop_water")
    m.box((0.45, 1.78, 0), (0.74, 0.66, 0.96), "mop_yellow", chamfer=0.05)
    m.tube([(0.5, 2.05, 0.5), (0.52, 2.5, 0.72), (0.9, 3.1, 0.78)], 0.045, "ext_steel", n=6)
    for x in (-0.6, 0.6):
        for z in (-0.4, 0.4):
            m.cylinder((x, 0.14, z - 0.05), (x, 0.14, z + 0.05), 0.14, "bin_dark", n=10)
            m.box((x, 0.27, z), (0.1, 0.12, 0.16), "bin_dark")
    surface("ext_steel", rgb(140, 140, 136), rough=0.4, metal=0.85, wear=0.1, rust=0.4, seed=615)
    m.cylinder((-0.35, 0.9, 0.0), (-1.15, 5.6, -0.42), 0.055, "mop_wood", n=8)
    with m.at(-0.36, 0.95, 0, rz=10):
        m.lathe([(0.42, -0.6), (0.46, -0.2), (0.3, 0.4), (0.1, 0.62)], "mop_hair", n=9)
    mop = Piece("MopBucket", m, d)

    caution = Card(1.1, 1.7, (214, 176, 44, 255), 230)
    caution.poly([(0.55, 0.16), (0.98, 0.86), (0.12, 0.86)], INK)
    caution.poly([(0.55, 0.28), (0.87, 0.8), (0.23, 0.8)], (214, 176, 44, 255))
    caution.circle(0.6, 0.46, 0.055, fill=INK)
    caution.draw.line([(0.58 * 230, 0.52 * 230), (0.5 * 230, 0.66 * 230), (0.62 * 230, 0.72 * 230)], fill=INK, width=12)
    caution.draw.line([(0.5 * 230, 0.66 * 230), (0.38 * 230, 0.74 * 230)], fill=INK, width=10)
    caution.text(0.55, 1.04, "CAUTION", 0.25, INK, "Anton-Regular", fit=0.95)
    caution.text(0.55, 1.35, "WET FLOOR", 0.2, INK, "Anton-Regular", fit=0.95)
    caution.text(0.55, 1.58, "not water", 0.15, (150, 32, 26, 255), "PermanentMarker-Regular")
    image = caution.finish("wet")
    surface("wet", rgb(206, 168, 42), rough=0.4, wear=0.3, under=rgb(232, 212, 140), grime=0.55, splash=(0, 0.6), scratches=0.6, seed=621, **SPLIT, pictures=[
        dict(image=image, at=(0, 1.2, s * 0.3), size=(1.1, 1.7, 0.7), facing=f) for s, f in ((1, "+z"), (-1, "-z"))])
    m = Mesh()
    for s in (-1, 1):
        with m.at(0, 1.15, s * 0.3, rx=-s * 13):
            m.box((0, 0, 0), (1.3, 2.3, 0.07), "wet", chamfer=0.02, taper=(0.76, 1))
    m.box((0, 2.32, 0), (0.7, 0.16, 0.16), "wet", chamfer=0.04)
    wet = Piece("WetFloorSign", m)

    mat = Card(5, 3, (40, 38, 36, 255), 110)
    for i in range(50):
        mat.rect(0.2 + i * 0.094, 0.2, 0.04, 2.6, fill=(54, 51, 48, 255))
    mat.text(2.5, 1.2, "WELCOME", 0.95, (128, 118, 100, 255), "Anton-Regular", fit=4.0)
    mat.text(2.5, 2.1, "BACK", 0.62, (120, 110, 94, 255), "Anton-Regular", fit=4.0)
    surface("mat", rgb(40, 38, 36), rough=0.95, wear=0.1, under=rgb(80, 74, 66), grime=0.5, dust=0.6, scratches=0, seed=631, **SPLIT, pictures=[
        dict(image=mat.finish("mat"), at=(0, 0.08, 0), size=(5, 3, 0.1), facing="+y")])
    m = Mesh()
    m.box((0, 0.045, 0), (5.2, 0.09, 3.2), "mat", taper=(0.96, 0.94))
    floor_mat = Piece("FloorMat", m, density=0.8)

    # Water cooler
    surface("cooler_white", rgb(190, 186, 172), rough=0.38, wear=0.15, under=rgb(150, 148, 140), grime=0.5, runs=0.4, splash=(0, 0.8), seed=641, **SPLIT)
    surface("cooler_water", rgb(92, 128, 140), rough=0.08, wear=0, grime=0.25, scratches=0.3, grain=0, seed=642)
    surface("tap_blue", rgb(44, 82, 140), rough=0.4, wear=0.1, under=rgb(120, 140, 170), seed=643, **SPLIT)
    surface("tap_red", rgb(150, 40, 34), rough=0.4, wear=0.1, under=rgb(180, 120, 110), seed=644, **SPLIT)
    m, d = Mesh(), Mesh()
    m.box((0, 1.55, 0), (1.3, 3.1, 1.3), "cooler_white", chamfer=0.05)
    m.lathe([(0.5, 3.08), (0.56, 3.16), (0.4, 3.24)], "cooler_white", n=16)
    m.lathe([(0.18, 3.1), (0.2, 3.36), (0.52, 3.56), (0.54, 3.7), (0.51, 3.76), (0.54, 3.84), (0.54, 4.3), (0.51, 4.36), (0.54, 4.44), (0.54, 4.8), (0.44, 4.94), (0.1, 4.98)], "cooler_water", n=16)
    m.box((0, 2.42, 0.62), (0.9, 0.8, 0.1), "bin_dark")
    m.box((0, 1.98, 0.76), (0.9, 0.07, 0.3), "bin_dark")
    for x, mat_ in ((-0.22, "tap_blue"), (0.22, "tap_red")):
        m.box((x, 2.62, 0.74), (0.15, 0.14, 0.2), mat_, chamfer=0.02)
        m.cylinder((x, 2.56, 0.78), (x, 2.44, 0.78), 0.035, "cooler_white", n=6)
    m.cylinder((0.75, 1.9, 0.1), (0.75, 2.9, 0.1), 0.13, "cooler_white", n=10)
    for i in range(6):
        d.box((0, 0.5 + i * 0.14, 0.655), (0.8, 0.05, 0.02), "bin_dark")
    cooler = Piece("WaterCooler", m, d)

    # Break-room chair and the one at the monitors, both facing +Z
    surface("seat", rgb(150, 74, 40), rough=0.42, wear=0.3, under=rgb(196, 140, 104), grime=0.5, scratches=0.6, seed=651, **SPLIT)
    surface("vinyl_seat", rgb(38, 40, 44), rough=0.45, wear=0.45, under=rgb(150, 130, 96), grime=0.4, dust=0.35, seed=652, **SPLIT)
    m = Mesh()
    m.loft([[(x, y + 0.03 * math.cos(x * 3), z) for x in (-0.8, -0.4, 0, 0.4, 0.8)] + [(x, y - 0.07, z) for x in (0.8, 0.4, 0, -0.4, -0.8)] for z, y in ((0.8, 1.72), (0.7, 1.84), (0, 1.8), (-0.55, 1.78), (-0.72, 1.92), (-0.84, 2.3), (-0.94, 3.0), (-1.04, 3.5))], "seat")
    for x in (-0.66, 0.66):
        m.tube([(x * 1.12, 0, 0.78), (x, 1.7, 0.6), (x, 1.72, -0.55), (x * 1.12, 0, -0.95)], 0.055, "ext_steel", n=6)
    m.cylinder((-0.7, 0.75, -0.76), (0.7, 0.75, -0.76), 0.04, "ext_steel", n=6)
    chair = Piece("BreakChair", m)

    m = Mesh()
    for i in range(5):
        a = math.tau * i / 5
        x, z = math.sin(a), math.cos(a)
        m.tube([(x * 0.1, 0.42, z * 0.1), (x * 0.98, 0.26, z * 0.98)], [0.1, 0.06], "bin_dark", n=6)
        m.cylinder((x * 0.98 - z * 0.05, 0.12, z * 0.98 + x * 0.05), (x * 0.98 + z * 0.05, 0.12, z * 0.98 - x * 0.05), 0.12, "bin_dark", n=8)
    m.cylinder((0, 0.35, 0), (0, 1.7, 0), 0.1, "ext_steel", n=10)
    m.box((0, 1.88, 0.05), (1.8, 0.34, 1.7), "vinyl_seat", chamfer=0.12)
    m.tube(curve([(0, 1.75, -0.6), (0, 1.8, -1.0), (0, 2.6, -1.05)], 3), 0.07, "bin_dark", n=6)
    with m.at(0, 3.1, -0.92, rx=-8):
        m.box((0, 0, 0), (1.7, 1.7, 0.3), "vinyl_seat", chamfer=0.12)
    for x in (-0.98, 0.98):
        m.tube([(x * 0.85, 1.8, 0.1), (x, 1.95, 0.1), (x, 2.55, 0.05)], 0.05, "bin_dark", n=6)
        m.box((x, 2.6, 0.05), (0.2, 0.1, 1.0), "bin_dark", chamfer=0.03)
    office = Piece("OfficeChair", m)

    # Pallets, one of them loaded
    surface("pallet", rgb(140, 116, 84), rough=0.9, wear=0.4, under=rgb(176, 156, 124), grime=0.6, splash=(0, 0.5), scratches=0.5, seed=661, **SPLIT)
    slip = Card(1.1, 0.8, (226, 220, 202, 255), 220)
    slip.text(0.55, 0.16, "LAST STOP  ·  HWY 9", 0.13, INK, "ArchivoBlack-Regular", fit=1.0)
    print_lines(slip, 0.08, 0.3, 0.6, 4, 0.08, (100, 96, 86, 255))
    slip.text(0.55, 0.68, "NOT DELIVERED", 0.17, BRICK, "Anton-Regular", fit=1.0)
    up = Card(0.9, 0.7, (0, 0, 0, 0), 200)
    for x in (0.25, 0.65):
        up.poly([(x, 0.06), (x + 0.16, 0.28), (x + 0.06, 0.28), (x + 0.06, 0.56), (x - 0.06, 0.56), (x - 0.06, 0.28), (x - 0.16, 0.28)], (84, 58, 36, 235))
    surface("carton", rgb(164, 126, 84), rough=0.9, wear=0.15, under=rgb(186, 156, 116), grime=0.5, scratches=0.3, seed=662, **SPLIT, pictures=[
        dict(image=slip.finish("slip"), at=(0.25, 0.15, 0.7), size=(0.9, 0.66, 0.1)),
        dict(image=up.finish("up"), at=(-0.6, -0.25, 0.7), size=(0.5, 0.4, 0.1))])
    surface("tape", rgb(176, 146, 96), rough=0.3, wear=0.1, under=rgb(150, 120, 80), seed=663, **SPLIT)
    m = Mesh()
    for z in (-1.6, 0, 1.6):
        m.box((0, 0.26, z), (3.8, 0.3, 0.3), "pallet")
    for i in range(6):
        m.box((-1.7 + i * 0.68, 0.47, 0), (0.5, 0.12, 3.8), "pallet")
    for i in (0, 2.5, 5):
        m.box((-1.7 + i * 0.68, 0.06, 0), (0.5, 0.12, 3.8), "pallet")
    pallet = Piece("Pallet", m)
    m, d = Mesh(), Mesh()
    m.box((0, 0, 0), (1.8, 1.25, 1.4), "carton")
    m.box((0, 0, 0), (0.2, 1.262, 1.412), "tape")
    d.box((0, 0.626, 0), (1.8, 0.006, 0.015), "bin_dark")
    carton = Piece("Carton", m, d)
    rnd = random.Random(5)
    stack = [(pallet, move())]
    for y, spots in ((1.16, ((-0.95, 1.1, 0), (0.95, 1.12, 180), (-0.95, -0.4, 0), (0.95, -0.38, 0))), (2.41, ((-0.9, 1.05, 180), (0.96, 1.0, 0), (0.0, -0.45, 0))), (3.66, ((-0.35, 0.8, 0),))):
        for x, z, turn in spots:
            stack.append((carton, move(x, y, z, ry=turn + rnd.uniform(-7, 7))))
    pile = [(pallet, move(rnd.uniform(-0.1, 0.1), i * 0.54, rnd.uniform(-0.1, 0.1), ry=rnd.uniform(-4, 4))) for i in range(5)]

    surface("tyre", rgb(30, 30, 31), rough=0.85, wear=0.15, under=rgb(70, 70, 68), dust=0.6, grime=0.4, seed=671, **SPLIT, pattern=lambda g: (None, g.smooth(g.math("ABSOLUTE", g.fract(g.y / 0.16) - 0.5), 0.3, 0.42)), pattern_depth=0.03)
    m = Mesh()
    m.lathe([(0.78, 0.06), (1.0, 0.0), (1.34, 0.05), (1.44, 0.18), (1.44, 0.56), (1.34, 0.69), (1.0, 0.74), (0.78, 0.68), (0.74, 0.6)], "tyre", n=20)
    tyre = Piece("Tyre", m, reach=0.05)
    tyres = [(tyre, move(x, i * 0.74, z, ry=i * 40)) for i, (x, z) in enumerate(((0, 0), (0.1, -0.06), (-0.08, 0.07), (0.05, 0.1)))]
    tyres.append((tyre, move(1.55, 1.28, 0.75, rz=74, ry=-20)))
    return [
        Prop("LitterBin", litter), Prop("MopBucket", mop), Prop("WetFloorSign", wet), Prop("FloorMat", floor_mat), Prop("WaterCooler", cooler),
        Prop("BreakChair", chair), Prop("OfficeChair", office), Prop("PalletLoad", stack), Prop("PalletPile", pile), Prop("Tyres", tyres),
    ]


# ------------------------------------------------- papers lie flat, their tops towards -Z, 0.95 by 1.25


def papers():
    W, H, K = 0.95, 1.25, 460
    news = Card(W, H, (198, 189, 160, 255), K)
    news.text(W / 2, 0.09, "HOLLOW CREEK HERALD", 0.09, INK, "Anton-Regular", fit=0.86)
    news.rect(0.04, 0.15, 0.87, 0.008, fill=INK)
    news.text(W / 2, 0.22, "HIGHWAY 9", 0.13, INK, "Anton-Regular", fit=0.8)
    news.text(W / 2, 0.33, "TO CLOSE", 0.13, INK, "Anton-Regular", fit=0.8)
    news.rect(0.06, 0.44, 0.4, 0.32, fill=(120, 114, 98, 255))
    news.poly([(0.08, 0.74), (0.08, 0.62), (0.2, 0.54), (0.44, 0.54), (0.44, 0.74)], (70, 66, 56, 255))
    for x, y, n in ((0.5, 0.44, 16), (0.06, 0.8, 8), (0.5, 1.0, 0)):
        print_lines(news, x, y, 0.38, n, 0.024 if n == 16 else 0.045, (84, 79, 66, 255))
    news.draw.ellipse([0.44 * K, 0.4 * K, 0.93 * K, 0.88 * K], outline=(160, 30, 26, 255), width=7)
    print_lines(news, 0.5, 0.92, 0.38, 7, 0.036, (84, 79, 66, 255))

    note = Card(W, H, (216, 208, 184, 255), K)
    for i in range(15):
        note.rect(0, 0.17 + i * 0.07, W, 0.004, fill=(130, 150, 168, 255))
    note.rect(0.13, 0, 0.005, H, fill=(180, 96, 90, 255))
    writing(note, 0.17, 0.15, 0.7, 13, 0.07, PEN, 21, rough=0.3)
    note.text(0.7, 1.12, "W. H.", 0.13, (150, 30, 26, 255), "PermanentMarker-Regular")

    form = Card(W, H, (206, 204, 184, 255), K)
    form.rect(0, 0, W, 0.17, fill=BRICK)
    form.text(W / 2, 0.09, "LAST STOP  ·  REPORT", 0.09, WHITE, "Anton-Regular", fit=0.84)
    for i in range(10):
        form.rect(0.05, 0.24 + i * 0.092, 0.85, 0.005, fill=(110, 106, 92, 255))
    for x in (0.05, 0.24, 0.9):
        form.rect(x, 0.24, 0.005, 0.83, fill=(110, 106, 92, 255))
    for i in range(8):
        form.text(0.145, 0.288 + i * 0.092, f"{1 + i // 2}:{(15, 40, 5, 20, 45, 10, 30, 55)[i]:02d}", 0.055, PEN, "PermanentMarker-Regular")
        writing(form, 0.27, 0.29 + i * 0.092, 0.56, 1, 0.06, PEN, 40 + i)
    form.text(0.62, 1.16, "VOID", 0.13, (160, 30, 26, 200), "Anton-Regular")

    def time_card(is_blank):
        card = Card(0.72, H, (206, 184, 132, 255), K)
        card.text(0.36, 0.11, "TIME CARD", 0.11, INK, "Anton-Regular", fit=0.6)
        for i in range(10):
            y = 0.22 + i * 0.088
            card.rect(0.05, y, 0.62, 0.005, fill=(120, 60, 46, 255))
            if i < 9:
                card.text(0.1, y + 0.046, "MTWTFSSMT"[i], 0.05, (120, 60, 46, 255), "ArchivoBlack-Regular")
            for x, stamp, rows in ((0.32, "12:00A", 6), (0.55, "6:00A", 5)):  # never clocked out of the last one
                if i < rows and not is_blank:
                    card.text(x, y + 0.046, stamp, 0.052, (60, 50, 110, 255))
        for x in (0.17, 0.44):
            card.rect(x, 0.22, 0.005, 0.79, fill=(120, 60, 46, 255))
        card.text(0.36, 1.12, "NAME:" if is_blank else "NO. 0417", 0.07, INK, "ArchivoBlack-Regular")
        return card

    photo = Card(W, H, (222, 214, 192, 255), K)
    photo.rect(0.07, 0.07, 0.81, 0.84, fill=(70, 74, 72, 255))
    photo.rect(0.07, 0.07, 0.81, 0.4, fill=(34, 38, 44, 255))
    photo.rect(0.16, 0.34, 0.52, 0.26, fill=(120, 112, 92, 255))
    photo.rect(0.14, 0.28, 0.56, 0.08, fill=(120, 44, 38, 255))
    photo.rect(0.22, 0.42, 0.18, 0.12, fill=(212, 190, 128, 255))
    for i, x in enumerate((0.3, 0.44, 0.58, 0.76)):  # three people, and one standing apart
        photo.rect(x - 0.03, 0.62, 0.06, 0.17 if i < 3 else 0.2, fill=(26, 26, 28, 255))
        photo.circle(x, 0.59, 0.03, fill=(168, 150, 130, 255) if i < 3 else (14, 14, 16, 255))
    writing(photo, 0.12, 1.06, 0.66, 1, 0.12, PEN, 61)

    out = []
    for i, (name, c, turn) in enumerate((("PageNews", news, 1), ("PageNote", note, -1), ("PageForm", form, 1), ("PageCard", time_card(False), 0), ("PageBlank", time_card(True), 0), ("PagePhoto", photo, 0))):
        surface(name, rgb(*c.image.getpixel((3, 3))[:3]), rough=0.85 if turn else 0.55, wear=0.12, under=rgb(150, 130, 96), edge=0.02, grime=0.4, grime_colour=rgb(94, 70, 40), dust=0, runs=0, scratches=0.15, grain=0.001, seed=701 + i, **SPLIT, pictures=[
            dict(image=c.finish(name), at=(0, 0.02, 0), size=(c.w, c.h, 0.1), facing="+y")])
        surface(name + "_tape", rgb(190, 176, 130), rough=0.25, wear=0, grime=0.5, seed=741 + i, grain=0)
        m = Mesh()
        rows = []
        for a in range(5):  # a gentle curl, a hair off the wall
            z = -c.h / 2 + c.h * a / 4
            lift = [0.012, 0.03, 0.045, 0.03, 0.012 + 0.07 * abs(turn)][a]
            side = 0.02 * turn
            rows.append([(c.w / 2, lift - side, z), (c.w / 6, lift, z), (-c.w / 6, lift, z), (-c.w / 2, lift + side, z)])
        m.loft(rows, name, caps=False, closed=False)  # no back: nobody sees it
        with m.at(0, 0.03, -c.h / 2 - 0.02, ry=4):
            m.box((0, 0, 0), (0.34, 0.008, 0.13), name + "_tape")
        out.append(Prop(name, Piece(name, m, cut=False)))

    # ---------------------------------------------------------------- the Attendant's cap, around a head 1.2 wide, facing -Z
    star = Card(0.5, 0.4, (0, 0, 0, 0), 500)
    star.text(0.25, 0.2, "LS", 0.3, (60, 30, 24, 255), "Anton-Regular")
    tag = Card(0.62, 0.24, (214, 206, 182, 255), 900)
    tag.rect(0, 0, 0.62, 0.075, fill=BRICK)
    tag.text(0.31, 0.04, "HELLO, MY NAME IS", 0.045, WHITE, "ArchivoBlack-Regular", fit=0.56)
    tag.text(0.05, 0.16, "W. H", 0.13, INK, "Anton-Regular", "lm")
    rnd = random.Random(9)
    for _ in range(26):  # someone scratched the rest away
        x, y = rnd.uniform(0.28, 0.56), rnd.uniform(0.09, 0.22)
        tag.draw.line([(x * 900, y * 900), ((x + rnd.uniform(-0.1, 0.1)) * 900, (y + rnd.uniform(-0.03, 0.03)) * 900)], fill=(150, 142, 122, 255), width=4)
    surface("cap", rgb(98, 30, 26), rough=0.9, wear=0.3, under=rgb(128, 82, 70), grime=0.6, dust=0.3, scratches=0, seed=721, **SPLIT, pattern=lambda g: (None, g.noise(40.0, detail=2)), pattern_depth=0.008)
    surface("cap_band", rgb(24, 23, 24), rough=0.7, wear=0.2, under=rgb(70, 66, 62), grime=0.4, seed=722, **SPLIT)
    surface("cap_peak", rgb(16, 16, 17), rough=0.18, wear=0.35, under=rgb(70, 66, 60), grime=0.3, scratches=0.8, seed=723, **SPLIT)
    surface("cap_badge", rgb(166, 138, 70), rough=0.35, metal=0.9, wear=0.1, rust=0.3, grime=0.6, seed=724, pictures=[
        dict(image=star.finish("cap_star"), at=(0, 0.13, -0.78), size=(0.26, 0.2, 0.2), facing="-z")])
    m, d = Mesh(), Mesh()

    def oval(w, l, y, back=0.0, n=20):
        return [(math.sin(math.tau * i / n) * w, y - back * math.cos(math.tau * i / n), -math.cos(math.tau * i / n) * l) for i in range(n)]

    m.loft([oval(0.68, 0.68, -0.1), oval(0.69, 0.69, 0.12), oval(0.69, 0.69, 0.14)], "cap_band")
    m.loft([oval(0.68, 0.68, 0.12), oval(0.84, 0.86, 0.36, -0.06), oval(0.86, 0.88, 0.42, -0.07), oval(0.78, 0.8, 0.5, -0.07), oval(0.3, 0.32, 0.53, -0.03)], "cap")
    d.tube([*oval(0.86, 0.88, 0.41, -0.07), oval(0.86, 0.88, 0.41, -0.07)[0]], 0.02, "cap_band", n=6)
    peak_in = [(math.sin(a) * 0.67, -0.08, -math.cos(a) * 0.67) for a in [math.radians(-62 + i * 15.5) for i in range(9)]]
    peak_out = [(x * 1.06, -0.2, z - 0.42 * math.cos(math.radians((i - 4) * 21))) for i, (x, y, z) in enumerate(peak_in)]
    m.loft([[p, (p[0], p[1] + 0.035, p[2]), (q[0], q[1] + 0.03, q[2]), q] for p, q in zip(peak_in, peak_out)], "cap_peak")
    m.box((0, 0.13, -0.72), (0.3, 0.24, 0.05), "cap_badge", chamfer=0.02)
    for x in (-0.62, 0.62):
        m.cylinder((x, 0.02, -0.3), (x * 1.1, 0.02, -0.32), 0.04, "cap_badge", n=8)
    cap = Piece("AttendantCap", m, d, reach=0.03, density=0.8)

    surface("name_tag", rgb(214, 206, 182), rough=0.3, wear=0.2, under=rgb(170, 160, 136), grime=0.55, scratches=0.8, seed=731, **SPLIT, pictures=[
        dict(image=tag.finish("name_tag"), at=(0, 0, -0.02), size=(0.62, 0.24, 0.06), facing="-z")])
    m = Mesh()
    m.box((0, 0, 0), (0.62, 0.24, 0.035), "name_tag", chamfer=0.008)
    name_tag = Piece("AttendantTag", m, density=2.0)
    return [*out, Prop("AttendantCap", cap), Prop("AttendantTag", name_tag)]


ATLASES = {
    "Walls": dict(make=walls, size=1024),
    "Clutter": dict(make=clutter, size=1024),
    "Papers": dict(make=papers, size=1024),
}
