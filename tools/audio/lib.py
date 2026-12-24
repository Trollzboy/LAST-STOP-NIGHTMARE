"""Small sound workshop: noise, tones, filters, rooms and loudness. Used by make.py.

Loops are built so that their end runs into their beginning: noise is made from whole waves, and anything that
rings on after the end is folded back to the start.
"""
import os
import subprocess

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))


def count(seconds):
    return int(round(seconds * SR))


def clock(seconds):
    return np.arange(count(seconds)) / SR


def db(value):
    return 10 ** (value / 20)


# ---------------------------------------------------------------- filters


def band(x, low=None, high=None, order=2):
    """Keeps what is between two frequencies."""
    if low and high:
        sos = butter(order, [low, high], "bandpass", fs=SR, output="sos")
    elif low:
        sos = butter(order, low, "highpass", fs=SR, output="sos")
    else:
        sos = butter(order, high, "lowpass", fs=SR, output="sos")
    return sosfilt(sos, x, axis=-1)


def shape(points):
    """A curve over frequency from (hertz, decibels) points, as a function."""
    hertz = np.log([p[0] for p in points])
    level = [p[1] for p in points]
    return lambda f: db(np.interp(np.log(np.maximum(f, 1)), hertz, level))


def color(x, curve):
    """Filters a loop with a curve. What runs over the end comes in again at the start."""
    n = x.shape[-1]
    return np.fft.irfft(np.fft.rfft(x, axis=-1) * curve(np.fft.rfftfreq(n, 1 / SR)), n, axis=-1)


# ---------------------------------------------------------------- sources


def hiss(seconds, curve, rng, channels=1):
    """Noise with the given spectrum that repeats without a seam. Loudness about 1 (RMS)."""
    n = count(seconds)
    f = np.fft.rfftfreq(n, 1 / SR)
    out = []
    for _ in range(channels):
        turn = np.exp(2j * np.pi * rng.random(len(f)))
        x = np.fft.irfft(curve(f) * turn * (f > 15), n)
        out.append(x / np.sqrt(np.mean(x**2)))
    return out[0] if channels == 1 else np.array(out)


def wander(seconds, waves, rng, low=0.0, high=1.0):
    """A slow, smooth, random curve that repeats without a seam: at most `waves` ups and downs."""
    t = np.arange(count(seconds)) / count(seconds)
    x = sum(
        np.sin(2 * np.pi * (k * t + rng.random())) * rng.uniform(0.5, 1) / np.sqrt(k) for k in range(1, waves + 1)
    )
    x = (x - x.min()) / (x.max() - x.min())
    return low + (high - low) * x


def hum(seconds, base, levels, rng, drift=0.0):
    """Harmonics of a base frequency. In a loop the base is moved to the nearest whole number of waves."""
    base = round(base * seconds) / seconds
    t = clock(seconds)
    slow = drift * np.sin(2 * np.pi * round(0.21 * seconds) / seconds * t) if drift else 0
    x = 0
    for i, level in enumerate(levels, 1):
        if level > -90:
            x = x + db(level) * np.sin(2 * np.pi * base * i * t + i * slow + rng.random() * 6.28)
    return x


def ring(seconds, partials, rng=None, attack=0.001):
    """Something struck: (hertz, level in dB, seconds until it is 60 dB softer) for each tone in it."""
    t = clock(seconds)
    x = np.zeros(len(t))
    for hertz, level, decay in partials:
        phase = rng.random() * 6.28 if rng is not None else 0
        x += db(level) * np.sin(2 * np.pi * hertz * t + phase) * 10 ** (-3 * t / decay)
    return x * np.minimum(t / attack, 1)


def grains(seconds, amount, low, high, rng, when=None, length=(0.001, 0.004), loop=False):
    """Many tiny clicks: grit, gravel, crackle. `when` gives a random moment between 0 and 1."""
    n = count(seconds)
    x = np.zeros(n + count(0.05))
    for _ in range(amount):
        size = count(rng.uniform(*length) * 5)
        k = np.arange(size)
        grain = rng.normal(size=size) * np.exp(-k / (size / 5)) * rng.pareto(3) ** 0.7
        at = int((when() if when else rng.random()) * (n - 1))
        x[at : at + size] += grain
    x = band(x, low, high)
    if loop:
        x[: len(x) - n] += x[n:]
        return x[:n]
    return fade(x[:n], 0.01)


def curve(seconds, points, bend=1.0):
    """An envelope through (second, level) points. `bend` above 1 makes it fall faster at first."""
    t = clock(seconds)
    y = np.interp(t, [p[0] for p in points], [p[1] for p in points])
    return y**bend


def fall(seconds, decay, attack=0.002):
    t = clock(seconds)
    return np.minimum(t / attack, 1) * 10 ** (-3 * t / decay)


def sweep(hertz):
    """A sine whose frequency is given for every sample."""
    return np.sin(2 * np.pi * np.cumsum(hertz) / SR)


# ---------------------------------------------------------------- putting together


def fade(x, seconds):
    """Lets the end die away, so that a sound that stops early does not click."""
    size = min(count(seconds), x.shape[-1] // 2)
    x = np.array(x)
    x[..., x.shape[-1] - size :] *= np.linspace(1, 0, size)
    return x


def recording(name):
    """One of the recordings in this folder, without the silence at its start."""
    path = os.path.join(HERE, "recordings", name + ".mp3")
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    start = np.argmax(np.abs(x) > 0.02 * np.abs(x).max())
    x = x[max(0, start - 40) :] / np.abs(x).max()
    return fade(x, 0.012)


def speed(x, factor):
    """Plays it faster and higher, or slower and lower."""
    return np.interp(np.arange(0, len(x) - 1, factor), np.arange(len(x)), x)


def mix(seconds, *layers, loop=False):
    """Layers are (sound, second it starts, level in dB[, place from -1 left to 1 right])."""
    n = count(seconds)
    isWide = any(len(layer) > 3 or layer[0].ndim > 1 for layer in layers)
    out = np.zeros((2, n))
    for layer in layers:
        x, at, level = layer[0], count(layer[1]), db(layer[2])
        if x.ndim == 1:
            turn = (layer[3] + 1) * np.pi / 4 if len(layer) > 3 else np.pi / 4
            x = np.array([np.cos(turn) * x, np.sin(turn) * x]) * np.sqrt(2)
        size = x.shape[1]
        if loop:
            np.add.at(out, (slice(None), (at + np.arange(size)) % n), x * level)
        else:
            size = min(size, n - at)
            if size > 0:
                part = x[:, :size] if size == x.shape[1] else fade(x[:, :size], 0.03)
                out[:, at : at + size] += part * level
    return out if isWide else out[0]


def room(x, seconds, level, rng, bright=4000, wide=False, loop=False, early=0.012):
    """Adds the sound of a room. In a loop the tail runs on into the start."""
    n = count(seconds)
    t = np.arange(n) / SR
    tails = []
    for _ in range(2 if wide else 1):
        tail = rng.normal(size=n) * 10 ** (-3 * t / seconds)
        dark = band(tail, None, 900)
        tail = band(tail, 120, bright) * np.exp(-t / (seconds * 0.25)) + dark * 0.8
        tail[: count(early)] = 0
        tails.append(tail / np.sqrt(np.sum(tail**2)))
    x = np.atleast_2d(x)
    if wide and x.shape[0] == 1:
        x = np.repeat(x, 2, axis=0)
    out = []
    for i in range(x.shape[0]):
        wet = fftconvolve(x[i], tails[i % len(tails)])
        if loop:
            full = np.zeros(int(np.ceil(len(wet) / x.shape[1])) * x.shape[1])
            full[: len(wet)] = wet
            wet = full.reshape(-1, x.shape[1]).sum(axis=0)
            out.append(x[i] + db(level) * wet)
        else:
            dry = np.zeros(len(wet))
            dry[: x.shape[1]] = x[i]
            out.append(dry + db(level) * wet)
    return np.array(out) if len(out) > 1 else out[0]


def soft(x, most=1.0):
    """Rounds off peaks above about `most`."""
    return most * np.tanh(x / most)


def carry(x, level, loop=False):
    """Adds overtones of the deep part, at `level` dB below it. A phone cannot play the deep part, but the ear
    fills it in from these."""
    source = np.tile(x, 3) if loop else x  # in the middle one of three, the filters have settled
    deep = band(source, None, 260, 4)
    strength = np.sqrt(np.mean(deep**2)) + 1e-12
    over = band(np.tanh(4 * deep / np.abs(deep).max() + 0.4), 300, 1800, 3)
    over *= strength / (np.sqrt(np.mean(over**2)) + 1e-12) * db(level)
    if loop:
        n = x.shape[-1]
        over = over[n : 2 * n]
    return x + over


# ---------------------------------------------------------------- files


def decode(path):
    """A sound file as (channels, samples)."""
    channels = int(
        subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", path],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
    )
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-"], capture_output=True, check=True
    ).stdout
    return np.frombuffer(raw, np.float32).astype(float).reshape(-1, channels).T


def encode(x, path):
    """Writes an Ogg file that is the same every time."""
    x = np.atleast_2d(x)
    command = ["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[0]), "-i", "-"]
    command += ["-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", path]
    subprocess.run(command, input=x.T.astype(np.float32).tobytes(), check=True)


# ---------------------------------------------------------------- loudness


def weigh(x):
    """How the ear weighs it: the K-weighting of ITU-R BS.1770."""

    def biquad(b, a, y):
        return sosfilt(np.array([[b[0], b[1], b[2], a[0], a[1], a[2]]]) / a[0], y, axis=-1)

    gain, q, hertz = 3.999843853973347, 0.7071752369554196, 1681.974450955533
    k, v = np.tan(np.pi * hertz / SR), db(gain)
    w = v**0.4996667741545416
    x = biquad(
        [v + w * k / q + k * k, 2 * (k * k - v), v - w * k / q + k * k],
        [1 + k / q + k * k, 2 * (k * k - 1), 1 - k / q + k * k],
        x,
    )
    q, hertz = 0.5003270373238773, 38.13547087602444
    k = np.tan(np.pi * hertz / SR)
    return biquad([1, -2, 1], [1 + k / q + k * k, 2 * (k * k - 1), 1 - k / q + k * k], x)


def loudness(x, window=None):
    """In LUFS: all of it, or the loudest stretch of `window` seconds."""
    y = np.atleast_2d(weigh(x))
    power = np.sum(y**2, axis=0) * (2 if y.shape[0] == 1 else 1)  # one channel is heard in both ears
    if window:
        size = count(window)
        power = np.convolve(np.pad(power, (0, size)), np.ones(size) / size, "valid")
        return -0.691 + 10 * np.log10(power.max() + 1e-12)
    return -0.691 + 10 * np.log10(power.mean() + 1e-12)


def sharpness(x):
    """The loudest 5 thousandths of a second above 3000 Hz, in dB."""
    size = count(0.005)
    return 10 * np.log10(np.convolve(band(x, 3000, None) ** 2, np.ones(size) / size, "same").max())
