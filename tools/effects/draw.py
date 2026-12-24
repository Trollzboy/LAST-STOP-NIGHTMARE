"""
Draws the pictures for mist, dust and beams of light: assets/effects/*.png. White, with only the alpha changing.
They are optional: the game uses pictures that come with Roblox until their ids are in EffectConfig.
Needs numpy:  python3 tools/effects/draw.py
"""
import os, struct, zlib
import numpy as np

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "effects")


def save(name, alpha):
    height, width = alpha.shape
    pixels = np.full((height, width, 4), 255, dtype=np.uint8)
    pixels[..., 3] = (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    rows = b"".join(b"\0" + pixels[y].tobytes() for y in range(height))
    with open(os.path.join(HERE, name), "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
        out.write(chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def clouds(size, seed):
    """Soft noise from 0 to 1: a few layers of random dots, each finer and fainter."""
    random, total = np.random.default_rng(seed), np.zeros((size, size))
    for cells, weight in ((3, 1.0), (6, 0.6), (12, 0.35), (24, 0.18), (48, 0.08)):
        dots = random.random((cells + 1, cells + 1))
        at = np.linspace(0, cells, size, endpoint=False)
        low = at.astype(int)
        part = at - low
        part = part * part * (3 - 2 * part)
        across = lambda row: dots[row][:, low] * (1 - part) + dots[row][:, low + 1] * part
        total += weight * (across(low) * (1 - part)[:, None] + across(low + 1) * part[:, None])
    total -= total.min()
    return total / total.max()


def spread(size):
    line = np.linspace(-1, 1, size)
    return line[None, :], line[:, None]


os.makedirs(HERE, exist_ok=True)

x, y = spread(512)
soft = np.clip(1 - np.sqrt(x * x + y * y), 0, 1) ** 0.9
save("Mist.png", np.clip(soft * 1.5 * (clouds(512, 7) * 1.25 - 0.22), 0, 1))

# Soft at all four sides, because Roblox turns the picture with the beam.
x, y = spread(256)
save("Beam.png", (np.cos(x * np.pi / 2) ** 1.8) * (np.cos(y * np.pi / 2) ** 0.5) * (0.8 + 0.2 * clouds(256, 3)))

x, y = spread(64)
save("Speck.png", np.clip(1.15 - np.sqrt(x * x + y * y) * 1.25, 0, 1) ** 1.6)
