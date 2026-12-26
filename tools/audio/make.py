"""Makes every sound of the game: python make.py [NAME ...]   (needs numpy, scipy and ffmpeg)

Writes assets/audio/NAME.ogg and assets/audio/levels.json. Without names it makes all of them. The same code
always makes the same sound. Those in NIGHT are written into one long file, NightSounds.ogg, because Roblox lets an
account upload only so many files a month; src/shared/Config/SoundRegions.luau says which seconds each one is. Most are made from nothing; those that use a recording say which one. All of the
recordings are by Kenney (kenney.nl) and in the public domain (CC0).
"""
import json
import multiprocessing
import os
import sys
import zlib

import numpy as np
from scipy.signal import butter, sosfiltfilt

from lib import (
    HERE, SR, band, carry, clock, color, count, curve, db, encode, fade, fall, grains, hiss, hum, loudness, mix, recording, ring, room,
    shape, sharpness, soft, speed, sweep, wander,
)

OUT = os.path.join(HERE, "..", "..", "assets", "audio")
REGIONS = os.path.join(HERE, "..", "..", "src", "shared", "Config", "SoundRegions.luau")
LOOP, SHOT = -23.0, -17.0  # LUFS: of a whole loop, and of the loudest 0.2 seconds of anything else
PEAK = -1.5

SOUNDS = {}


def sound(loop=False, tail=0.02):
    def add(make):
        SOUNDS[make.__name__] = (make, loop, tail)
        return make

    return add


def variants(names, **options):
    """One recipe for several versions of the same sound: make(rng, number)."""

    def add(make):
        for i, name in enumerate(names):
            SOUNDS[name] = ((lambda rng, i=i: make(rng, i)), options.get("loop", False), options.get("tail", 0.02))
        return make

    return add


# The notes everything with a pitch is taken from: the four notes of the title, E C B A.
A2, C3, D3, E3, F3, G3, GS3, A3, B3 = 110.0, 130.81, 146.83, 164.81, 174.61, 196.0, 207.65, 220.0, 246.94
C4, CS4, D4, E4, F4, G4, GS4, A4, B4 = 261.63, 277.18, 293.66, 329.63, 349.23, 392.0, 415.3, 440.0, 493.88
C5, CS5, D5, E5, A5 = 523.25, 554.37, 587.33, 659.26, 880.0


def bell(hertz, seconds, rng=None, dark=0.0):
    """A soft struck bar, like an old station chime."""
    return ring(
        seconds,
        [
            (hertz, 0, seconds * 1.1),
            (hertz * 2.0, -16 - dark, seconds * 0.6),
            (hertz * 2.76, -20 - dark, seconds * 0.35),
            (hertz * 5.4, -30 - dark, seconds * 0.15),
            (hertz * 1.003, -9, seconds),
        ],
        rng,
        attack=0.003,
    )


def keys(hertz, seconds, touch=1.0):
    """An electric piano."""
    t = clock(seconds)
    strength = touch * 1.3 * 10 ** (-3 * t / (seconds * 0.6))
    tine = 0.35 * touch * 10 ** (-3 * t / 0.5) * np.sin(2 * np.pi * hertz * 14 * t)
    body = np.sin(2 * np.pi * hertz * t + strength * np.sin(2 * np.pi * hertz * t) + tine)
    return body * 10 ** (-3 * t / seconds) * np.minimum(t / 0.004, 1) * np.minimum((seconds - t) / 0.05, 1)


def pad(hertz, seconds, rng, bright=6):
    """A slow chord tone from a few strings that are not quite in tune."""
    t = clock(seconds)
    x = np.zeros(len(t))
    for off in (-0.0035, 0.0, 0.0031):
        slow = 0.004 * np.sin(2 * np.pi * 0.17 * t + rng.random() * 6.28)
        for k in range(1, bright + 1):
            x += np.sin(2 * np.pi * hertz * (1 + off) * k * t + k * hertz * slow + rng.random() * 6.28) / k**1.7
    edge = seconds * 0.3
    return x * np.clip(np.minimum(t / edge, (seconds - t) / edge), 0, 1) ** 1.4


# ================================================================ places (stereo loops)


@sound(loop=True)
def BedNight(rng):
    """Outside: wind over an empty road. It swells and dies down, and never howls."""
    s = 32
    gust = wander(s, 5, rng, 0.25, 1)
    low = hiss(s, shape([(30, -30), (90, -4), (220, 0), (500, -16), (2000, -50)]), rng, 2) * gust
    mid = hiss(s, shape([(200, -40), (450, -6), (800, 0), (1500, -14), (5000, -46)]), rng, 2) * gust**2.2
    grass = hiss(s, shape([(1500, -40), (3500, -4), (7000, 0), (12000, -20)]), rng, 2) * gust**3
    far = hiss(s, shape([(40, -12), (70, 0), (140, -10), (400, -40)]), rng, 2) * wander(s, 3, rng, 0.6, 1)
    return low * 0.7 + mid * 0.38 + grass * 0.055 + far * 0.35


@sound(loop=True)
def Crickets(rng):
    """Eight crickets, near and far. Alone, so that they can fall silent."""
    s = 24
    layers = []
    for k in range(8):
        far = rng.uniform(0, 1)
        pitch, chirps = rng.uniform(3900, 4700), int(rng.integers(26, 44))
        pulses = int(rng.integers(3, 5))
        one = np.zeros(count(0.034 * pulses + 0.02))
        for p in range(pulses):
            t = clock(0.024)
            note = np.sin(2 * np.pi * pitch * (1 - 0.6 * t) * t) * np.sin(np.pi * t / 0.024) ** 1.5
            at = count(0.034 * p)
            one[at : at + len(note)] += note * (0.7 + 0.3 * p / pulses)
        if far > 0.5:
            one = room(one, 0.5, -8, rng, 5000)
        rest = wander(s, 3, rng, 0, 1)
        side = rng.uniform(-0.9, 0.9)
        for c in range(chirps):
            at = (c + rng.uniform(-0.06, 0.06)) * s / chirps % s
            if rest[count(at) % len(rest)] > 0.3:
                layers.append((one, at, -6 - 16 * far + rng.uniform(-1.5, 1.5), side))
    trill = hiss(s, shape([(2300, -60), (2750, 0), (2950, 0), (3400, -60)]), rng, 2)
    t = clock(s)
    trill = trill * (0.5 + 0.5 * np.sin(2 * np.pi * 44 * t)) * wander(s, 4, rng, 0.2, 1)
    return mix(s, *layers, loop=True) + trill * 0.02


@sound(loop=True)
def BedStore(rng):
    """The shop: air from the vents and tired fluorescent tubes."""
    s = 24
    air = hiss(s, shape([(40, -14), (90, -2), (180, 0), (420, -9), (1200, -22), (4000, -34), (9000, -48)]), rng, 2)
    air = air * wander(s, 4, rng, 0.85, 1)
    vent = hiss(s, shape([(250, -40), (310, 0), (360, -30), (590, -34), (640, -6), (700, -40)]), rng, 2)
    tubes = hum(s, 120, [-12, -4, -13, -9, -19, -16, -24, -22, -30, -28], rng) * wander(s, 5, rng, 0.8, 1)
    beat = hum(s, 119.6, [-14, -9, -20, -16], rng)
    return air * 0.8 + vent * 0.12 + np.array([tubes + beat * 0.6, tubes * 0.8 - beat * 0.6]) * 0.085


@sound(loop=True)
def BedBack(rng):
    """Behind the shop: bare concrete, a draught under a door, pipes that carry sounds from elsewhere."""
    s = 32
    still = hiss(s, shape([(30, -10), (60, 0), (130, -6), (300, -20), (900, -40)]), rng, 2)
    draught = hiss(s, shape([(300, -50), (520, -8), (610, 0), (720, -12), (1100, -40)]), rng, 2)
    draught = draught * wander(s, 6, rng, 0, 1) ** 3
    leak = hiss(s, shape([(2000, -40), (4000, -6), (6500, 0), (9000, -18)]), rng, 2)
    x = still * 0.8 + draught * 0.16 + leak * 0.012
    moans = []
    for at, hertz, side in ((5, 98, -0.4), (17.5, 73.4, 0.5), (26, 87.3, 0)):
        t = clock(4.5)
        tone = sweep(hertz * (1 + 0.012 * np.sin(2 * np.pi * 0.3 * t))) + 0.4 * sweep(hertz * 2.01 + 0 * t)
        tone += 0.2 * sweep(hertz * 3.98 + 0 * t)
        moans.append((tone * np.sin(np.pi * t / 4.5) ** 2, at, -3, side))
    return x + room(mix(s, *moans, loop=True), 3, -2, rng, 1500, wide=True, loop=True)


@sound(loop=True)
def BedLobby(rng):
    """The one safe room: warm, small and quiet, with a heater."""
    s = 24
    warm = hiss(s, shape([(40, -16), (110, 0), (240, -4), (600, -18), (2000, -38)]), rng, 2)
    fan = hiss(s, shape([(300, -20), (700, 0), (1600, -8), (4000, -28)]), rng, 2) * wander(s, 3, rng, 0.8, 1)
    heater = hum(s, 60, [-4, 0, -14, -10, -22, -20], rng, 0.1)
    return warm * 0.7 + fan * 0.1 + heater * 0.06


@sound(loop=True)
def BedDread(rng):
    """Something is not right. Two notes that rub against each other, far below everything else."""
    s = 32
    t = clock(s)
    layers = np.zeros((2, count(s)))
    for hertz, level, side in (
        (A2 / 2, 0, 0), (A2 / 2 * 1.0594, -5, 0.3), (A2, -7, -0.5), (A2 * 1.0594, -11, 0.5),
        (E3, -17, -0.7), (E3 * 1.0594, -20, 0.7), (A3 * 1.4142, -26, 0),
    ):
        hertz = round(hertz * s) / s
        tone = np.sin(2 * np.pi * hertz * t + rng.random() * 6.28) + 0.3 * np.sin(4 * np.pi * hertz * t)
        tone *= wander(s, 4, rng, 0.15, 1) * db(level)
        layers += np.array([tone * (1 - side) / 2, tone * (1 + side) / 2]) * 2
    breath = hiss(s, shape([(150, -30), (320, 0), (520, -6), (1200, -40)]), rng, 2) * wander(s, 5, rng, 0, 1) ** 2
    metal = hiss(s, shape([(700, -70), (742, 0), (760, -70), (1080, -70), (1108, -4), (1130, -70)]), rng, 2)
    x = layers * 0.5 + breath * 0.12 + metal * 0.02 * wander(s, 5, rng, 0, 1) ** 3
    return room(x, 3.5, -8, rng, 1800, wide=True, loop=True)


@sound(loop=True)
def BedHunt(rng):
    """It runs after you: low strings that never settle. The heartbeat gives the rhythm, not this."""
    s = 16
    t = clock(s)
    x = np.zeros((2, count(s)))
    for i, (hertz, level) in enumerate(((A2, 0), (A2 * 1.0594, -2), (E3, -6), (F3, -7), (A3, -12), (B3 * 0.9439, -13))):
        for off in (-0.004, 0.0035):
            side = 0.7 * (-1) ** i * (1 if off > 0 else -1)
            base = round(hertz * (1 + off) * s) / s
            tone = sum(np.sin(2 * np.pi * base * k * t + rng.random() * 6.28) / k for k in range(1, 9))
            shake = 0.72 + 0.28 * np.sin(2 * np.pi * round((7.1 + 0.6 * i) * s) / s * t + rng.random() * 6.28)
            tone = tone * shake * db(level) * wander(s, 5, rng, 0.35, 1)
            x += np.array([tone * (1 - side) / 2, tone * (1 + side) / 2])
    x = color(x, shape([(40, -6), (110, 0), (700, -3), (1800, -14), (5000, -40)]))
    rush = hiss(s, shape([(200, -20), (600, 0), (1500, -8), (4000, -30)]), rng, 2) * wander(s, 6, rng, 0.2, 1) ** 2
    return room(x * 0.4 + rush * 0.2, 1.8, -10, rng, 2500, wide=True, loop=True)


@sound(loop=True)
def Title(rng):
    """The title: an electric piano somewhere in an empty station. Eight slow chords, then again."""
    beat, s = 2.0, 64
    chords = [
        (A2, E3, A3, C4, B4), (F3 / 2, C3, A3, C4, E4), (C3, G3, E4, B4, D4), (E3 / 2, B3 / 2, G3, D4, B3),
        (A2, E3, G3, C4, E4), (D3, A3, F4, C5, E4), (F3 / 2, C3, A3, E4, B4), (E3 / 2, B3 / 2, GS3, D4, F4),
    ]
    # The four falling notes, never quite in the same place.
    tune = [
        (0, 1.0, E5), (0, 3.0, C5), (1, 0.5, B4), (1, 2.0, A4), (2, 2.5, E5), (3, 0.0, D5), (3, 1.5, B4),
        (4, 1.0, E5), (4, 2.5, C5), (5, 0.5, B4), (5, 1.0, A4), (6, 2.0, C5), (7, 0.0, B4), (7, 2.5, GS4),
    ]
    layers = []
    for c, chord in enumerate(chords):
        at = c * 4 * beat
        for i, hertz in enumerate(chord):
            layers.append((pad(hertz, 11, rng, 4 if i else 7), at, -17 - 2 * i, (-0.8, 0.8, -0.5, 0.5, 0)[i]))
            late = i * 0.055 + rng.uniform(0, 0.02)
            layers.append((keys(hertz, 6, 0.6), at + late, -13 - 1.5 * i, (-0.3, 0.2, -0.1, 0.3, 0.1)[i]))
        layers.append((keys(chord[1] * 2, 4, 0.4), at + 2.5 * beat, -19, -0.35))
    for c, b, hertz in tune:
        layers.append((keys(hertz, 5, 0.75), (c * 4 + b) * beat + rng.uniform(0, 0.03), -10, rng.uniform(-0.25, 0.25)))
    x = room(mix(s, *layers, loop=True), 4.5, -5, rng, 3200, wide=True, loop=True)
    x = color(x, shape([(30, -30), (70, -3), (200, 0), (3000, -3), (8000, -24)]))
    dust = hiss(s, shape([(200, -20), (1500, -4), (5000, 0), (9000, -12)]), rng, 2)
    return x / np.sqrt(np.mean(x**2)) + dust * 0.006


# ================================================================ machines (loops with a place)


@sound(loop=True)
def Cooler(rng):
    """The drinks coolers: a compressor and a fan."""
    s = 12
    motor = hum(s, 59.5, [-10, 0, -8, -5, -14, -12, -20, -18, -26, -24], rng, 0.15)
    t = clock(s)
    rattle = hiss(s, shape([(600, -30), (1300, 0), (2400, -8), (5000, -40)]), rng)
    rattle *= (0.5 + 0.5 * np.sin(2 * np.pi * 9.5 * t)) ** 4 * wander(s, 4, rng, 0.2, 1)
    fan = hiss(s, shape([(100, -20), (260, 0), (900, -7), (3000, -26), (8000, -45)]), rng)
    return motor * 0.32 + rattle * 0.07 + fan * 0.4


@sound(loop=True)
def Neon(rng):
    """Lamps over the pumps: a dry electric buzz."""
    s = 8
    buzz = hum(s, 120, [-18, -6, -14, 0, -9, -4, -12, -7, -15, -11, -18, -14, -21, -17, -24, -21, -27], rng)
    buzz *= wander(s, 7, rng, 0.75, 1)
    spit = grains(s, 90, 2500, 9000, rng, loop=True)
    return buzz * 0.4 + spit * 0.25 / (np.abs(spit).max() + 1e-9) + hiss(s, shape([(1500, -10), (4000, 0), (9000, -14)]), rng) * 0.03


@sound(loop=True)
def Monitors(rng):
    """The security desk: fans, old screens and a recorder that never stops."""
    s = 10
    fan = hiss(s, shape([(80, -16), (240, 0), (700, -4), (1800, -14), (6000, -38)]), rng)
    whine = hum(s, 410, [-6, -20, -14, -30, -24], rng, 0.3)
    layers = []
    for _ in range(26):
        tick = ring(0.05, [(rng.uniform(1700, 2600), 0, 0.03), (rng.uniform(4000, 5200), -8, 0.015)], rng)
        layers.append((tick, rng.random() * s, rng.uniform(-14, -6)))
    return fan * 0.5 + whine * 0.028 + mix(s, *layers, loop=True) * 0.55


def engine(seconds, fires, rng, cylinders=4, rough=0.25, body=((90, 0, 0.09), (170, -4, 0.06), (330, -12, 0.03))):
    """An engine: a small explosion for every cylinder, heard through its exhaust."""
    n = int(round(fires * seconds / cylinders)) * cylinders
    strength = 1 + rough * rng.normal(size=cylinders)
    layers = []
    for k in range(n):
        one = ring(0.14, [(h * rng.uniform(0.985, 1.015), l, d * 2.2) for h, l, d in body], rng)
        one += band(rng.normal(size=len(one)), 200, 2200) * fall(0.14, 0.03) * 0.35
        at = (k + 0.04 * rng.normal()) * seconds / n % seconds
        layers.append((one, at, 20 * np.log10(max(strength[k % cylinders] * rng.uniform(0.85, 1.1), 0.1))))
    return mix(seconds, *layers, loop=True)


@sound(loop=True)
def Generator(rng):
    """The generator behind the station, running."""
    s = 8
    x = engine(s, 30, rng, 2, 0.12, ((62, 0, 0.12), (124, -2, 0.09), (248, -8, 0.05), (505, -16, 0.03)))
    fan = hiss(s, shape([(150, -12), (500, 0), (1500, -6), (4000, -24)]), rng)
    case = hum(s, 60, [-20, -4, -16, 0, -14, -8, -20], rng) * wander(s, 5, rng, 0.8, 1)
    return carry(x / np.sqrt(np.mean(x**2)) + fan * 0.28 + case * 0.16, -9, loop=True)


@sound(loop=True)
def CarIdle(rng):
    """An old car that stands and waits."""
    s = 8
    x = engine(s, 26, rng, 4, 0.16)
    belt = hiss(s, shape([(400, -14), (1100, 0), (2600, -8), (6000, -30)]), rng) * wander(s, 6, rng, 0.7, 1)
    return carry(x / np.sqrt(np.mean(x**2)) + belt * 0.13, -8, loop=True)


@sound(loop=True)
def CarRoll(rng):
    """Tyres on old asphalt."""
    s = 8
    x = hiss(s, shape([(80, -10), (300, -2), (800, 0), (1400, -6), (3500, -20), (8000, -38)]), rng)
    grit = grains(s, 420, 1500, 6000, rng, loop=True)
    return x * wander(s, 9, rng, 0.8, 1) + grit / np.abs(grit).max() * 0.5


@sound(loop=True)
def PumpFlow(rng):
    """Petrol through the hose: a motor, the flow, and the counter that ticks along."""
    s = 6
    motor = hum(s, 57, [-6, 0, -9, -7, -18, -16, -24], rng, 0.2)
    flow = hiss(s, shape([(250, -16), (600, 0), (1400, -3), (3000, -14), (7000, -34)]), rng)
    flow *= wander(s, 40, rng, 0.5, 1)
    ticks = [(ring(0.03, [(2100, 0, 0.02), (3400, -5, 0.012)], rng), k * 0.2, -4 - 3 * (k % 2)) for k in range(30)]
    return motor * 0.3 + flow * 0.45 + mix(s, *ticks, loop=True) * 0.35


@sound(loop=True)
def Static(rng):
    """The security picture: a weak signal, softly."""
    s = 8
    x = hiss(s, shape([(300, -30), (1200, -6), (2600, 0), (5000, -8), (9000, -26)]), rng) * wander(s, 14, rng, 0.6, 1)
    crackle = grains(s, 240, 1200, 6000, rng, loop=True)
    return x * 0.4 + crackle / np.abs(crackle).max() * 0.8 + hum(s, 60, [-20, -8, -20, -12, -26], rng) * 0.12


@sound(loop=True)
def Breath(rng):
    """The Attendant, when he is close: slow, dry breath. In, out, and a pause."""
    s = 6
    t = clock(s)
    rasp = 0.72 + 0.28 * np.sin(2 * np.pi * 27 * t + 2 * np.sin(2 * np.pi * t))
    into = hiss(s, shape([(300, -30), (900, -2), (1500, 0), (2600, -12), (6000, -30)]), rng)
    out = hiss(s, shape([(150, -20), (420, 0), (800, -5), (1500, -14), (4000, -36)]), rng)
    a = np.interp(t, [0, 0.3, 1.5, 1.9, s], [0, 0.4, 1, 0, 0])
    b = np.interp(t, [0, 2.2, 2.6, 3.4, 4.9, s], [0, 0, 1, 0.7, 0, 0])
    voice = hum(s, 68, [-8, -4, -10, -9, -16, -20], rng, 0.8) * b * 0.3
    return into * a * 0.32 + (out * 0.75 + voice) * b * rasp


@sound(loop=True)
def Winded(rng):
    """The player, out of breath. Quick, light and bright, so that nobody takes it for the Attendant: his is slow
    and dry, and has a voice in it. Three breaths, none quite like the last."""
    s = 4.2
    t = clock(s)
    into = hiss(s, shape([(400, -34), (1100, -8), (2300, 0), (4200, -7), (9000, -26)]), rng)
    out = hiss(s, shape([(250, -26), (650, -3), (1200, 0), (2600, -9), (7000, -32)]), rng)
    a, b = np.zeros(len(t)), np.zeros(len(t))
    for k, (start, size) in enumerate(((0.02, 1.0), (1.45, 0.82), (2.8, 0.93))):
        a += size * np.interp(t, [start, start + 0.16, start + 0.42, start + 0.55], [0, 0.55, 1, 0]) ** 1.3
        b += size * np.interp(t, [start + 0.6, start + 0.7, start + 0.9, start + 1.28], [0, 1, 0.6, 0]) ** 1.2
    return into * a * 0.42 + out * b * 0.8


@sound(loop=True)
def Crank(rng):
    """Winding up the generator: a ratchet, and metal that resists."""
    s = 2
    layers = []
    for k in range(18):
        tooth = ring(0.09, [(1250, 0, 0.05), (2230, -4, 0.035), (3710, -9, 0.02), (410, -5, 0.05)], rng)
        layers.append((tooth, k * s / 18 + rng.uniform(0, 0.006), rng.uniform(-3, 0)))
    scrape = hiss(s, shape([(250, -20), (520, 0), (900, -10), (2500, -26)]), rng) * wander(s, 4, rng, 0.3, 1)
    return mix(s, *layers, loop=True) + scrape * 0.12


# ================================================================ now and then (with a place)


@variants(["Owl1", "Owl2"])
def owl(rng, i):
    """An owl a long way off."""
    calls = [[(0, 0.32), (0.62, 0.16), (0.86, 0.16), (1.2, 0.6)], [(0, 0.5), (0.9, 0.75)]][i]
    layers = []
    for at, size in calls:
        t = clock(size)
        hertz = (392 - 26 * i) * (1 + 0.03 * np.sin(np.pi * t / size) - 0.03 * t / size)
        note = (sweep(hertz) + 0.12 * sweep(hertz * 2)) * np.sin(np.pi * t / size) ** 0.8
        layers.append((note + band(rng.normal(size=len(t)), 300, 700) * 0.1 * np.sin(np.pi * t / size), at, 0))
    return room(mix(2.0, *layers), 1.8, 0, rng, 1400)


@sound()
def Gust(rng):
    """The wind finds a corner of the building."""
    s = 4.5
    t = clock(s)
    swell = np.sin(np.pi * t / s) ** 2 * (0.7 + 0.3 * np.sin(2 * np.pi * 0.7 * t))
    x = rng.normal(size=len(t))
    low = band(x, 180, 620)
    whistle = band(x, 780, 940, 3) * swell**1.5
    return (low * 0.5 + whistle * 0.9) * swell


@sound()
def Creak(rng):
    """The old sign moves on its hinges. Recordings: creak1, creak3."""
    a, b = speed(recording("creak1"), 0.62), speed(recording("creak3"), 0.55)
    return room(band(mix(2.4, (a, 0, 0), (b, 1.1, -7)), 200, 3200), 0.7, -8, rng, 2500)


@sound()
def Tick(rng):
    """The roof cools down and gives a little."""
    layers = []
    for at in (0, 0.42, 0.55):
        hertz = rng.uniform(900, 1300)
        x = ring(0.2, [(hertz, 0, 0.05), (hertz * 2.3, -7, 0.03), (hertz * 0.38, -3, 0.09)], rng)
        layers.append((x, at, -rng.uniform(0, 9)))
    return room(mix(0.9, *layers), 0.6, -6, rng, 3000)


@sound()
def Pipe(rng):
    """Water hammer in a pipe behind the wall. Recording: impactMetal_heavy."""
    layers = []
    for k, at in enumerate((0, 0.23, 0.61)):
        hit = band(speed(recording("impactMetal_heavy_00" + "013"[k]), 0.8), 90, 1100)
        tone = ring(0.7, [(212, 0, 0.5), (437, -8, 0.35), (905, -18, 0.2)], rng)
        layers += [(hit, at, -3 * k), (tone, at, -12 - 3 * k)]
    return room(mix(1.4, *layers), 1.1, -6, rng, 1200)


@sound()
def Compressor(rng):
    """A cooler's compressor starts with a shudder."""
    t = clock(1.6)
    shake = sweep(60 * np.minimum(1, 0.3 + t)) + 0.6 * sweep(120 * np.minimum(1, 0.3 + t))
    shake *= np.interp(t, [0, 0.05, 0.4, 1.6], [0, 1, 0.45, 0])
    knock = ring(0.5, [(95, 0, 0.25), (260, -8, 0.12), (1400, -20, 0.04)], rng)
    return carry(room(mix(1.7, (shake, 0.03, -4), (knock, 0, 0), (knock, 0.21, -6)), 0.5, -12, rng, 1500), -10)


# ================================================================ feet

SHOES = ["footstep00", "footstep01", "footstep03", "footstep07"]


def step(rng, i, heel, gap=0.075):
    """A real shoe (recording: footstep), heel first. Each version is another shoe at another speed."""
    x = speed(recording(SHOES[i % 4]), rng.uniform(0.94, 1.08))
    toe = band(speed(recording(SHOES[(i + 2) % 4]), rng.uniform(1.15, 1.3)), 250, None)
    return [(x, 0, heel), (toe, gap + rng.uniform(-0.01, 0.015), heel - 9)]


def evenly(x, sharp):
    """Makes every version equally sharp, as `sharpness` in lib.py measures the finished file: a step that clicks
    more than its brothers is noticed each time it comes."""
    top = sosfiltfilt(butter(2, 3000, "highpass", fs=SR, output="sos"), x)
    for _ in range(8):  # what finish() does to it depends on it
        more = db(np.clip(sharp - sharpness(finish(x, False, 0.02)), -6, 3))
        x, top = x + top * (more - 1), top * more
    return x


@variants(["StepTile1", "StepTile2", "StepTile3", "StepTile4"])
def tile(rng, i):
    """On the tiles of the shop: a hard click, and the room answers."""
    click = ring(0.05, [(rng.uniform(1900, 2500), 0, 0.02), (rng.uniform(3600, 4600), -5, 0.012)], rng)
    x = mix(0.32, *step(rng, i, 0), (click, 0.002, -11), (click, 0.08, -18))
    return evenly(room(x, 0.35, -13, rng, 4500), -24)


@variants(["StepStone1", "StepStone2", "StepStone3", "StepStone4"])
def stone(rng, i):
    """On asphalt and concrete: grit under the sole."""
    grit = grains(0.2, 70, 1800, 7500, rng, lambda: abs(rng.normal(0.25, 0.2)) % 1)
    return evenly(mix(0.3, *step(rng, i, 0), (grit / np.abs(grit).max(), 0.005, -11)), -23.5)


@variants(["StepWood1", "StepWood2", "StepWood3"])
def wood(rng, i):
    """On the boards of the lobby. Recordings: impactWood_light, impactPlank."""
    board = speed(recording("impactWood_light_00" + str(i + 1)), 0.75)
    hollow = band(recording("impactPlank_medium_00" + "014"[i]), None, 700)
    return evenly(room(mix(0.4, *step(rng, i, -3), (board, 0, -3), (hollow, 0.004, -5)), 0.25, -14, rng, 2500), -26.5)


@variants(["StepGround1", "StepGround2", "StepGround3"])
def ground(rng, i):
    """On earth and dry grass. Recordings: footstep_snow, footstep_grass."""
    under = band(speed(recording("footstep_snow_00" + str(i)), 1.2), 150, None)
    blade = grains(0.3, 110, 2200, 9000, rng, lambda: abs(rng.normal(0.35, 0.25)) % 1, (0.0008, 0.003))
    earth = recording("footstep_grass_00" + str(i))[: count(0.3)]
    return evenly(mix(0.42, (under, 0, 0), (blade / np.abs(blade).max(), 0, -7), (earth, 0, -5), *step(rng, i, -10)), -23.5)


@variants(["StepHeavy1", "StepHeavy2", "StepHeavy3", "StepHeavy4"])
def heavy(rng, i):
    """His steps: slow, too heavy, and one shoe drags. Nobody else sounds like this."""
    t = clock(0.5)
    thump = sweep(58 + 70 * np.exp(-t * 28)) * fall(0.5, 0.32)
    knock = band(speed(recording(SHOES[i]), 0.62), 60, 1800)
    drag = band(rng.normal(size=count(0.34)), 350, 1700) * curve(0.34, [(0, 0), (0.12, 1), (0.34, 0)], 1.6)
    return carry(room(mix(0.75, (thump, 0, 0), (knock, 0, -1), (drag, 0.13, -19 if i % 2 else -13)), 0.8, -9, rng, 1600), -9)


# ================================================================ doors


@variants(["DoorOpen1", "DoorOpen2"])
def door_open(rng, i):
    """A heavy inside door. Recordings: metalLatch, doorOpen."""
    latch, swing = recording("metalLatch"), speed(recording(f"doorOpen_{i + 1}"), 0.85)
    return room(mix(1.5, (band(latch, 300, 6000), 0, -8), (swing, 0.05, 0)), 0.6, -12, rng, 2500)


@variants(["DoorShut1", "DoorShut2"])
def door_shut(rng, i):
    """The same door falls shut. Recording: doorClose."""
    x = speed(recording(["doorClose_4", "doorClose_2"][i]), 0.86)
    thud = ring(0.4, [(72, 0, 0.25), (150, -7, 0.14)], rng)
    return room(mix(0.9, (x, 0, 0), (thud, 0.03, -5)), 0.7, -10, rng, 2000)


def slide(rng, isOpening):
    s = 0.75
    t = clock(s)
    motor = sweep(np.interp(t, [0, 0.12, 0.5, s], [70, 165, 165, 80])) + 0.5 * sweep(
        2 * np.interp(t, [0, 0.12, 0.5, s], [70, 165, 165, 80])
    )
    air = band(rng.normal(size=len(t)), 500, 3800) * np.interp(t, [0, 0.08, 0.45, s], [0, 1, 0.7, 0])
    roll = band(rng.normal(size=len(t)), 150, 600) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t))
    move = np.interp(t, [0, 0.06, 0.55, 0.68, s], [0, 1, 0.9, 0, 0])
    stop = ring(0.16, [(118, 0, 0.09), (330, -9, 0.05)], rng) + band(rng.normal(size=count(0.16)), 200, 1500) * fall(0.16, 0.05) * 0.3
    x = (motor * 0.12 + air * 0.3 + roll * 0.35) * move
    return room(mix(0.95, (x, 0, 0), (stop, 0.0 if isOpening else 0.6, -9)), 0.35, -14, rng, 3000)


@sound()
def SlideOpen(rng):
    """The glass doors at the front, opening."""
    return slide(rng, True)


@sound()
def SlideShut(rng):
    """The glass doors at the front, closing."""
    return slide(rng, False)


@sound()
def DoorChime(rng):
    """The two notes when somebody comes in. Heard often, so soft and short."""
    return room(mix(1.5, (bell(E5, 0.9), 0, 0), (bell(C5, 1.1), 0.34, 0)), 0.5, -14, rng, 3500)


@sound()
def RearDoor(rng):
    """The rear exit opens by itself: a bar, old hinges, and the night comes in. Recordings: metalPot1, creak2."""
    bar = band(speed(recording("metalPot1"), 0.5), 120, 2200)
    hinge = band(speed(recording("creak2"), 0.42), 150, 2400)
    wind = band(rng.normal(size=count(1.8)), 220, 900) * np.sin(np.pi * clock(1.8) / 1.8) ** 2
    thud = ring(0.6, [(61, 0, 0.4), (133, -8, 0.2)], rng)
    return room(mix(3.0, (bar, 0, -2), (hinge, 0.35, -2), (thud, 2.0, 0), (wind, 1.0, -21)), 1.4, -8, rng, 1800)


@sound()
def Lock(rng):
    """A lock turns, somewhere behind the shop. Recordings: metalLatch, metalClick."""
    turn = band(speed(recording("metalClick"), 0.7), 200, 5000)
    bolt = ring(0.3, [(190, 0, 0.16), (620, -6, 0.07), (1750, -12, 0.04)], rng, 0.0008)
    x = mix(1.1, (turn, 0, -4), (recording("metalLatch"), 0.42, -4), (bolt, 0.44, 0))
    return room(x, 0.9, -8, rng, 2600)


@sound()
def HideIn(rng):
    """Quickly into a hiding place. Recordings: cloth1, handleSmallLeather, doorClose_1."""
    lid = band(speed(recording("doorClose_1"), 0.8), 120, 2500)
    return mix(0.95, (recording("cloth1"), 0, -2), (recording("handleSmallLeather"), 0.22, -8), (lid, 0.42, -5))


@sound()
def HideOut(rng):
    """Out again. Recordings: doorOpen_1, cloth4."""
    lid = band(speed(recording("doorOpen_1"), 1.1), 150, 3500)
    return mix(1.0, (lid, 0, -4), (recording("cloth4"), 0.35, -2))


# ================================================================ work


@sound()
def Scan(rng):
    """The scanner. Short, and rounder than a real one: it is heard a few hundred times in a night."""
    t = clock(0.085)
    x = np.sin(2 * np.pi * 1318.5 * t) + 0.22 * np.sin(2 * np.pi * 2637 * t) + 0.1 * np.sin(2 * np.pi * 3955 * t)
    return x * np.clip(np.minimum(t / 0.004, (0.085 - t) / 0.02), 0, 1)


@sound()
def Till(rng):
    """The cash drawer: a small bell, the drawer, coins. Recordings: metalClick, handleCoins, doorClose_1."""
    spring = band(speed(recording("doorClose_1"), 1.25), 200, 4000)
    coins = band(recording("handleCoins"), 1500, 9000)
    return mix(1.3, (bell(E5 * 2, 0.8, rng), 0, -11), (recording("metalClick"), 0.02, -9), (spring, 0.09, -1), (coins, 0.3, -12))


@sound()
def CardOk(rng):
    """The card is accepted."""
    t = clock(0.09)
    tone = np.sin(2 * np.pi * t * 1046.5) * np.clip(np.minimum(t / 0.004, (0.09 - t) / 0.02), 0, 1)
    second = np.sin(2 * np.pi * t * 1318.5) * np.clip(np.minimum(t / 0.004, (0.09 - t) / 0.02), 0, 1)
    return mix(0.32, (tone, 0, -2), (second, 0.13, 0))


@variants(["PutDown1", "PutDown2", "PutDown3"])
def put_down(rng, i):
    """Something is put on the counter. Recordings: impactTin, bookPlace, impactGeneric."""
    x = [
        mix(0.35, (recording("impactTin_medium_001"), 0, 0), (recording("impactTin_medium_003"), 0.13, -8)),
        mix(0.35, (recording("bookPlace1"), 0, 0), (recording("handleSmallLeather2"), 0.02, -12)),
        mix(0.35, (recording("impactGeneric_light_000"), 0, 0), (recording("impactGlass_light_001"), 0.0, -16)),
    ][i]
    return room(x, 0.25, -15, rng, 3500)


@sound()
def Take(rng):
    """Something is picked up. Recordings: cloth2, handleSmallLeather2."""
    return mix(0.45, (recording("cloth2"), 0, 0), (band(recording("handleSmallLeather2"), 300, 6000), 0.08, -8))


@sound()
def BoxUp(rng):
    """A box of supplies is lifted. Recordings: cloth3, impactPlank, handleSmallLeather."""
    slide_ = band(rng.normal(size=count(0.28)), 300, 2600) * curve(0.28, [(0, 0), (0.05, 1), (0.28, 0)], 1.5)
    return mix(0.6, (slide_, 0, -15), (recording("cloth3"), 0.05, -3), (band(recording("impactPlank_medium_001"), 80, 1500), 0.0, -8))


@sound()
def BoxDown(rng):
    """And put down. Recordings: dropLeather, impactPlank."""
    return mix(0.55, (recording("dropLeather"), 0, 0), (band(recording("impactPlank_medium_004"), 70, 1800), 0.01, -2))


@variants(["Shelf1", "Shelf2", "Shelf3"])
def shelf(rng, i):
    """A row of things goes on a shelf. Recordings: impactGeneric, impactTin, bookPlace."""
    picks = [["impactGeneric_light_001", "impactTin_medium_000", "impactGeneric_light_003"],
             ["bookPlace2", "impactGeneric_light_002", "impactTin_medium_002"],
             ["impactTin_medium_004", "bookPlace3", "impactGeneric_light_004"]][i]
    layers, at = [], 0.0
    for k, name in enumerate(picks + picks[:2]):
        layers.append((speed(recording(name), rng.uniform(0.95, 1.12)), at, -rng.uniform(0, 5)))
        at += rng.uniform(0.09, 0.17)
    return room(mix(0.9, *layers), 0.3, -15, rng, 3000)


@sound()
def Nozzle(rng):
    """The nozzle goes in or out. Recordings: metalLatch, impactMetal_light, metalPot3."""
    return mix(0.7, (band(recording("impactMetal_light_001"), 200, 5000), 0, -2), (recording("metalLatch"), 0.16, -7), (band(speed(recording("metalPot3"), 1.4), 300, 3500), 0.02, -14))


@sound()
def Page(rng):
    """A page in the hand. Recordings: bookFlip1, bookFlip2."""
    return mix(0.95, (band(recording("bookFlip2"), 300, 9000), 0, 0), (band(speed(recording("bookFlip1"), 0.85), 300, 8000), 0.3, -5))


@sound()
def Torch(rng):
    """The switch of a flashlight. Recording: metalClick."""
    push = ring(0.06, [(1450, 0, 0.03), (2900, -6, 0.018), (520, -5, 0.04)], rng, 0.0006)
    return mix(0.24, (push, 0, 0), (push, 0.055, -5), (band(speed(recording("metalClick"), 1.7), 900, 7000), 0.0, -12))


@sound()
def Cloth(rng):
    """A jacket, when somebody gets low or gets up. Recordings: cloth4, handleSmallLeather2."""
    return mix(0.5, (band(speed(recording("cloth4"), 1.15), 250, 7000), 0, 0), (band(recording("handleSmallLeather2"), 300, 5000), 0.12, -12))


@sound()
def Gasp(rng):
    """The player catches their breath. Only air, no voice."""
    s = 0.62
    air = hiss(s, shape([(400, -30), (1200, -5), (2400, 0), (4500, -6), (9500, -24)]), rng)
    lips = hiss(s, shape([(300, -8), (700, 0), (1500, -10), (5000, -30)]), rng)
    x = air * curve(s, [(0, 0), (0.05, 0.55), (0.3, 1), (0.36, 0), (s, 0)]) ** 1.2
    return x + lips * curve(s, [(0, 0), (0.44, 0), (0.48, 0.5), (s, 0)]) * 0.35


@sound()
def Fall(rng):
    """Somebody goes down. Recordings: impactSoft_heavy, cloth1."""
    body = recording("impactSoft_heavy_000")
    knee = ring(0.3, [(88, 0, 0.2), (190, -5, 0.1), (420, -14, 0.05)], rng)
    return carry(room(mix(1.1, (knee, 0, -3), (recording("cloth1"), 0.03, -6), (body, 0.24, 0), (knee, 0.25, -1)), 0.5, -12, rng, 1500), -6)


@sound()
def HelpUp(rng):
    """And is helped up again. Recordings: cloth1, cloth4, footstep01."""
    return mix(1.0, (recording("cloth1"), 0, 0), (recording("cloth4"), 0.38, -3), (recording("footstep01"), 0.62, -7))


# ================================================================ screens


@sound()
def Press(rng):
    """Any button."""
    t = clock(0.06)
    x = np.sin(2 * np.pi * (620 - 2600 * t) * t) * fall(0.06, 0.05) + band(rng.normal(size=len(t)), 1800, 5000) * fall(0.06, 0.012) * 0.3
    return x


@sound()
def Open(rng):
    """A window opens; played lower when it closes."""
    t = clock(0.2)
    air = band(rng.normal(size=len(t)), 700, 3200) * np.sin(np.pi * t / 0.2) ** 2
    return air * 0.4 + sweep(300 + 900 * t) * np.sin(np.pi * t / 0.2) ** 2 * 0.35


@sound()
def Count(rng):
    """One second of a countdown."""
    return ring(0.12, [(880, 0, 0.09), (1760, -14, 0.05)], rng, 0.002)


@sound()
def Good(rng):
    """Good news."""
    return room(mix(0.7, (keys(A4, 0.5, 0.5), 0, 0), (keys(CS5, 0.6, 0.5), 0.09, 0)), 0.4, -16, rng)


@sound()
def Bad(rng):
    """Bad news. Low and short, not a buzzer."""
    return room(mix(0.7, (keys(C4, 0.4, 0.9), 0, 0), (keys(A3, 0.6, 0.9), 0.12, 0)), 0.4, -16, rng, 2500)


@sound()
def Call(rng):
    """A teammate calls out."""
    return mix(0.5, (keys(E5, 0.25, 0.3), 0, 0), (keys(E5, 0.4, 0.3), 0.11, -2))


@sound()
def Start(rng):
    """PLAY: the first three notes of the title, and the station takes a breath."""
    low = ring(1.8, [(A2 / 2, 0, 1.6), (A2, -5, 1.1)], rng, 0.01)
    x = mix(2.4, (keys(E5, 1.6, 0.6), 0, -4, -0.2), (keys(C5, 1.6, 0.6), 0.14, -4, 0.2), (keys(A4, 2.0, 0.6), 0.3, -2, 0), (low, 0.3, -6))
    return room(x, 1.6, -9, rng, 3000, wide=True)


# ================================================================ the night speaks


@sound()
def Warning(rng):
    """Something is about to happen. Two low horns, a half step apart."""
    t = clock(1.7)
    x = 0
    for hertz, late in ((A3, 0), (A3 * 1.0594, 0.28)):
        level = np.interp(t, [0, late, late + 0.12, 0.9, 1.7], [0, 0, 1, 0.7, 0])
        x = x + sum(np.sin(2 * np.pi * hertz * k * t + rng.random() * 6) / k**1.3 for k in range(1, 7)) * level
    low = ring(1.7, [(A2 / 2, 0, 1.2), (A2, -4, 0.9)], rng, 0.02)
    return room(band(mix(1.8, (x, 0, -6), (low, 0, -4)), 50, 2400), 1.3, -9, rng, 2200)


@sound()
def PowerOff(rng):
    """The power fails: a breaker, and everything that hummed runs down."""
    t = clock(2.0)
    down = 120 * np.exp(-t * 1.15)
    x = sum(sweep(down * k) * db(l) for k, l in ((1, 0), (2, -2), (3, -8), (4, -7), (6, -14), (8, -18)))
    x *= np.interp(t, [0, 0.05, 0.6, 2.0], [0.4, 1, 0.6, 0]) ** 1.2
    breaker = ring(0.6, [(66, 0, 0.35), (140, -4, 0.2), (820, -13, 0.05), (2100, -17, 0.03)], rng, 0.0005)
    clack = recording("doorClose_4")
    return room(mix(2.2, (breaker, 0, 2), (clack, 0, -4), (x, 0.03, -9)), 1.6, -8, rng, 1800)


@sound()
def PowerOn(rng):
    """The power is back: a relay, and the hum climbs up again."""
    t = clock(1.7)
    up = 120 * (1 - np.exp(-t * 4.5))
    x = sum(sweep(up * k) * db(l) for k, l in ((1, 0), (2, -3), (3, -9), (4, -8), (6, -16)))
    x *= np.interp(t, [0, 0.35, 0.9, 1.7], [0.1, 1, 0.6, 0])
    relay = ring(0.25, [(180, 0, 0.12), (950, -7, 0.05), (2600, -12, 0.03)], rng, 0.0005)
    chord = mix(1.7, (keys(A3, 1.4, 0.4), 0.3, 0), (keys(E4, 1.3, 0.4), 0.36, -2))
    return room(mix(1.9, (relay, 0, 0), (relay, 0.09, -6), (x, 0.02, -8), (chord, 0, -9)), 0.9, -11, rng, 3000)


@sound()
def LampOff(rng):
    """One row of lamps goes out: a switch in the wall, and the glass ticks as it cools."""
    x = ring(0.35, [(84, 0, 0.2), (190, -5, 0.12), (1240, -12, 0.04)], rng, 0.0006)
    glass = ring(0.2, [(3150, 0, 0.08), (5230, -7, 0.04)], rng)
    return carry(room(mix(0.7, (x, 0, 0), (glass, 0.17, -24), (glass, 0.31, -29)), 1.0, -9, rng, 1800), -8)


@sound()
def Crash(rng):
    """Everything falls off a shelf. Recordings: impactTin, impactPlate, impactGlass, impactGeneric, metalPot."""
    names = [f"impactTin_medium_00{k}" for k in range(5)] + [f"impactPlate_light_00{k}" for k in range(5)]
    names += [f"impactGlass_light_00{k}" for k in range(3)] + [f"impactGeneric_light_00{k}" for k in range(5)]
    layers = [(speed(recording("impactPlate_heavy_004"), 0.8), 0, 0), (recording("impactPlank_medium_000"), 0.02, -2)]
    at = 0.05
    for k in range(24):
        one = speed(recording(names[int(rng.integers(len(names)))]), rng.uniform(0.8, 1.2))
        layers.append((one, at, -3 - 0.55 * k - rng.uniform(0, 5)))
        at += rng.exponential(0.05 + 0.004 * k)
    roll = speed(recording("impactTin_medium_004"), 1.25)
    for k in range(9):  # one can rolls on
        layers.append((roll, at + 0.13 * k - 0.002 * k * k, -19 - 1.3 * k))
    return soft(room(mix(3.0, *layers), 0.9, -10, rng, 2500), 1.2)


@sound()
def Seen(rng):
    """He has noticed you. It rises quickly and stops, so that it frightens without being loud."""
    t = clock(0.55)
    rise = sum(sweep(h * (1 + 0.5 * (t / 0.55) ** 2)) for h in (A3, A3 * 1.0594, E4 * 1.0594, B4)) * (t / 0.55) ** 3
    air = band(rng.normal(size=len(t)), 900, 5000) * (t / 0.55) ** 3
    hit = ring(1.8, [(A2 / 2, 2, 1.2), (A2 * 1.0594, -3, 0.9), (A3 * 1.4142, -9, 0.8), (E4 * 1.0594, -12, 0.7), (B4, -17, 0.5)], rng, 0.002)
    return room(mix(2.4, (rise, 0, -10), (air, 0, -10), (hit, 0.55, 0)), 1.8, -8, rng, 2600)


@sound()
def Caught(rng):
    """He has you: a blow, the world drops away, and it rings in your ears."""
    t = clock(2.6)
    drop = sweep(34 + 90 * np.exp(-t * 3.2)) * fall(2.6, 2.2, 0.004)
    blow = band(rng.normal(size=count(0.3)), 90, 1500) * fall(0.3, 0.12, 0.001)
    ears = (np.sin(2 * np.pi * 2093 * t) + 0.6 * np.sin(2 * np.pi * 2099 * t)) * np.interp(t, [0, 0.4, 0.9, 2.6], [0, 0, 1, 0])
    rub = sum(np.sin(2 * np.pi * h * t + rng.random() * 6) for h in (A2, A2 * 1.0594, E3 * 1.0594)) * np.interp(t, [0, 0.03, 2.6], [0, 1, 0]) ** 2
    return carry(room(mix(3.0, (blow, 0, 0), (drop, 0, 1), (rub, 0, -13), (ears, 0, -31)), 2.0, -8, rng, 1500), -7)


@sound()
def Heartbeat(rng):
    """Your own heart, once. The game decides how fast it beats."""

    def beat(hertz, size):
        t = clock(size)
        x = sweep(hertz * (0.55 + 0.9 * np.exp(-t * 30))) * fall(size, size * 0.8, 0.006)
        x += 0.35 * sweep(2.6 * hertz * (0.6 + 0.8 * np.exp(-t * 30))) * fall(size, size * 0.4, 0.006)
        # A phone cannot play the beat itself. It plays this: the thud of it, much higher.
        return x + 0.3 * sweep(5.5 * hertz * (0.7 + 0.5 * np.exp(-t * 40))) * fall(size, size * 0.3, 0.004)

    return carry(mix(0.5, (beat(72, 0.24), 0, 0), (beat(86, 0.2), 0.19, -4)), -7)


@sound()
def Right(rng):
    """You were right about a customer: two of the four notes, upwards."""
    return room(mix(1.3, (bell(A4, 1.0), 0, -1), (bell(E5, 1.2), 0.16, 0), (keys(A3, 1.0, 0.4), 0.0, -9)), 0.8, -13, rng, 3500)


@sound()
def Wrong(rng):
    """You were wrong: the same two notes, down, and out of tune."""
    return carry(room(mix(1.4, (bell(E4, 0.9, None, 6), 0, -1), (bell(A3 * 0.985, 1.3, None, 6), 0.2, 0), (keys(A3 * 1.0594, 1.0, 0.8), 0.2, -11)), 0.9, -12, rng, 2000), -8)


@sound()
def Hour(rng):
    """A clock strikes once for every hour."""
    x = ring(3.2, [(C4, 0, 3.0), (C4 * 2.01, -8, 1.8), (C4 * 2.98, -14, 1.0), (C4 * 4.12, -20, 0.6), (C4 / 2, -9, 2.6)], rng, 0.004)
    return room(x, 1.8, -10, rng, 2200)


@sound()
def NightBegins(rng):
    """The name of the night appears."""
    t = clock(3.6)
    low = sweep(41 + 26 * np.exp(-t * 5)) * fall(3.6, 2.8, 0.01)
    x = mix(4.0, (low, 0, 0), (ring(3.4, [(E4, 0, 3.0), (E4 * 2.76, -18, 0.8), (A3, -4, 3.0), (C4, -7, 2.6)], rng, 0.01), 0.05, -6))
    return room(x, 2.6, -6, rng, 2600, wide=True)


@sound()
def Survived(rng):
    """Six o'clock: the four notes of the title at last end in a major chord."""
    layers = [(keys(h, 3.2, 0.6), at, -3, side) for h, at, side in ((E5, 0, 0.2), (CS5, 0.3, -0.2), (B4, 0.6, 0.1), (A4, 0.95, 0))]
    layers += [(pad(h, 5.0, rng, 5), 0.5, -13 - 2 * i, (-1) ** i * 0.6) for i, h in enumerate((A2, E3, A3, CS4, E4, B4))]
    return room(mix(6.0, *layers), 2.8, -7, rng, 3500, wide=True)


@sound()
def Failed(rng):
    """The night is lost: the four notes sink."""
    t = clock(4.5)
    low = sweep(A2 / 2 * (1 - 0.1 * t / 4.5)) + 0.6 * sweep(A2 * (1 - 0.1 * t / 4.5)) + 0.35 * sweep(A2 * 1.0594 * 2 * (1 - 0.1 * t / 4.5))
    low *= np.interp(t, [0, 0.8, 2, 4.5], [0, 1, 0.8, 0])
    layers = [(keys(h, 2.6, 0.9), at, -4, 0) for h, at in ((E4, 0, ), (C4, 0.45), (B3, 0.9), (GS3, 1.45))]
    return room(mix(5.0, (low, 0.2, -6, 0), *layers), 2.6, -7, rng, 1800, wide=True)


@sound()
def Reward(rng):
    """A new level, or an achievement."""
    return room(mix(1.7, *[(bell(h, 1.1), 0.095 * i, -2 - i * 0.5) for i, h in enumerate((A4, CS5, E5, A5))]), 1.0, -11, rng, 4000)


@sound()
def Buy(rng):
    """An upgrade is bought. Recordings: handleCoins2, metalClick."""
    return mix(0.9, (band(recording("handleCoins2"), 1200, 9000), 0, -7), (keys(E4, 0.6, 0.5), 0.12, -2), (keys(A4, 0.7, 0.5), 0.2, -2))


@sound()
def CameraCut(rng):
    """Another security camera."""
    noise = band(rng.normal(size=count(0.13)), 900, 5200) * curve(0.13, [(0, 0), (0.01, 1), (0.13, 0)], 1.4)
    return mix(0.25, (ring(0.1, [(240, 0, 0.05), (1500, -9, 0.02)], rng, 0.0008), 0, 0), (noise, 0.02, -8))


@sound()
def CameraLost(rng):
    """The cameras lose their picture."""
    t = clock(0.8)
    x = band(rng.normal(size=len(t)), 600, 4500) * (np.sin(2 * np.pi * (24 - 14 * t) * t) > -0.2) * np.interp(t, [0, 0.02, 0.8], [0, 1, 0])
    return x * 0.5 + sweep(620 * np.exp(-t * 2.4)) * np.interp(t, [0, 0.03, 0.8], [0, 1, 0]) * 0.6


# ================================================================ the weather and the quiet scares, in one file


@sound(loop=True)
def Rain(rng):
    """Rain on an empty road: near drops in a wide, even rush."""
    s = 16
    swell = wander(s, 3, rng, 0.8, 1)
    rush = hiss(s, shape([(180, -34), (600, -13), (1500, -5), (3800, 0), (7000, -5), (12000, -20)]), rng) * swell
    low = hiss(s, shape([(80, -26), (220, -4), (420, 0), (900, -14), (2500, -44)]), rng)
    near = grains(s, 2600, 1300, 7500, rng, loop=True, length=(0.0012, 0.005))
    near /= np.sqrt(np.mean(near**2))
    return rush * 0.6 + low * 0.35 + near * 0.32 * np.sqrt(np.mean(rush**2))


@sound(loop=True)
def RainRoof(rng):
    """Rain on the tin over the shop: dull, close, and never quite even."""
    s = 12
    drum = grains(s, 5200, 170, 1500, rng, loop=True, length=(0.003, 0.012))
    drum /= np.sqrt(np.mean(drum**2))
    layers = []
    for _ in range(70):  # a heavier drop here and there makes the sheet ring
        hertz = rng.uniform(380, 900)
        drop = ring(0.12, [(hertz, 0, 0.05), (hertz * 1.9, -8, 0.03)], rng)
        layers.append((drop, rng.random() * s, rng.uniform(-14, 0)))
    ringing = mix(s, *layers, loop=True)
    bed = hiss(s, shape([(70, -20), (180, -2), (420, 0), (1100, -13), (4000, -40)]), rng)
    bed /= np.sqrt(np.mean(bed**2))
    return (drum * 0.7 + bed * 0.55) * wander(s, 4, rng, 0.72, 1) + ringing * 0.8


@sound(loop=True)
def RainGlass(rng):
    """Drops against a window pane."""
    s = 8
    layers = []
    for _ in range(150):
        hertz = rng.uniform(1700, 3600)
        tap = ring(0.05, [(hertz, 0, 0.012), (hertz * 0.41, -5, 0.02), (hertz * 1.7, -9, 0.008)], rng, 0.0004)
        layers.append((tap, rng.random() * s, -rng.exponential(6)))
    soft_ = grains(s, 900, 1200, 6000, rng, loop=True)
    return mix(s, *layers, loop=True) + soft_ * 0.16 / np.sqrt(np.mean(soft_**2)) * 0.2


@sound(loop=True)
def Drips(rng):
    """The rain is over, and everything still drips."""
    s = 14
    layers = []
    for k, every in enumerate((1.4, 2.0, 2.8, 3.5)):  # four gutters, each with a beat of its own
        base = rng.uniform(850, 1900)
        for n in range(int(round(s / every))):
            t = clock(0.09)
            pitch = base * (1 + 0.9 * t / 0.09) * rng.uniform(0.96, 1.04)
            plink = sweep(pitch) * np.minimum(t / 0.0015, 1) * np.exp(-t / 0.016)
            splat = band(rng.normal(size=len(t)), 900, 5200) * np.exp(-t / 0.006) * 0.3
            at = (n * every + rng.uniform(-0.12, 0.12)) % s
            layers.append((plink + splat, at, -3 * k - rng.uniform(0, 6)))
    return room(mix(s, *layers, loop=True), 0.5, -13, rng, 3500, loop=True)


@sound(loop=True)
def WindTrees(rng):
    """Wind in the pines behind the road: a rush that comes and goes, without a tone."""
    s = 20
    swell = wander(s, 4, rng, 0.12, 1)
    needles = hiss(s, shape([(300, -30), (900, -7), (2200, 0), (4200, -5), (9000, -24)]), rng) * swell**1.6
    body = hiss(s, shape([(60, -20), (160, -2), (380, 0), (900, -12), (2600, -40)]), rng) * swell
    return needles * 0.5 + body * 0.8


@sound(tail=1.5)
def Highway(rng):
    """One car on the new highway, far behind the trees."""
    s = 13
    comes = curve(s, [(0, 0), (2.5, 0.16), (5.5, 0.75), (6.6, 1), (8, 0.62), (10.5, 0.15), (13, 0)], 1.3)
    tyres = hiss(s, shape([(90, -22), (260, -2), (520, 0), (1100, -9), (3000, -32)]), rng)
    motor = hiss(s, shape([(35, -20), (62, 0), (110, -3), (210, -16), (500, -46)]), rng)
    t = clock(s)
    hertz = 92 - 7 * np.tanh((t - 6.6) / 1.2)  # lower once it is past
    x = (tyres * 0.6 + motor * 0.8) / np.sqrt(np.mean(tyres**2)) + 0.25 * sweep(hertz) + 0.12 * sweep(hertz * 2.01)
    return room(x * comes, 1.4, -8, rng, 900)


@variants(["Thunder1", "Thunder2"], tail=2)
def thunder(rng, i):
    """Thunder far away. It only rolls: no crack, and nobody ever sees a flash."""
    s = (8.0, 6.5)[i]
    x = np.zeros(count(s))
    at = 0.15
    while at < s * 0.62:
        length = rng.uniform(1.2, 2.6)
        roll = band(rng.normal(size=count(length)), 24, rng.uniform(110, 240), 3)
        n = min(len(roll), len(x) - count(at))
        shape_ = np.sin(np.pi * np.linspace(0, 1, len(roll)) ** 0.55) ** 1.4
        x[count(at) : count(at) + n] += (roll * shape_)[:n] * rng.uniform(0.35, 1) * np.exp(-at / 3.2)
        at += rng.uniform(0.3, 0.8)
    x *= np.minimum(1, (s - clock(s)) / 2.5)
    return carry(room(x, 2.6, -5, rng, 600), -13)


@variants(["Groan1", "Groan2"])
def groan(rng, i):
    """The building gives a little, high up in its frame. Recordings: creak1, creak2."""
    s = 3.4
    wood = band(speed(recording(("creak2", "creak1")[i]), (0.3, 0.26)[i]), 60, 1300)
    t = clock(s)
    frame = sweep((78, 69)[i] * (1 - 0.1 * t / s)) * np.sin(np.pi * np.clip(t / s, 0, 1)) ** 2
    return carry(room(mix(s, (wood, 0.1, 0), (frame * 0.4, 0, -10)), 1.1, -6, rng, 1100), -14)


@variants(["Clang1", "Clang2"])
def clang(rng, i):
    """A piece of metal, somewhere out there. Recordings: impactMetal_heavy, impactPlate_heavy."""
    hits = ((0, 0), (0.34, -9), (0.52, -15)) if i == 0 else ((0, -4), (0.19, 0))
    layers = []
    for at, level in hits:
        hit = band(speed(recording(("impactMetal_heavy_001", "impactPlate_heavy_002")[i]), 0.72), 120, 3600)
        base = (331, 254)[i]
        tone = ring(1.6, [(base, 0, 1.1), (base * 2.41, -5, 0.8), (base * 4.13, -13, 0.4)], rng)
        layers += [(hit, at, level), (tone, at, level - 13)]
    return room(mix(2.2, *layers), 1.8, -7, rng, 1900, early=0.05)


@variants(["Knock1", "Knock2"])
def knock(rng, i):
    """Somebody knocks, without any hurry. Recordings: impactWood_heavy, impactSoft_heavy."""
    layers = []
    for k, at in enumerate(((0, 0.62), (0, 0.5, 1.02))[i]):
        hand = band(speed(recording("impactWood_heavy_00" + "013"[k]), 0.8), 90, 1500)
        weight = band(speed(recording("impactSoft_heavy_00" + "012"[k]), 0.9), 60, 500)
        layers += [(hand, at, -1.5 * k), (weight, at, -6 - 1.5 * k)]
    return room(mix(1.9, *layers), 0.8, -8, rng, 1300)


@sound()
def Rattle(rng):
    """Something shakes a wire fence, and lets go. Recordings: impactMetal_light, impactTin_medium."""
    layers = []
    for start, many, level in ((0, 15, 0), (0.95, 8, -7)):
        at = start
        for k in range(many):
            name = ("impactMetal_light_00" + "013"[k % 3]) if k % 2 else f"impactTin_medium_00{k % 5}"
            one = band(speed(recording(name), rng.uniform(0.85, 1.35)), 700, 6500)
            layers.append((one, at, level - 0.9 * k - rng.uniform(0, 5)))
            at += rng.uniform(0.028, 0.06) + 0.003 * k
    return room(mix(2.4, *layers), 1.0, -10, rng, 3200, early=0.04)


@sound()
def Ajar(rng):
    """A door that nobody touched. Recordings: metalLatch, creak3."""
    latch = band(speed(recording("metalLatch"), 0.85), 300, 5000)
    hinge = band(speed(recording("creak3"), 0.5), 240, 2600)
    return room(mix(2.3, (latch, 0, -11), (hinge, 0.22, 0)), 0.7, -9, rng, 2200)


@sound()
def Dying(rng):
    """An old street lamp gives up: its hum sinks, spits twice, and is gone."""
    s = 1.9
    t = clock(s)
    pitch = 120 * (1 - 0.3 * (t / s) ** 2)
    x = sum(db(level) * sweep(pitch * k) for k, level in ((1, -8), (2, 0), (3, -7), (4, -6), (6, -12), (9, -18)))
    x = x * np.interp(t, [0, 0.05, 0.7, 1.35, 1.5, 1.9], [0, 0.6, 0.7, 0.35, 0, 0])
    spit = grains(0.22, 50, 1800, 8000, rng)
    spit = spit / np.abs(spit).max()
    click = ring(0.12, [(1150, 0, 0.05), (2700, -5, 0.03), (430, -4, 0.06)], rng)
    return room(mix(s, (x * 0.4, 0, 0), (spit, 0.62, -9), (spit[::-1], 1.18, -11), (click, 1.46, -5)), 0.5, -14, rng, 2600)


@sound(loop=True)
def DialTone(rng):
    """A payphone off the hook: 350 and 440 hertz together, through an old line."""
    s = 3
    t = clock(s)
    x = np.sin(2 * np.pi * 350 * t) + np.sin(2 * np.pi * 440 * t) * 0.9
    x = np.tanh(x * 0.8) * wander(s, 5, rng, 0.94, 1)
    return x * 0.4 + hiss(s, shape([(300, -12), (1200, 0), (3000, -6), (3600, -40)]), rng) * 0.02


# ---------------------------------------------------------------- the three ghosts. See docs/CAST.md


@sound(loop=True)
def GhostHum(rng):
    """The Late Checkout: 58 hertz, like a fridge in an empty room. Small speakers only play what is above it."""
    s = 6
    t = clock(s)
    x = sum(db(level) * np.sin(2 * np.pi * 58 * k * t + k) for k, level in ((1, 0), (2, -5), (3, -9), (4, -15), (6, -21)))
    beat = 0.72 + 0.28 * np.sin(2 * np.pi * t / 3)
    return x * beat * 0.5 + hiss(s, shape([(80, -10), (180, 0), (420, -12), (1500, -40)]), rng) * 0.05


@variants(["CoatDrag1", "CoatDrag2"])
def coat_drag(rng, i):
    """Wet wool over asphalt, one step long."""
    s = 1.3
    t = clock(s)
    pull = np.interp(t, [0, 0.16, 0.5, 0.86, 1.3], [0, 1, 0.55, 0.8, 0]) ** 1.3
    wool = hiss(s, shape([(120, -14), (320, -2), (700, 0), (1600, -8), (4200, -26)]), rng) * pull * wander(s, 14, rng, 0.45, 1)
    grit = hiss(s, shape([(1200, -20), (2600, 0), (5200, -8), (9000, -30)]), rng) * pull**2 * wander(s, 30, rng, 0, 1) ** 2
    drip = np.zeros(len(t))
    for at in rng.uniform(0.3, 1.1, 3 + i):
        d = clock(0.07)
        one = sweep(rng.uniform(700, 1200) * (1 + 0.7 * d / 0.07)) * np.exp(-d / 0.014)
        k = count(at)
        drip[k : k + len(one)] += one[: len(drip) - k] * rng.uniform(0.2, 0.5)
    return room(wool / np.abs(wool).max() + 0.16 * grit / np.abs(grit).max() + 0.12 * drip, 0.6, -14, rng, 2200)


@sound()
def CaseLatch(rng):
    """The latch of a sample case: open, and shut again. Recording: metalLatch."""
    click = band(speed(recording("metalLatch"), 1.25), 500, 7000)
    tone = ring(0.3, [(2140, 0, 0.12), (3380, -5, 0.08), (930, -8, 0.1)], rng)
    return room(mix(1.1, (click, 0, 0), (tone, 0.004, -17), (click, 0.46, -5), (tone, 0.463, -20)), 0.9, -10, rng, 3000)


@sound()
def CoatHiss(rng):
    """The Late Checkout in the light: his coat stirs, low and without wind."""
    s = 2.1
    t = clock(s)
    swell = np.interp(t, [0, 0.5, 1.3, 2.1], [0, 0.7, 1, 0]) ** 1.5
    low = hiss(s, shape([(90, -12), (240, 0), (520, -6), (1100, -20)]), rng) * swell
    high = hiss(s, shape([(1500, -20), (3200, 0), (6200, -5), (11000, -30)]), rng) * swell**2 * wander(s, 9, rng, 0.3, 1)
    return room(low / np.abs(low).max() * 0.7 + high / np.abs(high).max() * 0.35, 0.7, -12, rng, 2600)


@variants(["BareStep1", "BareStep2", "BareStep3"])
def bare_step(rng, i):
    """A wet bare foot, put down flat. Recording: impactSoft_heavy."""
    weight = band(speed(recording(f"impactSoft_heavy_00{i}"), 0.95), 70, 700)
    t = clock(0.16)
    slap = band(rng.normal(size=len(t)), 700, 4600) * np.minimum(t / 0.0012, 1) * np.exp(-t / (0.016 + 0.004 * i))
    peel = band(rng.normal(size=len(t)), 1500, 6500) * np.exp(-(((t - 0.09) / 0.02) ** 2)) * 0.22
    return room(mix(0.5, (weight, 0, -5), ((slap + peel) / np.abs(slap).max(), 0.003, 0)), 0.45, -13, rng, 2600)


@sound()
def NearBreath(rng):
    """The Vacancy breathes out, dry, close to an ear. No voice in it."""
    s = 1.9
    t = clock(s)
    swell = np.interp(t, [0, 0.12, 0.45, 1.2, 1.9], [0, 0.75, 1, 0.45, 0]) ** 1.4
    mouth = hiss(s, shape([(250, -22), (600, -7), (1150, 0), (1900, -7), (2700, -2), (4200, -14), (8000, -24), (13000, -44)]), rng)
    dry = 0.75 + 0.25 * np.clip(wander(s, 26, rng, -0.5, 1.4), 0, 1)
    return mouth * swell * dry


@variants(["Bedspring1", "Bedspring2"])
def bedspring(rng, i):
    """Somebody sits up in a bed nobody has slept in. Recordings: creak1, creak3."""
    s = 1.7
    frame = band(speed(recording(("creak1", "creak3")[i]), (0.72, 0.8)[i]), 200, 2400)
    layers = [(frame, 0, -4)]
    for k, at in enumerate((0.05, 0.31, 0.44, 0.9)[: 3 + i]):
        t = clock(0.55)
        base = rng.uniform(560, 900)
        wobble = base * (1 + 0.05 * np.sin(2 * np.pi * rng.uniform(7, 11) * t) * np.exp(-t / 0.2))
        coil = sum(db(level) * sweep(wobble * r) for r, level in ((1, 0), (2.32, -7), (3.87, -13))) * np.exp(-t / 0.13) * np.minimum(t / 0.006, 1)
        layers.append((coil, at, -9 - 2 * k))
    return room(mix(s, *layers), 0.5, -9, rng, 1500)


@variants(["WrenchTap1", "WrenchTap2"])
def wrench_tap(rng, i):
    """Bay Three at work: twice on a pipe, not hard. Recording: impactMetal_light."""
    hit = band(speed(recording(f"impactMetal_light_00{i}"), 1.1), 300, 6000)
    base = (873, 861)[i]
    tone = ring(0.9, [(base, 0, 0.5), (base * 2.32, -6, 0.32), (base * 4.25, -13, 0.18)], rng)
    return room(mix(1.2, (hit, 0, 0), (tone, 0.002, -9), (hit, 0.27, -6), (tone, 0.272, -14)), 1.2, -9, rng, 2600, early=0.03)


@sound()
def Wheeze(rng):
    """Bay Three breathes: in, too short, and out, through something that rattles."""
    s = 2.6
    t = clock(s)
    into = np.interp(t, [0, 0.1, 0.55, 0.75], [0, 0.7, 1, 0], right=0)
    out = np.interp(t, [0.95, 1.1, 1.6, 2.6], [0, 1, 0.6, 0], left=0)
    air = hiss(s, shape([(180, -18), (420, -3), (800, 0), (1500, -8), (3000, -14), (6500, -34)]), rng)
    thin = sweep(612 + 34 * np.sin(2 * np.pi * 1.7 * t)) + 0.5 * sweep(1010 + 40 * np.sin(2 * np.pi * 2.3 * t))
    rattle = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * (24 - 3 * t) * t))
    x = air / np.abs(air).max() * (0.7 * into + out * rattle) + 0.035 * thin * (into**2 + 0.8 * out**2) * wander(s, 12, rng, 0.2, 1)
    return room(x, 0.7, -14, rng, 1900)


@sound()
def Hydraulic(rng):
    """A lift in a closed bay lets its air go."""
    s = 2.2
    t = clock(s)
    burst = np.minimum(t / 0.02, 1) * np.exp(-t / 0.55)
    air = hiss(s, shape([(300, -26), (1100, -8), (2800, 0), (5600, -4), (10000, -20)]), rng) * burst
    sink = sweep(96 - 26 * t / s) * np.exp(-t / 0.8) * np.minimum(t / 0.1, 1)
    knock_ = band(speed(recording("impactMetal_heavy_001"), 0.6), 60, 900)
    return room(mix(s, (air / np.abs(air).max(), 0, 0), (sink * 0.4, 0, -6), (knock_, 1.35, -14)), 1.3, -8, rng, 2400)


@sound()
def GhostGone(rng):
    """Fog closes where somebody stood. Air that comes back, and nothing after it."""
    s = 2.4
    t = clock(s)
    draw = np.interp(t, [0, 0.42, 0.5, 2.4], [0, 1, 0.5, 0]) ** 1.7
    air = hiss(s, shape([(70, -10), (190, 0), (480, -4), (1300, -15), (4000, -32)]), rng) * draw
    low = sweep(88 - 22 * np.clip(t / 0.6, 0, 1)) * np.interp(t, [0, 0.4, 1.4, 2.4], [0, 1, 0.3, 0]) ** 2
    return room(air / np.abs(air).max() + 0.35 * low, 1.2, -9, rng, 1300)


# New ones go at the end, so that the others stay at the seconds they are at: somebody may have uploaded the file.
# ---------------------------------------------------------------- the three creatures. See docs/CAST.md


def brass_key(rng, seconds=0.45):
    """One key against another: short, bright, and never quite in tune."""
    base = rng.uniform(2300, 4300)
    partials = [(base * r, level + rng.uniform(-2, 2), decay * rng.uniform(0.7, 1.2)) for r, level, decay in ((1, 0, 0.3), (1.51, -3, 0.24), (2.37, -7, 0.16), (3.1, -13, 0.1))]
    return ring(seconds, partials, rng, 0.0006)


def jingle(rng, seconds, shakes, each):
    """A ring of keys that swings: a few hits close together for every shake."""
    layers = []
    for at, level in shakes:
        for _ in range(each):
            layers.append((brass_key(rng), at + abs(rng.normal(0, 0.055)), level - rng.uniform(0, 11)))
    return mix(seconds, *layers)


@variants(["KeysJingle1", "KeysJingle2", "KeysJingle3"])
def keys_jingle(rng, i):
    """The Keykeeper takes a step, and every key he has swings. Recording: handleCoins."""
    ringing = jingle(rng, 0.9, [(0.02, 0), (0.24 + 0.03 * i, -8)], 7)
    body = band(speed(recording(("handleCoins", "handleCoins2", "handleCoins")[i]), 0.86 + 0.06 * i), 900, 8000)[: count(0.5)]
    return room(mix(0.95, (ringing / np.abs(ringing).max(), 0, 0), (body, 0.01, -9)), 0.6, -13, rng, 5200)


@sound()
def KeyRing(rng):
    """The same keys from far away, over at the motel: three shakes and a stop."""
    ringing = jingle(rng, 2.6, [(0.05, -3), (0.62, 0), (1.18, -1), (1.32, -9)], 8)
    return room(band(ringing / np.abs(ringing).max(), 700, 5200), 2.2, -5, rng, 3200, early=0.04)


@variants(["LockTry1", "LockTry2"], tail=0.05)
def lock_try(rng, i):
    """A key that does not fit is pushed in, turned, pulled out, and the handle is tried. Recordings: metalClick, metalLatch."""
    s = 1.8
    scrape = grains(0.42, 60, 1400, 7000, rng, when=lambda: rng.beta(2, 2))
    click = band(speed(recording("metalClick"), 0.8 + 0.12 * i), 300, 6500)
    latch = band(speed(recording("metalLatch"), 0.72 + 0.08 * i), 200, 5000)
    wood = band(speed(recording(f"impactWood_light_00{i}"), 0.62), 90, 1200)
    loose = jingle(rng, 0.8, [(0.05, 0)], 5)
    return room(
        mix(
            s,
            (scrape / np.abs(scrape).max(), 0, -10),
            (click, 0.36, -5),
            (loose / np.abs(loose).max(), 0.4, -13),
            (click, 0.66 + 0.05 * i, -8),
            (latch, 0.98, -2),
            (wood, 1.0, -4),
            (latch, 1.2 + 0.04 * i, -6),
            (wood, 1.22 + 0.04 * i, -8),
        ),
        0.6,
        -12,
        rng,
        3600,
    )


@variants(["LegDrag1", "LegDrag2"])
def leg_drag(rng, i):
    """The Keykeeper's bad leg: vinyl and a shoe that is not lifted. Recording: dropLeather."""
    s = 0.9
    t = clock(s)
    pull = np.interp(t, [0, 0.07, 0.42, 0.62, 0.9], [0, 1, 0.7, 0.25, 0]) ** 1.2
    sole = hiss(s, shape([(140, -12), (380, 0), (900, -3), (2400, -11), (6000, -26)]), rng) * pull * wander(s, 16, rng, 0.35, 1)
    squeak = sweep(410 + 60 * np.sin(2 * np.pi * (3.1 + i) * t) + 90 * t) * pull**3 * wander(s, 20, rng, 0, 1) ** 2
    weight = band(speed(recording("dropLeather"), 0.7 + 0.08 * i), 60, 900)
    return room(mix(1.0, (sole / np.abs(sole).max(), 0, 0), (squeak, 0, -21), (weight, 0.5, -7)), 0.45, -14, rng, 2200)


@sound(loop=True)
def CopperHum(rng):
    """The Meter-Watcher: old mains in a pipe, 60 hertz and what is above it, and a thin note of glass over it."""
    s = 5
    t = clock(s)
    x = sum(db(level) * np.sin(2 * np.pi * 60 * k * t + k * k) for k, level in ((1, -6), (2, 0), (3, -7), (4, -4), (6, -10), (8, -16), (10, -21)))
    beat = 0.62 - 0.38 * np.cos(2 * np.pi * 2 * t / s)  # lowest where the loop joins: Ogg leaves a small tick there
    glass = (np.sin(2 * np.pi * 1875 * t) + 0.6 * np.sin(2 * np.pi * 1877 * t)) * wander(s, 4, rng, 0.1, 1) ** 2
    buzz = band(np.tile(np.tanh(3 * x), 3), 900, 3600)[count(s) : 2 * count(s)]
    air = hiss(s, shape([(900, -30), (2500, -6), (5000, 0), (9000, -14)]), rng)
    return (x * 0.4 + 0.05 * buzz + 0.018 * glass) * beat + 0.012 * air


@variants(["GlassTick1", "GlassTick2", "GlassTick3"])
def glass_tick(rng, i):
    """Its head goes one step further: a cracked lens in its ring. Recording: impactGlass_light."""
    chip = band(speed(recording(f"impactGlass_light_00{i}"), 1.35 - 0.1 * i), 1500, 9000)[: count(0.16)]
    tone = ring(0.4, [(3120 + 170 * i, 0, 0.16), (5210, -7, 0.09), (1410, -10, 0.12)], rng, 0.0008)
    click = band(rng.normal(size=count(0.012)), 700, 5000) * np.linspace(1, 0, count(0.012)) ** 2
    return room(mix(0.45, (fade(chip, 0.05), 0.002, -6), (tone, 0, -8), (click / np.abs(click).max(), 0, -3)), 0.5, -14, rng, 4200)


@sound()
def MeterTick(rng):
    """One turn of the wheel in the meter, while it is being read. Recording: metalClick."""
    click = band(speed(recording("metalClick"), 1.5), 600, 5500)[: count(0.1)]
    wheel = ring(0.3, [(980, 0, 0.09), (2260, -6, 0.06), (412, -5, 0.13)], rng)
    return room(mix(0.4, (fade(click, 0.04), 0, 0), (wheel, 0.001, -9)), 0.5, -11, rng, 2400)


@sound()
def PhoneRing(rng):
    """The payphone of the motel: a hammer between two small bells, twenty times a second, for two seconds."""
    s = 3.6
    gongs = []
    for base in (1240, 1555):
        gongs.append(ring(0.9, [(base, 0, 0.55), (base * 2.74, -5, 0.3), (base * 5.2, -13, 0.12), (base * 0.5, -16, 0.4)], rng, 0.0006))
    layers = []
    for k in range(40):
        layers.append((gongs[k % 2], k * 0.05 + rng.uniform(-0.002, 0.002), -rng.uniform(0, 2.5)))
    x = mix(s, *layers)
    case = band(np.tanh(2 * x / np.abs(x).max()), 250, 900) * 0.5
    return room(band(x / np.abs(x).max(), 500, 7000) + case, 1.3, -9, rng, 3400, early=0.03)


@sound(loop=True)
def PhoneLine(rng):
    """The Payphone Carrier: the tone of a line nobody has hung up, through wet cloth. It breaks off, and comes back."""
    s = 8
    t = clock(s)
    tone = np.sin(2 * np.pi * 350 * t) + 0.9 * np.sin(2 * np.pi * 440 * t)
    holds = np.interp(t, [0, 1.9, 1.96, 2.5, 2.56, 4.4, 4.43, 4.62, 4.66, 6.7, 6.76, 7.6, 7.66, 8], [1, 1, 0.08, 0.08, 1, 1, 0, 0, 0.9, 0.9, 0.05, 0.05, 1, 1])
    bend = 1 - 0.12 * wander(s, 7, rng, 0, 1)
    crackle = grains(s, 90, 500, 2600, rng, loop=True)
    line = hiss(s, shape([(300, -14), (900, 0), (2200, -7), (3400, -34)]), rng)
    x = np.tanh(tone * 0.8) * holds * bend * 0.42 + line * 0.05 * (1.5 - holds) + 0.13 * crackle / np.abs(crackle).max() * (1.3 - holds)
    x = color(x, shape([(150, -10), (350, 0), (600, -1), (1200, -9), (2600, -20), (5000, -44)]))
    return np.roll(x, -count(7.2))  # so that the loop joins while the line is broken off


@variants(["PhoneStatic1", "PhoneStatic2"])
def phone_static(rng, i):
    """The line breaks up, as if somebody were just about to speak. Nobody ever does."""
    s = 1.7 + 0.4 * i
    t = clock(s)
    gate = (wander(s, 22, rng, -0.6, 1) > 0.1).astype(float)
    gate = np.convolve(gate, np.ones(200) / 200, "same") * np.interp(t, [0, 0.05, s - 0.35, s], [0, 1, 0.8, 0])
    air = hiss(s, shape([(300, -18), (700, -2), (1500, 0), (2900, -4), (3500, -36)]), rng)
    # Where a voice would have its two strongest tones, without a word in it.
    mouth = hiss(s, lambda f: np.exp(-(((f - 520) / 90) ** 2)) + 0.7 * np.exp(-(((f - 1350 - 180 * i) / 140) ** 2)), rng) * wander(s, 9, rng, 0, 1) ** 2
    crackle = grains(s, 70, 700, 3400, rng)
    return band((0.55 * air + 0.8 * mouth) * gate + 0.6 * crackle / np.abs(crackle).max(), 280, 3300)


@variants(["KnuckleDrag1", "KnuckleDrag2", "KnuckleDrag3"])
def knuckle_drag(rng, i):
    """He puts down a hand and pulls the rest after it: wet cloth, a coiled cord, tin. Recording: impactTin_medium."""
    s = 0.85
    t = clock(s)
    pull = np.interp(t, [0, 0.05, 0.2, 0.55, 0.85], [0, 0.5, 1, 0.6, 0]) ** 1.3
    cloth = hiss(s, shape([(110, -10), (300, 0), (800, -4), (2000, -14), (5200, -30)]), rng) * pull * wander(s, 13, rng, 0.4, 1)
    cord = grains(s, 26, 1500, 6000, rng, when=lambda: rng.beta(2, 3))
    hand = band(speed(recording(f"impactSoft_heavy_00{i}"), 1.05), 80, 900)
    tin = band(speed(recording(f"impactTin_medium_00{i}"), 0.7), 160, 2400)
    return room(
        mix(1.0, (hand, 0, -3), (cloth / np.abs(cloth).max(), 0.03, -3), (cord / np.abs(cord).max(), 0.05, -17), (tin, 0.3 + 0.06 * i, -19)), 0.5, -14, rng, 2400
    )


@sound(loop=True)
def Engine(rng):
    """The car of a customer, running. Unlike CarIdle it also has what small speakers can play: the rattle of the
    valves, the bark of an old exhaust, a belt."""
    s = 8
    low = engine(s, 26, rng, 4, 0.16)
    bark = engine(s, 26, rng, 4, 0.22, ((210, 0, 0.05), (390, -1, 0.04), (640, -3, 0.028), (980, -7, 0.018)))
    bark = np.tanh(2.2 * bark / np.sqrt(np.mean(bark**2)))
    valves = engine(s, 52, rng, 8, 0.3, ((1250, 0, 0.012), (1900, -3, 0.009), (2700, -8, 0.006)))
    belt = hiss(s, shape([(400, -14), (1100, 0), (2600, -8), (6000, -30)]), rng) * wander(s, 6, rng, 0.7, 1)
    x = 0.32 * low / np.sqrt(np.mean(low**2)) + bark + 0.42 * valves / np.sqrt(np.mean(valves**2)) + 0.2 * belt
    return x


@sound()
def EngineStart(rng):
    """The starter turns four times, and the engine catches."""
    layers = []
    for k in range(4):
        whirr = hum(0.17, 118 + 6 * k, [-4, 0, -5, -3, -9, -8, -14], rng, 0.4) * fall(0.17, 0.09)
        rasp = band(rng.normal(size=len(whirr)), 500, 2600) * fall(0.17, 0.05) * 0.25
        layers.append((whirr + rasp, 0.19 * k, -5 + k * 0.6))
    s = 1.5
    t = clock(s)
    fires = np.cumsum(np.interp(t, [0, 0.25, 0.7, 1.5], [30, 78, 46, 30])) / SR
    pulse = np.exp(-7 * (fires % 1))
    caught = band(np.tanh(2.5 * pulse * (0.7 + 0.5 * rng.normal(size=len(t)))), 90, 1900)
    caught *= np.interp(t, [0, 0.06, 0.5, 1.5], [0, 1, 0.75, 0])
    return mix(2.3, *layers, (caught / np.abs(caught).max(), 0.74, 0))


@sound()
def Horn(rng):
    """Two short, polite taps on the horn. Not a blast: it is night, and somebody only wants petrol."""
    def tap(s):
        t = clock(s)
        x = sum(
            db(level) * np.sign(np.sin(2 * np.pi * f * t + 0.4 * np.sin(2 * np.pi * f * t)))
            for f, level in ((349, 0), (440, -2))
        )
        return band(x, 300, 2600) * np.interp(t, [0, 0.02, s - 0.05, s], [0, 1, 0.9, 0])
    return room(mix(0.8, (tap(0.13), 0, -1), (tap(0.2), 0.25, 0)), 0.9, -15, rng, 2200)


@sound()
def Scream(rng):
    """The face. Bowed metal, torn air and a growl, all sliding down at once: no throat could make it, and no voice is
    in it. Loudest at the first moment, so that nothing louder can come after it."""
    s = 1.25
    t = clock(s)
    x = np.zeros(len(t))
    for f, slide in ((587, 0.9), (831, 0.7), (1244, 0.55), (1318, 0.8), (1867, 0.4), (2489, 0.5)):
        for _ in range(3):  # three bows on each string, none of them steady
            shake = 1 + 0.012 * np.sin(2 * np.pi * rng.uniform(9, 15) * t + rng.uniform(0, 6))
            pitch = f * rng.uniform(0.985, 1.015) * (1 + slide * np.exp(-t / 0.09)) * (1 - 0.1 * t / s) * shake
            phase = np.cumsum(pitch) / SR + rng.uniform()
            x += (2 * (phase % 1) - 1) * rng.uniform(0.7, 1)
    x = band(x, 420, 7800)
    x = x / np.abs(x).max() * np.interp(t, [0, 0.45, 0.9, s], [1, 0.85, 0.35, 0])
    air = band(rng.normal(size=len(t)), 700, 6500) * fall(s, 0.3)
    low = 74 * (1 + 0.12 * np.sin(2 * np.pi * 27 * t))
    growl = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(low) / SR)) * fall(s, 0.5)
    whole = np.tanh((x * 2.2 + air * 0.35 + band(growl, 60, 900) * 0.8) * 1.5)
    return room(whole * np.interp(t, [0, s - 0.25, s], [1, 1, 0]), 0.8, -14, rng, 3000)


NIGHT = [
    "Rain", "RainRoof", "RainGlass", "Drips", "WindTrees", "Highway", "Thunder1", "Thunder2", "Groan1", "Groan2",
    "Clang1", "Clang2", "Knock1", "Knock2", "Rattle", "Ajar", "Dying", "DialTone",
    "GhostHum", "CoatDrag1", "CoatDrag2", "CaseLatch", "CoatHiss", "BareStep1", "BareStep2", "BareStep3", "NearBreath",
    "Bedspring1", "Bedspring2", "WrenchTap1", "WrenchTap2", "Wheeze", "Hydraulic", "GhostGone",
    "KeysJingle1", "KeysJingle2", "KeysJingle3", "KeyRing", "LockTry1", "LockTry2", "LegDrag1", "LegDrag2",
    "CopperHum", "GlassTick1", "GlassTick2", "GlassTick3", "MeterTick", "PhoneRing", "PhoneLine", "PhoneStatic1",
    "PhoneStatic2", "KnuckleDrag1", "KnuckleDrag2", "KnuckleDrag3", "Engine", "EngineStart", "Horn", "Scream",
]
TOGETHER = "NightSounds"
AROUND = 0.35  # seconds of the loop's own other end before and after it, so that its seam is as smooth as its middle
APART = 0.4  # seconds of silence between two


# ================================================================ writing


def finish(x, isLoop, tail):
    """The same loudness for all, soft ends, and nothing too deep to hear."""
    x = np.array(x, float)
    x = color(x, lambda f: np.clip(f / 28, 0, 1) ** 2) if isLoop else band(x, 28, None)
    if not isLoop:
        loud = np.abs(np.atleast_2d(x)).max(axis=0)
        last = np.nonzero(loud > loud.max() * 0.0012)[0][-1]
        x = x[..., : last + 1]
        size = min(count(tail), x.shape[-1] // 4)
        x[..., -size:] = x[..., -size:] * np.linspace(1, 0, size)
        x[..., :66] = x[..., :66] * np.linspace(0, 1, 66)  # 1.5 thousandths of a second: no click, still sharp
    now = loudness(x) if isLoop else loudness(x, 0.2)
    x = x * db((LOOP if isLoop else SHOT) - now)
    top = np.abs(x).max()
    if top > db(PEAK):  # round off up to 4 dB, and take the rest from the loudness
        x = x * min(1, db(PEAK + 4) / top)
        x = soft(x, db(PEAK))
    return x


def create(name):
    make, isLoop, tail = SOUNDS[name]
    return finish(make(np.random.default_rng(zlib.crc32(name.encode()))), isLoop, tail)


def produce(name):
    if name == TOGETHER:
        return together()
    x = create(name)
    encode(x, os.path.join(OUT, name + ".ogg"))
    return name, describe(x, SOUNDS[name][1])


def together():
    """All of NIGHT one after another. In one channel: most of them have a place, and Roblox turns only mono to
    where it comes from. Those that are all around are played twice, left and right (Wide in SoundConfig)."""
    pieces, inside, at = [], {}, 0
    for name in NIGHT:
        x, isLoop = create(name), SOUNDS[name][1]
        inside[name] = describe(x, isLoop)
        before = count(AROUND) if isLoop else 0
        if isLoop:
            x = np.concatenate([x[-before:], x, x[:before]])
        inside[name] |= {"file": TOGETHER, "from": round((at + before) / SR, 4)}
        pieces += [x, np.zeros(count(APART))]
        at += len(x) + count(APART)
    whole = np.concatenate(pieces)
    encode(whole, os.path.join(OUT, TOGETHER + ".ogg"))
    lines = [
        "-- Which seconds of a longer file each sound is. Written by tools/audio/make.py: change it there.",
        "return table.freeze({",
    ]
    for name, one in inside.items():
        to = round(one["from"] + one["seconds"], 4)
        lines.append(f'\t{name} = {{ File = "{TOGETHER}", From = {one["from"]}, To = {to} }},')
    with open(REGIONS, "w") as file:
        file.write("\n".join(lines) + "\n})\n")
    return TOGETHER, describe(whole, False) | {"inside": inside}


def describe(x, isLoop):
    return {
        "seconds": round(x.shape[-1] / SR, 3),
        "loop": isLoop,
        "stereo": x.ndim > 1,
        "loudness": round(float(loudness(x) if isLoop else loudness(x, 0.2)), 1),
        "peak": round(float(20 * np.log10(np.abs(x).max())), 1),
    }


def main():
    os.makedirs(OUT, exist_ok=True)
    listing = os.path.join(OUT, "levels.json")
    levels = json.load(open(listing)) if os.path.exists(listing) else {}
    with multiprocessing.Pool(min(4, os.cpu_count() or 1)) as pool:
        alone = [name for name in SOUNDS if name not in NIGHT]
        names = [TOGETHER if name in NIGHT else name for name in sys.argv[1:]] or [*alone, TOGETHER]
        for name, level in pool.imap_unordered(produce, dict.fromkeys(names)):
            levels |= level.pop("inside", {})
            levels[name] = level
            print(name, level, flush=True)
    levels = {name: levels[name] for name in sorted([*SOUNDS, TOGETHER]) if name in levels}
    json.dump(levels, open(listing, "w"), indent=1)


if __name__ == "__main__":
    main()
