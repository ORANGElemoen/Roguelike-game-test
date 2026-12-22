"""Builds the deep-relief cliff pieces (Blender jobs from the effects pass,
22 Dec 2026, job 2) and exports one .glb per piece for Godot.

The original cliff kit is a heightfield: its cracks are ~0.2 m deep and
nothing can overhang, so up close the shadow-map shadows (which only see
geometry) are shallower than the carved relief the rock shader draws. These
pieces have real depth:

  cliff_face_d     4.4 x 6 m wall tile like cliff_face, with two deep
                   fissures (about 0.55 m deep, 0.3 m wide at the face)
  cliff_face_e     the same with one big chimney crack (about 0.75 m deep,
                   0.5 m wide) and a smaller one
  cliff_overhang   a 3 m wide rock roof that sticks 1.1 m out of the wall and
                   hangs a dark hollow under it. Origin at the bottom centre
                   of the back edge (y = 0 is the wall face); the back is
                   buried 0.4 m in the wall. Dressing, not a hold.

Same materials and baked "Col" shading as the other kits: mat_sandstone and
mat_cover (recoloured per act in Godot).

Run (desktop Blender):  blender --background --python build_cliff_deep_kit.py
Run (bpy module):       python build_cliff_deep_kit.py
"""
import math
import os
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402
import rock_tools as R  # noqa: E402

BLEND_PATH = os.path.join(HERE, "cliff_deep_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "environments")


def deep_face(name, seed, cracks, depth, width):
    wall = R.relief_wall(name, 4.4, 6.0, -0.86, 0.79, seed, res=0.075, crack_xs=cracks,
                         amp=0.3, band=0.95, lip=0.24, top_jag=0.35, crack_depth=depth, crack_width=width)
    R.decimate(wall, 0.33)
    R.bake_rock(wall, "sandstone", "cover", seed=seed, cover_dot=0.72, band=0.95)
    return wall


def overhang(name, seed, width=3.0):
    """A roof of rock: a profile (y, z) swept along X. Negative y sticks out of the wall."""
    ctrl = [(0.4, 0.0), (-0.25, 0.04), (-0.8, 0.1), (-1.1, 0.26), (-1.12, 0.5), (-0.95, 0.78),
            (-0.5, 0.98), (0.0, 1.08), (0.4, 1.12)]
    # Resample the control polygon so the noise has vertices to push around.
    pts = []
    per = 3
    for a, b in zip(ctrl, ctrl[1:]):
        for t in range(per):
            k = t / per
            pts.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
    pts.append(ctrl[-1])
    m = len(pts)
    nx = 26
    bm = bmesh.new()
    rows = []
    for i in range(nx + 1):
        u = i / nx
        x = (u - 0.5) * width + 0.06 * noise.noise(Vector((u * 6, seed, 2.0)))
        taper = 0.55 + 0.45 * R.smoothstep(0.0, 0.2, u) * R.smoothstep(0.0, 0.2, 1 - u)
        ring = []
        for py, pz in pts:
            out = max(0.0, -py)
            y = py * (taper if py < 0 else 1.0)
            z = pz
            # Bedding: each course steps out a little, like the wall's strata.
            y -= 0.07 * out * (((z * 3.2 + seed) % 1.0) ** 2)
            n = Vector((x * 1.4, py * 2.2, pz * 2.2 + seed))
            y += 0.09 * R.fbm(n, 2) * (0.3 + out)
            z += 0.07 * R.fbm(n + Vector((5, 5, 5)), 2)
            ring.append(bm.verts.new((x, y, z)))
        rows.append(ring)
    for i in range(nx):
        for k in range(m):
            kk = (k + 1) % m
            bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][kk], rows[i][kk]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    R.decimate(obj, 0.55)
    # Decimation can flip a few faces; make the hull consistent again.
    bm2 = bmesh.new()
    bm2.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces[:])
    bm2.to_mesh(obj.data)
    bm2.free()
    R.bake_rock(obj, "sandstone", "cover", seed=seed, cover_dot=0.6, band=0.7)
    return obj


def build():
    P.reset_scene()
    pieces = [deep_face("cliff_face_d", 6.3, (-1.2, 1.0), 0.55, 0.13),
              deep_face("cliff_face_e", 9.4, (-0.3, 1.5), 0.75, 0.22),
              overhang("cliff_overhang", 4.0)]
    for i, o in enumerate(pieces):
        o.location.x = i * 5.5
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
