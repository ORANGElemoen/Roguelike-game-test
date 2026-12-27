"""Paint the gear stand-in pictures from build_gear_icons.py renders.

Each raw render (transparent PNG) goes onto a warm sandstone backdrop with
streaks and cracks like the card paintings, gets a soft drop shadow and a
little brush grain, and is saved as godot_project/assets/ui/gear/<id>.webp
at the card paintings' 384x264.

Nana June's Rope reuses a crop of the tutorial rope painting.

These are cloud stand-ins (26 Dec 2026). Forge paintings should replace
them when the PC art session is back.

    python3 paint_gear_icons.py <dir with raw_<id>.png> <repo root>
"""
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = (384, 264)
WORK = (768, 528)
IDS = ["ice_axe", "prusik_knot", "tally_stick", "summit_flag", "worry_beads"]
## Backdrop tones per gear, so the four don't look the same (top, bottom).
TONES = {
	"ice_axe": ((214, 186, 160), (150, 110, 96)),
	"prusik_knot": ((228, 190, 140), (176, 112, 72)),
	"tally_stick": ((210, 170, 132), (128, 86, 66)),
	"summit_flag": ((236, 208, 168), (190, 140, 104)),
	"worry_beads": ((226, 196, 170), (160, 104, 92)),
}


def backdrop(gid, rng):
	top, bot = TONES[gid]
	w, h = WORK
	im = Image.new("RGB", WORK)
	px = im.load()
	for y in range(h):
		t = y / (h - 1)
		row = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
		for x in range(w):
			px[x, y] = row
	draw = ImageDraw.Draw(im, "RGBA")
	# Vertical streaks of lighter and darker rock, like weathered sandstone.
	for _ in range(26):
		x = rng.uniform(-40, w + 40)
		width = rng.uniform(14, 70)
		light = rng.random() < 0.5
		col = (255, 236, 210, rng.randint(18, 46)) if light else (90, 50, 40, rng.randint(16, 40))
		lean = rng.uniform(-60, 60)
		draw.polygon([(x, -10), (x + width, -10), (x + width + lean, h + 10), (x + lean, h + 10)], fill=col)
	# A few cracks.
	for _ in range(5):
		x, y = rng.uniform(0, w), rng.uniform(0, h)
		pts = [(x, y)]
		for _ in range(6):
			x += rng.uniform(-40, 40)
			y += rng.uniform(10, 40)
			pts.append((x, y))
		draw.line(pts, fill=(70, 40, 34, 90), width=3)
	im = im.filter(ImageFilter.GaussianBlur(6))
	# A soft light from the upper left, so the prop sits in a glow.
	glow = Image.new("L", WORK, 0)
	ImageDraw.Draw(glow).ellipse((w * 0.08, h * 0.0, w * 0.92, h * 1.05), fill=70)
	glow = glow.filter(ImageFilter.GaussianBlur(90))
	im = Image.composite(Image.new("RGB", WORK, (255, 240, 214)), im, glow)
	return im


def grain(im, rng):
	noise = Image.effect_noise(WORK, 18).convert("RGB")
	return ImageChops.blend(im, ImageChops.overlay(im, noise), 0.22)


def paint(raw_path, gid, out_path):
	rng = random.Random(hash(gid) & 0xFFFF)
	prop = Image.open(raw_path).convert("RGBA").resize(WORK, Image.LANCZOS)
	im = backdrop(gid, rng).convert("RGBA")
	alpha = prop.getchannel("A")
	shadow = Image.new("RGBA", WORK, (50, 26, 22, 0))
	shadow.putalpha(alpha.point(lambda a: int(a * 0.45)).filter(ImageFilter.GaussianBlur(10)))
	im.alpha_composite(shadow, (18, 22))
	im.alpha_composite(prop)
	im = grain(im.convert("RGB"), rng)
	im = im.filter(ImageFilter.SMOOTH)
	im.resize(SIZE, Image.LANCZOS).save(out_path, "WEBP", quality=90)


def rope(repo, out_path):
	src = Image.open(repo / "godot_project/assets/ui/tutorial/rope.webp").convert("RGB")
	w, h = src.size
	crop_h = int(w * SIZE[1] / SIZE[0])
	top = int(h * 0.05)
	src.crop((0, top, w, top + crop_h)).resize(SIZE, Image.LANCZOS).save(out_path, "WEBP", quality=90)


def main():
	raw_dir = Path(sys.argv[1])
	repo = Path(sys.argv[2])
	gear = repo / "godot_project/assets/ui/gear"
	for gid in IDS:
		paint(raw_dir / ("raw_%s.png" % gid), gid, gear / ("%s.webp" % gid))
		print("painted", gid)
	rope(repo, gear / "nanas_rope.webp")
	print("painted nanas_rope")


if __name__ == "__main__":
	main()
