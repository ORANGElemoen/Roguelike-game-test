"""Builds the modular cliff kit (second pass, art upgrade 21 Dec 2026) for the five-beat route and exports
one .glb per piece for Godot.

Pieces (origin at bottom centre, climbable face towards -Y in Blender, which
is +Z in Godot; back and bottom faces are flat so pieces butt together):
  cliff_face   4 m wide, 6 m tall wall section (stack or line them up);
               cliff_face_b and cliff_face_c are variants with other strata
  ledge_small  narrow ledge for a hold-up spot (Long Reach)
  ledge_rest   wide ledge with a snow cap (Resting Ledge)
  loose_rock   cluster of loose boulders (Loose Rock hazard)

Run (desktop Blender):  blender --background --python build_cliff_kit.py
Run (bpy module):       python build_cliff_kit.py

Writes blender_source/environments/cliff_kit.blend and
godot_project/assets/environments/<piece>.glb
"""
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402
import rock_tools as R  # noqa: E402

BLEND_PATH = os.path.join(HERE, "cliff_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "environments")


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


def placed(obj, loc):
    obj.location = loc
    P.apply_transforms(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    return obj


def cliff_face(name="cliff_face", seed=1.3, cracks=(-0.9, 1.25)):
    # Second pass: one displaced wall slab with sandstone strata (a shelf lip
    # at the top of each band gives the route visible holds), two vertical
    # cracks and a jagged crest, decimated into irregular facets. Moss or
    # snow ("cover", recoloured per act in Godot) on the shelves and crest.
    wall = R.relief_wall(name, 4.4, 6.0, -0.86, 0.79, seed, res=0.09, crack_xs=cracks,
                         amp=0.3, band=0.95, lip=0.24, top_jag=0.35)
    R.decimate(wall, 0.38)
    R.bake_rock(wall, "sandstone", "cover", seed=seed, cover_dot=0.72, band=0.95)
    return wall


def _slab(name, size, seed, cover=True, ratio=0.4):
    slab = R.rock_lump(name, size, seed, subdiv=4, amp=0.18, strata=0.12)
    # Flatten the back so it sits against the wall.
    for v in slab.data.vertices:
        v.co.y = min(v.co.y, 0.0)
    R.decimate(slab, ratio)
    R.bake_rock(slab, "sandstone_dark", "cover" if cover else None, seed=seed, cover_dot=0.55, dark_bands=False)
    return slab


def ledge_small():
    return join("ledge_small", [_slab("ledge_small", (0.85, 0.9, 0.23), 2.2)])


def ledge_rest():
    slab = _slab("lr_slab", (1.35, 1.25, 0.34), 3.3)
    # A small cairn on the resting ledge: someone stopped here before.
    stones = []
    for k, (r, z) in enumerate(((0.13, 0.0), (0.1, 0.11), (0.075, 0.2), (0.05, 0.27))):
        st = R.rock_lump(f"lr_cairn_{k}", (r * 1.2, r, r * 0.55), 9.0 + k, subdiv=2, amp=0.2)
        st.location = (0.8, -0.75, 0.6 + z)
        P.apply_transforms(st)
        bpy.context.view_layer.objects.active = st
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
        R.decimate(st, 0.6)
        R.bake_rock(st, "rock_grey", None, seed=k, dark_bands=False)
        stones.append(st)
    return join("ledge_rest", [slab] + stones)


def loose_rock():
    specs = [((0.30, 0.26, 0.24), (0.0, 0.0, 0.0), "rock_grey"),
             ((0.22, 0.2, 0.18), (0.45, -0.15, 0.0), "sandstone_dark"),
             ((0.17, 0.15, 0.15), (-0.40, -0.10, 0.0), "rock_grey"),
             ((0.14, 0.12, 0.12), (0.15, -0.35, 0.0), "sandstone"),
             ((0.12, 0.11, 0.1), (0.05, 0.05, 0.36), "sandstone_dark")]
    parts = []
    for i, (size, loc, mat) in enumerate(specs):
        rock = R.rock_lump(f"lrk_{i}", size, 7.0 + i * 1.9, subdiv=3, amp=0.3)
        rock.location = loc
        P.apply_transforms(rock)
        bpy.context.view_layer.objects.active = rock
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
        R.decimate(rock, 0.35)
        R.bake_rock(rock, mat, None, seed=i, dark_bands=False)
        parts.append(rock)
    return join("loose_rock", parts)


def build():
    P.reset_scene()
    # Three cliff faces with different strata and cracks, so a long wall
    # doesn't repeat (RouteStage picks one per tile).
    pieces = [cliff_face(), cliff_face("cliff_face_b", 4.7, (-1.5, 0.3)), cliff_face("cliff_face_c", 8.1, (0.8,)),
              ledge_small(), ledge_rest(), loose_rock()]
    # Spread them out in the .blend so they are easy to inspect.
    for i, o in enumerate(pieces):
        o.location.x = i * 5.0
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
