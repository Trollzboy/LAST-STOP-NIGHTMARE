"""Printed graphics: signs, displays and labels, drawn in code with open-licence fonts.

Everything here is made up. No real brand is copied.
"""

import os

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = os.environ.get("PROP_FONTS", os.path.join(os.path.dirname(__file__), "fonts"))
INTER = "/usr/share/fonts/truetype/inter"
SCALE = 160  # pixels per stud


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name + ".ttf"), int(size))


class Card:
    """A small picture measured in studs, with 0, 0 at the top left."""

    def __init__(self, w, h, fill=(0, 0, 0, 0), scale=SCALE):
        self.w, self.h, self.k = w, h, scale
        self.image = Image.new("RGBA", (max(1, round(w * scale)), max(1, round(h * scale))), fill)
        self.draw = ImageDraw.Draw(self.image)

    def rect(self, x, y, w, h, fill=None, outline=None, line=0.0, r=0.0):
        k = self.k
        self.draw.rounded_rectangle(
            [x * k, y * k, (x + w) * k - 1, (y + h) * k - 1],
            radius=r * k,
            fill=fill,
            outline=outline,
            width=max(1, round(line * k)) if outline else 0,
        )

    def text(self, x, y, words, size, fill, name="BebasNeue-Regular", anchor="mm", fit=None, lines=1.0):
        f = font(name, size * self.k)
        if fit:
            wide = max(self.draw.textlength(w, font=f) for w in words.split("\n"))
            if wide > fit * self.k:
                f = font(name, size * self.k * fit * self.k / wide)
        for i, w in enumerate(words.split("\n")):
            self.draw.text((x * self.k, (y + i * size * lines) * self.k), w, font=f, fill=fill, anchor=anchor)

    def poly(self, points, fill):
        self.draw.polygon([(x * self.k, y * self.k) for x, y in points], fill=fill)

    def circle(self, x, y, r, fill=None, outline=None, line=0.0):
        k = self.k
        self.draw.ellipse(
            [(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k],
            fill=fill,
            outline=outline,
            width=max(1, round(line * k)) if outline else 0,
        )

    def digits(self, x, y, text, h, on, off=None):
        """Seven-part numbers, like an old display. Returns where they end."""
        shapes = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd"}
        shapes |= {"6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": ""}
        w, t = h * 0.52, h * 0.11
        for ch in text:
            if ch == ".":
                self.rect(x - w * 0.12, y + h - t, t, t, fill=on)
                x += t * 1.2
                continue
            parts = {
                "a": (x + t, y, w - 2 * t, t),
                "b": (x + w - t, y + t * 0.6, t, h / 2 - t * 0.9),
                "c": (x + w - t, y + h / 2 + t * 0.3, t, h / 2 - t * 0.9),
                "d": (x + t, y + h - t, w - 2 * t, t),
                "e": (x, y + h / 2 + t * 0.3, t, h / 2 - t * 0.9),
                "f": (x, y + t * 0.6, t, h / 2 - t * 0.9),
                "g": (x + t, y + h / 2 - t / 2, w - 2 * t, t),
            }
            for key, box in parts.items():
                if key in shapes[ch]:
                    self.rect(*box, fill=on)
                elif off:
                    self.rect(*box, fill=off)
            x += w * 1.32
        return x

    def finish(self, name):
        """Hands the picture to Blender."""
        data = np.asarray(self.image, dtype=np.float32) / 255
        image = bpy.data.images.new(name, self.image.width, self.image.height, alpha=True)
        image.alpha_mode = "CHANNEL_PACKED"
        image.pixels.foreach_set(np.flipud(data).ravel())
        image.pack()
        return image
