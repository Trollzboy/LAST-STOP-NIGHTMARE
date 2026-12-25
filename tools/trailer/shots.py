"""
Every shot of the trailer: where the camera is, who is there, which lamps burn. No Blender in here.

Studs, as in the game's map. A place to stand is x, y (floor), z, yaw; yaw 0 looks along -Z, 90 along -X, 180 along +Z.
`t` is seconds since the shot began. camera(t) gives eye, target, vertical field of view (degrees) and maybe a roll.
"""

import math

FPS = 24
FLOOR = 0.5


def ease(t, a, b):
    x = max(0.0, min((t - a) / (b - a), 1.0))
    return x * x * (3 - 2 * x)


def mix(a, b, k):
    if isinstance(a, (tuple, list)):
        return tuple(mix(x, y, k) for x, y in zip(a, b))
    return a + (b - a) * k


def hand(t, size=1.0, speed=1.0):
    """How a camera in somebody's hands never keeps still. Slow waves only: nothing jerks."""
    t = t * speed
    return (
        size * (0.055 * math.sin(1.7 * t) + 0.03 * math.sin(3.1 * t + 1)),
        size * (0.045 * math.sin(2.3 * t + 2) + 0.025 * math.sin(4.3 * t)),
        size * (0.05 * math.sin(1.9 * t + 4)),
    )


def plus(a, b):
    return tuple(x + y for x, y in zip(a, b))


def dolly(eye0, eye1, look0, look1, fov0, fov1, seconds, shake=0.0, roll=(0, 0), start=0.0):
    def camera(t):
        k = ease(t, start, seconds) * 0.5 + max(0, min(t / seconds, 1)) * 0.5
        s = hand(t, shake)
        return plus(mix(eye0, eye1, k), s), plus(mix(look0, look1, k), (s[1], s[2], s[0])), mix(fov0, fov1, k), mix(*roll, k)

    return camera


def going(at0, at1, speed, yaw, start=0.0):
    """Walks from one place toward another, exactly as fast as its legs do."""
    way = tuple(b - a for a, b in zip(at0, at1))
    far = math.sqrt(sum(v * v for v in way))
    return lambda t: (*(a + v * min(max(t - start, 0) * speed / far, 1) for a, v in zip(at0, way)), yaw)


def only(*groups):
    """Lamps die one after the other, softly: (z limit or test, when)."""

    def power(t, row):
        x, _, z = row["cf"][:3]
        for test, when in groups:
            if test(x, z):
                return 1 - ease(t, when, when + 0.18)
        return 1

    return power


def dark(t, row):
    return 0


CLOSER = 1.3


def dip(t):
    """The light fails once, slowly enough to be no flash, and comes back. She has come closer."""
    return max(1 - ease(t, CLOSER - 0.3, CLOSER - 0.1), ease(t, CLOSER + 0.1, CLOSER + 0.3))


HEAD_LAMP = {"range": 60, "brightness": 1.5, "color": [1, 0.93, 0.8], "angle": 40, "blend": 1}
MOTEL = (-70, 4, 16)
LOT = (0, 4, 50)
BACK = (0, 4, -14)

SHOTS = {
    # ------------------------------------------------------------ 1. the place
    "road": {  # the first picture: far off in the fog, a station with its lights on
        "seconds": 5.2, "middle": (0, 5, 70), "far": 900, "fog": 2.6, "glow_air": 3.2, "exposure": 3.3, "rain": 0.0, "blur": 0.5,
        "camera": dolly((-68, 3.4, 112), (-52, 5.2, 104), (0, 9, 60), (8, 9.5, 50), 38, 32, 5.2, 0.6),
    },
    "sign": {  # LAST STOP
        "seconds": 2.4, "middle": LOT, "far": 420, "fog": 1.1, "rain": 0.35,
        "camera": dolly((30, 3.0, 108), (32, 3.8, 104), (54, 20, 78), (54, 21, 78), 44, 40, 2.4, 0.5),
    },
    # ------------------------------------------------------------ 2. the job
    "walk": {
        "seconds": 3.6, "middle": MOTEL, "far": 70, "glow_air": 2.2, "fog": 0.9, "take": "TWalk", "takeFrom": 0.45, "armsAt": (0.16, 0.05, -0.12), "sleeve": (0.5, 0.53, 0.6), "camera": "take", "fov": 60, "tilt": -5, "torch": 0.85, "blur": 0.3,
    },
    "scan": {
        "seconds": 1.9, "middle": (18, 4, 8), "far": 75, "fog": 0.15, "take": "TScan", "takeFrom": 0.35, "camera": "take", "fov": 54, "tilt": -4, "arms": False,
        "power": lambda t, row: 0.75, "exposure": 1.7,
        "actors": [{"who": "TravelerB", "take": "press", "at": (26.1, FLOOR - 0.35, 7.5, 90), "only": ("Right",)}, {"who": "TruckerA", "take": "trucker", "at": (18.3, FLOOR, 6.0, -96)}],
    },
    "back": {  # a customer who does not turn round
        "seconds": 2.2, "middle": (10, 4, 8), "far": 75, "fog": 0.25,
        "camera": dolly((25.0, 5.5, 5.2), (22.4, 5.4, 5.4), (15, 4.7, 6), (15, 4.75, 6), 34, 27, 2.2, 0.35),
        "focus": lambda t: (8.6 - t, 1.4),
        "actors": [{"who": "LocalA", "take": "still", "at": (16.4, FLOOR, 5.9, 90)}],
        "power": lambda t, row: 0.7, "exposure": 1.45,
    },
    "phone": {  # it rings, and nobody has called
        "seconds": 1.8, "middle": (-46, 4, 13), "far": 60, "fog": 0.8, "rain": 0.5,
        "camera": dolly((-41.4, 4.9, 21.6), (-43.0, 4.9, 19.2), (-45.4, 4.9, 13), (-45.5, 5.0, 13), 38, 34, 1.8, 0.35),
        "lamps": [HEAD_LAMP | {"brightness": 0.8, "at": lambda t: (plus((-40.4, 4.4, 22.0), hand(t)), plus((-45.4, 4.6, 13), hand(t, 5)))}],
    },
    "camera4": {  # the screens in the security room
        "seconds": 2.0, "middle": (24, 4, -18), "far": 45, "fog": 0.1, "glints": False,
        "camera": dolly((22.2, 5.4, -14.6), (24.4, 5.2, -17.4), (26.6, 4.6, -24.5), (26.6, 4.7, -24.5), 44, 34, 2.0, 0.35),
        "power": lambda t, row: 0.55,
    },
    # ------------------------------------------------------------ 3. who else is there
    "late": {  # a guest who checks in after midnight, forty years too late
        "seconds": 2.6, "middle": (-44, 4, 60), "far": 420, "glow_air": 3, "fog": 1.5, "rain": 1.0,
        "camera": dolly((-41, 4.6, 40), (-42, 4.4, 45), (-45.6, 4.3, 60), (-45.8, 4.6, 58), 30, 24, 2.6, 0.35),
        "actors": [{"who": "LateCheckout", "take": "late", "at": going((-45.8, FLOOR, 61.5), (-45.8, FLOOR, 50), 2.4, 0)}],
        "lamps": [{"range": 70, "brightness": 1.1, "color": [0.72, 0.84, 1], "angle": 46, "blend": 1, "at": lambda t: ((-58, 12, 84), (-45, 3, 60))}],
    },
    "vacancy": {  # Room 13
        "seconds": 2.2, "middle": (-78, 4, 14), "far": 60, "glow_air": 1.8, "fog": 0.8,
        "camera": dolly((-66.5, 4.8, 17.0), (-69.0, 4.7, 16.4), (-78.6, 4.7, 14.0), (-78.8, 4.9, 14), 30, 23, 2.2, 0.35),
        "actors": [{"who": "Vacancy", "take": "vacancy", "at": lambda t: (-78.4, FLOOR, 14.0, -78) if t < CLOSER else (-73.4, FLOOR, 15.2, -80)}],
        "power": lambda t, row: 0.35 * dip(t),
        "glow": dip,
        "lamps": [HEAD_LAMP | {"brightness": 1.1, "shines": dip, "at": lambda t: (plus((-65.4, 4.2, 17.4), hand(t)), plus((-78.0, 3.9, 13.8), hand(t, 5)))}],
    },
    "meter": {  # it only wants to read the meter. It has seen the light
        "seconds": 2.6, "middle": (9, 4, -20), "far": 45, "glow_air": 1.6, "fog": 0.35,
        "camera": dolly((2.6, 5.3, -15.0), (4.2, 5.4, -16.8), (8.6, 6.1, -21.5), (8.6, 6.75, -21.9), 32, 17, 2.6, 0.25),
        "actors": [{"who": "MeterWatcher", "take": "meter", "at": (8.6, FLOOR, -21.5, -30)}],
        "power": dark,
        "lamps": [HEAD_LAMP | {"brightness": 1.1, "angle": 27, "at": lambda t: (plus((1.8, 4.3, -14.4), hand(t)), plus(mix((13.0, 3.0, -21), (8.7, 5.9, -21.5), ease(t, 0.1, 0.9)), hand(t, 2)))}],
    },
    "lock": {  # Room 14. It has a key for everything
        "seconds": 2.4, "middle": (-84, 4, 15), "far": 60, "glow_air": 2, "fog": 0.8,
        "camera": dolly((-76.8, 4.7, 17.0), (-79.0, 4.6, 16.4), (-85.5, 4.9, 13.0), (-85.8, 6.0, 12.6), 36, 24, 2.4, 0.4),
        "actors": [{"who": "Keykeeper", "take": "lock", "at": (-85.9, FLOOR, 14.35, 0)}],
        "power": lambda t, row: 0.45,
        "lamps": [HEAD_LAMP | {"brightness": 0.9, "at": lambda t: (plus((-75.6, 4.2, 18.0), hand(t)), plus((-85.7, mix(3.4, 5.6, ease(t, 1.0, 1.9)), 13.0), hand(t, 5)))}],
    },
    # ------------------------------------------------------------ 4. run
    "blackout": {  # the lamps go out, one after the other, toward the camera
        "seconds": 2.6, "middle": LOT, "far": 420, "glow_air": 2.6, "fog": 1.0, "rain": 0.8,
        "camera": dolly((-15, 4.2, 82), (-13, 4.4, 79), (6, 8, 36), (6, 8.4, 36), 46, 43, 2.6, 0.5),
        "power": only((lambda x, z: z < 6, 0.35), (lambda x, z: z < 30, 0.8), (lambda x, z: z < 45, 1.25), (lambda x, z: True, 1.7)),
        "glow": lambda t: 1 - ease(t, 0.8, 1.7) * 0.97, "always": 0.0,
    },
    "run": {
        "seconds": 1.6, "middle": MOTEL, "far": 90, "glow_air": 1.8, "fog": 0.9, "rain": 0.5, "take": "TRun", "takeFrom": 1.0, "camera": "take", "fov": 62, "tilt": -2, "power": dark, "torch": 1.2, "blur": 0.6,
    },
    "behind": {  # what the player would see, if they looked back
        "seconds": 1.3, "middle": MOTEL, "far": 90, "glow_air": 1.8, "fog": 1.0, "rain": 0.3, "power": dark, "blur": 0.6,
        "camera": lambda t: (plus((-68 + 9 * t, 4.0, 16.0), hand(t, 2.2, 3)), plus((-84 + 12 * t, 5.0, 15.6), hand(t, 3, 3)), 42, 4 * math.sin(3 * t)),
        "actors": [{"who": "Keykeeper", "take": "chase", "at": going((-83, FLOOR, 15.7), (-40, FLOOR, 15.7), 14, -90)}],
        "lamps": [HEAD_LAMP | {"brightness": 1.0, "at": lambda t: (plus((-67 + 9 * t, 4.6, 16.9), hand(t, 2, 3)), plus((-80 + 13 * t, 4.4, 15.6), hand(t, 7, 2)))}],
    },
    "dash": {  # out of the store, into the dark behind it
        "seconds": 1.3, "middle": (3, 4, -10), "far": 45, "fog": 0.4, "take": "TDash", "takeFrom": 0.8, "camera": "take", "fov": 62, "tilt": -2, "power": dark, "emergency": True, "torch": 1.0, "blur": 0.6,
        "doors": {"BackroomDoor": lambda t: 82 * ease(t, 0.0, 0.3)},
    },
    "carrier": {  # a phone rings, and it comes closer
        "seconds": 1.6, "middle": (-34, 4, 60), "far": 420, "glow_air": 2.2, "fog": 1.4, "rain": 0.7, "blur": 0.6,
        "camera": lambda t: (plus((-25.5 + 2 * t, 1.7, 59.4), hand(t, 2, 3)), plus((-42 + 5 * t, 3.2, 62), hand(t, 2, 3)), 32, -3),
        "actors": [{"who": "PayphoneCarrier", "take": "crawl", "at": going((-45, FLOOR, 63.4), (-20, FLOOR, 58.6), 9, -79)}],
        "power": dark, "always": 0.7,
        "lamps": [HEAD_LAMP | {"brightness": 1.7, "at": lambda t: (plus((-22.6 + 3 * t, 4.4, 57.4), hand(t, 2, 3)), plus((-41 + 7 * t, 2.0, 62), hand(t, 7, 2)))}],
    },
    "hide": {
        "seconds": 1.5, "middle": (-5, 4, -20), "far": 45, "fog": 0.3, "take": "THide", "takeFrom": 0.1, "camera": "take", "fov": 60, "power": dark, "torch": 1.0, "blur": 0.6, "emergency": True,
    },
    "search": {  # through the slits: it stands still, and listens
        "seconds": 2.8, "middle": (0, 4, -16), "far": 45, "fog": 0.4, "power": dark, "emergency": True, "slits": True, "exposure": 2.3,
        "camera": dolly((-5, 5.4, -22.6), (-5, 5.35, -22.45), (-1.6, 4.6, -12), (-1.4, 4.7, -12), 40, 36, 2.8, 0.5),
        "actors": [{"who": "Keykeeper", "take": "search", "at": going((5.0, FLOOR, -13.6), (-1.6, FLOOR, -14.0), 3.2, 93)}],
        "lamps": [{"range": 40, "brightness": 1.1, "color": [0.62, 0.76, 1], "angle": 80, "blend": 1, "soft": 0.4, "at": lambda t: ((-14, 9, -11), (-1, 3, -15))}],
    },
    "nothing": {  # the light comes on. Nothing there
        "seconds": 2.6, "middle": BACK, "far": 60, "fog": 0.35, "take": "TLight", "takeFrom": 0.45, "camera": "take", "fov": 60, "tilt": -5, "power": dark, "torch": 0.9,
    },
    "face": {  # and then there is
        "seconds": 0.9, "middle": (0, 4, -15), "far": 45, "fog": 0.2, "power": dark, "blur": 0.6,
        "camera": lambda t: (plus((3.0, 6.15, -14.1), hand(t, 1.0, 6)), plus((mix(-4.2, 0.65, ease(t, 0, 0.24)) + 0.75 * ease(t, 0.3, 0.9), 6.7, -14.1), hand(t, 0.5, 6)), 44 - 13 * ease(t, 0, 0.22), 3 * math.sin(9 * t)),
        "actors": [{"who": "Keykeeper", "take": "lunge", "at": lambda t: (mix(-6.0, -1.1, ease(t, 0, 0.24)) + 0.75 * ease(t, 0.3, 0.9), FLOOR, -14, -90)}],
        "lamps": [HEAD_LAMP | {"brightness": 2.6, "range": 12.5, "angle": 62, "at": lambda t: (plus((3.8, 4.9, -13.4), hand(t, 1, 6)), plus((-4, 7.6, -14.2), hand(t, 2, 6)))}],
    },
}

# What poses.luau works out for the actors above: Figure moves them, `bends` are the director's own.
TAKES = [
    {"id": "press", "who": "TravelerB", "style": "Traveler", "before": 1, "steps": [{"seconds": 1.55, "speed": 0, "doing": "Register", "hands": [0.2, 4.2, -2.6]}, {"seconds": 0.35, "speed": 0, "doing": "Key", "hands": [0.35, 4.5, -3.1]}, {"seconds": 1.2, "speed": 0, "doing": "Register", "hands": [0.2, 4.2, -2.6]}]},
    {"id": "trucker", "who": "TruckerA", "style": "Trucker", "before": 3, "steps": [{"seconds": 5.2, "speed": 0, "look": [0, 5, -4]}]},
    {"id": "still", "who": "LocalA", "style": "Base", "before": 3, "steps": [{"seconds": 5.4, "speed": 0}], "bends": [{"joint": "Neck", "from": 1.2, "to": 2.1, "angles": [0, 0, 24]}]},
    {"id": "late", "who": "LateCheckout", "before": 2, "steps": [{"seconds": 4.8, "speed": 2.4, "look": [2, 4.6, -20]}]},
    {"id": "vacancy", "who": "Vacancy", "before": 3, "steps": [{"seconds": 5.4, "speed": 0, "look": [0, 5, -9]}], "bends": [{"joint": "Neck", "from": CLOSER - 0.1, "to": CLOSER, "angles": [4, 0, 11]}]},
    {"id": "meter", "who": "MeterWatcher", "before": 2, "steps": [{"seconds": 3.0, "speed": 0, "look": [6, 6, -1]}, {"seconds": 1.8, "speed": 0, "look": [0.6, 5.3, -8]}]},
    {"id": "lock", "who": "Keykeeper", "before": 2, "steps": [{"seconds": 3.7, "speed": 0, "doing": "TryKey", "hands": [0.35, 3.3, -1.9]}, {"seconds": 1.0, "speed": 0}], "bends": [{"joint": "Neck", "from": 1.6, "to": 2.0, "angles": [14, -128, 0]}]},
    {"id": "chase", "who": "Keykeeper", "before": 1.1, "steps": [{"seconds": 2.6, "speed": 14, "look": [0, 4.4, -9]}]},
    {"id": "crawl", "who": "PayphoneCarrier", "before": 1.3, "steps": [{"seconds": 3.2, "speed": 9, "look": [0, 3, -9]}]},
    {"id": "search", "who": "Keykeeper", "before": 1.2, "steps": [{"seconds": 1.2, "speed": 3.2}, {"seconds": 1.75, "speed": 3.2}, {"seconds": 1.6, "speed": 0, "look": [-3, 5, 9]}], "bends": [{"joint": "Neck", "from": 1.9, "to": 2.15, "angles": [0, 62, 12]}]},
    {"id": "lunge", "who": "Keykeeper", "before": 1.5, "steps": [{"seconds": 1.5, "speed": 0, "look": [0, 5, -6]}, {"seconds": 1.0, "speed": 9, "look": [0, 5, -3]}], "bends": [{"joint": "Waist", "from": 0, "to": 0.2, "angles": [16, 0, 0]}, {"joint": "Neck", "from": 0, "to": 0.2, "angles": [-8, 0, 16]}, {"joint": "RightShoulder", "from": 0, "to": 0.24, "angles": [80, 0, 18]}, {"joint": "LeftShoulder", "from": 0, "to": 0.3, "angles": [88, 0, -14]}]},
]


if __name__ == "__main__":
    import json
    import sys

    json.dump(TAKES, open(sys.argv[1], "w"))
    print(sum(round(s["seconds"] * FPS) for s in SHOTS.values()), "frames in", len(SHOTS), "shots")
