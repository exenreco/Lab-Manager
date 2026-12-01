"""Export uncropped native launch artwork from the shared app icon."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
master = Image.open(ROOT / 'assets/app-icon.png').convert('RGBA')
res = ROOT / 'mobile/android/app/src/main/res'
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

folder = ROOT / 'mobile/ios/Runner/Assets.xcassets/LaunchImage.imageset'
for scale, suffix in [(1, ''), (2, '@2x'), (3, '@3x')]:
    master.resize((160 * scale,) * 2, Image.Resampling.LANCZOS).save(folder / f'LaunchImage{suffix}.png')
print('Exported Android and iOS splash artwork')
