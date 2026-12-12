"""Builds the game icon (assets/icon.png + assets/icon.ico) from the existing sprites:
a fire flower in a clay vase on a round cream badge.

    python tools/gen_icon.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent


def main():
    vase = Image.open(ROOT / "assets/sprites/vase.png").convert("RGBA")
    flower = Image.open(ROOT / "Sprites/finalfp3.png").convert("RGBA")
    n = 64                                  # work at sprite resolution, scale up at the end
    base = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(base)
    d.ellipse((1, 1, n - 2, n - 2), fill=(255, 244, 224, 255), outline=(94, 58, 34, 255), width=3)
    # same layout as a garden slot: flower drawn over the vase, 1/16 higher
    v = vase.resize((58, 58), Image.NEAREST)
    f = flower.resize((58, 58), Image.NEAREST)
    base.alpha_composite(v, (3, 5))
    base.alpha_composite(f, (3, 1))
    big = base.resize((256, 256), Image.NEAREST)
    big.save(ROOT / "assets/icon.png")
    big.save(ROOT / "assets/icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("icon written")


if __name__ == "__main__":
    main()
