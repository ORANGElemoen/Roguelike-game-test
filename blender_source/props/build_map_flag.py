"""Builds the route map's summit flag (asset audit, 23 Dec 2026) and exports it
for Godot. One flag stands on a little rock perch beside every climb point
Jeff has finished, in place of the code-drawn stick and box.

Piece (origin at the bottom centre, map units, the cloth flies towards +X so
it matches the old drawn flag):
  map_flag   a 0.9 tall wooden pole planted in a cairn of three stones, cord
             lashing at the foot and the head, and a tapered deep orange
             pennant with a wave in it and a chalk tally on both sides (four
             strokes and a cross stroke, the game's Summit Tally mark).

Run (desktop Blender):  blender --background --python build_map_flag.py
Run (bpy module):       python build_map_flag.py
"""
import math
import os
import sys

import bpy  # noqa: F401
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
sys.path.insert(0, HERE)
import palette as P  # noqa: E402
from build_camp_kit import build_with_slots, cyl, tube  # noqa: E402

BLEND_PATH = os.path.join(HERE, "map_flag.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "props")

POLE_H = 0.9
POLE_R = 0.026
CLOTH_W = 0.40
CLOTH_H = 0.24
CLOTH_TOP = 0.88
THICK = 0.012


def wave(u):
    """Sideways (y) offset of the cloth at u (0 at the pole, 1 at the tip)."""
    return 0.035 * math.sin(u * math.pi * 1.6) * u


def cloth_height(u):
    return CLOTH_H * (1.0 - 0.55 * u)


def cloth(bm):
    cols = 9
    faces = set()
    front, back = [], []
    for i in range(cols + 1):
        u = i / cols
        x = POLE_R * 0.6 + u * CLOTH_W
        h = cloth_height(u)
        top = CLOTH_TOP - 0.012 * u          # a slight droop at the tip
        y = wave(u)
        col_f, col_b = [], []
        for z in (top, top - h):
            col_f.append(bm.verts.new((x, y - THICK / 2, z)))
            col_b.append(bm.verts.new((x, y + THICK / 2, z)))
        front.append(col_f)
        back.append(col_b)
    for i in range(cols):
        f0, f1, b0, b1 = front[i], front[i + 1], back[i], back[i + 1]
        faces.add(bm.faces.new((f0[0], f1[0], f1[1], f0[1])))      # -Y face
        faces.add(bm.faces.new((b0[0], b0[1], b1[1], b1[0])))      # +Y face
        faces.add(bm.faces.new((f0[0], b0[0], b1[0], f1[0])))      # top edge
        faces.add(bm.faces.new((f0[1], f1[1], b1[1], b0[1])))      # bottom edge
    last_f, last_b = front[-1], back[-1]
    faces.add(bm.faces.new((last_f[0], last_b[0], last_b[1], last_f[1])))
    return faces


def tally(bm):
    """Four chalk strokes and a cross stroke on both sides of the cloth."""
    faces = set()
    for side in (-1, 1):
        for k in range(4):
            u = 0.16 + 0.09 * k
            x = POLE_R * 0.6 + u * CLOTH_W
            h = cloth_height(u) * 0.62
            mid = CLOTH_TOP - 0.006 * u - cloth_height(u) / 2
            y = wave(u) + side * (THICK / 2 + 0.003)
            faces |= tube(bm, (x - 0.004, y, mid - h / 2), (x + 0.004, y, mid + h / 2), 0.0045, segs=4)
        u0, u1 = 0.1, 0.5
        x0, x1 = POLE_R * 0.6 + u0 * CLOTH_W, POLE_R * 0.6 + u1 * CLOTH_W
        z0 = CLOTH_TOP - cloth_height(u0) * 0.78
        z1 = CLOTH_TOP - 0.006 - cloth_height(u1) * 0.25
        y0, y1 = wave(u0) + side * (THICK / 2 + 0.006), wave(u1) + side * (THICK / 2 + 0.006)
        faces |= tube(bm, (x0, y0, z0), (x1, y1, z1), 0.0045, segs=4)
    return faces


def pole(bm):
    f = cyl(bm, POLE_R, POLE_R * 0.8, POLE_H, 0.0, segs=7)
    f |= cyl(bm, POLE_R * 1.4, POLE_R * 0.5, 0.035, POLE_H, segs=7)   # rounded knob
    return f


def lashing(bm):
    f = set()
    for z in (0.16, 0.19, CLOTH_TOP - 0.02, CLOTH_TOP - CLOTH_H + 0.02):
        f |= cyl(bm, POLE_R * 1.35, POLE_R * 1.35, 0.018, z, segs=7)
    return f


def stone(bm, size, at, yaw, tilt):
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    verts = res["verts"]
    m = (Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
         @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    for i, v in enumerate(verts):
        jitter = 0.86 + 0.28 * ((i * 37 % 11) / 10.0)
        v.co = m @ (v.co * jitter)
    return {f for v in verts for f in v.link_faces}


def cairn(bm):
    f = set()
    f |= stone(bm, (0.15, 0.12, 0.07), (0.0, 0.0, 0.06), 0.3, 0.05)
    f |= stone(bm, (0.11, 0.09, 0.055), (0.02, -0.01, 0.15), 1.2, -0.08)
    f |= stone(bm, (0.07, 0.06, 0.04), (-0.015, 0.01, 0.22), 2.1, 0.1)
    return f


def build():
    P.reset_scene()
    mats = ["inn_timber", "jacket_deep", "chalk", "webbing", "cairn_stone"]
    obj = build_with_slots("map_flag", [(4, cairn), (0, pole), (3, lashing), (1, cloth), (2, tally)], mats,
                           shade=lambda poly: 0.85 + 0.15 * min(1.0, poly.center.z / 0.3))
    # The cairn sits a touch into the ground so the flag never floats.
    for v in obj.data.vertices:
        v.co.z -= 0.012
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    P.export_glb(os.path.join(EXPORT_DIR, "map_flag.glb"), [obj])
    print(f"map_flag: {P.triangle_count([obj])} triangles")
    print(f"saved {BLEND_PATH}")


if __name__ == "__main__":
    build()
