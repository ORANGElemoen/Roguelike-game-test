"""Builds the scenery kit (art upgrade, 21 Dec 2026) and exports one .glb per
piece for Godot. Scenery is dressing around the climb and on the route map:
the game never reads it.

Pieces (origin at the bottom centre, 1 unit = 1 m):
  pine_a, pine_b   faceted pines, ~4.5 m and ~3.2 m tall (Act I forest)
  boulder          a big rock with moss / snow on top ("cover")
  ice_shard        a cluster of ice blades (the glacier acts)
  far_range        a 90 degree arc of distant peaks, radius 120 m, with snow
                   caps; Godot rings the scene with four of them
  ground           a 100 x 80 m faceted ground patch, flat around the foot of
                   the wall and rising into hills to the sides and behind it

Materials Godot recolours per act (see scripts/presentation/scenery_stage.gd):
  mat_cover (moss / snow), mat_ground, mat_far_rock.

Run (desktop Blender):  blender --background --python build_scenery_kit.py
Run (bpy module):       python build_scenery_kit.py
"""
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402
import rock_tools as R  # noqa: E402

BLEND_PATH = os.path.join(HERE, "scenery_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "environments", "scenery")


def _apply_loc(o):
    P.apply_transforms(o)
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.view_layer.objects:
        x.select_set(False)
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)


def join(name, parts):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


def _flat_vc(obj, mats, shade=None):
    """Assigns materials (by face index function) and a simple baked shade."""
    obj.data.materials.clear()
    for m in mats:
        obj.data.materials.append(P.material_vc(m))
    me = obj.data
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        k = 0.78 + 0.22 * max(0.0, poly.normal.dot(L))
        if shade:
            k *= shade(poly)
        k += 0.05 * noise.noise(poly.center * 3.7)
        k = max(0.3, min(1.0, k))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)


def pine(name, height, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    tiers = 5 if height > 4 else 4
    trunk_h = height * 0.16
    # Trunk.
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=height * 0.045, radius2=height * 0.03,
                          depth=trunk_h * 1.6, matrix=__import__("mathutils").Matrix.Translation((0, 0, trunk_h * 0.8)))
    trunk_faces = set(bm.faces)
    z = trunk_h
    for t in range(tiers):
        f = t / tiers
        r = height * (0.27 - 0.2 * f) * rng.uniform(0.9, 1.1)
        h = (height - trunk_h) / tiers * 1.75
        segs = 7
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=0.0, depth=h,
                                    matrix=__import__("mathutils").Matrix.Translation((0, 0, z + h / 2)))
        # Ragged hem: push the base ring in and out, tilt the tier a touch.
        for v in res["verts"]:
            if v.co.z < z + 0.01:
                a = math.atan2(v.co.y, v.co.x)
                v.co.x *= 1.0 + 0.18 * math.sin(a * 3 + seed + t)
                v.co.y *= 1.0 + 0.18 * math.sin(a * 3 + seed + t)
                v.co.z -= rng.uniform(0.0, 0.15) * h
        z += (height - trunk_h) / tiers * 0.82
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    trunk_idx = set(range(len(trunk_faces)))
    _flat_vc(obj, ["pine_needles", "bark", "cover"])
    for poly in obj.data.polygons:
        if poly.index in trunk_idx:
            poly.material_index = 1
        elif poly.normal.z > 0.55 and noise.noise(poly.center * 2.0 + Vector((seed, 0, 0))) > -0.1:
            poly.material_index = 2  # snow / light on the top of each tier
        else:
            poly.material_index = 0
    return obj


def boulder(name, seed):
    b = R.rock_lump(name, (1.1, 0.9, 0.75), seed, subdiv=4, amp=0.32, strata=0.08)
    R.decimate(b, 0.22)
    R.bake_rock(b, "sandstone_dark", "cover", seed=seed, cover_dot=0.55, dark_bands=False)
    return b


def ice_shard(name, seed):
    rng = random.Random(seed)
    parts = []
    for k in range(5):
        h = rng.uniform(1.2, 3.0)
        r = rng.uniform(0.28, 0.55)
        bm = bmesh.new()
        import mathutils
        bmesh.ops.create_cone(bm, cap_ends=True, segments=5, radius1=r, radius2=r * 0.08, depth=h,
                              matrix=mathutils.Matrix.Translation((0, 0, h / 2)))
        for v in bm.verts:
            v.co += Vector((noise.noise(v.co * 2 + Vector((k, seed, 0))) * 0.08,) * 3)
        o = P.mesh_object(f"{name}_{k}", bm)
        o.location = (rng.uniform(-0.9, 0.9), rng.uniform(-0.5, 0.5), 0)
        o.rotation_euler = (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 6.28))
        _apply_loc(o)
        parts.append(o)
    base = R.rock_lump(f"{name}_base", (1.1, 0.8, 0.25), seed + 3, subdiv=3, amp=0.3)
    n_base = len(base.data.polygons)
    parts.append(base)
    o = join(name, parts)
    _flat_vc(o, ["ice", "cover"], shade=lambda p: 1.15 if p.normal.z > 0.3 else 0.85)
    total = len(o.data.polygons)
    for poly in o.data.polygons:
        poly.material_index = 1 if poly.index >= total - n_base else 0
    return o


def far_range(name, seed, radius=120.0, arc=math.radians(100), height=34.0):
    """Distant peaks along an arc facing the origin; snow above a wavy line."""
    seg = 90
    rows = 14
    bm = bmesh.new()
    grid = []
    for j in range(rows + 1):
        v = j / rows
        row = []
        for i in range(seg + 1):
            u = i / seg
            a = -arc / 2 + arc * u
            # Ridge height: a few big peaks plus detail.
            ridge = height * (0.45 + 0.35 * max(0.0, R.fbm(Vector((u * 5.0, seed, 0)), 3))
                              + 0.25 * abs(math.sin(u * 9.0 + seed)) ** 3)
            z = ridge * v
            # Bottom rows step outward to give the slopes depth.
            r = radius + (1.0 - v) * 14.0 + 3.0 * noise.noise(Vector((u * 20, v * 4, seed)))
            row.append(bm.verts.new((math.sin(a) * r, -math.cos(a) * r, z - 4.0)))
        grid.append(row)
    for j in range(rows):
        for i in range(seg):
            bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = P.mesh_object(name, bm)
    R.decimate(o, 0.5)
    o.data.materials.clear()
    o.data.materials.append(P.material_vc("far_rock"))
    o.data.materials.append(P.material_vc("snow"))
    col = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.6, 0.2, 0.75)).normalized()
    for poly in o.data.polygons:
        c = poly.center
        snowline = height * 0.52 + 5.0 * noise.noise(Vector((c.x * 0.05, c.y * 0.05, seed)))
        poly.material_index = 1 if c.z > snowline else 0
        k = 0.7 + 0.3 * max(0.0, poly.normal.dot(L))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    # Faces must point at the origin (inwards).
    return o


def ground(name, seed):
    """A 100 x 80 m patch: flat around the foot of the wall, rising into hills
    to the sides and behind it (Blender +Y, which is Godot -Z)."""
    nx, ny = 50, 40
    bm = bmesh.new()
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = (i / nx - 0.5) * 100.0
            y = (j / ny) * 80.0 - 14.0     # -14 (under the camera) to +66 (behind the wall)
            dist = max(0.0, abs(x) - 10.0) + max(0.0, y - 6.0) * 0.6
            hill = min(1.0, dist / 25.0) ** 1.6
            z = 0.25 * noise.noise(Vector((x * 0.15, y * 0.15, seed))) + hill * (
                5.0 + 5.0 * R.fbm(Vector((x * 0.04, y * 0.04, seed + 1)), 3))
            row.append(bm.verts.new((x, y, z - 0.05)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    o = P.mesh_object(name, bm)
    R.decimate(o, 0.6)
    _flat_vc(o, ["ground"])
    return o


def build():
    P.reset_scene()
    P.PALETTE.setdefault("ground", (0.55, 0.36, 0.24))
    pieces = [pine("pine_a", 4.6, 1), pine("pine_b", 3.3, 2), boulder("boulder", 4.4), ice_shard("ice_shard", 5),
              far_range("far_range", 2.0), ground("ground", 3.0)]
    for i, o in enumerate(pieces):
        o.location.x = i * 6.0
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
