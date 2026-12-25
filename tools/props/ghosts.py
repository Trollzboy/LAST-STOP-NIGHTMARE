"""The three ghosts of Last Stop, made with the same tools as its people. See docs/CAST.md for who they were.

They are seen for seconds, at a distance, in rain and fog. So the outline comes first, and faces stay hidden.
"""

import math

import numpy as np

import tailor
from anatomy import base, face_paint, hair, hair_paint, hand, hand_paint, simplify, skin_paint, split_corners
from human import Human
from people import SIDES, STEEL, belt, button, cloth, collar, drape, folds, layered, leather, long_sleeves, open_front, person, pocket, sides_down, simple_cuff, trousers_and_boots, turn_under
from tailor import PI, Patch, around, bump, mix, noise, outward, rgb, ridges, seam, sheet, slab, smooth, stripe, tube

DEAD = (150, 152, 146)  # skin that has been in the rain for thirty years


def soaked(c, runs=0.35, seed=0, dark=0.72):
    """Wet cloth: darker towards the hem, with shining runs where water has gone down."""
    c.tint(mix(1.0, dark, smooth(noise(c.p, 1.6, 900 + seed, 4), 0.35, 0.75)))
    water = smooth(ridges(c.p, (13, 1.1, 13), 901 + seed, 2), 0.62, 0.95)
    c.rough = np.clip(c.rough - 0.34 * water * (runs / 0.35), 0.24, 1)
    c.tint(1 - runs * water)


def cold(c, seed=0):
    """Dead skin: blotches, blue veins, and water on it."""
    c.coat(rgb(94, 100, 108), smooth(ridges(c.p, 5.5, 910 + seed, 3), 0.72, 0.98) * 0.45)
    c.tint(0.8 + 0.4 * noise(c.p, 5, 911 + seed, 3))
    c.rough = np.clip(c.rough - 0.12, 0.32, 1)


def dead_skin(seed=0, old=0.6, light=1.0):
    paint = skin_paint(DEAD, old, seed=920 + seed)
    return lambda c: (paint(c), cold(c, seed), c.tint(light))


def foot(body, side, paint, triangles=210, size=(0.55, 0.9)):
    """A bare foot, up to a little above the ankle. The picture is laid on from above."""
    b, s = base(), side[0].lower()
    ankle = body.joints[side + "Ankle"]
    keep = (body.part_weight(f"foot_{s}", f"ball_{s}") > 0.3) | ((body.part_weight(f"calf_{s}") > 0.3) & (body.points[:, 1] < ankle[1] + 0.12))
    faces = body.faces("body", keep)

    def lay(p):
        """Round the foot, from under it over its sides to the top."""
        middle = np.array([ankle[0], 0.1, 0])
        a = np.arctan2(p[:, 0] - middle[0], p[:, 1] - middle[1]) / PI
        z = p[:, 2] - p[:, 1] * 0.8  # what stands up goes to the back
        low, high = body.points[np.unique(faces), 2].min(), body.points[np.unique(faces), 2].max()
        return np.stack([0.5 + 0.5 * a, np.clip((z - (low - 0.5)) / (high - low + 0.5), 0, 1)], axis=1)

    def corners(points, triangles_):
        uv = lay(points)[triangles_]
        for face in uv:
            if face[:, 0].max() - face[:, 0].min() > 0.5:
                face[face[:, 0] < 0.5, 0] = 1 if (face[:, 0] > 0.5).sum() * 2 >= len(face) else face[face[:, 0] < 0.5, 0]
                if face[:, 0].max() - face[:, 0].min() > 0.5:
                    face[face[:, 0] > 0.5, 0] = 0
        return uv

    low, low_faces, _, _ = simplify(body.points, faces, None, triangles)
    low, uv, low_faces, _ = split_corners(low, low_faces, corners(low, low_faces))
    used = np.unique(faces)
    index = np.full(len(body.points), -1)
    index[used] = np.arange(len(used))
    fine, fine_faces = body.points[used], index[faces]
    fine, fine_uv, fine_faces, _ = split_corners(fine, fine_faces, corners(fine, fine_faces))
    return Patch(low, uv, low_faces, size, paint, fine=(fine, fine_uv, fine_faces, {}))


def torn(row, amount, seed, falls=(0, -1, 0)):
    """An edge that has come apart: every point hangs a different way down."""
    rng = np.random.default_rng(seed)
    by = rng.random(len(row)) ** 1.6 * amount
    by[-1] = by[0]
    return row + np.asarray(falls, dtype=float) * by[:, None]


def long_skirt(s, paint, top, low, n=20, grow=0.05, flare=0.15, deep=0.04, waves=6, front=(), rip=0.0, seed=1, layer=None, inside=2, steps=6, back=0.0, slim=0.0, knees=0.0):
    """From the waist to `low`, over the legs. Hangs from the widest place of the hips. knees: more room for them."""
    angles = around(n, front)
    axis = np.array([0, 0, (s.axis[2] + s.body.joints["LeftHip"][2]) / 2])
    spots = [((0, y, axis[2]), 0.0) for y in np.linspace(top, s.hip - 0.12, 4)]
    r = tailor.rings_of(s.trunk, spots, angles, 4 * s.u, limit=lambda o, d: np.full(len(d), 2.6 * s.u)) + grow
    rows = list(tailor.place(spots, angles, r))
    widest = np.maximum(r[-1], r[-1].mean() * 0.9)
    for y in np.linspace(s.hip - 0.12, low, steps)[1:]:
        t = (s.hip - 0.12 - y) / (s.hip - 0.12 - low)
        ring = widest * (1 + flare * t) * (1 - slim * (1 - t) * np.sin(angles) ** 2) + deep * t * np.cos(angles * waves + 0.8 + 0.6 * np.sin(angles * 2 + seed))
        ring += knees * bump(t, 0.6, 0.62) * np.maximum(np.cos(angles), 0) ** 0.6
        rows.append(np.array([0, y, axis[2] + back * t]) + outward(angles) * ring[:, None])
    rows = np.array(rows)
    if layer is not None:
        share = (rows[..., 1].mean(axis=1) - low) / (top - low)
        for i, t in enumerate(share):
            rows[i] += outward(angles) * layer(angles, t)[:, None]
    if rip:
        rows[-1] = torn(rows[-1], rip, seed)
    for i, _ in enumerate(spots):
        rows[i] = (rows[i] - axis * (0, 0, 1)) * np.stack([1 - slim * np.sin(angles) ** 2, 1 + 0 * angles, 1 + 0 * angles], axis=1) + axis * (0, 0, 1)
    if inside:  # seen from below and through the opening
        middle = np.array([0, 0, axis[2]])
        flat = np.array([1, 0, 1])
        inner = [rows[i] - (rows[i] - middle) * flat * k for i, k in ((-1, 0.03), (-4, 0.08))[:inside]]
        rows = np.concatenate([rows, inner])
    return sheet(rows, paint)


# --------------------------------------------------------------------------------------------- the Late Checkout


def late_checkout():
    """He waited to pay for his room, and nobody came. A trench coat that is far too long, a hood, a sample case."""
    body = Human(
        1, 0.7, muscle=0.35, weight=0.22, height=0.9, tall=6.25, head=0.98,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 0.8, "chin/chin-height-incr": 0.5, "head/head-scale-vert-incr": 0.35, "mouth/mouth-angles-down": 0.4, "neck/neck-scale-vert-incr": 0.8,
              "mouth/mouth-upperlip-volume-decr": 0.6, "mouth/mouth-lowerlip-volume-decr": 0.5},
        curl={"Left": 58, "Right": 12}, thumb=16,
    )
    body.moods.clear()  # nobody ever sees them blink or speak
    p, s, head = person("LateCheckout", body)
    beige, lining, ink = (142, 124, 92), (54, 46, 36), (34, 34, 38)

    def under_the_hood(c):  # only the mouth and the chin ever come out of the dark
        cold(c, 1)
        up = smooth(c.at[1], c.mouth_y + 0.1, c.nose_y + 0.35)
        side = smooth(np.abs(c.at[0]), 0.75, 1.2)
        c.coat(rgb(7, 7, 8), np.maximum(up, side) * 0.985, rough=0.95)

    p.add("Head", *head.patch(face_paint(DEAD, lips=(104, 92, 92), brows=(40, 38, 36), old=1.0, bags=1.0, red=0.0, spots=0.2, stubble=0.45, stubble_colour=(84, 86, 86), wet=0.6, pale=0.4, seed=31, also=under_the_hood), triangles=430))

    def coat(c, seed=0):
        cloth(c, beige, seed=930 + seed, weave=0.0014, uneven=0.16, rough=0.72)
        c.dirt(0.5, rgb(58, 50, 38), 2.2, 931 + seed)
        # Dirt has gone up from the hem for years, where rain has come down
        c.coat(rgb(46, 40, 32), (1 - smooth(c.y, 0.9, 2.6)) * (0.35 + 0.5 * noise(c.p, 4, 932 + seed, 4)), rough=0.9)
        soaked(c, 0.32, seed)

    # The hood: deep, and heavy enough to fall forward
    g = head.gap
    opening = 0.7
    edge = lambda a: float(np.interp(abs(a), [0, opening * 0.7, opening, opening + 0.4, PI], [36, 26, 2, -62, -62]))
    thick = lambda a, t: 0.14 + 0.1 * float(smooth(abs(a), 2.0, 3.0)) + 0.05 * math.cos(a)
    rows = hair(head, body, coat, edge, thick, n=18, m=7, edge=0.0).grid[0].copy()
    rows[-1] = rows[-2] + (rows[-1] - rows[-2]) * 0.5
    turn = np.arctan2(rows[-1][:, 0], -(rows[-1][:, 2] - head.centre[2]))
    ahead = np.maximum(np.cos(turn * 0.8), 0) ** 0.8
    for i, k in ((-1, 1.0), (-2, 0.7), (-3, 0.38), (-4, 0.14)):  # over the forehead, and in front of the cheeks
        rows[i] += np.stack([0 * ahead, -0.13 * k * ahead * np.cos(turn), -0.24 * k * ahead], axis=1)
    inner = rows[1:] - (rows[1:] - head.centre) / np.linalg.norm(rows[1:] - head.centre, axis=2, keepdims=True) * 0.035
    # Behind the cheeks it comes down over the collar
    behind = smooth(np.abs(turn), opening - 0.1, opening + 0.75)
    out = np.stack([np.sin(turn), 0 * turn, -np.cos(turn)], axis=1)
    fall = [rows[-1] + out * (0.02 + k * behind)[:, None] + np.stack([0 * turn, -down * behind, 0 * turn], axis=1) for down, k in ((0.2, 0.0), (0.46, 0.13))]
    inner = np.concatenate([inner, [fall[0] - out * 0.03]])
    rows = np.concatenate([rows, fall])
    black = lambda c: (c.coat(rgb(*lining) * 0.3, rough=0.95), c.tint(1.5, 1 - smooth(c.v, 0.0, 0.12)))
    p.add("Head", sheet(rows, lambda c: (coat(c, 3), drape(c, 0.022, 935), c.tint(0.62, bump(c.v, 0.05, 0.02)))), sheet(inner, black, 0.3, flip=True), sheet(np.array([rows[-2], inner[-1]]), coat))

    low, at = s.waist - 0.02, 0.2
    front, grow = layered(at, 0.02, 0.1)

    def chest(c):
        cloth(c, ink, seed=940)  # a dark shirt, and a tie nobody has loosened
        tie = stripe(c.x, 0, 0.1 + 0.05 * smooth(-c.y, -s.neck[1] + 0.2, -s.waist)) * smooth(-c.n[..., 2], 0, 0.3)
        c.coat(rgb(50, 28, 27), tie, rough=0.6)
        outer = open_front(at)(c)
        keep = c.colour.copy(), c.rough.copy(), c.height.copy()
        coat(c, 5)
        drape(c, 0.03, 941)
        folds(c, bump(c.y, s.waist, 0.5), 0.028, 942, 5)
        c.colour, c.rough, c.height = mix(keep[0], c.colour, outer), mix(keep[1], c.rough, outer), mix(keep[2], c.height, outer)
        c.tint(0.45, bump(np.abs(c.angle), at + 0.02, 0.05))
        # The flap over one shoulder, and two rows of buttons
        flap = smooth(c.x, 0.12, 0.13) * smooth(c.y, s.shoulder - 0.9 * s.u, s.shoulder - 0.88 * s.u) * smooth(-c.n[..., 2], -0.2, 0.0)
        c.lift(0.014 * flap)
        c.tint(0.6, bump(c.y, s.shoulder - 0.9 * s.u, 0.02) * smooth(c.x, 0.12, 0.13) * smooth(-c.n[..., 2], 0, 0.2))
        for x in (-0.31, 0.31):
            for y in np.linspace(low + 0.2, s.shoulder - 0.75 * s.u, 3):
                button(c, x, y, 0.036, (38, 30, 24), 0.35, mask=outer)

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.02, n=18), s.throat(dead_skin(2, light=0.66)))
    p.add("UpperTorso", collar(s, lambda c: (coat(c, 8), c.tint(0.92)), gap=0.42, wide=0.09, down=0.12, point=0.2, fall=0.3, spread=0.14))

    hem = 0.98

    def tails(c):
        coat(c, 5)
        drape(c, 0.036, 941)
        c.tint(0.42, bump(np.abs(c.angle), at + 0.05, 0.06))
        c.coat(rgb(13, 12, 12), 1 - smooth(np.abs(c.angle), at + 0.005, at + 0.03), rough=0.95)  # the dark between both sides
        inside = 1 - smooth(c.v, 0.2, 0.21)
        c.coat(rgb(*lining) * 0.5, inside, rough=0.95)
        belt_ = stripe(c.y, s.waist - 0.12, 0.13, 0.005) * (1 - inside)
        c.lift(0.02 * belt_)
        c.tint(0.72, (bump(c.y, s.waist - 0.05, 0.018) + bump(c.y, s.waist - 0.19, 0.018)) * (1 - inside))
        for x in (-0.33, 0.33):
            button(c, x, s.hip - 0.1, 0.036, (38, 30, 24), 0.35)

    p.add("LowerTorso", long_skirt(s, tails, s.waist + 0.1, hem, n=18, grow=0.1, flare=0.36, deep=0.05, front=front, rip=0.10, seed=3, slim=0.2, layer=lambda a, t: np.where(np.abs(a) > at + 0.02, 0.0, -0.2), back=0.05))
    # The belt hangs open at both sides
    strap = lambda c: (coat(c, 12), c.tint(0.85))
    for x, long in ((-0.34, 0.95), (0.36, 0.7)):
        z = s.axis[2] - 0.62
        p.add("LowerTorso", slab((x, s.waist - 0.12 - long / 2, z), (-1, 0, 0), (0, 1, 0), 0.1, long, 0.02, strap))
    # Straps on the shoulders
    for side, sign in (("Left", -1), ("Right", 1)):
        top = body.joints[side + "Shoulder"]
        p.add("UpperTorso", slab((top[0] - 0.2 * sign, top[1] + 0.245, top[2]), (sign, -0.32, 0), (0, 0, -1), 0.36, 0.13, 0.03, strap))

    def cuff(c, end):
        k = stripe(c.y, end + 0.22, 0.09)
        c.lift(0.016 * k)
        c.tint(0.66, bump(c.y, end + 0.275, 0.016) + bump(c.y, end + 0.165, 0.016))
        button(c, body.joints["LeftWrist"][0], end + 0.22, 0.026, (38, 30, 24))

    long_sleeves(p, s, lambda c: coat(c, 14), 0.095, 0.06, cuff=cuff, up=-0.04)
    trousers_and_boots(p, s, lambda c, knee: (cloth(c, (32, 32, 34), seed=950), soaked(c, 0.3, 9)), leather((36, 27, 23), 951, 0.35, 0.6, mud=0.6, lace=(22, 18, 16)), grow=0.035, wide=0.06, muddy=0.8, mud=(44, 38, 30), top=s.waist - 0.02, shoe=dict(shaft=0.06), hidden=0.17)
    for number, side in enumerate(SIDES):
        paint = hand_paint(DEAD, 1.0, 0.2, red=0.0, seed=952 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), cold(c, 20 + k)), triangles=230))
    # The case with his samples. He never lets go of it
    hide = lambda c: (leather((64, 40, 28), 955, 0.5, 0.8, mud=0.4)(c), soaked(c, 0.3, 11), c.coat(rgb(36, 24, 18), bump(c.u, 0, 0.09) + bump(c.u, 1, 0.09) + bump(c.v, 0, 0.13) + bump(c.v, 1, 0.13)))
    brass = lambda c: (c.coat(rgb(128, 104, 60), rough=0.4, metal=0.85), c.dirt(0.6, rgb(60, 66, 48), 20, 956))
    grip = body.joints["LeftWrist"] + np.array([0.06, -0.44, -0.02])
    p.add("LeftHand", slab(grip + (0, -0.56, 0), (0, 0, 1), (0, 1, 0), 1.28, 0.86, 0.34, hide, bend=None))
    p.add("LeftHand", tube([grip + (0, -0.15, -0.17), grip + (0, 0.0, -0.12), grip + (0, 0.0, 0.12), grip + (0, -0.15, 0.17)], 0.03, leather((40, 26, 20), 957, 0.4, 0.4), n=5))
    for z in (-0.36, 0.36):
        p.add("LeftHand", slab(grip + (-0.18, -0.26, z), (0, 0, 1), (0, 1, 0), 0.12, 0.15, 0.03, brass))
    return p


# --------------------------------------------------------------------------------------------- the Vacancy


def vacancy():
    """The guest who had Room 14 before it was given away. Wet hair, a cardigan that moths have been at, no shoes."""
    body = Human(
        0, 0.5, {"caucasian": 0.6, "asian": 0.4}, muscle=0.3, weight=0.12, height=0.62, tall=5.35, head=1.0, arms=0.52,
        face={"both/cheek/*-cheek-volume-decr": 0.8, "neck/neck-scale-vert-incr": 0.4},
        curl={"Left": 9, "Right": 14}, thumb=6,
    )
    body.moods.clear()  # nobody ever sees them blink or speak
    p, s, head = person("Vacancy", body)
    black, slip, wool = (20, 18, 18), (96, 88, 74), (40, 37, 36)
    low_hair, edge = sides_down(44, 36, 0, -30)

    def behind_hair(c):
        cold(c, 3)
        c.coat(rgb(8, 8, 9), 0.86 * smooth(c.at[1], -3.0, -0.6), rough=0.9)

    p.add("Head", *head.patch(face_paint(DEAD, lips=(96, 88, 90), brows=black, old=0.2, bags=1.2, red=0.0, spots=0.0, scalp=black, hairline=edge(head), wet=0.7, pale=0.4, seed=32, also=behind_hair), triangles=560))
    strands = hair_paint(black, (58, 54, 52), 0.2, 0.5, flow=(52, 1.6), wet=0.3, seed=33, edge=0.0)
    # The head hangs down, and hair falls straight all the same: in the head's own axes that is down and forward
    g, bowed = head.gap, math.radians(34)
    fall = np.array([0, -math.cos(bowed), -math.sin(bowed)])
    skull = body.tree(body.faces("body", body.part_weight("head", "neck_01") > 0.3))
    top = head.centre + (0, 0.1 * g, 0)

    def on_skull(a, up, off):
        d = tailor.tilt(a, math.radians(up))
        r = np.array([tailor.reach(skull, top, d[i : i + 1], 3 * g)[0] for i in range(len(a))])
        r = np.where(np.isnan(r), np.nanmean(r), r)
        return top + d * (r + off)[:, None], d * (1, 0, 1)

    def curtain(first, last, n, off, long, rip, seed, last_up=8.0, backs=True, sticks=0.2):
        """A sheet of wet strands over the skull, and from there straight down."""
        a = np.linspace(first, last, n)
        rng = np.random.default_rng(seed)
        wave = 0.028 * np.cos(a * 13 + seed) + 0.03 * (rng.random(n) - 0.5)
        rows, d = [], None
        for up in np.linspace(86, last_up, 4):
            row, d = on_skull(a, up, off + 0.012)
            rows.append(row + d * (wave * (1 - up / 90))[:, None])
        start = rows[-1]
        for t in (0.25, 0.55, 0.8, 1.0):
            rows.append(start + fall * (long * t) + d * (wave * (1 + 2 * t) - sticks * t)[:, None])
        rows = np.array(rows)
        rows[-1] = torn(rows[-1] - (rows[-1] - rows[-1].mean(axis=0)) * 0.12, rip, seed, fall)
        made = [sheet(rows, strands)]
        if backs:
            made.append(sheet(rows[3:] - d * 0.03, strands, 0.4, flip=True))
            made[-1].hollow = True
        return made

    p.add("Head", *curtain(PI, 1.5, 7, 0.05, 1.0, 0.35, 3, -4, False, 0.0), *curtain(-1.5, -PI, 7, 0.05, 1.05, 0.35, 4, -4, False, 0.0))
    p.add("Head", *curtain(1.62, 0.06, 9, 0.06, 1.3, 0.5, 1), *curtain(0.14, -1.62, 9, 0.085, 1.5, 0.6, 2))
    for a, long in ((0.75, 1.9), (0.3, 2.0), (-0.45, 2.15), (-0.95, 1.8)):  # and a few that hang alone
        start, d = on_skull(np.array([a]), 20, 0.09)
        start, d = start[0], d[0]
        side = np.array([d[2], 0, -d[0]]) * 0.05 * math.copysign(1, a)
        p.add("Head", tube([start, start + fall * long * 0.4 + side, start + fall * long * 0.75 - side - d * 0.05, start + fall * long - d * 0.12], [0.022, 0.028, 0.02, 0.005], strands, n=3, caps=False))

    def knit(c, k=None, seed=0):
        cloth(c, wool, k, seed=960 + seed, weave=0.0, rough=0.97, uneven=0.2)
        u, v = c.su / 0.05, c.sv / 0.042
        loops = np.abs(((v + np.abs((u % 1) - 0.5) * 1.2) % 1) - 0.5) * 2
        c.lift(0.007 * loops, k)
        c.tint(0.8 + 0.36 * loops, k)
        soaked(c, 0.25, 30 + seed)

    def moths(c, k, under, seed):
        """Holes with loose threads across them, and what is under them."""
        spots = noise(c.p, (3.4, 2.6, 3.4), 970 + seed, 3, 0.55)
        hole = smooth(spots, 0.665, 0.685) * k
        c.lift(-0.02 * hole)
        c.coat(under, hole, rough=0.75)
        c.tint(0.5, bump(spots, 0.668, 0.012) * k)
        c.coat(rgb(*wool) * 0.8, hole * smooth(np.sin(c.su * 150 + 3 * noise(c.p, 9, 971, 2)), 0.6, 0.9))

    low, at = s.hip + 0.04, 0.5
    front, grow = layered(at, 0.02, 0.1)

    def dress(c, seed=0):
        cloth(c, slip, seed=965 + seed, weave=0.001, uneven=0.2, rough=0.85)
        c.dirt(0.7, rgb(46, 38, 30), 2.4, 966 + seed)
        c.coat(rgb(40, 34, 28), (1 - smooth(c.y, 1.0, 2.2)) * (0.3 + 0.6 * noise(c.p, 5, 967 + seed, 4)))
        soaked(c, 0.35, 40 + seed)

    def chest(c):
        dress(c)
        scoop = (1 - smooth(np.hypot(c.x * 1.1, c.y - s.neck[1] + 0.05), 0.36, 0.37)) * smooth(-c.n[..., 2], -0.1, 0.2)
        c.coat(rgb(*DEAD) * 0.8, scoop, rough=0.5)
        for x in (-0.1, 0.1):  # ribs and collar bones
            c.tint(0.8, bump(np.abs(c.y - s.neck[1] + 0.12 + np.abs(c.x) * 0.25), 0, 0.03) * scoop)
        outer = open_front(at)(c)
        knit(c, outer)
        moths(c, outer, rgb(*slip) * 0.45, 1)
        drape(c, 0.03, 968, outer)
        folds(c, bump(c.y, s.waist, 0.6), 0.024, 969, 5, outer)
        c.tint(0.5, bump(np.abs(c.angle), at + 0.02, 0.045))

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.0, n=18), s.throat(dead_skin(4, light=0.66)))

    def below(c):
        knit(c, None, 6)
        moths(c, c.everywhere, rgb(*slip) * 0.45, 4)
        c.tint(0.45, bump(np.abs(c.angle), at + 0.05, 0.05))
        c.tint(0.4, 1 - smooth(c.v, 0.3, 0.32))

    p.add("LowerTorso", long_skirt(s, below, s.hip + 0.14, s.hip - 0.36, n=18, grow=0.095, flare=0.1, deep=0.03, front=front, rip=0.3, seed=5, steps=4, slim=0.03, inside=1, layer=lambda a, t: np.where(np.abs(a) > at + 0.02, 0.0, -0.3)))

    def sleeve(c):
        knit(c, None, 3)
        moths(c, c.everywhere, rgb(*DEAD) * 0.62, 2)

    long_sleeves(p, s, sleeve, 0.075, 0.05, up=-0.05)
    hem = 0.86
    ragged = lambda c: (dress(c, 5), drape(c, 0.03, 972), c.tint(0.4, 1 - smooth(c.v, 0.28, 0.3)))
    p.add("LowerTorso", long_skirt(s, ragged, s.waist + 0.06, hem, n=20, grow=0.015, flare=0.14, deep=0.06, waves=7, rip=0.42, seed=6, slim=0.16, knees=0.2))
    for number, side in enumerate(SIDES):
        p.add(side + "UpperLeg", s.upper_leg(side, dead_skin(6 + number), -0.13, skin=True, n=8, steps=4))
        shin = dead_skin(8 + number)
        p.add(side + "LowerLeg", s.lower_leg(side, lambda c, shin=shin: (shin(c), c.dirt(0.7, rgb(50, 42, 34), 4, 973, 1 - smooth(c.y, 0.3, 1.1))), lambda t: -0.13 * (1 - smooth(t, 0.1, 0.5)), skin=True, n=10, steps=6))
        sole = dead_skin(10 + number)
        p.add(side + "Foot", foot(body, side, lambda c, sole=sole: (sole(c), c.dirt(0.95, rgb(44, 37, 30), 5, 974, 1 - 0.6 * smooth(c.y, 0.05, 0.3)), c.coat(rgb(36, 31, 26), 1 - smooth(c.y, 0.02, 0.09)))))
        paint = hand_paint(DEAD, 0.8, 0.35, red=0.0, seed=975 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), cold(c, 24 + k)), triangles=260))
    return p


# --------------------------------------------------------------------------------------------- Bay Three


def bay_three():
    """The mechanic who was in Bay 3 when it was closed. He is still at work. He crouches, so his body is made for it."""
    body = Human(
        1, 0.6, muscle=0.5, weight=0.2, height=0.5, tall=5.5, head=1.04,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 0.7, "both/eyes/*-eye-bag-incr": 1.0, "both/eyes/*-eye-bag-in": 0.6, "both/eyes/*-eye-eyefold-down": 0.4, "nose/nose-hump-incr": 0.3, "mouth/mouth-angles-down": 0.6,
              "eyebrows/eyebrows-trans-down": 0.5, "face/eyeBlinkLeft": 0.42, "face/eyeBlinkRight": 0.42},
        curl={"Left": 10, "Right": 50}, thumb=20,
    )
    body.moods.clear()  # nobody ever sees them blink or speak
    p, s, head = person("BayThree", body)
    black, steel_blue = (26, 24, 24), (62, 72, 84)
    low_hair, edge = sides_down(34, 26, 0, -22)

    def sockets(c):
        cold(c, 5)
        for sign in (-1, 1):
            c.coat(rgb(24, 24, 28), 0.8 * (1 - smooth(np.hypot((c.at[0] - 0.5 * sign) / 0.42, (c.at[1] + 0.05) / 0.3), 0.55, 1.2)))
        c.dirt(0.6, rgb(26, 24, 24), 7, 980)

    p.add("Head", *head.patch(face_paint(DEAD, lips=(96, 86, 86), brows=black, brow=1.0, brow_wide=1.1, stubble=0.6, stubble_colour=(70, 72, 74), old=0.9, bags=1.4, red=0.1, spots=0.2, scalp=black, hairline=edge(head), wet=0.7, pale=0.4, seed=35, also=sockets), triangles=900), *head.eyes((74, 80, 86), white=(104, 102, 98), red=0.5, down=9))
    wet_hair = hair_paint(black, (62, 60, 60), 0.25, 0.48, flow=(40, 2), wet=0.3, seed=36)
    p.add("Head", hair(head, body, wet_hair, low_hair, lambda a, t: 0.05 + 0.025 * math.sin(a * 5 + 1), density=0.8, n=18, m=6, edge=0.35))
    g = head.gap
    for x, long in ((-0.95, 1.2), (-0.55, 1.5), (-0.15, 1.2), (0.3, 1.45), (0.75, 1.1), (1.05, 1.4)):  # stuck to his forehead
        a = x * 0.62
        d = np.array([math.sin(a), 0, -math.cos(a)])
        start = head.centre + d * 1.34 * g + (0, 1.32 * g, 0)
        p.add("Head", tube([start, start + d * 0.14 * g + (0, -0.45 * long * g, 0), start + d * 0.1 * g + (0.05 * g, -0.95 * long * g, 0)], [0.03, 0.028, 0.005], wet_hair, n=4, caps=False))

    def overall(c, seed=0):
        cloth(c, steel_blue, seed=985 + seed, weave=0.002, uneven=0.18)
        c.coat(rgb(*steel_blue) * 1.5 + 0.03, smooth(noise(c.p, 3, 986 + seed, 4), 0.56, 0.8) * 0.35)
        c.dirt(0.75, rgb(30, 27, 25), 2.4, 987 + seed)
        c.coat(rgb(86, 58, 38), smooth(noise(c.p, 4, 988 + seed, 4), 0.62, 0.76) * 0.5)
        soaked(c, 0.3, 50 + seed)

    def rips(c, spots, seed):
        """Holes where cloth has worn through, at the given heights. Skin shows."""
        ragged = noise(c.p, 7, 990 + seed, 3)
        for x, y, z, r in spots:
            far = np.sqrt(((c.x - x) ** 2 + ((c.y - y) * 1.3) ** 2 + (c.z - z) ** 2)) + (ragged - 0.5) * 0.16
            hole = 1 - smooth(far, r - 0.012, r + 0.012)
            c.lift(-0.018 * hole)
            c.coat(rgb(*DEAD) * 0.72, hole, rough=0.45)
            c.tint(0.45, bump(far, r, 0.022))
            c.coat(rgb(156, 160, 160), bump(far, r + 0.03, 0.02) * smooth(noise(c.p, 40, 991, 2), 0.45, 0.7) * 0.7)  # threads

    def chest(c):
        overall(c)
        drape(c, 0.018, 992)
        folds(c, bump(c.y, s.waist, 0.4), 0.024, 993, 7)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        open_ = (1 - smooth(np.abs(c.x) - 0.16 * smooth(c.y, s.shoulder - 1.4 * s.u, s.neck[1] - 0.1), -0.005, 0.005)) * front * smooth(c.y, s.shoulder - 1.4 * s.u, s.shoulder - 1.35 * s.u)
        c.coat(rgb(*DEAD) * 0.62, open_, rough=0.45)
        c.tint(0.68, bump(np.abs(c.x), 0.045, 0.014) * front * (1 - open_))
        for sign in (-1, 1):
            pocket(c, sign * 0.36, s.shoulder - 0.7 * s.u, 0.32, 0.3, 0.92, flap=0.1)
        patch = (1 - smooth(np.maximum(np.abs(c.x + 0.36) - 0.1, np.abs(c.y - s.shoulder + 0.32 * s.u) - 0.05), -0.004, 0.004)) * front
        c.coat(rgb(110, 70, 48), patch)
        rips(c, [(0.52, s.waist + 0.35, s.axis[2] + 0.1, 0.12), (-0.3, s.shoulder - 0.3, s.axis[2] + 0.4, 0.13)], 1)

    p.add("UpperTorso", s.torso(chest, s.waist - 0.02, grow=0.045, n=18), s.throat(dead_skin(12, light=0.66)))
    p.add("UpperTorso", collar(s, lambda c: (overall(c, 9), c.tint(0.95)), gap=0.55, down=0.16, point=0.14, fall=0.18, spread=0.1))

    def seat(c):
        overall(c, 12)
        folds(c, smooth(-c.y, -(s.hip + 0.05), -(s.hip - 0.3)), 0.02, 994, 6)
        belt(c, s.waist - 0.12, 0.12, (40, 32, 26))

    p.add("LowerTorso", s.hips(seat, 0.05, n=16))
    j = body.joints
    for number, side in enumerate(SIDES):
        knee, hip = j[side + "Knee"], j[side + "Hip"]

        def thigh(c, k=number):
            overall(c, 14 + k)
            folds(c, np.maximum(bump(c.y, s.hip - 0.1, 0.35), bump(c.y, knee[1], 0.35)), 0.026, 995 + k, 6)
            rips(c, [(knee[0], knee[1] + 0.08, knee[2] - 0.36, 0.2 if k else 0.15)], 3 + k)

        def shin(c, k=number):
            overall(c, 18 + k)
            folds(c, bump(c.y, knee[1], 0.35), 0.024, 997 + k, 8)
            rips(c, [(knee[0], knee[1] - 0.1, knee[2] - 0.3, 0.17 if k else 0.12)], 5 + k)
            c.coat(rgb(38, 32, 27), (1 - smooth(c.y, 0.45, 1.1)) * 0.6)

        end = 0.52 if number else 0.4
        p.add(side + "UpperLeg", s.upper_leg(side, thigh, 0.055, n=11))
        p.add(side + "LowerLeg", s.lower_leg(side, shin, lambda t: 0.05 + 0.07 * (1 - t), low=end, extra=lambda row, angles, k=number: [torn(row, 0.2, 8 + k), row - (row - row.mean(axis=0)) * (0.2, 0, 0.2) + (0, 0.05, 0)], n=11))
        bare = dead_skin(14 + number)
        p.add(side + "LowerLeg", bare_shin(s, side, bare))
        sole = dead_skin(16 + number)
        p.add(side + "Foot", foot(body, side, lambda c, sole=sole: (sole(c), c.dirt(0.95, rgb(30, 27, 25), 5, 999), c.coat(rgb(28, 25, 23), 1 - smooth(c.y, 0.02, 0.09)))))
        paint = hand_paint(DEAD, 1.0, 0.9, red=0.0, seed=1000 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), cold(c, 28 + k), c.dirt(0.7, rgb(24, 22, 22), 9, 1002 + k)), triangles=260))

    def sleeve(c):
        overall(c, 22)
        rips(c, [(j["RightElbow"][0], j["RightElbow"][1] + 0.35, j["RightElbow"][2] - 0.3, 0.16), (j["LeftElbow"][0], j["LeftElbow"][1] - 0.2, j["LeftElbow"][2] + 0.24, 0.13)], 7)

    long_sleeves(p, s, sleeve, 0.06, 0.03, cuff=simple_cuff(), up=0.05)
    # The wrench he taps on the floor
    grip = j["RightWrist"] + np.array([-0.06, -0.44, -0.1])
    rusty = lambda c: (STEEL(c), c.dirt(0.8, rgb(92, 54, 34), 8, 1004))
    p.add("RightHand", slab(grip + (0, 0, -0.16), (0, 1, 0), (0, 0, -1), 0.08, 1.02, 0.04, rusty), slab(grip + (0, 0, -0.72), (0, 1, 0), (0, 0, -1), 0.2, 0.18, 0.06, rusty), slab(grip + (0, 0, 0.36), (0, 1, 0), (0, 0, -1), 0.14, 0.12, 0.05, rusty))
    return p


def bare_shin(s, side, paint):
    """The bare leg that comes out of a torn trouser leg."""
    rows, _, _ = s._limb(s.skin, side, "Knee", "Ankle", lambda o, d: np.full(len(d), s.u), paint, 0.0, 8, 6, 0, 1.0, most=1.2)
    return sheet(rows[2:], lambda c: (paint(c), c.dirt(0.8, rgb(40, 34, 28), 4, 998)))


GHOSTS = {"LateCheckout": late_checkout, "Vacancy": vacancy, "BayThree": bay_three}
ATLASES = {name: dict(size=1024, person=make) for name, make in GHOSTS.items()}
