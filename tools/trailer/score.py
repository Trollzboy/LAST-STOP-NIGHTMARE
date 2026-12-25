"""
The sound of the trailer: the game's own sounds, plus music made here from nothing. Every sound hangs on a cut.

    python score.py main|short OUT.wav
"""

import os
import re
import sys
import zlib

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [os.path.join(ROOT, "tools", "audio"), HERE]

import edit  # noqa: E402
import lib  # noqa: E402
import shots  # noqa: E402
from lib import SR, band, clock, count, curve, fade, hiss, ring, room, shape, soft, speed, sweep  # noqa: E402

FILES = {}


def game(name, high=1.0):
    """A sound of the game, by the name it has there, as loud as 0.5 at its peak."""
    if name not in FILES:
        text = open(os.path.join(ROOT, "src", "shared", "Config", "SoundRegions.luau")).read()
        m = re.search(rf'\t{name} = {{ File = "(\w+)", From = ([\d.]+), To = ([\d.]+)', text)
        x = lib.decode(os.path.join(ROOT, "assets", "audio", (m[1] if m else name) + ".ogg"))
        if m:
            x = x[:, count(float(m[2])) : count(float(m[3]))]
        FILES[name] = x / (np.abs(x).max() + 1e-9) * 0.5
    x = FILES[name]
    return x if high == 1 else np.array([speed(c, high) for c in x])


def loop(name, seconds, high=1.0):
    x = game(name, high)
    k = count(0.5)
    if x.shape[1] > 3 * k:  # joined over half a second
        ramp = np.linspace(0, 1, k)
        body = x[:, k:].copy()
        body[:, -k:] = body[:, -k:] * np.sqrt(1 - ramp) + x[:, :k] * np.sqrt(ramp)
        x = body
    return np.tile(x, (1, int(np.ceil(count(seconds) / x.shape[1]))))[:, : count(seconds)]


class Score:
    def __init__(self, name):
        self.name = name
        self.rows = edit.rows(name)
        self.seconds = sum(r["frames"] for r in self.rows) / shots.FPS
        self.n = count(self.seconds)
        self.dry, self.wet, self.music = (np.zeros((2, self.n)) for _ in range(3))
        self.at = {}
        for r in self.rows:
            self.at.setdefault(r["what"], []).append(r["at"] / shots.FPS)

    def when(self, what, i=0):
        return self.at[what][i]

    def ends(self, what, i=0):
        r = [r for r in self.rows if r["what"] == what][i]
        return (r["at"] + r["frames"]) / shots.FPS

    def shot(self, what, seconds):
        """The moment in the film when a shot is `seconds` into its own time."""
        r = next(r for r in self.rows if r["what"] == what)
        return (r["at"] - r["first"]) / shots.FPS + seconds

    def put(self, x, at, level, side=0.0, bus=None, wet=-16):
        x = np.atleast_2d(x)
        if x.shape[0] == 1:
            turn = (side + 1) * np.pi / 4
            x = np.array([np.cos(turn) * x[0], np.sin(turn) * x[0]]) * np.sqrt(2)
        a = count(at)
        if a < 0:
            x, a = x[:, -a:], 0
        size = min(x.shape[1], self.n - a)
        if size <= 0:
            return
        x = x[:, :size] * lib.db(level)
        (self.dry if bus is None else bus)[:, a : a + size] += x
        if wet is not None:
            self.wet[:, a : a + size] += x * lib.db(wet)


# -------------------------------------------------------------------- instruments made here


def rng(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def boom(seconds=3.5, deep=42, hard=1.0):
    """A big drum far down: the hit of every trailer."""
    t = clock(seconds)
    body = sweep(deep * (1 + 1.6 * np.exp(-t / 0.045))) * np.exp(-t / (seconds * 0.24))
    skin = band(rng("skin").normal(size=len(t)), 60, 420) * np.exp(-t / 0.09) * 0.7
    crack = band(rng("crack").normal(size=len(t)), 900, 5200) * np.exp(-t / 0.022) * 0.28 * hard
    return fade(soft((body + skin + crack) * 1.5), 0.3) * 0.7


def braam(seconds, base=36.7, dirt=2.6):
    """Low brass that opens and closes, two of them not quite in tune."""
    t = clock(seconds)
    out = []
    for side in (-1, 1):
        x = 0
        for k, by in enumerate((0.994, 1.0, 1.007, 1.498, 2.004)):
            f = base * by * (1 + side * 0.0012) * (1 - 0.018 * np.clip(t / seconds, 0, 1))
            phase = np.cumsum(f) / SR + 0.13 * k + 0.07 * side
            x = x + ((phase % 1) * 2 - 1) * (0.5 if k > 2 else 1)
        opened = np.minimum(t / 0.05, 1) * np.exp(-t / (seconds * 0.4))
        dark, light = band(x, 25, 260), band(x, 200, 2400)
        out.append(np.tanh((dark + light * opened**1.5 * 0.9) * dirt / 3) * np.minimum(t / 0.018, 1) * np.exp(-t / (seconds * 0.42)))
    return fade(np.array(out), 0.4) * 0.5


def strings(seconds, notes, points, seed, shiver=7.3, bright=3800):
    """A few bad violins: each note with its own shiver, scraping."""
    r, t = rng(seed), clock(seconds)
    out = np.zeros((2, len(t)))
    for hertz in notes:
        for _ in range(3):
            wobble = 1 + 0.004 * np.sin(2 * np.pi * shiver * r.uniform(0.85, 1.15) * t + r.random() * 6.28) + r.normal() * 0.0022
            slide = hertz(t) if callable(hertz) else hertz
            phase = np.cumsum(slide * wobble) / SR + r.random()
            bow = ((phase % 1) * 2 - 1) * (0.75 + 0.25 * np.sin(2 * np.pi * shiver * r.uniform(0.85, 1.15) * t))
            side = r.uniform(0, np.pi / 2)
            out += np.array([np.cos(side) * bow, np.sin(side) * bow])
    out = band(out, 160, bright) + band(r.normal(size=(2, len(t))), 2200, 6000) * 0.05 * len(notes)
    return out * curve(seconds, points) / (3 * len(notes)) ** 0.5 * 0.35


def drone(seconds, seed, base=36.7):
    r, t = rng(seed), clock(seconds)
    out = []
    for side in (0, 1):
        x = sum(lib.db(level) * np.sin(2 * np.pi * base * k * (1 + 0.0016 * side) * t + r.random() * 6.28 + 0.8 * np.sin(2 * np.pi * r.uniform(0.05, 0.16) * t)) for k, level in ((1, 0), (1.5, -9), (2, -8), (2.119, -15), (3, -17), (4.24, -21)))
        x = x + hiss(seconds, shape([(20, -30), (90, 0), (300, -12), (1500, -40)]), r) * 0.5
        out.append(x)
    return np.array(out) * 0.28


def rise(seconds, seed, top=1900):
    """Air sucked in: something played backwards, up to a cut."""
    t = clock(seconds)
    x = rng(seed).normal(size=(2, len(t)))
    k = (t / seconds) ** 3
    low, high = band(x, 90, 500), band(x, 500, top)
    tone = sweep(60 + 170 * (t / seconds) ** 2) * 0.5
    return ((low * (1 - k) + high * k) * 0.55 + tone) * k * np.minimum((seconds - t) / 0.012, 1) * 0.6


def whisper(words, seed, pitch=1.0):
    """Breath through a mouth that changes its shape: it is words, but nobody can say which."""
    r = rng(seed)
    vowels = {"a": (800, 1250, 2700), "o": (480, 900, 2500), "e": (480, 1900, 2600), "i": (310, 2200, 3000), "u": (330, 800, 2300)}
    out = []
    for letter in words:
        if letter == " ":
            out.append(np.zeros(count(r.uniform(0.07, 0.15))))
            continue
        long = r.uniform(0.12, 0.2) if letter in vowels else r.uniform(0.05, 0.11)
        x = r.normal(size=count(long + 0.05))
        t = np.linspace(0, 1, len(x))
        if letter in vowels:
            y = sum(band(x, f * pitch * 0.9, f * pitch * 1.1) * g for f, g in zip(vowels[letter], (1.0, 0.95, 0.5)))
        elif letter in "sz":
            y = band(x, 4300, 8200) * 0.34
        elif letter in "ch":
            y = band(x, 1700, 4200) * 0.34
        else:  # t, p, k: closed, and then open
            y = band(x, 1500, 6000) * np.where(t < 0.5, 0, np.exp(-(t - 0.5) * 9)) * 0.55
        out.append(y * np.sin(np.pi * t) ** 0.6)
    x = np.zeros(sum(map(len, out)))
    at = 0
    for part in out:  # each sound runs into the next
        x[at : at + len(part)] += part
        at += max(1, len(part) - count(0.05))
    return x / (np.abs(x).max() + 1e-9) * 0.5


def scream(seconds):
    """The scare. Metal, strings and air at once, all sliding: no throat could make it."""
    t = clock(seconds)
    slides = [lambda t, f=f, d=d: f * (1 + d * np.exp(-t / 0.09)) * (1 - 0.10 * t / seconds) for f, d in ((587, 0.9), (831, 0.7), (1244, 0.55), (1318, 0.8), (1867, 0.4), (2489, 0.5))]
    high = strings(seconds, slides, [(0, 1), (seconds * 0.5, 0.85), (seconds, 0)], "scream", 11, 7800) * 2.3
    air = band(rng("air").normal(size=(2, len(t))), 700, 6500) * np.exp(-t / (seconds * 0.3)) * 0.5
    metal = ring(seconds, [(311, 0, 1.2), (447, -2, 1.0), (739, -3, 0.9), (1123, -5, 0.8), (1789, -7, 0.6), (2833, -9, 0.4)], rng("metal"))
    growl = sweep(74 * (1 + 0.12 * np.sin(2 * np.pi * 27 * t))) * np.exp(-t / (seconds * 0.45))
    return fade(np.tanh((high + air + metal * 0.35 + growl * 0.9) * 1.7), 0.08) * 0.8


def heart(seconds, slow, fast):
    """Beats that come closer together."""
    x, at = np.zeros(count(seconds) + SR), 0.0
    t = clock(0.3)
    while at < seconds:
        for later, level in ((0, 1), (0.17, 0.62)):
            hit = sweep(52 * (1 + 0.8 * np.exp(-t / 0.02))) * np.exp(-t / 0.055) * level
            a = count(at + later)
            x[a : a + len(hit)] += hit[: len(x) - a]
        at += slow + (fast - slow) * min(at / seconds, 1)
    return x[: count(seconds)] * 0.7


def pulse(seconds, beat):
    """The engine of the chase: low, hurried, never the same twice."""
    r, x = rng("pulse"), np.zeros(count(seconds) + SR)
    k = 0
    while k * beat / 2 < seconds:
        t = clock(0.28)
        strong = 1.0 if k % 4 == 0 else 0.7 if k % 2 == 0 else 0.42
        hit = sweep((58 if k % 8 < 6 else 69) * (1 + np.exp(-t / 0.014))) * np.exp(-t / 0.07)
        hit = hit + band(r.normal(size=len(t)), 180, 900) * np.exp(-t / 0.025) * 0.35
        a = count(k * beat / 2)
        x[a : a + len(hit)] += hit * strong
        k += 1
    return np.tanh(x[: count(seconds)] * 1.6) * 0.6


# -------------------------------------------------------------------- the score


def compose(name):
    s = Score(name)
    isShort = name == "short"
    total = s.seconds
    road, walk, late, dark = s.when("road"), s.when("walk"), s.when("late"), s.when("blackout")
    nothing, face, title = s.when("nothing"), s.when("face"), s.when("title")
    hush = s.when("black", len(s.at["black"]) - 2)  # the silence before the light comes on

    # The night: wind all along, crickets until they stop. In the game that is the first warning
    wind = loop("WindTrees", total)
    shape_ = np.interp(np.arange(s.n) / SR, [0, 1.2, late, dark, hush - 0.3, hush, face, title, title + 0.5, total], [0, 0.8, 0.9, 0.7, 0.4, 0.05, 0.0, 0, 0.35, 0.0])
    s.put(wind * shape_, 0, -15, wet=None)
    quiet = s.ends("road") - (0.9 if not isShort else 1.0)
    crickets = loop("Crickets", quiet + 0.25)
    s.put(crickets * curve(quiet + 0.25, [(0, 0), (0.8, 1), (quiet, 1), (quiet + 0.25, 0)]), 0, -9, wet=-20)
    s.put(loop("Neon", s.ends("road") - road + 0.4) * curve(s.ends("road") - road + 0.4, [(0, 0), (2, 1), (s.ends("road") - road, 1), (s.ends("road") - road + 0.4, 0)]), road, -31, 0.2)
    s.put(game("Owl2"), road + 0.6, -21, -0.6, wet=-6)

    # The drone under it all, stronger from act to act, gone before the scare
    length = hush + 0.05
    s.put(drone(length, "drone") * curve(length, [(0, 0), (road, 0.25), (walk, 0.5), (late, 0.8), (dark, 1), (hush - 0.25, 1), (hush, 0), (length, 0)]), 0, -12, bus=s.music, wet=None)

    # Cards and cuts: far booms, and air before them
    for i, at in enumerate(s.at.get("card", [])):
        s.put(boom(4, 38, 0.3), at, -9, wet=-8)
        s.put(ring(3, [(196, 0, 2.5), (207.6, -2, 2.2), (392, -12, 1.4)], rng("card" + str(i))), at, -26, wet=-3)
    s.put(rise(1.6, "in"), road - 1.6 + 0.02, -20)
    s.put(boom(4, 36, 0.2), road + 0.1, -13, wet=-8)

    # The job: footsteps, a till, screens, a phone. A clock keeps time under it: the O in the name is one
    end = s.ends("walk")
    k = 0
    while walk + 0.15 + k * 0.52 < end - 0.05:
        s.put(game(f"StepStone{1 + k % 4}"), walk + 0.15 + k * 0.52, -11, -0.1 if k % 2 else 0.1, wet=-13)
        k += 1
    if not isShort:  # and one step too many
        s.put(game("StepStone2", 0.8), end - 0.2, -17, -0.8, wet=-7)
    s.put(game("Scan"), s.when("scan") + 0.42, -15, 0.1)
    s.put(game("Till"), s.when("scan") + 0.8, -21, 0.1)
    s.put(loop("Monitors", 1.6), s.when("camera4"), -17)
    s.put(game("CameraCut"), s.when("camera4"), -15)
    s.put(game("PhoneRing")[:, : count(s.ends("phone") - s.when("phone") + 0.05)], s.when("phone"), -8, wet=-9)
    s.put(game("LampOff"), s.when("back"), -19)
    beat, at = 1.0, walk
    n = 0
    while at < dark:
        deep = game("Tick", 0.62 if n % 2 else 0.7)
        s.put(deep, at, -13 + 5 * (at - walk) / (dark - walk), 0.3 if n % 2 else -0.3, wet=-9)
        at += beat if at < late else beat / 2
        n += 1

    # Whispers, near the ears, from the back of the customer on
    for i, (words, where, side, level) in enumerate((("sas top", s.when("back") + 0.3, -0.9, -19), ("ke po pen", s.when("camera4") + 0.2, 0.9, -21), ("hi sis ot tu lait", late + 0.4, 0.85, -15), ("tu cis tin", s.when("vacancy") + 0.2, -0.95, -14), ("ai si iu", s.when("meter") + 0.9, 0.9, -14), ("open op en", s.when("lock") + 0.3, -0.7, -16))):
        s.put(whisper(words.replace("n", "u"), f"w{i}", 1.05 if i % 2 else 0.9), where, level + 7, side, wet=-7)

    # Who else is there: rain, coat, hair, glass, keys. Strings that only go up
    long = dark - late
    rainy = loop("Rain", s.ends("late") - late + 0.3)
    s.put(rainy * curve(s.ends("late") - late + 0.3, [(0, 0), (0.3, 1), (s.ends("late") - late, 1), (s.ends("late") - late + 0.3, 0)]), late, -13, wet=None)
    s.put(game("CoatDrag1"), late + 0.2, -14, 0.1)
    s.put(game("CoatDrag2"), late + 1.2, -14, 0.1)
    snap = s.shot("vacancy", shots.CLOSER + 0.08)
    s.put(game("Creak", 1.25), snap - 0.55, -19, -0.2, wet=-9)
    s.put(game("Dying"), snap - 0.45, -15, 0.2, wet=-9)
    crackle = lib.grains(0.35, 26, 500, 4200, rng("neck"), length=(0.002, 0.006))
    s.put(crackle / np.abs(crackle).max(), snap, -12, 0.0, wet=-9)
    s.put(game("Torch"), s.when("meter") + 0.03, -13)
    s.put(loop("CopperHum", s.ends("meter") - s.when("meter")), s.when("meter"), -14)
    for i in range(3):
        s.put(game(f"GlassTick{i + 1}"), s.when("meter") + 0.8 + 0.22 * i, -13, 0.15, wet=-8)
    s.put(game("LockTry1"), s.when("lock"), -9, wet=-9)
    s.put(game("KeysJingle2"), s.when("lock") + (0.95 if not isShort else 0.3), -12, wet=-9)
    s.put(strings(long, [lambda t: 220 * 2 ** (t / long * 0.5), lambda t: 233 * 2 ** (t / long * 0.58), lambda t: 311 * 2 ** (t / long * 0.75)], [(0, 0), (long * 0.5, 0.35), (long - 0.05, 1), (long, 0)], "climb"), late, -5, bus=s.music, wet=-8)
    for i, what in enumerate(("late", "vacancy", "meter", "lock")):
        s.put(boom(2.6, 44 - 2 * i, 0.6 + 0.1 * i), s.when(what), -8 + i, wet=-9)
        if i:
            s.put(rise(0.7, what), s.when(what) - 0.7, -17 + i)

    # The lamps die, one after the other
    s.put(braam(2.4, 36.7), dark, -7, bus=s.music, wet=-9)
    for i, moment in enumerate((0.35, 0.8, 1.25, 1.7)):
        at = s.shot("blackout", moment)
        if at >= dark - 0.05:
            s.put(game("LampOff", 0.8), at, -7, -0.4 + 0.25 * i, wet=-9)
            s.put(boom(1.6, 48 - 3 * i, 0.9), at, -9, wet=-10)
    s.put(game("PowerOff"), s.shot("blackout", 1.5), -9, wet=-10)

    # Run
    run = s.when("run")
    chase = (s.when("hide") if isShort else s.when("hide") + 0.35) - run
    s.put(pulse(chase, 0.375), run, -1.5, bus=s.music, wet=-14)
    s.put(strings(chase, [440, 466, 622, lambda t: 740 * (1 + 0.5 * t / chase)], [(0, 0.7), (chase * 0.9, 1), (chase, 0)], "chase", 9, 5200), run, -4, bus=s.music, wet=-10)
    for i, what in enumerate(("run", "behind", "carrier") + (() if isShort else ("dash",))):
        s.put(boom(1.4, 50, 1), s.when(what), -8, wet=-12)
        s.put(braam(1.3, (36.7, 41.2, 34.6, 38.9)[i], 3.2), s.when(what), -5, bus=s.music)
    at, k = run, 0
    while at < s.ends("run") or not isShort and s.when("dash") <= at < s.ends("dash"):
        s.put(game(f"StepStone{1 + k % 4}"), at, -9, 0.15 * (-1) ** k, wet=-14)
        at, k = at + 0.27, k + 1
        if s.ends("run") <= at < (s.when("dash") if not isShort else 1e9):
            at = s.when("dash") if not isShort else 1e9
    for i in range(3):
        s.put(game(f"StepHeavy{1 + i}", 0.85), s.when("behind") + 0.05 + 0.32 * i, -5, 0, wet=-12)
    s.put(game("KeyRing"), s.when("behind"), -9, wet=-12)
    s.put(game("PhoneRing", 0.72)[:, : count(s.ends("carrier") - s.when("carrier"))], s.when("carrier"), -6, wet=-12)
    s.put(game("KnuckleDrag2"), s.when("carrier") + 0.1, -7)
    if not isShort:
        s.put(game("Crash"), s.when("dash") + 0.02, -9)
    s.put(game("HideIn"), s.when("hide") + 0.12, -6, wet=-16)
    s.put(game("DoorShut1", 0.8), s.when("hide") + (0.4 if isShort else 0.55), -5, wet=-12)

    # Held breath. It walks past, and it stops
    if not isShort:
        search = s.when("search")
        s.put(heart(s.ends("search") - search + 0.5, 0.78, 0.66), search, -11, wet=None)
        s.put(game("Breath")[:, : count(2.4)], search + 0.1, -17, wet=None)
        for i in range(4):
            s.put(game(f"StepHeavy{1 + i % 4}", 0.72), search + 0.2 + 0.46 * i, -11, 0.7 - 0.25 * i, wet=-9)
        s.put(game("KeysJingle1", 0.8), search + 1.7, -15, 0, wet=-8)
    # A click. Light. Nothing there. Not one other sound but a ringing in the ears
    s.put(game("Torch"), s.shot("nothing", 0.36) if not isShort else nothing + 0.12, -9, wet=-12)
    t = clock(face - nothing)
    s.put(np.sin(2 * np.pi * 3950 * t) * np.minimum(t / 0.8, 1) * 0.02 * np.minimum((face - nothing - t) / 0.02, 1), nothing, -10, wet=None)

    # There it is
    long = title - face
    s.put(scream(s.ends("face") - face + 0.06), face, 1.5, wet=-13)
    s.put(boom(2.4, 40, 1.2), face, 0, wet=-12)
    s.put(braam(1.4, 32.7, 4), face, -3, wet=-14)
    s.put(game("Caught"), face, -7)

    # The name
    s.put(rise(min(long * 0.5, 0.8), "last", 3200), title - min(long * 0.5, 0.8), -9)
    s.put(boom(6 if not isShort else 4.4, 31, 1.2), title, 1.5, wet=-7)
    s.put(braam(5 if not isShort else 4, 27.5, 3), title, -4, wet=-8)
    s.put(ring(5, [(110, 0, 5), (116.5, -3, 4.4), (164.8, -5, 4), (233, -9, 3), (349, -14, 2.4)], rng("name")), title, -14, wet=-3)
    second = title + (2.6 if not isShort else 1.5)
    s.put(boom(3, 40, 0.3), second, -8, wet=-7)
    s.put(ring(3, [(196, 0, 2.5), (207.6, -2, 2.2), (392, -12, 1.4)], rng("tag")), second, -21, wet=-3)
    # The door chime of the station, in the dark, a little too low. Somebody has come in
    s.put(game("DoorChime", 0.84), total - (2.1 if not isShort else 1.55), -11, 0, wet=-5)
    if not isShort:
        s.put(whisper("uel kou", "end", 0.8), total - 0.95, -16, -0.9, wet=-8)
    return s


def master(s):
    """Halls round what is far, loudness for the web, peaks below -1 dB."""
    hall = room(s.wet, 2.6, 0, rng("hall"), 3600, wide=True)[:, : s.n] - s.wet
    x = s.dry + s.music * 0.9 + hall * 1.15
    # What still rings when the scare is over would spoil the silence that follows
    hush = count(s.when("nothing") - 0.25)
    face = count(s.when("face"))
    k = np.ones(s.n)
    k[hush:face] = 0.35
    k = np.convolve(k, np.ones(2205) / 2205, "same")
    k[face:] = 1
    late, dark = s.when("late"), s.when("blackout")
    quiet = np.interp(np.arange(s.n) / SR, [0, late, dark, s.seconds], [6.5, 4, 0, 0])  # the first half has to be heard too
    x = band(x * k * lib.db(quiet), 24)
    x = x - 0.42 * band(x, None, 75) + 0.75 * band(x, 2200)  # most people hear it on a phone
    x = x / np.quantile(np.abs(x), 0.9995) * 0.82
    x = lib.carry(x[0], -13), lib.carry(x[1], -13)
    x = np.tanh(np.array(x) * 1.25) / np.tanh(1.25)
    t = np.arange(s.n) / SR
    x *= np.minimum(t / 0.05, 1) * np.clip((s.seconds - t) / 0.35, 0, 1)
    return x * 0.84


if __name__ == "__main__":
    import subprocess

    s = compose(sys.argv[1])
    x = master(s)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-ar", "48000", "-c:a", "pcm_s24le", sys.argv[2]], input=x.T.astype(np.float32).tobytes(), check=True)
    print(sys.argv[1], round(s.seconds, 3), "s, peak", round(float(np.abs(x).max()), 3))
    for r in s.rows:  # how loud each part is
        a, b = count(r["at"] / shots.FPS), count((r["at"] + r["frames"]) / shots.FPS)
        print(f"  {r['at'] / shots.FPS:6.2f} {r['what']:9} {20 * np.log10(np.sqrt(np.mean(x[:, a:b] ** 2)) + 1e-9):6.1f} dB")
