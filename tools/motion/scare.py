"""
Draws the jumpscare with the detailed models, from what tools/motion/scare.luau has written.
Run: BLENDER_PYTHON tools/motion/scare.py WORK IN.json OUT NAME [--frames 0,3,12] [--samples 24] [--scale 0.5]

WORK is the folder of the trailer (docs/TRAILER.md): the models are there. Then, with the other Python:
     python tools/motion/scare.py --grade OUT NAME ...
"""

import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "trailer"))
import shots  # noqa: E402

UP = 200.0  # studs over the map: nothing else is there


def shot(film, name):
    lamp = film["lamp"]
    up = lambda at: (at[0], at[1] + UP, at[2])  # noqa: E731
    return {
        "seconds": len(film["takes"][name]["frames"]) / film["fps"], "middle": (0, UP, 0), "far": 20, "fog": 0,
        "power": lambda t, row: 0, "moon": 0, "sky": (0, 0, 0), "horizon": (0, 0, 0), "blur": 0.5, "wet": False,
        "camera": lambda t: ((0, UP, 0), (0, UP, -1), film["view"], 0),
        "actors": [{"who": name, "take": "Scare" + name, "at": (0, UP, 0, 0)}],
        "lamps": [{"range": lamp["range"], "brightness": lamp["brightness"], "angle": lamp["angle"], "color": lamp["color"], "soft": 0.05, "at": lambda t: (up(lamp["at"]), up(lamp["aim"]))}],
    }


def main():
    if sys.argv[1] == "--grade":
        import grade

        out, names = sys.argv[2], sys.argv[3:]
        for name in names:
            shots.SHOTS[name] = {"fog": 0, "horizon": (0, 0, 0)}
        sys.argv = [sys.argv[0], out, os.path.join(out, "png"), *names]
        grade.main()
        return
    work, film, out, name = sys.argv[1:5]
    film = json.load(open(film))
    import stage

    shots.SHOTS[name] = shot(film, name)
    real = json.load
    poses = {"Scare" + k: take for k, take in film["takes"].items()}
    json.load = lambda file: poses if file.name.endswith("poses.json") else real(file)
    sys.argv = [sys.argv[0], work, out, name, *sys.argv[5:]]
    stage.main()


if __name__ == "__main__":
    main()
