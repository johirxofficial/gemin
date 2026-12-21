#!/usr/bin/env python3
"""Generate original Gemin brand assets from geometric primitives.

Requires Python 3.10+, Pillow 10+, and the bundled Sora/Manrope variable fonts.
Usage (from the project root): python tool/generate_brand_assets.py
"""
from __future__ import annotations

import math
from pathlib import Path
from typing import Iterable

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONT_DIR = ROOT / "assets" / "fonts"
OUT_DIR = ROOT / "assets" / "branding"
OUT_DIR.mkdir(parents=True, exist_ok=True)

INK = (8, 12, 18)
SURFACE = (15, 22, 33)
SURFACE_HIGH = (22, 32, 46)
AMBER = (255, 180, 84)
AQUA = (91, 214, 196)
CREAM = (244, 241, 234)
MUTED = (154, 168, 186)

FACETS = [
    # (points, fill) — crown and pavilion facets of the Gemin gem.
    ([(0.20, 0.44), (0.33, 0.29), (0.37, 0.455)], (255, 196, 110)),
    ([(0.33, 0.29), (0.67, 0.29), (0.63, 0.455), (0.37, 0.455)], (255, 224, 166)),
    ([(0.67, 0.29), (0.80, 0.44), (0.63, 0.455)], (255, 182, 90)),
    ([(0.20, 0.44), (0.37, 0.455), (0.50, 0.80)], (255, 155, 77)),
    ([(0.37, 0.455), (0.63, 0.455), (0.50, 0.80)], (255, 185, 87)),
    ([(0.63, 0.455), (0.80, 0.44), (0.50, 0.80)], (233, 130, 60)),
]
PLAY = [(0.472, 0.386), (0.472, 0.574), (0.614, 0.480)]
SPARK = (0.742, 0.242, 0.034)


def font(name: str, size: int, weight: str | None = None) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(FONT_DIR / name), size)
    if weight:
        try:
            face.set_variation_by_name(weight)
        except Exception:
            try:
                face.set_variation_by_axes([700 if weight.lower() in {"bold", "extrabold"} else 500])
            except Exception:
                pass
    return face


def vertical_gradient(size: tuple[int, int], top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    w, h = size
    base = Image.new("RGB", (1, h))
    px = base.load()
    for y in range(h):
        t = y / max(1, h - 1)
        px[0, y] = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return base.resize((w, h), Image.Resampling.BILINEAR).convert("RGBA")


def draw_glow(canvas: Image.Image, center: tuple[float, float], radius: float, color: tuple[int, int, int], alpha: int) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center
    steps = 28
    for i in range(steps, 0, -1):
        t = i / steps
        r = radius * t
        a = round(alpha * (1 - t) ** 2)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(*color, a))
    layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.08))
    canvas.alpha_composite(layer)


def draw_gem(canvas: Image.Image, box: tuple[float, float, float, float], outline: bool = False) -> None:
    """Draw the faceted gem + play cutout inside box (x, y, width, height)."""
    x, y, w, h = box
    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)

    def pt(p: tuple[float, float]) -> tuple[float, float]:
        return (x + p[0] * w, y + p[1] * h)

    if outline:
        # Trace the outer gem silhouette for a decorative, airy variant.
        outer = [(0.20, 0.44), (0.33, 0.29), (0.67, 0.29), (0.80, 0.44), (0.50, 0.80)]
        d.line([pt(p) for p in outer] + [pt(outer[0])], fill=(255, 180, 84, 55), width=max(2, round(w * 0.008)), joint="curve")
        canvas.alpha_composite(overlay)
        return

    for points, fill in FACETS:
        d.polygon([pt(p) for p in points], fill=(*fill, 255))

    # Delicate facet seams keep the mark legible at launcher sizes.
    seam = (11, 16, 24, 70)
    seam_width = max(1, round(w * 0.006))
    for a, b in [((0.33, 0.29), (0.37, 0.455)), ((0.67, 0.29), (0.63, 0.455)),
                 ((0.20, 0.44), (0.37, 0.455)), ((0.80, 0.44), (0.63, 0.455)),
                 ((0.37, 0.455), (0.50, 0.80)), ((0.63, 0.455), (0.50, 0.80))]:
        d.line([pt(a), pt(b)], fill=seam, width=seam_width)

    # Play cutout.
    d.polygon([pt(p) for p in PLAY], fill=(8, 12, 18, 255))

    # Aqua "live signal" spark.
    sx, sy, sr = SPARK
    cx, cy, r = x + sx * w, y + sy * h, sr * w
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(*AQUA, 255))
    canvas.alpha_composite(overlay)


def rounded_tile(size: int, radius_ratio: float = 0.225) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    tile_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(tile_mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=round(size * radius_ratio), fill=255)

    bg = vertical_gradient((size, size), SURFACE_HIGH, INK)
    draw_glow(bg, (size * 0.5, size * 0.47), size * 0.6, AMBER, 46)
    canvas.paste(bg, (0, 0), tile_mask)

    d = ImageDraw.Draw(canvas)
    border = max(2, round(size * 0.012))
    d.rounded_rectangle(
        (border // 2, border // 2, size - 1 - border // 2, size - 1 - border // 2),
        radius=round(size * radius_ratio),
        outline=(255, 255, 255, 26),
        width=border,
    )
    return canvas


def save(canvas: Image.Image, name: str, final_size: tuple[int, int]) -> None:
    out = canvas.resize(final_size, Image.Resampling.LANCZOS)
    out.save(OUT_DIR / name, optimize=True)
    print(f"wrote {name} {out.size[0]}x{out.size[1]}")


def draw_tracked(draw: ImageDraw.ImageDraw, xy: tuple[float, float], text: str, face: ImageFont.FreeTypeFont, fill: tuple[int, ...], tracking: float) -> float:
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=face, fill=fill)
        x += draw.textlength(ch, font=face) + tracking
    return x


def tracked_width(draw: ImageDraw.ImageDraw, text: str, face: ImageFont.FreeTypeFont, tracking: float) -> float:
    return sum(draw.textlength(ch, font=face) for ch in text) + tracking * max(0, len(text) - 1)


def make_app_icon() -> None:
    scale = 2
    s = 1024 * scale
    tile = rounded_tile(s)
    draw_gem(tile, (s * 0.02, s * 0.01, s * 0.96, s * 0.96))
    save(tile, "app_icon.png", (1024, 1024))


def make_icon_foreground() -> None:
    scale = 2
    s = 1024 * scale
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    # Gem sits inside the adaptive-icon safe zone (central ~66% circle).
    draw_gem(canvas, (s * -0.015, s * 0.0, s * 1.03, s * 1.03))
    save(canvas, "app_icon_foreground.png", (1024, 1024))


def make_logo_mark() -> None:
    scale = 2
    s = 512 * scale
    tile = rounded_tile(s, radius_ratio=0.23)
    draw_gem(tile, (s * 0.02, s * 0.01, s * 0.96, s * 0.96))
    save(tile, "logo_mark.png", (512, 512))


def make_splash_mark() -> None:
    scale = 3
    s = 288 * scale
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw_gem(canvas, (s * 0.12, s * 0.12, s * 0.76, s * 0.76))
    save(canvas, "splash_mark.png", (288, 288))


def make_tv_banner() -> None:
    scale = 3
    w, h = 320 * scale, 180 * scale
    canvas = vertical_gradient((w, h), SURFACE_HIGH, INK)
    draw_glow(canvas, (w * 0.16, h * 0.5), h * 0.9, AMBER, 42)
    draw_gem(canvas, (w * 0.055, h * 0.20, h * 0.60, h * 0.60))
    d = ImageDraw.Draw(canvas)
    title_font = font("Sora-Variable.ttf", round(39 * scale), "Bold")
    tag_font = font("Manrope-Variable.ttf", round(8.5 * scale), "Bold")
    x0 = round(118 * scale)
    draw_tracked(d, (x0, round(48 * scale)), "GEMIN", title_font, (*CREAM, 255), 1.8 * scale)
    d.line((x0, round(101 * scale), round(288 * scale), round(101 * scale)), fill=(*AMBER, 230), width=max(2, round(2 * scale)))
    draw_tracked(d, (x0, round(112 * scale)), "LIVE TV, IN FOCUS", tag_font, (*MUTED, 255), 2.0 * scale)
    save(canvas, "tv_banner.png", (320, 180))


def make_readme_banner() -> None:
    scale = 2
    w, h = 1280 * scale, 400 * scale
    canvas = vertical_gradient((w, h), (18, 27, 41), INK)
    draw_glow(canvas, (w * 0.17, h * 0.55), h * 1.1, AMBER, 44)
    draw_glow(canvas, (w * 0.92, h * 0.1), h * 0.7, AQUA, 26)

    d = ImageDraw.Draw(canvas)
    # Fine horizon rule + decorative gem outline.
    d.line((0, h * 0.84, w, h * 0.84), fill=(255, 255, 255, 18), width=max(2, round(1.5 * scale)))
    draw_gem(canvas, (w * 0.675, h * 0.10, h * 0.78, h * 0.78), outline=True)

    tile_size = 250 * scale
    tile = rounded_tile(tile_size, radius_ratio=0.23)
    draw_gem(tile, (tile_size * 0.02, tile_size * 0.01, tile_size * 0.96, tile_size * 0.96))
    canvas.alpha_composite(tile, (round(86 * scale), round(75 * scale)))

    d = ImageDraw.Draw(canvas)
    title_font = font("Sora-Variable.ttf", round(108 * scale), "Bold")
    tag_font = font("Manrope-Variable.ttf", round(32 * scale), "Medium")
    kicker = font("Manrope-Variable.ttf", round(14 * scale), "Bold")

    tx = round(378 * scale)
    draw_tracked(d, (tx, round(88 * scale)), "GEMIN", title_font, (*CREAM, 255), 4.0 * scale)
    d.text((tx, round(206 * scale)), "Live TV, in focus.", font=tag_font, fill=(*AMBER, 255))
    d.line((tx, round(274 * scale), tx + 72 * scale, round(274 * scale)), fill=(*AQUA, 230), width=round(3 * scale))
    draw_tracked(
        d,
        (tx, round(294 * scale)),
        "OPEN-SOURCE LIVE TV FOR ANDROID + ANDROID TV",
        kicker,
        (*MUTED, 255),
        2.4 * scale,
    )
    save(canvas, "readme_banner.png", (1280, 400))


def main() -> None:
    make_app_icon()
    make_icon_foreground()
    make_logo_mark()
    make_splash_mark()
    make_tv_banner()
    make_readme_banner()


if __name__ == "__main__":
    main()
