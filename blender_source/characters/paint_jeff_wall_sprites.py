"""Turns render_jeff_wall_sprites.py's renders into the wall's Jeff sprites:
flat colour (a small palette, like the painted art), a dark plum outline so
he reads on any rock, cropped to a shared frame with his feet at the bottom
centre.

Run: python3 paint_jeff_wall_sprites.py RAW_DIR
Writes godot_project/assets/ui/pitch_wall/jeff_<pose>.png (256 x 256)
"""
import glob
import os
import sys

from PIL import Image, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot_project", "assets", "ui", "pitch_wall")
OUTLINE = (42, 29, 38, 255)
SIZE = 256


def flat(im):
    rgb = ImageEnhance.Color(im.convert("RGB")).enhance(1.35)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.08)
    rgb = rgb.quantize(colors=40, method=Image.Quantize.MEDIANCUT).convert("RGB")
    rgb = rgb.filter(ImageFilter.ModeFilter(3))
    out = rgb.convert("RGBA")
    out.putalpha(im.getchannel("A").point(lambda a: 255 if a > 110 else 0))
    return out


def outline(im, px):
    a = im.getchannel("A").filter(ImageFilter.MaxFilter(px * 2 + 1))
    base = Image.new("RGBA", im.size, OUTLINE)
    base.putalpha(a)
    base.alpha_composite(im)
    return base


def main():
    raw = sys.argv[1] if len(sys.argv) > 1 else "jeff_wall_renders"
    os.makedirs(OUT, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(raw, "raw_jeff_*.png"))):
        im = Image.open(f).convert("RGBA")
        im = outline(flat(im), 5)
        # Same frame for every pose (the render's framing is shared), so
        # the screen can swap poses without Jeff jumping.
        im = im.resize((SIZE, SIZE), Image.LANCZOS)
        name = os.path.basename(f)[4:]
        im.save(os.path.join(OUT, name))
        print(name, im.getbbox())


if __name__ == "__main__":
    main()
