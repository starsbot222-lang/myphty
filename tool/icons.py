"""Writes web/favicon.png and web/icons/ from the logo, a square picture:
python tool/icons.py branding/bot-avatar-myphty.png
Needs Pillow."""
import pathlib, sys
from PIL import Image, ImageDraw, ImageFilter

WEB = pathlib.Path(__file__).parent.parent / "web"
logo = Image.open(sys.argv[1]).convert("RGB").resize((1024, 1024), Image.LANCZOS)
for name, size in ("Icon-192", 192), ("Icon-512", 512), ("Icon-maskable-192", 192), ("Icon-maskable-512", 512):
    small = logo.resize((size, size), Image.LANCZOS)
    small.quantize(256, dither=Image.Dither.FLOYDSTEINBERG).save(WEB / "icons" / f"{name}.png", optimize=True)

# In a tab it is no larger than a letter: round, with the name as wide as it can
# be, and the strokes bolder and brighter.
word = logo.convert("L").point(lambda v: max(0, min(255, (v - 70) * 3)))
ImageDraw.Draw(word).ellipse((30, 30, 993, 993), outline=0, width=24)  # without the ring
word = word.filter(ImageFilter.MaxFilter(15))
bold = Image.composite(Image.new("RGB", logo.size, "#FFF1DC"), Image.new("RGB", logo.size, "#3A0A22"), word)
left, _, right, _ = word.getbbox()
half, middle = (right - left) * .53, (left + right) / 2
tab = bold.crop([round(v) for v in (middle - half, 512 - half, middle + half, 512 + half)]).resize((1024, 1024), Image.LANCZOS)
round_ = Image.new("L", (1024, 1024))
ImageDraw.Draw(round_).ellipse((0, 0, 1023, 1023), fill=255)
tab.putalpha(round_)
tab.resize((96, 96), Image.LANCZOS).save(WEB / "favicon.png", optimize=True)
