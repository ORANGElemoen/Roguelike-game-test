"""Builds the camp kit (Blender jobs from the effects pass, 22 Dec 2026) and
exports one .glb per piece for Godot. Camp props are dressing for the resting
ledges and the foot of each route: the game never reads them.

Pieces (origin at the bottom centre, 1 unit = 1 m, front faces -Y):
  camp_lantern   a hurricane lantern, ~0.26 m: base, glowing glass, frame posts,
                 cap and carry ring. The OmniLight3D stays in code
                 (ClimbLights); the glass is emissive so bloom picks it up.
  camp_tent      a 2.1 x 2.3 m ridge tent, 1.25 m high, with a door flap, guy
                 lines and pegs. Door faces -Y.
  camp_stove     a camping stove with a gas can, burner, pot supports and a
                 lidded pot, ~0.22 m.
  rope_coil      a climbing rope coil, 0.42 m across, ~0.1 m tall, lying flat.

Run (desktop Blender):  blender --background --python build_camp_kit.py
Run (bpy module):       python build_camp_kit.py
"""
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402

BLEND_PATH = os.path.join(HERE, "camp_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "props")


# -- small mesh helpers ------------------------------------------------------

def cyl(bm, r1, r2, h, z0=0.0, segs=10, x=0.0, y=0.0):
    """A (truncated) cone standing on z0, centred at (x, y). Returns its faces."""
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h,
                                matrix=Matrix.Translation((x, y, z0 + h / 2)))
    verts = set(res["verts"])
    return {f for v in verts for f in v.link_faces}


def tube(bm, a, b, r, segs=5):
    """A thin cylinder from point a to point b (poles, posts, guy lines)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    length = d.length
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    m = Matrix.Translation((a + b) / 2) @ rot
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=length, matrix=m)
    return {f for v in res["verts"] for f in v.link_faces}


def torus_ring(bm, major, minor, z, segs=14, tube_segs=5, axis="Y"):
    """A small ring (carry handle) built by hand: loops of vertices."""
    rings = []
    for i in range(segs):
        a = i / segs * math.tau
        loop = []
        for j in range(tube_segs):
            b = j / tube_segs * math.tau
            r = major + minor * math.cos(b)
            p = Vector((r * math.cos(a), minor * math.sin(b), r * math.sin(a)))  # ring lies in the XZ plane
            loop.append(bm.verts.new(p + Vector((0, 0, z))))
        rings.append(loop)
    faces = set()
    for i in range(segs):
        n = (i + 1) % segs
        for j in range(tube_segs):
            k = (j + 1) % tube_segs
            faces.add(bm.faces.new((rings[i][j], rings[i][k], rings[n][k], rings[n][j])))
    return faces


def finish(name, bm, mats, face_mat, shade=None):
    """Makes the object, assigns materials by face_mat(face_index)->slot, and bakes a
    simple 'Col' shade (as the other kits do) so Godot multiplies it into the albedo."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    me = obj.data
    me.materials.clear()
    for m in mats:
        me.materials.append(P.material_vc(m))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        poly.material_index = face_mat(poly)
        k = 0.8 + 0.2 * max(0.0, poly.normal.dot(L))
        if shade:
            k *= shade(poly)
        k = max(0.35, min(1.0, k))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)
    return obj


def build_with_slots(name, parts, mats, shade=None):
    """parts: list of (slot, builder) where builder(bm) -> faces. Faces are
    created in order, so polygon indices follow the creation order of bm.faces."""
    bm = bmesh.new()
    slots = {}
    for slot, builder in parts:
        before = {f for f in bm.faces}
        builder(bm)
        for f in bm.faces:
            if f not in before:
                slots[f] = slot
    bm.faces.ensure_lookup_table()
    order = {f: i for i, f in enumerate(bm.faces)}
    values = [0] * len(bm.faces)
    for f, s in slots.items():
        values[order[f]] = s
    return finish(name, bm, mats, lambda poly: values[poly.index], shade)


# -- pieces ------------------------------------------------------------------

def lantern(name):
    def base(bm):
        cyl(bm, 0.082, 0.088, 0.028, 0.0, segs=10)

    def glass(bm):
        cyl(bm, 0.06, 0.056, 0.135, 0.028, segs=10)

    def posts(bm):
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            x, y = math.cos(a) * 0.066, math.sin(a) * 0.066
            tube(bm, (x, y, 0.028), (x * 0.92, y * 0.92, 0.176), 0.0075, segs=4)

    def cap(bm):
        cyl(bm, 0.088, 0.03, 0.05, 0.176, segs=10)   # cone of the lid
        cyl(bm, 0.028, 0.02, 0.022, 0.226, segs=8)   # chimney
        torus_ring(bm, 0.03, 0.0065, 0.262, segs=12, tube_segs=4)

    def wick(bm):
        cyl(bm, 0.018, 0.012, 0.04, 0.028, segs=6)

    return build_with_slots(name, [(0, base), (1, glass), (0, posts), (0, cap), (2, wick)],
                            ["metal", "lantern_glass", "lamp_glow"],
                            shade=None)


def tent(name, seed=4):
    rng = random.Random(seed)
    L = 2.3      # length along Y
    W = 2.1      # width along X
    H = 1.25     # ridge height
    sag = 0.05
    bm = bmesh.new()
    slots = {}

    def vtx(x, y, z):
        # A little cloth wobble so the panels don't look machined.
        z += noise.noise(Vector((x * 1.7, y * 1.3, seed))) * 0.025 * (z / H)
        return bm.verts.new((x, y, z))

    hl, hw = L / 2, W / 2
    # Floor-level eaves (skirt, dark), mid-height seams and the ridge.
    ridge_f = vtx(0, -hl * 0.9, H)
    ridge_b = vtx(0, hl * 0.9, H)
    # Four corners at ground.
    fl = vtx(-hw, -hl, 0.0)
    fr = vtx(hw, -hl, 0.0)
    bl = vtx(-hw, hl, 0.0)
    br = vtx(hw, hl, 0.0)
    # Mid points along each long panel (a slight outward belly).
    ml = vtx(-hw * 0.52 - sag, 0.0, H * 0.58)
    mr = vtx(hw * 0.52 + sag, 0.0, H * 0.58)
    ridge_m = vtx(0, 0.0, H + 0.03)

    def face(vs, slot):
        f = bm.faces.new(vs)
        slots[f] = slot
        return f

    # Left and right roof panels (two triangles each side, split at the middle).
    face((fl, ml, ridge_f), 0)
    face((ml, ridge_m, ridge_f), 0)
    face((ml, ridge_b, ridge_m), 0)
    face((ml, bl, ridge_b), 0)
    face((fl, bl, ml), 0)
    face((fr, ridge_f, mr), 0)
    face((mr, ridge_f, ridge_m), 0)
    face((mr, ridge_m, ridge_b), 0)
    face((mr, ridge_b, br), 0)
    face((fr, mr, br), 0)
    # Gables: front (with a door) and back.
    face((fl, ridge_f, fr), 0)
    face((bl, br, ridge_b), 0)
    # Floor (dark groundsheet) so it is closed from below.
    face((fl, fr, br, bl), 1)
    bm.faces.ensure_lookup_table()

    # Door: an inset dark triangle on the front gable, plus a short pole.
    door_t = vtx(0, -hl * 0.9 - 0.012, H * 0.74)
    door_l = vtx(-hw * 0.34, -hl - 0.012, 0.02)
    door_r = vtx(hw * 0.34, -hl - 0.012, 0.02)
    face((door_l, door_r, door_t), 1)

    # Poles at both gables, guy lines and pegs.
    def tube_slot(a, b, r, slot):
        for f in tube(bm, a, b, r):
            slots[f] = slot

    tube_slot((-hw * 0.03, -hl - 0.03, 0.0), (0, -hl * 0.9 - 0.03, H), 0.017, 2)
    tube_slot((-hw * 0.03, hl + 0.03, 0.0), (0, hl * 0.9 + 0.03, H), 0.017, 2)
    tube_slot((0, -hl * 0.9, H), (0, hl * 0.9, H), 0.014, 2)     # ridge pole
    for sx in (-1, 1):
        for sy in (-1, 1):
            peg = (sx * (hw + 0.55) + rng.uniform(-0.05, 0.05), sy * (hl * 0.55), 0.0)
            tube_slot((sx * hw * 0.55, sy * hl * 0.5, H * 0.52), peg, 0.006, 2)
            for f in cyl(bm, 0.012, 0.012, 0.09, 0.0, segs=4, x=peg[0], y=peg[1]):
                slots[f] = 2
    bm.faces.ensure_lookup_table()
    order = {f: i for i, f in enumerate(bm.faces)}
    values = [0] * len(bm.faces)
    for f, s in slots.items():
        values[order[f]] = s
    return finish(name, bm, ["tent_fabric", "tent_dark", "metal"], lambda poly: values[poly.index],
                  shade=lambda p: 0.7 + 0.3 * min(1.0, p.center.z / 0.6) if p.material_index == 0 else 1.0)


def stove(name):
    def can(bm):
        cyl(bm, 0.045, 0.045, 0.11, 0.0, segs=10, x=0.09, y=0.02)

    def burner(bm):
        cyl(bm, 0.035, 0.045, 0.02, 0.11, segs=8, x=0.09, y=0.02)       # burner head
        cyl(bm, 0.012, 0.012, 0.075, 0.03, segs=6, x=0.045, y=0.02)     # fuel line to the pot stand

    def stand(bm):
        for k in range(3):
            a = k * math.tau / 3 + 0.4
            x0 = 0.09 + math.cos(a) * 0.02
            y0 = 0.02 + math.sin(a) * 0.02
            tube(bm, (x0, y0, 0.13), (0.09 + math.cos(a) * 0.065, 0.02 + math.sin(a) * 0.065, 0.155), 0.005, segs=4)

    def pot(bm):
        cyl(bm, 0.062, 0.07, 0.085, 0.155, segs=12, x=0.09, y=0.02)     # pot body (wider at the top)
        cyl(bm, 0.074, 0.03, 0.022, 0.24, segs=12, x=0.09, y=0.02)      # lid
        tube(bm, (0.09 + 0.07, 0.02, 0.215), (0.09 + 0.125, 0.02, 0.225), 0.007, segs=4)   # handle

    return build_with_slots(name, [(0, can), (1, burner), (1, stand), (2, pot)],
                            ["gas_can", "stove_steel", "stove_steel"])


def rope_coil(name, seed=2):
    rng = random.Random(seed)
    loops = 8
    R = 0.17          # radius of the coil's centre line
    rb = 0.03         # half the bundle thickness
    cord = 0.0115
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = cord
    curve.bevel_resolution = 1
    spline = curve.splines.new("POLY")
    n_per = 12
    spline.points.add(loops * n_per - 1)
    for i in range(loops * n_per):
        t = i / n_per
        a = t * math.tau
        # Winding round a flat ring: each loop sits at a different spot in the bundle's cross-section.
        phi = t * math.tau * 0.41 + 0.6 * math.sin(t * 2.3 + seed)
        r = R + rb * 1.3 * math.cos(phi)
        z = cord + rb + rb * 0.9 * math.sin(phi) + 0.003 * math.sin(a * 3)
        spline.points[i].co = (math.cos(a) * r, math.sin(a) * r, z, 1.0)
    obj = bpy.data.objects.new(name + "_tmp", curve)
    P.link(obj)
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    rope = bpy.context.view_layer.objects.active
    # A tail lying across the coil and a tie wrap in the middle.
    bm = bmesh.new()
    bm.from_mesh(rope.data)
    bpy.data.objects.remove(rope)
    tie = {f for f in tube(bm, (-0.215, 0.0, 0.075), (-0.115, 0.0, 0.075), 0.012, segs=5)}
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    me = obj.data
    me.materials.clear()
    me.materials.append(P.material_vc("rope_yellow"))
    me.materials.append(P.material_vc("rope_red"))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        # Two-tone core: a red stripe on every other loop segment, like a dry-core rope.
        c = poly.center
        a = math.atan2(c.y, c.x)
        poly.material_index = 1 if int((a + math.pi) / math.tau * 14) % 3 == 0 else 0
        k = 0.7 + 0.3 * min(1.0, c.z / 0.1)
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_smooth(obj)
    return obj


def build():
    P.reset_scene()
    pieces = [lantern("camp_lantern"), tent("camp_tent"), stove("camp_stove"), rope_coil("rope_coil")]
    for i, o in enumerate(pieces):
        o.location.x = i * 3.0
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    for o in pieces:
        saved = o.location.copy()
        o.location = (0, 0, 0)
        P.export_glb(os.path.join(EXPORT_DIR, o.name + ".glb"), [o])
        o.location = saved
        print(f"{o.name}: {P.triangle_count([o])} triangles")
    print(f"saved {BLEND_PATH}")


if __name__ == "__main__":
    build()
