"""Turns what listen.luau wrote down into sound, and measures the mix.

    python mix.py [FOLDER] [--file OUT.ogg SCENE ...]

Reads FOLDER/SCENE.json (build/audio) and writes FOLDER/SCENE.wav. --file joins scenes into one file to listen to.

What it looks at:
  loudness   of all of it, and of the loudest and the softest three seconds. An hour of it must not tire anyone
  peak       above 0 dB would crack
  groups     how loud each group is while it is heard
  alerts     how far each one stands out of everything else at that moment
  again      the same file twice in a row, and what is heard most often
"""
import collections
import glob
import json
import multiprocessing
import os
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

import lib

SR = lib.SR
ROOT = os.path.join(lib.HERE, "..", "..")
FILES = os.path.join(ROOT, "assets", "audio")
LOUDEST = -13  # LUFS over three seconds, anywhere
CLEAR = 4  # dB that an alert has to stand out


def split(x):
    """Low, middle and high, as Roblox's equalizer splits them. Together they are x again."""
    low = sosfiltfilt(butter(1, 400, "lowpass", fs=SR, output="sos"), x, axis=-1)
    high = sosfiltfilt(butter(1, 4000, "highpass", fs=SR, output="sos"), x, axis=-1)
    return low, x - low - high, high


LEVELS = json.load(open(os.path.join(FILES, "levels.json")))


def load(name, cache={}):
    """A file, or a part of a longer one."""
    if name not in cache:
        level = LEVELS[name]
        x = np.atleast_2d(lib.decode(os.path.join(FILES, level.get("file", name) + ".ogg")))
        if "file" in level:
            at = round(level["from"] * SR)
            x = x[:, at : at + round(level["seconds"] * SR)]
        cache[name] = x
    return cache[name]


def play(track, seconds):
    """One sound as it is heard, left and right, and where it starts."""
    x, points = load(track["file"]), np.array(track["points"] or [])  # an empty list arrives as {}
    if len(points) == 0 or points[:, 1].max() < 1e-4:
        return 0, np.zeros((2, 0))
    start = lib.count(track["at"])
    stop = lib.count(min(track.get("stop", seconds), seconds))
    n = stop - start
    if n <= 0:
        return 0, np.zeros((2, 0))
    t = track["at"] + np.arange(n) / SR
    volume, side, speed, middle, high = (np.interp(t, points[:, 0], points[:, i]) for i in range(1, 6))
    place = (track["from"] - LEVELS[track["file"]].get("from", 0)) * SR + np.concatenate([[0], np.cumsum(speed[:-1])])
    size = x.shape[1]
    if track["loop"]:
        place %= size
        whole = np.concatenate([x, x[:, :1]], axis=1)
    else:
        whole = np.concatenate([x, np.zeros((x.shape[0], 1))], axis=1)
        place = np.minimum(place, size)
    index = place.astype(int)
    part = place - index
    index = np.minimum(index, size - 1)
    y = whole[:, index] * (1 - part) + whole[:, index + 1] * part
    if middle.min() < -0.2 or high.min() < -0.2:
        a, b, c = split(y)
        y = a + b * lib.db(middle) + c * lib.db(high)
    y = y * volume
    if y.shape[0] == 1:
        angle = (np.clip(side, -0.95, 0.95) + 1) * np.pi / 4
        y = np.stack([y[0] * np.cos(angle), y[0] * np.sin(angle)]) * np.sqrt(2)  # in the middle, each side is as loud as the file
    ramp = min(lib.count(0.01), n)
    if track["loop"]:
        y[:, -ramp:] *= np.linspace(1, 0, ramp)
    return start, y


def over_time(x, size=3.0, step=0.5):
    """Loudness of every stretch of `size` seconds."""
    power = np.sum(lib.weigh(x) ** 2, axis=0)
    total = np.concatenate([[0], np.cumsum(power)])
    size, step = lib.count(size), lib.count(step)
    at = np.arange(0, max(1, len(power) - size), step)
    ends = np.minimum(at + size, len(power))
    return at / SR, -0.691 + 10 * np.log10((total[ends] - total[at]) / (ends - at) + 1e-12)


def gated(x):
    """Loudness of a whole piece, without its silences."""
    _, level = over_time(x, 0.4, 0.1)
    level = level[level > -70]
    if len(level) == 0:
        return -99
    mean = 10 * np.log10(np.mean(10 ** (level / 10)))
    level = level[level > mean - 10]
    return 10 * np.log10(np.mean(10 ** (level / 10)))


def render(path):
    scene = json.load(open(path))
    name = os.path.splitext(os.path.basename(path))[0]
    n = lib.count(scene["seconds"]) + 1
    groups = {}
    alone, short = [], []
    for track in scene["tracks"]:
        start, y = play(track, scene["seconds"])
        if y.shape[1] == 0:
            continue
        group = groups.setdefault(track["group"], np.zeros((2, n)))
        y = y[:, : n - start]
        group[:, start : start + y.shape[1]] += y
        if track["group"] == "Alerts":
            alone.append((track, start, y))
        elif not track["loop"]:
            short.append((track, start, y))
    mix = sum(groups.values())
    lines = []
    _, level = over_time(mix)
    peak = 20 * np.log10(np.abs(mix).max())
    lines.append(
        f"{name:9} {scene['seconds']:4.0f} s   all {gated(mix):6.1f} LUFS   three seconds "
        f"{np.percentile(level, 5):6.1f} to {level.max():6.1f}   peak {peak:5.1f} dB"
        + ("   TOO LOUD" if level.max() > LOUDEST or peak > -1 else "")
    )
    phone = lib.band(mix, 450, None, 2)
    lines.append(f"{'':10}on a phone speaker {gated(phone):6.1f}")
    lines.append(f"{'':10}" + "  ".join(f"{g} {gated(x):.1f}" for g, x in sorted(groups.items())))
    for track, start, y in alone:
        # The loudest half second of it, against everything else at that moment.
        size = lib.count(0.5)
        power = np.sum(lib.weigh(y) ** 2, axis=0)
        total = np.concatenate([[0], np.cumsum(power)])
        if len(power) <= size:
            at, own = 0, power.mean()
        else:
            run = (total[size:] - total[:-size]) / size
            at = int(run.argmax())
            own = run[at]
        rest = mix[:, start + at : start + at + size] - y[:, at : at + size]
        rest = np.sum(lib.weigh(rest) ** 2, axis=0).mean()
        gap = 10 * np.log10(own / (rest + 1e-12))
        level = -0.691 + 10 * np.log10(own + 1e-12)
        lines.append(
            f"{'':10}{track['at']:5.1f} s  {track['file']:12} {level:6.1f} LUFS, {gap:5.1f} dB above the rest"
            + ("" if gap >= CLEAR or track["file"] == "Hour" else "   UNCLEAR")
        )
    # Everything short: the loudest 0.2 seconds of it against everything else at that moment. Middle of all times.
    clear = {}
    size, before = lib.count(0.2), lib.count(0.1)
    for track, start, y in short:
        total = np.concatenate([[0], np.cumsum(np.sum(y**2, axis=0))])
        run = total[size:] - total[:-size] if len(total) > size else np.zeros(1)
        middle = start + int(run.argmax()) + size // 2
        a, b = max(middle - size // 2 - before, 0), min(middle + size // 2, n)
        own = np.zeros((2, b - a))
        have = y[:, max(a - start, 0) : max(b - start, 0)]
        own[:, max(start - a, 0) : max(start - a, 0) + have.shape[1]] = have
        rest = mix[:, a:b] - own
        gap = lib.loudness(own[:, -size:]) - lib.loudness(rest[:, -size:])
        clear.setdefault(track["file"].rstrip("0123456789"), []).append(gap)
    lines.append(f"{'':10}above the rest: " + ", ".join(f"{k} {np.median(v):.0f}" for k, v in sorted(clear.items())))
    last, again = {}, 0
    for track in scene["tracks"]:
        base = track["file"].rstrip("0123456789")
        if base != track["file"]:  # it has versions
            again += last.get(base) == track["file"]
            last[base] = track["file"]
    lines.append(f"{'':10}the same version twice in a row: {again}" + ("   REPEATS" if again else ""))
    counts = collections.Counter(t["file"].rstrip("0123456789") for t in scene["tracks"])
    most = ", ".join(f"{k} {v / scene['seconds'] * 60:.0f}" for k, v in counts.most_common(5))
    lines.append(f"{'':10}a minute: {most}")
    wavfile.write(path.replace(".json", ".wav"), SR, (np.clip(mix, -1, 1).T * 32767).astype(np.int16))
    return name, "\n".join(lines)


def join(folder, out, names):
    parts, gap = [], np.zeros((lib.count(0.8), 2))
    for name in names:
        x = wavfile.read(os.path.join(folder, name + ".wav"))[1] / 32767
        ramp = np.linspace(0, 1, lib.count(1.2))[:, None]
        x[: len(ramp)] *= ramp
        x[-len(ramp) :] *= ramp[::-1]
        parts += [x, gap]
    lib.encode(np.concatenate(parts).T, out)


if __name__ == "__main__":
    args = sys.argv[1:]
    folder = args[0] if args and not args[0].startswith("--") else os.path.join(ROOT, "build", "audio")
    with multiprocessing.Pool(4) as pool:
        for _, text in pool.imap(render, sorted(glob.glob(os.path.join(folder, "*.json")))):
            print(text)
    if "--file" in args:
        at = args.index("--file")
        join(folder, args[at + 1], args[at + 2 :])
