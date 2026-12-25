"""
From what stage.py drew to the picture of the film: fog, light that hangs in it, rain, lens, colour, grain.

    python grade.py RAW OUT SHOT [--frames 0,24] [--jobs 4]

The fog is worked out along every line of sight from the lamps that burn in that frame, so a beam is where its lamp is.
"""

import argparse
import glob
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
import OpenEXR
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, map_coordinates, median_filter, zoom

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shots  # noqa: E402

FOG = 0.0052  # how much of the sight is lost in one stud, at fog 1
NIGHT = np.array([0.0078, 0.0096, 0.0118])  # what the fog shows where no lamp reaches it
WIDTH, HEIGHT, FULL = 1920, 804, 450
GLOW = 0.030
STEPS = 26
ROOFS = ((-90, -46, -10, 18.4, 12), (-37, 37, -27, 22, 15), (-14, 38, 31, 65, 16))


def read(path):
    with OpenEXR.File(path) as f:
        c = f.channels()
        rgba, z = c["ViewLayer.Combined"].pixels, c["ViewLayer.Depth.Z"].pixels
    return rgba.astype(np.float32), z.astype(np.float32)


def rays(meta, w, h):
    m = np.array(meta["eye"])
    f = np.tan(np.radians(meta["fov"]) / 2)
    y, x = np.mgrid[0:h, 0:w]
    d = np.stack([((x + 0.5) / w * 2 - 1) * f * w / h, (1 - (y + 0.5) / h * 2) * f, -np.ones((h, w))], -1)
    return m[:3, 3], d @ m[:3, :3].T, m[:3, :3]


def shine(lamps, p):
    """The light at some places in the air: what a lamp of Roblox gives there."""
    total = np.zeros(p.shape, np.float32)
    for lamp in lamps:
        to = p - np.array(lamp["at"])
        far = np.sqrt((to * to).sum(-1))
        x = np.clip(1 - (far / lamp["range"]) ** 2, 0, 1) ** 2
        # The game's light is even near the lamp. Fog round a real lamp is brightest at its middle.
        x = x * (0.35 + 5.0 / (1.6 + far))
        if lamp["angle"]:
            c = (to @ np.array(lamp["aim"])) / np.maximum(far, 1e-3)
            edge = np.cos(np.radians(lamp["angle"] / 2))
            k = np.clip((c - edge) / (1 - edge) * 1.6, 0, 1)
            x = x * k * k * (3 - 2 * k) * (1.25 if lamp["own"] else 1)
        total += (x * lamp["power"])[..., None] * np.array(lamp["color"], np.float32)
    return total


def noise(p, t, seed=3):
    """Fog is never even: slow banks that drift."""
    p = p * 0.045 + np.array([t * 0.05, 0, t * 0.03])
    n = np.sin(p[..., 0] * 2.1 + np.sin(p[..., 2] * 1.7) * 1.4) + np.sin(p[..., 2] * 2.6 + p[..., 1] * 4 + np.sin(p[..., 0] * 1.3) * 1.7 + seed)
    n += 0.5 * np.sin(p[..., 0] * 5.3 + p[..., 2] * 4.1 + p[..., 1] * 7)
    return 1 + 0.3 * n


def mist(meta, depth, thick, w, h, air=1.0):
    """What comes through the fog and what the fog adds, worked out at a quarter of the size."""
    small = median_filter(depth, 5)[1::3, 1::3]  # what moves is torn there from pixel to pixel
    sh, sw = small.shape
    eye, way, _ = rays(meta, sw, sh)
    far = np.minimum(small, 700.0)
    lamps = [x for x in meta["lamps"] if not x.get("hush")]
    through = np.ones((sh, sw), np.float32)
    added = np.zeros((sh, sw, 3), np.float32)
    rng = np.random.default_rng(round(meta["t"] * 100) + 1)
    jitter = rng.random((sh, sw))
    base = np.geomspace(0.6, 700, STEPS)
    before = np.zeros((sh, sw))
    for i in range(STEPS):
        end = np.minimum(base[i], far)
        step = end - before
        at = before + step * jitter
        p = eye + way * at[..., None]
        low = np.clip(1.25 - (p[..., 1] - 2) / 46, 0.35, 1.25)
        much = FOG * thick * low * noise(p, meta["t"]) * step
        lit = NIGHT + GLOW * air * shine(lamps, p) / max(thick, 0.2) ** 0.25
        lost = np.exp(-much)
        added += (through * (1 - lost))[..., None] * lit
        through *= lost
        before = end
    added, through = gaussian_filter(added, (1.3, 1.3, 0)), gaussian_filter(through, 0.6)
    up = lambda a: np.clip(zoom(a, (h / sh, w / sw) + (1,) * (a.ndim - 2), order=1), 0, None)[:h, :w]
    return up(through), up(added)


def rain(meta, depth, hard, w, h):
    """Drops with a place in the world, drawn as long as they fall in one exposure, lit by the lamps they pass."""
    eye, _, turn = rays(meta, 4, 4)
    size = 34
    rng = np.random.default_rng(11)
    count = int(5200 * hard)
    drops = rng.random((count, 3)) * [size, 26, size]
    t = meta["t"]
    fall = np.array([6.0, -58.0, 3.0]) * (0.85 + 0.3 * rng.random((count, 1)))
    corner = eye - np.array([size / 2, 11, size / 2])
    p = np.mod(drops + fall * t - corner, [size, 26, size]) + corner
    q = p + fall * (0.42 / shots.FPS)
    f = h / 2 / np.tan(np.radians(meta["fov"]) / 2)
    a, b = (p - eye) @ turn, (q - eye) @ turn
    ok = (a[:, 2] < -1.6) & (b[:, 2] < -1.6)
    for x0, x1, z0, z1, high in ROOFS:  # dry under a roof
        ok &= ~((p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 2] > z0) & (p[:, 2] < z1) & (p[:, 1] < high))
    light = np.minimum(shine(meta["lamps"], p).mean(-1) * 0.4, 0.75) + 0.02
    layer = Image.new("F", (w, h))
    d = ImageDraw.Draw(layer)
    order = np.argsort(light)
    for i in order:
        if not ok[i]:
            continue
        x0, y0 = w / 2 + a[i, 0] / -a[i, 2] * f, h / 2 - a[i, 1] / -a[i, 2] * f
        x1, y1 = w / 2 + b[i, 0] / -b[i, 2] * f, h / 2 - b[i, 1] / -b[i, 2] * f
        cx, cy = int((x0 + x1) / 2), int((y0 + y1) / 2)
        if 0 <= cx < w and 0 <= cy < h and depth[cy, cx] > -a[i, 2]:
            near = -a[i, 2]
            d.line((x0, y0, x1, y1), fill=float(light[i] * min(1.0, 5 / near)), width=max(1, round((2 if near < 5 else 1.2) * h / 804)))
    return gaussian_filter(np.asarray(layer), 0.7)[..., None] * np.array([0.8, 0.9, 1.0]) * 0.34


def bloom(c, h):
    out = np.zeros_like(c)
    bright = np.maximum(c - 0.55, 0)
    bright = np.minimum(bright, 6)
    for radius, share in ((0.006, 0.30), (0.02, 0.20), (0.06, 0.13)):
        k = max(1, int(radius * h / 4))
        small = bright[::k, ::k]
        soft = gaussian_filter(small, (radius * h / k, radius * h / k, 0))
        up = zoom(soft, (c.shape[0] / soft.shape[0], c.shape[1] / soft.shape[1], 1), order=1)[: c.shape[0], : c.shape[1]]
        out += up * share * np.array([1.12, 1.0, 0.9])
    return out


def film(x):
    """A film curve: deep, but not empty, blacks and a long soft shoulder."""
    x = np.maximum(x, 0)
    return np.clip((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0, 1)


def grade(c, shot, h, w, t):
    c = c * shot.get("exposure", 2.6) * 2 ** shot.get("fade", lambda t: 0)(t)
    c = c + bloom(c, h)
    y, x = np.mgrid[0:h, 0:w]
    far = np.sqrt(((x / w - 0.5) * 1.12) ** 2 + ((y / h - 0.5) * 0.92) ** 2)
    c = c * (1 - np.clip(far - 0.22, 0, 1) ** 1.35 * 2.2).clip(0.08, 1)[..., None]
    c = film(c)
    grey = (c @ np.array([0.2126, 0.7152, 0.0722]))[..., None]
    c = grey + (c - grey) * shot.get("color", 0.86)
    shade = np.clip(1 - grey * 2.4, 0, 1)
    c = c * (1 - shade * np.array([0.13, 0.02, -0.10])) + shade**2 * np.array([0.0, 0.0035, 0.0065])
    c = c * (1 + np.clip(grey - 0.35, 0, 1) * np.array([0.10, 0.02, -0.12]))
    return np.clip(c, 0, 1) ** (1 / 2.2)


def lens(c, h, w):
    """Colours part a little at the edges, as in old glass."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (x - w / 2) / w, (y - h / 2) / w
    r = dx * dx + dy * dy
    out = c.copy()
    for i, k in ((0, 0.0022), (2, -0.0022)):
        out[..., i] = map_coordinates(c[..., i], [y + dy * r * k * w * 4, x + dx * r * k * w * 4], order=1, mode="nearest")
    return out


def slits(c, h, w, t):
    """Seen from inside a locker: dark metal with a row of openings."""
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    s = np.array(shots.hand(t, 0.6)) * h * 0.09
    for i in range(6):
        y = h * (0.12 + 0.145 * i) + s[1]
        d.rounded_rectangle((w * 0.1 + s[0], y, w * 0.9 + s[0], y + h * 0.098), radius=h * 0.03, fill=255)
    m = np.asarray(mask.filter(ImageFilter.GaussianBlur(h * 0.011)), np.float32)[..., None] / 255
    rim = gaussian_filter(m[..., 0], h * 0.02)[..., None] * (1 - m)
    light = c.mean(axis=(0, 1))
    return c * m + rim * light * 0.28 * np.array([0.9, 1, 1.1])


def frame(job):
    raw, out, name, i = job
    shot = shots.SHOTS[name]
    path = os.path.join(raw, f"{name}_{i:04d}")
    target = os.path.join(out, f"{name}_{i:04d}.png")
    meta = json.load(open(path + ".json"))
    rgba, depth = read(path + ".exr")
    if depth.shape != (HEIGHT, WIDTH) and depth.shape[0] > FULL:  # drawn smaller: everything else is done at full size
        size = (WIDTH, HEIGHT)
        rgba = np.stack([np.asarray(Image.fromarray(rgba[..., i]).resize(size, Image.LANCZOS)) for i in range(4)], -1)
        depth = np.asarray(Image.fromarray(depth).resize(size, Image.NEAREST))
    h, w = depth.shape
    a = np.clip(rgba[..., 3:], 0, 1)
    depth = np.where(np.isfinite(depth), depth, 1e10)
    depth = np.where(a[..., 0] < 0.5, 1e10, depth)
    sky = np.array(shot.get("horizon", (0.0035, 0.0048, 0.0068)))
    c = np.nan_to_num(rgba[..., :3]) + (1 - a) * sky
    through, added = mist(meta, depth, shot.get("fog", 0.5), w, h, shot.get("glow_air", 1.0))
    c = c * through[..., None] + added
    if shot.get("rain"):
        c = c + rain(meta, depth, shot["rain"], w, h)
    if shot.get("slits"):
        c = slits(c, h, w, meta["t"])
    c = lens(c, h, w)
    c = grade(c, shot, h, w, meta["t"])
    rng = np.random.default_rng(i * 7 + sum(map(ord, name)))
    grain = gaussian_filter(rng.standard_normal((h, w)), 0.6 * h / 804) * 1.5
    c = c + grain[..., None] * 0.010 * (0.5 + 1.2 * np.sqrt(np.clip(c, 0, 1)) * (1 - c))
    Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8)).save(target)
    return target


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw")
    parser.add_argument("out")
    parser.add_argument("shot", nargs="+")
    parser.add_argument("--frames")
    parser.add_argument("--jobs", type=int, default=4)
    o = parser.parse_args()
    os.makedirs(o.out, exist_ok=True)
    jobs = []
    for name in o.shot:
        there = sorted(int(p[-9:-5]) for p in glob.glob(os.path.join(o.raw, name + "_????.json")))
        for i in [int(n) for n in o.frames.split(",")] if o.frames else there:
            jobs.append((o.raw, o.out, name, i))
    with Pool(o.jobs) as pool:
        for done in pool.imap_unordered(frame, jobs):
            print("graded", os.path.basename(done), flush=True)


if __name__ == "__main__":
    main()
