"""Export uncropped native launch artwork from the shared app icon."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
import re

ROOT = Path(__file__).resolve().parents[1]
master = Image.open(ROOT / 'assets/app-icon.png').convert('RGBA')
res = ROOT / 'mobile/android/app/src/main/res'
version = re.search(r'^version:\s*([^+\s]+)', (ROOT / 'mobile/pubspec.yaml').read_text(), re.M)[1]
for density, scale in [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]:
    folder = res / f'drawable-{density}'
    folder.mkdir(exist_ok=True)
    # Android 12 masks to a 192dp circle. The full 120dp square, including
    # its corners, fits inside that circle on the 288dp transparent canvas.
    canvas = Image.new('RGBA', (round(288 * scale),) * 2)
    icon = master.resize((round(120 * scale),) * 2, Image.Resampling.LANCZOS)
    offset = round(84 * scale)
    canvas.alpha_composite(icon, (offset, offset))
    canvas.save(folder / 'splash_icon.png')
    master.resize((round(160 * scale),) * 2, Image.Resampling.LANCZOS).save(folder / 'splash_logo.png')
    branding = Image.new('RGBA', (round(200 * scale), round(80 * scale)))
    draw = ImageDraw.Draw(branding)
    for label, y, size, color in [('Lab Manager', 12, 22, '#eeeeee'), (f'Version {version}', 45, 13, '#999999')]:
        font = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', round(size * scale))
        draw.text((100 * scale, y * scale), label, font=font, fill=color, anchor='mt')
    branding.save(folder / 'splash_branding.png')

folder = ROOT / 'mobile/ios/Runner/Assets.xcassets/LaunchImage.imageset'
for scale, suffix in [(1, ''), (2, '@2x'), (3, '@3x')]:
    master.resize((160 * scale,) * 2, Image.Resampling.LANCZOS).save(folder / f'LaunchImage{suffix}.png')
print('Exported Android and iOS splash artwork')
