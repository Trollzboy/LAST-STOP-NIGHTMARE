"""The three creatures of Last Stop. Each waited so long beside one thing that it took its shape. See docs/CAST.md.

Cloth, vinyl, brass, copper and dry skin: nobody here is wounded, and nothing bleeds. They are seen from the dark, so
the outline comes first: the long neck with its keys, the two glasses, the box that is carried.

A body is modelled standing straight, but what hangs from it is made for the way it stands in the game (MotionConfig):
STOOP is how far its chest leans there (Hunch), SQUAT how low it is (Bend).
"""

import math

import numpy as np

import tailor
from art import Card
from anatomy import base, face_paint, hand, hand_paint, simplify, skin_paint
from ghosts import foot, long_skirt, soaked, torn
from human import Human, about
from people import SIDES, belt, button, cloth, collar, drape, folds, leather, person, pocket, trousers_and_boots, turn_under
from tailor import PI, Patch, around, ball, bump, mix, noise, outward, rgb, ridges, sheet, slab, smooth, stripe, tube

STOOP = {"Keykeeper": 36, "PayphoneCarrier": 58}
SQUAT = 0.36  # and how much lower the hips of the last are, in leg lengths
DRY = (150, 134, 114)  # skin like old paper


def fall_of(name):
    """Straight down, for something that hangs from the chest of somebody who stoops."""
    a = math.radians(STOOP[name])
    return np.array([0, -math.cos(a), -math.sin(a)])


# --------------------------------------------------------------------------------------------- surfaces


def dry(c, seed=0, dark=1.0):
    """Skin that has dried out over the years: fine lines, tendons, no blood under it."""
    c.lift(0.012 * smooth(ridges(c.p, (9, 1.5, 9), 1100 + seed, 2), 0.35, 0.95))
    c.tint(0.84 + 0.3 * smooth(ridges(c.p, (9, 1.5, 9), 1100 + seed, 2), 0.1, 0.9))
    lines = smooth(ridges(c.p, (5, 26, 5), 1101 + seed, 2), 0.6, 0.98)
    c.lift(-0.005 * lines)
    c.tint(1 - 0.24 * lines)
    c.coat(rgb(96, 82, 68), smooth(noise(c.p, 3.2, 1102 + seed, 5), 0.5, 0.82) * 0.55)
    c.rough = np.clip(c.rough + 0.16, 0, 0.92)
    c.tint(dark)


def dry_skin(seed=0, tone=DRY, dark=1.0):
    paint = skin_paint(tone, 1.0, seed=1110 + seed)
    return lambda c: (paint(c), dry(c, seed, dark))


def foam(c, mask, seed=0):
    """What is inside a seat: yellow, crumbling, brown where it is oldest."""
    lumps = noise(c.p, 13, 1120 + seed, 3)
    colour = mix(np.broadcast_to(rgb(138, 112, 70), (*lumps.shape, 3)), rgb(80, 60, 38), smooth(noise(c.p, 4, 1121 + seed, 3), 0.4, 0.75))
    c.coat(colour * (0.62 + 0.72 * lumps)[..., None], mask, rough=1.0)
    c.lift(0.03 * (lumps - 0.5), mask)


def vinyl(c, colour, seed=0, holes=0.0, worn=0.6, tufts=None, mask=None, whole=None):
    """The cover of a booth: shiny where it is whole, cracked everywhere, and torn open down to the foam.

    tufts   (places along something in studs, how far apart): the sewn channels of a backrest
    whole   where it has not been torn, from 0 to 1
    """
    k = c.everywhere if mask is None else mask
    tone = 0.78 + 0.44 * noise(c.p, 2.6, 1130 + seed, 4)
    c.coat(rgb(*colour) * tone[..., None], k, rough=0.36, metal=0)
    if tufts:
        along, wide = tufts
        near = np.abs(((along / wide) % 1) - 0.5) * 2  # 1 at a seam
        c.lift(0.05 * (1 - near**3), k)
        c.tint(0.5, smooth(near, 0.86, 0.99) * k)
    # Cracks run in nets, closer together where it was sat on
    much = smooth(noise(c.p, 1.7, 1131 + seed, 3), 0.66 - 0.4 * worn, 0.92 - 0.3 * worn)
    net = np.maximum(ridges(c.p, 8, 1132 + seed, 1), ridges(c.p + 3, (6, 13, 6), 1133 + seed, 1))
    crack = smooth(net, 0.93, 0.985) * much * k
    c.lift(-0.012 * crack)
    c.coat(rgb(122, 106, 82), crack * 0.6, rough=0.95)
    rub = smooth(noise(c.p, 9, 1134 + seed, 4), 0.6, 0.85) * k
    c.coat(rgb(*colour) * 1.35 + 0.035, rub * 0.35 * worn, rough=0.62)
    c.dirt(0.45, rgb(30, 24, 21), 2.4, 1135 + seed, k)
    if holes:
        far = noise(c.p, 1.9, 1136 + seed, 4, 0.55) - (0 if whole is None else 0.4 * whole)
        edge = 0.72 - 0.2 * holes
        gone = smooth(far, edge, edge + 0.012) * k
        c.lift(0.03 * bump(far, edge - 0.012, 0.03) * k)  # the torn edge curls up
        c.coat(rgb(*colour) * 1.4 + 0.05, bump(far, edge - 0.006, 0.014) * k * 0.6, rough=0.9)
        foam(c, gone, seed)
        c.tint(0.55, bump(far, edge + 0.012, 0.02) * k)


def rusty(colour, metal=0.8, rust=0.6, rough=0.42, seed=0, scale=5):
    """Painted or plain metal that rain has been at."""

    def paint(c):
        c.coat(rgb(*colour), rough=rough, metal=metal)
        c.tint(0.76 + 0.48 * noise(c.p, scale * 1.4, 1140 + seed, 4))
        spots = smooth(noise(c.p, scale, 1141 + seed, 5, 0.62), 0.66 - 0.24 * rust, 0.8 - 0.16 * rust)
        rusted = mix(np.broadcast_to(rgb(112, 62, 34), (*spots.shape, 3)), rgb(58, 34, 24), noise(c.p, scale * 3, 1142 + seed, 3))
        c.coat(rusted, spots, rough=0.95, metal=0.1)
        c.lift(0.012 * spots * noise(c.p, 30, 1143 + seed, 2))

    return paint


def verdigris(seed=0):
    """Old copper: brown where hands have been, green everywhere else."""

    def paint(c):
        c.coat(rgb(122, 74, 48), rough=0.42, metal=0.85)
        c.tint(0.7 + 0.6 * noise(c.p, 11, 1150 + seed, 4))
        green = smooth(noise(c.p, 4.6, 1151 + seed, 5, 0.6), 0.4, 0.6)
        c.coat(mix(np.broadcast_to(rgb(86, 128, 108), (*green.shape, 3)), rgb(48, 84, 74), noise(c.p, 16, 1152 + seed, 3)), green * 0.92, rough=0.92, metal=0.1)
        c.lift(0.008 * green)

    return paint


def damp(c, colour=(78, 82, 70), seed=0):
    """Cloth that never dries: heavy, dark towards its edge, with a green bloom on it."""
    cloth(c, colour, seed=1160 + seed, weave=0.003, uneven=0.24, rough=0.82)
    c.coat(rgb(58, 70, 50), smooth(noise(c.p, 3.4, 1161 + seed, 4), 0.52, 0.8) * 0.5)
    c.dirt(0.55, rgb(34, 32, 27), 2.6, 1162 + seed)
    soaked(c, 0.4, 60 + seed)


# --------------------------------------------------------------------------------------------- pieces


def plate(middle, right, up, outline, thick, paint, size=None):
    """A flat piece with any outline of an even number of corners, seen from both sides. The outline goes round, in
    studs, against the clock as seen from the side it faces."""
    right, up = (np.asarray(v, dtype=float) / np.linalg.norm(v) for v in (right, up))
    out, outline = np.cross(right, up), np.asarray(outline, dtype=float)
    n, middle = len(outline), np.asarray(middle, dtype=float)
    low, high = outline.min(axis=0), outline.max(axis=0)
    flat = (outline - low) / (high - low)
    place = middle + outline[:, :1] * right + outline[:, 1:] * up
    points = np.concatenate([place + out * thick / 2, place - out * thick / 2] * 2)
    uv = np.concatenate([flat * (0.48, 0.96) + (0.01, 0.02), flat * (-0.48, 0.96) + (0.99, 0.02)])
    uv = np.concatenate([uv, uv])
    fan = [(i, i + 1, n - 2 - i, n - 1 - i) for i in range(n // 2 - 1)]
    faces = fan + [tuple(n + k for k in reversed(f)) for f in fan]
    faces += [(2 * n + i, 3 * n + i, 3 * n + (i + 1) % n, 2 * n + (i + 1) % n) for i in range(n)]
    return Patch(points, uv, faces, size or (2 * (high - low)[0], (high - low)[1]), paint)


def key_tag(at, down, face, long=0.3, colour=0):
    """The brass or green tag of a room key, hanging at `at`. face: which way its flat side looks."""
    down = np.asarray(down, dtype=float) / np.linalg.norm(down)
    right = np.cross(-down, face)
    w = long * 0.27
    outline = [(-w * 0.45, -long), (w * 0.45, -long), (w, -long * 0.62), (w, -long * 0.3), (w * 0.4, 0), (-w * 0.4, 0), (-w, -long * 0.3), (-w, -long * 0.62)]

    def paint(c):
        (rusty((170, 128, 62), 0.85, 0.42, 0.4, 7 + colour, 9) if colour % 3 else verdigris(9 + colour))(c)
        x, y = (c.u * 2 % 1) - 0.5, c.v
        c.coat(rgb(20, 16, 12), 1 - smooth(np.hypot(x * 0.7, y - 0.88), 0.06, 0.09))
        c.tint(0.45, bump(np.maximum(np.abs(x) * 1.1, np.abs(y - 0.45) * 1.15), 0.4, 0.05))
        for line in (0.56, 0.42):  # a number nobody can read any more
            c.tint(0.5, stripe(y, line, 0.07, 0.02) * (1 - smooth(np.abs(x), 0.16, 0.2)) * smooth(noise(c.p, 30, 1170 + colour, 2), 0.35, 0.55))

    return plate(at, right, -down, outline, 0.028, paint, size=(w * 5, long * 1.3))


def chain(points, r=0.03, seed=0):
    """Links, drawn on a thin square rod."""
    p = [np.asarray(q, dtype=float) for q in points]
    whole = sum(np.linalg.norm(b - a) for a, b in zip(p, p[1:]))

    def paint(c):
        rusty((92, 84, 76), 0.8, 0.5, 0.45, seed, 10)(c)
        link = np.abs(((c.v * whole / 0.085) % 1) - 0.5) * 2
        turned = np.floor(c.v * whole / 0.085) % 2
        c.coat(rgb(14, 12, 11), smooth(link, 0.72, 0.95) + 0.8 * (1 - smooth(np.abs((c.u * 4 % 1) - 0.5), 0.1, 0.24)) * turned * (1 - smooth(link, 0.4, 0.6)))

    return tube(p, r, paint, n=4, caps=False)


def hung(a, b, deep, down, n=7):
    """The points of something that hangs from a to b."""
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    return [a + (b - a) * t + down * deep * 4 * t * (1 - t) for t in np.linspace(0, 1, n)]


def coil(points, r=0.035, width=0.06, turns=14, seed=0, colour=(24, 24, 26), per_turn=5):
    """A telephone cord: a thin tube wound around a line."""
    p = np.array([np.asarray(q, dtype=float) for q in points])
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    out, last = [], None
    n = turns * per_turn
    for i in range(n + 1):
        at = t[-1] * i / n
        spot = np.array([np.interp(at, t, p[:, k]) for k in range(3)])
        ahead = np.array([np.interp(min(at + 0.05, t[-1]), t, p[:, k]) - np.interp(max(at - 0.05, 0), t, p[:, k]) for k in range(3)])
        ahead /= np.linalg.norm(ahead)
        side = np.cross(ahead, (0.3, 1, 0.2)) if last is None else last - ahead * (last @ ahead)
        side /= np.linalg.norm(side)
        last, other = side, np.cross(ahead, side)
        a = 2 * PI * i / per_turn
        out.append(spot + (side * math.cos(a) + other * math.sin(a)) * width)

    def rubber(c):
        c.coat(rgb(*colour), rough=0.5)
        c.tint(0.7 + 0.8 * noise(c.p, 7, 1180 + seed, 4))
        c.dirt(0.5, rgb(66, 62, 52), 6, 1181 + seed)

    return tube(out, r, rubber, n=3, density=0.45, caps=False)


def moved(patch, turn, about_, shift=(0, 0, 0)):
    """The same piece somewhere else: turned around a point, then shifted."""
    go = lambda p: (p - about_) @ np.asarray(turn).T + about_ + np.asarray(shift, dtype=float)
    fine = None if patch.fine is None else (go(patch.fine[0]), *patch.fine[1:])
    grid = None if patch.grid is None else (go(patch.grid[0].reshape(-1, 3)).reshape(patch.grid[0].shape), *patch.grid[1:])
    out = Patch(go(patch.points), patch.uv, patch.faces, patch.size, patch.paint, patch.density, grid=grid, fine=fine)
    return out


def skull(body, paint, triangles, size=(1.6, 1.3), below=0.12):
    """The head alone, without its neck, laid out round the middle of it. For somebody whose neck is not the usual one."""
    from anatomy import Head, split_corners

    head = Head(body)
    weight = body.part_weight("head")
    neck = body.joints["Neck"]
    keep = (weight > 0.5) & (body.points[:, 1] > neck[1] - below)
    faces = body.faces("body", keep)
    b = base()
    group = body._group("body")
    corner = b["uvs"][b["face_uvs"][group][keep[b["faces"][group]].all(axis=1)]]
    skin = faces[~((corner[..., 0].mean(axis=1) > 0.6) & (corner[..., 1].mean(axis=1) < 0.15))]
    low, low_faces, _, _ = simplify(body.points, skin, None, triangles)
    low, uv, low_faces, _ = split_corners(low, low_faces, head._corners(low, low_faces))
    used = np.unique(skin)
    index = np.full(len(body.points), -1)
    index[used] = np.arange(len(used))
    fine, fine_faces = body.points[used], index[skin]
    zero = np.zeros((len(fine), 1))
    fine, fine_uv, fine_faces, extra = split_corners(fine, fine_faces, head._corners(fine, fine_faces), {"lips": zero, "lids": zero})

    def whole(c):
        c.at = (c.p[..., 0] / head.gap, (c.p[..., 1] - head.eye[1]) / head.gap)
        c.gap, c.nose_y, c.mouth_y, c.mouth_x = head.gap, head.nose_y, head.mouth_y, head.mouth_x
        paint(c)

    return Patch(low, uv, low_faces, size, whole, fine=(fine, fine_uv, fine_faces, extra))


def shell(head, body, paint, line, thick, n=18, m=6, fold=0.0, seed=0):
    """Something stretched over the skull, down to line(angle) in degrees above its middle."""
    tree = body.tree(body.faces("body", body.part_weight("head") > 0.4))
    angles, centre = around(n), head.centre + (0, 0.1 * head.gap, 0)
    rows = []
    for i in range(m + 1):
        t = i / m
        up = np.radians([89 - (89 - line(a)) * t for a in angles])
        d = outward(angles) * np.cos(up)[:, None] + np.stack([up * 0, np.sin(up), up * 0], axis=1)
        r = tailor.reach(tree, centre, d, 4 * head.gap)
        r = np.where(np.isnan(r), np.nanmean(r) if np.isfinite(r).any() else 1.4 * head.gap, r)
        rows.append(centre + d * (r + np.array([thick(a, t) for a in angles]) + fold * t * np.cos(angles * 7 + seed))[:, None])
    rows = np.array(rows)
    rows[:, -1] = rows[:, 0]
    return rows, centre


# --------------------------------------------------------------------------------------------- the Keykeeper


def keykeeper():
    """He locked up every night, and waited in the corner booth for somebody to take over. The booth has kept him."""
    body = Human(
        1, 0.8, muscle=0.5, weight=0.2, height=0.85, tall=6.5, head=1.0, arms=0.62,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 1.0, "chin/chin-height-incr": 0.6, "mouth/mouth-angles-down": 0.7, "mouth/mouth-upperlip-volume-decr": 0.7, "mouth/mouth-lowerlip-volume-decr": 0.6},
        curl={"Left": 16, "Right": 44}, thumb=20,
    )
    body.moods.clear()
    # The neck goes on for as long as it takes to see round a door
    old_neck, by = body.joints["Neck"].copy(), np.array([0.13, 1.12, -0.62])
    share = np.clip(body.part_weight("head") * 1.4, 0, 1)
    body.points += by * share[:, None]
    body.joints["Neck"] = old_neck + by
    body.eyes, body.mouth = [e + by for e in body.eyes], body.mouth + by
    p, s, head = person("Keykeeper", body)
    s.neck = old_neck
    s.axis = np.array([0, 0, (body.joints["Waist"][2] + old_neck[2]) / 2])
    down = fall_of("Keykeeper")
    wine, teal, dark = (76, 27, 29), (42, 66, 66), (38, 34, 33)
    j, g = body.joints, head.gap

    # Head: the cover of a seat, pulled over it and sewn shut. One eye looks out of a tear
    def jaw(c):
        dry(c, 1)
        c.coat(rgb(16, 13, 12), bump(c.at[1], c.mouth_y, 0.07) * (1 - smooth(np.abs(c.at[0]), 0.5, 0.62)))
        c.coat(rgb(10, 8, 8), smooth(c.at[1], c.mouth_y + 0.3, c.nose_y + 0.1) * 0.9, rough=0.95)

    p.add("Head", skull(body, face_paint(DRY, lips=(104, 88, 76), brows=dark, old=1.2, bags=0.6, red=0.0, spots=0.5, seed=41, also=jaw), 420))
    turn, up = [0, 0.5, 0.95, 1.3, 1.7, 2.3, PI], [-30, -34, -52, -62, -60, -52, -50]
    line = lambda a: float(np.interp(abs(a), turn, up)) + 5 * math.sin(a * 9)
    rows, centre = shell(head, body, None, line, lambda a, t: 0.05 + 0.05 * t + 0.13 * float(bump(a, 0, 0.6) * bump(t, 0.72, 0.3)), n=22, m=8, fold=0.012)
    rows[-1] = torn(rows[-1], 0.24, 4)
    eye = np.array(body.eyes[1]) + (0.03, 0.02, -0.02)

    def cover(c):
        side = smooth(c.angle_h + 0.18 * np.sin(c.y * 9), 0.35, 0.37)
        face_ = smooth(-c.n[..., 2], -0.2, 0.2)
        vinyl(c, wine, 1, holes=0.45, whole=face_)
        vinyl(c, teal, 2, holes=0.35, mask=side, whole=face_)
        c.tint(0.4, bump(c.angle_h + 0.18 * np.sin(c.y * 9), 0.36, 0.05))
        # Sewn down the middle of the face, with something that was never meant for it
        thread = (1 - smooth(np.abs(c.x - 0.13 + 0.02 * np.sin(c.y * 40)), 0.045, 0.055)) * smooth(np.sin(c.y * 66), 0.6, 0.85) * smooth(-c.n[..., 2], 0.1, 0.4)
        c.coat(rgb(118, 106, 84), thread, rough=0.9)
        c.lift(0.018 * thread)
        c.tint(0.4, bump(c.x, 0.13, 0.03) * smooth(-c.n[..., 2], 0.1, 0.4))
        # The tear
        far = np.hypot((c.x - eye[0]) / 0.17, (c.y - eye[1] - 0.05 * (c.x - eye[0]) / 0.17) / 0.085)
        hole = (1 - smooth(far + 0.25 * (noise(c.p, 22, 1190, 2) - 0.5), 0.85, 1.0)) * smooth(-c.n[..., 2], 0, 0.2)
        c.lift(0.02 * bump(far, 1.1, 0.25) * smooth(-c.n[..., 2], 0, 0.2))
        c.coat(rgb(9, 7, 7), hole, rough=0.95)

    def cover_(c):
        c.angle_h = np.arctan2(c.x - centre[0], -(c.z - centre[2]))
        cover(c)

    inner = rows[1:] - (rows[1:] - centre) / np.linalg.norm(rows[1:] - centre, axis=2, keepdims=True) * 0.035
    lining = sheet(inner[-3:], lambda c: c.coat(rgb(120, 104, 80) * 0.35, rough=0.95), 0.25, flip=True)
    lining.hollow = True
    p.add("Head", sheet(rows, cover_), lining)
    near = rows.reshape(-1, 3)[rows.reshape(-1, 3)[:, 2] < centre[2] - 0.2]
    close = np.argsort(np.hypot(near[:, 0] - eye[0], near[:, 1] - eye[1]))[:4]
    spot = np.array([eye[0], eye[1], near[close, 2].mean() + 0.04])

    def white(c):
        c.coat(rgb(150, 140, 116), rough=0.14)
        far = np.hypot(c.x - spot[0] + 0.004, c.y - spot[1]) * (1 + 3 * (c.n[..., 2] > 0))
        c.coat(rgb(150, 92, 70), smooth(ridges(c.p, 24, 1191, 2), 0.7, 0.95) * 0.4)
        c.coat(rgb(96, 104, 92), 1 - smooth(far, 0.04, 0.046))
        c.coat(rgb(6, 5, 5), 1 - smooth(far, 0.013, 0.017))

    p.add("Head", ball(spot, (0.09, 0.066, 0.07), white, n=10, m=7, density=2.2))
    # What hangs from the edge of the cover, in front of the jaw. The head is held level, so this falls straight
    plumb = np.array([0, -1.0, 0])
    for number, (a, long, tag) in enumerate(((-0.62, 0.34, 0.3), (-0.22, 0.52, 0.32), (0.3, 0.4, 0.27), (0.72, 0.58, 0.33), (1.4, 0.4, 0.28))):
        i = int(np.argmin(np.abs(around(22) - a)))
        start = rows[-2][i] + outward(np.array([a]))[0] * 0.02
        p.add("Head", chain([start, start + plumb * long * 0.5 + (0.012, 0, 0), start + plumb * long], 0.018, number), key_tag(start + plumb * (long - 0.02), plumb, outward(np.array([a * 0.6 + 0.2]))[0], tag, number))

    # The neck: longer than it should be, bent where it was bent for years
    neck = [old_neck + (0, -0.42, 0.06), old_neck + (-0.02, 0.1, 0.02), old_neck + (-0.1, 0.42, -0.1), old_neck + (-0.04, 0.72, -0.36), old_neck + (0.12, 0.98, -0.5), j["Neck"] + (0.0, 0.22, 0.06)]
    rings = tube(neck, [0.42, 0.33, 0.235, 0.25, 0.225, 0.26], None, n=12, caps=False).grid[0]
    fine = np.array([[np.interp(np.linspace(0, len(rings) - 1, 13), np.arange(len(rings)), rings[:, k, i]) for i in range(3)] for k in range(rings.shape[1])]).transpose(2, 0, 1)

    def throat(c):
        dry_skin(3)(c)
        cords = smooth(np.cos((c.u * 7 + 0.35 * np.sin(c.v * 5)) * 2 * PI), 0.35, 1.0)
        c.lift(0.03 * cords)
        c.tint(0.7 + 0.42 * cords)
        strip = smooth(np.sin(c.v * 9 + c.u * 2 * PI + 0.6 * noise(c.p, 5, 1192, 3)), 0.62, 0.68)
        vinyl(c, wine, 4, mask=strip, worn=0.9)
        c.lift(0.018 * strip)
        c.tint(0.45, bump(np.sin(c.v * 9 + c.u * 2 * PI + 0.6 * noise(c.p, 5, 1192, 3)), 0.6, 0.07))

    p.add("UpperTorso", sheet(fine, throat))

    # The chest: the seat has grown round it
    low = s.waist - 0.02

    def chest(c):
        dry_skin(5, dark=0.8)(c)
        ribs = np.sin((c.y + 0.2 * np.abs(c.x)) * 23)
        c.tint(0.82 + 0.2 * smooth(ribs, -0.4, 0.6), smooth(-c.n[..., 2], 0.1, 0.5))
        c.lift(0.02 * smooth(ribs, 0, 1))
        worn_open = smooth(np.abs(c.angle + 0.12) + 0.3 * (noise(c.p, 3, 1193, 3) - 0.5) + 0.35 * smooth(c.y, s.waist + 0.3, s.waist - 0.1), 0.42, 0.44)
        vinyl(c, wine, 5, holes=0.45, tufts=(c.angle * 0.62, 0.26), mask=worn_open)
        vinyl(c, teal, 6, holes=0.3, mask=worn_open * smooth(np.abs(c.angle - 1.4), 0.5, 0.48))
        c.lift(0.05 * worn_open)
        c.tint(0.4, bump(worn_open, 0.4, 0.4))
        folds(c, bump(c.y, s.waist, 0.4) * worn_open, 0.03, 1194, 6)

    p.add("UpperTorso", s.torso(chest, low, grow=0.05, n=20, neck=0.06, steps=7), s.throat(dry_skin(6, dark=0.6)))
    # The top of the backrest lies across his shoulders
    wide = s.wide + 0.16
    top = s.shoulder + 0.12
    arc = [(-wide, top - 0.3, s.axis[2] - 0.12), (-wide * 0.86, top - 0.02, s.axis[2] + 0.2), (-wide * 0.45, top + 0.12, s.axis[2] + 0.44), (0.0, top + 0.16, s.axis[2] + 0.5), (wide * 0.45, top + 0.14, s.axis[2] + 0.44), (wide * 0.86, top + 0.02, s.axis[2] + 0.2), (wide, top - 0.24, s.axis[2] - 0.12)]
    arc = np.array(arc)
    even = np.array([[np.interp(t, np.arange(7), arc[:, k]) for k in range(3)] for t in np.linspace(0, 6, 13)])
    roll = tube(list(even), [0.2, 0.29, 0.33, 0.34, 0.33, 0.35, 0.34, 0.35, 0.33, 0.34, 0.33, 0.28, 0.18], None, n=10)
    along = lambda c: (c.v - 0.5) * 2 * wide

    def rolled(c):
        vinyl(c, wine, 7, holes=0.5, tufts=(along(c), 0.21))
        vinyl(c, teal, 8, holes=0.3, mask=smooth(np.abs(along(c) + 0.45), 0.32, 0.31))
        piping = stripe(c.u, 0.18, 0.035, 0.006) + stripe(c.u, 0.62, 0.035, 0.006)
        c.coat(rgb(168, 158, 132) * 0.8, piping, rough=0.5)
        c.lift(0.025 * piping)

    p.add("UpperTorso", sheet(roll.grid[0], rolled))
    # And a piece of the backrest itself hangs down behind, with its buttons
    back = tailor.reach(s.trunk, np.array([0, s.shoulder - 0.5, s.axis[2]]), [(0, 0, 1)], 3)[0]

    def rest(c):
        x, y = c.su, c.sv
        vinyl(c, teal, 9, holes=0.5)
        cells = np.stack([((x / 0.34 + np.floor(y / 0.3) * 0.5) % 1) - 0.5, ((y / 0.3) % 1) - 0.5])
        far = np.hypot(*cells)
        c.lift(0.06 * smooth(far, 0.0, 0.5))
        c.tint(0.5, 1 - smooth(far, 0.07, 0.16))
        c.coat(rgb(*wine), 1 - smooth(far, 0.05, 0.075), rough=0.4)

    curve = lambda q: q + np.array([0, 0, -0.42 * (q[0] / 0.8) ** 2 - 0.1 * (q[1] - s.shoulder)])
    p.add("UpperTorso", slab((0.05, s.shoulder - 0.52, s.axis[2] + back + 0.04), (-1, 0.07, 0), (0.07, 1, 0), 1.35, 1.15, 0.2, rest, bend=curve))
    # Steel tube of the seat frame, bent round one shoulder
    p.add("UpperTorso", tube([(-wide * 0.86, top - 0.2, s.axis[2] + 0.12), (-wide - 0.1, top + 0.12, s.axis[2] + 0.3), (-wide * 0.72, top + 0.34, s.axis[2] + 0.56), (-0.3, top + 0.24, s.axis[2] + 0.84), (-0.12, top - 0.3, s.axis[2] + 0.74), (-0.1, top - 0.5, s.axis[2] + 0.5)], 0.045, rusty((150, 146, 140), 0.9, 0.5, 0.3, 3), n=6))
    # The keys: three chains round the neck and across the chest, and what hangs from them
    chest_z = s.axis[2] - tailor.reach(s.trunk, np.array([0, s.shoulder - 0.4, s.axis[2]]), [(0, 0, -1)], 3)[0]
    number = 10
    for a, b, deep, r in (
        (neck[2] + (-0.25, 0.1, 0.05), neck[2] + (0.27, 0.05, 0.02), 0.52, 0.03),
        (neck[3] + (-0.26, 0, 0.05), neck[3] + (0.26, 0.05, 0.02), 0.42, 0.026),
        ((-wide * 0.82, top - 0.05, s.axis[2] - 0.34), (wide * 0.7, top - 0.12, s.axis[2] - 0.32), 0.46, 0.034),
    ):
        line_ = hung(a, b, deep, down, 9)
        line_ = [np.array([q[0], q[1], min(q[2], chest_z - 0.1) if q[1] < s.neck[1] - 0.1 else q[2]]) for q in line_]
        p.add("UpperTorso", chain(line_, r, number))
        for i in (1, 2, 4, 5, 7):
            number += 1
            tilt_ = 0.5 * math.sin(number * 2.3)
            p.add("UpperTorso", key_tag(line_[i], down, np.array([tilt_, 0.5, -1.0]), 0.27 + 0.07 * math.sin(number * 1.7), number))

    # Below: strips of cover instead of a coat, over the trousers of a porter
    def strips(c):
        vinyl(c, wine, 12, holes=0.35)
        vinyl(c, teal, 13, holes=0.3, mask=smooth(np.sin(c.angle * 3 + 0.8), 0.55, 0.6))
        drape(c, 0.03, 1195)
        c.tint(0.34, 1 - smooth(c.v, 0.012, 0.02))
        for cut in np.linspace(-2.7, 2.7, 9):
            c.coat(rgb(8, 7, 7), bump(c.angle + 0.05 * np.sin(c.y * 5 + cut * 7), cut, 0.05) * (1 - smooth(c.y, s.hip - 0.5, s.hip + 0.1)), rough=0.95)

    p.add("LowerTorso", long_skirt(s, strips, s.waist + 0.12, j["LeftKnee"][1] + 0.12, n=22, grow=0.07, flare=0.2, deep=0.06, waves=9, rip=0.7, seed=9, steps=5, knees=0.16, inside=1))
    
    def porter(c, knee):
        cloth(c, (62, 57, 54), seed=1196, weave=0.003, uneven=0.2)
        c.coat(rgb(24, 22, 23), stripe(np.abs(c.around(math.copysign(0.4, c.x.mean()), 0.03)), PI / 2, 0.22, 0.02), rough=0.7)  # the braid of a uniform
        c.dirt(0.65, rgb(40, 34, 28), 2.6, 1197)
        if knee is not None:
            far = noise(c.p, 2.6, 1198, 4) * bump(c.y, knee - 0.25, 1.0)
            c.lift(-0.02 * smooth(far, 0.5, 0.51))
            c.coat(rgb(*DRY) * 0.62, smooth(far, 0.5, 0.51), rough=0.85)
            c.tint(0.5, bump(far, 0.5, 0.03))
            c.coat(rgb(120, 110, 98), bump(far, 0.52, 0.02) * smooth(noise(c.p, 34, 1199, 2), 0.45, 0.7) * 0.6)

    trousers_and_boots(p, s, porter, leather((44, 36, 32), 1199, 0.5, 0.9, mud=0.6, lace=(24, 20, 18)), grow=0.03, wide=0.07, muddy=0.7, mud=(56, 48, 38), hidden=0.03)
    hip = np.array([0.46, s.waist - 0.02, 0])
    hip[2] = s.axis[2] - tailor.reach(s.trunk, np.array([0.46, hip[1] - 0.1, s.axis[2]]), [(0, 0, -1)], 3)[0] - 0.07
    for number, long in ((41, 0.5), (42, 0.74), (43, 0.34)):  # on his belt, for the doors he uses most
        x = 0.16 * (number - 42)
        p.add("LowerTorso", chain([hip + (x, 0, 0), hip + (x * 1.2, -long, -0.1)], 0.02, number), key_tag(hip + (x * 1.2, -long, -0.1), (0, -1, -0.1), (x * 2, 0.1, -1), 0.3, number))
    for number, side in enumerate(SIDES):  # the seat goes on down his thighs, further on one than on the other
        low_ = j[side + "Knee"][1] + (0.05 if number else 0.62)

        def lap(c, k=number):
            vinyl(c, teal if k else wine, 14 + k, holes=0.5, tufts=(c.y, 0.3))
            folds(c, bump(c.y, s.hip - 0.2, 0.4), 0.03, 1206 + k, 5)

        p.add(side + "UpperLeg", s.upper_leg(side, lap, lambda t: 0.11 + 0.05 * t, low=low_, n=12, steps=4, extra=lambda row, angles, k=number: [torn(row, 0.42, 36 + k), row - (row - row.mean(axis=0)) * (0.2, 0, 0.2) + (0, 0.06, 0)]))
    for number, side in enumerate(SIDES):
        elbow, wrist = j[side + "Elbow"], j[side + "Wrist"]
        cover_low = elbow[1] + (0.12 if number else 0.42)

        def pad(c, k=number):
            vinyl(c, teal if k else wine, 20 + k, holes=0.55)
            folds(c, bump(c.y, elbow[1] + 0.3, 0.3), 0.03, 1200 + k, 6)

        p.add(side + "UpperArm", s.upper_arm(side, dry_skin(20 + number), 0.0, skin=True, n=10, steps=5))
        p.add(side + "UpperArm", s.upper_arm(side, pad, lambda t: 0.1 + 0.04 * t, low=cover_low, n=11, steps=4, extra=lambda row, angles, k=number: [torn(row, 0.4, 30 + k), row - (row - row.mean(axis=0)) * (0.25, 0, 0.25) + (0, 0.06, 0)]))
        p.add(side + "LowerArm", s.lower_arm(side, dry_skin(22 + number), 0.0, skin=True, n=10, steps=6))
        paint = hand_paint(DRY, 1.4, 0.7, red=0.0, seed=1202 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), dry(c, 24 + k)), triangles=340))
    sleeve = lambda c: (vinyl(c, wine, 26, holes=0.3), c.tint(0.9))
    p.add("LeftLowerArm", s.lower_arm("Left", sleeve, lambda t: 0.06 + 0.1 * (1 - t), low=j["LeftWrist"][1] + 0.32, n=10, steps=4, extra=lambda row, angles: [torn(row, 0.5, 33), row - (row - row.mean(axis=0)) * (0.3, 0, 0.3) + (0, 0.06, 0)]))
    cuff = [j["RightWrist"] + (0.17 * math.cos(a), 0.34 + 0.05 * math.sin(a * 2), 0.17 * math.sin(a)) for a in np.linspace(0, 2 * PI, 9)]
    p.add("RightLowerArm", chain(cuff, 0.03, 44), key_tag(cuff[1], (0, -1, 0), (1, 0, 0.3), 0.3, 44))
    # The ring of keys in his right fist: what is heard first
    fist = j["RightWrist"] + np.array([-0.05, -0.5, -0.08])
    p.add("RightHand", tube([fist + (0, 0.17 * math.cos(a) - 0.1, 0.17 * math.sin(a)) for a in np.linspace(0, 2 * PI, 13)], 0.022, rusty((160, 130, 74), 0.9, 0.3, 0.35, 5), n=4, caps=False))
    for i, a in enumerate(np.linspace(-0.9, 0.9, 7)):
        at = fist + (0.012 * (i % 3 - 1), -0.1 - 0.17 * math.cos(a), 0.17 * math.sin(a))
        way = np.array([0.18 * math.sin(i * 2.1), -1, 0.7 * math.sin(a)])
        if i % 2:
            p.add("RightHand", key_tag(at, way, (1, 0, 0.3 * math.sin(i)), 0.34, 50 + i))
        else:
            way = way / np.linalg.norm(way)
            iron = rusty((134, 128, 116), 0.9, 0.4, 0.4, 50 + i)
            p.add("RightHand", tube([at, at + way * 0.34], 0.02, iron, n=4), slab(at + way * 0.3 + (0.012, 0, 0.04), (0, 0, 1), (0, 1, 0), 0.09, 0.08, 0.02, iron))
    return p


# --------------------------------------------------------------------------------------------- the Meter-Watcher


def lens(middle, ahead, r, seed, crack, counts=False):
    """A round window like that of a dial: a copper ring, and frosted glass that has cracked.

    counts  with the hand and the marks of a meter still behind it
    """
    ahead = np.asarray(ahead, dtype=float) / np.linalg.norm(ahead)
    right = np.cross((0, 1, 0), ahead)
    right /= np.linalg.norm(right)
    up = np.cross(ahead, right)
    around_ = lambda a, k, z: middle + (right * math.cos(a) + up * math.sin(a)) * k * r + ahead * z
    n = 14
    ring = [[around_(a, k, z) for a in np.linspace(0, 2 * PI, n + 1)] for k, z in ((1.16, -0.1), (1.24, 0.02), (1.2, 0.07), (1.06, 0.085), (0.97, 0.05), (0.96, 0.0))]

    def rim(c):
        verdigris(30 + seed)(c)
        notch = smooth(np.abs(((c.u * 9) % 1) - 0.5), 0.36, 0.44)
        c.tint(0.5, notch * bump(c.v, 0.62, 0.16))

    def glass(c):
        x, y = c.u * 2 - 1, c.v * 2 - 1
        far, turn = np.hypot(x, y), np.arctan2(y, x)
        flat = np.stack([x, y, x * 0], axis=-1)
        c.coat(rgb(176, 190, 184), rough=0.2, metal=0)
        c.tint(0.72 + 0.4 * noise(flat, 3, 1210 + seed, 4))
        c.coat(rgb(222, 230, 220), (1 - smooth(far, 0.1, 0.75)) * 0.55)
        c.coat(rgb(74, 88, 84), smooth(far, 0.62, 1.0) * 0.8)
        c.rough = np.clip(c.rough + 0.25 * smooth(noise(flat, 9, 1211 + seed, 3), 0.45, 0.7), 0.05, 1)
        c.coat(rgb(96, 104, 96), smooth(noise(flat, 2.2, 1214 + seed, 4), 0.45, 0.8) * 0.6)
        if counts:
            hand_ = (1 - smooth(np.abs(np.sin(turn - 0.9 - seed) * far), 0.015, 0.04)) * (np.cos(turn - 0.9 - seed) > 0) * (1 - smooth(far, 0.6, 0.66))
            c.coat(rgb(24, 26, 26), np.maximum(hand_, 1 - smooth(far, 0.05, 0.08)) * 0.8)
            c.coat(rgb(30, 32, 32), stripe(far, 0.78, 0.03, 0.02) * smooth(np.sin(turn * 20), 0.2, 0.6) * 0.8)
        rng = np.random.default_rng(1212 + seed)
        spot = np.array(crack)
        for _ in range(7):
            a = rng.random() * 2 * PI
            bend = 0.12 * noise(flat, 5, 1213 + seed, 2)
            dx, dy = x - spot[0], y - spot[1]
            across, along = np.abs(-dx * math.sin(a) + dy * math.cos(a) + bend - 0.06), dx * math.cos(a) + dy * math.sin(a)
            line = (1 - smooth(across, 0.006, 0.022)) * (along > 0)
            c.coat(rgb(236, 240, 236), line * 0.9, rough=0.6)
            c.lift(-0.006 * line)

    points, uv, faces = [middle + ahead * 0.085], [(0.5, 0.5)], []
    rows = ((0.4, 0.075), (0.76, 0.045), (0.99, 0.0))
    for k, z in rows:
        for i in range(n):
            a = 2 * PI * i / n
            points.append(around_(a, k, z))
            uv.append((0.5 + 0.5 * k * math.cos(a), 0.5 + 0.5 * k * math.sin(a)))
    faces += [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for k in range(2):
        faces += [(1 + k * n + i, 1 + (k + 1) * n + i, 1 + (k + 1) * n + (i + 1) % n, 1 + k * n + (i + 1) % n) for i in range(n)]
    return [sheet(np.array(ring), rim, flip=True), Patch(points, uv, faces, (2 * r, 2 * r), glass, density=2.0)]


def pipe(points, r, seed, joints=True):
    """Copper conduit with a collar at every bend."""
    made = [tube(points, r, verdigris(seed), n=6)]
    if joints:
        for a, b in zip(points[1:-1], points[2:]):
            a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
            way = (b - a) / np.linalg.norm(b - a)
            made.append(tube([a - way * r * 0.9, a + way * r * 0.9], r * 1.42, verdigris(seed + 1), n=6, density=0.7))
    return made


def meter_watcher():
    """The man from the power company. He was told to come back when it was light, and is still waiting to read the meter."""
    body = Human(
        1, 0.72, muscle=0.12, weight=0.0, height=1.0, tall=7.0, head=0.94, arms=0.62,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 1.0, "head/head-scale-vert-incr": 0.35, "nose/nose-volume-decr": 0.8, "nose/nose-hump-decr": 0.6, "mouth/mouth-upperlip-volume-decr": 0.9, "mouth/mouth-lowerlip-volume-decr": 0.9, "neck/neck-scale-vert-incr": 1.0},
        curl={"Left": 8, "Right": 14}, thumb=4,
    )
    body.moods.clear()
    share, by = np.clip(body.part_weight("head") * 1.4, 0, 1), np.array([0.0, 0.3, -0.16])  # he has leaned in to read for years
    old_neck = body.joints["Neck"].copy()
    body.points += by * share[:, None]
    body.joints["Neck"] = old_neck + by
    body.eyes, body.mouth = [e + by for e in body.eyes], body.mouth + by
    p, s, head = person("MeterWatcher", body)
    s.neck = old_neck
    s.axis = np.array([0, 0, (body.joints["Waist"][2] + old_neck[2]) / 2])
    pale, overall, tape = (176, 168, 152), (104, 107, 100), (30, 29, 28)
    j, g = body.joints, head.gap
    j_neck = j["Neck"]
    ashen = lambda seed, dark=1.0: dry_skin(seed, pale, dark)

    def bone(c):
        dry(c, 40)
        c.coat(rgb(60, 58, 54), bump(np.abs(c.at[0]), 0.95, 0.35) * bump(c.at[1], c.nose_y, 0.7) * 0.5)
        c.coat(rgb(28, 26, 25), stripe(c.at[1] + 0.02 * np.sin(c.at[0] * 26), c.mouth_y, 0.07, 0.03) * (1 - smooth(np.abs(c.at[0]), 0.62, 0.7)), rough=0.9)
        for x in np.linspace(-0.55, 0.55, 8):  # the mouth has been closed for good
            c.coat(rgb(120, 84, 56), bump(c.at[0], x, 0.045) * bump(c.at[1], c.mouth_y, 0.2), rough=0.5, metal=0.6)
        for sign in (-1, 1):
            far = np.hypot((c.at[0] - 0.5 * sign) / 0.62, c.at[1] / 0.56)
            c.coat(rgb(18, 18, 18), 1 - smooth(far, 0.7, 1.15), rough=0.95)
        for x, y in ((-0.9, 1.5), (0.5, 1.9), (1.3, 1.1)):  # where the pipes go in
            c.coat(rgb(66, 88, 74), 1 - smooth(np.hypot(c.at[0] - x, c.at[1] - y), 0.2, 0.55))

    p.add("Head", *head.patch(face_paint(pale, lips=(150, 142, 128), brows=pale, brow=0.0, old=1.0, bags=0.4, red=0.0, spots=0.35, seed=42, also=bone), triangles=1050))
    eyes = [np.array(e) for e in body.eyes]
    p.add("Head", *lens(eyes[1] + (0.05, 0.0, -0.13), (0.16, -0.03, -1), 0.205, 0, (0.4, 0.3)))
    p.add("Head", *lens(eyes[0] + (-0.03, -0.02, -0.12), (-0.2, 0.02, -1), 0.155, 1, (-0.3, -0.2)))
    skull_ = body.tree(body.faces("body", body.part_weight("head") > 0.4))

    def on(angle, up, off):
        d = tailor.tilt(np.array([angle]), math.radians(up))[0]
        return head.centre + d * (np.nan_to_num(tailor.reach(skull_, head.centre, [d], 4 * g), nan=1.25 * g)[0] + off)

    # Conduit goes into the head behind the glasses, round it, and down the back of the neck
    p.add("Head", *pipe([eyes[1] + (0.26, 0.06, -0.02), on(1.05, 22, 0.13), on(1.5, 46, 0.13), on(1.9, 66, 0.1), on(2.6, 60, 0.12), on(PI, 34, 0.12), on(PI, 4, 0.13), on(2.9, -22, 0.1)], 0.05, 40))
    p.add("Head", *pipe([eyes[0] + (-0.2, 0.05, 0.0), on(-1.0, 30, 0.1), on(-1.3, 62, 0.13), on(-2.2, 74, 0.1), on(-2.6, 40, 0.1), on(-2.5, 2, 0.12), on(-2.75, -24, 0.08)], 0.042, 44))
    p.add("Head", *pipe([on(0.85, -14, 0.03), on(1.25, -20, 0.12), on(1.7, -6, 0.12), on(2.1, 14, 0.09), on(2.2, 30, 0.02)], 0.032, 48, False))
    # What is left of the glass bell of a meter
    pane = lambda c: (c.coat(rgb(170, 190, 184), rough=0.12), c.tint(0.7 + 0.5 * noise(c.p, 6, 1220, 3)))
    for i, (a, up, tall_, w) in enumerate(((0.5, 60, 0.34, 0.2), (1.15, 52, 0.24, 0.24), (2.2, 48, 0.3, 0.2), (-0.55, 66, 0.22, 0.16), (-1.9, 50, 0.32, 0.2))):
        at = on(a, up, -0.04)
        out = tailor.tilt(np.array([a]), math.radians(up + 14))[0]
        right = np.cross(out, (0, 1, 0))
        p.add("Head", plate(at, right, out, [(-w / 2, 0), (w / 2, 0), (w * 0.3, tall_ * 0.7), (w * (0.1 - 0.3 * (i % 2)), tall_)], 0.014, pane))

    # The overall of the company, faded to nothing, and tape wherever something was fixed
    def work(c, seed=0):
        cloth(c, overall, seed=1230 + seed, weave=0.0022, uneven=0.2)
        c.coat(rgb(138, 138, 126), smooth(noise(c.p, 2.6, 1231 + seed, 4), 0.5, 0.8) * 0.45)
        c.dirt(0.85, rgb(44, 40, 33), 2.0, 1232 + seed)
        streaks = smooth(noise(c.p, (7, 0.7, 7), 1234 + seed, 4), 0.5, 0.75)
        c.coat(rgb(48, 44, 38), streaks * 0.5)
        green = smooth(noise(c.p, (3, 1.1, 3), 1233 + seed, 4), 0.62, 0.78)
        c.coat(rgb(84, 112, 96), green * 0.6, rough=0.9)

    def taped(c, at, wide, seed=0):
        k = stripe(at + 0.02 * np.sin(c.u * 2 * PI + seed), 0.0, wide, 0.006)
        c.coat(rgb(*tape), k, rough=0.5)
        turns = np.abs((((at + 0.05 * c.u) / 0.07) % 1) - 0.5) * 2
        c.lift((0.022 + 0.01 * smooth(turns, 0.5, 0.9)) * k)
        c.tint(0.7 + 0.5 * smooth(turns, 0.3, 0.9), k)

    def rips(c, middle, wide, skin_, seed):
        far = noise(c.p, 3.0, 1240 + seed, 4) * bump(c.y, middle, wide * 1.7) + 0.06
        hole = smooth(far, 0.52, 0.53)
        c.lift(-0.02 * hole)
        c.coat(rgb(*skin_) * 0.5, hole, rough=0.85)
        c.tint(0.75 + 0.5 * smooth(ridges(c.p, (9, 1.5, 9), 1247 + seed, 2), 0.2, 0.9), hole)
        c.tint(0.5, bump(far, 0.52, 0.03))
        c.coat(rgb(170, 168, 158), bump(far, 0.545, 0.02) * smooth(noise(c.p, 36, 1241 + seed, 2), 0.45, 0.7) * 0.7)

    def chest(c):
        work(c)
        drape(c, 0.02, 1242)
        folds(c, bump(c.y, s.waist, 0.45), 0.026, 1243, 7)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        c.lift(-0.02 * bump(np.abs(c.x + 0.02), 0.0, 0.03) * front)
        c.tint(0.6, bump(np.abs(c.x + 0.02), 0.0, 0.05) * front)
        c.coat(rgb(128, 118, 84), bump(np.abs(c.x + 0.02), 0.0, 0.012) * front, rough=0.4, metal=0.7)  # a zip
        for sign in (-1, 1):
            pocket(c, sign * 0.33, s.shoulder - 0.62 * s.u, 0.3, 0.3, 0.93, flap=0.09)
        badge = (1 - smooth(np.maximum(np.abs(c.x - 0.33) - 0.13, np.abs(c.y - s.shoulder + 0.22 * s.u) - 0.05), -0.004, 0.004)) * front
        c.coat(rgb(176, 168, 140), badge)  # his name has washed out
        c.tint(0.6, bump(np.maximum(np.abs(c.x - 0.33) - 0.13, np.abs(c.y - s.shoulder + 0.22 * s.u) - 0.05), 0, 0.012) * front)
        rips(c, s.waist + 0.55, 0.5, pale, 0)

    p.add("UpperTorso", s.torso(chest, s.waist - 0.02, grow=0.045, n=20), s.throat(ashen(41, 0.62)))
    # His neck, longer than the overall was cut for, and taped where the pipes go in
    way = [old_neck + (0, -0.5, 0.1), old_neck + (0, -0.12, 0.03), old_neck + (-0.02, 0.1, -0.05), old_neck + (0.01, 0.3, -0.12), j_neck + (0, 0.2, 0.02)]
    rings = tube(way, [0.36, 0.27, 0.235, 0.225, 0.24], None, n=12, caps=False).grid[0]

    def stalk(c):
        ashen(47, 0.8)(c)
        cords = smooth(np.cos((c.u * 6 + 0.3 * np.sin(c.v * 5)) * 2 * PI), 0.3, 1.0)
        c.lift(0.025 * cords)
        c.tint(0.66 + 0.42 * cords)
        taped(c, c.y - old_neck[1] - 0.36 + 0.05 * np.sin(c.u * 2 * PI), 0.16, 10)

    p.add("UpperTorso", sheet(rings, stalk))
    p.add("UpperTorso", collar(s, lambda c: (work(c, 9), c.tint(0.95)), gap=0.5, down=0.12, point=0.16, fall=0.2, spread=0.1))
    # Conduit has grown through him: out of the collar, over one shoulder, round the ribs

    def beside(x, y, way):
        """Just off his chest (way -1) or his back (1), at the nearest place where there is any."""
        for k in (1, 0.8, 0.6, 0.4, 0.2, 0):
            far = tailor.reach(s.trunk, np.array([x * k, y - 0.1 * (1 - k), s.axis[2]]), [(0, 0, way)], 3)[0]
            if np.isfinite(far):
                return s.axis[2] + way * (far * (0.6 + 0.4 * k) + 0.1)
        return s.axis[2] + way * 0.4

    back, face_ = (lambda x, y: beside(x, y, 1)), (lambda x, y: beside(x, y, -1))
    y0, y1, y2 = s.shoulder + 0.02, s.shoulder - 0.75, s.waist + 0.18
    p.add("UpperTorso", *pipe([(-0.1, j_neck[1] + 0.02, j_neck[2] + 0.18), (-0.13, j_neck[1] - 0.12, j_neck[2] + 0.42), (-0.14, y0, back(-0.14, y0 - 0.1)), (-0.14, y1, back(-0.14, y1)), (-0.42, y1 - 0.12, back(-0.42, y1 - 0.12) - 0.02), (-0.74, y1 - 0.2, s.axis[2]), (-0.44, y1 - 0.3, face_(-0.44, y1 - 0.3)), (-0.1, y1 - 0.3, face_(-0.1, y1 - 0.3)), (-0.1, y2 - 0.12, face_(-0.1, y2))], 0.052, 50))
    p.add("UpperTorso", *pipe([(0.1, j_neck[1] - 0.06, j_neck[2] + 0.18), (0.14, j_neck[1] - 0.2, j_neck[2] + 0.4), (0.16, y0 - 0.02, back(0.16, y0 - 0.12)), (0.46, y0 - 0.06, back(0.4, y0 - 0.2) - 0.06), (0.62, y0 + 0.16, s.axis[2] + 0.05), (0.46, y0 - 0.12, face_(0.4, y0 - 0.3) - 0.02), (0.44, y2, face_(0.44, y2) - 0.02)], 0.045, 54))
    # The meter itself, on his chest, with nothing left to count
    box = np.array([0.12, s.shoulder - 1.35 * s.u, face_(0.12, s.shoulder - 1.35 * s.u) + 0.02])
    p.add("UpperTorso", slab(box, (-1, 0, 0), (0, 1, 0), 0.52, 0.4, 0.17, rusty((108, 112, 108), 0.7, 0.5, 0.5, 55)))
    p.add("UpperTorso", *lens(box + (-0.1, 0.02, -0.17), (0, 0, -1), 0.13, 2, (0.2, -0.4), counts=True))

    def seat(c):
        work(c, 12)
        folds(c, smooth(-c.y, -(s.hip + 0.05), -(s.hip - 0.3)), 0.022, 1244, 6)
        belt(c, s.waist - 0.1, 0.13, (52, 42, 34))

    p.add("LowerTorso", s.hips(seat, 0.04, n=18))
    # His tools: a pouch, and a roll of tape
    hide = leather((74, 54, 38), 1245, 0.6, 0.9, mud=0.3)
    p.add("LowerTorso", slab((0.62, s.waist - 0.34, s.axis[2]), (0, 0, -1), (0, 1, 0), 0.4, 0.46, 0.17, hide))
    p.add("LowerTorso", tube([(-0.6 - 0.02, s.waist - 0.26 + 0.12 * math.cos(a), s.axis[2] - 0.02 + 0.12 * math.sin(a)) for a in np.linspace(0, 2 * PI, 11)], 0.05, lambda c: (c.coat(rgb(*tape), rough=0.45), c.tint(0.7 + 0.6 * noise(c.p, 20, 1246, 2))), n=5, caps=False))
    for number, side in enumerate(SIDES):
        sign = -1 if number == 0 else 1
        elbow, wrist, knee, hip, ankle = (j[side + n] for n in ("Elbow", "Wrist", "Knee", "Hip", "Ankle"))

        def upper(c, k=number):
            work(c, 14 + k)
            folds(c, np.maximum(bump(c.y, elbow[1], 0.4), 0.4 * bump(c.y, s.shoulder - 0.2, 0.3)), 0.024, 1250 + k, 8)
            taped(c, c.y - elbow[1] - 0.72, 0.2, k)
            rips(c, elbow[1] + 0.1, 0.45, pale, 3 + k)

        def lower(c, k=number):
            work(c, 16 + k)
            folds(c, bump(c.y, elbow[1], 0.4), 0.024, 1252 + k, 8)
            taped(c, c.y - wrist[1] - (0.62 if k else 0.5), 0.26, 2 + k)
            rips(c, elbow[1] - 0.2, 0.4, pale, 5 + k)

        def thigh(c, k=number):
            work(c, 18 + k)
            folds(c, np.maximum(bump(c.y, s.hip - 0.1, 0.35), bump(c.y, knee[1], 0.4)), 0.024, 1254 + k, 6)
            if k:
                pocket(c, 0.62, knee[1] + 0.95, 0.3, 0.34, 0.92, flap=0.09)
            taped(c, c.y - knee[1] - 0.42, 0.18, 4 + k)

        def shin(c, k=number):
            work(c, 20 + k)
            folds(c, np.maximum(bump(c.y, knee[1], 0.4), smooth(-c.y, -0.9, -0.3)), 0.026, 1256 + k, 8)
            rips(c, knee[1] - 0.05, 0.42, pale, 7 + k)
            taped(c, c.y - (0.62 if k else 0.86), 0.24 if k else 0.4, 6 + k)
            c.dirt(0.6, rgb(58, 50, 40), 3, 1258 + k, 1 - smooth(c.y, 0.3, 1.1))

        end = wrist[1] + 0.3 if number else elbow[1] - 0.42  # one sleeve is gone
        p.add(side + "UpperArm", s.upper_arm(side, upper, 0.035, n=11))
        p.add(side + "LowerArm", s.lower_arm(side, lower, lambda t: 0.035 + 0.02 * (1 - t), low=end, n=11, extra=lambda row, angles, k=number: [torn(row, 0.12 if k else 0.4, 40 + k), row - (row - row.mean(axis=0)) * (0.22, 0, 0.22) + (0, 0.05, 0)]))
        bare = ashen(42 + number)
        p.add(side + "LowerArm", s.lower_arm(side, lambda c, bare=bare, w=wrist[1]: (bare(c), taped(c, c.y - w - 0.16, 0.2, 8)), 0.0, skin=True, n=9, steps=6))
        paint = hand_paint(pale, 1.3, 0.35, red=0.0, seed=1260 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), dry(c, 44 + k)), triangles=330))
        p.add(side + "UpperLeg", s.upper_leg(side, thigh, 0.03, n=12))
        p.add(side + "LowerLeg", s.lower_leg(side, shin, lambda t: 0.03 + 0.04 * (1 - t), low=1.05 if number else 0.2, n=12, extra=(lambda row, angles: [torn(row, 0.5, 44), row - (row - row.mean(axis=0)) * (0.2, 0, 0.2) + (0, 0.05, 0)]) if number else turn_under()))
        if number:
            bare_ = ashen(46)
            p.add(side + "LowerLeg", s.lower_leg(side, lambda c, bare_=bare_: (bare_(c), taped(c, c.y - 0.5, 0.16, 9)), 0.0, skin=True, n=9, steps=5))
        p.add(side + "Foot", s.shoe(side, leather((58, 48, 40), 1262 + number, 0.6, 1.0, mud=0.6, lace=(30, 26, 22)), shaft=0.2))
        if number == 0:  # down one arm, and down the other leg
            x = elbow[0] - 0.3
            p.add("LeftUpperArm", *pipe([(x + 0.16, s.shoulder + 0.02, elbow[2] + 0.12), (x, s.shoulder - 0.3, elbow[2] + 0.06), (x - 0.01, elbow[1] + 0.42, elbow[2] + 0.02), (x + 0.14, elbow[1] + 0.2, elbow[2] + 0.02)], 0.045, 58))
            x = wrist[0] - 0.24
            p.add("LeftLowerArm", *pipe([(x + 0.12, elbow[1] - 0.06, elbow[2]), (x - 0.03, elbow[1] - 0.3, elbow[2]), (x, wrist[1] + 0.66, elbow[2] - 0.02), (x + 0.08, wrist[1] + 0.1, elbow[2] - 0.02)], 0.04, 62))
        else:
            x = hip[0] + 0.38
            p.add("RightUpperLeg", *pipe([(x - 0.02, hip[1] + 0.05, hip[2]), (x + 0.03, hip[1] - 0.4, hip[2]), (x + 0.0, knee[1] + 0.3, hip[2] - 0.02), (x - 0.12, knee[1] + 0.14, hip[2] - 0.02)], 0.05, 66))
            x = knee[0] + 0.3
            p.add("RightLowerLeg", *pipe([(x - 0.06, knee[1] - 0.12, knee[2]), (x + 0.02, knee[1] - 0.36, knee[2]), (x + 0.0, 0.8, knee[2]), (x - 0.12, 0.56, knee[2])], 0.045, 70))
    return p


# --------------------------------------------------------------------------------------------- the Payphone Carrier


def payphone_carrier():
    """Somebody who called for help from the edge of the lot, night after night. Nobody here picked up."""
    body = Human(
        1, 0.62, muscle=0.62, weight=0.24, height=0.25, tall=6.4, head=0.98, arms=1.15, proportions=0.3,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "neck/neck-scale-vert-incr": 0.6}, curl={"Left": 16, "Right": 20}, thumb=12,
    )
    body.moods.clear()
    p, s, head = person("PayphoneCarrier", body)
    down = fall_of("PayphoneCarrier")
    clay, blue, rag = (146, 132, 116), (52, 74, 96), (84, 88, 74)
    j, g = body.joints, head.gap
    skin_ = lambda seed, dark=1.0: dry_skin(60 + seed, clay, dark)
    lean = math.radians(STOOP["PayphoneCarrier"])
    sky = -down  # up, for his bent back

    # Head: wound in wet cloth and cord, with the receiver bound to one ear
    def hidden(c):
        dry(c, 60)
        c.coat(rgb(10, 10, 10), np.maximum(smooth(c.at[1], c.mouth_y - 0.2, c.mouth_y + 0.2), 0.4), rough=0.95)

    p.add("Head", skull(body, face_paint(clay, lips=(110, 98, 88), brows=clay, brow=0.0, old=1.0, red=0.0, seed=43, also=hidden), 260, below=0.3))
    low = lambda a: float(np.interp(abs(a), [0, 0.6, 1.2, PI], [-50, -52, -66, -66]))
    rows, centre = shell(head, body, None, low, lambda a, t: 0.06 + 0.05 * t + 0.1 * float(bump(a, 0, 0.7) * bump(t, 0.7, 0.35)), n=20, m=8, fold=0.02, seed=2)
    rows[-1] = torn(rows[-1], 0.4, 14)

    def wrapped(c):
        damp(c, rag, 1)
        a = np.arctan2(c.x - centre[0], -(c.z - centre[2]))
        band = c.y * 7.5 + 1.1 * np.sin(a + 0.6) + 0.5 * np.sin(a * 2 + 1.0)
        near = np.abs((band % 1) - 0.5) * 2
        c.lift(0.03 * (1 - near**2))
        c.tint(0.5, smooth(near, 0.82, 1.0))
        c.tint(0.85 + 0.3 * noise(np.stack([np.floor(band), a * 0, a * 0], -1), 1.7, 1270, 1))
        # Where a mouth pulls at it
        c.tint(0.5, bump(np.hypot((c.x) / 0.26, (c.y - body.mouth[1]) / 0.12), 0, 1.0) * smooth(-c.n[..., 2], 0.1, 0.5))
        c.lift(-0.04 * bump(np.hypot((c.x) / 0.26, (c.y - body.mouth[1]) / 0.12), 0, 1.0) * smooth(-c.n[..., 2], 0.1, 0.5))

    p.add("Head", sheet(rows, wrapped))
    black = lambda c: (c.coat(rgb(26, 26, 28), rough=0.38), c.tint(0.7 + 0.7 * noise(c.p, 6, 1271, 4)), c.dirt(0.5, rgb(72, 66, 54), 5, 1272))
    ear = rows.reshape(-1, 3)[:, 0].max()
    ear = np.array([ear + 0.05, head.eye[1] - 0.12, centre[2] + 0.02])
    way = np.array([-0.12, -0.72, -0.62])
    way /= np.linalg.norm(way)
    a, b = ear - way * 0.36, ear + way * 0.36
    p.add("Head", tube([a, a + way * 0.12 + (0.07, 0, 0), b - way * 0.12 + (0.07, 0, 0), b], [0.055, 0.06, 0.06, 0.055], black, n=7))
    for end in (a, b):
        p.add("Head", tube([end + (0.05, 0, 0), end + (-0.03, 0, 0), end + (-0.09, 0, 0)], [0.09, 0.115, 0.1], black, n=9))
    ring = [centre + np.array([math.sin(t) * 0.0 + math.sin(t) * (abs(ear[0]) - 0.02), 0.13 * math.cos(t * 1.0 + 0.6) + 0.1, -math.cos(t) * 0.62]) for t in np.linspace(0, 2 * PI, 13)]
    p.add("Head", coil(ring, 0.022, 0.04, 22, 1, per_turn=4))

    # Chest and back
    def chest(c):
        skin_(1)(c)
        bones_ = np.sin((c.y + 0.2 * np.abs(c.x)) * 22)
        c.tint(0.84 + 0.18 * smooth(bones_, -0.4, 0.6))
        c.lift(0.018 * smooth(bones_, 0, 1))
        covered = smooth(noise(c.p, (1.6, 0.9, 1.6), 1273, 4) + 0.3 * smooth(c.y, s.shoulder - 0.8, s.shoulder), 0.42, 0.43)
        keep = c.colour.copy(), c.rough.copy(), c.height.copy()
        damp(c, rag, 2)
        drape(c, 0.03, 1274)
        c.colour, c.rough = mix(keep[0], c.colour, covered), mix(keep[1], c.rough, covered)
        c.height = mix(keep[2], c.height + 0.03, covered)
        c.tint(0.5, bump(covered, 0.45, 0.4))

    p.add("UpperTorso", s.torso(chest, s.waist - 0.02, grow=0.03, n=20, steps=7), s.throat(skin_(2, 0.5)))

    # The housing. x across, along the back, and away from it
    spine = lambda y: s.axis[2] + np.nan_to_num(tailor.reach(s.trunk, np.array([0, y, s.axis[2]]), [(0, 0, 1)], 3), nan=0.6)[0]
    base_z = max(spine(s.shoulder - 0.3), spine(s.shoulder - 0.9)) + 0.1
    mid_y = s.shoulder - 0.42
    warp = lambda q: np.array([q[0] + 0.07 * math.sin(q[1] * 1.9 + 0.6), q[1] + 0.09 * math.sin(q[0] * 1.7 + 0.4), q[2] + 0.05 * math.sin(q[0] * 2.2 + q[1])])
    at = lambda x, y, z: warp(np.array([x, mid_y + y, base_z + z]))
    W, H, D = 1.24, 1.2, 1.3
    painted = lambda seed, rust=0.62: rusty(blue, 0.25, rust, 0.4, seed, 3.2)
    corner = 0.075
    for i, (a, b) in enumerate((
        ((-W, -H, 0), (-W, H, 0)), ((W, -H, 0), (W, H, 0)), ((-W, -H, D), (-W, H, D)), ((W, -H, D), (W, H, D)),
        ((-W, -H, 0), (W, -H, 0)), ((-W, H, 0), (W, H, 0)), ((-W, -H, D), (W, -H, D)), ((-W, H, D), (W, H, D)),
        ((-W, -H, 0), (-W, -H, D)), ((W, -H, 0), (W, -H, D)), ((-W, H, 0), (-W, H, D)), ((W, H, 0), (W, H, D)),
    )):
        line_ = [at(*(np.array(a) + (np.array(b) - np.array(a)) * t)) for t in (0, 0.33, 0.67, 1)]
        p.add("UpperTorso", tube(line_, corner, painted(80 + i), n=4))
    # The sign over it, dark for years
    board = Card(2.4, 0.8, (0, 0, 0, 0), 200)
    board.text(1.2, 0.42, "PHONE", 0.78, (255, 255, 255, 255), "Anton-Regular", fit=1.9)
    letters = np.flipud(np.asarray(board.image, dtype=np.float32)[..., 3] / 255)

    def sign(c):
        c.coat(rgb(150, 146, 128), rough=0.5)
        c.tint(0.66 + 0.5 * noise(c.p, 4, 1275, 4))
        across, up = (np.clip(k * n - 0.5, 0, n - 1).astype(int) for k, n in ((c.u, letters.shape[1]), (c.v, letters.shape[0])))
        c.coat(rgb(30, 42, 58), letters[up, across] * (0.6 + 0.4 * smooth(noise(c.p, 6, 1278, 4), 0.34, 0.5)))
        c.dirt(0.75, rgb(72, 46, 30), 3, 1276)
        c.coat(rgb(20, 20, 20), smooth(noise(c.p, 2.4, 1277, 3), 0.64, 0.66) * 0.9)

    # It is over his head now, for whoever he comes towards
    p.add("UpperTorso", slab(at(0, H - 0.04, D * 0.6), (-1, 0.05, 0), (0, 0, 1), 2 * W - 0.1, D * 0.62, 0.12, sign))
    p.add("UpperTorso", slab(at(0, H - 0.06, D * 0.6), (1, -0.05, 0), (0, 0, 1), 2 * W - 0.1, D * 0.62, 0.02, painted(95)))
    # The telephone itself, crooked in its frame
    unit = at(-0.12, -0.12, 0.5)
    tilt_ = about((0, 0, 1), 9)

    def works(c):
        rusty((74, 76, 80), 0.6, 0.4, 0.45, 97, 6)(c)
        x, y = c.u, c.v
        plate_ = (1 - smooth(np.maximum(np.abs(x - 0.5) / 0.34, np.abs(y - 0.56) / 0.34), 0.97, 1.0))
        c.coat(rgb(148, 150, 148), plate_, rough=0.35, metal=0.8)
        for row in range(4):
            for column in range(3):
                key = 1 - smooth(np.maximum(np.abs(x - 0.38 - column * 0.1), np.abs(y - 0.68 + row * 0.085) * 1.1), 0.026, 0.034)
                gone = (row, column) in ((1, 2), (3, 0))
                c.coat(rgb(14, 14, 14) if gone else rgb(196, 192, 178), key, rough=0.5, metal=0)
                c.lift((-0.02 if gone else 0.02) * key)
        c.coat(rgb(12, 12, 12), 1 - smooth(np.maximum(np.abs(x - 0.7) / 0.03, np.abs(y - 0.74) / 0.05), 0.9, 1.0))  # for the coins
        c.coat(rgb(16, 16, 16), 1 - smooth(np.maximum(np.abs(x - 0.7) / 0.07, np.abs(y - 0.24) / 0.06), 0.9, 1.0))
        c.dirt(0.6, rgb(84, 52, 32), 4, 1278)

    p.add("UpperTorso", slab(unit, tilt_ @ np.array([-1.0, 0, 0]), tilt_ @ np.array([0, 1.0, 0]), 1.0, 1.35, 0.5, works))
    p.add("UpperTorso", slab(at(0, -0.1, 0.02), (-1, 0, 0), (0, 1, 0), 2 * W - 0.16, 2 * H - 0.2, 0.06, painted(98, 0.8)))
    # Panes that broke long ago
    pane = lambda c: (c.coat(rgb(150, 170, 168), rough=0.14), c.tint(0.6 + 0.6 * noise(c.p, 5, 1279, 3)), c.dirt(0.6, rgb(64, 58, 46), 3, 1280))
    for sign_, outline in ((1, [(-0.5, -1.0), (0.45, -1.0), (0.2, -0.45), (-0.5, 0.1)]), (-1, [(-0.45, -1.0), (0.5, -1.0), (0.5, -0.2), (0.05, -0.6)])):
        for up in (1, -1):
            shape = [(x * 0.95, y * up * 0.95) for x, y in outline]
            shape = shape if up > 0 else shape[::-1]
            k = 1 if up == sign_ else 0.6
            p.add("UpperTorso", plate(at(sign_ * W, 0, D / 2), (0, 0, -sign_), (0, 1, 0), [(x * k, y if abs(y) > 0.9 else y * k) for x, y in shape], 0.018, pane))
    # Cloth over it, grown fast, hanging from every bar
    for i, (a, b, long, seed_) in enumerate((((-W, H, D), (-W, -0.2, D), 0.9, 1), ((W, H, D), (W, 0.1, D), 0.75, 2), ((W * 0.35, H, D), (W, H, D), 0.75, 3), ((-W, -H, D), (W * 0.3, -H, D), 0.8, 4), ((W, -0.1, D), (W, -H, D), 0.66, 5))):
        a, b = np.array(a, dtype=float), np.array(b, dtype=float)
        spread = np.array([at(*(a + (b - a) * t)) for t in np.linspace(0, 1, 9)])
        out = (np.array([math.copysign(1, a[0]), 0, 0]) if abs(a[0] - b[0]) < 0.1 else np.array([0, math.copysign(1, a[1]), 0])) * 0.1
        folds_ = np.cos(np.linspace(0, 11, 9) + seed_)[:, None]
        gather = lambda k: (spread - spread.mean(axis=0)) * (1 - 0.3 * k) + spread.mean(axis=0) + (b - a) / np.linalg.norm(b - a) * 0.14 * k * math.sin(seed_ * 2)
        over = [torn(spread - out * 3.4 + (0, 0, 0.09), 0.3, 70 + i, out * 6), spread + (0, 0, 0.1), spread + out, *(gather(k) + out * (1 + 0.6 * k) + down * long * k + out * 1.5 * folds_ * k for k in (0.25, 0.5, 0.75, 1.0))]
        over[-1] = torn(over[-1], long * 0.75, 50 + i, down)
        over[-2] = torn(over[-2], long * 0.12, 80 + i, down)
        made = sheet(np.array(over), lambda c, i=i: (damp(c, rag, 5 + i), drape(c, 0.03, 1281 + i)))
        facing = tailor.normals_of(made.points, made.faces).mean(axis=0) @ out
        if facing < 0:
            made = sheet(np.array(over), made.paint, flip=True)
        rear = sheet(np.array(over) - out * 0.4, made.paint, 0.5, flip=facing >= 0)
        rear.hollow = True
        p.add("UpperTorso", made, rear)
    # Cords, black and coiled, from the box to the ground behind him
    p.add("UpperTorso", coil(hung(at(-0.6, -0.5, 1.0), at(0.7, 0.5, 1.15), 0.3, down, 9), 0.03, 0.055, 15, 3, per_turn=4))
    p.add("UpperTorso", coil([at(0.6, H, 0.2), at(0.78, H + 0.22, 0.0), at(0.72, H + 0.12, -0.5), at(0.62, H - 0.3, -0.95) + down * 0.2, at(0.45, H - 0.45, -1.0) + down * 0.7], 0.028, 0.055, 15, 4, per_turn=4))

    # A second pair of arms is folded back, and has never let go of what he carries
    for number, side in enumerate(SIDES):
        sign_ = -1 if number == 0 else 1
        shoulder, elbow, wrist = j[side + "Shoulder"], j[side + "Elbow"], j[side + "Wrist"]
        thin = 0.8
        pieces = [(s.upper_arm(side, skin_(10 + number), 0.0, skin=True, n=9, steps=4), 0), (s.lower_arm(side, skin_(12 + number), 0.0, skin=True, n=9, steps=4), 1),
                  (hand(body, side, lambda c, k=number, paint=hand_paint(clay, 1.3, 0.8, red=0.0, seed=1290 + number): (paint(c), dry(c, 64 + k)), triangles=210), 2)]
        start = np.array([sign_ * (abs(shoulder[0]) - 0.12), s.shoulder - 0.35, s.axis[2] + 0.35])
        elbow_to = start + np.array([sign_ * 0.62, -0.72, 0.42])
        grip = at(sign_ * (W + 0.02), -0.28 + 0.5 * number, D * 0.86) + (sign_ * 0.16, -0.22, 0.02)
        from human import turn_to

        first = turn_to(np.array([0, -1.0, 0.001]), elbow_to - start)
        second = turn_to(np.array([0, -1.0, 0.001]), grip - elbow_to)
        size_a = np.linalg.norm(elbow_to - start) / np.linalg.norm(elbow - shoulder)
        size_b = np.linalg.norm(grip - elbow_to) / np.linalg.norm(wrist - elbow)
        third = turn_to(np.array([0, -1.0, 0.001]), np.array([-sign_ * 0.25, 0.75, -0.3])) @ about((0, 1, 0), 60 * sign_)
        for piece, k in pieces:
            origin, turn, size_, to = ((shoulder, first, (thin, size_a, thin), start), (elbow, second, (thin, size_b, thin), elbow_to), (wrist, third, (0.95,) * 3, grip))[k]
            m = turn @ np.diag(size_)
            p.add("UpperTorso", moved(piece, m, origin, to - origin))

    # Below: what is left of trousers, and a rag for an apron
    def seat(c):
        damp(c, (64, 62, 56), 20)
        belt(c, s.waist - 0.1, 0.12, (44, 38, 32), buckle=False)

    p.add("LowerTorso", s.hips(seat, 0.05, n=18))
    fall = np.array([0, -1.0, 0])
    apron_angles = np.linspace(PI * 0.98, -PI * 0.98, 21)
    hang_ = [np.array([0, y, s.axis[2] * 0.5]) + outward(apron_angles) * np.array([k, 1, k * 0.86]) for y, k in ((s.waist + 0.02, 0.68), (s.waist - 0.3, 0.76), (s.hip - 0.25, 0.86), (s.hip - 0.6, 0.95))]
    hang_ = [row + outward(apron_angles) * (0.05 * i * np.cos(apron_angles * 7 + 1))[:, None] for i, row in enumerate(hang_)]
    hang_[-1] = torn(hang_[-1], 0.7, 61, fall)
    rag_ = lambda c: (damp(c, rag, 21), drape(c, 0.04, 1291))
    inside = sheet(np.array(hang_) * (0.94, 1, 0.94), rag_, 0.4, flip=True)
    inside.hollow = True
    p.add("LowerTorso", sheet(np.array(hang_), rag_), inside)
    # Two receivers drag behind him, each on its own cord
    # On the ground as it is for somebody who squats: his hips are lower there, and lean
    root, leg = j["Root"], j["LeftHip"][1] - j["LeftAnkle"][1]
    tip = about((1, 0, 0), math.degrees(0.3 * lean))
    ground = lambda x, y, z: root + tip @ (np.array([x, y, z]) - (0, root[1] - SQUAT * leg, root[2] + 0.12 * leg * math.sin(lean)))
    for x, long, seed_ in ((-0.42, 1.75, 6), (0.3, 2.3, 7)):
        start = ground(x, 2.3, 0.75)
        path = [start, ground(x * 1.1, 1.3, 0.95), ground(x * 1.3, 0.3, 1.15), ground(x * 1.5, 0.09, long * 0.8), ground(x * 1.2 + 0.1, 0.09, long)]
        p.add("LowerTorso", coil(path, 0.026, 0.05, 16, seed_, per_turn=4))
        end = path[-1]
        p.add("LowerTorso", tube([end + (-0.22, 0, 0.05), end + (-0.1, 0.05, 0.1), end + (0.1, 0.05, 0.14), end + (0.22, 0, 0.16)], [0.05, 0.055, 0.055, 0.05], black, n=6))
        for k in (-0.22, 0.22):
            p.add("LowerTorso", tube([end + (k, 0.02, 0.105 + k * 0.25), end + (k, -0.06, 0.105 + k * 0.25)], [0.09, 0.08], black, n=8))
    for number, side in enumerate(SIDES):
        elbow, wrist, knee = j[side + "Elbow"], j[side + "Wrist"], j[side + "Knee"]

        def thigh(c, k=number):
            damp(c, (64, 62, 56), 22 + k)
            folds(c, np.maximum(bump(c.y, s.hip - 0.1, 0.35), bump(c.y, knee[1], 0.35)), 0.026, 1292 + k, 6)

        end = knee[1] - (0.35 if number else 0.75)
        p.add(side + "UpperLeg", s.upper_leg(side, thigh, 0.055, n=11))
        p.add(side + "LowerLeg", s.lower_leg(side, thigh, lambda t: 0.06 + 0.08 * (1 - t), low=end, n=11, steps=4, extra=lambda row, angles, k=number: [torn(row, 0.35, 62 + k), row - (row - row.mean(axis=0)) * (0.25, 0, 0.25) + (0, 0.05, 0)]))
        p.add(side + "LowerLeg", s.lower_leg(side, skin_(20 + number), 0.0, skin=True, n=10, steps=6))
        sole = skin_(22 + number)
        p.add(side + "Foot", foot(body, side, lambda c, sole=sole: (sole(c), c.dirt(0.95, rgb(34, 30, 26), 5, 1294), c.coat(rgb(28, 25, 23), 1 - smooth(c.y, 0.02, 0.1)))))

        def arm(c, k=number):
            skin_(24 + k)(c)
            band = (c.y * 5.5 + 0.35 * np.sin(c.u * 2 * PI)) % 1
            on_ = smooth(noise(np.stack([np.floor(c.y * 5.5 + 0.35 * np.sin(c.u * 2 * PI)), c.y * 0, c.y * 0], -1), 1.3, 1295 + k, 1), 0.46, 0.5)
            keep = c.colour.copy(), c.rough.copy(), c.height.copy()
            damp(c, rag, 26 + k)
            c.lift(0.03 * (1 - (np.abs(band - 0.5) * 2) ** 2) + 0.02)
            c.tint(0.55, smooth(np.abs(band - 0.5) * 2, 0.8, 1.0))
            c.colour, c.rough, c.height = mix(keep[0], c.colour, on_), mix(keep[1], c.rough, on_), mix(keep[2], c.height, on_)

        p.add(side + "UpperArm", s.upper_arm(side, arm, 0.02, skin=True, n=11, steps=6))
        p.add(side + "LowerArm", s.lower_arm(side, arm, 0.015, skin=True, n=11, steps=6))
        paint = hand_paint(clay, 1.4, 1.0, red=0.0, seed=1297 + number)
        p.add(side + "Hand", hand(body, side, lambda c, k=number, paint=paint: (paint(c), dry(c, 66 + k), c.dirt(0.8, rgb(30, 27, 24), 6, 1299)), triangles=340))
    return p


CREATURES = {"Keykeeper": keykeeper, "MeterWatcher": meter_watcher, "PayphoneCarrier": payphone_carrier}
ATLASES = {name: dict(size=1024, person=make) for name, make in CREATURES.items()}
