#!/usr/bin/env python3
"""Generates the Android and iOS launcher icons from the site's own logo.

Source: tool/brand/logo_b64_part*.txt, a base64 WebP copy of
https://ramadans.site/apple-touch-icon.png kept in the repo so a build never
depends on the live site. Run from the project root before `flutter build`.
Needs Pillow (the workflow pins pillow==11.3.0).
"""
import base64
import glob
import io
import json
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

ANDROID_ICONS = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
}


def load_logo():
    text = ''
    for name in sorted(glob.glob(os.path.join(ROOT, 'tool', 'brand', 'logo_b64_part*.txt'))):
        with io.open(name, encoding='utf-8') as handle:
            text += handle.read()
    data = base64.b64decode(''.join(text.split()))
    return Image.open(io.BytesIO(data)).convert('RGB')


def resize(logo, size):
    if logo.size == (size, size):
        return logo
    return logo.resize((size, size), Image.LANCZOS)


def main():
    logo = load_logo()
    written = 0

    for density, size in ANDROID_ICONS.items():
        path = os.path.join(
            ROOT, 'android', 'app', 'src', 'main', 'res', 'mipmap-' + density, 'ic_launcher.png')
        resize(logo, size).save(path, format='PNG', optimize=True)
        written += 1

    icon_dir = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
    with io.open(os.path.join(icon_dir, 'Contents.json'), encoding='utf-8') as handle:
        contents = json.load(handle)

    for entry in contents.get('images', []):
        filename = entry.get('filename')
        if not filename:
            continue
        base = float(str(entry['size']).split('x')[0])
        scale = float(str(entry['scale']).replace('x', ''))
        pixels = int(round(base * scale))
        resize(logo, pixels).save(os.path.join(icon_dir, filename), format='PNG', optimize=True)
        written += 1

    print('generated %d icon files from the site logo' % written)


if __name__ == '__main__':
    main()
