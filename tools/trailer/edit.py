"""
The cut: what is on the screen, for how long. Both versions use the same drawn shots.

A row is (what, seconds, options). what = a shot of shots.py, "black", "card" (text) or "title".
Options: from (seconds into the shot), text, fade (seconds from black), out (seconds to black).
"""

import shots

MAIN = [
    ("black", 1.5, {}),
    ("card", 2.6, {"text": "THE HIGHWAY MOVED IN 1989."}),
    ("road", 4.9, {"fade": 1.8}),
    ("black", 0.25, {}),
    ("card", 2.25, {"text": "SOMEONE STILL PULLS IN."}),
    ("walk", 3.25, {"from": 0.2, "fade": 0.5}),
    ("scan", 1.6, {"from": 0.1}),
    ("back", 2.0, {"from": 0.2}),
    ("camera4", 1.6, {"from": 0.2}),
    ("phone", 1.6, {"from": 0.1}),
    ("black", 0.4, {}),
    ("late", 2.4, {"fade": 0.3, "from": 0.1}),
    ("vacancy", 2.0, {"from": 0.2}),
    ("meter", 2.3, {"from": 0.1}),
    ("lock", 2.3, {"from": 0.1}),
    ("blackout", 2.4, {"from": 0.1}),
    ("run", 1.1, {"from": 0.2}),
    ("behind", 1.0, {"from": 0.2}),
    ("carrier", 1.2, {"from": 0.2}),
    ("dash", 0.9, {"from": 0.1}),
    ("hide", 1.0, {"from": 0.0, "out": 0.15}),
    ("search", 2.5, {"from": 0.2, "fade": 0.2, "out": 0.25}),
    ("black", 0.6, {}),
    ("nothing", 1.75, {"from": 0.1}),
    ("face", 0.75, {}),
    ("black", 1.6, {}),
    ("title", 7.25, {}),
]

SHORT = [
    ("black", 0.75, {}),
    ("road", 4.25, {"fade": 1.5, "from": 0.6}),
    ("walk", 2.25, {"from": 0.6}),
    ("scan", 1.25, {"from": 0.2}),
    ("back", 1.5, {"from": 0.6}),
    ("camera4", 1.0, {"from": 0.5}),
    ("phone", 1.0, {"from": 0.4}),
    ("late", 1.75, {"from": 0.5}),
    ("vacancy", 1.5, {"from": 0.6}),
    ("meter", 1.75, {"from": 0.4}),
    ("lock", 1.5, {"from": 0.8}),
    ("blackout", 1.5, {"from": 0.5}),
    ("run", 0.75, {"from": 0.4}),
    ("behind", 0.75, {"from": 0.4}),
    ("carrier", 0.75, {"from": 0.5}),
    ("hide", 0.75, {"from": 0.0, "out": 0.15}),
    ("black", 0.25, {}),
    ("nothing", 1.25, {"from": 0.25}),
    ("face", 0.5, {}),
    ("black", 0.5, {}),
    ("title", 4.5, {"quick": True}),
]

CUTS = {"main": MAIN, "short": SHORT}


def rows(name):
    """Each row with the frame it starts on and how many frames it lasts. Never a part of a frame."""
    out, at = [], 0
    for what, seconds, options in CUTS[name]:
        n = round(seconds * shots.FPS)
        first = round(options.get("from", 0) * shots.FPS)
        if what in shots.SHOTS:
            have = round(shots.SHOTS[what]["seconds"] * shots.FPS)
            assert first + n <= have, (name, what, first + n, have)
        out.append({"what": what, "at": at, "frames": n, "first": first, **{k: v for k, v in options.items() if k != "from"}})
        at += n
    return out


def needed():
    """The frames of every shot that some version shows."""
    want = {}
    for name in CUTS:
        for row in rows(name):
            if row["what"] in shots.SHOTS:
                a, b = want.get(row["what"], (10**6, 0))
                want[row["what"]] = (min(a, row["first"]), max(b, row["first"] + row["frames"]))
    return want


if __name__ == "__main__":
    for name in CUTS:
        r = rows(name)
        print(name, (r[-1]["at"] + r[-1]["frames"]) / shots.FPS, "s")
    print(sum(b - a for a, b in needed().values()), "frames", needed())
