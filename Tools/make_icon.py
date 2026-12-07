#!/usr/bin/env python3
"""Render the TopStickies app icon (Assets/AppIcon.icns)."""
from __future__ import annotations

import math
import os
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "Assets"
SIZE = 1024


def vertical_gradient(width: int, height: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    img = Image.new("RGB", (width, height))
    draw = ImageDraw.Draw(img)
    for y in range(height):
        t = y / max(1, height - 1)
        color = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line([(0, y), (width, y)], fill=color)
    return img


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    return mask


def sticky_note() -> Image.Image:
    """A yellow sticky note with a folded corner, drawn upright."""
    w, h = 600, 620
    note = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(note)

    # Body gradient.
    body = vertical_gradient(w, h, (255, 238, 129), (255, 208, 61)).convert("RGBA")
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=34, fill=255)
    note.paste(body, (0, 0), mask)

    # Folded corner.
    fold = 96
    draw.polygon([(w - fold, h), (w, h - fold), (w, h)], fill=(255, 243, 175, 255))
    draw.line([(w - fold, h), (w, h - fold)], fill=(218, 170, 35, 255), width=4)
    draw.polygon([(w - fold, h), (w - fold, h - 18), (w - 18, h - fold)], fill=(236, 186, 45, 255))

    # A very subtle inner border.
    draw.rounded_rectangle([0, 0, w - 1, h - 1], radius=34, outline=(232, 193, 60, 255), width=3)

    # Text lines.
    line_color = (122, 91, 26, 255)
    for index, line_width in enumerate((330, 270, 200)):
        y = 380 + index * 54
        draw.rounded_rectangle([70, y, 70 + line_width, y + 20], radius=10, fill=line_color)

    return note


def add_pin(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    cx, cy = 300, 150

    # Needle.
    draw.line([(cx, cy + 52), (cx, cy + 126)], fill=(138, 144, 156, 255), width=10)
    draw.polygon([(cx - 12, cy + 52), (cx + 12, cy + 52), (cx, cy + 80)], fill=(108, 114, 126, 255))

    # Head shadow.
    shadow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse(
        [cx - 62, cy - 54, cx + 62, cy + 70], fill=(40, 10, 10, 90)
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(10))
    image.alpha_composite(shadow)

    # Head.
    draw.ellipse([cx - 58, cy - 58, cx + 58, cy + 58], fill=(208, 48, 58, 255))
    draw.ellipse([cx - 58, cy - 58, cx + 58, cy + 58], outline=(150, 24, 34, 255), width=4)
    draw.ellipse([cx - 36, cy - 44, cx + 2, cy - 16], fill=(236, 107, 115, 255))
    draw.ellipse([cx - 27, cy - 36, cx - 13, cy - 24], fill=(255, 201, 205, 255))
    draw.arc([cx - 54, cy - 54, cx + 54, cy + 54], start=200, end=330, fill=(232, 100, 108, 255), width=5)

    # Collar.
    draw.rounded_rectangle([cx - 20, cy + 42, cx + 20, cy + 68], radius=10, fill=(160, 30, 38, 255))


def main() -> None:
    ASSETS.mkdir(exist_ok=True)

    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    background = vertical_gradient(SIZE, SIZE, (30, 48, 78), (10, 17, 31)).convert("RGBA")

    # Soft blue glow in the upper left.
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([-260, -300, 700, 500], fill=(96, 152, 220, 58))
    glow = glow.filter(ImageFilter.GaussianBlur(130))
    background.alpha_composite(glow)

    canvas.paste(background, (0, 0), rounded_mask(SIZE, 232))

    # A discreet fullscreen frame behind the note.
    frame = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame)
    fd.rounded_rectangle([100, 120, SIZE - 100, SIZE - 120], radius=54, outline=(255, 255, 255, 26), width=3)
    fd.rounded_rectangle([132, 152, SIZE - 132, SIZE - 152], radius=42, outline=(255, 255, 255, 14), width=2)
    canvas.alpha_composite(frame)

    note = sticky_note()
    add_pin(note)

    rotated = note.rotate(-5, resample=Image.BICUBIC, expand=True)

    # Shadow for the note.
    shadow = Image.new("RGBA", rotated.size, (0, 0, 0, 0))
    alpha = rotated.split()[3].point(lambda a: int(a * 0.55))
    shadow.paste((0, 0, 0, 150), (0, 0), alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))

    note_x = (SIZE - rotated.width) // 2
    note_y = (SIZE - rotated.height) // 2 + 26
    canvas.alpha_composite(shadow, (note_x + 6, note_y + 42))
    canvas.alpha_composite(rotated, (note_x, note_y))

    # Small floating-highlight accents in the top-right.
    accent = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ad = ImageDraw.Draw(accent)
    for i, (x, y, r) in enumerate([(830, 250, 9), (866, 214, 6), (798, 292, 5)]):
        ad.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 90 - i * 20))
    canvas.alpha_composite(accent)

    iconset = ASSETS / "AppIcon.iconset"
    if iconset.exists():
        for f in iconset.iterdir():
            f.unlink()
    iconset.mkdir(exist_ok=True)

    for size in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            pixel = size * scale
            resized = canvas.resize((pixel, pixel), Image.LANCZOS)
            name = f"icon_{size}x{size}{'@2x' if scale == 2 else ''}.png"
            resized.save(iconset / name, "PNG")

    icns = ASSETS / "AppIcon.icns"
    subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(icns)], check=True)
    print(f"wrote {icns}")
    preview = ASSETS / "AppIcon-1024.png"
    canvas.resize((1024, 1024), Image.LANCZOS).save(preview)
    print(f"wrote {preview}")


if __name__ == "__main__":
    main()
