"""Builds the rigged main climber (Blender job 3, 22 Dec 2026; detail pass the same day)
and exports it for Godot as godot_project/assets/characters/climber_main.glb.

Design: consolidated from Orange's Forge concept art (C:\\sd-forge\\project_summit_art\\Main character
concept art). The images disagree on some colours, so the common design wins: burnt-orange
jacket, olive trousers, dark brown boots, black gloves, a teal climbing helmet with a front
headlamp (housing, lens, rear battery) and chin strap, a short beard, a harness with leg loops,
carabiners and a hip bottle, and an olive pack with a teal lid and shoulder straps and a red
rope coil. (Mainly "Climber concept2" for colour and the headlamp, #5 for the pack and harness,
#6 for the climbing poses.)

Look: smooth-shaded, subdivided forms (organic parts are Catmull-Clark subdivided, hard parts
bevelled), so it reads as an illustrated character, not a faceted block. Godot adds an ink
outline (climber_style.gd) to match the concept art's line work.

Rig: one skeleton (root, hips, spine, chest, neck, head, pack, and per side upper_arm, forearm,
hand, thigh, shin, foot) and one skinned mesh. Torso, sleeves and legs are weighted across the
joints (smooth bends); small parts are rigid to one bone.

Animation: poses come from hand and foot targets solved with two-bone IK, so hands and feet land
on the wall and stay there while the body moves. Seven clips (names ending _loop loop in Godot,
which drops the suffix): idle, climb, reach, slip, rest, fall, celebrate, one per state of
ClimberAnimator.

Conventions as the placeholder: 1 unit = 1 m, origin at the feet, front faces -Y in Blender
(+Z in Godot), ~1.75 m tall. The headlamp lens uses mat_lamp_glow (ClimbLights finds the lamp
by that material name).

Run (desktop Blender):  blender --background --python build_climber.py
"""
import math
import os
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402

BLEND_PATH = os.path.join(HERE, "climber_main.blend")
GLB_PATH = os.path.join(ROOT, "godot_project", "assets", "characters", "climber_main.glb")

for key, col in {
    "c_jacket": (0.80, 0.25, 0.04),
    "c_jacket_dark": (0.50, 0.13, 0.025),
    "c_trousers": (0.20, 0.20, 0.07),
    "c_helmet": (0.015, 0.36, 0.38),
    "c_pack": (0.19, 0.19, 0.065),
    "c_pack_teal": (0.015, 0.28, 0.30),
    "c_boot": (0.09, 0.055, 0.04),
    "c_sole": (0.03, 0.03, 0.035),
    "c_glove": (0.035, 0.035, 0.04),
    "c_strap": (0.03, 0.03, 0.035),
    "c_beard": (0.07, 0.04, 0.025),
    "c_housing": (0.06, 0.06, 0.07),
    "c_eye": (0.02, 0.015, 0.015),
}.items():
    P.PALETTE.setdefault(key, col)

# -- skeleton ------------------------------------------------------------------------

SH = 0.215   # shoulder x
HIP = 0.10   # hip x
BONES = {
    # name: (head, tail, parent)
    "root": ((0, 0, 0), (0, 0, 0.2), None),
    "hips": ((0, 0, 0.93), (0, 0, 1.05), "root"),
    "spine": ((0, 0, 1.05), (0, 0, 1.25), "hips"),
    "chest": ((0, 0, 1.25), (0, 0, 1.46), "spine"),
    "neck": ((0, 0, 1.46), (0, 0, 1.56), "chest"),
    "head": ((0, 0, 1.56), (0, 0, 1.78), "neck"),
    "pack": ((0, 0.17, 1.2), (0, 0.17, 1.4), "chest"),
}
for sx, side in ((1, "L"), (-1, "R")):
    BONES[f"upper_arm.{side}"] = ((sx * SH, 0, 1.42), (sx * 0.235, 0, 1.14), "chest")
    BONES[f"forearm.{side}"] = ((sx * 0.235, 0, 1.14), (sx * 0.235, 0, 0.89), f"upper_arm.{side}")
    BONES[f"hand.{side}"] = ((sx * 0.235, 0, 0.89), (sx * 0.235, -0.01, 0.78), f"forearm.{side}")
    BONES[f"thigh.{side}"] = ((sx * HIP, 0, 0.92), (sx * 0.105, 0, 0.50), "hips")
    BONES[f"shin.{side}"] = ((sx * 0.105, 0, 0.50), (sx * 0.105, 0, 0.095), f"thigh.{side}")
    BONES[f"foot.{side}"] = ((sx * 0.105, 0, 0.095), (sx * 0.105, -0.2, 0.05), f"shin.{side}")


def make_armature():
    data = bpy.data.armatures.new("climber_rig")
    arm = bpy.data.objects.new("climber_rig", data)
    P.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t, parent) in BONES.items():
        b = data.edit_bones.new(name)
        b.head = Vector(h)
        b.tail = Vector(t)
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# -- geometry helpers ------------------------------------------------------------------

def _basis(d):
    d = Vector(d).normalized()
    helper = Vector((0, 1, 0)) if abs(d.z) > 0.9 else Vector((0, 0, 1))
    u = d.cross(helper).normalized()
    v = d.cross(u).normalized()
    return u, v


def ring_loft(bm, rings, sides=12, cap=True):
    """rings: list of (centre, rx, ry) in XY planes stacked along Z."""
    loops = []
    for c, rx, ry in rings:
        c = Vector(c)
        loops.append([bm.verts.new(c + Vector((math.cos(i / sides * math.tau) * rx, math.sin(i / sides * math.tau) * ry, 0)))
                      for i in range(sides)])
    for a, b in zip(loops, loops[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(loops[0][::-1])
        bm.faces.new(loops[-1])


def capsule(bm, a, b, ra, rb, sides=10, mids=2):
    """A tapered tube from a to b with rounded ends (subdivide it for smoothness)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    n = d.normalized()
    u, v = _basis(d)
    prof = [(a - n * ra * 0.6, ra * 0.5), (a, ra)]
    for k in range(1, mids + 1):
        t = k / (mids + 1)
        prof.append((a + d * t, ra + (rb - ra) * t))
    prof += [(b, rb), (b + n * rb * 0.6, rb * 0.5)]
    loops = []
    for c, r in prof:
        loops.append([bm.verts.new(c + (u * math.cos(i / sides * math.tau) + v * math.sin(i / sides * math.tau)) * r) for i in range(sides)])
    for p, q in zip(loops, loops[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((p[i], p[j], q[j], q[i]))
    bm.faces.new(loops[0][::-1])
    bm.faces.new(loops[-1])


def tube(bm, a, b, r, sides=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    u, v = _basis(d)
    l0 = [bm.verts.new(a + (u * math.cos(i / sides * math.tau) + v * math.sin(i / sides * math.tau)) * r) for i in range(sides)]
    l1 = [bm.verts.new(b + (u * math.cos(i / sides * math.tau) + v * math.sin(i / sides * math.tau)) * r) for i in range(sides)]
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((l0[i], l0[j], l1[j], l1[i]))
    bm.faces.new(l0[::-1])
    bm.faces.new(l1)


def box(bm, c, size, rot=(0, 0, 0)):
    res = bmesh.ops.create_cube(bm, size=1.0)
    m = Euler(rot, "XYZ").to_matrix()
    for vt in res["verts"]:
        vt.co = m @ Vector((vt.co.x * size[0], vt.co.y * size[1], vt.co.z * size[2])) + Vector(c)


def ellipsoid(bm, c, radii, sub=2, keep_above=None):
    res = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for vt in res["verts"]:
        vt.co = Vector((vt.co.x * radii[0], vt.co.y * radii[1], vt.co.z * radii[2])) + Vector(c)
    if keep_above is not None:
        bad = [f for f in bm.faces if f.calc_center_median().z < keep_above]
        bmesh.ops.delete(bm, geom=bad, context="FACES")


def _carabiner(bm, c):
    """A small D-shaped ring standing in the XZ plane."""
    cx, cy, cz = c
    n = 10
    rim = [(cx + math.cos(i / n * math.tau) * 0.018, cz + math.sin(i / n * math.tau) * 0.028) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        tube(bm, (rim[i][0], cy, rim[i][1]), (rim[j][0], cy, rim[j][1]), 0.0045, 5)


# -- skin weights -----------------------------------------------------------------------

def smoothstep(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def zskin(bones, cuts, width):
    """Weights by height: bones listed top to bottom, with a cut height between each pair and
    a blend half-width, so bends are smooth across the joint."""
    def fn(co):
        w = {}
        rem = 1.0
        for i, cut in enumerate(cuts):
            below = smoothstep(cut + width, cut - width, co.z)  # 1 well below the cut
            # weight to bones[i] is what stays above the cut
            w[bones[i]] = w.get(bones[i], 0.0) + rem * (1.0 - below)
            rem *= below
        w[bones[-1]] = w.get(bones[-1], 0.0) + rem
        return w
    return fn


# -- parts -------------------------------------------------------------------------------

PARTS = []   # (name, mesh, material, bone or weight function)

STYLES = {
    "org1": dict(sub=1), "org2": dict(sub=2),
    "hard": dict(bevel=0.005), "smooth": dict(), "flat": dict(flat=True),
}


def part(name, builder, mat, skin, style="org1"):
    bm = bmesh.new()
    builder(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    cfg = STYLES[style]
    if "sub" in cfg or "bevel" in cfg:
        tmp = bpy.data.objects.new(name + "_tmp", me)
        P.link(tmp)
        if "sub" in cfg:
            m = tmp.modifiers.new("sub", "SUBSURF")
            m.levels = m.render_levels = cfg["sub"]
        else:
            m = tmp.modifiers.new("bev", "BEVEL")
            m.width = cfg["bevel"]
            m.segments = 2
            m.limit_method = "ANGLE"
            m.angle_limit = math.radians(40)
        dg = bpy.context.evaluated_depsgraph_get()
        me2 = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
        bpy.data.objects.remove(tmp)
        bpy.data.meshes.remove(me)
        me = me2
    for poly in me.polygons:
        poly.use_smooth = style not in ("hard", "flat")
    PARTS.append((name, me, mat, skin))


def define_parts():
    torso_skin = zskin(["chest", "spine", "hips"], [1.25, 1.05], 0.07)
    # Torso with chest and waist shaping, hem band, hood, details.
    part("torso", lambda bm: ring_loft(bm, [
        ((0, 0, 0.99), 0.176, 0.112), ((0, 0, 1.06), 0.172, 0.108),
        ((0, 0, 1.17), 0.184, 0.114), ((0, 0, 1.3), 0.21, 0.126), ((0, 0, 1.4), 0.222, 0.128),
        ((0, 0, 1.47), 0.19, 0.115), ((0, 0, 1.52), 0.12, 0.09)], 14), "c_jacket", torso_skin, "org2")
    part("pelvis", lambda bm: ring_loft(bm, [((0, 0, 0.82), 0.14, 0.095), ((0, 0, 0.9), 0.172, 0.108), ((0, 0, 0.99), 0.178, 0.114), ((0, 0, 1.02), 0.176, 0.112)], 14), "c_trousers", torso_skin, "org1")
    part("jacket_hem", lambda bm: ring_loft(bm, [((0, 0, 0.985), 0.19, 0.126), ((0, 0, 1.075), 0.19, 0.12)], 14, cap=False), "c_jacket_dark", torso_skin, "org1")
    part("hood", lambda bm: ring_loft(bm, [
        ((0, 0.03, 1.46), 0.15, 0.12), ((0, 0.04, 1.52), 0.135, 0.125), ((0, 0.035, 1.6), 0.105, 0.1), ((0, 0.01, 1.64), 0.09, 0.08)],
        12, cap=False), "c_jacket", zskin(["neck", "chest"], [1.5], 0.05), "org2")
    part("zip", lambda bm: box(bm, (0, -0.134, 1.25), (0.01, 0.008, 0.4)), "c_strap", zskin(["chest", "spine"], [1.25], 0.08), "flat")
    part("chest_pocket_L", lambda bm: box(bm, (0.09, -0.132, 1.36), (0.1, 0.018, 0.07), (0, 0, 0.12)), "c_jacket_dark", "chest", "hard")
    part("chest_pocket_R", lambda bm: box(bm, (-0.09, -0.132, 1.36), (0.1, 0.018, 0.07), (0, 0, -0.12)), "c_jacket_dark", "chest", "hard")
    part("chest_strap", lambda bm: box(bm, (0, -0.139, 1.34), (0.23, 0.012, 0.024)), "c_strap", "chest", "hard")
    # Neck, head and face.
    part("neck", lambda bm: capsule(bm, (0, 0, 1.49), (0, 0, 1.58), 0.047, 0.046, 10, 1), "skin", zskin(["head", "neck", "chest"], [1.6, 1.49], 0.03), "org1")
    part("head", lambda bm: ellipsoid(bm, (0, 0, 1.655), (0.079, 0.093, 0.1), 3), "skin", "head", "smooth")
    part("nose", lambda bm: ellipsoid(bm, (0, -0.092, 1.645), (0.014, 0.02, 0.026), 2), "skin", "head", "smooth")
    for sx in (1, -1):
        part(f"ear_{sx}", lambda bm, sx=sx: ellipsoid(bm, (sx * 0.08, 0.005, 1.652), (0.012, 0.02, 0.028), 2), "skin", "head", "smooth")
        part(f"eye_{sx}", lambda bm, sx=sx: ellipsoid(bm, (sx * 0.032, -0.082, 1.667), (0.0085, 0.006, 0.0085), 1), "c_eye", "head", "smooth")
        part(f"brow_{sx}", lambda bm, sx=sx: box(bm, (sx * 0.032, -0.086, 1.683), (0.03, 0.01, 0.007), (0, 0, sx * -0.12)), "c_beard", "head", "hard")
    part("hair", lambda bm: ellipsoid(bm, (0, 0.035, 1.645), (0.083, 0.078, 0.062), 2), "c_beard", "head", "smooth")
    part("beard", lambda bm: ellipsoid(bm, (0, -0.052, 1.605), (0.07, 0.062, 0.052), 2), "c_beard", "head", "smooth")
    part("moustache", lambda bm: ellipsoid(bm, (0, -0.085, 1.628), (0.034, 0.014, 0.011), 2), "c_beard", "head", "smooth")
    # Helmet and headlamp.
    part("helmet", lambda bm: ellipsoid(bm, (0, 0.0, 1.686), (0.108, 0.12, 0.099), 3, keep_above=1.672), "c_helmet", "head", "smooth")
    part("helmet_rim", lambda bm: ring_loft(bm, [((0, 0, 1.667), 0.11, 0.122), ((0, 0, 1.678), 0.109, 0.121)], 16, cap=False), "c_housing", "head", "smooth")
    part("helmet_brim", lambda bm: box(bm, (0, -0.122, 1.676), (0.15, 0.07, 0.012), (0.08, 0, 0)), "c_helmet", "head", "hard")
    for k, x in enumerate((-0.04, 0.0, 0.04)):
        part(f"vent_{k}", lambda bm, x=x: box(bm, (x, -0.03, 1.781), (0.018, 0.07, 0.01)), "c_housing", "head", "flat")
    part("lamp_band", lambda bm: ring_loft(bm, [((0, 0, 1.693), 0.113, 0.124), ((0, 0, 1.724), 0.11, 0.121)], 16, cap=False), "c_strap", "head", "smooth")
    part("lamp_housing", lambda bm: box(bm, (0, -0.128, 1.717), (0.082, 0.052, 0.056)), "c_housing", "head", "hard")
    part("lamp_bezel", lambda bm: box(bm, (0, -0.152, 1.717), (0.07, 0.008, 0.045)), "c_strap", "head", "hard")
    part("lamp_lens", lambda bm: box(bm, (0, -0.1565, 1.717), (0.056, 0.006, 0.034)), "lamp_glow", "head", "flat")
    part("lamp_button", lambda bm: box(bm, (0, -0.126, 1.749), (0.018, 0.018, 0.008)), "c_pack_teal", "head", "hard")
    part("lamp_battery", lambda bm: box(bm, (0, 0.128, 1.704), (0.07, 0.05, 0.05)), "c_housing", "head", "hard")
    for sx in (1, -1):
        part(f"chin_strap_{sx}", lambda bm, sx=sx: (tube(bm, (sx * 0.095, -0.01, 1.668), (sx * 0.062, -0.05, 1.575), 0.0055, 5),
                                                    tube(bm, (sx * 0.062, -0.05, 1.575), (0, -0.078, 1.562), 0.0055, 5)), "c_strap", "head", "smooth")
    # Pack, straps, rope, bottle.
    part("pack_body", lambda bm: ring_loft(bm, [
        ((0, 0.178, 1.0), 0.14, 0.07), ((0, 0.18, 1.1), 0.165, 0.092), ((0, 0.182, 1.3), 0.176, 0.1), ((0, 0.18, 1.46), 0.172, 0.096),
        ((0, 0.176, 1.52), 0.14, 0.08)], 12), "c_pack", "pack", "org2")
    part("pack_lid", lambda bm: ring_loft(bm, [((0, 0.18, 1.46), 0.18, 0.106), ((0, 0.18, 1.55), 0.17, 0.104), ((0, 0.176, 1.61), 0.115, 0.072)], 12), "c_pack_teal", "pack", "org2")
    part("pack_strap_h", lambda bm: ring_loft(bm, [((0, 0.182, 1.28), 0.181, 0.105), ((0, 0.182, 1.3), 0.181, 0.105)], 12, cap=False), "c_strap", "pack", "smooth")
    for sx in (1, -1):
        part(f"pack_pocket_{sx}", lambda bm, sx=sx: ellipsoid(bm, (sx * 0.185, 0.175, 1.16), (0.04, 0.085, 0.14), 2), "c_pack", "pack", "smooth")
        part(f"pack_strap_{sx}", lambda bm, sx=sx: (tube(bm, (sx * 0.1, 0.13, 1.5), (sx * 0.125, -0.01, 1.535), 0.019, 6),
                                                    tube(bm, (sx * 0.125, -0.01, 1.535), (sx * 0.112, -0.132, 1.33), 0.019, 6),
                                                    tube(bm, (sx * 0.112, -0.132, 1.33), (sx * 0.13, -0.124, 1.06), 0.019, 6)), "c_pack_teal", "chest", "smooth")
    part("rope_coil", lambda bm: capsule(bm, (-0.15, 0.18, 0.97), (0.15, 0.18, 0.97), 0.072, 0.072, 12, 3), "rope_red", "pack", "org1")
    part("bottle", lambda bm: capsule(bm, (-0.215, -0.01, 0.8), (-0.215, -0.01, 0.93), 0.033, 0.033, 10, 1), "c_pack_teal", "hips", "org1")
    part("bottle_cap", lambda bm: tube(bm, (-0.215, -0.01, 0.955), (-0.215, -0.01, 0.995), 0.017, 8), "c_strap", "hips", "smooth")
    # Harness and hips.
    part("belt", lambda bm: ring_loft(bm, [((0, 0, 0.985), 0.186, 0.124), ((0, 0, 1.035), 0.186, 0.124)], 14, cap=False), "c_strap", torso_skin, "smooth")
    part("hip_pouch", lambda bm: box(bm, (0.2, 0.0, 0.93), (0.055, 0.1, 0.12)), "c_pack", "hips", "hard")
    for sx in (1, -1):
        s = "L" if sx > 0 else "R"
        part(f"carabiner_{s}", lambda bm, sx=sx: _carabiner(bm, (sx * 0.115, -0.14, 1.0)), "metal", "hips", "smooth")
        part(f"gear_loop_{s}", lambda bm, sx=sx: box(bm, (sx * 0.15, -0.115, 1.0), (0.03, 0.012, 0.012)), "c_strap", "hips", "hard")
        part(f"leg_loop_{s}", lambda bm, sx=sx: ring_loft(bm, [((sx * 0.1, 0, 0.73), 0.098, 0.098), ((sx * 0.1, 0, 0.77), 0.098, 0.098)], 12, cap=False),
             "c_strap", f"thigh.{s}", "smooth")
    # Arms and legs, both sides.
    for sx, s in ((1, "L"), (-1, "R")):
        arm_skin = zskin([f"upper_arm.{s}", f"forearm.{s}"], [1.14], 0.07)
        part(f"sleeve_{s}", lambda bm, sx=sx: ring_loft(bm, [
            ((sx * 0.222, 0, 1.49), 0.06, 0.06), ((sx * 0.222, 0, 1.43), 0.075, 0.072), ((sx * 0.23, 0, 1.3), 0.062, 0.06),
            ((sx * 0.235, 0, 1.18), 0.056, 0.054), ((sx * 0.236, 0.012, 1.12), 0.058, 0.055), ((sx * 0.235, 0, 1.02), 0.052, 0.05),
            ((sx * 0.235, 0, 0.9), 0.05, 0.048)], 12), "c_jacket", arm_skin, "org2")
        part(f"cuff_{s}", lambda bm, sx=sx: ring_loft(bm, [((sx * 0.235, 0, 0.885), 0.054, 0.052), ((sx * 0.235, 0, 0.925), 0.055, 0.053)], 12, cap=False),
             "c_strap", f"forearm.{s}", "smooth")
        part(f"arm_patch_{s}", lambda bm, sx=sx: box(bm, (sx * 0.292, 0, 1.3), (0.012, 0.05, 0.04)), "c_pack_teal", f"upper_arm.{s}", "hard")
        part(f"palm_{s}", lambda bm, sx=sx: capsule(bm, (sx * 0.235, 0, 0.885), (sx * 0.235, -0.012, 0.815), 0.043, 0.04, 10, 1), "c_glove", f"hand.{s}", "org1")
        for k, dx in enumerate((-0.027, -0.009, 0.009, 0.027)):
            part(f"finger_{s}{k}", lambda bm, sx=sx, dx=dx: (tube(bm, (sx * 0.235 + dx, -0.014, 0.82), (sx * 0.235 + dx, -0.03, 0.765), 0.0085, 6),
                                                           tube(bm, (sx * 0.235 + dx, -0.03, 0.765), (sx * 0.235 + dx, -0.05, 0.738), 0.0078, 6)), "c_glove", f"hand.{s}", "smooth")
        part(f"thumb_{s}", lambda bm, sx=sx: (tube(bm, (sx * 0.205, -0.01, 0.865), (sx * 0.195, -0.035, 0.822), 0.0105, 6),
                                              tube(bm, (sx * 0.195, -0.035, 0.822), (sx * 0.2, -0.05, 0.795), 0.009, 6)), "c_glove", f"hand.{s}", "smooth")
        leg_skin = zskin([f"thigh.{s}", f"shin.{s}", f"foot.{s}"], [0.5, 0.13], 0.07)
        part(f"leg_{s}", lambda bm, sx=sx: ring_loft(bm, [
            ((sx * 0.105, 0, 0.97), 0.108, 0.105), ((sx * 0.105, 0, 0.86), 0.098, 0.095), ((sx * 0.105, 0, 0.66), 0.082, 0.082),
            ((sx * 0.105, 0, 0.52), 0.07, 0.072), ((sx * 0.105, -0.004, 0.46), 0.068, 0.068), ((sx * 0.105, 0.0, 0.32), 0.06, 0.062),
            ((sx * 0.105, 0, 0.225), 0.066, 0.066)], 12), "c_trousers", leg_skin, "org2")
        part(f"knee_patch_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, -0.068, 0.52), (0.09, 0.022, 0.12)), "c_jacket_dark", zskin([f"thigh.{s}", f"shin.{s}"], [0.5], 0.05), "hard")
        part(f"cargo_{s}", lambda bm, sx=sx: (box(bm, (sx * 0.195, -0.01, 0.76), (0.034, 0.1, 0.12)), box(bm, (sx * 0.2, -0.01, 0.805), (0.04, 0.11, 0.025))), "c_pack", f"thigh.{s}", "hard")
        part(f"boot_shaft_{s}", lambda bm, sx=sx: capsule(bm, (sx * 0.105, 0, 0.215), (sx * 0.105, 0, 0.1), 0.066, 0.064, 12, 2), "c_boot", zskin([f"shin.{s}", f"foot.{s}"], [0.13], 0.05), "org1")
        part(f"boot_toe_{s}", lambda bm, sx=sx: ellipsoid(bm, (sx * 0.105, -0.115, 0.058), (0.056, 0.09, 0.046), 2), "c_boot", f"foot.{s}", "smooth")
        part(f"boot_heel_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, 0.015, 0.058), (0.104, 0.125, 0.104)), "c_boot", f"foot.{s}", "hard")
        part(f"sole_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, -0.06, 0.014), (0.112, 0.31, 0.028)), "c_sole", f"foot.{s}", "hard")
        for k in range(4):
            part(f"lace_{s}{k}", lambda bm, sx=sx, k=k: tube(bm, (sx * 0.075, -0.062, 0.2 - k * 0.028), (sx * 0.135, -0.062, 0.2 - k * 0.028), 0.0055, 5), "c_strap", f"foot.{s}", "smooth")
        part(f"trouser_cuff_{s}", lambda bm, sx=sx: ring_loft(bm, [((sx * 0.105, 0, 0.215), 0.071, 0.071), ((sx * 0.105, 0, 0.255), 0.073, 0.073)], 12, cap=False),
             "c_trousers", zskin([f"shin.{s}", f"foot.{s}"], [0.12], 0.04), "smooth")


def build_mesh(arm):
    objs = []
    for name, me, mat, skin in PARTS:
        o = bpy.data.objects.new(name, me)
        P.link(o)
        me.materials.append(P.material(mat))
        if callable(skin):
            for v in me.vertices:
                for bone, w in skin(v.co).items():
                    if w > 0.001:
                        vg = o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)
                        vg.add([v.index], w, "REPLACE")
        else:
            vg = o.vertex_groups.new(name=skin)
            vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        objs.append(o)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    mesh.name = "climber"
    mesh.data.name = "climber"
    mesh.parent = arm
    mod = mesh.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    return mesh


# -- animation: IK-driven poses -------------------------------------------------------------

REST = {}
LEN = {}


def init_rest(arm):
    for b in arm.data.bones:
        REST[b.name] = b.matrix_local.copy()
    for name, (h, t, _) in BONES.items():
        LEN[name] = (Vector(t) - Vector(h)).length


def rel(b):
    p = BONES[b][2]
    return REST[p].inverted() @ REST[b] if p else REST[b]


def fk(bone, x=0.0, y=0.0, z=0.0, loc=(0, 0, 0)):
    """Basis matrix for a rotation of [x, y, z] radians about the model's axes (X flexion with
    positive leaning forward, i.e. towards -Y; Z turn), given in the rest frame."""
    m = REST[bone].to_3x3()
    r = Euler((x, y, z), "XYZ").to_matrix()
    q = (m.inverted() @ r @ m).to_4x4()
    t = Matrix.Translation(m.inverted() @ Vector(loc))
    return t @ q


def aim(bone, head, direction):
    """Armature-space pose matrix of a bone with its head at `head` pointing along `direction`
    (minimal twist from the rest orientation)."""
    r = REST[bone].to_3x3()
    rest_y = r @ Vector((0, 1, 0))
    q = rest_y.rotation_difference(Vector(direction).normalized())
    return Matrix.Translation(head) @ q.to_matrix().to_4x4() @ r.to_4x4()


def two_bone(root, target, l1, l2, pole):
    d = target - root
    dist = min(max(d.length, abs(l1 - l2) + 1e-4), l1 + l2 - 1e-4)
    dn = d.normalized() if d.length > 1e-6 else Vector((0, 0, -1))
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    p = Vector(pole) - dn * Vector(pole).dot(dn)
    p = p.normalized() if p.length > 1e-6 else Vector((0, -1, 0))
    return root + dn * a + p * h, root + dn * dist


def solve(par):
    """par: dict of pose parameters (see defaults in `base`). Returns {bone: basis matrix}."""
    P_ = {}
    B = {}

    def set_fk(bone, parent, basis):
        B[bone] = basis
        P_[bone] = (P_[parent] if parent else Matrix.Identity(4)) @ rel(bone) @ basis

    hx, hy, hz = par["hips"]
    set_fk("root", None, Matrix.Identity(4))
    set_fk("hips", "root", fk("hips", *par["hips_rot"], loc=(hx, hy, hz)))
    set_fk("spine", "hips", fk("spine", *par["spine"]))
    set_fk("chest", "spine", fk("chest", *par["chest"]))
    set_fk("neck", "chest", fk("neck", *par["neck"]))
    set_fk("head", "neck", fk("head", *par["head"]))
    set_fk("pack", "chest", fk("pack", *par["pack"]))

    def place(bone, parent, head, direction):
        m = aim(bone, head, direction)
        P_[bone] = m
        b = (rel(bone)).inverted() @ P_[parent].inverted() @ m
        b.translation = Vector((0, 0, 0))
        B[bone] = b
        P_[bone] = P_[parent] @ rel(bone) @ b  # re-derive without the residual translation

    for sx, s in ((1, "L"), (-1, "R")):
        # Arm.
        sh = P_["chest"] @ REST["chest"].inverted() @ Vector(BONES[f"upper_arm.{s}"][0])
        wrist_t = Vector(par["hand_" + s])
        elbow, wrist = two_bone(sh, wrist_t, LEN[f"upper_arm.{s}"], LEN[f"forearm.{s}"], (sx * 0.7, 0.35, -0.7))
        place(f"upper_arm.{s}", "chest", sh, elbow - sh)
        place(f"forearm.{s}", f"upper_arm.{s}", elbow, wrist - elbow)
        fd = (wrist - elbow).normalized()
        grip = Vector(par.get("grip_" + s, (0, -0.35, -1.0))).normalized()
        place(f"hand.{s}", f"forearm.{s}", wrist, (fd * 0.55 + grip * 0.45))
        # Leg.
        hp = P_["hips"] @ REST["hips"].inverted() @ Vector(BONES[f"thigh.{s}"][0])
        ankle_t = Vector(par["foot_" + s])
        knee, ankle = two_bone(hp, ankle_t, LEN[f"thigh.{s}"], LEN[f"shin.{s}"], (sx * 0.12, -1.0, 0.0))
        place(f"thigh.{s}", "hips", hp, knee - hp)
        place(f"shin.{s}", f"thigh.{s}", knee, ankle - knee)
        pitch = par.get("toe_" + s, -0.2)
        place(f"foot.{s}", f"shin.{s}", ankle, Vector((0, -1.0, pitch)))
    return B


def base():
    return {
        "hips": (0, 0, 0), "hips_rot": (0, 0, 0), "spine": (0, 0, 0), "chest": (0, 0, 0),
        "neck": (0, 0, 0), "head": (0, 0, 0), "pack": (0, 0, 0),
        "hand_L": (0.235, 0.0, 0.89), "hand_R": (-0.235, 0.0, 0.89),
        "foot_L": (0.105, 0.0, 0.095), "foot_R": (-0.105, 0.0, 0.095),
    }


def lerp3(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


TAU = math.tau


def limb_cycle(phase, lo, hi, lift, away):
    """A hold that slides from `hi` down to `lo` while loaded (first half), then lifts off the wall
    and returns up to `hi` (second half). Returns an (x-free) position offset triple (y, z, lift)."""
    phase %= 1.0
    if phase < 0.5:
        s = phase / 0.5
        return lo[0] + (hi[0] - lo[0]) * (1 - s), lo[1] + (hi[1] - lo[1]) * (1 - s), 0.0
    s = ease((phase - 0.5) / 0.5)
    arc = math.sin(math.pi * s) * away
    return lo[0] + (hi[0] - lo[0]) * s, lo[1] + (hi[1] - lo[1]) * s, arc


def clip_idle(t):
    p = base()
    b = math.sin(TAU * t)
    sway = math.sin(TAU * t)
    p["hips"] = (0.012 * sway, 0, -0.01 + 0.004 * b)
    p["hips_rot"] = (0, 0.03 * sway, 0.04 * math.sin(TAU * t * 2) * 0.3)
    p["spine"] = (0.02, 0, 0.03 * math.sin(TAU * t))
    p["chest"] = (0.015 * b, 0, -0.02 * math.sin(TAU * t))
    p["neck"] = (0.03, 0, 0)
    p["head"] = (0.04 * math.sin(TAU * t * 2 + 1), 0.0, 0.35 * math.sin(TAU * t))
    p["pack"] = (0.02 * b, 0, 0)
    p["hand_L"] = (0.255, -0.03 + 0.012 * b, 0.9 + 0.01 * sway)
    p["hand_R"] = (-0.255, -0.03 - 0.012 * b, 0.9 - 0.01 * sway)
    p["foot_L"] = (0.105, 0.0, 0.095)
    p["foot_R"] = (-0.105, 0.0, 0.095)
    return p


def clip_climb(t):
    p = base()
    c = math.cos(TAU * t)
    s = math.sin(TAU * t)
    hand_lo, hand_hi = (-0.4, 1.2), (-0.42, 1.66)
    foot_lo, foot_hi = (-0.04, 0.1), (-0.14, 0.42)
    # Left hand and right foot move together, then right hand and left foot.
    for side, hp, fp in (("L", t, t + 0.5), ("R", t + 0.5, t)):
        sx = 1 if side == "L" else -1
        hy, hz, lift = limb_cycle(hp, hand_lo, hand_hi, 0.0, 0.1)
        p["hand_" + side] = (sx * 0.24, hy + lift, hz)
        p["grip_" + side] = (0, -1.0, 0.3)
        fy, fz, flift = limb_cycle(fp, foot_lo, foot_hi, 0.0, 0.1)
        p["foot_" + side] = (sx * 0.12, fy + flift, fz)
        p["toe_" + side] = -0.15 - (0.35 if 0.5 <= fp % 1.0 else 0.0)
    p["hips"] = (0.02 * s, -0.1 + 0.015 * c, -0.035 + 0.02 * abs(s))
    p["hips_rot"] = (0.1, 0.05 * s, 0.07 * s)
    p["spine"] = (0.1, 0, -0.05 * s)
    p["chest"] = (0.06, 0, -0.07 * s)
    p["neck"] = (-0.15, 0, 0)
    p["head"] = (-0.3, 0, 0.1 * s)
    p["pack"] = (0.05 * math.sin(TAU * t - 0.8), 0, 0)
    return p


def clip_reach(t):
    p = base()
    s = math.sin(TAU * t)
    s2 = math.sin(TAU * t * 2)
    k = ease(0.5 + 0.5 * math.sin(TAU * t - 1.2))  # stretch and settle
    p["hand_L"] = (0.16 + 0.03 * s2, -0.34 - 0.04 * k, 1.78 + 0.1 * k)
    p["grip_L"] = (0, -0.6, 1.0)
    p["hand_R"] = (-0.22, -0.4, 1.38)
    p["grip_R"] = (0, -1.0, 0.3)
    p["foot_L"] = (0.12, -0.05, 0.3 + 0.012 * s2)
    p["foot_R"] = (-0.12, -0.17, 0.58)
    p["toe_L"] = -0.2
    p["toe_R"] = -0.5
    p["hips"] = (0.03, -0.13 - 0.015 * k, -0.03 + 0.03 * k)
    p["hips_rot"] = (0.12 + 0.05 * k, -0.1, 0.1)
    p["spine"] = (0.12 + 0.05 * k, 0, 0.06)
    p["chest"] = (0.1, 0, 0.1)
    p["neck"] = (-0.2, 0, 0)
    p["head"] = (-0.4 - 0.1 * k, 0, 0.05 * s)
    p["pack"] = (0.06 * s, 0, 0)
    return p


def clip_slip(t):
    p = base()
    j = math.sin(TAU * 3 * t)
    j2 = math.sin(TAU * 3 * t + 1.7)
    p["hand_L"] = (0.2, -0.38, 1.76 + 0.08 * j)
    p["hand_R"] = (-0.2, -0.38, 1.7 - 0.08 * j)
    p["grip_L"] = p["grip_R"] = (0, -0.5, 1.0)
    p["foot_L"] = (0.14, -0.05 - 0.17 * (0.5 + 0.5 * j), 0.32 + 0.22 * j)
    p["foot_R"] = (-0.14, -0.05 - 0.17 * (0.5 + 0.5 * j2), 0.34 + 0.22 * j2)
    p["toe_L"] = -0.5
    p["toe_R"] = -0.5
    p["hips"] = (0.01 * j, 0.1 + 0.03 * j, -0.03 + 0.04 * abs(j))
    p["hips_rot"] = (-0.25 + 0.1 * j, 0.1 * j2, 0.1 * j)
    p["spine"] = (-0.12, 0, 0.1 * j2)
    p["chest"] = (-0.1, 0, -0.1 * j)
    p["neck"] = (-0.2, 0, 0)
    p["head"] = (-0.35 + 0.15 * j, 0, 0.25 * j2)
    p["pack"] = (0.2 * j2, 0, 0)
    return p


def clip_rest(t):
    p = base()
    b = math.sin(TAU * t * 3)       # heavy breathing
    shake = ease((t - 0.3) / 0.12) * (1 - ease((t - 0.78) / 0.12))
    sh = math.sin(TAU * t * 9)
    p["hand_L"] = (0.22, -0.4, 1.3)
    p["grip_L"] = (0, -1.0, 0.3)
    hang = (-0.3 + 0.03 * sh, -0.06 + 0.05 * sh, 0.8)
    held = (-0.22, -0.4, 1.12)
    p["hand_R"] = lerp3(held, hang, shake)
    p["grip_R"] = (0, -0.3, -1.0) if shake > 0.5 else (0, -1.0, 0.3)
    p["foot_L"] = (0.13, -0.05, 0.12)
    p["foot_R"] = (-0.13, -0.1, 0.34)
    p["toe_R"] = -0.4
    p["hips"] = (0.01, 0.07, -0.015 + 0.006 * b)
    p["hips_rot"] = (-0.12, 0.0, 0.0)
    p["spine"] = (0.05 + 0.02 * b, 0, 0)
    p["chest"] = (0.1 + 0.03 * b, 0, 0)
    p["neck"] = (0.25, 0, 0)
    p["head"] = (0.2, 0, 0.12 * math.sin(TAU * t))
    p["pack"] = (0.03 * b, 0, 0)
    return p


def clip_fall(t):
    p = base()
    s = math.sin(TAU * t)
    c = math.cos(TAU * t)
    p["hand_L"] = (0.5 + 0.12 * s, 0.1, 1.85 + 0.18 * c)
    p["hand_R"] = (-0.5 - 0.12 * c, 0.1, 1.85 - 0.18 * s)
    p["grip_L"] = p["grip_R"] = (0, 0, 1.0)
    p["foot_L"] = (0.16, -0.18 * s, 0.38 + 0.2 * s)
    p["foot_R"] = (-0.16, 0.18 * s, 0.38 - 0.2 * s)
    p["toe_L"] = p["toe_R"] = -0.6
    p["hips"] = (0, 0.0, -0.02)
    p["hips_rot"] = (-0.45, 0.2 * s, 0.25 * c)
    p["spine"] = (-0.2, 0, 0.15 * c)
    p["chest"] = (-0.2, 0, -0.15 * c)
    p["neck"] = (-0.2, 0, 0)
    p["head"] = (-0.3, 0, 0.3 * s)
    p["pack"] = (0.3 * c, 0, 0.2 * s)
    return p


def clip_celebrate(t):
    p = base()
    s = math.sin(TAU * t * 2)
    hop = max(0.0, math.sin(TAU * t * 2))
    pump = math.sin(TAU * t * 4)
    p["hand_L"] = (0.34 + 0.05 * s, -0.04, 1.98 + 0.07 * pump)
    p["hand_R"] = (-0.34 - 0.05 * s, -0.04, 1.98 - 0.07 * pump)
    p["grip_L"] = p["grip_R"] = (0, 0, 1.0)
    p["foot_L"] = (0.12, 0.0, 0.095 + 0.1 * hop)
    p["foot_R"] = (-0.12, 0.0, 0.095 + 0.1 * hop)
    p["toe_L"] = p["toe_R"] = -0.2 - 0.5 * hop
    p["hips"] = (0.0, 0.0, -0.06 * (1 - hop) + 0.07 * hop)
    p["hips_rot"] = (0, 0.1 * s, 0.1 * s)
    p["spine"] = (-0.05, 0, 0.06 * s)
    p["chest"] = (-0.1, 0, -0.06 * s)
    p["neck"] = (-0.2, 0, 0)
    p["head"] = (-0.3, 0, 0.15 * s)
    p["pack"] = (0.1 * s, 0, 0)
    return p


CLIPS = [("idle_loop", 72, clip_idle), ("climb_loop", 36, clip_climb), ("reach_loop", 72, clip_reach),
         ("slip_loop", 16, clip_slip), ("rest_loop", 96, clip_rest), ("fall_loop", 24, clip_fall),
         ("celebrate_loop", 48, clip_celebrate)]


def make_action(arm, name, frames, fn):
    act = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for f in range(frames + 1):
        t = (f % frames) / frames
        B = solve(fn(t))
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            loc, rot, _ = B[pb.name].decompose()
            pb.rotation_quaternion = rot
            pb.location = loc if pb.name in ("hips", "root") else Vector((0, 0, 0))
            pb.keyframe_insert("rotation_quaternion", frame=1 + f)
            pb.keyframe_insert("location", frame=1 + f)
    arm.animation_data.action = None
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    return act


def build_animations(arm):
    init_rest(arm)
    for name, frames, fn in CLIPS:
        make_action(arm, name, frames, fn)
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)


def export(arm, mesh):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_materials="EXPORT", export_animations=True,
        export_animation_mode="NLA_TRACKS", export_skins=True, export_optimize_animation_size=False,
    )


def build():
    P.reset_scene()
    bpy.context.scene.render.fps = 24
    arm = make_armature()
    define_parts()
    mesh = build_mesh(arm)
    build_animations(arm)
    print(f"climber: {P.triangle_count([mesh])} triangles, {len(arm.data.bones)} bones")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    export(arm, mesh)
    print("saved", BLEND_PATH, "and", GLB_PATH)


if __name__ == "__main__":
    build()
