"""Downloads the fonts of the logo and of handwritten texts in the game, from Google's public font collection.

All are free for commercial use (SIL Open Font License, or Apache 2.0 for Permanent Marker). Run tools/props/get_fonts.py too.
"""

import os
import urllib.request

SOURCE = "https://raw.githubusercontent.com/google/fonts/main/"
FONTS = {
    "Oswald.ttf": "ofl/oswald/Oswald%5Bwght%5D.ttf",
    "Kalam-Bold.ttf": "ofl/kalam/Kalam-Bold.ttf",
    "PatrickHand-Regular.ttf": "ofl/patrickhand/PatrickHand-Regular.ttf",
    "IndieFlower-Regular.ttf": "ofl/indieflower/IndieFlower-Regular.ttf",
    "PermanentMarker-Regular.ttf": "apache/permanentmarker/PermanentMarker-Regular.ttf",
}

folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts")
os.makedirs(folder, exist_ok=True)
for name, path in FONTS.items():
    target = os.path.join(folder, name)
    if not os.path.exists(target):
        urllib.request.urlretrieve(SOURCE + path, target)
        print(name)
