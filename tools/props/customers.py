"""The ordinary customers of Last Stop: ten people who come by, Earl of night four and the Stranger of night six.

They are cut from the same cloth as the eight of people.py, but from one recipe, `someone`: a body, a face, hair and
clothes from a small wardrobe. None of them may look like one of the eight: players are meant to know those.
"""

import math

import numpy as np

from anatomy import face_paint, hair, hair_paint, line_mask, skin_paint
from people import (
    SIDES, STEEL, Human, bare_upper_arm, belt, button, cap_brim, cloth, collar, denim, drape, folds, hands, layered, leather, locks, long_sleeves,
    open_front, person, plaid, plain, pocket, sides_down, simple_cuff, skirt, trousers_and_boots, turn_under,
)
from tailor import PI, ball, bump, mix, noise, outward, rgb, ridges, seam, smooth, stripe, tube


# --------------------------------------------------------------------------------------------- cloths: fabric(c, mask, seed)


def woven(colour, uneven=0.13, rough=0.88):
    return lambda c, k=None, seed=0: cloth(c, colour, k, seed=seed, uneven=uneven, rough=rough)


def knit(colour):
    """Wool in ribs, for jumpers and cardigans."""

    def paint(c, k=None, seed=0):
        cloth(c, colour, k, seed=seed, weave=0.0, rough=0.96, uneven=0.14)
        rib = np.sin(c.su * 2 * PI / 0.07)
        stitch = np.sin(c.sv * 2 * PI / 0.055 + np.sign(rib) * 0.8)
        c.lift(0.005 * rib + 0.001 * stitch, k)
        c.tint(0.96 + 0.07 * rib + 0.02 * stitch, k)

    return paint


def checked(colours, scale=0.24):
    return lambda c, k=None, seed=0: plaid(c, colours, scale, seed, k)


def jeans(colour, worn=0.5):
    def paint(c, k=None, seed=0):
        before = c.colour.copy(), c.rough.copy(), c.height.copy()
        denim(c, colour, seed, worn, None, False)
        if k is not None:
            c.colour, c.rough, c.height = mix(before[0], c.colour, k), mix(before[1], c.rough, k), mix(before[2], c.height, k)

    return paint


def quilted(colour, step=0.3):
    """Padded, with a seam every `step` studs."""

    def paint(c, k=None, seed=0):
        k = c.everywhere if k is None else k
        cloth(c, colour, k, seed=seed, weave=0.0, rough=0.55, uneven=0.1)
        at = (c.y / step) % 1
        c.lift(0.03 * np.sin(PI * at) ** 0.6, k)
        c.tint(0.72, bump(at, 0.0, 0.05) * k + bump(at, 1.0, 0.05) * k)
        c.lift(0.008 * ridges(c.p, (9, 3, 9), seed + 3, 2), k)

    return paint


# --------------------------------------------------------------------------------------------- hair


def short(p, body, head, colour, light, line, thick, seed, grey=0.25, shine=0.4):
    p.add("Head", hair(head, body, hair_paint(colour, light, grey, shine, seed=seed), line, thick))


def bob(p, body, head, colour, light, seed, grey, low=-34, full=0.09):
    """To the jaw, over the ears."""
    turn, up = [0, 0.45, 0.8, 1.05, 1.35, 1.7, 2.2, PI], [46, 42, 26, -8, low, low - 3, low - 5, low - 6]
    line = lambda a: float(np.interp(abs(a), turn, up))
    thick = lambda a, t: 0.045 + full * float(smooth(abs(a), 0.7, 1.4)) * (0.35 + 0.65 * math.sin(PI * min(1, t * 0.95)))
    p.add("Head", hair(head, body, hair_paint(colour, light, grey, 0.45, seed=seed, edge=0.25), line, thick, m=11, edge=0.35))


def tail(p, body, head, colour, light, seed, grey=0.15):
    """Combed back and tied, hanging to between the shoulders."""
    line, _ = sides_down(46, 34, 8, -14)
    paint = hair_paint(colour, light, grey, 0.45, seed=seed)
    p.add("Head", hair(head, body, paint, line, lambda a, t: 0.035 + 0.015 * float(smooth(abs(a), 2, 3))))
    g = head.gap
    knot = head.centre + (0, 0.55 * g, 1.55 * g)
    path = [knot, knot + (0, 0.02 * g, 0.4 * g), knot + (0.04 * g, -0.6 * g, 0.75 * g), knot + (0.05 * g, -1.5 * g, 0.72 * g), knot + (0.02 * g, -2.3 * g, 0.55 * g)]
    p.add("Head", tube(path, [0.05, 0.085, 0.1, 0.075, 0.015], paint, n=8))
    p.add("Head", tube([knot + (0, 0, 0.16 * g), knot + (0, 0.01 * g, 0.3 * g)], 0.075, plain((40, 34, 40), 0.9), n=8))


def cap(p, body, head, colour, seed):
    """A baseball cap, worn for years, without a name on it."""

    def crown(c):
        cloth(c, colour, seed=seed, uneven=0.16)
        turn = np.abs(c.around(0, head.centre[2]))
        for at in (0.0, 1.05, 2.1):
            c.tint(0.76, bump(turn, at, 0.02))
        c.dirt(0.4, rgb(40, 36, 32), 3, seed + 2, 1 - smooth(c.v, 0.0, 0.45))
        c.tint(1.12, bump(c.v, 1.0, 0.03))

    p.add("Head", hair(head, body, crown, lambda a: float(np.interp(abs(a), [0, 1.2, PI], [31, 25, 12])), lambda a, t: 0.075 + 0.03 * math.cos(a) * (1 - t), edge=0.25))
    p.add("Head", *cap_brim(head, body, lambda c: (cloth(c, colour, seed=seed + 4), c.tint(0.88), c.tint(0.75, bump(c.v, 0.12, 0.02) + bump(c.v, 0.2, 0.02))), 30))


def beanie(p, body, head, colour, seed):
    wool = knit(colour)

    def paint(c):
        wool(c, None, seed)
        fold = smooth(-c.v, -0.27, -0.25)
        c.lift(0.02 * fold)
        c.tint(0.68, bump(c.v, 0.275, 0.02))

    p.add("Head", hair(head, body, paint, lambda a: float(np.interp(abs(a), [0, 1.2, 1.7, PI], [34, 26, 12, 2])), lambda a, t: 0.07 + 0.04 * (1 - t) + 0.015 * float(smooth(t, 0.7, 0.78)), edge=0.1))


def glasses(p, head, colour, wide=0.4, high=0.27):
    g = head.gap
    frame = plain(colour, 0.35, uneven=0.05)
    r = 0.0075
    front = head.eye + np.array([0, -0.06 * g, -0.42 * g])
    for sign in (-1, 1):
        middle = front + (0.5 * g * sign, 0, 0.02 * g)
        ring = [middle + (wide * g * math.copysign(abs(math.cos(a)) ** 0.75, math.cos(a)), high * g * math.copysign(abs(math.sin(a)) ** 0.75, math.sin(a)), 0.10 * g * abs(math.cos(a)) * (math.cos(a) * sign > 0)) for a in np.linspace(0, 2 * PI, 13)]
        p.add("Head", tube(ring, r, frame, n=4, caps=False))
        hinge = middle + (wide * g * sign, 0.05 * g, 0.10 * g)
        p.add("Head", tube([hinge, hinge + (0.22 * g * sign, 0.02 * g, 0.5 * g), hinge + (0.32 * g * sign, 0, 1.35 * g)], r, frame, n=4))
    p.add("Head", tube([front + (-0.12 * g, 0.05 * g, 0), front + (0, 0.1 * g, -0.03 * g), front + (0.12 * g, 0.05 * g, 0)], r, frame, n=4))


# --------------------------------------------------------------------------------------------- tops


def neckline(p, s, fabric, seed, thick=0.035):
    """The rolled edge of a jumper or a T-shirt."""
    ring = s.hole + (0, 0.012, 0)
    p.add("UpperTorso", tube([*ring[:-1], ring[0], ring[1]], thick, lambda c: (fabric(c, None, seed), c.tint(0.9)), n=5, caps=False))


def closed(p, s, body, skin, old, fabric, seed, low, grow=0.045, buttons=None, pockets=0, neck="round", extra=None, sleeves=0.045):
    """Something closed in front: a shirt, a jumper."""

    def chest(c):
        fabric(c, None, seed)
        drape(c, 0.016, seed + 1)
        folds(c, bump(c.y, s.waist, 0.45), 0.018, seed + 2, 6)
        front = smooth(-c.n[..., 2], 0.05, 0.35)
        if buttons:
            c.tint(0.85, bump(np.abs(c.x), 0.055, 0.01) * front)
            for y in np.arange(low + 0.12, s.neck[1] - 0.2, 0.21):
                button(c, 0, y, 0.02, buttons)
        if pockets:
            for x in (-0.36, 0.36)[:pockets]:
                pocket(c, x, s.shoulder - 0.62 * s.u, 0.27, 0.28, 0.95, flap=0.08)
        if extra:
            extra(c)
        c.dirt(0.15, seed=seed + 4)

    p.add("UpperTorso", s.torso(chest, low, grow=grow, hem=0.04))
    p.add("UpperTorso", s.throat(skin_paint(skin, old, seed=seed + 5)))
    if neck == "round":
        neckline(p, s, fabric, seed + 6)
    else:
        p.add("UpperTorso", collar(s, lambda c: (fabric(c, None, seed + 6), c.tint(0.95)), gap=0.4, down=0.12, point=0.14, fall=0.17))
    if sleeves:
        long_sleeves(p, s, lambda c: fabric(c, None, seed + 7), sleeves, cuff=simple_cuff())


def opened(p, s, body, skin, old, outer, inner, seed, low, at=0.32, thick=0.095, pockets=True, neck="collar", buttons=None, sleeves=None, inner_buttons=None, lapels=False, long=None, zipped=False, extra=None):
    """Something open over something else. sleeves: another cloth for them, for a waistcoat. long: how low a coat hangs."""
    front, grow = layered(at, 0.03, thick)

    def chest(c):
        inner(c, None, seed)
        drape(c, 0.01, seed + 1)
        if inner_buttons:
            for y in np.arange(low, s.neck[1] - 0.2, 0.2):
                button(c, 0, y, 0.017, inner_buttons)
        if extra:
            extra(c)
        k = open_front(at)(c)
        c.height = c.height * (1 - k)
        outer(c, k, seed + 2)
        drape(c, 0.018, seed + 3, k)
        folds(c, bump(c.y, s.waist, 0.45), 0.018, seed + 4, 6, k)
        c.tint(0.6, bump(np.abs(c.angle), at + 0.02, 0.035))
        c.tint(0.82, bump(np.abs(c.angle), at + 0.13, 0.012) * k)
        if zipped:
            c.coat(rgb(150, 146, 136), bump(np.abs(c.angle), at + 0.03, 0.016) * k * smooth(np.sin(c.y * 200), -0.3, 0.3), rough=0.4, metal=0.7)
        if buttons:
            for y in np.linspace(low + 0.2, s.shoulder - 0.2, 5):
                button(c, 0.26, y, 0.026, buttons, mask=k * (c.x > 0.1))
        if pockets:
            for x in (-0.42, 0.42):
                pocket(c, x, s.waist - 0.02, 0.34, 0.3, 0.94, flap=0.08, mask=k)
        c.dirt(0.2, seed=seed + 6)

    p.add("UpperTorso", s.torso(chest, low, front, grow, hem=0.05), s.throat(skin_paint(skin, old, seed=seed + 7)))
    if long is not None:

        def tails(c):
            outer(c, None, seed + 2)
            drape(c, 0.024, seed + 3)
            c.tint(0.6, bump(np.abs(c.angle), at + 0.05, 0.05))

        p.add("LowerTorso", skirt(s, tails, long, 0.1, waves=5, top=s.hip + 0.12, grow=thick - 0.01, front=front, n=20, deep=0.012, layer=lambda a, t: np.where(np.abs(a) > at + 0.02, 0.0, -0.3)))
    if neck == "collar":
        p.add("UpperTorso", collar(s, lambda c: (outer(c, None, seed + 8), c.tint(0.9)), gap=0.55 if lapels else 0.5, wide=0.04, down=0.3 if lapels else 0.18, point=0.2 if lapels else 0.13, fall=0.2, spread=0.08))
    elif neck == "round":
        neckline(p, s, inner, seed + 8, 0.028)
    long_sleeves(p, s, lambda c: (sleeves or outer)(c, None, seed + 9), 0.05 if sleeves else 0.065, 0.02, cuff=simple_cuff())


def shoes(kind, seed):
    return {
        "boots": (leather((86, 62, 44), seed, 0.6, 0.6, mud=0.5, lace=(48, 38, 30)), dict(shaft=0.2, wide=1.06)),
        "black": (leather((36, 32, 32), seed, 0.4, 0.4, mud=0.15, lace=(24, 22, 22)), dict(shaft=0.05)),
        "white": (leather((196, 190, 178), seed, 0.6, 0.15, mud=0.35, lace=(222, 218, 208), sole=(208, 204, 194), welt=(150, 146, 138)), dict(shaft=0.02, wide=1.05, toe=1.05)),
        "grey": (leather((104, 104, 110), seed, 0.7, 0.2, mud=0.4, lace=(188, 186, 180), sole=(186, 182, 174), welt=(120, 116, 110)), dict(shaft=0.03, wide=1.04, toe=1.05)),
    }[kind]


def legs(p, s, fabric, feet, seed, low, wide=0.04, muddy=0.3, grow=0.042, strap=None):
    paint, shape = shoes(feet, seed + 1)
    trousers_and_boots(p, s, lambda c, knee: fabric(c, None, seed), paint, grow=grow, wide=wide, muddy=muddy, top=min(low + 0.1, s.waist + 0.04), seat=strap, shoe=shape, seed=seed + 2)


# --------------------------------------------------------------------------------------------- the people


def someone(name, body, skin, eyes, face, seed, scalp=None, line=None):
    """The body with its head. face: what face_paint wants. Returns what the clothes need."""
    p, s, head = person(name, body)
    edge = line[1](head) if line else None
    p.add("Head", *head.patch(face_paint(skin, scalp=scalp, hairline=edge, seed=seed, **face)), *head.eyes(eyes, red=0.35, white=(214, 206, 194)))
    return p, s, head


def beard(colour, much=1.0, seed=1, chin=1.0, lip=1.0, grey=None):
    """A short beard, painted hair by hair. Goes into face_paint(also=)."""

    def paint(c):
        x, y = c.at
        a = np.abs(x)
        g = c.gap
        ahead = 1 - smooth(c.p[..., 2] - c.p[..., 2].min(), 2.2 * g, 2.6 * g)  # not in the nape
        cheek = np.interp(a, [0, 0.45, 0.75, 1.05, 1.25], [c.mouth_y - 0.16, c.mouth_y - 0.12, c.mouth_y + 0.08, c.nose_y + 0.25, c.nose_y + 0.7])
        jaw = smooth(cheek - y, -0.05, 0.12) * (1 - smooth(-y, 1.8, 2.1)) * chin
        over = smooth(y, c.mouth_y + 0.05, c.mouth_y + 0.12) * (1 - smooth(y, c.nose_y - 0.24, c.nose_y - 0.13)) * (1 - smooth(a, 0.42, 0.56)) * lip
        side = smooth(a, 0.36, 0.44) * (1 - smooth(a, 0.56, 0.7)) * bump(y, c.mouth_y - 0.05, 0.26) * chin * lip
        k = np.clip(np.maximum(np.maximum(jaw, over), side), 0, 1) * ahead * (1 - smooth(c.more["lips"], 0.15, 0.5))
        hairs = noise(np.stack([c.p[..., 0], c.p[..., 1] * 0.5, c.p[..., 2]], -1), 100, seed, 2)
        k = np.clip(k * 1.5 + (hairs - 0.5) * 0.9 * (k > 0.02), 0, 1) * much
        c.coat(rgb(*colour) * (0.7 + 0.6 * hairs)[..., None], k, rough=0.85)
        if grey:
            c.coat(rgb(*grey), k * (0.2 + 0.5 * smooth(hairs, 0.45, 0.8)) * (0.6 + 0.6 * (1 - smooth(a, 0.0, 0.5))), rough=0.85)
        c.lift(0.012 * k * hairs)

    return paint


def freckles(seed=1):
    def paint(c):
        x, y = c.at
        k = np.exp(-((np.abs(x) - 0.4) / 0.45) ** 2 - ((y - c.nose_y - 0.12) / 0.26) ** 2) * smooth(-c.n[..., 2], 0, 0.4)
        c.coat(rgb(150, 92, 62), smooth(noise(c.p, 62, seed, 1), 0.66, 0.8) * k * 0.32)

    return paint


def trucker_a():
    """Broad, forty-five, a short beard. Canvas jacket over a grey shirt."""
    body = Human(1, 0.62, {"african": 1}, muscle=0.62, weight=0.7, height=0.55, tall=5.55, calm=0.3,
                 face={"head/head-square": 0.3, "head/head-fat-incr": 0.2, "chin/chin-width-incr": 0.3})
    skin, dark, line = (106, 72, 52), (24, 20, 19), sides_down(44, 34, 4, -18)
    p, s, head = someone("TruckerA", body, skin, (46, 30, 22), dict(lips=(104, 62, 54), brows=(26, 21, 20), brow_wide=1.2, old=0.45, bags=0.4, red=0.12, spots=0.1, also=beard(dark, 0.9, 401, grey=(120, 114, 108))), 21, dark, line)
    beanie(p, body, head, (52, 62, 84), 402)
    low = s.hip + 0.02
    opened(p, s, body, skin, 0.3, woven((150, 112, 70), 0.18), knit((112, 112, 114)), 410, low, 0.34, buttons=None, zipped=True)
    legs(p, s, jeans((52, 62, 84), 0.6), "boots", 430, low, 0.05, 0.5)
    hands(p, body, skin, 0.5, 0.2, 440)
    return p


def trucker_b():
    """Fifty-eight, a belly, a grey moustache and beard. Padded waistcoat, blue cap."""
    body = Human(1, 0.72, muscle=0.45, weight=0.9, height=0.5, tall=5.35, calm=0.3,
                 face={"head/head-round": 0.4, "head/head-fat-incr": 0.5, "nose/nose-volume-incr": 0.5, "nose/nose-point-width-incr": 0.4, "neck/neck-double-incr": 0.6})
    skin, grey, line = (216, 166, 142), (120, 112, 104), sides_down(44, 32, 2, -20)
    p, s, head = someone("TruckerB", body, skin, (96, 118, 132), dict(lips=(168, 108, 98), brows=(122, 112, 102), brow_wide=1.3, old=0.8, bags=0.6, red=0.75, spots=0.3, also=beard((132, 124, 116), 0.95, 451, grey=(206, 202, 196))), 22, grey, line)
    short(p, body, head, grey, (176, 170, 162), line[0], lambda a, t: 0.035, 452, 0.6)
    cap(p, body, head, (62, 80, 108), 453)
    low = s.waist - 0.22
    opened(p, s, body, skin, 0.6, quilted((74, 86, 72)), woven((196, 178, 146)), 460, low, 0.3, 0.13, pockets=False, zipped=True, sleeves=woven((196, 178, 146)), neck="collar", inner_buttons=(120, 100, 76))
    legs(p, s, jeans((70, 84, 106), 0.8), "boots", 480, low, 0.05, 0.4, strap=lambda c: belt(c, s.waist - 0.12))
    hands(p, body, skin, 0.7, 0.2, 490)
    return p


def trucker_c():
    """Forty, hair tied back, a denim jacket with the sleeves of somebody who works."""
    body = Human(0, 0.6, {"caucasian": 0.6, "asian": 0.25, "african": 0.15}, muscle=0.62, weight=0.55, height=0.62, tall=5.3, calm=0.3,
                 face={"head/head-diamond": 0.3, "both/cheek/*-cheek-bones-incr": 0.4, "chin/chin-width-incr": 0.2})
    skin, dark, line = (186, 136, 106), (46, 32, 26), sides_down(46, 34, 8, -14)
    p, s, head = someone("TruckerC", body, skin, (70, 46, 30), dict(lips=(160, 92, 82), brows=(46, 33, 27), brow_wide=0.9, old=0.4, bags=0.55, red=0.3, spots=0.15), 23, dark, line)
    tail(p, body, head, dark, (98, 68, 48), 501)
    low = s.waist - 0.16
    opened(p, s, body, skin, 0.3, jeans((82, 104, 134), 0.8), woven((38, 36, 40)), 510, low, 0.36, 0.08, pockets=False, buttons=(168, 146, 104))
    legs(p, s, woven((112, 92, 66), 0.16), "boots", 530, low, 0.05, 0.45, strap=lambda c: belt(c, s.waist - 0.12, 0.1, (58, 40, 30)))
    hands(p, body, skin, 0.35, 0.15, 540)
    return p


def local_a():
    """Sixty-six, glasses, a mustard cardigan and a long skirt. Cannot sleep."""
    body = Human(0, 0.8, muscle=0.35, weight=0.68, height=0.42, tall=4.95, calm=0.4,
                 face={"head/head-round": 0.5, "head/head-fat-incr": 0.35, "nose/nose-point-width-incr": 0.2})
    skin, red, line = (222, 180, 158), (124, 78, 56), sides_down(44, 34, 0, -20)
    p, s, head = someone("LocalA", body, skin, (92, 110, 84), dict(lips=(176, 96, 92), brows=(120, 86, 66), brow=0.7, brow_wide=0.8, old=0.75, bags=0.5, red=0.5, spots=0.2), 24, red, line)
    bob(p, body, head, red, (178, 142, 116), 551, 0.5, low=-26, full=0.075)
    glasses(p, head, (74, 44, 38))
    low = s.waist - 0.24
    opened(p, s, body, skin, 0.6, knit((176, 134, 58)), woven((216, 208, 190), 0.08), 560, low, 0.36, 0.08, neck="round", buttons=(110, 78, 40), inner_buttons=(196, 188, 170))
    hem = body.joints["LeftKnee"][1] - 0.75

    def tweed(c):
        cloth(c, (92, 72, 62), seed=580, weave=0.003, scale=80, uneven=0.18)
        wave = ridges(np.stack([np.cos(c.angle) * 2.4, c.y * 0.15, np.sin(c.angle) * 2.4], -1), 1.6, 581, 2)
        c.lift(0.02 * wave * smooth(-c.y, -s.hip - 0.1, -s.hip + 0.6))
        c.tint(1 + 0.14 * wave)
        seam(c, c.y, hem + 0.06)

    p.add("LowerTorso", skirt(s, tweed, hem, 0.14))
    for number, side in enumerate(SIDES):
        stocking = lambda c: (c.coat(rgb(76, 62, 58), rough=0.7), c.tint(0.9 + 0.2 * noise(c.p, 4, 584, 3)))
        p.add(side + "UpperLeg", s.upper_leg(side, stocking, 0.0, n=8, steps=3, skin=True, density=0.3))
        p.add(side + "LowerLeg", s.lower_leg(side, stocking, 0.004, n=10, skin=True, low=0.12))
        p.add(side + "Foot", s.shoe(side, leather((74, 48, 38), 585, 0.4, 0.4), shaft=0.0, wide=0.95))
    hands(p, body, skin, 0.7, seed=590)
    return p


def local_b():
    """Thirty-six, a grey jumper, neat. Lives over the hardware store."""
    body = Human(1, 0.54, {"asian": 1}, muscle=0.45, weight=0.48, height=0.45, tall=5.25, calm=0.3, face={"head/head-oval": 0.4})
    skin, black, line = (206, 160, 126), (28, 25, 25), sides_down(40, 32, 6, -16)
    p, s, head = someone("LocalB", body, skin, (52, 36, 26), dict(lips=(168, 108, 94), brows=(34, 29, 28), brow_wide=1.05, stubble=0.15, stubble_colour=(70, 64, 62), old=0.2, bags=0.35, red=0.25, spots=0.1), 25, black, line)
    short(p, body, head, black, (74, 68, 66), line[0], lambda a, t: 0.055 + 0.045 * max(0.0, math.cos(a - 0.4)) * (1 - t) + 0.012 * math.sin(a * 5), 601)
    low = s.hip + 0.06
    closed(p, s, body, skin, 0.2, knit((122, 126, 132)), 610, low, 0.055, sleeves=0.055)
    legs(p, s, woven((132, 112, 82)), "grey", 630, low, 0.03, 0.2)
    hands(p, body, skin, 0.3, seed=640)
    return p


def local_c():
    """Fifty, a nurse between two shifts: teal scrubs under a dark cardigan."""
    body = Human(0, 0.66, {"african": 1}, muscle=0.45, weight=0.62, height=0.5, tall=5.15, calm=0.35, face={"head/head-oval": 0.4, "head/head-fat-incr": 0.2})
    skin, black, line = (124, 84, 62), (30, 25, 24), sides_down(42, 34, 6, -14)
    p, s, head = someone("LocalC", body, skin, (52, 34, 24), dict(lips=(134, 72, 68), brows=(34, 27, 25), brow_wide=0.85, old=0.35, bags=0.6, red=0.15, spots=0.08), 26, black, line)
    # Short natural curls: a round shape, grain instead of strands
    curls = lambda c: (hair_paint(black, (88, 80, 76), 0.3, 0.2, flow=(26, 26), seed=651)(c), c.lift(0.02 * noise(c.p, 26, 652, 2)), c.tint(0.75 + 0.5 * noise(c.p, 26, 652, 2)))
    p.add("Head", hair(head, body, curls, line[0], lambda a, t: 0.13 + 0.05 * math.sin(PI * min(t * 1.1, 1)), edge=0.55))
    low = s.waist - 0.28
    teal = (62, 116, 118)

    def badge(c):
        k = (1 - smooth(np.maximum(np.abs(c.x + 0.17) / 0.055, np.abs(c.y - s.shoulder + 0.7 * s.u) / 0.08), 0.94, 1.0)) * smooth(-c.n[..., 2], 0, 0.3)
        c.coat(rgb(214, 210, 200), k, rough=0.4)
        c.coat(rgb(70, 74, 84), k * (np.abs(c.y - s.shoulder + 0.66 * s.u) < 0.022), rough=0.4)

    opened(p, s, body, skin, 0.35, knit((62, 58, 68)), woven(teal, 0.1), 660, low, 0.42, 0.075, neck="round", extra=badge)
    legs(p, s, woven(teal, 0.1), "white", 680, low, 0.06, 0.1, grow=0.05)
    hands(p, body, skin, 0.4, seed=690)
    return p


def local_d():
    """Forty-eight, no hair left on top, a ginger beard, a green checked shirt."""
    body = Human(1, 0.63, muscle=0.55, weight=0.62, height=0.6, tall=5.45, calm=0.3,
                 face={"head/head-square": 0.3, "nose/nose-hump-incr": 0.2, "both/ears/*-ear-scale-incr": 0.2, "chin/chin-height-incr": 0.2})
    skin, ginger = (222, 172, 146), (134, 78, 46)
    p, s, head = someone("LocalD", body, skin, (110, 126, 112), dict(lips=(172, 112, 100), brows=(150, 96, 62), brow_wide=1.1, old=0.6, bags=0.5, red=0.6, spots=0.4, also=beard(ginger, 1.0, 701, grey=(196, 150, 116))), 27)
    low = s.waist - 0.12
    closed(p, s, body, skin, 0.5, checked(((64, 86, 70), (40, 48, 44), (150, 142, 108)), 0.22), 710, low, 0.045, buttons=(196, 188, 166), pockets=2, neck="collar")
    legs(p, s, woven((84, 74, 62), 0.16), "boots", 730, low, 0.05, 0.4, strap=lambda c: belt(c, s.waist - 0.13, 0.1, (66, 44, 30)))
    hands(p, body, skin, 0.6, 0.2, 740)
    return p


def traveler_a():
    """Twenty-four, freckles, hair the colour of straw. A pale blue padded jacket: she packed for another place."""
    body = Human(0, 0.5, muscle=0.45, weight=0.42, height=0.55, tall=5.15, calm=0.35, face={"head/head-oval": 0.5, "both/eyes/*-eye-scale-incr": 0.2, "nose/nose-point-up": 0.3})
    skin, straw, line = (232, 190, 168), (150, 112, 70), sides_down(46, 36, 4, -20)
    p, s, head = someone("TravelerA", body, skin, (92, 122, 142), dict(lips=(196, 116, 110), brows=(142, 104, 70), brow=0.8, brow_wide=0.85, old=0.05, bags=0.35, red=0.45, spots=0.05, also=freckles(751)), 28, straw, line)
    bob(p, body, head, straw, (206, 172, 122), 752, 0.55, low=-38, full=0.075)
    low = s.waist - 0.2
    opened(p, s, body, skin, 0.05, quilted((126, 156, 178), 0.26), knit((214, 204, 186)), 760, low, 0.2, 0.14, pockets=False, zipped=True)
    legs(p, s, woven((46, 48, 58), 0.08, 0.8), "white", 780, low, 0.012, 0.3, grow=0.022)
    hands(p, body, skin, 0.05, seed=790)
    return p


def traveler_b():
    """Twenty-seven, a cream jumper and white shoes that did not stay white."""
    body = Human(1, 0.5, {"african": 0.8, "caucasian": 0.2}, muscle=0.55, weight=0.42, height=0.62, tall=5.5, calm=0.32, face={"head/head-oval": 0.4, "chin/chin-triangle": 0.2})
    skin, black, line = (134, 92, 66), (24, 21, 20), sides_down(38, 32, 8, -10)
    p, s, head = someone("TravelerB", body, skin, (54, 34, 24), dict(lips=(140, 86, 76), brows=(28, 23, 22), brow_wide=1.05, old=0.08, bags=0.25, red=0.12, spots=0.05, also=beard(black, 0.55, 801, chin=0.75)), 29, black, line)
    curls = lambda c: (hair_paint(black, (62, 54, 50), 0.15, 0.15, flow=(34, 34), seed=802)(c), c.lift(0.012 * noise(c.p, 40, 803, 2)), c.tint(0.8 + 0.4 * noise(c.p, 40, 803, 2)))
    p.add("Head", hair(head, body, curls, line[0], lambda a, t: 0.02 + 0.075 * (1 - float(smooth(t, 0.35, 0.8))), edge=0.6))
    low = s.hip + 0.04

    def pouch(c):
        front = smooth(-c.n[..., 2], 0.1, 0.4)
        k = (1 - smooth(np.abs(c.x) - 0.42 + 0.5 * np.maximum(0, c.y - s.waist + 0.12), -0.005, 0.005)) * stripe(c.y, s.waist - 0.05, 0.42) * front
        c.lift(0.016 * k)
        c.tint(0.94, k)

    closed(p, s, body, skin, 0.05, woven((206, 192, 160), 0.08, 0.95), 810, low, 0.07, extra=pouch, sleeves=0.075)
    # The hood lies on the back
    fabric = woven((206, 192, 160), 0.08, 0.95)
    ring = s.hole
    back = [q + (0, 0.05 + 0.06 * float(smooth(q[2] - s.neck[2], -0.1, 0.5)), 0.05 * float(smooth(q[2] - s.neck[2], -0.1, 0.5))) for q in ring[:-1]]
    turn = [0.05 + 0.10 * float(smooth(q[2] - s.neck[2], -0.2, 0.5)) for q in ring[:-1]]
    p.add("UpperTorso", tube([*back, back[0], back[1]], [*turn, turn[0], turn[1]], lambda c: (fabric(c, None, 822), folds(c, c.everywhere, 0.02, 823, 5)), n=7, caps=False))
    legs(p, s, jeans((44, 48, 60), 0.4), "white", 830, low, 0.02, 0.3)
    hands(p, body, skin, 0.1, seed=840)
    return p


def traveler_c():
    """Forty-three, glasses, a grey jacket over a blue shirt: a meeting tomorrow, two hundred miles on."""
    body = Human(1, 0.6, {"caucasian": 0.6, "asian": 0.3, "african": 0.1}, muscle=0.42, weight=0.56, height=0.5, tall=5.35, calm=0.3,
                 face={"head/head-oval": 0.3, "nose/nose-hump-incr": 0.4, "nose/nose-scale-vert-incr": 0.2, "head/head-fat-incr": 0.1})
    skin, black, line = (168, 116, 84), (30, 26, 26), sides_down(48, 40, 6, -16)
    p, s, head = someone("TravelerC", body, skin, (54, 36, 26), dict(lips=(142, 88, 78), brows=(32, 27, 26), brow_wide=1.25, stubble=0.45, stubble_colour=(46, 42, 42), old=0.35, bags=0.7, red=0.2, spots=0.1), 30, black, line)
    short(p, body, head, black, (92, 86, 84), line[0], lambda a, t: 0.05 + 0.04 * max(0.0, math.cos(a + 0.6)) * (1 - t), 851, 0.3)
    glasses(p, head, (40, 38, 42), 0.41, 0.24)
    low = s.hip + 0.0
    opened(p, s, body, skin, 0.3, woven((88, 88, 98), 0.1), woven((146, 170, 198), 0.06), 860, low, 0.3, 0.075, lapels=True, buttons=(48, 46, 50), inner_buttons=(206, 210, 214))
    legs(p, s, woven((60, 60, 70), 0.08), "black", 880, low, 0.03, 0.1)
    hands(p, body, skin, 0.3, seed=890)
    return p


def earl():
    """Night four. An old man in the good jacket of another time, who asks for Walt."""
    body = Human(1, 0.94, muscle=0.3, weight=0.42, height=0.45, tall=5.15, calm=0.45,
                 face={"head/head-oval": 0.4, "both/cheek/*-cheek-volume-decr": 0.4, "both/ears/*-ear-scale-incr": 0.5, "nose/nose-volume-incr": 0.3, "both/eyes/*-eye-corner2-down": 0.4})
    skin, white, line = (224, 184, 160), (186, 180, 170), sides_down(66, 58, 4, -18)
    p, s, head = someone("Earl", body, skin, (112, 132, 148), dict(lips=(172, 124, 112), brows=(186, 180, 170), brow=0.9, brow_wide=1.3, old=1.0, bags=0.7, red=0.5, spots=0.7), 31, white, line)
    short(p, body, head, white, (222, 218, 210), line[0], lambda a, t: 0.03 + 0.035 * float(smooth(abs(a), 1.2, 2)), 901, 0.7, 0.3)
    low = s.hip + 0.02

    def tie(c):
        k = (1 - smooth(np.abs(c.x) - 0.045 - 0.03 * smooth(-c.y, -s.shoulder, -s.waist), -0.004, 0.004)) * smooth(-c.n[..., 2], 0.1, 0.3) * smooth(c.y, s.waist, s.waist + 0.03)
        cloth(c, (110, 44, 38), k, seed=903)
        c.coat(rgb(190, 160, 96), k * smooth(np.sin((c.y + c.x) * 42), 0.75, 0.95))
        c.lift(0.012 * k)

    opened(p, s, body, skin, 0.8, woven((112, 94, 66), 0.12), woven((224, 218, 202), 0.05), 910, low, 0.3, 0.08, lapels=True, buttons=(70, 52, 34), extra=tie)
    p.add("UpperTorso", collar(s, lambda c: woven((224, 218, 202), 0.05)(c, None, 921), gap=0.16, down=0.05, point=0.1, fall=0.09, spread=0.0, back=0.09, wide=-0.02))
    legs(p, s, woven((74, 68, 58), 0.1), "black", 930, low, 0.05, 0.05, grow=0.05)
    hands(p, body, skin, 0.95, seed=940)
    return p


def stranger():
    """Night six. Thin, tired, a long grey coat. Asks for the one thing nobody asks for."""
    body = Human(1, 0.58, muscle=0.4, weight=0.3, height=0.68, tall=5.6, calm=0.1,
                 face={"head/head-oval": 0.5, "both/cheek/*-cheek-volume-decr": 0.7, "both/cheek/*-cheek-bones-incr": 0.4, "both/eyes/*-eye-bag-incr": 0.6, "head/head-fat-decr": 0.4})
    skin, ash, line = (202, 170, 152), (58, 52, 48), sides_down(40, 28, 0, -22)
    p, s, head = someone("Stranger", body, skin, (118, 122, 122), dict(lips=(150, 108, 102), brows=(62, 54, 48), old=0.4, bags=1.0, red=0.25, spots=0.1, stubble=0.35, stubble_colour=(84, 78, 76), pale=0.5, wet=0.3), 32, ash, line)
    short(p, body, head, ash, (108, 100, 92), line[0], lambda a, t: 0.05 + 0.02 * math.sin(a * 3), 951, 0.3, 0.6)
    locks(p, head, hair_paint(ash, (108, 100, 92), 0.3, 0.6, seed=952), [(0.3, 0.95, 0.5), (-0.45, 0.9, 0.6)], 0.022)
    low = s.hip + 0.02
    opened(p, s, body, skin, 0.3, woven((88, 94, 106), 0.12, 0.7), woven((52, 50, 56)), 960, low, 0.24, 0.11, lapels=True, buttons=(48, 48, 54), long=body.joints["LeftKnee"][1] + 0.1)
    legs(p, s, woven((56, 58, 66), 0.1), "black", 980, low, 0.03, 0.4, grow=0.03)
    hands(p, body, skin, 0.35, seed=990)
    return p


CUSTOMERS = {
    "TruckerA": trucker_a, "TruckerB": trucker_b, "TruckerC": trucker_c, "LocalA": local_a, "LocalB": local_b, "LocalC": local_c, "LocalD": local_d,
    "TravelerA": traveler_a, "TravelerB": traveler_b, "TravelerC": traveler_c, "Earl": earl, "Stranger": stranger,
}
ATLASES = {name: dict(size=1024, person=make) for name, make in CUSTOMERS.items()}
