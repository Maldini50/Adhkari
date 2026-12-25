"""Generate the original Adhkari launcher artwork. Requires Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
scale = 2
size = 1024
im = Image.new("RGB", (size * scale, size * scale), "#123d32")
d = ImageDraw.Draw(im)
def box(coords): return tuple(int(v * scale) for v in coords)
def line(points, color, width):
    d.line([(int(x * scale), int(y * scale)) for x, y in points],
           fill=color, width=width * scale, joint="curve")
def ellipse(coords, color, fill=None, width=1):
    d.ellipse(box(coords), fill=fill, outline=color, width=width * scale)
gold = "#c5a55a"
muted = "#204b3e"
for r in (375, 415, 455):
    ellipse((512-r, 512-r, 512+r, 512+r), muted, width=2)
# A pointed arch frames the open book.
arch = [(245, 756), (245, 489), (251, 425), (269, 370), (302, 322),
        (347, 280), (401, 249), (460, 224), (512, 191), (564, 224),
        (623, 249), (677, 280), (722, 322), (755, 370), (773, 425),
        (779, 489), (779, 756)]
line(arch, gold, 16)
ellipse((444, 304, 580, 440), gold, fill=gold)
ellipse((481, 287, 599, 405), "#123d32", fill="#123d32")
left = [(512, 568), (479, 545), (432, 526), (377, 516), (307, 521),
        (307, 680), (374, 674), (431, 683), (478, 701), (512, 724)]
right = [(1024-x, y) for x, y in left]
line(left, gold, 16)
line(right, gold, 16)
line([(512, 568), (512, 724)], gold, 14)
line([(332, 567), (382, 564), (430, 573), (474, 592)], gold, 8)
line([(692, 567), (642, 564), (594, 573), (550, 592)], gold, 8)
im = im.resize((size, size), Image.Resampling.LANCZOS)
ios = root / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
for dest in ios.glob("*.png"):
    with Image.open(dest) as old: dims = old.size
    im.resize(dims, Image.Resampling.LANCZOS).save(dest)
for dest in (root / "android/app/src/main/res").glob("mipmap-*/ic_launcher.png"):
    with Image.open(dest) as old: dims = old.size
    icon = im.convert("RGBA")
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size-1, size-1), radius=210, fill=255)
    icon.putalpha(mask)
    icon.resize(dims, Image.Resampling.LANCZOS).save(dest)
launch = root / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
for filename, pixels in [("LaunchImage.png", 128), ("LaunchImage@2x.png", 256), ("LaunchImage@3x.png", 384)]:
    im.resize((pixels, pixels), Image.Resampling.LANCZOS).save(launch / filename)
android_launch = root / "android/app/src/main/res/drawable-nodpi"
android_launch.mkdir(exist_ok=True)
im.resize((256, 256), Image.Resampling.LANCZOS).save(android_launch / "launch_logo.png")
