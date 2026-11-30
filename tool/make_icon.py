"""Builds the app icon PNGs from assets/icon/source.png (the artwork).

  python3 tool/make_icon.py        # needs: pip install pillow

Outputs (assets/icon/): icon.png (Android legacy, opaque), icon_win.png (Windows /
Linux, transparent), icon_bg.png + icon_fg.png (Android adaptive icon layers).
"""
import pathlib

from PIL import Image

DIR = pathlib.Path(__file__).resolve().parent.parent / "assets" / "icon"
SIZE = 1024
# Android background: the app's dark theme surface colour (NeoTheme.dark.surface).
BACKGROUND = (0x2A, 0x2F, 0x38)


def background() -> Image.Image:
    return Image.new("RGBA", (SIZE, SIZE), BACKGROUND + (255,))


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
    bg = background()
    centered(fitted(src, 960), clear).save(DIR / "icon_win.png")
    centered(fitted(src, 720), bg).convert("RGB").save(DIR / "icon.png")
    bg.convert("RGB").save(DIR / "icon_bg.png")
    # adaptive foreground: keep the artwork inside the 66 % safe zone
    centered(fitted(src, 620), clear).save(DIR / "icon_fg.png")


if __name__ == "__main__":
    main()
