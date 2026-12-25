"""The black screens: cards of text, and the name of the game, drawn from the measures of its real logo (src/first/Logo)."""

import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, zoom

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(os.path.dirname(HERE), "props", "fonts")
W, H = 1920, 1080
CREAM, RED, NEON, AMBER = (np.array([int(c[i : i + 2], 16) / 255 for i in (0, 2, 4)]) for c in ("F1E9DA", "B3272D", "FF4B3A", "F2A33C"))
UNIT = 3.8  # pixels for one unit of the logo
LOGO = (312, 112)
CLOCK_X, CLOCK_SIZE, RIM = 244, 57, 8


def ease(t, a, b):
    x = min(max((t - a) / max(b - a, 1e-6), 0), 1)
    return x * x * (3 - 2 * x)


def font(name, size, weight=None):
    """The letters of the logo are Oswald, as in the game; the lines of text are the narrow ones of the station's signs."""
    f = ImageFont.truetype(os.path.join(HERE if weight else FONTS, *(["fonts"] if weight else []), name + ".ttf"), size)
    if weight:
        f.set_variation_by_axes([weight])
    return f


def spaced(text, size, gap, name="BebasNeue-Regular"):
    """A line of letters with air between them, as light from 0 to 1 on a screen of W by H, in the middle."""
    f = font(name, size)
    wide = [f.getlength(c) for c in text]
    x = (W - sum(wide) - gap * (len(text) - 1)) / 2
    im = Image.new("L", (W * 2, H * 2))
    d = ImageDraw.Draw(im)
    f2 = font(name, size * 2)
    top, bottom = f2.getbbox("H")[1], f2.getbbox("H")[3]
    for c, w in zip(text, wide):
        d.text((x * 2, H - (top + bottom) / 2), c, font=f2, fill=255)
        x += w + gap
    return np.asarray(im.resize((W, H), Image.LANCZOS), np.float32) / 255


def moved(x, down):
    return np.roll(x, round(down), axis=0)


class Smoke:
    """Slow fog behind the letters. Always the same."""

    def __init__(self):
        r = np.random.default_rng(5)
        self.layers = []
        for size, share in ((10, 1), (22, 0.6), (46, 0.35)):
            a = r.random((size, size * 3))
            big = zoom(a, (270 / size, 1440 / (size * 3)), order=3, mode="grid-wrap", grid_mode=True)
            self.layers.append((big - 0.5, share))

    def __call__(self, t):
        total = 0
        for i, (a, share) in enumerate(self.layers):
            shift = (7 + 9 * i) * t * (-1) ** i
            k = math.floor(shift)
            b = np.roll(a, k, 1) * (1 - shift + k) + np.roll(a, k + 1, 1) * (shift - k)
            total = total + b[:, :480] * share
        small = np.clip(0.5 + total * 1.1, 0, 1.4) ** 2
        return zoom(small, (H / 270, W / 480), order=1)


class Logo:
    """Each piece of the logo as its own mask, so that each can get its own light."""

    def __init__(self):
        k = UNIT * 2
        self.x0, self.y0 = (W * 2 - LOGO[0] * k) / 2, H * 2 * 0.445 - LOGO[1] * k / 2
        f = font("Oswald", 100, 700)
        box = f.getbbox("H")
        size = 55 / (box[3] - box[1]) * 100 * k
        f = font("Oswald", round(size), 700)
        cap = f.getbbox("H")[1]
        im, d = self.new()
        left = CLOCK_X - CLOCK_SIZE / 2 - 4
        word = "LAST ST"
        long = f.getlength(word)
        full = (left + 2) * k
        # As wide as the stripe under it
        layer = Image.new("L", (round(long) + 40, round(size * 1.6)))
        ImageDraw.Draw(layer).text((0, 0), word, font=f, fill=255)
        layer = layer.resize((round(layer.width * full / long), layer.height), Image.LANCZOS)
        im.paste(layer, (round(self.x0), round(self.y0 - cap)))
        begins = CLOCK_X + CLOCK_SIZE / 2 + 2.5
        box = f.getbbox("P")
        layer = Image.new("L", (box[2] - box[0], box[3]))
        ImageDraw.Draw(layer).text((-box[0], 0), "P", font=f, fill=255)
        layer = layer.resize((round((LOGO[0] - begins) * k), layer.height), Image.LANCZOS)
        im.paste(layer, (round(self.x0 + begins * k), round(self.y0 - cap)))
        cx, cy = self.x0 + CLOCK_X * k, self.y0 + 27.5 * k
        self.clock = (cx / 2, cy / 2)
        for r, v in ((CLOCK_SIZE / 2, 255), (CLOCK_SIZE / 2 - RIM, 0)):
            d.ellipse((cx - r * k, cy - r * k, cx + r * k, cy + r * k), fill=v)
        self.words = self.done(im)
        self.stripes = []
        for y, high in ((65, 7), (74, 2)):
            im, d = self.new()
            d.rectangle((self.x0, self.y0 + y * k, self.x0 + LOGO[0] * k, self.y0 + (y + high) * k), fill=255)
            self.stripes.append(self.done(im))
        small = font("Oswald", round(31 * k), 600)
        self.letters = []
        for i, c in enumerate("NIGHTMARE"):
            im, d = self.new()
            x = self.x0 + (8 + i * (305 - 8) / 8) * k
            d.text((x, self.y0 + 97 * k), c, font=small, fill=255, anchor="mm")
            self.letters.append(self.done(im))
        self.smoke = Smoke()

    @staticmethod
    def new():
        im = Image.new("L", (W * 2, H * 2))
        return im, ImageDraw.Draw(im)

    @staticmethod
    def done(im):
        return np.asarray(im.resize((W, H), Image.LANCZOS), np.float32) / 255

    def hands(self, minutes):
        im, d = self.new()
        cx, cy = self.clock[0] * 2, self.clock[1] * 2
        for angle, long, thick in ((-6 * minutes, 18, 3), (-minutes / 2, 11, 5)):
            a = math.radians(angle)
            k = UNIT * 2
            end = (cx + math.sin(a) * long * k, cy - math.cos(a) * long * k)
            d.line((cx, cy, *end), fill=255, width=round(thick * k))
            for p in ((cx, cy), end):
                d.ellipse((p[0] - thick * k / 2, p[1] - thick * k / 2, p[0] + thick * k / 2, p[1] + thick * k / 2), fill=255)
        return self.done(im)


def glow(x, radius):
    k = max(1, round(radius / 6))
    small = gaussian_filter(x[::k, ::k], radius / k)
    return zoom(small, (x.shape[0] / small.shape[0], x.shape[1] / small.shape[1]), order=1)


def grown(c, k):
    """The camera comes closer, slowly."""
    if abs(k - 1) < 1e-4:
        return c
    a = Image.fromarray((np.clip(c, 0, 1) * 65535).astype(np.uint16).view(np.uint16)) if c.ndim == 2 else None
    if a is not None:
        c = np.stack([c] * 3, -1)
    out = []
    w, h = W / k, H / k
    box = ((W - w) / 2, (H - h) * 0.445, (W + w) / 2, (H - h) * 0.445 + h)
    for i in range(3):
        out.append(np.asarray(Image.fromarray(c[..., i].astype(np.float32)).resize((W, H), Image.BICUBIC, box=box)))
    return np.stack(out, -1)


STATE = {}


def card(text, t, seconds):
    key = ("card", text)
    if key not in STATE:
        STATE[key] = spaced(text, 78, 21)
        STATE["smoke"] = STATE.get("smoke") or Smoke()
    x = STATE[key]
    light = ease(t, 0, 0.55) * (1 - ease(t, seconds - 0.6, seconds - 0.05))
    c = x[..., None] * CREAM * 0.86 + glow(x, 16)[..., None] * AMBER * 0.35
    c = c + (STATE["smoke"](t) * 0.022)[..., None] * np.array([0.6, 0.8, 1.0]) * glow(x, 90)[..., None] * 9
    return grown(c * light, 1 + 0.022 * t / seconds)


def title(t, seconds, quick=False):
    if "logo" not in STATE:
        STATE["logo"] = Logo()
        STATE["tag"] = moved(spaced("SOME STOPS SHOULD NEVER BE MADE.", 70, 19), H * 0.31)
    logo, tag = STATE["logo"], STATE["tag"]
    q = 0.6 if quick else 1.0
    says = (1.5 if quick else 2.6)
    ends = seconds - (0.75 if quick else 2.3)  # the name goes out here
    leaves = seconds - (0.15 if quick else 0.9)  # and the last words here
    # Struck, and it burns too bright for a moment; then the clock runs to midnight
    hit = math.exp(-t / 0.22)
    here = ease(t, 0, 0.04) * (1 - ease(t, ends, ends + 0.6))
    k = ease(t, 0.15 * q, 1.9 * q)
    share = 1 - (1 - k) ** 1.6
    smoke = logo.smoke(t)
    c = logo.words[..., None] * CREAM * (0.88 + 0.5 * hit) * here
    c = c + logo.hands(12 * (1 - share))[..., None] * AMBER * here
    x = np.arange(W) / W
    left, right = 0.5 - LOGO[0] * UNIT / W / 2, 0.5 + LOGO[0] * UNIT / W / 2
    grow = np.clip((left + (right - left) * share - x) * W / 3, 0, 1)
    for mask, color in zip(logo.stripes, (RED, CREAM)):
        c = c + (mask * grow)[..., None] * color * here
    neon = np.zeros((H, W), np.float32)
    for i, letter in enumerate(logo.letters):
        begins = (0.35 + 0.05 * i if i < 5 else 1.35 + 0.17 * (i - 5)) * q
        out = ends + (0 if i < 5 else 0.18 + 0.1 * (i - 5))
        burn = ease(t, begins, begins + (0.5 if i < 5 else 0.75) * q) * (1 - ease(t, out, out + 0.55))
        neon += letter * burn
    c = c + neon[..., None] * NEON
    c = c + glow(neon, 9)[..., None] * NEON * 0.55 + glow(neon, 48)[..., None] * RED * 0.9
    light = glow(logo.words * here, 60)
    c = c + (light * smoke * (0.32 + 1.1 * hit))[..., None] * np.array([1.0, 0.86, 0.7])
    c = c + (glow(neon, 150) * smoke * 3.2)[..., None] * RED
    c = grown(c, 1.0 + 0.045 * t / seconds)
    last = ease(t, says, says + 0.7 * q) * (1 - ease(t, leaves - 0.5, leaves))
    c = c + (tag * last)[..., None] * CREAM * 0.9 + (glow(tag, 14) * last)[..., None] * RED * 0.45
    return c


def draw(row, i, fps):
    t, seconds = (i + 0.5) / fps, row["frames"] / fps
    if row["what"] == "card":
        c = card(row["text"], t, seconds)
    elif row["what"] == "title":
        c = title(t, seconds, row.get("quick", False))
    else:
        return np.zeros((H, W, 3), np.float32)
    grain = np.random.default_rng(i).normal(size=(H, W, 1)) * 0.012 * (0.25 + np.sqrt(np.clip(c.max(-1, keepdims=True), 0, 1)))
    return np.clip(c + grain, 0, 1)
