#!/usr/bin/env python3
"""Convert raw generated art in ~/art_src into compact WebP game assets and face avatars."""
import os, sys, glob
from PIL import Image
SRC = os.path.expanduser("~/art_src")
DST = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets")
CHARS = ["tsubasa","hinata","kotone","rei","maya","aoi","chihaya","akari","suzu","sumire"]
def main():
    for c in CHARS:
        os.makedirs(f"{DST}/characters/{c}", exist_ok=True)
        norm = Image.open(f"{SRC}/characters/{c}/{c}_normal.png").convert("RGBA")
        for p in sorted(glob.glob(f"{SRC}/characters/{c}/*.png")):
            im = Image.open(p).convert("RGBA").resize((768, 1152), Image.LANCZOS)
            out = f"{DST}/characters/{c}/{os.path.basename(p)[:-4]}.webp"
            im.save(out, "WEBP", quality=88, alpha_quality=95, method=6)
        # avatar: square face crop from the normal image
        bbox = norm.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        l, t, r, b = bbox
        side = int((b - t) * 0.40)
        cx = (l + r) // 2
        x0 = max(0, cx - side // 2); y0 = max(0, t - int(side * 0.04))
        crop = norm.crop((x0, y0, x0 + side, y0 + side)).resize((256, 256), Image.LANCZOS)
        crop.save(f"{DST}/characters/{c}/{c}_face.webp", "WEBP", quality=88, alpha_quality=95, method=6)
    for kind in ("backgrounds", "cg"):
        os.makedirs(f"{DST}/{kind}", exist_ok=True)
        for p in sorted(glob.glob(f"{SRC}/{kind}/*.png")):
            im = Image.open(p).convert("RGB").resize((1600, 900), Image.LANCZOS)
            im.save(f"{DST}/{kind}/{os.path.basename(p)[:-4]}.webp", "WEBP", quality=84, method=6)
if __name__ == "__main__":
    main()
