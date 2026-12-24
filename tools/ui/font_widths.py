"""Writes tests/fontwidths.luau: how wide each letter is in the fonts the interface uses.

    pip install fonttools brotli
    python tools/ui/font_widths.py FOLDER     FOLDER holds the unpacked @fontsource packages from npm

Roblox's TextSize is the height of a whole line, so each font also gets the share of it that is one em.
"""

import glob
import os
import sys

from fontTools.ttLib import TTFont

# Roblox's family name: the package with the same letters. Gotham is not open; Montserrat is close.
FAMILIES = {
    "Oswald": ("oswald", (400, 500, 600, 700)),
    "Roboto": ("roboto", (400, 500, 700)),
    "RobotoMono": ("roboto-mono", (400, 500, 700)),
    "SpecialElite": ("special-elite", (400,)),
    "PatrickHand": ("patrick-hand", (400,)),
    "Merriweather": ("merriweather", (400, 700)),
    "GothamSSm": ("montserrat", (400, 700)),
    "Inconsolata": ("inconsolata", (400,)),
    # Written on things in the world
    "PermanentMarker": ("permanent-marker", (400,)),
    "Kalam": ("kalam", (700,)),
    "IndieFlower": ("indie-flower", (400,)),
}
MORE = "–—‘’“”…•×·✓"

folder = sys.argv[1]
rows = []
for family, (package, weights) in FAMILIES.items():
    for weight in weights:
        path = glob.glob(os.path.join(folder, package, "files", f"{package}-latin-{weight}-normal.woff2"))[0]
        font = TTFont(path)
        em, line = font["head"].unitsPerEm, font["hhea"].ascent - font["hhea"].descent
        cmap, advance = font.getBestCmap(), font["hmtx"]
        widths = [round(advance[cmap[c]][0] / em * 1000) if c in cmap else 600 for c in range(32, 127)]
        more = " ".join(f'["{c}"] = {round(advance[cmap[ord(c)]][0] / em * 1000)},' for c in MORE if ord(c) in cmap)
        rows.append(
            f'\t["{family}/{weight}"] = {{\n\t\tEm = {em / line:.4f},\n\t\tAscii = {{ {", ".join(map(str, widths))} }},\n'
            f"\t\tMore = {{ {more} }},\n\t}},\n"
        )
with open(os.path.join(os.path.dirname(__file__), "..", "..", "tests", "fontwidths.luau"), "w") as f:
    f.write("-- Written by tools/ui/font_widths.py. Widths are in thousandths of an em, from the space character on.\n")
    f.write("-- Em is the share of Roblox's TextSize, a line's height, that is one em.\nreturn {\n" + "".join(rows) + "}\n")
