"""Draws a SurfaceGui made of frames and labels the way Roblox lays it out."""
import math
from PIL import Image, ImageDraw, ImageFont
UP = 3
FILES = {"PermanentMarker": "PermanentMarker-Regular", "Kalam": "Kalam-Bold", "PatrickHand": "PatrickHand-Regular", "IndieFlower": "IndieFlower-Regular", "Oswald": "Oswald"}
def font(folder, family, px):
    name = family.split("/")[-1].split(".")[0]
    path = f"{folder}/{FILES[name]}.ttf"
    f = ImageFont.truetype(path, 1000)
    if name == "Oswald": f.set_variation_by_axes([700])
    a, d = f.getmetrics()
    size = px * 1000 / (a + d)
    f = ImageFont.truetype(path, max(1, round(size * UP)))
    if name == "Oswald": f.set_variation_by_axes([700])
    return f
def lines_of(f, text, width, wraps):
    if not wraps: return [text]
    out, now = [], ""
    for word in text.split(" "):
        t = (now + " " + word).strip()
        if f.getlength(t) > width and now: out.append(now); now = word
        else: now = t
    return out + [now]
def draw(r, folder, report=None):
    W, H = r["size"][0] * r["pixels"], r["size"][1] * r["pixels"]
    base = Image.new("RGBA", (round(W * UP), round(H * UP)), (0, 0, 0, 0))
    for g in r["gui"]:
        w, h = g["size"][0] * W + g["size"][1], g["size"][2] * H + g["size"][3]
        x, y = g["at"][0] * W + g["at"][1] - g["anchor"][0] * w, g["at"][2] * H + g["at"][3] - g["anchor"][1] * h
        pad = 60
        tile = Image.new("RGBA", (round(w * UP) + pad * 2, round(h * UP) + pad * 2), tuple(round(c * 255) for c in g["color"]) + (0,))
        d = ImageDraw.Draw(tile); a = round(255 * (1 - g["fade"])); fill = tuple(round(c * 255) for c in g["color"]) + (a,)
        box = [pad, pad, pad + w * UP, pad + h * UP]
        if g.get("text") is None:
            d.rounded_rectangle(box, radius=min(w, h) * UP / 2 if g["round"] else 0, fill=fill)
        else:
            f = font(folder, g["font"], g["px"]); step = g["px"] * UP
            rows = lines_of(f, g["text"], w * UP, g["wraps"])
            top = pad if g["valign"] == "Top" else pad + (h * UP - step * len(rows)) / 2
            for i, t in enumerate(rows):
                long = f.getlength(t)
                if report is not None: report.append((g["text"], round(long / UP, 1), round(w, 1), len(rows), h / g["px"]))
                left = pad if g["align"] == "Left" else pad + (w * UP - long) / 2 if g["align"] == "Center" else pad + w * UP - long
                d.text((left, top + i * step), t, font=f, fill=fill, stroke_width=UP if g.get("bold") else 0)
        if g["turn"]: tile = tile.rotate(-g["turn"], resample=Image.BICUBIC, expand=True)
        cx, cy = (x + w / 2) * UP, (y + h / 2) * UP
        layer = Image.new("RGBA", base.size, (0, 0, 0, 0)); layer.paste(tile, (round(cx - tile.width / 2), round(cy - tile.height / 2)))
        base.alpha_composite(layer)
    # Colour under the clear parts, so that edges do not go dark
    if r["gui"]:
        c = tuple(round(v * 255) for v in r["gui"][-1]["color"])
        solid = Image.new("RGBA", base.size, c + (255,)); solid.alpha_composite(base); solid.putalpha(base.split()[3]); return solid
    return base
