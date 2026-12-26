"""Renders the climbing wall for the pitch screen: one painted panel per
terrain band, two variants each (v0.3 pitch wall, 25 Dec 2026).

The look follows Orange's kept sample S2 (the climb wall's look, see
documentation/ART_STYLE_GUIDE.md): big flat facets of colour, three steps
of light (lit, half-tone, shade) plus a deep tone, coloured shade, key light
from the top left. The rock is a fractured relief (Voronoi cells stepped in
and out, cracks between them), decimated into facets; each facet is
coloured by how it faces the light and rendered flat (emission only), so
the picture is exactly the painted palette.

Bands (style guide section 7):
  jug    warm sandstone, big flat blocky ledges with plum shadows
  crimp  grey slab, fine horizontal edges and thin cracks
  dyno   ice corner: teal-white ice flows and icicles over dark slate
  overhang  Act I's dyno band (26 Dec 2026): a steep warm sandstone roof,
         big jutting lips with deep plum shade under them and a few far-apart
         holds you'd have to jump between; the Lower Slopes have no ice

Run (bpy module, cloud):  python3.11 build_pitch_walls.py OUT_DIR [--samples=N] [--only=jug_1]
Run (desktop Blender):    blender --background --python build_pitch_walls.py -- OUT_DIR
Then: python3 paint_pitch_walls.py OUT_DIR  (brush texture, writes the game files)
"""
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Vector, noise

W, H = 4.4, 2.0          # panel size in metres (the band's 2.2:1 shape)
RES_X, RES_Y = 1056, 480  # render size
SAMPLES = 16
LIGHT = Vector((-0.55, -0.55, 0.63)).normalized()  # from the top left, toward the camera

# Four tones per surface, sRGB: lit, half-tone, shade, deep.
TONES = {
    "sand": ["#eab07a", "#c98450", "#97543a", "#5e3134"],
    "sand_alt": ["#e09c66", "#b8703f", "#8a4a35", "#563033"],
    "slab": ["#dcd5c6", "#aaa398", "#77716f", "#4d4956"],
    "slab_alt": ["#cfc8ba", "#9c968d", "#6c6768", "#46434f"],
    "slate": ["#8696a0", "#5b6a75", "#3e4a56", "#2a323f"],
    "ice": ["#f1fbfa", "#b5e4e7", "#6db6c1", "#3f8597"],
    "ice_alt": ["#e3f5f6", "#9fd6dc", "#5aa3b2", "#356f84"],
    "roof": ["#f0b47c", "#cc8250", "#94503a", "#5a2f34"],
    "roof_alt": ["#e6a46e", "#bd7446", "#874836", "#522b31"],
}


def srgb(hex_str):
    h = hex_str.lstrip("#")
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def lin(c):
    return [((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def hash01(v, seed):
    x = math.sin(v.x * 127.1 + v.y * 311.7 + v.z * 74.7 + seed * 19.19) * 43758.5453
    return x - math.floor(x)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def flat_material():
    """Emission from the "Col" colour attribute: the facet colours as they are."""
    m = bpy.data.materials.new("painted")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(attr.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def surface(name, depth_fn, res=0.02, x_span=1.1, z_span=1.1, decimate=0.12, front=0.0):
    """A grid in the XZ plane facing -Y (the camera), pushed toward the camera
    by depth_fn(x, z), then decimated into facets."""
    bm = bmesh.new()
    nx, nz = int(W * x_span / res), int(H * z_span / res)
    rows = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            x = -W * x_span / 2 + i * res
            z = -H * z_span / 2 + j * res
            row.append(bm.verts.new((x, front - depth_fn(x, z), z)))
        rows.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if decimate < 1.0:
        d = o.modifiers.new("facets", "DECIMATE")
        d.ratio = decimate
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="facets")
    return o


def paint(o, tone_fn, seed, jitter=0.06):
    """Colour each facet by how it faces the light. tone_fn(face_center) ->
    a TONES key (lets one mesh mix sandstone layers, or ice and slate)."""
    me = o.data
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        n = poly.normal
        lam = n.dot(LIGHT)
        tones = TONES[tone_fn(poly.center)]
        if lam > 0.80:
            t = 0
        elif lam > 0.55:
            t = 1
        elif lam > 0.22:
            t = 2
        else:
            t = 3
        c = srgb(tones[t])
        j = (hash01(poly.center * 3.0, seed) - 0.5) * jitter
        c = lin([min(1.0, max(0.0, v + j)) for v in c])
        for li in poly.loop_indices:
            col.data[li].color = (c[0], c[1], c[2], 1.0)
    me.materials.append(bpy.data.materials.get("painted") or flat_material())
    for poly in me.polygons:
        poly.use_smooth = False


def cells(x, z, sx, sz, seed):
    """Voronoi cells stretched by (sx, sz): returns (F1, F2, cell point)."""
    d, p = noise.voronoi(Vector((x / sx, z / sz, seed)))
    return d[0], d[1], p[0]


# ---------------------------------------------------------------- bands

def build_jug(seed):
    """Sandstone: wide flat blocks stepped in and out, deep cracks."""
    def depth(x, z):
        f1, f2, p = cells(x, z, 1.05, 0.34, seed)
        step = 0.22 * hash01(p, seed)
        crack = 0.10 * max(0.0, 1.0 - (f2 - f1) / 0.07)
        # Each block leans out toward its top, so the top edge is a ledge
        # that catches the light.
        rel = (z - p.y * 0.34) / 0.34
        lean = 0.10 * max(0.0, min(1.0, rel + 0.5))
        grain = 0.008 * noise.noise(Vector((x * 5, z * 5, seed)))
        return step - crack + lean + grain
    o = surface("wall", depth, decimate=0.07)
    paint(o, lambda c: "sand" if math.sin(c.z * 7.0 + seed) > -0.3 else "sand_alt", seed)


def build_crimp(seed):
    """Slab: shallow, long thin plates (the edges) and a few cracks."""
    crack_xs = [random.Random(seed + k).uniform(-W * 0.45, W * 0.45) for k in range(2)]
    def depth(x, z):
        f1, f2, p = cells(x, z, 0.75, 0.12, seed)
        step = 0.045 * hash01(p, seed)
        edge = 0.03 * max(0.0, 1.0 - (f2 - f1) / 0.035)
        slab = 0.04 * noise.noise(Vector((x * 0.7, z * 0.7, seed)))
        crack = 0.0
        for cx in crack_xs:
            wob = cx + 0.25 * math.sin(z * 2.2 + cx) + 0.08 * noise.noise(Vector((z * 3, cx, seed)))
            crack += 0.05 * max(0.0, 1.0 - abs(x - wob) / 0.025)
        return step - edge + slab - crack
    o = surface("wall", depth, res=0.016, decimate=0.09)
    paint(o, lambda c: "slab" if noise.noise(Vector((c.x * 0.8, c.z * 0.8, seed))) > -0.15 else "slab_alt", seed)


def build_dyno(seed):
    """Ice corner: dark slate, ice flows running down it, icicles below."""
    rng = random.Random(seed)
    flows = []
    x = -W * 0.55 + rng.uniform(0.0, 0.3)
    while x < W * 0.55:
        w = rng.uniform(0.5, 1.1)
        flows.append((x + w / 2, w / 2, rng.uniform(-0.6, 0.1)))  # centre, half width, foot height
        x += w + rng.uniform(0.3, 0.8)

    def ice_amount(x, z):
        a = 0.0
        for cx, hw, foot in flows:
            # Ragged foot: the flow ends in drips.
            u = (x - cx) / hw
            if abs(u) >= 1.0:
                continue
            # Ragged foot: long pointed drips hang below the flow.
            phase = (x - cx) * 9.0 + seed
            drip = 0.35 * max(0.0, math.cos(phase)) ** 6 + 0.06 * (1 - abs(u))
            if z < foot - drip:
                continue
            t = (1.0 - u * u) * min(1.0, (z - (foot - drip)) / 0.12 + 0.25)
            a = max(a, t)
        return a

    def depth(x, z):
        f1, f2, p = cells(x, z, 0.6, 0.6, seed)
        rock = 0.10 * hash01(p, seed) - 0.05 * max(0.0, 1.0 - (f2 - f1) / 0.06)
        a = ice_amount(x, z)
        if a > 0.0:
            # Ice bulges out, with long vertical ridges.
            ridge = 0.025 * math.sin(x * 22.0 + 2 * noise.noise(Vector((x * 2, z * 0.5, seed))))
            return max(rock, 0.08 + 0.18 * math.sqrt(a) + ridge * a)
        return rock
    o = surface("wall", depth, decimate=0.12)

    def tone(c):
        if ice_amount(c.x, c.z) > 0.05:
            return "ice" if hash01(Vector((round(c.x * 3), 0, 0)), seed) > 0.4 else "ice_alt"
        return "slate"
    paint(o, tone, seed)


def build_overhang(seed):
    """Act I's dyno band: an overhanging sandstone roof. Wide horizontal
    tiers, each leaning out toward its top lip (a roof edge that catches the
    light, deep shade under it), and a few big rounded holds far apart."""
    rng = random.Random(seed)
    holds = [(rng.uniform(-W * 0.48, W * 0.48), rng.uniform(-H * 0.45, H * 0.45), rng.uniform(0.14, 0.22)) for _ in range(4)]

    def depth(x, z):
        tier = 0.95
        wob = 0.10 * noise.noise(Vector((x * 0.9, 0.0, seed))) + 0.04 * math.sin(x * 2.3 + seed)
        u = ((z + wob) / tier) % 1.0
        lean = 0.45 * u ** 1.8          # leans out toward the lip
        under = -0.22 * max(0.0, 1.0 - u / 0.16)  # the shadowed cut under it
        f1, f2, p = cells(x, z, 1.6, 0.8, seed)
        block = 0.03 * hash01(p, seed) - 0.02 * max(0.0, 1.0 - (f2 - f1) / 0.04)
        hold = 0.0
        for hx, hz, r in holds:
            d2 = ((x - hx) ** 2 + ((z - hz) * 1.4) ** 2) / (r * r)
            if d2 < 1.0:
                hold = max(hold, 0.16 * math.sqrt(1.0 - d2))
        return lean + under + block + hold
    o = surface("wall", depth, decimate=0.08)
    paint(o, lambda c: "roof" if math.sin(c.z * 5.0 + seed * 0.3) > -0.2 else "roof_alt", seed)


BUILDERS = {"jug": build_jug, "crimp": build_crimp, "dyno": build_dyno, "overhang": build_overhang}


def setup(samples, out_path):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.render.resolution_x = RES_X
    sc.render.resolution_y = RES_Y
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = out_path
    world = bpy.data.worlds.new("world")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = W
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    cam.location = (0, -5, 0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam


def render(tag, variant, out_dir, samples):
    reset()
    flat_material()
    seed = {"jug": 3, "crimp": 17, "dyno": 29, "overhang": 41}[tag] + variant * 101
    BUILDERS[tag](seed)
    path = os.path.join(out_dir, f"raw_{tag}_{variant + 1}.png")
    setup(samples, path)
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = argv[0] if argv else "pitch_wall_renders"
    samples = SAMPLES
    only = None
    for a in argv[1:]:
        if a.startswith("--samples="):
            samples = int(a.split("=")[1])
        if a.startswith("--only="):
            only = a.split("=")[1]
    os.makedirs(out_dir, exist_ok=True)
    for tag in ("jug", "crimp", "dyno", "overhang"):
        for v in range(2):
            name = f"{tag}_{v + 1}"
            if only and only not in (tag, name):
                continue
            render(tag, v, out_dir, samples)


if __name__ == "__main__":
    main()
