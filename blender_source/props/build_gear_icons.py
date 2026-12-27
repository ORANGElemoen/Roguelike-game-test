"""Renders stand-in pictures for the v0.3 gear that has no painting yet
(26 Dec 2026): Ice Axe, Prusik Knot, Tally Stick and Summit Flag; Worry
Beads added 27 Dec 2026 (BALANCE_V0_3.md step 20). Nana
June's Rope borrows the tutorial's rope painting instead.

Same look as the pitch wall (build_pitch_walls.py): low-poly facets,
each coloured by how it faces a key light from the top left in four steps
(lit, half-tone, shade, deep), rendered flat (emission only), on a warm
painted sky. They're placeholders for Forge paintings (ART_PROMPTS.md):
drop a painting at godot_project/assets/ui/gear/<id>.webp to replace one.

Run (bpy module, cloud):  python3.11 build_gear_icons.py OUT_DIR [--only=ice_axe]
Then: python3 paint_gear_icons.py OUT_DIR  (sky, brush grain, game files)
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

RES_X, RES_Y = 768, 576
LIGHT = Vector((-0.5, -0.6, 0.62)).normalized()
TONES = {
    "steel": ["#e9eef0", "#a9b4bb", "#6b7882", "#3b4450"],
    "wood": ["#e8a868", "#c27a43", "#8c4f30", "#56302a"],
    "orange": ["#ffb15a", "#ef7f2c", "#b3521f", "#6e3021"],
    "purple": ["#b9a4d6", "#8a6fb3", "#5c4688", "#352a55"],
    "red": ["#f07a5e", "#cf4b3a", "#93302c", "#5a1f25"],
    "cream": ["#fff3dc", "#f0dcb4", "#c9ad85", "#8c7357"],
    "dark": ["#6d625e", "#4a403f", "#332b2e", "#201b20"],
}


def srgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def lin(c):
    return [((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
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


def link(name, bm, tone):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o["tone"] = tone
    return o


def cylinder(name, r1, r2, length, segs, tone, mat=Matrix()):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=length)
    bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
    return link(name, bm, tone)


def box(name, size, tone, mat=Matrix()):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
    return link(name, bm, tone)


def torus(name, major, minor, tone, mat=Matrix(), segs=14, ring=6):
    bm = bmesh.new()
    rows = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        row = []
        for j in range(ring):
            b = 2 * math.pi * j / ring
            p = Vector(((major + minor * math.cos(b)) * math.cos(a), (major + minor * math.cos(b)) * math.sin(a), minor * math.sin(b)))
            row.append(bm.verts.new(p))
        rows.append(row)
    for i in range(segs):
        for j in range(ring):
            bm.faces.new((rows[i][j], rows[(i + 1) % segs][j], rows[(i + 1) % segs][(j + 1) % ring], rows[i][(j + 1) % ring]))
    bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
    return link(name, bm, tone)


def paint_all():
    """Colour every facet of every object by how it faces the light."""
    mat = bpy.data.materials["painted"]
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        me = o.data
        me.transform(o.matrix_world)
        o.matrix_world = Matrix()
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        tones = TONES[o["tone"]]
        for poly in me.polygons:
            lam = poly.normal.dot(LIGHT)
            t = 0 if lam > 0.78 else (1 if lam > 0.45 else (2 if lam > 0.1 else 3))
            c = lin(srgb(tones[t]))
            for li in poly.loop_indices:
                col.data[li].color = (c[0], c[1], c[2], 1.0)
            poly.use_smooth = False
        me.materials.append(mat)


def rot(x=0, y=0, z=0):
    return Euler((math.radians(x), math.radians(y), math.radians(z))).to_matrix().to_4x4()


def tr(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


# ---------------------------------------------------------------- props

def ice_axe():
    tilt = rot(y=-24)
    cylinder("shaft", 0.055, 0.045, 1.6, 8, "orange", tilt @ tr(0, 0, -0.05))
    cylinder("grip", 0.065, 0.065, 0.34, 8, "dark", tilt @ tr(0, 0, -0.6))
    cylinder("spike", 0.05, 0.0, 0.2, 6, "steel", tilt @ tr(0, 0, -0.95) @ rot(y=180))
    # The head across the top of the shaft: a long pick curving down one
    # way, the flat adze the other.
    head = tilt @ tr(0, 0, 0.78)
    box("head", (0.2, 0.11, 0.18), "steel", head)
    box("pick1", (0.4, 0.07, 0.09), "steel", head @ tr(-0.24, 0, -0.02) @ rot(y=8))
    box("pick2", (0.3, 0.065, 0.075), "steel", head @ tr(-0.5, 0, -0.07) @ rot(y=18))
    cylinder("tip", 0.04, 0.0, 0.16, 5, "steel", head @ tr(-0.64, 0, -0.13) @ rot(y=-110))
    box("adze", (0.34, 0.17, 0.045), "steel", head @ tr(0.26, 0, 0.0) @ rot(y=-8))
    torus("leash", 0.15, 0.02, "red", tilt @ tr(0.0, 0, -0.55) @ rot(x=90, z=20), segs=12, ring=5)


def prusik_knot():
    cylinder("rope", 0.09, 0.09, 2.4, 10, "purple", rot(x=0, z=0))
    for k in range(3):
        torus("wrap%d" % k, 0.13, 0.035, "orange", tr(0, 0, 0.12 * k - 0.05) @ rot(x=8), segs=16, ring=6)
    # The loop hanging off the knot, and its carabiner.
    torus("loop", 0.3, 0.035, "orange", tr(0.05, -0.02, -0.42) @ rot(x=90, y=12), segs=18, ring=6)
    torus("biner", 0.13, 0.03, "steel", tr(0.1, -0.04, -0.74) @ rot(x=90, y=-20) @ Matrix.Diagonal((1.0, 1.5, 1.0, 1.0)), segs=14, ring=5)


def tally_stick():
    stick = rot(y=-55)
    box("stick", (1.8, 0.2, 0.26), "wood", stick)
    # Notches cut into its face: four strokes and a slash, then two more.
    for k in range(6):
        x = -0.62 + k * 0.17 + (0.16 if k > 3 else 0.0)
        box("notch%d" % k, (0.05, 0.22, 0.2), "dark", stick @ tr(x, -0.02, 0.0))
    box("slash", (0.66, 0.23, 0.045), "dark", stick @ tr(-0.37, -0.03, 0.0) @ rot(y=-18))
    torus("cord", 0.15, 0.025, "red", stick @ tr(0.78, 0, 0) @ rot(y=90), segs=12, ring=5)


def summit_flag():
    cylinder("pole", 0.035, 0.03, 2.0, 7, "wood", rot(y=-6) @ tr(-0.45, 0, -0.05))
    cylinder("finial", 0.06, 0.0, 0.12, 6, "steel", rot(y=-6) @ tr(-0.45, 0, 1.0))
    # The cloth: a waving strip of faceted quads.
    bm = bmesh.new()
    nx, nz = 10, 5
    rows = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx
            x = -0.43 + u * 1.15
            z = 0.32 + j / nz * 0.62 - u * 0.08
            y = 0.12 * math.sin(u * 5.5 + 0.6) * u
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    link("cloth", bm, "red")
    # Old Tally's tally marks on it, in cream: three strokes and a slash.
    for k in range(3):
        box("mark%d" % k, (0.035, 0.03, 0.32), "cream", tr(-0.15 + k * 0.14, -0.13 + 0.05 * k, 0.63))
    box("mslash", (0.48, 0.03, 0.035), "cream", tr(-0.01, -0.09, 0.63) @ rot(y=-30))
    # A cairn of stones at its foot.
    for k, (x, z, r) in enumerate([(-0.6, -0.95, 0.24), (-0.25, -0.98, 0.2), (-0.45, -0.72, 0.18), (-0.1, -0.78, 0.14)]):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        bmesh.ops.scale(bm, vec=(1.3, 1.0, 0.7), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(x, 0.1, z), verts=bm.verts)
        link("stone%d" % k, bm, "dark" if k % 2 else "cream")


def worry_beads():
    """Mags' string of worry beads: wooden beads on a loop of red cord,
    one big cream bead and a tassel where the ends meet (step 20)."""
    n = 15
    for k in range(n):
        a = math.radians(-70) + 2 * math.pi * k / (n + 1.6)
        x, z = 0.55 * math.cos(a), 0.62 * math.sin(a) + 0.15
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.1)
        bmesh.ops.translate(bm, vec=(x, 0.0, z), verts=bm.verts)
        link("bead%d" % k, bm, "wood" if k % 4 else "orange")
    torus("cord", 0.585, 0.012, "red", tr(0, 0, 0.15) @ rot(x=90) @ Matrix.Diagonal((0.94, 1.06, 1.0, 1.0)), segs=28, ring=4)
    # The guru bead where the loop closes, and a tassel below it.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.15)
    bmesh.ops.translate(bm, vec=(0.17, -0.02, -0.47), verts=bm.verts)
    link("guru", bm, "cream")
    for k in range(5):
        cylinder("tassel%d" % k, 0.025, 0.012, 0.42, 5, "red", tr(0.17 + (k - 2) * 0.035, 0.0, -0.78) @ rot(y=(k - 2) * 6))


## Where each picture is centred (x, z), so the whole prop is in frame.
CENTRE = {"ice_axe": (-0.1, 0.05), "prusik_knot": (0.05, -0.15), "summit_flag": (0.0, 0.0), "tally_stick": (0.0, 0.0), "worry_beads": (0.0, -0.05)}

PROPS = {"ice_axe": ice_axe, "prusik_knot": prusik_knot, "tally_stick": tally_stick, "summit_flag": summit_flag, "worry_beads": worry_beads}


def render(name, out_dir):
    reset()
    PROPS[name]()
    paint_all()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = RES_X
    sc.render.resolution_y = RES_Y
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("world")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 3.0
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    cam.location = (CENTRE.get(name, (0.0, 0.0))[0], -6.0, CENTRE.get(name, (0.0, 0.0))[1])
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    path = os.path.join(out_dir, "raw_%s.png" % name)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = argv[0] if argv else "gear_icon_renders"
    only = None
    for a in argv[1:]:
        if a.startswith("--only="):
            only = a.split("=")[1]
    os.makedirs(out_dir, exist_ok=True)
    for name in PROPS:
        if only and only != name:
            continue
        render(name, out_dir)


if __name__ == "__main__":
    main()
