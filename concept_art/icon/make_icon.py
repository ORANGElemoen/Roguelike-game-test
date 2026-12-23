import sys, math, random
from PIL import Image, ImageDraw, ImageFilter
OUT = sys.argv[1]
S = 1024
SS = 4  # supersample factor for the big master

def lerp(a, b, t): return tuple(int(a[i] + (b[i]-a[i])*t) for i in range(3))

def draw(size_hint, with_tally=True):
    W = S*SS if size_hint >= 128 else S*2
    k = W / S
    P = lambda x, y: (x*k, y*k)
    img = Image.new("RGBA", (W, W), (0,0,0,0))
    # rounded square mask
    mask = Image.new("L", (W, W), 0)
    md = ImageDraw.Draw(mask)
    pad = 28*k; r = 190*k
    md.rounded_rectangle([pad, pad, W-pad, W-pad], radius=r, fill=255)
    # dusk gradient sky
    sky = Image.new("RGB", (W, W))
    sd = ImageDraw.Draw(sky)
    top, mid, low = (58, 36, 72), (138, 72, 82), (226, 150, 104)
    for y in range(W):
        t = y / W
        c = lerp(top, mid, t/0.55) if t < 0.55 else lerp(mid, low, (t-0.55)/0.45)
        sd.line([(0, y), (W, y)], fill=c)
    # soft sun glow behind the peak
    glow = Image.new("L", (W, W), 0)
    ImageDraw.Draw(glow).ellipse([P(300, 170), P(760, 630)], fill=120)
    glow = glow.filter(ImageFilter.GaussianBlur(90*k))
    sky = Image.composite(Image.new("RGB", (W, W), (248, 214, 170)), sky, glow)
    d = ImageDraw.Draw(sky)
    # stars
    rnd = random.Random(7)
    if size_hint >= 48:
        for _ in range(14):
            x, y = rnd.uniform(90, 930), rnd.uniform(90, 330)
            if 330 < x < 700: continue
            rr = rnd.uniform(3, 6)
            d.ellipse([P(x-rr, y-rr), P(x+rr, y+rr)], fill=(246, 226, 200))
    # back ridge
    d.polygon([P(-10, 690), P(170, 520), P(300, 610), P(420, 540), P(560, 700), P(-10, 760)], fill=(122, 62, 58))
    d.polygon([P(600, 640), P(780, 470), P(900, 560), P(1040, 500), P(1040, 760), P(600, 760)], fill=(110, 56, 56))
    # main mountain facets (low-poly)
    peak = (512, 190)
    base_y = 860
    lit, lit2, shade, shade2 = (222, 132, 78), (201, 112, 64), (150, 76, 48), (124, 60, 42)
    d.polygon([P(*peak), P(130, base_y), P(400, base_y)], fill=lit)
    d.polygon([P(*peak), P(400, base_y), P(520, 560)], fill=lit2)
    d.polygon([P(*peak), P(520, 560), P(620, base_y), P(400, base_y)], fill=lit2)
    d.polygon([P(*peak), P(520, 560), P(700, 470)], fill=shade)
    d.polygon([P(*peak), P(700, 470), P(900, base_y)], fill=shade)
    d.polygon([P(520, 560), P(700, 470), P(900, base_y), P(620, base_y)], fill=shade2)
    d.polygon([P(130, base_y), P(260, 640), P(400, base_y)], fill=(232, 150, 92))
    # snow cap
    snow_l, snow_r = (246, 234, 210), (206, 190, 170)
    d.polygon([P(*peak), P(380, 410), P(430, 380), P(470, 430), P(512, 395)], fill=snow_l)
    d.polygon([P(*peak), P(512, 395), P(560, 440), P(600, 385), P(650, 405)], fill=snow_r)
    # summit flag
    d.line([P(512, 194), P(512, 92)], fill=(52, 30, 30), width=int(12*k))
    d.polygon([P(518, 96), P(612, 116), P(518, 146)], fill=(232, 96, 54))
    # dark ground band
    d.polygon([P(0, 805), P(240, 782), P(520, 806), P(780, 780), P(1024, 800), P(1024, 1024), P(0, 1024)], fill=(46, 28, 30))
    if with_tally:
        cream = (246, 236, 214); ink = (30, 18, 20); orange = (232, 110, 60)
        def stroke(a, b, w, col):
            d.line([P(*a), P(*b)], fill=col, width=int(w*k))
            for (x, y) in (a, b):
                d.ellipse([P(x-w/2, y-w/2), P(x+w/2, y+w/2)], fill=col)
        xs = [392, 462, 532, 602]
        tilts = [-7, 4, -3, 6]
        for x, t in zip(xs, tilts):
            stroke((x+t, 838), (x-t, 930), 44, ink)
        for x, t in zip(xs, tilts):
            stroke((x+t, 838), (x-t, 930), 26, cream)
        stroke((350, 918), (650, 850), 46, ink)
        stroke((350, 918), (650, 850), 26, orange)
    if not with_tally:
        c = (150*k, 60*k, W-150*k, W-90*k)
        sky = sky.crop(tuple(int(v) for v in c)).resize((W, W), Image.LANCZOS)
    img.paste(sky, (0, 0), mask)
    # outline ring
    od = ImageDraw.Draw(img)
    od.rounded_rectangle([pad, pad, W-pad, W-pad], radius=r, outline=(38, 22, 26), width=int(26*k))
    od.rounded_rectangle([pad+26*k, pad+26*k, W-pad-26*k, W-pad-26*k], radius=r-26*k, outline=(238, 200, 150, 120), width=int(6*k))
    return img

def at(size):
    big = draw(size, with_tally=size >= 48)
    return big.resize((size, size), Image.LANCZOS)

sizes = [16, 24, 32, 48, 64, 128, 256]
frames = [at(s) for s in sizes]
master = at(1024); master.save(f"{OUT}/summit_tally_icon_1024.png")
at(512).save(f"{OUT}/summit_tally_icon_512.png")
at(256).save(f"{OUT}/summit_tally_icon_256.png")
frames[-1].save(f"{OUT}/summit_tally.ico", format="ICO", sizes=[(s, s) for s in sizes], append_images=frames[:-1])
# preview sheet
sheet = Image.new("RGBA", (1180, 560), (32, 26, 34, 255))
sd = ImageDraw.Draw(sheet)
sheet.paste(at(512), (20, 24), at(512))
x = 560
for s in [256, 128, 64, 48, 32, 24, 16]:
    f = at(s)
    y = 24 if s >= 128 else (300 if s == 64 else 300)
    sheet.paste(f, (x, 24 if s == 256 else 24), f) if s == 256 else None
for i, s in enumerate([128, 64, 48, 32, 24, 16]):
    f = at(s)
    px = 840 + [0, 150, 230, 0, 60, 110][i] if False else None
cx = 830
sheet.paste(at(256), (560, 24), at(256))
row_y = 320
xx = 560
for s in [128, 64, 48, 32, 24, 16]:
    f = at(s)
    sheet.paste(f, (xx, row_y + (128 - s)), f)
    xx += s + 24
sheet.save(f"{OUT}/icon_sizes_preview.png")
print("ok")
