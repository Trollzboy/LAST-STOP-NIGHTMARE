"""The Attendant of Last Stop: the first clerk, who has not been able to clock out since 1989. See docs/STORY.md.

Twice the same body. As he hunts, he is a shadow in his old uniform: his face has gone dark, and only two points of light
are left in it. In the ending where he may go home he is what he was: a tired old man.
"""

import math

import numpy as np

import tailor
from anatomy import face_paint, hair, hair_paint, hand, hand_paint, skin_paint
from human import Human
from people import SIDES, belt, button, cap_brim, cloth, collar, drape, folds, follow, leather, long_sleeves, person, pocket, sides_down, trousers_and_boots
from tailor import PI, bump, mix, noise, rgb, ridges, seam, slab, smooth, stripe

ASH = (74, 70, 68)  # what is left of his skin
SKIN = (200, 160, 134)
RED, DARK_RED, INK = (88, 26, 23), (48, 17, 16), (27, 27, 31)


# Wider than a mouth goes: for the moment he has somebody
SCREAM = {
    "face/jawOpen": 1.05, "face/mouthFunnel": 0.35, "face/mouthLowerDownLeft": 0.5, "face/mouthLowerDownRight": 0.5,
    "face/browInnerUp": 0.6, "face/mouthStretchLeft": 0.4, "face/mouthStretchRight": 0.4,
}


def the_body():
    body = Human(
        1, 0.79, muscle=0.36, weight=0.16, height=0.95, tall=6.5, head=1.0, arms=0.34,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 1.0, "both/cheek/*-cheek-bones-incr": 0.8, "head/head-fat-decr": 0.8, "head/head-scale-vert-incr": 0.35, "head/head-rectangular": 0.3,
              "nose/nose-hump-incr": 0.5, "nose/nose-scale-vert-incr": 0.35, "chin/chin-height-incr": 0.45, "both/eyes/*-eye-bag-incr": 0.9, "both/eyes/*-eye-bag-in": 0.5, "both/eyes/*-eye-eyefold-down": 0.35,
              "mouth/mouth-upperlip-volume-decr": 0.7, "mouth/mouth-lowerlip-volume-decr": 0.6, "mouth/mouth-angles-down": 0.45, "eyebrows/eyebrows-angle-up": 0.5, "neck/neck-scale-vert-incr": 0.5},
        curl={"Left": 12, "Right": 12}, thumb=14, moods={"Scream": SCREAM},
    )
    return body


def fade(c, much, seed):
    """Everything of him has been in the dark for so long that it has begun to turn into it."""
    c.tint(mix(1.0, 0.24, much * smooth(noise(c.p, 1.7, seed, 4), 0.25, 0.68)))


def attendant(free=False):
    body = the_body()
    if not free:
        body.moods.pop("Blink")  # he never does
    p, s, head = person("Freed" if free else "Attendant", body)
    old = 0 if free else 1
    if free:
        body.moods.pop("Scream")
    low_hair, edge = sides_down(40, 24, 2, -20)

    def gone(c):
        """Dark sockets, a dark mouth, cracks, and ash on whatever stands out."""
        for sign in (-1, 1):
            hole = 1 - smooth(np.hypot((c.at[0] - 0.5 * sign) / 0.5, (c.at[1] + 0.02) / 0.4), 0.45, 1.25)
            c.coat(rgb(5, 5, 6), 0.97 * hole, rough=0.95)
            cheek = 1 - smooth(np.hypot((c.at[0] - 0.95 * sign) / 0.42, (c.at[1] - c.nose_y + 0.32) / 0.5), 0.3, 1.2)
            c.coat(rgb(14, 13, 14), 0.75 * cheek)
        lines = smooth(ridges(c.p, 6.5, 1105, 3), 0.8, 0.98)
        c.coat(rgb(8, 8, 9), lines * 0.8)
        c.lift(-0.006 * lines)
        mouth = 1 - smooth(np.hypot(c.at[0] / 0.62, (c.at[1] - c.mouth_y) / 0.09), 0.5, 1.3)
        c.coat(rgb(6, 5, 6), mouth * 0.9)
        c.coat(rgb(6, 5, 6), c.more["lips"] * 0.92)  # also what is folded in: it is seen when he screams
        # Burnt out from the edges: the ears, the neck and under the cap are nearly black
        far = smooth(np.abs(c.at[0]), 0.95, 1.7)
        c.coat(rgb(11, 11, 12), np.maximum(far, smooth(c.at[1], 0.45, 0.8)) * 0.9)
        c.rough = np.clip(c.rough, 0.62, 1)

    if free:
        white, grey = (206, 200, 190), (150, 146, 140)
        p.add("Head", *head.patch(face_paint(SKIN, lips=(156, 104, 92), brows=(186, 180, 170), brow=0.95, brow_wide=1.2, stubble=0.45, stubble_colour=(190, 186, 178), old=1.0, bags=1.2, red=0.55, spots=0.45, scalp=(196, 178, 160), hairline=edge(head), seed=71)), *head.eyes((104, 118, 122), red=0.7))
        p.add("Head", hair(head, body, hair_paint(white, grey, 0.35, 0.4, seed=72), low_hair, lambda a, t: 0.035 + 0.02 * float(smooth(abs(a), 1.2, 2.6)), density=0.7, edge=0.5))
        # A moustache he has trimmed the same way all his life
        g = head.gap
        tree = body.tree(body.faces("body", body.part_weight("head") > 0.3))
        whiskers = hair_paint(white, grey, 0.3, 0.35, seed=73)
        for sign in (-1, 1):
            rows = []
            for i, t in enumerate(np.linspace(0, 1, 5)):
                x = sign * (0.0 + 0.5 * t) * g
                y = head.eye[1] + (head.mouth_y + 0.2 - 0.2 * t * t) * g
                hit = tree.ray_cast((x, y, head.eye[2] - 2 * g), (0, 0, 1))[0]
                z = hit[2] if hit is not None else head.eye[2]
                rows.append((x, y, z + 0.01 * g))
            p.add("Head", tailor.tube(np.array(rows), [0.022, 0.034, 0.036, 0.028, 0.008], whiskers, n=6))
    else:
        p.add("Head", *head.patch(face_paint(ASH, lips=(24, 20, 20), brows=(16, 16, 17), brow=0.6, old=1.0, bags=1.4, red=0.0, spots=0.1, scalp=(12, 12, 13), hairline=edge(head), pale=0.2, seed=71, also=gone)), *head.eyes((10, 10, 11), white=(9, 9, 10), red=0.0))
        p.add("Head", hair(head, body, hair_paint((18, 18, 19), (44, 42, 42), 0.3, 0.3, seed=72), low_hair, lambda a, t: 0.035 + 0.02 * float(smooth(abs(a), 1.2, 2.6)), density=0.7, edge=0.5))

    # The cap of the station: the same red, a dark band, and a badge without a word on it
    def crown(c):
        cloth(c, RED, seed=1110, uneven=0.2)
        turn = np.abs(c.around(0, head.centre[2]))
        for at in (0.0, 1.05, 2.1):
            c.tint(0.72, bump(turn, at, 0.02))
        band = 1 - smooth(c.v, 0.2, 0.21)
        c.coat(rgb(*INK) * 0.7, band)
        bx, by = c.x / 0.13, (c.y - head.centre[1] - 1.42 * head.gap) / 0.1
        far = np.hypot(bx, by)
        badge = (1 - smooth(far, 0.95, 1.0)) * (c.z < 0)
        c.coat(rgb(150, 134, 92) * (1.0 if free else 0.6), badge, rough=0.42, metal=0.8)
        c.coat(rgb(*INK) * 0.6, badge * bump(far, 0.72, 0.06))
        c.lift(0.012 * badge)
        c.dirt(0.7, rgb(30, 25, 22), 3, 1111, 1 - smooth(c.v, 0.0, 0.7))
        fade(c, 0.6 * old, 1112)

    if not free:  # the dark behind his lips has to be as high as his mouth is open
        plate = next(patch for patch in p.patches["Head"] if getattr(patch, "hollow", False))
        plate.paint = lambda c: c.coat(rgb(5, 3, 3), rough=1.0)  # it must not shine when his face is lit from below
        at = (plate.points - head.lips) / head.gap
        high = np.interp(at[:, 1], [-0.34, 0.1, 0.36], [-0.8, -0.2, 0.36])
        plate.moods["Scream"] = (np.stack([at[:, 0] * 1.2, high, at[:, 2] + 0.3 * at[:, 0] ** 2 + 0.55 * (at[:, 1] < 0)], axis=1) - at) * head.gap

    p.add("Head", hair(head, body, crown, lambda a: float(np.interp(abs(a), [0, 1.2, PI], [32, 26, 13])), lambda a, t: 0.085 + 0.035 * math.cos(a) * (1 - t), edge=0.25))
    p.add("Head", *cap_brim(head, body, lambda c: (cloth(c, INK, seed=1113), c.tint(0.8), c.tint(0.7, bump(c.v, 0.12, 0.02)), fade(c, 0.4 * old, 1114)), 31, long=0.34, drop=0.05, bend=0.02))

    # The uniform: a red shirt with a dark yoke, buttoned to the top. It was made for a man with more flesh on him
    low = s.hip - 0.02

    def uniform(c, seed=0):
        cloth(c, RED, seed=1120 + seed, weave=0.0018, uneven=0.22)
        c.coat(rgb(*RED) * 1.45 + 0.03, smooth(noise(c.p, 3.2, 1121 + seed, 4), 0.58, 0.82) * 0.3)
        c.dirt(0.55, rgb(34, 27, 23), 2.4, 1122 + seed)
        fade(c, 0.75 * old, 1123 + seed)

    def chest(c):
        uniform(c)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        yoke = smooth(c.y, s.shoulder - 0.36 * s.u, s.shoulder - 0.345 * s.u)
        c.coat(rgb(*DARK_RED), yoke * 0.95)
        c.tint(0.6, bump(c.y, s.shoulder - 0.352 * s.u, 0.014))
        drape(c, 0.026, 1130)
        folds(c, bump(c.y, s.waist, 0.55), 0.03, 1131, 5)
        strip = stripe(c.x, 0.0, 0.13) * front
        c.lift(0.01 * strip)
        c.tint(0.72, (bump(c.x, -0.068, 0.009) + bump(c.x, 0.068, 0.009)) * front)
        for y in np.linspace(low + 0.24, s.neck[1] - 0.24, 6):
            button(c, 0.0, y, 0.026, (188, 176, 148), mask=front)
        for sign in (-1, 1):
            pocket(c, sign * 0.33, s.shoulder - 0.78 * s.u, 0.3, 0.3, 0.92, flap=0.1, mask=front)
        c.coat(rgb(18, 15, 14), smooth(noise(c.p, 2.1, 1132, 4), 0.63, 0.74) * 0.6 * front * (0.35 + 0.65 * old))  # oil

    p.add("UpperTorso", s.torso(chest, low, grow=lambda a, t: 0.055 + 0.03 * (1 - t), hem=0.05), s.throat(skin_paint(SKIN if free else (30, 29, 30), 1.0, seed=1133)))
    p.add("UpperTorso", collar(s, lambda c: (cloth(c, DARK_RED, seed=1134), c.dirt(0.4, seed=1135), c.tint(0.75, bump(c.v, 0.25, 0.04)), fade(c, 0.6 * old, 1136)), gap=0.16, down=0.06, point=0.17, fall=0.19))

    def tag(c):  # no name can be read on it any more
        c.coat(rgb(206, 198, 176) * (1.0 if free else 0.62), rough=0.4)
        k = stripe(c.v, 0.5, 0.5, 0.04) * stripe(c.u, 0.5, 0.72, 0.03)
        c.coat(rgb(52, 46, 40), k * smooth(noise(np.stack([c.su, c.sv * 0.2, c.u * 0], -1), 60, 3, 1), 0.42, 0.55) * 0.8)
        scratches = smooth(ridges(np.stack([c.su * 3, c.sv * 9, c.u * 0], -1), 9, 1137, 2), 0.7, 0.9)
        c.coat(rgb(90, 80, 66), scratches * 0.85)

    spot = follow(s, [(-0.33, s.shoulder - 0.56 * s.u)], 0.03)[0]
    p.add("UpperTorso", slab(spot, (-1, 0, 0.18), (0, 1, 0.1), 0.34, 0.12, 0.022, tag))

    def cuffs(c, end):
        k = 1 - smooth(c.y, end + 0.15, end + 0.158)
        c.lift(0.012 * k)
        c.coat(rgb(*DARK_RED), k * 0.9)
        seam(c, c.y, end + 0.154)

    long_sleeves(p, s, lambda c: uniform(c, 9), 0.055, 0.045, cuff=cuffs, seed=1140, up=0.14)  # his arms are too long for them

    def trousers(c, knee):
        cloth(c, INK, seed=1150, weave=0.001, uneven=0.16)
        c.lift(0.008 * bump(np.abs(c.x), abs(body.joints["LeftHip"][0]), 0.03))
        c.dirt(0.3, seed=1151)
        fade(c, 0.6 * old, 1152)

    trousers_and_boots(p, s, trousers, leather((34, 29, 27), 1153, 0.4, 0.7, mud=0.25, lace=(24, 21, 19)), grow=0.045, wide=0.06, seat=lambda c: belt(c, s.waist - 0.1, 0.1), muddy=0.35, seed=1154, top=low + 0.12)
    for number, side in enumerate(SIDES):
        if free:
            paint = hand_paint(SKIN, 1.0, 0.1, seed=1160 + number)
        else:
            base = hand_paint((44, 42, 42), 1.0, 0.4, red=0.0, seed=1160 + number)

            def paint(c, base=base, k=number):
                base(c)
                lines = smooth(ridges(c.p, 9, 1162 + k, 3), 0.8, 0.98)
                c.coat(rgb(8, 8, 9), lines * 0.7)
                c.coat(rgb(9, 9, 10), 0.8 * smooth(-c.y, -(body.joints[side + "Wrist"][1] - 0.1), -(body.joints[side + "Wrist"][1] - 0.45)))
        p.add(side + "Hand", hand(body, side, paint))
        p.add(side + "LowerArm", s.lower_arm(side, skin_paint(SKIN if free else (32, 31, 32), 1.0, seed=1164 + number), 0.0, skin=True))
    return p


PEOPLE = {"Attendant": attendant, "Freed": lambda: attendant(True)}
ATLASES = {name: dict(size=1024, person=make) for name, make in PEOPLE.items()}
