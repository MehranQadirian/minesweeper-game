"""Builds the app icon PNGs from assets/icon/source.png (the artwork).

  python3 tool/make_icon.py        # needs: pip install pillow numpy

Outputs (assets/icon/): icon.png (Android legacy, opaque), icon_win.png (Windows /
Linux, transparent), icon_bg.png + icon_fg.png (Android adaptive icon layers).
"""
import pathlib

import numpy as np
from PIL import Image

DIR = pathlib.Path(__file__).resolve().parent.parent / "assets" / "icon"
SIZE = 1024
# Background gradient behind the artwork on Android (top-left -> bottom-right).
STOPS = [(0.0, (0xA9, 0xB7, 0xFF)), (0.55, (0x6A, 0x5C, 0xF0)), (1.0, (0x3E, 0x2A, 0xB0))]


def gradient() -> Image.Image:
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    t = (x + y) / (2 * (SIZE - 1))
    out = np.zeros((SIZE, SIZE, 3), np.float32)
    for (t0, c0), (t1, c1) in zip(STOPS, STOPS[1:]):
        m = (t >= t0) & (t <= t1)
        k = ((t - t0) / (t1 - t0))[m, None]
        out[m] = np.array(c0) * (1 - k) + np.array(c1) * k
    # soft light in the top-left corner
    d = np.sqrt((x - 0.25 * SIZE) ** 2 + (y - 0.2 * SIZE) ** 2) / (0.8 * SIZE)
    glow = np.clip(1 - d, 0, 1)[..., None] ** 2 * 0.28
    out = out * (1 - glow) + 255 * glow
    return Image.fromarray(out.astype(np.uint8), "RGB").convert("RGBA")


def fitted(src: Image.Image, side: int) -> Image.Image:
    """Crop to the artwork and scale its longest side to `side` px."""
    art = src.crop(src.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox())
    k = side / max(art.size)
    return art.resize((round(art.width * k), round(art.height * k)), Image.LANCZOS)


def centered(art: Image.Image, base: Image.Image) -> Image.Image:
    out = base.copy()
    out.alpha_composite(art, ((SIZE - art.width) // 2, (SIZE - art.height) // 2))
    return out


def main() -> None:
    src = Image.open(DIR / "source.png").convert("RGBA")
    clear = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bg = gradient()
    centered(fitted(src, 960), clear).save(DIR / "icon_win.png")
    centered(fitted(src, 720), bg).convert("RGB").save(DIR / "icon.png")
    bg.convert("RGB").save(DIR / "icon_bg.png")
    # adaptive foreground: keep the artwork inside the 66 % safe zone
    centered(fitted(src, 620), clear).save(DIR / "icon_fg.png")


if __name__ == "__main__":
    main()
