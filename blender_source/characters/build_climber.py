"""Builds the rigged main climber (Blender job 3, 22 Dec 2026) and exports it
for Godot as godot_project/assets/characters/climber_main.glb.

Design: consolidated from Orange's Forge concept art (C:\\sd-forge\\project_summit_art\\Main character
concept art). The images disagree on some colours, so the common design wins:
burnt-orange jacket, olive trousers, dark brown boots, black gloves, a teal
climbing helmet with a front headlamp (housing, lens, rear battery) and chin
strap, a short beard, a harness with leg loops, carabiners and a hip bottle,
and an olive pack with a teal lid and shoulder straps and a red rope coil.
(Mainly "Climber concept2" for colour and the headlamp, #5 for the pack and
harness, #6 for the climbing poses.)

Rig: one skeleton (root, hips, spine, chest, neck, head, pack, and per side
upper_arm, forearm, hand, thigh, shin, foot), one skinned mesh with rigid
weights (every part belongs to one bone). Animations (NLA tracks, exported as
glTF animations; names ending _loop loop in Godot):
  idle_loop, climb_loop, reach_loop, slip_loop, rest_loop, fall_loop,
  celebrate_loop  (the seven states of ClimberAnimator)

Conventions as the placeholder: 1 unit = 1 m, origin at the feet, front faces
-Y in Blender (+Z in Godot), ~1.75 m tall. The headlamp lens uses mat_lamp_glow
(ClimbLights finds the lamp by that material name).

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


# -- mesh helpers --------------------------------------------------------------------

def _basis(d):
    d = Vector(d).normalized()
    helper = Vector((0, 1, 0)) if abs(d.z) > 0.9 else Vector((0, 0, 1))
    u = d.cross(helper).normalized()
    v = d.cross(u).normalized()
    return u, v


def ring_loft(bm, rings, sides=10, cap=True):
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


def capsule(bm, a, b, ra, rb, sides=8):
    """A tapered tube from a to b with rounded ends."""
    a, b = Vector(a), Vector(b)
    d = (b - a)
    n = d.normalized()
    u, v = _basis(d)
    prof = [(a - n * ra * 0.55, ra * 0.55), (a, ra), (a + d * 0.5, (ra + rb) * 0.52), (b, rb), (b + n * rb * 0.55, rb * 0.55)]
    loops = []
    for c, r in prof:
        loops.append([bm.verts.new(c + (u * math.cos(i / sides * math.tau) + v * math.sin(i / sides * math.tau)) * r) for i in range(sides)])
    for p, q in zip(loops, loops[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((p[i], p[j], q[j], q[i]))
    bm.faces.new(loops[0][::-1])
    bm.faces.new(loops[-1])


def tube(bm, a, b, r, sides=4):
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


def box(bm, c, size):
    res = bmesh.ops.create_cube(bm, size=1.0)
    for vt in res["verts"]:
        vt.co = Vector((vt.co.x * size[0], vt.co.y * size[1], vt.co.z * size[2])) + Vector(c)


def ellipsoid(bm, c, radii, sub=1, keep_above=None):
    res = bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=1.0)
    for vt in res["verts"]:
        vt.co = Vector((vt.co.x * radii[0], vt.co.y * radii[1], vt.co.z * radii[2])) + Vector(c)
    if keep_above is not None:
        bad = [f for f in bm.faces if f.calc_center_median().z < keep_above]
        bmesh.ops.delete(bm, geom=bad, context="FACES")


PARTS = []   # (name, bmesh, material, bone)


def part(name, builder, mat, bone):
    bm = bmesh.new()
    builder(bm)
    PARTS.append((name, bm, mat, bone))


# -- the climber -----------------------------------------------------------------------

def define_parts():
    # Torso, hips, collar.
    part("torso_low", lambda bm: ring_loft(bm, [((0, 0, 1.0), 0.17, 0.108), ((0, 0, 1.12), 0.185, 0.116), ((0, 0, 1.31), 0.2, 0.12)], 10), "c_jacket", "spine")
    part("torso_up", lambda bm: ring_loft(bm, [((0, 0, 1.22), 0.195, 0.118), ((0, 0, 1.34), 0.222, 0.13), ((0, 0, 1.44), 0.222, 0.115), ((0, 0, 1.5), 0.12, 0.09)], 10), "c_jacket", "chest")
    part("collar", lambda bm: ring_loft(bm, [((0, 0, 1.46), 0.115, 0.105), ((0, 0, 1.54), 0.1, 0.092), ((0, 0, 1.59), 0.088, 0.082)], 10), "c_jacket", "chest")
    part("chest_pocket", lambda bm: box(bm, (0.085, -0.13, 1.36), (0.095, 0.022, 0.075)), "c_jacket_dark", "chest")
    part("zip", lambda bm: box(bm, (0, -0.126, 1.24), (0.009, 0.008, 0.36)), "c_strap", "chest")
    part("pelvis", lambda bm: ring_loft(bm, [((0, 0, 0.83), 0.15, 0.1), ((0, 0, 0.95), 0.178, 0.112), ((0, 0, 1.07), 0.172, 0.106)], 10), "c_trousers", "hips")
    # Harness.
    part("belt", lambda bm: ring_loft(bm, [((0, 0, 0.985), 0.184, 0.121), ((0, 0, 1.03), 0.184, 0.121)], 10, cap=False), "c_strap", "hips")
    for sx in (1, -1):
        s = "L" if sx > 0 else "R"
        part(f"leg_loop_{s}", lambda bm, sx=sx: ring_loft(bm, [((sx * 0.1, 0, 0.74), 0.092, 0.092), ((sx * 0.1, 0, 0.77), 0.092, 0.092)], 8, cap=False), "c_strap", f"thigh.{s}")
        part(f"carabiner_{s}", lambda bm, sx=sx: _carabiner(bm, (sx * 0.115, -0.13, 1.0)), "metal", "hips")
    part("bottle", lambda bm: capsule(bm, (-0.2, -0.01, 0.80), (-0.2, -0.01, 0.93), 0.033, 0.033, 8), "c_pack_teal", "hips")
    part("bottle_cap", lambda bm: tube(bm, (-0.2, -0.01, 0.955), (-0.2, -0.01, 0.99), 0.016, 6), "c_strap", "hips")
    part("hip_pouch", lambda bm: box(bm, (0.19, 0.0, 0.93), (0.055, 0.1, 0.12)), "c_pack", "hips")
    # Head, neck, face, beard.
    part("neck", lambda bm: capsule(bm, (0, 0, 1.49), (0, 0, 1.58), 0.046, 0.046, 8), "skin", "neck")
    part("head", lambda bm: ellipsoid(bm, (0, 0, 1.655), (0.078, 0.092, 0.098), 1), "skin", "head")
    part("nose", lambda bm: tube(bm, (0, -0.085, 1.645), (0, -0.105, 1.63), 0.014, 4), "skin", "head")
    part("beard", lambda bm: ellipsoid(bm, (0, -0.04, 1.6), (0.073, 0.068, 0.05), 1), "c_beard", "head")
    # Helmet and headlamp.
    part("helmet", lambda bm: ellipsoid(bm, (0, 0.0, 1.685), (0.106, 0.118, 0.098), 1, keep_above=1.67), "c_helmet", "head")
    part("helmet_brim", lambda bm: box(bm, (0, -0.118, 1.678), (0.15, 0.06, 0.012)), "c_helmet", "head")
    part("lamp_band", lambda bm: ring_loft(bm, [((0, 0, 1.69), 0.112, 0.123), ((0, 0, 1.722), 0.109, 0.12)], 10, cap=False), "c_strap", "head")
    part("lamp_housing", lambda bm: box(bm, (0, -0.126, 1.716), (0.078, 0.05, 0.052)), "c_housing", "head")
    part("lamp_lens", lambda bm: box(bm, (0, -0.1535, 1.716), (0.058, 0.008, 0.036)), "lamp_glow", "head")
    part("lamp_battery", lambda bm: box(bm, (0, 0.126, 1.7), (0.065, 0.045, 0.045)), "c_housing", "head")
    for sx in (1, -1):
        part(f"chin_strap_{sx}", lambda bm, sx=sx: (tube(bm, (sx * 0.093, -0.01, 1.665), (sx * 0.06, -0.05, 1.575), 0.005, 4),
                                                    tube(bm, (sx * 0.06, -0.05, 1.575), (0, -0.075, 1.563), 0.005, 4)), "c_strap", "head")
    # Pack, straps, rope.
    part("pack_body", lambda bm: ring_loft(bm, [((0, 0.175, 1.02), 0.15, 0.08), ((0, 0.178, 1.14), 0.166, 0.092), ((0, 0.18, 1.4), 0.172, 0.097), ((0, 0.178, 1.5), 0.145, 0.085)], 8), "c_pack", "pack")
    part("pack_lid", lambda bm: ring_loft(bm, [((0, 0.178, 1.455), 0.176, 0.102), ((0, 0.178, 1.54), 0.168, 0.1), ((0, 0.176, 1.595), 0.12, 0.076)], 8), "c_pack_teal", "pack")
    for sx in (1, -1):
        part(f"pack_pocket_{sx}", lambda bm, sx=sx: box(bm, (sx * 0.185, 0.175, 1.16), (0.05, 0.1, 0.22)), "c_pack", "pack")
        part(f"pack_strap_{sx}", lambda bm, sx=sx: (tube(bm, (sx * 0.1, 0.13, 1.5), (sx * 0.125, -0.01, 1.53), 0.017, 4),
                                                    tube(bm, (sx * 0.125, -0.01, 1.53), (sx * 0.11, -0.128, 1.33), 0.017, 4),
                                                    tube(bm, (sx * 0.11, -0.128, 1.33), (sx * 0.13, -0.12, 1.06), 0.017, 4)), "c_pack_teal", "chest")
    part("chest_strap", lambda bm: box(bm, (0, -0.134, 1.36), (0.22, 0.012, 0.022)), "c_strap", "chest")
    part("rope_coil", lambda bm: capsule(bm, (-0.15, 0.175, 0.97), (0.15, 0.175, 0.97), 0.075, 0.075, 8), "rope_red", "pack")
    # Arms and legs, both sides.
    for sx, s in ((1, "L"), (-1, "R")):
        sh, el, wr = (sx * SH, 0, 1.42), (sx * 0.235, 0, 1.14), (sx * 0.235, 0, 0.89)
        part(f"shoulder_{s}", lambda bm, sh=sh: ellipsoid(bm, sh, (0.07, 0.07, 0.07), 1), "c_jacket", f"upper_arm.{s}")
        part(f"upper_arm_{s}", lambda bm, sh=sh, el=el: capsule(bm, sh, el, 0.058, 0.05, 8), "c_jacket", f"upper_arm.{s}")
        part(f"forearm_{s}", lambda bm, el=el, wr=wr: capsule(bm, el, wr, 0.052, 0.043, 8), "c_jacket", f"forearm.{s}")
        part(f"cuff_{s}", lambda bm, sx=sx: ring_loft(bm, [((sx * 0.235, 0, 0.88), 0.047, 0.047), ((sx * 0.235, 0, 0.915), 0.047, 0.047)], 8, cap=False), "c_strap", f"forearm.{s}")
        part(f"glove_{s}", lambda bm, wr=wr, sx=sx: (capsule(bm, wr, (sx * 0.235, -0.012, 0.79), 0.043, 0.038, 8),
                                                     capsule(bm, (sx * 0.215, -0.025, 0.87), (sx * 0.2, -0.06, 0.83), 0.015, 0.012, 5)), "c_glove", f"hand.{s}")
        hp, kn, an = (sx * HIP, 0, 0.92), (sx * 0.105, 0, 0.50), (sx * 0.105, 0, 0.095)
        part(f"thigh_{s}", lambda bm, hp=hp, kn=kn: capsule(bm, hp, kn, 0.09, 0.068, 8), "c_trousers", f"thigh.{s}")
        part(f"knee_{s}", lambda bm, kn=kn: ellipsoid(bm, kn, (0.07, 0.07, 0.07), 1), "c_trousers", f"thigh.{s}")
        part(f"knee_patch_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, -0.062, 0.52), (0.09, 0.02, 0.11)), "c_jacket_dark", f"thigh.{s}")
        part(f"shin_{s}", lambda bm, kn=kn, an=an: capsule(bm, kn, an, 0.066, 0.054, 8), "c_trousers", f"shin.{s}")
        part(f"boot_shaft_{s}", lambda bm, sx=sx: capsule(bm, (sx * 0.105, 0, 0.21), (sx * 0.105, 0, 0.1), 0.062, 0.06, 8), "c_boot", f"foot.{s}")
        part(f"boot_toe_{s}", lambda bm, sx=sx: ellipsoid(bm, (sx * 0.105, -0.115, 0.055), (0.054, 0.085, 0.042), 1), "c_boot", f"foot.{s}")
        part(f"boot_heel_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, 0.015, 0.055), (0.1, 0.12, 0.1)), "c_boot", f"foot.{s}")
        part(f"sole_{s}", lambda bm, sx=sx: box(bm, (sx * 0.105, -0.06, 0.013), (0.108, 0.3, 0.026)), "c_sole", f"foot.{s}")


def _carabiner(bm, c):
    """A small D-shaped ring standing in the XZ plane."""
    cx, cy, cz = c
    n = 10
    rim = []
    for i in range(n):
        a = i / n * math.tau
        rim.append((cx + math.cos(a) * 0.018, cz + math.sin(a) * 0.028))
    for i in range(n):
        j = (i + 1) % n
        tube(bm, (rim[i][0], cy, rim[i][1]), (rim[j][0], cy, rim[j][1]), 0.0045, 4)


def build_mesh(arm):
    objs = []
    for name, bm, mat, bone in PARTS:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        P.link(o)
        me.materials.append(P.material(mat))
        vg = o.vertex_groups.new(name=bone)
        vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        P.shade_flat(o)
        objs.append(o)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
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


# -- animation ---------------------------------------------------------------------------

def local_quat(arm, bone, x=0.0, y=0.0, z=0.0):
    """A rotation of [x, y, z] radians about the model's axes (X flexion, Y twist/spread,
    Z turn), expressed in the bone's own frame."""
    m = arm.data.bones[bone].matrix_local.to_3x3()
    r = Euler((x, y, z), "XYZ").to_matrix()
    return (m.inverted() @ r @ m).to_quaternion()


def make_action(arm, name, frames, fn, keys=None):
    """Keys every bone at evenly spaced frames. fn(t) -> ({bone: (x, y, z)}, hips_offset)."""
    keys = keys or frames // 2
    act = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for k in range(keys + 1):
        t = k / keys
        rot, hips_off = fn(t)
        frame = 1 + t * frames
        for b in arm.pose.bones:
            b.rotation_mode = "QUATERNION"
            x, y, z = rot.get(b.name, (0.0, 0.0, 0.0))
            b.rotation_quaternion = local_quat(arm, b.name, x, y, z)
            b.keyframe_insert("rotation_quaternion", frame=frame)
        hb = arm.pose.bones["hips"]
        m = arm.data.bones["hips"].matrix_local.to_3x3()
        hb.location = m.inverted() @ Vector(hips_off)
        hb.keyframe_insert("location", frame=frame)
    arm.animation_data.action = None
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    return act


def pose_dict(la, ra, lfa, rfa, lt, rt, ls, rs, spread, lean, head, spine_twist=0.0, hand=0.0):
    """Joint angles: upper arms, forearms (elbow bend), thighs, shins (knee bend)."""
    return {
        "upper_arm.L": (la, -spread, 0), "upper_arm.R": (ra, spread, 0),
        "forearm.L": (lfa, 0, 0), "forearm.R": (rfa, 0, 0),
        "hand.L": (hand, 0, 0), "hand.R": (hand, 0, 0),
        "thigh.L": (lt, -0.04, 0), "thigh.R": (rt, 0.04, 0),
        "shin.L": (ls, 0, 0), "shin.R": (rs, 0, 0),
        "spine": (lean * 0.5, 0, spine_twist), "chest": (lean * 0.5, 0, -spine_twist * 0.5),
        "head": (head, 0, 0),
    }


def build_animations(arm):
    tau = math.tau

    def idle(t):
        b = math.sin(tau * t)
        return pose_dict(-0.12, -0.12, -0.25, -0.25, -0.02, -0.02, 0.04, 0.04, 0.08, -0.02 + 0.02 * b, 0.0 + 0.02 * b), (0, 0, 0.004 * b)

    def climb(t):
        s = math.sin(tau * t)
        lt = -0.45 - 0.45 * max(-s, 0)
        rt = -0.45 - 0.45 * max(s, 0)
        return (pose_dict(-2.25 - 0.4 * s, -2.25 + 0.4 * s, -0.35, -0.35, lt, rt, 0.35 + 0.6 * max(-s, 0), 0.35 + 0.6 * max(s, 0),
                          0.25, -0.08, -0.4, spine_twist=0.08 * s), (0.012 * s, 0, 0.012 * math.cos(2 * tau * t)))

    def reach(t):
        s = math.sin(tau * t)
        return pose_dict(-2.95, -2.0 + 0.3 * s, -0.15, -0.5, -0.2, -0.9, 0.15, 0.9, 0.15, -0.15, -0.5, spine_twist=0.06 * s), (0, 0, 0.01 * s)

    def slip(t):
        j = math.sin(tau * 3 * t) * 0.25
        return pose_dict(-2.9 + j, -2.6 - j, -0.2, -0.3, 0.3 + j, -0.3 - j, 0.3, 0.5, 0.6, 0.1, -0.2), (0.02 * j, 0, -0.03 * abs(j))

    def rest(t):
        b = math.sin(tau * t) * 0.05
        return pose_dict(-0.25 + b, -0.25 + b, -0.4, -0.4, -0.1, -0.1, 0.1, 0.1, 0.15, -0.03 + b, 0.0), (0, 0, 0.005 * b * 10)

    def fall(t):
        f = math.sin(tau * t) * 0.6
        return pose_dict(-2.6 + f, -2.6 - f, -0.3, -0.3, -0.6 - f, -0.6 + f, 0.6 + 0.3 * f, 0.6 - 0.3 * f, 0.8, 0.4, 0.2), (0, 0, 0)

    def celebrate(t):
        w = math.sin(tau * t) * 0.25
        return pose_dict(-3.0, -3.0, -0.2, -0.2, -0.05, -0.05, 0.05, 0.05, 0.35 + w, 0.1, -0.2), (0, 0, 0.02 * abs(math.sin(tau * t)))

    make_action(arm, "idle_loop", 48, idle, 8)
    make_action(arm, "climb_loop", 24, climb, 12)
    make_action(arm, "reach_loop", 48, reach, 12)
    make_action(arm, "slip_loop", 12, slip, 12)
    make_action(arm, "rest_loop", 60, rest, 12)
    make_action(arm, "fall_loop", 16, fall, 8)
    make_action(arm, "celebrate_loop", 24, celebrate, 12)
    for b in arm.pose.bones:
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = (1, 0, 0, 0)
        b.location = (0, 0, 0)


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
