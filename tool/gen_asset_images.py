#!/usr/bin/env python3
"""Generate logo + product placeholder PNGs under assets/ (needs: pip install pillow)."""
from __future__ import annotations

import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    print("Install Pillow: pip install pillow", file=sys.stderr)
    sys.exit(1)

ROOT = Path(__file__).resolve().parents[1]
LOGO_PATH = ROOT / "assets" / "images" / "logo" / "EC_Wholesaler.png"
PRODUCT_DIR = ROOT / "assets" / "images" / "product_images"

# (filename, short label, background RGB)
PRODUCTS: list[tuple[str, str, tuple[int, int, int]]] = [
    ("Cobra.png", "Cobra", (0x1B, 0x5E, 0x20)),
    ("Coke.png", "Coke", (0xC4, 0x0D, 0x0D)),
    ("JR.png", "JR", (0x6A, 0x1B, 0x9A)),
    ("OKLaki.png", "OK Laki", (0xE6, 0x51, 0x00)),
    ("RC.png", "RC", (0x0D, 0x47, 0xA1)),
    ("RedHorse.png", "Red Horse", (0x8B, 0x00, 0x00)),
    ("SMA.png", "SMA", (0x2E, 0x7D, 0x32)),
    ("SMB.png", "SMB", (0xF9, 0xA8, 0x25)),
    ("SML.png", "SM Light", (0x5C, 0x6B, 0xC0)),
    ("Sting.png", "Sting", (0xFF, 0x6F, 0x00)),
    ("ZestO.png", "Zest-O", (0x00, 0x96, 0x88)),
]


def _font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        Path(r"C:\Windows\Fonts\arialbd.ttf"),
        Path(r"C:\Windows\Fonts\arial.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
        Path("/System/Library/Fonts/Supplemental/Arial Bold.ttf"),
    ]
    for p in candidates:
        if p.is_file():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def _gradient_bg(
    draw: ImageDraw.ImageDraw, size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]
) -> None:
    for y in range(size):
        t = y / max(size - 1, 1)
        r = int(top[0] + (bottom[0] - top[0]) * t)
        g = int(top[1] + (bottom[1] - top[1]) * t)
        b = int(top[2] + (bottom[2] - top[2]) * t)
        draw.line([(0, y), (size, y)], fill=(r, g, b))


def write_logo() -> None:
    size = 512
    img = Image.new("RGB", (size, size))
    dr = ImageDraw.Draw(img)
    top, bot = (0xE5, 0x39, 0x35), (0x1A, 0x1A, 0x2E)
    _gradient_bg(dr, size, top, bot)
    f_big = _font(56)
    f_small = _font(32)
    cx, cy = size // 2, size // 2
    dr.text((cx, cy - 36), "EC", fill=(255, 255, 255), font=f_big, anchor="mm")
    dr.text((cx, cy + 38), "Wholesaler", fill=(255, 245, 230), font=f_small, anchor="mm")
    LOGO_PATH.parent.mkdir(parents=True, exist_ok=True)
    img.save(LOGO_PATH, "PNG", optimize=True)
    print("Wrote", LOGO_PATH.relative_to(ROOT))


def write_product(filename: str, label: str, rgb: tuple[int, int, int]) -> None:
    size = 512
    img = Image.new("RGB", (size, size))
    dr = ImageDraw.Draw(img)
    r0, g0, b0 = rgb
    top = (min(255, r0 + 40), min(255, g0 + 35), min(255, b0 + 30))
    bot = (max(0, r0 - 50), max(0, g0 - 50), max(0, b0 - 50))
    _gradient_bg(dr, size, top, bot)
    font = _font(44)
    dr.text((size // 2, size // 2), label, fill=(255, 255, 255), font=font, anchor="mm")
    PRODUCT_DIR.mkdir(parents=True, exist_ok=True)
    out = PRODUCT_DIR / filename
    img.save(out, "PNG", optimize=True)
    print("Wrote", out.relative_to(ROOT))


def main() -> None:
    write_logo()
    for fn, label, rgb in PRODUCTS:
        write_product(fn, label, rgb)
    print("Done.")


if __name__ == "__main__":
    main()
