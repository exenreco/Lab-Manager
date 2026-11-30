"""Export platform icon sizes from the shared transparent glass master.
Run cargo run --example render_brand_icon first. Requires Pillow for exports.
"""
from pathlib import Path
import json
from PIL import Image

master = Image.open('assets/app-icon.png').convert('RGBA')
master.save('assets/app-icon.ico', sizes=[(n,n) for n in (16,24,32,48,64,128,256)])
master.save('assets/app-icon.icns')
master.resize((512,512), Image.Resampling.LANCZOS).save('assets/app-icon-512.png')
flat = Image.new('RGBA', master.size, '#141816')
flat.alpha_composite(master)
flat = flat.convert('RGB')
for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    flat.resize((size,size), Image.Resampling.LANCZOS).save(f'mobile/android/app/src/main/res/mipmap-{density}/ic_launcher.png')
root = Path('mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset')
for item in json.loads((root/'Contents.json').read_text())['images']:
    if 'filename' in item:
        size = round(float(item['size'].split('x')[0]) * float(item['scale'].rstrip('x')))
        flat.resize((size,size), Image.Resampling.LANCZOS).save(root/item['filename'])
foreground = Image.new('RGBA',(432,432))
foreground.alpha_composite(master.resize((288,288),Image.Resampling.LANCZOS), (72,72))
root = Path('mobile/android/app/src/main/res')
(root/'drawable/app_icon_foreground.png').parent.mkdir(exist_ok=True)
foreground.save(root/'drawable/app_icon_foreground.png')
(root/'values/app_icon_colors.xml').write_text('<resources><color name="app_icon_background">#141816</color></resources>')
for version in ['v26','v33']:
    folder = root/f'mipmap-anydpi-{version}'
    folder.mkdir(exist_ok=True)
    mono = '<monochrome android:drawable="@drawable/app_icon_monochrome"/>' if version=='v33' else ''
    (folder/'ic_launcher.xml').write_text(f'<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/app_icon_background"/><foreground android:drawable="@drawable/app_icon_foreground"/>{mono}</adaptive-icon>')
(root/'drawable/app_icon_monochrome.xml').write_text('<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="24" android:viewportHeight="24"><path android:fillColor="@android:color/transparent" android:strokeColor="#FFFFFFFF" android:strokeWidth="1.4" android:pathData="M7,6L17,6Q18,6 18,7L18,10Q18,11 17,11L7,11Q6,11 6,10L6,7Q6,6 7,6M7,13L17,13Q18,13 18,14L18,17Q18,18 17,18L7,18Q6,18 6,17L6,14Q6,13 7,13M8,8.5L9,8.5M14,8.5L16,8.5M8,15.5L9,15.5M14,15.5L16,15.5"/></vector>')
print('Exported Windows, macOS, Linux, Android adaptive and iOS icon assets')
