"""Builds Jeff, the climber, and exports it for Godot.

Third pass (23 Dec 2026): Jeff from his Forge turnaround sheet and head
studies (concept_art/characters/jeff_turnaround.png, jeff_head_*.png): a
rust-orange jacket with a collar and two chest pockets, a teal shirt at the
neck, a full dark beard and moustache, Orange's pick of a teal vented helmet
with the headlamp, a webbing belt with pouches, Kevin the chalk bag on his
left hip, Nana June's brass watch on his left wrist, brown cargo trousers,
long dark gaiters, tan gloves and a canvas pack. The joints, node names and
proportions are unchanged, so the animation works as before. The file keeps
its old name (climber_placeholder) so nothing else changes.
Second pass (art upgrade, 21 Dec 2026): rounded, tapered limbs instead of
tubes, a shaped jacket with a hood, hem band and chest pocket, a harness with
leg loops and carabiners, a vented helmet with a headlamp, gloves with
thumbs, shaped boots with laces, and a fuller pack (lid, side pockets,
shoulder straps, rope coil and an ice axe).

Run (desktop Blender):  blender --background --python build_climber_placeholder.py
Run (bpy module):       python build_climber_placeholder.py

Writes:
  blender_source/characters/climber_placeholder.blend
  godot_project/assets/characters/climber_placeholder.glb

Conventions: 1 unit = 1 m, origin at the feet, front faces -Y in Blender
(+Z in Godot after glTF export). Arms and legs are separate meshes whose
origins sit at the shoulder and hip joints, so Godot can swing them for
simple placeholder climbing animation before a rigged model exists. Each arm
has a forearm child (origin at the elbow) and each leg a shin child (origin
at the knee), so elbows and knees bend too (animation pass, 22 Dec 2026).

Swapping in the final climber: keep the node names body, head, backpack,
arm_l, arm_r, leg_l, leg_r, and their children forearm_l, forearm_r, shin_l,
shin_r (ClimberAnimator works without the children, just stiffer), or give
ClimberAnimator a rigged model and an AnimationPlayer; nothing else in the
game reads the model.
"""
import math
import os
import sys

import bpy
import bmesh  # noqa: E402  (bmesh needs bpy loaded first)
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402

BLEND_PATH = os.path.join(HERE, "climber_placeholder.blend")
GLB_PATH = os.path.join(ROOT, "godot_project", "assets", "characters", "climber_placeholder.glb")


def _active():
    return bpy.context.view_layer.objects.active


def _finish(o, name, mat, smooth=True, subsurf=0):
    o.name = name
    P.apply_transforms(o)
    if subsurf:
        m = o.modifiers.new("subsurf", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    if smooth:
        P.shade_smooth(o)
    else:
        P.shade_flat(o)
    return P.assign(o, mat)


def rbox(name, size, loc, mat, bevel=0.03, subsurf=0, rot=(0, 0, 0)):
    """A rounded box (bevel, optionally subdivided for a soft shape)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = _active()
    o.scale = size
    P.apply_transforms(o)
    if bevel > 0:
        m = o.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = 3
        m.limit_method = "NONE"
    return _finish(o, name, mat, subsurf=subsurf)


def ball(name, radius, loc, mat, scale=(1, 1, 1), segments=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=segments, ring_count=rings)
    o = _active()
    o.scale = scale
    return _finish(o, name, mat)


def limb(name, a, b, ra, rb, mat, verts=14, caps=True):
    """A tapered limb from point a (radius ra) to b (radius rb), with round caps."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=ra, radius2=rb, depth=d.length,
                                    location=(a + b) / 2)
    o = _active()
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    parts = [_finish(o, name, mat)]
    if caps:
        parts.append(ball(name + "_ca", ra, a, mat, segments=verts, rings=8))
        parts.append(ball(name + "_cb", rb, b, mat, segments=verts, rings=8))
    return parts


def ring(name, major, minor, loc, mat, rot=(0, 0, 0), scale=(1, 1, 1), segs=(24, 8)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc, rotation=rot,
                                     major_segments=segs[0], minor_segments=segs[1])
    o = _active()
    o.scale = scale
    return _finish(o, name, mat)


def tube(name, radius, depth, loc, mat, rot=(0, 0, 0), verts=12):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=loc, rotation=rot, vertices=verts)
    o = _active()
    return _finish(o, name, mat)


def torso_shell(name, mat, z0, z1, rx0, ry0, rx1, ry1, loc_y=0.0, verts=20):
    """A tapered oval tube closed at both ends, softened with a subdivision."""
    bm = bmesh.new()
    rings = 6
    rows = []
    for j in range(rings + 1):
        t = j / rings
        z = z0 + (z1 - z0) * t
        # Chest swell in the middle, shoulders round off at the top.
        swell = 1.0 + 0.10 * math.sin(t * math.pi)
        rx = (rx0 + (rx1 - rx0) * t) * swell
        ry = (ry0 + (ry1 - ry0) * t) * swell
        if j == rings:
            rx *= 0.82
            ry *= 0.85
        row = []
        for i in range(verts):
            a = 2 * math.pi * i / verts
            row.append(bm.verts.new((math.sin(a) * rx, loc_y + math.cos(a) * ry, z)))
        rows.append(row)
    for j in range(rings):
        for i in range(verts):
            i2 = (i + 1) % verts
            bm.faces.new((rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = P.mesh_object(name, bm)
    m = o.modifiers.new("subsurf", "SUBSURF")
    m.levels = 1
    P.shade_smooth(o)
    return P.assign(o, mat)


def join(name, parts, pivot):
    """Join parts into one mesh named `name` with its origin at `pivot`."""
    flat = []
    for p in parts:
        flat.extend(p if isinstance(p, list) else [p])
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in flat:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    for o in flat:
        o.select_set(True)
    bpy.context.view_layer.objects.active = flat[0]
    bpy.ops.object.join()
    o = _active()
    o.name = name
    o.data.name = name
    bpy.context.scene.cursor.location = pivot
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


def build():
    P.reset_scene()
    root = bpy.data.objects.new("climber_placeholder", None)
    root.empty_display_type = "PLAIN_AXES"
    P.link(root)

    # ---- Body: jacket, hood, belt and harness, trousers. Front is -Y. ----
    # Jeff (23 Dec 2026), from concept_art/characters/jeff_turnaround.png: a
    # rust-orange jacket with a stand-up collar and two chest pockets, a teal
    # shirt at the neck, a wide webbing belt with pouches, brown cargo trousers.
    jacket = torso_shell("jacket", "jeff_jacket", 0.90, 1.44, 0.20, 0.135, 0.225, 0.14)
    side_l = rbox("panel_l", (0.03, 0.17, 0.40), (0.215, 0.0, 1.16), "jeff_jacket_deep", bevel=0.012)
    side_r = rbox("panel_r", (0.03, 0.17, 0.40), (-0.215, 0.0, 1.16), "jeff_jacket_deep", bevel=0.012)
    hem = ring("hem", 0.19, 0.03, (0, 0, 0.94), "jeff_jacket_deep", scale=(1.08, 0.74, 1.0))
    collar = ring("collar", 0.085, 0.032, (0, 0.0, 1.455), "jeff_jacket", scale=(1.1, 1.05, 1.3), segs=(20, 6))
    shirt = ring("shirt", 0.072, 0.02, (0, -0.012, 1.44), "shirt_teal", scale=(1.0, 1.0, 1.0), segs=(18, 5))
    zip_line = rbox("zip", (0.014, 0.012, 0.46), (0, -0.152, 1.18), "jeff_jacket_deep", bevel=0.004)
    pockets = [rbox(f"pocket_{s}", (0.10, 0.022, 0.11), (0.085 * sx, -0.15, 1.27), "jeff_jacket_deep", bevel=0.012)
               for s, sx in (("l", 1), ("r", -1))]
    flaps = [rbox(f"flap_{s}", (0.105, 0.026, 0.03), (0.085 * sx, -0.153, 1.33), "jeff_jacket", bevel=0.008)
             for s, sx in (("l", 1), ("r", -1))]
    hips = torso_shell("hips_mesh", "jeff_trousers", 0.80, 0.95, 0.185, 0.13, 0.19, 0.13)
    belt = ring("belt", 0.188, 0.026, (0, 0, 0.905), "webbing", scale=(1.04, 0.74, 1.0))
    buckle = rbox("buckle", (0.07, 0.02, 0.05), (0, -0.142, 0.905), "metal", bevel=0.008)
    pouches = [rbox("pouch_r", (0.07, 0.05, 0.09), (-0.16, -0.085, 0.87), "jeff_trousers_dark", bevel=0.015),
               rbox("pouch_b", (0.09, 0.045, 0.08), (-0.12, 0.13, 0.875), "jeff_trousers_dark", bevel=0.015)]
    biners = []
    for k, (x, y) in enumerate(((0.17, -0.06), (0.19, 0.03))):
        biners.append(ring(f"biner_{k}", 0.025, 0.006, (x, y, 0.86), "metal", rot=(0, math.radians(90), 0),
                           scale=(1.0, 0.7, 1.4), segs=(12, 5)))
    # Kevin the chalk bag, on his left hip.
    chalk = tube("chalk_bag", 0.05, 0.10, (0.165, 0.08, 0.85), "jeff_pack", verts=14)
    chalk_rim = ring("chalk_rim", 0.05, 0.011, (0.165, 0.08, 0.90), "webbing", segs=(14, 5))
    body = join("body", [jacket, side_l, side_r, hem, collar, shirt, zip_line, hips, belt, buckle, chalk,
                         chalk_rim] + pockets + flaps + pouches + biners, (0, 0, 0.88))

    # ---- Head: face with a full dark beard, teal vented helmet with a headlamp. ----
    skull = ball("skull", 0.118, (0, 0, 1.585), "skin", scale=(0.95, 1.0, 1.08), segments=20, rings=14)
    nose = ball("nose", 0.024, (0, -0.12, 1.575), "skin", scale=(0.8, 1.0, 1.15), segments=10, rings=6)
    ears = [ball(f"ear_{s}", 0.026, (0.112 * sx, 0.0, 1.585), "skin", scale=(0.5, 1.0, 1.2), segments=10, rings=6)
            for s, sx in (("l", 1), ("r", -1))]
    eyes = [ball(f"eye_{s}", 0.013, (0.038 * sx, -0.108, 1.603), "eye", scale=(1.0, 0.6, 0.8), segments=8, rings=5)
            for s, sx in (("l", 1), ("r", -1))]
    brows = [rbox(f"brow_{s}", (0.045, 0.014, 0.012), (0.04 * sx, -0.108, 1.622), "beard", bevel=0.004,
                  rot=(0, math.radians(-8 * sx), 0)) for s, sx in (("l", 1), ("r", -1))]
    # The beard wraps the jaw from ear to ear; the moustache sits over it.
    beard = ball("beard", 0.1, (0, -0.042, 1.50), "beard", scale=(1.02, 0.8, 0.7), segments=18, rings=10)
    chin_tuft = ball("chin_tuft", 0.045, (0, -0.075, 1.455), "beard", scale=(1.0, 0.75, 0.9), segments=12, rings=8)
    tache = [limb(f"tache_{s}", (0.008 * sx, -0.122, 1.553), (0.05 * sx, -0.105, 1.535), 0.014, 0.008, "beard",
                  verts=8) for s, sx in (("l", 1), ("r", -1))]
    helmet = ball("helmet", 0.138, (0, 0.006, 1.625), "helmet_teal", scale=(1.04, 1.08, 0.86), segments=22, rings=14)
    bpy.context.view_layer.objects.active = helmet
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(helmet.data)
    # Mesh coordinates are local to the sphere's centre (z = 1.625).
    doomed = [v for v in bm.verts if v.co.z < -0.012]
    bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    bmesh.update_edit_mesh(helmet.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    solid = helmet.modifiers.new("solid", "SOLIDIFY")
    solid.thickness = 0.012
    brim = ring("brim", 0.136, 0.011, (0, 0.006, 1.616), "webbing", scale=(1.04, 1.08, 1.0), segs=(28, 6))
    vents = [rbox(f"vent_{k}", (0.02, 0.07, 0.012), (x, 0.03, 1.735), "webbing", bevel=0.005)
             for k, x in enumerate((-0.05, 0.0, 0.05))]
    lamp = rbox("lamp", (0.06, 0.03, 0.04), (0, -0.142, 1.655), "webbing", bevel=0.01)
    lens = ball("lens", 0.016, (0, -0.158, 1.655), "lamp_glow", scale=(1, 0.5, 1), segments=10, rings=6)
    strap = ring("lamp_strap", 0.135, 0.007, (0, 0.006, 1.655), "webbing", scale=(1.05, 1.1, 1.0), segs=(28, 4))
    head_obj = join("head", [skull, nose, beard, chin_tuft, helmet, brim, lamp, lens, strap] + ears + eyes +
                    brows + tache + vents, (0, 0, 1.46))

    # ---- Backpack: body, lid, pockets, straps, rope coil, ice axe. ----
    pack = rbox("pack_main", (0.34, 0.20, 0.50), (0, 0.255, 1.15), "jeff_pack", bevel=0.07, subsurf=1)
    lid = rbox("pack_lid", (0.33, 0.22, 0.09), (0, 0.255, 1.43), "jeff_pack_dark", bevel=0.04, subsurf=1)
    pocket_b = rbox("pack_pocket", (0.24, 0.06, 0.20), (0, 0.37, 1.04), "jeff_pack_dark", bevel=0.025, subsurf=1)
    side_pockets = [rbox(f"pack_side_{s}", (0.05, 0.13, 0.18), (0.185 * sx, 0.26, 1.0), "jeff_pack_dark",
                         bevel=0.02, subsurf=1) for s, sx in (("l", 1), ("r", -1))]
    straps = []
    for s, sx in (("l", 1), ("r", -1)):
        # Over the shoulder and down the chest.
        straps += limb(f"strap_top_{s}", (0.11 * sx, 0.15, 1.40), (0.12 * sx, -0.06, 1.45), 0.022, 0.022,
                       "webbing", verts=8)
        straps += limb(f"strap_front_{s}", (0.12 * sx, -0.13, 1.40), (0.14 * sx, -0.145, 1.04), 0.022, 0.02,
                       "webbing", verts=8)
    sternum = rbox("sternum", (0.22, 0.015, 0.02), (0, -0.155, 1.30), "webbing", bevel=0.006)
    # A coiled rope: several thin loops, slightly fanned, strapped under the lid.
    coils = []
    for k in range(5):
        coils.append(ring(f"rope_coil_{k}", 0.115 - 0.004 * k, 0.014, (0.0, 0.37 + 0.012 * k, 1.25),
                          "rope_yellow" if k % 2 == 0 else "rope_red",
                          rot=(math.radians(90), math.radians(-14 + 7 * k), 0), segs=(24, 6)))
    axe = limb("axe_shaft", (0.09, 0.37, 0.95), (0.11, 0.37, 1.48), 0.014, 0.012, "webbing", verts=8)
    axe_head = rbox("axe_head", (0.17, 0.025, 0.03), (0.10, 0.375, 1.50), "metal", bevel=0.006,
                    rot=(0, math.radians(-12), 0))
    bedroll = tube("bedroll", 0.065, 0.38, (0, 0.27, 1.53), "shirt_teal", rot=(0, math.radians(90), 0), verts=14)
    bedroll_bands = [ring(f"band_{k}", 0.066, 0.008, (x, 0.27, 1.53), "webbing",
                          rot=(0, math.radians(90), 0), segs=(14, 4)) for k, x in enumerate((-0.12, 0.12))]
    backpack = join("backpack", [pack, lid, pocket_b, sternum, axe_head, bedroll] + coils + side_pockets +
                    straps + axe + bedroll_bands, (0, 0.14, 1.14))

    # ---- Arms: origin at the shoulder, hanging slightly outwards. ----
    arms = []
    for side, sx in (("l", 1), ("r", -1)):
        shoulder = (0.25 * sx, 0, 1.36)
        upper = limb(f"upper_{side}", (0.245 * sx, 0, 1.37), (0.285 * sx, 0.01, 1.10), 0.068, 0.056, "jeff_jacket")
        lower = limb(f"lower_{side}", (0.285 * sx, 0.01, 1.10), (0.31 * sx, -0.01, 0.86), 0.056, 0.05, "jeff_jacket")
        elbow = ball(f"elbow_{side}", 0.06, (0.287 * sx, 0.016, 1.10), "jeff_jacket_deep", segments=12, rings=8)
        cuff = ring(f"cuff_{side}", 0.046, 0.016, (0.312 * sx, -0.012, 0.84), "jeff_gaiter", segs=(14, 6))
        palm = ball(f"glove_{side}", 0.058, (0.318 * sx, -0.01, 0.77), "jeff_glove", scale=(0.75, 1.0, 1.25))
        thumb = limb(f"thumb_{side}", (0.30 * sx, -0.045, 0.79), (0.29 * sx, -0.07, 0.74), 0.018, 0.015, "jeff_glove",
                     verts=8)
        knuckle = ball(f"knuckle_{side}", 0.04, (0.32 * sx, -0.012, 0.715), "jeff_trousers_dark", scale=(0.8, 1.1, 0.8),
                       segments=10, rings=6)
        # Upper arm (origin at the shoulder) with the forearm as its child
        # (origin at the elbow), so the animation can bend the elbow.
        arm = join(f"arm_{side}", [upper, elbow], shoulder)
        extra = []
        if side == "l":
            # Nana June's brass watch on his left wrist, always in view.
            extra.append(ring("watch", 0.05, 0.01, (0.31 * sx, -0.011, 0.875), "webbing", segs=(14, 5)))
            extra.append(tube("watch_face", 0.022, 0.012, (0.31 * sx + 0.045, -0.02, 0.875), "brass",
                              rot=(0, math.radians(90), 0), verts=12))
        fore = join(f"forearm_{side}", [lower, cuff, palm, thumb, knuckle] + extra, (0.287 * sx, 0.012, 1.10))
        arms.append((arm, fore))

    # ---- Legs: origin at the hip. ----
    legs = []
    for side, sx in (("l", 1), ("r", -1)):
        hip = (0.10 * sx, 0, 0.82)
        thigh = limb(f"thigh_{side}", (0.10 * sx, 0, 0.84), (0.105 * sx, -0.01, 0.46), 0.1, 0.075, "jeff_trousers")
        shin = limb(f"shin_{side}", (0.105 * sx, -0.01, 0.46), (0.10 * sx, 0.0, 0.15), 0.07, 0.058, "jeff_trousers")
        knee = ball(f"knee_{side}", 0.06, (0.105 * sx, -0.045, 0.47), "jeff_trousers_dark", scale=(1.0, 0.7, 1.15),
                    segments=12, rings=8)
        loop = ring(f"leg_loop_{side}", 0.093, 0.012, (0.10 * sx, -0.005, 0.76), "webbing",
                    rot=(math.radians(-8), 0, 0), segs=(18, 5))
        # Cargo pocket on the outside of each thigh, and long dark gaiters.
        cargo = rbox(f"cargo_{side}", (0.03, 0.11, 0.13), (0.19 * sx, -0.012, 0.60), "jeff_trousers_dark", bevel=0.012)
        gaiter = limb(f"gaiter_{side}", (0.10 * sx, -0.004, 0.36), (0.10 * sx, 0.0, 0.15), 0.074, 0.068, "jeff_gaiter",
                      verts=14)
        boot = rbox(f"boot_{side}", (0.13, 0.22, 0.13), (0.10 * sx, -0.03, 0.085), "boot_brown", bevel=0.05, subsurf=1)
        toe = ball(f"toe_{side}", 0.068, (0.10 * sx, -0.125, 0.065), "boot_brown", scale=(1.0, 1.1, 0.75),
                   segments=14, rings=8)
        sole = rbox(f"sole_{side}", (0.14, 0.255, 0.035), (0.10 * sx, -0.045, 0.0175), "sole", bevel=0.012)
        laces = [rbox(f"lace_{side}_{k}", (0.07, 0.012, 0.01), (0.10 * sx, -0.10 + k * 0.035, 0.145 - k * 0.006),
                      "webbing", bevel=0.003) for k in range(3)]
        # Thigh (origin at the hip) with the shin and boot as its child
        # (origin at the knee), so the animation can bend the knee.
        leg = join(f"leg_{side}", [thigh, knee, loop, cargo], hip)
        lower_leg = join(f"shin_{side}", [shin, boot, toe, sole] + gaiter + laces, (0.105 * sx, -0.01, 0.46))
        legs.append((leg, lower_leg))

    parts = [body, head_obj, backpack]
    for o in parts:
        o.parent = root
    for upper_part, lower_part in arms + legs:
        upper_part.parent = root
        # Keep the child where it is: its parent's origin is the joint above.
        lower_part.parent = upper_part
        lower_part.matrix_parent_inverse = upper_part.matrix_world.inverted()
        parts += [upper_part, lower_part]
    bpy.context.scene.cursor.location = (0, 0, 0)

    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    P.export_glb(GLB_PATH, [root] + parts)
    print(f"climber_placeholder: {len(parts)} parts, {P.triangle_count(parts)} triangles")
    print(f"saved {BLEND_PATH}\nexported {GLB_PATH}")


if __name__ == "__main__":
    build()
