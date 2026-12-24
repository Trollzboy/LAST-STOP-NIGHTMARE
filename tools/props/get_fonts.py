"""Downloads the fonts used on signs and labels, from Google's public font collection, into tools/props/fonts.

All are free for commercial use (SIL Open Font License, or Apache 2.0 for Permanent Marker).
Only pictures of the text end up in the game, never the fonts themselves.
"""

import os
import urllib.request

SOURCE = "https://raw.githubusercontent.com/google/fonts/main/"
FONTS = (
    "ofl/anton/Anton-Regular.ttf",
    "ofl/archivoblack/ArchivoBlack-Regular.ttf",
    "ofl/bangers/Bangers-Regular.ttf",
    "ofl/bebasneue/BebasNeue-Regular.ttf",
    "ofl/lobster/Lobster-Regular.ttf",
    "ofl/pacifico/Pacifico-Regular.ttf",
    "apache/permanentmarker/PermanentMarker-Regular.ttf",
)

folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts")
os.makedirs(folder, exist_ok=True)
for path in FONTS:
    target = os.path.join(folder, os.path.basename(path))
    if not os.path.exists(target):
        urllib.request.urlretrieve(SOURCE + path, target)
        print(os.path.basename(path))
