"""Renders the AdaptFit mark into every Android, iOS and web icon file.

Usage (from the frontend folder, after tool/setup_platforms.ps1):  python tool/make_icons.py
Needs:  pip install pillow numpy
Only overwrites icon files that already exist, so run it after `flutter create`.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
S = 1024
FLAME = np.array([0xFF, 0x7A, 0x1A], dtype=float)
AMBER = np.array([0xFF, 0xB3, 0x47], dtype=float)


def gradient(size):
    ys, xs = np.mgrid[0:size, 0:size]
    t = ((xs + ys) / (2.0 * (size - 1)))[..., None]
    rgb = FLAME * (1 - t) + AMBER * t
    return Image.fromarray(rgb.astype('uint8'), 'RGB').convert('RGBA')


def mark(scale=1.0, size=S):
    """White mark on a transparent layer. Same coordinates as _LogoMarkPainter (100 x 100 grid)."""
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    k = size / 100.0 * scale
    off = size * (1 - scale) / 2

    def P(x, y):
        return (off + x * k, off + y * k)

    def line(a, b, w, alpha=255):
        (x1, y1), (x2, y2) = P(*a), P(*b)
        r = w * k / 2
        d.line([(x1, y1), (x2, y2)], fill=(255, 255, 255, alpha), width=int(round(w * k)))
        for x, y in ((x1, y1), (x2, y2)):
            d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, alpha))

    line((20, 20), (80, 20), 3.6)
    line((19, 11), (19, 29), 5)
    line((81, 11), (81, 29), 5)
    line((26, 14), (26, 26), 4.4)
    line((74, 14), (74, 26), 4.4)
    line((50, 42), (35.6, 21.5), 5)
    line((50, 42), (64.4, 21.5), 5)
    cx, cy = P(50, 30)
    r = 6 * k
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 255, 255, 255))
    line((50, 43), (50, 58), 9)
    for cxm, top, alpha in ((32, 74, 150), (50, 67, 205), (68, 58, 255)):
        x1, y1 = P(cxm - 5.5, top)
        x2, y2 = P(cxm + 5.5, 86)
        d.rounded_rectangle([x1, y1, x2, y2], radius=3 * k, fill=(255, 255, 255, alpha))
    return layer


def rounded_master():
    base = gradient(S)
    base.alpha_composite(mark(1.0))
    m = Image.new('L', (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * 0.3), fill=255)
    base.putalpha(m)
    return base


def full_bleed_master(opaque):
    base = gradient(S)
    base.alpha_composite(mark(0.72))
    return base.convert('RGB') if opaque else base


ROUND = rounded_master()
BLEED = full_bleed_master(opaque=True)

targets = []  # (relative path, size, master)
for folder, px in (('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)):
    targets.append((f'android/app/src/main/res/mipmap-{folder}/ic_launcher.png', px, ROUND))
targets += [
    ('web/favicon.png', 32, ROUND),
    ('web/icons/Icon-192.png', 192, ROUND),
    ('web/icons/Icon-512.png', 512, ROUND),
    ('web/icons/Icon-maskable-192.png', 192, BLEED),
    ('web/icons/Icon-maskable-512.png', 512, BLEED),
]
ios_dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for name, px in (
    ('Icon-App-20x20@1x', 20), ('Icon-App-20x20@2x', 40), ('Icon-App-20x20@3x', 60),
    ('Icon-App-29x29@1x', 29), ('Icon-App-29x29@2x', 58), ('Icon-App-29x29@3x', 87),
    ('Icon-App-40x40@1x', 40), ('Icon-App-40x40@2x', 80), ('Icon-App-40x40@3x', 120),
    ('Icon-App-60x60@2x', 120), ('Icon-App-60x60@3x', 180),
    ('Icon-App-76x76@1x', 76), ('Icon-App-76x76@2x', 152), ('Icon-App-83.5x83.5@2x', 167),
    ('Icon-App-1024x1024@1x', 1024),
):
    targets.append((f'{ios_dir}/{name}.png', px, BLEED))  # iOS needs opaque, square icons

only_existing = '--force' not in sys.argv
args = [a for a in sys.argv[1:] if not a.startswith('--')]
out_root = os.path.abspath(args[0]) if args else ROOT
written = 0
for rel, px, master in targets:
    dest = os.path.join(out_root, *rel.split('/'))
    if only_existing and not os.path.exists(dest) and out_root == ROOT:
        continue
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    master.resize((px, px), Image.LANCZOS).save(dest)
    written += 1
print(f'Wrote {written} icon files')
