"""Measures the wick tip (topmost opaque pixel) of the candle pictures.

Usage: python3 tool/measure_wick.py
Prints the JSON for assets/data/image_anchors.json. Needs Pillow.
"""
import json
from PIL import Image

FILES = {
    "hands_candle": "assets/images/crossroads/hands_candle.webp",
    "candle": "assets/images/items/candle.webp",
}


def wick_tip(path):
    im = Image.open(path).convert("RGBA")
    alpha = im.getchannel("A")
    w, h = im.size
    for y in range(h):
        xs = [x for x in range(w) if alpha.getpixel((x, y)) > 128]
        if xs:
            return {"width": w, "height": h,
                    "wick_x": (min(xs) + max(xs)) / 2 + 0.5, "wick_y": y}
    raise SystemExit("empty image: " + path)


if __name__ == "__main__":
    print(json.dumps({"images": {k: wick_tip(v) for k, v in FILES.items()}},
                     indent=2))
