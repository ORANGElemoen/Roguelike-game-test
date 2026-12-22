"""Builds the ice kit (Blender jobs from the effects pass, 22 Dec 2026) and
exports one .glb per piece for Godot. Ice formations for Act II and cornices
for the crest in Act III; dressing only, the game never reads them.

Pieces (1 unit = 1 m, front faces -Y in Blender, so the wall is at y = 0 and
pieces stick out toward the camera):
  ice_icicles        a 1.3 m lip of ice with a row of hanging icicles, up to
                     0.9 m. ORIGIN AT THE TOP BACK EDGE: it hangs below z = 0.
  ice_icicles_small  the same idea, 0.6 m wide with short icicles, for ledges.
  ice_seep           a frozen seep: a 1.3 x 3.2 m sheet of ribbed ice running
                     down the wall, ending in a fringe of drips. ORIGIN AT THE
                     TOP CENTRE, against the wall (y = 0); hangs below z = 0.
  crest_cornice      a 4.4 m snow cornice overhanging 1.2 m, with an icy
                     underside, to sit along the top of a cliff section.
                     Origin at the bottom centre of its back edge.

Materials: mat_ice, mat_ice_deep, mat_ice_blue (ice), mat_cover (snow on the
top of the cornice; Godot recolours it per act, see act_mood.gd).

Run (desktop Blender):  blender --background --python build_ice_kit.py
Run (bpy module):       python build_ice_kit.py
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
sys.path.insert(0, HERE)
import palette as P  # noqa: E402
import rock_tools as R  # noqa: E402
import build_scenery_kit as S  # noqa: E402  (join, _apply_loc, _flat_vc)

BLEND_PATH = os.path.join(HERE, "ice_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "environments", "scenery")


def _icicle(bm, x, y, top_z, length, radius, rng, sides=5):
    """One icicle: a cone with its tip down, a little bent and rough."""
    segs = 3
    bend = Vector((rng.uniform(-0.04, 0.04), rng.uniform(-0.06, 0.0), 0.0))
    rings = []
    for k in range(segs + 1):
        t = k / segs
        r = radius * (1.0 - t) ** 0.85 + (0.004 if k < segs else 0.0)
        c = Vector((x, y, top_z - length * t)) + bend * t * t
        ring = []
        for i in range(sides):
            a = i / sides * math.tau + rng.uniform(-0.15, 0.15)
            ring.append(bm.verts.new(c + Vector((math.cos(a) * r, math.sin(a) * r, 0))))
        rings.append(ring)
    for k in range(segs):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    # Close the top (hidden in the lip) and the tip.
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def icicle_row(name, width, count, longest, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    depth = 0.3
    # The lip the icicles hang from: a faceted bar, thicker toward the middle.
    for i in range(count):
        t = (i + 0.5) / count
        x = (t - 0.5) * width * 0.9 + rng.uniform(-0.03, 0.03)
        mid = 1.0 - abs(t - 0.5) * 1.5
        length = longest * max(0.18, mid) * rng.uniform(0.55, 1.0)
        radius = (0.03 + 0.05 * length / longest) * rng.uniform(0.8, 1.1)
        _icicle(bm, x, -depth * rng.uniform(0.35, 0.65), 0.03, length, radius, rng)
        if rng.random() < 0.45:   # a thin second one next to it
            _icicle(bm, x + rng.uniform(0.05, 0.09), -depth * 0.4, 0.03, length * rng.uniform(0.3, 0.55), radius * 0.5, rng, 4)
    lip = bmesh.ops.create_cube(bm, size=1.0)
    for v in lip["verts"]:
        v.co.x *= width
        v.co.y = v.co.y * depth - depth / 2
        v.co.z = v.co.z * 0.09 - 0.01
        v.co += Vector((noise.noise(v.co * 4 + Vector((seed, 0, 0))) * 0.03,) * 3)
    bm.faces.ensure_lookup_table()
    lip_faces = {f for v in lip["verts"] for f in v.link_faces}
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    me = obj.data
    me.materials.clear()
    for m in ("ice", "ice_deep"):
        me.materials.append(P.material_vc(m))
    n = len(me.polygons)
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        is_lip = poly.index >= n - 6
        poly.material_index = 1 if is_lip else 0
        # Lighter at the tip, darker up in the lip.
        k = 0.95 if not is_lip else 0.75
        k *= 0.82 + 0.18 * (1.0 - min(1.0, max(0.0, -poly.center.z) / max(longest, 0.1)))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k * 1.03, 1.0)
    P.shade_flat(obj)
    return obj


def frozen_seep(name, seed, width=1.3, height=3.2):
    nx, ny = 11, 22
    rng = random.Random(seed)
    bm = bmesh.new()
    # Each column ends at its own height: a fringe of drips of different lengths.
    drop = []
    for i in range(nx + 1):
        u = i / nx
        base = 0.82 + 0.18 * noise.noise(Vector((u * 5, seed, 0)))
        edge = min(u, 1 - u) * 2          # 0 at the sides, 1 in the middle
        drop.append(height * base * (0.7 + 0.3 * edge) * (0.85 if i % 2 else 1.0) * rng.uniform(0.82, 1.0))
    grid = []
    for j in range(ny + 1):
        row = []
        v = j / ny
        for i in range(nx + 1):
            u = i / nx
            x = (u - 0.5) * width * (0.5 + 0.5 * v ** 0.55)     # a seep fans out as it runs down
            z = -v * drop[i]
            edge = min(u, 1 - u) * 2
            ribs = 0.02 * math.sin(u * math.tau * 4.5 + noise.noise(Vector((u * 3, v * 2, seed))) * 3)
            bulge = 0.02 + 0.09 * (edge ** 0.7) * (0.55 + 0.45 * math.sin(v * math.pi * 0.9))
            fatten = 0.06 * (v ** 3) * edge     # the bottom ends bulge into drips
            grow = R.smoothstep(0.0, 0.22, v)                    # feathers into the wall at the top
            y = -grow * (bulge + ribs * edge + fatten + 0.025 * noise.noise(Vector((x * 4, z * 2, seed)))) - 0.004
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    obj = P.mesh_object(name, bm)
    R.decimate(obj, 0.8)
    me = obj.data
    me.materials.clear()
    for m in ("ice", "ice_deep"):
        me.materials.append(P.material_vc(m))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        c = poly.center
        thick = -c.y
        poly.material_index = 1 if thick < 0.045 else 0
        k = 0.7 + 0.3 * max(0.0, poly.normal.dot(L)) + 0.1 * noise.noise(c * 3)
        k = max(0.5, min(1.0, k))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k * 1.03, 1.0)
    P.shade_flat(obj)
    return obj


def _recalc_normals(obj):
    """Decimation can flip a few faces; make the hull consistent again."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()


def cornice(name, seed, width=4.4):
    """A wind-sculpted snow overhang along the crest. Profile (y, z) is swept
    along X; the lip wanders, droops and tapers at the ends."""
    prof = [(0.45, 0.0), (-0.15, 0.05), (-0.75, 0.3), (-1.15, 0.62), (-1.2, 0.95), (-0.95, 1.22), (-0.4, 1.38), (0.45, 1.3)]
    nx = 24
    bm = bmesh.new()
    rows = []
    for i in range(nx + 1):
        u = i / nx
        x = (u - 0.5) * width
        taper = R.smoothstep(0.0, 0.12, u) * R.smoothstep(0.0, 0.12, 1 - u)
        taper = 0.32 + 0.68 * taper
        reach = 0.75 + 0.5 * (0.5 + 0.5 * noise.noise(Vector((x * 0.55, seed, 0))))    # how far the lip juts
        sag = 0.12 * noise.noise(Vector((x * 0.9, seed + 3, 0)))
        ring = []
        for k, (py, pz) in enumerate(prof):
            front = max(0.0, -py)                       # 0 at the back, ~1.2 at the lip
            y = py * (taper * reach if py < 0 else 1.0) if py < 0 else py
            z = pz * (0.55 + 0.45 * taper) - sag * front
            n = Vector((x * 1.3, py * 2.0, pz * 2.0 + seed))
            y += 0.06 * noise.noise(n)
            z += 0.05 * noise.noise(n + Vector((7, 7, 7)))
            ring.append(bm.verts.new((x, y, z)))
        rows.append(ring)
    m = len(prof)
    for i in range(nx):
        for k in range(m):
            kk = (k + 1) % m
            bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][kk], rows[i][kk]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    R.decimate(obj, 0.7)
    _recalc_normals(obj)
    me = obj.data
    me.materials.clear()
    me.materials.append(P.material_vc("cover"))
    me.materials.append(P.material_vc("ice_blue"))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        under = poly.normal.z < -0.25 and poly.center.y < 0.1
        poly.material_index = 1 if under else 0
        k = 0.8 + 0.2 * max(0.0, poly.normal.dot(L))
        if under:
            k *= 0.7            # shaded underside
        k = max(0.4, min(1.0, k + 0.05 * noise.noise(poly.center * 3)))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)
    return obj


def build():
    P.reset_scene()
    pieces = [icicle_row("ice_icicles", 1.3, 9, 0.9, 11),
              icicle_row("ice_icicles_small", 0.6, 5, 0.45, 12),
              frozen_seep("ice_seep", 5),
              cornice("crest_cornice", 7)]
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
