#!/usr/bin/env python3
"""Compose the README proof strips from the tracked Play Store phone captures.

The store screenshots in docs/store_listing/screenshots/phone/ are unmodified
Android framebuffer crops below a 240 px caption band that
scripts/compose-store-screenshots.py adds. This script removes that band, so the
README shows only app pixels. It puts the panels on a transparent canvas that
reads on GitHub's light and dark themes.

Usage: python3 scripts/compose-readme-strips.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PHONE = ROOT / 'docs/store_listing/screenshots/phone'
OUT = ROOT / 'assets/readme'
BAND = 240  # caption band height of the composed phone screenshots

STRIPS = {
    'showcase.webp': ['01-mandelbrot', '02-julia', '03-mandelbulb', '04-catalog'],
    'shape-and-keep.webp': ['05-palette', '06-export', '07-looper'],
}
PANEL_W = 420
GAP = 28
RADIUS = 30
BORDER = (128, 128, 160, 110)


def panel(name):
    shot = Image.open(PHONE / f'{name}.png').convert('RGB')
    app = shot.crop((0, BAND, shot.width, shot.height))
    height = round(app.height * PANEL_W / app.width)
    app = app.resize((PANEL_W, height), Image.LANCZOS).convert('RGBA')
    box = [0, 0, PANEL_W - 1, height - 1]
    mask = Image.new('L', app.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, RADIUS, fill=255)
    app.putalpha(mask)
    ImageDraw.Draw(app).rounded_rectangle(box, RADIUS, outline=BORDER, width=2)
    return app


def main():
    for out, names in STRIPS.items():
        panels = [panel(name) for name in names]
        width = len(panels) * PANEL_W + (len(panels) - 1) * GAP
        canvas = Image.new('RGBA', (width, max(p.height for p in panels)))
        for i, p in enumerate(panels):
            canvas.alpha_composite(p, (i * (PANEL_W + GAP), 0))
        canvas.save(OUT / out, 'WEBP', quality=84, method=6)
        print(f'{out}: {canvas.width}x{canvas.height}, '
              f'{(OUT / out).stat().st_size // 1024} KiB')


if __name__ == '__main__':
    main()
