"""The people of Last Stop. One function for each: body, face, clothes. See docs/CAST.md for who they are."""

import math

import numpy as np

import tailor
from anatomy import Head, Shapes, face_paint, hair, hair_paint, hand, hand_paint, line_mask, skin_paint
from human import Human as Anyone
from tailor import PI, Person, around, ball, bump, mix, noise, outward, rgb, ridges, seam, sheet, slab, smooth, stitches, stripe, tube

SIDES = ("Left", "Right")


def Human(*given, calm=0.22, **more):
    """Someone at rest. Without this every older face looks angry."""
    return Anyone(*given, calm=calm, **more)


# --------------------------------------------------------------------------------------------- cloth


def cloth(c, colour, mask=None, seed=0, weave=0.0016, rough=0.86, uneven=0.12, scale=130):
    """Plain woven cloth, a little uneven, as everything here has been washed many times."""
    tone = 1 - uneven + 2 * uneven * (0.6 * noise(c.p, 2.4, seed, 4) + 0.4 * noise(c.p, 15, seed + 1, 3))
    c.coat(rgb(*colour) * tone[..., None], mask, rough=rough, metal=0)
    flat = np.stack([c.su, c.sv, c.su * 0], axis=-1)
    thread = noise(flat, (scale, scale / 6, 1), seed + 2, 1) + noise(flat, (scale / 6, scale, 1), seed + 3, 1) - 1
    c.lift(weave * thread, mask)
    c.tint(1 + 0.10 * thread, mask)


def folds(c, at, amount=0.02, seed=0, tight=9.0, mask=None):
    """Folds around a limb, thickest where `at` (0 to 1 for each dot) is high: elbows, knees, cuffs."""
    slant = c.p + np.stack([c.y * 0, 0.35 * c.x, c.y * 0], axis=-1)
    big = ridges(slant, (1.6, tight, 1.6), seed, 2)
    small = ridges(slant, (2.6, tight * 2.1, 2.6), seed + 3, 2)
    k = at if mask is None else at * mask
    c.lift(amount * (0.75 * np.maximum(big, 0) + 0.35 * np.maximum(small, 0)) * k)
    c.tint(1 + 0.16 * (big * 0.6 + small * 0.4), k)


def drape(c, amount=0.014, seed=0, mask=None):
    """Long soft folds down the chest and back."""
    long = ridges(c.p + np.stack([0.25 * c.y, c.y * 0, c.y * 0], axis=-1), (3.2, 0.9, 3.2), seed, 2)
    k = c.everywhere if mask is None else mask
    c.lift(amount * long * k)
    c.tint(1 + 0.12 * long, k)


def button(c, x, y, r=0.028, colour=(60, 54, 44), rough=0.4, mask=None):
    far = np.hypot(c.x - x, c.y - y)
    k = (1 - smooth(far, r * 0.85, r)) * (c.n[..., 2] < -0.2)
    k = k if mask is None else k * mask
    c.coat(rgb(*colour), k, rough=rough)
    c.lift(0.012 * k)
    c.tint(0.55, (1 - smooth(np.hypot(np.abs(c.x - x) - r * 0.3, np.abs(c.y - y) - r * 0.3), r * 0.1, r * 0.2)) * k)
    c.tint(0.72, bump(far, r * 1.1, r * 0.35) * (c.n[..., 2] < -0.2))


def pocket(c, x, y, w, h, colour_change=0.96, flap=0.0, mask=None):
    """A patch pocket on the front, its middle at x, y."""
    k = c.everywhere if mask is None else mask
    front = smooth(-c.n[..., 2], 0.1, 0.4) * k
    dx, dy = np.abs(c.x - x) - w / 2, np.abs(c.y - y) - h / 2
    edge = np.maximum(dx, dy)
    inside = 1 - smooth(edge, -0.006, 0.006)
    c.lift(0.012 * inside * front)
    c.tint(colour_change, inside * front)
    c.tint(0.7, bump(edge, 0.006, 0.014) * front)
    c.tint(0.86, bump(edge, -0.026, 0.007) * front)
    if flap:
        low = y + h / 2 - flap
        c.lift(0.01 * inside * smooth(c.y, low - 0.006, low + 0.006) * front)
        c.tint(0.62, bump(c.y, low - 0.008, 0.016) * inside * front)
        button(c, x, low + 0.035, 0.018, mask=front)


def belt(c, y, high=0.1, colour=(34, 27, 23), buckle=True):
    k = stripe(c.y, y, high, 0.004)
    c.coat(rgb(*colour), k, rough=0.42)
    c.tint(0.8 + 0.4 * noise(c.p, 18, 91, 3), k)
    c.lift(0.016 * k)
    for edge in (-0.36, 0.36):
        c.tint(0.7, bump(c.y, y + edge * high, 0.008) * k)
    if buckle:
        dx, dy = np.abs(c.x) - 0.075, np.abs(c.y - y) - high * 0.52
        far = np.maximum(dx, dy)
        ring = (1 - smooth(np.abs(far + 0.012), 0.009, 0.014)) * (c.n[..., 2] < 0)
        c.coat(rgb(168, 150, 104), ring, rough=0.35, metal=0.9)
        c.lift(0.02 * ring)


def denim(c, colour=(58, 74, 98), seed=0, worn=0.6, knee=None, front=True):
    cloth(c, colour, seed=seed, weave=0.0, rough=0.9, uneven=0.14)
    flat = np.stack([c.su + c.sv, c.su - c.sv, c.su * 0], axis=-1)
    twill = noise(flat, (120, 14, 1), seed + 5, 1) * 2 - 1
    c.tint(1 + 0.1 * twill)
    c.lift(0.0012 * twill)
    fade = smooth(-c.n[..., 2], 0.1, 0.9) * (0.4 + 0.6 * noise(c.p, 3, seed + 2, 3))
    c.coat(rgb(*colour) * 1.55 + 0.06, fade * worn * 0.6)
    if knee is not None:
        c.coat(rgb(*colour) * 1.7 + 0.1, bump(c.y, knee, 0.34) * smooth(-c.n[..., 2], 0.2, 0.9) * worn * 0.6)


# --------------------------------------------------------------------------------------------- pieces


def bare_upper_arm(s, side, paint, top):
    j = s.body.joints
    save = j[side + "Shoulder"].copy()
    j[side + "Shoulder"][1] = top
    rows, _, _ = s._limb(s.skin, side, "Shoulder", "Elbow", lambda o, d: np.full(len(d), 0.62 * s.u), paint, 0.0, 10, 3, 0, 1)
    j[side + "Shoulder"][:] = save
    return sheet(rows, paint)


def turn_under(depth=0.03, drop=0.0):
    """The edge of a sleeve or a hem: turned in, so that nobody sees that cloth has no thickness."""

    def rows(last, angles):
        middle = last.mean(axis=0)
        flat = np.array([1, 0, 1])
        inward = (middle - last) * flat
        inward = inward / np.maximum(np.linalg.norm(inward, axis=1, keepdims=True), 1e-6)
        return np.array([last + inward * depth * 0.4 - (0, drop + 0.012, 0), last + inward * depth * 2 + (0, 0.03, 0)])

    return rows


def collar(s, paint, stand=0.12, fall=0.2, point=0.16, gap=0.3, wide=0.0, back=0.12, n=17, density=1.0, spread=0.06, down=0.0):
    """A shirt collar: stands up around the neck, falls over, with two points in front.

    gap    half the opening in front, in radians
    wide   how much wider than the neck
    down   how much lower it closes in front, for an open shirt
    """
    u, neck = s.u, s.neck
    axis = np.array([0, neck[1] - 0.12 * u, neck[2] + 0.02])
    angles = np.linspace(-gap, gap - 2 * PI, n) + PI  # from the front over the back to the front, 0 is the back
    rows = [[], [], [], [], []]
    for a in angles:
        real = a + PI
        d = outward(np.array([real]))[0]
        front = 0.5 + 0.5 * math.cos(real)  # 1 in front, 0 at the back
        r = neck_of(s, a + PI) + wide
        base = axis + d * (r + 0.03) + np.array([0, back * (1 - front) - 0.03 - down * front**3, 0])
        close = max(0.0, 1 - min(abs(a + PI), abs(a - PI)) / 0.75 + gap * 0.4)
        tip = min(1.0, max(0.0, close)) ** 1.5
        top = base + np.array([0, stand * (1 - 0.35 * front), 0]) + d * 0.01
        out = top + d * (0.055 + spread * 0.4) - np.array([0, 0.012, 0])
        side = np.array([math.copysign(1, d[0]) if abs(d[0]) > 1e-3 else 0, 0, 0])
        low = top + d * (0.085 + spread) - np.array([0, fall * (1.3 - 0.55 * front) + point * tip, 0]) + side * 0.03 * tip
        if hasattr(s, "hole") and front < 0.6:  # behind and at the sides it lies on what is worn
            turn = np.arctan2(s.hole[:, 0] - axis[0], -(s.hole[:, 2] - axis[2]))
            spot = s.hole[np.argmin(np.abs((turn - math.atan2(d[0], -d[2]) + PI) % (2 * PI) - PI))]
            k = float(smooth(0.6 - front, 0, 0.3))
            far = np.hypot(spot[0] - axis[0], spot[2] - axis[2]) + 0.075
            now = np.hypot(low[0] - axis[0], low[2] - axis[2])
            low = low + d * max(0, far - now) * k
            low[1] = low[1] + k * min(0, spot[1] - 0.05 - low[1])
        rows[0].append(base)
        rows[1].append(top)
        rows[2].append(out)
        rows[3].append(low)
        rows[4].append(low - d * 0.03 + np.array([0, 0.01, 0]))
    return sheet(np.array(rows), paint, density)


def neck_of(s, angle):
    """How far the skin of the neck is from its middle."""
    if not hasattr(s, "_neck"):
        level = np.array([0, s.neck[1] + 0.02, s.neck[2] + 0.02])
        ring = np.linspace(PI, -PI, 25)
        r = tailor.fill_gaps(tailor.reach(s.skin, level, outward(ring[:-1]), 1.2 * s.u), 0.55 * s.u)
        s._neck = ring[::-1], np.append(r, r[0])[::-1]
    return float(np.interp((angle + PI) % (2 * PI) - PI, *s._neck))


def follow(s, points, off=0.03):
    """Lays a line on the front of the last torso that was made: [(x, y)] -> points `off` in front of it."""
    grid = s.last.reshape(-1, 3)
    front = grid[grid[:, 2] < s.axis[2]]
    out = []
    for x, y in points:
        d = (front[:, 0] - x) ** 2 + ((front[:, 1] - y) * 1.0) ** 2
        near = np.argsort(d)[:4]
        w = 1 / (d[near] + 1e-4)
        out.append((x, y, (front[near, 2] * w).sum() / w.sum() - off))
    return out


def plain(colour, rough=0.6, metal=0.0, uneven=0.12, seed=0):
    def paint(c):
        c.coat(rgb(*colour), rough=rough, metal=metal)
        c.tint(1 - uneven + 2 * uneven * noise(np.stack([c.su, c.sv, c.su * 0], -1), 30, seed, 3))

    return paint


BRASS = plain((186, 150, 78), 0.34, 0.95, 0.2)
STEEL = plain((150, 150, 148), 0.36, 0.95, 0.18)


def leather(colour, seed=0, rough=0.42, scuffs=0.5, mud=0.0, lace=None, sole=(26, 23, 21), welt=(96, 82, 62)):
    def paint(c):
        c.coat(rgb(*colour), rough=rough)
        c.tint(0.8 + 0.4 * noise(c.p, 9, seed, 4))
        crease = ridges(c.p, (3, 6, 14), seed + 1, 2) * bump(c.v * 0 + c.p[..., 2], c.p[..., 2].min() + 0.5, 0.3)
        c.lift(0.008 * crease)
        c.coat(rgb(*colour) * 1.9 + 0.08, smooth(noise(c.p, 12, seed + 4, 4), 0.62, 0.8) * scuffs * 0.6, rough=0.7)
        if lace:
            along = c.p[..., 2]
            top = smooth(c.n[..., 1], 0.35, 0.7) * smooth(-along, -0.1, 0.0) * smooth(along, -0.62, -0.5)
            x = c.x - np.sign(c.x) * abs(c.x).mean()
            tongue = (1 - smooth(np.abs(x), 0.045, 0.06)) * top
            c.tint(0.6, tongue)
            rungs = smooth(np.sin(along * 62 + np.abs(x) * 20), 0.2, 0.6) * (1 - smooth(np.abs(x), 0.07, 0.085)) * top
            c.coat(rgb(*lace), rungs, rough=0.9)
            c.lift(0.014 * rungs)
        under = 1 - smooth(c.y, 0.052, 0.058)
        c.coat(rgb(*sole), under, rough=0.9)
        c.coat(rgb(*welt), stripe(c.y, 0.062, 0.012, 0.004), rough=0.8)
        if mud:
            c.dirt(mud, rgb(84, 68, 50), 5, seed + 8, 1 - 0.7 * smooth(c.y, 0.08, 0.3))

    return paint


def keys(s, at, paint=BRASS, count=3, ring=0.05, long=0.16):
    at = np.asarray(at, dtype=float)
    out = [tube([at + (ring * math.sin(a), ring * math.cos(a), 0) for a in np.linspace(0, 2 * PI, 9)], 0.008, paint, n=4, caps=False)]
    for i in range(count):
        lean = (i - (count - 1) / 2) * 0.35
        down = np.array([math.sin(lean), -math.cos(lean), 0])
        top = at + down * ring
        out.append(slab(top + down * 0.03 - (0, 0, 0.012 * i), (math.cos(lean), math.sin(lean), 0), -down, 0.05, 0.05, 0.01, paint))
        out.append(slab(top + down * (0.05 + long * 0.4) - (0, 0, 0.012 * i), (math.cos(lean), math.sin(lean), 0), -down, 0.02, long * 0.8, 0.008, paint))
    return out


def person(name, body):
    p = Person(name, body)
    return p, Shapes(body), Head(body)


# --------------------------------------------------------------------------------------------- Arthur


def arthur():
    """Night clerk, nineteen years at the desk. Olive vest, a key on a lanyard, one shoulder lower."""
    body = Human(
        1, 0.74, muscle=0.42, weight=0.56, height=0.45, tall=5.3,
        face={"head/head-oval": 0.4, "head/head-fat-incr": 0.15, "both/eyes/*-eye-bag-incr": 0.9, "both/eyes/*-eye-bag-out": 0.5, "both/eyes/*-eye-eyefold-down": 0.5,
              "both/eyes/*-eye-corner2-down": 0.4, "nose/nose-volume-incr": 0.35, "nose/nose-hump-incr": 0.35, "nose/nose-width2-incr": 0.2, "both/cheek/*-cheek-inner-decr": 0.5, "both/cheek/*-cheek-volume-decr": 0.4,
              "chin/chin-width-incr": 0.2, "mouth/mouth-angles-down": 0.5, "mouth/mouth-upperlip-volume-decr": 0.4, "forehead/forehead-scale-vert-incr": 0.2, "eyebrows/eyebrows-angle-up": 0.4, "neck/neck-double-incr": 0.35},
    )
    p, s, head = person("Arthur", body)
    skin = (208, 164, 138)
    dark = (52, 42, 36)
    olive, cream, grey = (80, 84, 56), (206, 196, 168), (56, 55, 56)

    turn, up = [0, 0.35, 0.62, 0.95, 1.2, 1.42, 1.6, 1.9, 2.15, PI], [46, 49, 55, 38, 14, 2, 14, 12, -16, -26]

    def line(a):  # thin hair, far back at the temples
        return float(np.interp(abs(a), turn, up))

    def edge(c):
        a = np.abs(c.around(0, head.centre[2]))
        above = np.degrees(np.arcsin(np.clip((c.p[..., 1] - head.centre[1]) / np.linalg.norm(c.p - head.centre, axis=-1), -1, 1)))
        low = np.interp(a, turn, up)
        return smooth(above, low - 8, low + 5) * (1 - smooth(np.abs(c.at[0]), 1.3, 1.36))

    p.add("Head", *head.patch(face_paint(skin, lips=(160, 106, 94), brows=(58, 46, 38), brow=0.8, stubble=0.36, old=0.85, bags=1.0, red=0.55, spots=0.35, scalp=dark, hairline=edge, seed=4)), *head.eyes((96, 86, 60), red=0.75))
    p.add("Head", hair(head, body, hair_paint(dark, (128, 116, 104), grey=0.34, shine=0.5, seed=4), line, lambda a, t: 0.028 + 0.012 * math.sin(a * 3 + 1) + 0.02 * float(smooth(abs(a), 2.2, 3)) * (1 - t), density=0.8))

    low, waist = s.hip + 0.12, s.waist
    v_low = s.shoulder - 1.15 * s.u

    def opening(y):  # half the width of the V of the vest, in studs
        return 0.03 + 0.30 * smooth(y, v_low, s.neck[1] - 0.1) ** 0.8

    def chest(c):
        front = smooth(-c.n[..., 2], 0.05, 0.35)
        cloth(c, cream, seed=20)
        drape(c, 0.008, 22)
        # The shirt between the edges of the vest
        inner = (1 - smooth(np.abs(c.x) - opening(c.y), -0.004, 0.004)) * front * smooth(c.y, v_low - 0.02, v_low)
        c.tint(0.88, stripe(c.x, 0, 0.12) * inner)
        c.lift(0.008, stripe(c.x, 0.0, 0.12) * inner)
        for y in np.arange(v_low - 0.02, s.neck[1] - 0.45, 0.21):
            button(c, 0, y, 0.02, (214, 206, 186), mask=inner)
        c.coat(rgb(150, 132, 104), smooth(c.y, s.neck[1] - 0.5, s.neck[1] - 0.05) * 0.4)  # sweat at the collar
        neck_skin = (1 - smooth(np.abs(c.x) - 0.075 * smooth(c.y, s.neck[1] - 0.42, s.neck[1] - 0.08), -0.01, 0.01)) * front * smooth(c.y, s.neck[1] - 0.44, s.neck[1] - 0.4)
        c.coat(rgb(*skin) * 0.92, neck_skin, rough=0.6)
        # The vest
        vest = np.clip(1 - inner, 0, 1) * (1 - smooth(c.y, s.neck[1] - 0.06, s.neck[1] - 0.03))
        cloth(c, olive, vest, seed=24, weave=0.002, uneven=0.14, scale=110)
        folds(c, bump(c.y, waist - 0.05, 0.4), 0.014, 25, 7, vest)
        drape(c, 0.012, 26, vest)
        c.lift(0.014 * vest)
        rim = np.abs(np.abs(c.x) - opening(c.y))
        c.tint(0.72, bump(rim, 0.03, 0.01) * vest * front * smooth(c.y, v_low, v_low + 0.05))
        closed = stripe(c.x, 0.035, 0.012) * (c.y < v_low) * front * vest
        c.tint(0.5, closed)
        c.lift(-0.012 * closed)
        for y in np.linspace(low + 0.12, v_low - 0.05, 4):
            button(c, 0.0, y, 0.026, (46, 42, 34), mask=vest)
        pocket(c, -0.3, low + 0.24, 0.3, 0.05, 0.9, mask=vest)
        pocket(c, 0.3, low + 0.24, 0.3, 0.05, 0.9, mask=vest)
        c.coat(rgb(*olive) * 1.35 + 0.03, smooth(noise(c.p, 4, 29, 4), 0.58, 0.8) * vest * 0.35)  # faded
        c.dirt(0.25, seed=31, mask=vest)

    p.add("UpperTorso", s.torso(chest, low, grow=lambda a, t: 0.035 + 0.02 * (1 - t), hem=0.06))
    p.add("UpperTorso", s.throat(skin_paint(skin, 0.7, seed=59)))
    p.add("UpperTorso", collar(s, lambda c: (cloth(c, cream, seed=33), c.tint(0.93), c.tint(0.8, bump(c.v, 0.25, 0.05))), gap=0.34, down=0.08))
    # Lanyard with the key of the motel, name tag
    path = follow(s, [(-0.2, s.neck[1] - 0.16), (-0.17, s.neck[1] - 0.4), (-0.06, s.neck[1] - 0.72), (0.0, v_low + 0.0)], 0.035)
    p.add("UpperTorso", tube(path, 0.014, plain((38, 38, 42), 0.9), n=4), tube([(-x, y, z) for x, y, z in path], 0.014, plain((38, 38, 42), 0.9), n=4))
    end = np.array(path[-1])
    p.add("UpperTorso", *keys(s, end + (0, -0.07, -0.02), count=1, ring=0.035, long=0.2))
    tag = follow(s, [(-0.36, s.shoulder - 0.75 * s.u)], 0.02)[0]
    p.add("UpperTorso", slab(tag, (-1, 0, 0.18), (0, 1, 0.1), 0.24, 0.08, 0.02, name_tag))

    def trousers(c):
        cloth(c, grey, seed=40, weave=0.001, uneven=0.1, rough=0.82)

    def seat(c):
        trousers(c)
        folds(c, smooth(-c.y, -(s.hip + 0.05), -(s.hip - 0.3)), 0.016, 41, 6)
        belt(c, waist - 0.1)

    p.add("LowerTorso", s.hips(seat, 0.028))
    for side in SIDES:
        sign = -1 if side == "Left" else 1
        knee = body.joints[side + "Knee"][1]

        def thigh(c, k=sign):
            trousers(c)
            folds(c, np.maximum(bump(c.y, s.hip - 0.1, 0.35), bump(c.y, knee, 0.3)), 0.016, 43 + k, 6)
            c.lift(0.008 * bump(c.around(k * abs(body.joints[side + "Hip"][0]), 0), 0, 0.05))  # the crease
            c.dirt(0.2, seed=45)

        def shin(c, k=sign):
            trousers(c)
            folds(c, np.maximum(bump(c.y, knee, 0.3), smooth(-c.y, -0.62, -0.2)), 0.02, 47 + k, 8)
            c.dirt(0.45, rgb(70, 60, 50), seed=49, mask=1 - smooth(c.y, 0.2, 0.8))

        def sleeve(c, k=sign):
            cloth(c, cream, seed=50 + k)
            folds(c, smooth(-c.y, -(s.shoulder - 0.1), -(s.shoulder - 0.5)), 0.012, 51 + k, 6)
            edge_y = c.p[..., 1].min()
            seam(c, c.y, edge_y + 0.1)
            c.coat(rgb(150, 132, 104), smooth(c.y, s.shoulder - 0.35, s.shoulder - 0.1) * 0.2)

        p.add(side + "UpperLeg", s.upper_leg(side, thigh, 0.03))
        p.add(side + "LowerLeg", s.lower_leg(side, shin, lambda t: 0.03 + 0.05 * (1 - t), low=0.13, extra=turn_under()))
        elbow = body.joints[side + "Elbow"][1]
        p.add(side + "UpperArm", s.upper_arm(side, sleeve, lambda t: 0.035 + 0.035 * (1 - t), low=elbow + 0.2, extra=turn_under()))
        p.add(side + "UpperArm", bare_upper_arm(s, side, skin_paint(skin, 0.6, seed=60 + sign), elbow + 0.28))
        p.add(side + "LowerArm", s.lower_arm(side, skin_paint(skin, 0.7, hair=0.35, seed=62 + sign), 0.0, skin=True))
        p.add(side + "Hand", hand(body, side, hand_paint(skin, 0.7, seed=64 + sign)))
        p.add(side + "Foot", s.shoe(side, leather((40, 33, 30), 70, 0.38, lace=(26, 22, 20)), sole=0.05))
    # A bunch of keys at the hip
    p.add("LowerTorso", *keys(s, (0.36, waist - 0.26, s.axis[2] - 0.42), STEEL, 3))
    return p


def name_tag(c):
    c.coat(rgb(214, 208, 190), rough=0.4)
    k = stripe(c.v, 0.62, 0.4, 0.03) * stripe(c.u, 0.5, 0.7, 0.02)
    c.coat(rgb(46, 42, 36), k * smooth(noise(np.stack([c.su, c.sv * 0.2, c.u * 0], -1), 70, 3, 1), 0.42, 0.55))
    c.tint(0.8, bump(c.u, 0, 0.05) + bump(c.u, 1, 0.05))


# --------------------------------------------------------------------------------------------- shared by the others


def trousers_and_boots(p, s, paint, boots, grow=0.03, wide=0.05, length=0.12, seat=None, top=None, muddy=0.4, mud=(84, 70, 54), seed=100, shoe=None, hidden=0.0):
    """paint(c, knee height or None) is the cloth. hidden: how much thinner the legs are above the hem of a long coat."""
    j = s.body.joints

    def pelvis(c):
        paint(c, None)
        folds(c, smooth(-c.y, -(s.hip + 0.05), -(s.hip - 0.3)), 0.016, seed, 6)
        if seat:
            seat(c)

    p.add("LowerTorso", s.hips(pelvis, grow, top=top))
    for number, side in enumerate(SIDES):
        knee = j[side + "Knee"][1]

        def thigh(c, k=number):
            paint(c, knee)
            folds(c, np.maximum(bump(c.y, s.hip - 0.1, 0.35), bump(c.y, knee, 0.3)), 0.018, seed + 3 + k, 6)
            c.dirt(0.15 + muddy * 0.3, seed=seed + 5)

        def shin(c, k=number):
            paint(c, knee)
            folds(c, np.maximum(bump(c.y, knee, 0.3), smooth(-c.y, -0.75, -0.2)), 0.024, seed + 7 + k, 8)
            c.dirt(0.35 + 0.5 * muddy, rgb(*mud), 3, seed + 9 + k, 1 - smooth(c.y, 0.25, 0.5 + 0.9 * muddy))
            c.dirt(0.5 * muddy, rgb(*mud) * 0.7, 9, seed + 11 + k, 1 - smooth(c.y, 0.3, 1.4))

        p.add(side + "UpperLeg", s.upper_leg(side, thigh, grow - hidden))
        p.add(side + "LowerLeg", s.lower_leg(side, shin, lambda t: grow + wide * (1 - t) - hidden * (1 - smooth(t, 0.1, 0.5)), low=length, extra=turn_under()))
        p.add(side + "Foot", s.shoe(side, boots, **(shoe or {})))


def long_sleeves(p, s, paint, grow=0.045, wide=0.02, cuff=None, seed=140, low=None, up=0.0):
    """Sleeves to the wrist. cuff(c, height of the edge) draws their end."""
    for number, side in enumerate(SIDES):
        elbow, wrist = s.body.joints[side + "Elbow"][1], s.body.joints[side + "Wrist"][1]

        def upper(c, k=number):
            paint(c)
            folds(c, np.maximum(bump(c.y, elbow, 0.32), 0.4 * bump(c.y, s.shoulder - 0.2, 0.3)), 0.02, seed + k, 8)

        def lower(c, k=number):
            paint(c)
            folds(c, np.maximum(bump(c.y, elbow, 0.3), 0.8 * bump(c.y, wrist + 0.2, 0.25)), 0.02, seed + 4 + k, 9)
            if cuff:
                cuff(c, c.p[..., 1].min() + 0.03)

        p.add(side + "UpperArm", s.upper_arm(side, upper, lambda t: grow + 0.01))
        p.add(side + "LowerArm", s.lower_arm(side, lower, lambda t: grow + wide * (1 - t), low=wrist + up if low is None else low, extra=turn_under()))


def simple_cuff(colour=None, high=0.13):
    def cuff(c, end):
        k = 1 - smooth(c.y, end + high - 0.004, end + high + 0.004)
        c.lift(0.008 * k)
        if colour:
            c.coat(rgb(*colour), k)
        seam(c, c.y, end + high)

    return cuff


def plaid(c, colours, scale=0.3, seed=0, mask=None):
    """Woven squares. colours: ground, dark bands, thin light line."""
    ground, dark, line = colours
    u, v = c.su / scale, c.sv / scale
    band = lambda t: smooth(np.abs((t % 1) - 0.5), 0.23, 0.26)
    cross = band(u) * 0.5 + band(v) * 0.5
    thread = noise(np.stack([c.su, c.sv, c.su * 0], -1), (90, 90, 1), seed, 2)
    base = mix(np.broadcast_to(rgb(*ground), (*cross.shape, 3)), rgb(*dark), np.clip(cross + (thread - 0.5) * 0.25, 0, 1))
    thin = np.maximum(1 - smooth(np.abs((u % 1) - 0.5), 0.025, 0.045), 1 - smooth(np.abs((v % 1) - 0.5), 0.025, 0.045))
    base = mix(base, rgb(*line), thin * 0.4)
    c.coat(base * (0.88 + 0.24 * noise(c.p, 3, seed + 1, 4))[..., None], mask, rough=0.92)
    c.lift(0.0014 * (thread - 0.5), mask)


def open_front(at, soft=0.012):
    """How far something open covers a dot: 1 where the outer layer is. at is half the opening, in radians."""
    return lambda c: smooth(np.abs(c.angle), at - soft, at + soft)


def layered(at, inside, outside):
    """The thickness of an open jacket: a step at both edges of its opening."""
    return (-at - 0.05, -at, at, at + 0.05), lambda a, t: np.where(np.abs(a) > at + 0.02, outside, inside)


def cap_brim(head, body, paint, up, long=0.36, half=0.82, drop=0.07, off=0.05, bend=0.05):
    """The peak of a cap, above and below."""
    tree = body.tree(body.faces("body", body.part_weight("head", "neck_01") > 0.3))
    centre = head.centre + (0, 0.1 * head.gap, 0)
    angles = np.linspace(half, -half, 11)
    d = tailor.tilt(angles, math.radians(up))
    r = tailor.fill_gaps(tailor.reach(tree, centre, d, 3 * head.gap), 1)
    root = centre + d * (r + off - 0.02)[:, None]
    rows = []
    for t in (0, 0.35, 0.7, 1.0):
        out = long * t * np.cos(angles / half * PI / 2 * 0.86)
        row = root + np.stack([np.sin(angles) * out * 0.35, -drop * t * t - bend * t * (np.abs(angles) / half) ** 2, -out], axis=1)
        rows.append(row)
    rows = np.array(rows)
    return [sheet(rows, paint), sheet(rows - (0, 0.022, 0), paint, flip=True)]


def sides_down(front, temple, ear, nape):
    """How low hair reaches around the head, in degrees: in front, at the temples, over the ears, in the neck."""
    turn = [0, 0.4, 0.75, 1.0, 1.22, 1.42, 1.6, 1.9, 2.15, PI]
    up = [front, front + 1, temple, temple * 0.6 + ear * 0.4, ear - 6, ear - 10, ear + 4, ear + 2, nape + 8, nape]
    low = lambda a: float(np.interp(abs(a), turn, up))

    def edge(head):
        def mask(c):
            a = np.abs(c.around(0, head.centre[2]))
            above = np.degrees(np.arcsin(np.clip((c.p[..., 1] - head.centre[1]) / np.linalg.norm(c.p - head.centre, axis=-1), -1, 1)))
            return smooth(above, np.interp(a, turn, up) - 5, np.interp(a, turn, up) + 7) * (1 - smooth(np.abs(c.at[0]), 1.3, 1.36))

        return mask

    return low, edge


def locks(p, head, paint, spots, size=0.032):
    """Loose strands. spots: (sideways, height, length) in eye distances from between the eyes."""
    g = head.gap
    for x, y, long in spots:
        sign = math.copysign(1, x)
        start = head.eye + np.array([x * g, y * g, (0.32 + 0.9 * max(0, abs(x) - 0.9)) * g])
        p.add("Head", tube([start, start + (0.16 * g * sign, -0.35 * long * g, -0.06 * g), start + (0.18 * g * sign, -0.75 * long * g, 0.0), start + (0.06 * g * sign, -1.1 * long * g, 0.08 * g)], [size * 0.6, size, size * 0.8, 0.008], paint, n=4))


def hands(p, body, skin, old=0.4, dirt=0.0, seed=160, paint=None):
    for number, side in enumerate(SIDES):
        p.add(side + "Hand", hand(body, side, paint or hand_paint(skin, old, dirt, seed=seed + number)))


# --------------------------------------------------------------------------------------------- Tomasz


def tomasz():
    """Long-haul driver. Three nights at the same table, in the same wet flannel."""
    body = Human(
        1, 0.64, muscle=0.5, weight=0.4, height=0.62, tall=5.55,
        face={"both/cheek/*-cheek-volume-decr": 1.0, "both/cheek/*-cheek-inner-decr": 0.9, "both/cheek/*-cheek-bones-incr": 0.5, "head/head-rectangular": 0.5, "head/head-fat-decr": 0.4, "nose/nose-hump-incr": 0.5, "nose/nose-scale-vert-incr": 0.3,
              "chin/chin-height-incr": 0.3, "chin/chin-width-incr": 0.35, "both/eyes/*-eye-bag-incr": 0.7, "both/eyes/*-eye-eyefold-down": 0.4, "mouth/mouth-lowerlip-volume-decr": 0.3, "eyebrows/eyebrows-trans-down": 0.3},
        curl={"Left": 5, "Right": 5},
    )
    p, s, head = person("Tomasz", body)
    skin, dark = (196, 152, 124), (66, 50, 38)
    red, black, tee = (112, 38, 32), (32, 26, 26), (112, 108, 92)
    low_hair, edge = sides_down(40, 26, 4, -20)
    p.add("Head", *head.patch(face_paint(skin, lips=(148, 98, 84), brows=(62, 46, 34), brow=0.95, brow_wide=1.1, stubble=0.62, stubble_colour=(82, 70, 60), old=0.75, bags=0.95, red=0.5, spots=0.3, scalp=dark, hairline=edge(head), wet=0.2, seed=5)), *head.eyes((92, 104, 108), red=0.8))
    p.add("Head", hair(head, body, hair_paint(dark, (120, 98, 76), 0.25, 0.4, seed=5), low_hair, lambda a, t: 0.03, density=0.6))
    # A trucker's cap: cloth in front, mesh at the back
    khaki = (118, 106, 78)

    def crown(c):
        cloth(c, khaki, seed=171, uneven=0.16)
        back = smooth(np.abs(c.around(0, head.centre[2])), 1.05, 1.1)
        flat = np.stack([c.su, c.sv, c.su * 0], -1)
        holes = smooth(np.abs((c.su / 0.05) % 1 - 0.5), 0.12, 0.25) * smooth(np.abs((c.sv / 0.05) % 1 - 0.5), 0.12, 0.25)
        c.coat(rgb(70, 62, 46), back)
        c.coat(rgb(28, 24, 20), back * holes * 0.8)
        panel = np.abs(c.around(0, head.centre[2]))
        c.tint(0.72, bump(panel, 0.0, 0.02) + bump(panel, 1.06, 0.03))
        bx, by = c.x / 0.17, (c.y - head.centre[1] - 1.42 * head.gap) / 0.085
        badge = (1 - smooth(np.maximum(np.abs(bx), np.abs(by)), 0.97, 1.0)) * (c.z < 0)
        c.coat(rgb(84, 56, 38), badge)
        c.lift(0.008 * badge)
        rim = smooth(np.maximum(np.abs(bx), np.abs(by)), 0.78, 0.82) - smooth(np.maximum(np.abs(bx), np.abs(by)), 0.88, 0.92)
        c.coat(rgb(188, 170, 124), badge * np.clip(rim, 0, 1))
        road = 1 - smooth(np.abs(np.abs(bx) - 0.1 - 0.35 * (0.6 - by) * 0.6), 0.05, 0.1)  # a road, no brand
        c.coat(rgb(188, 170, 124), badge * road * (np.abs(by) < 0.6))
        c.dirt(0.5, rgb(48, 40, 30), 3, 174, 1 - smooth(c.v, 0.0, 0.5))

    p.add("Head", hair(head, body, crown, lambda a: float(np.interp(abs(a), [0, 1.2, PI], [31, 25, 13])), lambda a, t: 0.075 + 0.03 * math.cos(a) * (1 - t), density=0.8, edge=0.25))
    p.add("Head", *cap_brim(head, body, lambda c: (cloth(c, khaki, seed=175), c.dirt(0.55, rgb(46, 38, 28), 5, 176), c.tint(0.75, bump(c.v, 0.12, 0.02) + bump(c.v, 0.2, 0.02))), 30))

    low = s.hip - 0.05
    at = 0.40
    front, grow = layered(at, 0.028, 0.085)

    def chest(c):
        cloth(c, tee, seed=180)
        drape(c, 0.01, 181)
        c.dirt(0.35, seed=182)
        outer = open_front(at)(c)
        before = c.height.copy()
        plaid(c, (red, black, (170, 120, 92)), 0.3, 183, outer)
        drape(c, 0.016, 184, outer)
        folds(c, bump(c.y, s.waist, 0.4), 0.016, 185, 6, outer)
        c.tint(0.62, bump(np.abs(c.angle), at + 0.02, 0.03))
        c.tint(0.8, bump(np.abs(c.angle), at + 0.14, 0.012) * outer)
        for y in np.linspace(low + 0.2, s.shoulder, 5):
            button(c, 0.27, y, 0.018, (196, 184, 160), mask=outer * (c.x > 0.1))
        pocket(c, -0.36, s.shoulder - 0.62 * s.u, 0.27, 0.28, 0.94, flap=0.09, mask=outer)
        pocket(c, 0.36, s.shoulder - 0.62 * s.u, 0.27, 0.28, 0.94, flap=0.09, mask=outer)
        wet = smooth(c.y, s.shoulder - 0.5, s.shoulder + 0.2) * noise(c.p, 3, 186, 3)
        c.tint(1 - 0.35 * wet, outer)
        c.rough = c.rough - 0.35 * wet * outer

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.05), s.throat(skin_paint(skin, 0.6, seed=187)))
    p.add("UpperTorso", collar(s, lambda c: (plaid(c, (red, black, (170, 120, 92)), 0.3, 188), c.tint(0.85)), gap=0.5, down=0.16, point=0.2, fall=0.2))
    long_sleeves(p, s, lambda c: (plaid(c, (red, black, (170, 120, 92)), 0.3, 190), c.tint(1 - 0.3 * smooth(c.y, s.shoulder - 0.6, s.shoulder) * noise(c.p, 4, 191, 3))), cuff=simple_cuff())
    trousers_and_boots(p, s, lambda c, knee: denim(c, (62, 78, 100), 192, 0.8, knee), leather((92, 64, 44), 193, 0.6, 0.6, mud=0.7, lace=(52, 42, 34), sole=(40, 34, 30)), grow=0.045, muddy=0.9, shoe=dict(shaft=0.2, wide=1.06), top=low + 0.1)
    hands(p, body, skin, 0.6, 0.45)
    return p


# --------------------------------------------------------------------------------------------- Maren


def skirt(s, paint, low, flare=0.32, waves=7, top=None, grow=0.03, front=(), layer=None, n=24, deep=0.025):
    """From the waist over the hips and down. It hangs from the hips and does not follow the legs."""
    angles = around(n, front)
    axis = np.array([0, 0, (s.axis[2] + s.body.joints["LeftHip"][2]) / 2])
    top = s.waist + 0.06 if top is None else top
    heights = np.linspace(top, s.hip - 0.12, 4)
    spots = [((0, y, axis[2]), 0.0) for y in heights]
    r = tailor.rings_of(s.trunk, spots, angles, 4 * s.u, limit=lambda o, d: np.full(len(d), 2.6 * s.u)) + grow
    rows = list(tailor.place(spots, angles, r))
    widest = np.maximum(r[-1], r[-1].mean() * 0.92)
    for y in np.linspace(s.hip - 0.12, low, 6)[1:]:
        t = (s.hip - 0.12 - y) / (s.hip - 0.12 - low)
        ring = widest * (1 + flare * t) + deep * t * np.cos(angles * waves + 0.6)
        rows.append(np.array([0, y, axis[2]]) + outward(angles) * ring[:, None])
    rows = np.array(rows)
    if layer is not None:
        share = (rows[..., 1].mean(axis=1) - low) / (top - low)
        for i, t in enumerate(share):
            rows[i] += outward(angles) * layer(angles, t)[:, None]
    flat = np.array([1, 0, 1])
    inside = rows[-1] * 1.0
    inside -= (inside - (0, low, axis[2])) * flat * 0.03
    lift = inside + (0, min(0.5, 0.5 * (s.hip - low)), 0) - (inside - (0, low, axis[2])) * flat * 0.15
    return sheet(np.concatenate([rows, [inside], [lift]]), paint)


def mug(at, seed=230):
    """A mug in a closed right hand. `at` is the middle of its bottom. The arms hang down here, so it lies along the
    grip, from the little finger to the thumb: it stands once the arm is held forward. The handle is away from the palm."""

    def glaze(c):
        c.coat(rgb(206, 196, 172), rough=0.22)
        c.tint(0.88 + 0.2 * noise(np.stack([c.su, c.sv, c.su * 0], -1), 14, seed, 3))
        c.coat(rgb(120, 92, 60), smooth(noise(np.stack([c.su * 9, c.sv, c.su * 0], -1), 5, seed + 1, 2), 0.6, 0.8) * smooth(c.v, 0.6, 1) * 0.5)

    def coffee(c):
        c.coat(rgb(30, 18, 12), rough=0.06)

    at = np.asarray(at, dtype=float)
    r, h = 0.125, 0.27
    lying = np.array([[0, -1, 0], [0, 0, -1], [1, 0, 0]], dtype=float)  # where x, y and z of a standing one point
    held = lambda p: at + np.asarray(p, dtype=float) @ lying
    ring = lambda k, y: held(outward(np.linspace(PI, -PI, 13)) * r * k + (0, y, 0))
    body_ = sheet(np.array([ring(0.88, h * 0.80), ring(0.90, h * 0.99), ring(1.0, h), ring(1.0, 0.03), ring(0.85, 0.0), ring(0.02, 0.0)]), glaze, 1.2)
    top = sheet(np.array([ring(0.02, h * 0.82), ring(0.9, h * 0.82)]), coffee)
    handle = tube([held((0, y, z)) for y, z in ((h * 0.85, -r), (h * 0.9, -r - 0.07), (h * 0.55, -r - 0.11), (h * 0.22, -r - 0.07), (h * 0.18, -r))], 0.02, glaze, n=5, caps=False)
    return [body_, top, handle]


def maren():
    """Night waitress. Pale blue apron over a patterned dress, the bun always neat."""
    body = Human(
        0, 0.76, muscle=0.42, weight=0.5, height=0.5, tall=5.05,
        face={"head/head-oval": 0.5, "both/cheek/*-cheek-bones-incr": 0.4, "both/cheek/*-cheek-volume-decr": 0.4, "both/eyes/*-eye-bag-incr": 0.55, "both/eyes/*-eye-corner2-down": 0.3, "nose/nose-scale-horiz-decr": 0.2, "nose/nose-hump-incr": 0.2,
              "mouth/mouth-upperlip-volume-decr": 0.3, "mouth/mouth-angles-down": 0.15, "chin/chin-prominent-incr": 0.2},
        curl={"Left": 14, "Right": 46}, thumb=26,
    )
    p, s, head = person("Maren", body)
    skin, grey = (204, 168, 146), (112, 106, 100)
    low_hair, edge = sides_down(48, 38, 8, -12)
    p.add("Head", *head.patch(face_paint(skin, lips=(158, 98, 90), brows=(92, 82, 74), brow=0.6, brow_wide=0.7, brow_up=0.02, old=0.8, bags=0.75, red=0.4, spots=0.15, scalp=grey, hairline=edge(head), pale=0.2, seed=6)), *head.eyes((92, 104, 116), red=0.5))
    back_hair = hair_paint(grey, (150, 145, 138), 0.7, 0.26, seed=6)
    p.add("Head", hair(head, body, back_hair, low_hair, lambda a, t: 0.05 + 0.02 * math.cos(a * 5) * t + 0.03 * float(smooth(abs(a), 1.8, 3)), density=0.9))
    p.add("Head", ball(head.centre + (0, 0.28 * head.gap, 1.72 * head.gap), (0.2, 0.2, 0.15), hair_paint(grey, (150, 145, 138), 0.7, 0.26, flow=(26, 8), seed=7), 10, 6))
    locks(p, head, hair_paint(grey, (150, 145, 138), 0.7, 0.26, seed=8), [(0.98, 0.75, 0.95), (-1.0, 0.7, 1.1), (1.12, 0.4, 0.8)])
    dress, dot, apron = (66, 72, 98), (128, 134, 160), (128, 156, 172)

    def cotton(c, seed=0):
        cloth(c, dress, seed=200 + seed)
        u, v = c.su / 0.085, c.sv / 0.085
        shift = np.floor(v) % 2 * 0.5
        far = np.hypot((u + shift) % 1 - 0.5, v % 1 - 0.5)
        c.coat(rgb(*dot), (1 - smooth(far, 0.13, 0.22)) * 0.8)

    low = s.waist - 0.06
    wide = 0.33  # half the bib of the apron, in studs

    def apron_cloth(c, k, seed):
        k = c.everywhere if k is None else k
        cloth(c, apron, k, seed=seed)
        drape(c, 0.012, seed + 1, k)
        c.dirt(0.35, rgb(110, 84, 58), 3.5, seed + 2, k)
        c.coat(rgb(96, 62, 40), smooth(noise(c.p, 5, seed + 3, 4), 0.66, 0.72) * k * 0.4)

    def chest(c):
        cotton(c)
        drape(c, 0.012, 202)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        for y in np.arange(s.shoulder - 0.86 * s.u, s.neck[1] - 0.2, 0.17):
            button(c, 0, y, 0.018, (200, 194, 180))
        bib = (1 - smooth(np.abs(c.x) - wide, -0.004, 0.004)) * (1 - smooth(c.y, s.shoulder - 0.98 * s.u, s.shoulder - 0.95 * s.u)) * front
        straps = stripe(np.abs(c.x), wide - 0.045, 0.07) * smooth(c.y, s.shoulder - 1.0 * s.u, s.shoulder - 0.96 * s.u)
        cross = stripe(np.abs(c.x), 0.24 - 0.0 * c.y, 0.07) * (1 - front) * smooth(c.y, s.waist, s.waist + 0.1)
        k = np.clip(bib + straps * front + cross, 0, 1)
        apron_cloth(c, k, 204)
        c.lift(0.014 * k)
        c.tint(0.82, bump(c.y, s.shoulder - 1.06 * s.u, 0.012) * bib)
        band = stripe(c.y, s.waist - 0.0, 0.12)
        apron_cloth(c, band, 208)
        c.lift(0.018 * band)

    p.add("UpperTorso", s.torso(chest, low, grow=0.032), s.throat(skin_paint(skin, 0.7, seed=209)))
    p.add("UpperTorso", collar(s, lambda c: (cotton(c, 5), c.tint(1.05)), gap=0.42, down=0.12, fall=0.15, point=0.1, stand=0.08))
    # The bow at the back
    bow = lambda c: apron_cloth(c, None, 212)
    knot = np.array([0, s.waist, s.axis[2] + 0.42])
    for sign in (-1, 1):
        p.add("LowerTorso", tube([knot, knot + (0.14 * sign, 0.05, 0.03), knot + (0.2 * sign, -0.03, 0.03), knot + (0.02 * sign, -0.01, 0.02)], [0.03, 0.05, 0.05, 0.02], bow, n=5))
        p.add("LowerTorso", slab(knot + (0.07 * sign, -0.32, 0.17), (-1, 0.12 * sign, 0), (0.12 * sign, 1, -0.32), 0.09, 0.6, 0.014, bow))
    hem = s.body.joints["LeftKnee"][1] - 0.42
    half = 1.12

    def skirt_paint(c):
        cotton(c, 9)
        folds_down = ridges(np.stack([np.cos(c.angle) * 2.4, c.y * 0.15, np.sin(c.angle) * 2.4], -1), 1.6, 214, 2)
        c.lift(0.02 * folds_down * smooth(-c.y, -s.hip - 0.1, -s.hip + 0.6))
        c.tint(1 + 0.14 * folds_down)
        k = (1 - smooth(np.abs(c.angle), half - 0.012, half + 0.012)) * smooth(c.y, hem + 0.24, hem + 0.25)
        apron_cloth(c, k, 216)
        c.tint(0.7, bump(np.abs(c.angle), half + 0.02, 0.03) * smooth(c.y, hem + 0.2, hem + 0.26))
        c.tint(0.84, bump(np.abs(c.angle), half - 0.05, 0.012) * k)
        c.tint(0.84, bump(c.y, hem + 0.29, 0.012) * k)
        pocket(c, -0.22, s.hip - 0.12, 0.3, 0.3, 0.97, mask=k)
        pocket(c, 0.22, s.hip - 0.12, 0.3, 0.3, 0.97, mask=k)
        c.dirt(0.3, seed=219, mask=1 - smooth(c.y, hem, hem + 0.5))

    p.add("LowerTorso", skirt(s, skirt_paint, hem, 0.16, front=(-half - 0.05, -half, half, half + 0.05), layer=lambda a, t: np.where((np.abs(a) < half + 0.02) & (t > 0.13), 0.022, 0.0)))
    for number, side in enumerate(SIDES):
        elbow = body.joints[side + "Elbow"][1]
        p.add(side + "UpperArm", s.upper_arm(side, lambda c: (cotton(c, 12), folds(c, bump(c.y, elbow + 0.4, 0.3), 0.012, 221, 6), seam(c, c.y, c.p[..., 1].min() + 0.08)), lambda t: 0.035 + 0.04 * (1 - t), low=elbow + 0.3, extra=turn_under()))
        p.add(side + "UpperArm", bare_upper_arm(s, side, skin_paint(skin, 0.5, seed=222 + number), elbow + 0.38))
        p.add(side + "LowerArm", s.lower_arm(side, skin_paint(skin, 0.6, seed=224 + number), 0.0, skin=True))
        stocking = lambda c: (skin_paint(skin, 0.3, seed=226)(c), c.coat(rgb(170, 132, 108), rough=0.5), c.tint(0.9 + 0.2 * noise(c.p, 4, 227, 3)))
        p.add(side + "UpperLeg", s.upper_leg(side, stocking, 0.0, n=8, steps=3, skin=True, density=0.3))
        p.add(side + "LowerLeg", s.lower_leg(side, stocking, 0.002, n=10, skin=True, low=0.12))
        p.add(side + "Foot", s.shoe(side, leather((34, 30, 32), 228, 0.35, 0.3), shaft=-0.03, wide=0.92, toe=0.85))
    hands(p, body, skin, 0.75)
    p.add("RightHand", *mug(body.joints["RightWrist"] + np.array([-0.12, -0.38, 0.13])))
    return p


# --------------------------------------------------------------------------------------------- Ray


def ray():
    """Night mechanic. Oil that no soap takes off, and a rag in the belt."""
    body = Human(
        1, 0.62, {"asian": 0.45, "caucasian": 0.55}, muscle=0.66, weight=0.72, height=0.38, tall=5.25,
        face={"head/head-square": 0.5, "head/head-fat-incr": 0.35, "nose/nose-width2-incr": 0.5, "nose/nose-width3-incr": 0.4, "nose/nose-volume-incr": 0.3, "chin/chin-width-incr": 0.5, "both/eyes/*-eye-bag-incr": 0.5, "eyebrows/eyebrows-trans-down": 0.4, "neck/neck-scale-horiz-incr": 0.4},
        curl={"Left": 24, "Right": 44}, thumb=22,
    )
    p, s, head = person("Ray", body)
    skin, black = (172, 124, 92), (32, 28, 27)
    navy = (46, 56, 76)
    low_hair, edge = sides_down(40, 30, 4, -20)
    p.add("Head", *head.patch(face_paint(skin, lips=(138, 88, 74), brows=(34, 28, 26), brow=1.0, brow_wide=1.35, stubble=0.7, stubble_colour=(52, 46, 44), old=0.6, bags=0.7, red=0.35, spots=0.3, scalp=black, hairline=edge(head), seed=7, also=lambda c: c.dirt(0.3, rgb(40, 34, 30), 6, 241))), *head.eyes((58, 40, 28), red=0.7))
    p.add("Head", hair(head, body, hair_paint(black, (86, 78, 74), 0.25, 0.45, seed=8), low_hair, lambda a, t: 0.055 + 0.02 * math.sin(a * 4) + 0.03 * math.cos(a) * (1 - t)))

    def overall(c, seed=0):
        cloth(c, navy, seed=250 + seed, weave=0.002, uneven=0.16)
        c.coat(rgb(*navy) * 1.6 + 0.03, smooth(noise(c.p, 3, 251 + seed, 4), 0.56, 0.8) * 0.4)
        c.dirt(0.55, rgb(26, 23, 21), 2.6, 252 + seed)
        c.coat(rgb(94, 70, 46), smooth(noise(c.p, 4, 253 + seed, 4), 0.62, 0.74) * 0.4)

    def chest(c):
        overall(c)
        drape(c, 0.015, 256)
        folds(c, bump(c.y, s.waist, 0.4), 0.02, 257, 7)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        zip_ = stripe(c.x, 0, 0.07) * front
        c.lift(0.01 * zip_)
        c.tint(0.72, (bump(np.abs(c.x), 0.04, 0.012)) * front)
        teeth = stripe(c.x, 0, 0.018) * front
        c.coat(rgb(150, 142, 120), teeth * smooth(np.sin(c.y * 230), -0.2, 0.4), rough=0.4, metal=0.8)
        pocket(c, -0.38, s.shoulder - 0.62 * s.u, 0.32, 0.3, 0.95, flap=0.1)
        pocket(c, 0.38, s.shoulder - 0.62 * s.u, 0.32, 0.3, 0.95, flap=0.1)
        patch = (1 - smooth(np.maximum(np.abs(c.x + 0.38) - 0.12, np.abs(c.y - s.shoulder + 0.28 * s.u) - 0.045), -0.004, 0.004)) * front
        c.coat(rgb(206, 196, 168), patch)
        c.coat(rgb(130, 34, 28), patch * smooth(noise(np.stack([c.x, c.y * 0.3, c.x * 0], -1), 44, 258, 1), 0.48, 0.56))

    p.add("UpperTorso", s.torso(chest, s.waist - 0.02, grow=0.05), s.throat(skin_paint(skin, 0.5, seed=259)))
    p.add("UpperTorso", collar(s, lambda c: (overall(c, 9), c.tint(0.95)), gap=0.45, down=0.14, point=0.12, fall=0.17))

    def seat(c):
        belt(c, s.waist - 0.12, 0.13, (62, 46, 34))

    trousers_and_boots(p, s, lambda c, knee: overall(c, 12), leather((58, 44, 34), 261, 0.6, 0.7, mud=0.35, lace=(40, 34, 30)), grow=0.055, wide=0.05, muddy=0.35, mud=(46, 40, 34), seat=seat, shoe=dict(wide=1.12, toe=1.15, shaft=0.18))
    for number, side in enumerate(SIDES):
        elbow = body.joints[side + "Elbow"][1]
        roll = elbow - 0.16
        p.add(side + "UpperArm", s.upper_arm(side, lambda c, k=number: (overall(c, 16 + k), folds(c, bump(c.y, elbow, 0.45), 0.024, 263 + k, 8)), 0.05))
        p.add(side + "LowerArm", s.lower_arm(side, lambda c, k=number: (overall(c, 20 + k), c.tint(1.12), seam(c, c.y, roll + 0.07), seam(c, c.y, roll + 0.14)), lambda t: 0.06 + 0.02 * (1 - t), steps=3, low=roll, extra=turn_under()))
        j = body.joints
        save = j[side + "Elbow"].copy()
        j[side + "Elbow"][1] = roll + 0.08
        p.add(side + "LowerArm", s.lower_arm(side, skin_paint(skin, 0.6, hair=0.6, dirt=0.45, seed=266 + number), 0.0, skin=True, cap=0, steps=4))
        j[side + "Elbow"][:] = save
    hands(p, body, skin, 0.7, 0.8)
    # The rag, tucked in at the side
    rag = lambda c: (cloth(c, (150, 128, 96), seed=270, uneven=0.2), folds(c, c.everywhere, 0.02, 271, 3), c.dirt(0.8, rgb(40, 32, 26), 6, 272))
    top = np.array([-0.44, s.waist - 0.1, s.axis[2] - 0.36])
    p.add("LowerTorso", tube([top + (0, 0.03, 0.04), top + (0, 0.02, -0.03), top + (-0.02, -0.2, -0.05), top + (-0.04, -0.5, -0.04), top + (-0.05, -0.66, -0.02)], [0.05, 0.07, 0.09, 0.13, 0.12], rag, n=7))
    pouch = lambda c: (leather((70, 52, 38), 273, 0.7, 0.6)(c), c.tint(0.7, bump(c.v, 0.6, 0.04)))
    p.add("LowerTorso", slab((0.52, s.waist - 0.24, s.axis[2] - 0.32), (-1, 0, 0.75), (0, 1, 0), 0.24, 0.28, 0.1, pouch))
    # The wrench he never puts down
    wrist = body.joints["RightWrist"]
    grip = wrist + np.array([-0.06, -0.44, -0.1])
    p.add("RightHand", slab(grip + (0, 0, -0.1), (0, 1, 0), (0, 0, -1), 0.07, 0.9, 0.035, STEEL), slab(grip + (0, 0.0, -0.58), (0, 1, 0), (0, 0, -1), 0.17, 0.14, 0.05, STEEL), slab(grip + (0, 0, 0.36), (0, 1, 0), (0, 0, -1), 0.14, 0.12, 0.05, STEEL))
    return p


# --------------------------------------------------------------------------------------------- Elena


def elena():
    """Late-night housekeeper. A burgundy cardigan, a folded towel, every key of the motel."""
    body = Human(
        0, 0.78, {"caucasian": 0.7, "asian": 0.3}, muscle=0.4, weight=0.6, height=0.34, tall=4.95,
        face={"head/head-round": 0.35, "both/cheek/*-cheek-volume-incr": 0.2, "both/eyes/*-eye-bag-incr": 0.6, "both/eyes/*-eye-eyefold-down": 0.4, "nose/nose-width2-incr": 0.25, "mouth/mouth-angles-down": 0.2, "chin/chin-width-incr": 0.15},
        curl={"Left": 40, "Right": 18},
    )
    p, s, head = person("Elena", body)
    skin, grey = (184, 138, 108), (76, 70, 68)
    low_hair, edge = sides_down(46, 36, 6, -14)
    p.add("Head", *head.patch(face_paint(skin, lips=(146, 90, 78), brows=(58, 48, 44), brow=0.7, brow_wide=0.8, old=0.85, bags=0.8, red=0.35, spots=0.2, scalp=grey, hairline=edge(head), seed=9)), *head.eyes((66, 46, 32), red=0.6))
    p.add("Head", hair(head, body, hair_paint(grey, (134, 127, 120), 0.6, 0.26, seed=9), low_hair, lambda a, t: 0.045 + 0.02 * float(smooth(abs(a), 1.8, 3))))
    p.add("Head", ball(head.centre + (0, -0.45 * head.gap, 1.5 * head.gap), (0.17, 0.15, 0.13), hair_paint(grey, (134, 127, 120), 0.6, 0.26, flow=(26, 8), seed=10), 10, 6))
    wine, scrub, slacks = (104, 38, 44), (128, 130, 134), (88, 88, 92)

    def knit(c, k=None, seed=0):
        cloth(c, wine, k, seed=280 + seed, weave=0.0, rough=0.95, uneven=0.12)
        u, v = c.su / 0.045, c.sv / 0.038
        loops = np.abs(((v + np.abs((u % 1) - 0.5) * 1.2) % 1) - 0.5) * 2
        c.lift(0.006 * loops, k)
        c.tint(0.86 + 0.24 * loops, k)

    low, at = s.hip - 0.02, 0.44
    front, grow = layered(at, 0.03, 0.09)

    def chest(c):
        cloth(c, scrub, seed=284)
        drape(c, 0.01, 285)
        neck = (1 - smooth(np.abs(c.x) - 0.36 * np.clip((c.y - (s.shoulder - 0.62 * s.u)) / (0.9 * s.u), 0, 1), -0.004, 0.004)) * smooth(-c.n[..., 2], 0, 0.3)
        c.coat(rgb(*skin) * 0.95, neck, rough=0.6)
        c.tint(0.75, bump(np.abs(c.x) - 0.36 * np.clip((c.y - (s.shoulder - 0.62 * s.u)) / (0.9 * s.u), 0, 1), 0.03, 0.02) * smooth(c.y, s.shoulder - 0.7 * s.u, s.shoulder - 0.6 * s.u))
        outer = open_front(at)(c)
        knit(c, outer)
        folds(c, bump(c.y, s.waist, 0.45), 0.02, 286, 5, outer)
        c.lift(0.012 * outer * (1 - smooth(np.abs(c.angle), at + 0.13, at + 0.15)))
        c.tint(0.6, bump(np.abs(c.angle), at + 0.02, 0.035))
        for y in np.linspace(low + 0.15, s.shoulder - 0.3, 5):
            button(c, 0.29, y, 0.024, (58, 26, 28), mask=outer * (c.x > 0.1))
        rib = 1 - smooth(c.y, low + 0.11, low + 0.13)
        c.lift(0.01 * rib * np.sin(c.angle * 90) * outer)

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.03), s.throat(skin_paint(skin, 0.6, seed=287)))
    long_sleeves(p, s, lambda c: knit(c, None, 4), 0.05, 0.02, cuff=lambda c, end: c.lift(0.01 * (1 - smooth(c.y, end + 0.12, end + 0.14)) * np.sin(c.su * 130)))
    trousers_and_boots(p, s, lambda c, knee: cloth(c, slacks, seed=290), leather((44, 38, 38), 291, 0.5, 0.4), grow=0.04, muddy=0.1, top=low + 0.1, shoe=dict(wide=0.98, shaft=0.02))
    hands(p, body, skin, 0.7)
    p.add("LowerTorso", *keys(s, (0.4, low - 0.02, s.axis[2] - 0.5), BRASS, 4, 0.075, 0.2))
    # The towel, held against her with the left arm
    towel = lambda c: (cloth(c, (214, 210, 198), seed=294, weave=0.004, scale=60), c.coat(rgb(130, 150, 164), stripe(c.v, 0.2, 0.05) * 0.7), c.tint(0.8, bump(c.v % 0.25, 0.125, 0.03)))
    wrist = body.joints["LeftWrist"]
    at_hand = wrist + np.array([0.13, -0.36, -0.02])
    p.add("LeftHand", *[slab(at_hand + (0.055 * k - 0.02, 0, 0), (0, 0, -1), (0, 1, 0), 0.72 - 0.02 * k, 0.5, 0.06, towel) for k in range(2)])
    p.add("LeftHand", slab(at_hand + (-0.02, 0, 0), (0, 0, 1), (0, 1, 0), 0.72, 0.5, 0.05, towel))
    return p


# --------------------------------------------------------------------------------------------- Walter Briggs


def briggs():
    """Retired road worker, called Mr. Briggs in the game: Walt is already somebody else."""
    body = Human(
        1, 0.92, muscle=0.36, weight=0.52, height=0.45, tall=5.25,
        face={"head/head-rectangular": 0.3, "both/cheek/*-cheek-volume-decr": 0.7, "both/eyes/*-eye-bag-incr": 0.9, "both/eyes/*-eye-eyefold-down": 0.7, "nose/nose-volume-incr": 0.6, "nose/nose-point-down": 0.5, "nose/nose-hump-incr": 0.4, "mouth/mouth-upperlip-volume-decr": 0.6, "mouth/mouth-lowerlip-volume-decr": 0.4,
              "both/ears/*-ear-scale-incr": 0.5, "chin/chin-height-decr": 0.2, "neck/neck-double-incr": 0.4},
        curl={"Left": 36, "Right": 36},
    )
    p, s, head = person("Briggs", body)
    skin, white = (206, 160, 138), (164, 160, 152)
    low_hair, edge = sides_down(50, 40, 4, -20)
    p.add("Head", *head.patch(face_paint(skin, lips=(158, 108, 98), brows=(150, 144, 134), brow=0.9, brow_wide=1.3, stubble=0.4, stubble_colour=(158, 152, 146), old=1.15, bags=1.0, red=0.7, spots=0.6, scalp=white, hairline=edge(head), seed=12)), *head.eyes((104, 120, 128), white=(206, 194, 178), red=0.9))
    p.add("Head", hair(head, body, hair_paint(white, (206, 204, 198), 0.6, 0.35, seed=12), low_hair, lambda a, t: 0.035, density=0.6))
    # Flat cap
    tweed = (70, 66, 56)

    def wool(c, seed=0):
        cloth(c, tweed, seed=300 + seed, weave=0.004, rough=0.97, uneven=0.2, scale=70)
        herring = np.abs(((c.su / 0.07 + np.abs((c.sv / 0.05) % 2 - 1)) % 1) - 0.5)
        c.tint(0.85 + 0.5 * herring)

    p.add("Head", hair(head, body, lambda c: (wool(c), c.tint(0.75, bump(c.v, 0.12, 0.03))), lambda a: float(np.interp(abs(a), [0, 1.2, PI], [33, 24, 10])), lambda a, t: 0.07 + 0.10 * max(0, math.cos(a)) * math.sin(PI * min(t * 1.15, 1)) + 0.05 * math.sin(PI * t), density=0.7, edge=0.2))
    p.add("Head", *cap_brim(head, body, lambda c: wool(c, 3), 31, long=0.27, half=1.0, drop=0.09, off=0.09, bend=0.07))
    tan, plum = (136, 100, 58), ((58, 60, 66), (32, 32, 36), (96, 60, 50))
    low, at = s.hip - 0.02, 0.3
    front, grow = layered(at, 0.03, 0.1)

    def corduroy(c, k=None, seed=0, colour=tan):
        cloth(c, colour, k, seed=306 + seed, weave=0.0, rough=0.95, uneven=0.14)
        rib = np.sin(c.su * 2 * PI / 0.042)
        c.lift(0.005 * rib, k)
        c.tint(0.92 + 0.12 * rib, k)
        c.coat(rgb(*colour) * 1.35, smooth(noise(c.p, 3, 307 + seed, 4), 0.56, 0.8) * (0.4 if k is None else 0.4 * k))

    def chest(c):
        plaid(c, plum, 0.22, 310)
        for y in np.arange(low, s.neck[1] - 0.2, 0.2):
            button(c, 0, y, 0.017, (170, 162, 146))
        outer = open_front(at)(c)
        corduroy(c, outer)
        drape(c, 0.02, 312, outer)
        folds(c, bump(c.y, s.waist, 0.45), 0.02, 313, 5, outer)
        c.tint(0.6, bump(np.abs(c.angle), at + 0.02, 0.04))
        for y in np.linspace(low + 0.2, s.shoulder - 0.5, 4):
            button(c, 0.24, y, 0.032, (66, 46, 30), mask=outer * (c.x > 0.1))
        pocket(c, -0.42, s.waist + 0.02, 0.36, 0.34, 0.95, flap=0.1, mask=outer)
        pocket(c, 0.42, s.waist + 0.02, 0.36, 0.34, 0.95, flap=0.1, mask=outer)
        c.dirt(0.3, seed=314)

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.05), s.throat(skin_paint(skin, 0.8, seed=315)))
    p.add("UpperTorso", collar(s, lambda c: corduroy(c, None, 8, (74, 50, 34)), gap=0.55, wide=0.05, down=0.2, point=0.16, fall=0.24, spread=0.09))
    long_sleeves(p, s, lambda c: corduroy(c, None, 11), 0.065, 0.02, cuff=simple_cuff())
    trousers_and_boots(p, s, lambda c, knee: cloth(c, (78, 74, 64), seed=318, uneven=0.14), leather((74, 54, 40), 319, 0.55, 0.6, mud=0.3, lace=(48, 38, 30)), grow=0.045, muddy=0.3, top=low + 0.1)
    hands(p, body, skin, 0.95)
    return p


# --------------------------------------------------------------------------------------------- Sienna


def hood(head, body, paint, lining, thick=0.09, open_=0.62, top=50, low=-62):
    """A hood that is up, with its inside."""
    edge = lambda a: float(np.interp(abs(a), [0, open_ * 0.7, open_, open_ + 0.3, PI], [top, top - 9, top - 24, low, low]))
    out = lambda a, t: thick + 0.05 * float(smooth(abs(a), 2.0, 3.0)) + 0.07 * max(0.0, math.cos(a)) * t
    outer = hair(head, body, paint, edge, out, n=18, m=8, edge=0.0)
    rows = outer.grid[0]
    rows[-1] = rows[-2] + (rows[-1] - rows[-2]) * 0.55 + outward(np.array([0.0]))[0] * 0.0
    centre = head.centre
    fixed = sheet(rows, paint)
    inside = rows[-4:]
    inner = inside - (inside - centre) / np.linalg.norm(inside - centre, axis=2, keepdims=True) * 0.03
    rim = sheet(np.array([rows[-1], inner[-1]]), paint)
    return [fixed, sheet(inner, lining, 0.5, flip=True), rim]


def sienna():
    """Stranded traveller. A raincoat that never dries, a bag she does not put down."""
    body = Human(
        0, 0.52, {"caucasian": 0.6, "asian": 0.4}, muscle=0.45, weight=0.42, height=0.58, tall=5.15,
        face={"head/head-oval": 0.5, "both/eyes/*-eye-bag-incr": 0.35, "both/eyes/*-eye-scale-incr": 0.25, "mouth/mouth-upperlip-volume-incr": 0.2, "mouth/mouth-angles-down": 0.25, "nose/nose-scale-horiz-decr": 0.2, "face/jawOpen": 0.05},
        curl={"Left": 30, "Right": 52}, thumb=22,
    )
    p, s, head = person("Sienna", body)
    skin, brown = (206, 170, 150), (40, 28, 24)
    green, jumper = (44, 62, 44), (104, 86, 66)
    low_hair, edge = sides_down(48, 30, -2, -24)
    p.add("Head", *head.patch(face_paint(skin, lips=(162, 104, 98), brows=(48, 36, 30), brow=0.75, brow_wide=0.85, old=0.12, bags=0.8, red=0.4, spots=0.25, scalp=brown, hairline=edge(head), wet=0.5, pale=0.3, seed=14)), *head.eyes((84, 64, 44), red=0.55))
    p.add("Head", hair(head, body, hair_paint(brown, (74, 54, 44), 0.2, 0.7, wet=0.5, seed=14), low_hair, lambda a, t: 0.035, density=0.6, n=16, m=6))

    def rubber(c, seed=0):
        c.coat(rgb(*green), rough=0.42)
        c.tint(0.86 + 0.28 * noise(c.p, 2.6, 330 + seed, 4))
        c.coat(rgb(*green) * 1.5 + 0.02, smooth(noise(c.p, 5, 331 + seed, 4), 0.58, 0.8) * 0.3, rough=0.5)
        drops = smooth(noise(c.p, 48, 332 + seed, 1), 0.8, 0.88)
        c.lift(0.003 * drops)
        c.rough = np.clip(c.rough - 0.2 * drops, 0.06, 1)
        runs = smooth(ridges(c.p, (16, 1.4, 16), 333 + seed, 2), 0.72, 0.95)
        c.rough = np.clip(c.rough - 0.16 * runs, 0.06, 1)
        c.tint(1 - 0.16 * runs)

    wet_hair = hair_paint(brown, (74, 54, 44), 0.1, 0.75, flow=(60, 2), wet=0.6, seed=15)
    for sign in (-1, 1):
        g = head.gap
        temple = head.eye + np.array([0.86 * g * sign, 0.62 * g, 0.18 * g])
        p.add("Head", tube([temple, temple + (0.10 * g * sign, -0.7 * g, -0.03 * g), temple + (0.08 * g * sign, -1.5 * g, 0.05 * g), temple + (0.02 * g * sign, -2.5 * g, 0.12 * g)], [0.035, 0.045, 0.035, 0.012], wet_hair, n=5))
    p.add("Head", *hood(head, body, lambda c: (rubber(c), c.tint(0.7, bump(c.v, 0.06, 0.025)), drape(c, 0.02, 335)), lambda c: c.coat(rgb(20, 24, 20), rough=0.9)))
    low, at = s.hip + 0.02, 0.24
    front, grow = layered(at, 0.03, 0.12)

    def chest(c):
        cloth(c, jumper, seed=338, weave=0.003, scale=70)
        drape(c, 0.012, 339)
        outer = open_front(at)(c)
        keep = c.colour.copy(), c.rough.copy(), c.height.copy()
        rubber(c, 4)
        drape(c, 0.026, 341)
        folds(c, bump(c.y, s.waist, 0.45), 0.022, 342, 5)
        c.colour, c.rough, c.height = mix(keep[0], c.colour, outer), mix(keep[1], c.rough, outer), mix(keep[2], c.height, outer)
        c.tint(0.55, bump(np.abs(c.angle), at + 0.02, 0.05))
        for y in np.linspace(low + 0.3, s.shoulder - 0.2, 5):
            button(c, 0.21, y, 0.026, (120, 112, 92), 0.3, mask=outer * (c.x > 0.1))
        for x in (-0.4, 0.4):
            pocket(c, x, s.hip + 0.27, 0.36, 0.32, 0.92, flap=0.12, mask=outer)

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.05), s.throat(skin_paint(skin, 0.2, seed=343)))

    def tails(c):
        rubber(c, 4)
        drape(c, 0.026, 341)
        c.tint(0.6, bump(np.abs(c.angle), at + 0.05, 0.05))
        seam(c, c.y, s.hip - 0.40)

    p.add("LowerTorso", skirt(s, tails, s.hip - 0.46, 0.1, waves=5, top=s.hip + 0.12, grow=0.11, front=front, n=20, deep=0.012, layer=lambda a, t: np.where(np.abs(a) > at + 0.02, 0.0, -0.3)))
    p.add("UpperTorso", collar(s, lambda c: (rubber(c, 8), c.tint(0.9)), gap=0.35, wide=0.07, down=0.1, point=0.05, fall=0.22, spread=0.12))
    long_sleeves(p, s, lambda c: rubber(c, 11), 0.08, 0.03, cuff=simple_cuff())
    trousers_and_boots(p, s, lambda c, knee: (denim(c, (48, 58, 76), 346, 0.45, knee), c.tint(0.85)), leather((86, 60, 42), 347, 0.5, 0.5, mud=0.8, lace=(50, 40, 32)), grow=0.03, wide=0.03, muddy=1.0, top=s.hip + 0.1, shoe=dict(shaft=0.2))
    hands(p, body, skin, 0.15)
    # Her phone, face down in the palm
    wrist = body.joints["LeftWrist"]
    glass = lambda c: (c.coat(rgb(20, 20, 22), rough=0.12), c.coat(rgb(46, 48, 52), bump(c.u, 0, 0.08) + bump(c.u, 1, 0.08), rough=0.3))
    phone = wrist + np.array([0.06, -0.42, -0.08])
    p.add("LeftHand", slab(phone, (0, 0, -1), (0, 1, 0), 0.19, 0.36, 0.03, glass), slab(phone + (0.001, 0, 0), (0, 0, 1), (0, 1, 0), 0.19, 0.36, 0.002, glass))
    # The duffel bag hangs from her right hand
    canvas = lambda c: (cloth(c, (92, 82, 62), seed=350, weave=0.003, scale=80), folds(c, c.everywhere, 0.02, 351, 4), c.dirt(0.6, rgb(58, 46, 34), 3, 352), c.coat(rgb(56, 40, 28), stripe(c.u, 0.12, 0.02) + stripe(c.u, 0.88, 0.02)), seam(c, c.v, 0.5))
    strap = lambda c: cloth(c, (62, 50, 36), seed=353)
    grip = body.joints["RightWrist"] + np.array([-0.06, -0.46, -0.02])
    middle = grip + (0.10, -0.66, 0.0)
    along = np.array([0, 0, 1.0])
    p.add("RightHand", tube([middle + along * z + (0, d, 0) for z, d in ((-0.56, 0.0), (-0.52, 0), (-0.3, -0.02), (0, -0.035), (0.3, -0.02), (0.52, 0), (0.56, 0.0))], [0.12, 0.23, 0.27, 0.28, 0.27, 0.23, 0.12], canvas, n=12))
    for x in (-0.1, 0.1):
        p.add("RightHand", tube([middle + (x, 0.24, -0.24), grip + (x * 0.25, 0.02, -0.09), grip + (x * 0.25, 0.03, 0.09), middle + (x, 0.24, 0.24)], 0.022, strap, n=4))
    return p


# --------------------------------------------------------------------------------------------- Dale


def dale():
    """Night tow-truck driver. Reflecting stripes, gloves, and a radio that answers nobody."""
    body = Human(
        1, 0.68, muscle=0.6, weight=0.64, height=0.52, tall=5.5,
        face={"head/head-square": 0.5, "chin/chin-width-incr": 0.5, "chin/chin-prominent-incr": 0.3, "nose/nose-hump-incr": 0.3, "nose/nose-volume-incr": 0.3, "both/eyes/*-eye-bag-incr": 0.6, "both/eyes/*-eye-height2-decr": 0.4, "eyebrows/eyebrows-trans-down": 0.5, "eyebrows/eyebrows-angle-down": 0.4, "mouth/mouth-lowerlip-volume-decr": 0.3},
    )
    p, s, head = person("Dale", body)
    skin, brown = (198, 150, 126), (70, 56, 46)
    low_hair, edge = sides_down(50, 40, 6, -18)
    p.add("Head", *head.patch(face_paint(skin, lips=(152, 102, 90), brows=(70, 54, 42), brow=0.95, brow_wide=1.15, brow_up=-0.03, stubble=0.6, stubble_colour=(98, 88, 80), old=0.8, bags=0.7, red=0.6, spots=0.3, scalp=brown, hairline=edge(head), seed=16)), *head.eyes((88, 100, 96), red=0.6))
    p.add("Head", hair(head, body, hair_paint(brown, (128, 116, 104), 0.35, 0.42, seed=16), low_hair, lambda a, t: 0.04 + 0.015 * math.sin(a * 5)))
    coal, reflect, orange = (48, 48, 50), (196, 194, 150), (150, 74, 30)
    low = s.hip - 0.02
    height = lambda t: s.waist + (s.shoulder - s.waist) * t

    def shell(c, seed=0):
        cloth(c, coal, seed=360 + seed, weave=0.0014, rough=0.6, uneven=0.16)
        c.coat(rgb(*coal) * 1.7 + 0.02, smooth(noise(c.p, 5, 361 + seed, 4), 0.58, 0.78) * 0.4, rough=0.75)
        c.dirt(0.35, rgb(60, 50, 40), 3, 362 + seed)

    def tape(c, k):
        worn = 1 - 0.55 * smooth(noise(c.p, 9, 365, 4), 0.52, 0.7)
        c.coat(rgb(*reflect), k * worn, rough=0.32)
        c.lift(0.006 * k)
        grid = smooth(np.abs((c.su / 0.03) % 1 - 0.5), 0.4, 0.5) + smooth(np.abs((c.sv / 0.03) % 1 - 0.5), 0.4, 0.5)
        c.tint(0.88, k * np.clip(grid, 0, 1))

    def chest(c):
        shell(c)
        drape(c, 0.02, 367)
        folds(c, bump(c.y, s.waist, 0.4), 0.02, 368, 6)
        front = smooth(-c.n[..., 2], 0.0, 0.3)
        flap = stripe(c.x, 0.05, 0.2) * front
        c.lift(0.012 * flap)
        c.tint(0.62, bump(c.x, 0.15, 0.014) * front)
        for y in (s.waist - 0.1, s.waist + 0.35, s.waist + 0.8):
            button(c, 0.05, y, 0.022, (120, 116, 108), 0.35)
        pocket(c, -0.4, s.waist + 0.0, 0.36, 0.3, 0.92, flap=0.1)
        pocket(c, 0.46, s.waist + 0.0, 0.34, 0.3, 0.92, flap=0.1)
        belt_ = stripe(c.y, height(0.42), 0.12)
        up = stripe(np.abs(c.x), 0.42, 0.11) * smooth(c.y, height(0.42), height(0.42) + 0.02)
        tape(c, np.clip(belt_ + up, 0, 1))
        seam(c, c.y, low + 0.12)

    p.add("UpperTorso", s.torso(chest, low, grow=0.085, hem=0.02), s.throat(skin_paint(skin, 0.6, seed=369)))
    p.add("UpperTorso", collar(s, lambda c: (shell(c, 7), c.tint(0.85)), gap=0.3, wide=0.03, down=0.06, point=0.06, fall=0.16, stand=0.17, spread=0.05))

    def sleeve(c):
        shell(c, 9)
        tape(c, stripe(c.y, body.joints["LeftElbow"][1] + 0.26, 0.11) + stripe(c.y, body.joints["LeftElbow"][1] - 0.36, 0.1))

    long_sleeves(p, s, sleeve, 0.075, 0.015, cuff=simple_cuff(high=0.1))
    cargo = (58, 56, 52)

    def cloth_(c, knee):
        cloth(c, cargo, seed=372, uneven=0.15)
        if knee is not None:
            pocket_y = (s.hip + knee) / 2 - 0.12
            side = smooth(c.n[..., 0] * np.sign(c.x), 0.3, 0.6)
            box = (1 - smooth(np.maximum(np.abs(c.z - s.axis[2]) - 0.17, np.abs(c.y - pocket_y) - 0.2), -0.006, 0.006)) * side
            c.lift(0.016 * box)
            c.tint(0.9, box)
            c.tint(0.65, bump(np.maximum(np.abs(c.z - s.axis[2]) - 0.17, np.abs(c.y - pocket_y) - 0.2), 0.005, 0.015) * side)
            c.tint(0.65, bump(c.y, pocket_y + 0.1, 0.012) * box)

    trousers_and_boots(p, s, cloth_, leather((48, 40, 34), 375, 0.5, 0.6, mud=0.5, lace=(34, 30, 28)), grow=0.05, wide=0.05, muddy=0.5, top=low + 0.1, shoe=dict(wide=1.12, toe=1.15, shaft=0.2))
    glove = lambda c: (leather((50, 40, 33), 377, 0.5, 0.6)(c), c.lift(0.01 * ridges(c.p, (5, 26, 5), 378, 2) * c.more["knuckles"]), c.coat(rgb(50, 40, 33) * (0.8 + 0.4 * noise(c.p, 9, 379, 3))[..., None], rough=0.5))
    hands(p, body, skin, paint=glove)
    # The radio at his left shoulder
    at = follow(s, [(-0.36, s.shoulder - 0.3 * s.u)], 0.03)[0]
    case = lambda c: (c.coat(rgb(26, 26, 27), rough=0.55), c.tint(0.7 + 0.6 * smooth(np.sin(c.sv * 170), 0, 0.5) * (c.v < 0.45) + 0.3 * (c.v >= 0.45)))
    p.add("UpperTorso", slab(at, (-1, 0, 0.15), (0, 1, 0.16), 0.16, 0.32, 0.1, case))
    p.add("UpperTorso", tube([np.array(at) + (-0.05, 0.14, -0.04), np.array(at) + (-0.05, 0.36, 0.01)], 0.014, plain((20, 20, 20), 0.6), n=5))
    p.add("UpperTorso", tube([np.array(at) + (0.03, -0.16, -0.05), np.array(at) + (0.06, -0.34, -0.09), np.array(at) + (-0.02, -0.55, -0.06), np.array(at) + (-0.12, -0.75, 0.02)], 0.014, plain((20, 20, 20), 0.6), n=4))
    return p


PEOPLE = {"Arthur": arthur, "Tomasz": tomasz, "Maren": maren, "Ray": ray, "Elena": elena, "Briggs": briggs, "Sienna": sienna, "Dale": dale}
ATLASES = {name: dict(size=1024, person=make) for name, make in PEOPLE.items()}
