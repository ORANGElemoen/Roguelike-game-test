"""Turns build_pitch_walls.py's renders into the game's wall textures.

Flattens decimation speckles into clean shapes (mode filter), adds a faint
dry-brush grain so the panels sit with the painted art, and darkens the
panel's top and bottom edges a little so stacked bands read as separate
layers of the wall.

Run: python3 paint_pitch_walls.py RAW_DIR
Writes godot_project/assets/ui/pitch_wall/<tag>_<n>.webp
"""
import glob
import os
import random
import sys

from PIL import Image, ImageChops, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot_project", "assets", "ui", "pitch_wall")


def grain(size, seed):
    """Long horizontal dry-brush strokes, as a soft grey mask around 128."""
    rng = random.Random(seed)
    w, h = size
    g = Image.new("L", (w // 4, h // 4), 128)
    px = g.load()
    for _ in range(int(w * h / 90)):
        x, y = rng.randrange(g.width), rng.randrange(g.height)
        length = rng.randint(3, 12)
        v = rng.choice((112, 144))
        for k in range(length):
            if 0 <= x + k < g.width:
                px[x + k, y] = v
    return g.resize(size, Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.2))


def edge_shade(size):
    w, h = size
    m = Image.new("L", (1, h), 255)
    for y in range(h):
        t = min(y, h - 1 - y) / (h * 0.12)
        m.putpixel((0, y), int(255 * (0.78 + 0.22 * min(1.0, t))))
    return m.resize(size)


def paint(path, out_path, seed):
    im = Image.open(path).convert("RGB")
    im = im.filter(ImageFilter.ModeFilter(3))
    g = grain(im.size, seed)
    gr = Image.merge("RGB", (g, g, g))
    im = Image.blend(im, ImageChops.overlay(im, gr), 0.35)
    shade = edge_shade(im.size)
    im = ImageChops.multiply(im, Image.merge("RGB", (shade, shade, shade)))
    im.save(out_path, "WEBP", quality=88, method=6)
    return out_path


def main():
    raw = sys.argv[1] if len(sys.argv) > 1 else "pitch_wall_renders"
    os.makedirs(OUT, exist_ok=True)
    for k, f in enumerate(sorted(glob.glob(os.path.join(raw, "raw_*.png")))):
        name = os.path.basename(f)[4:-4]
        print(paint(f, os.path.join(OUT, name + ".webp"), k))


if __name__ == "__main__":
    main()
