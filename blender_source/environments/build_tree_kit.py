"""Builds the tree kit (Blender jobs from the effects pass, 22 Dec 2026,
job 4) and exports one .glb per piece for Godot. These sit with the trees the
game grows in code (FoliageKit); they are scenery only.

Pieces (origin at the bottom centre, 1 unit = 1 m):
  broadleaf_a, broadleaf_b   hand-modelled broadleaf trees, ~4.4 m and ~3.6 m:
                             a forked trunk with limbs and a canopy of faceted
                             leaf clumps (Act I)
  shrub_a, shrub_b           leafy shrubs, ~0.9 m and ~0.7 m
  shrub_dead                 a bare, wind-stripped shrub for the snowy acts
  pine_a_cards, pine_b_cards the existing pines (same shape as pine_a / pine_b
                             from build_scenery_kit.py) plus alpha-masked
                             needle cards hanging off every tier, so the
                             silhouette is feathery instead of cone-hard.
                             The map still uses the plain pine_a / pine_b.

The needle card texture is drawn by this script (blender_source/environments/
textures/pine_needles.png) and exported inside the .glb with alpha mode MASK.

Run (desktop Blender):  blender --background --python build_tree_kit.py
Run (bpy module):       python build_tree_kit.py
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
import build_scenery_kit as S  # noqa: E402  (pine, join, _flat_vc)

BLEND_PATH = os.path.join(HERE, "tree_kit.blend")
TEXTURE_PATH = os.path.join(HERE, "textures", "pine_needles.png")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "environments", "scenery")

P.PALETTE.setdefault("leaf", (0.085, 0.20, 0.04))
P.PALETTE.setdefault("leaf_light", (0.20, 0.36, 0.08))
P.PALETTE.setdefault("twig_grey", (0.30, 0.26, 0.22))


# -- helpers -------------------------------------------------------------------

def tube(bm, a, b, ra, rb, sides=6):
    """A tapered tube from a to b (radius ra at a, rb at b), open at the ends."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    m = Matrix.Translation((a + b) / 2) @ rot
    res = bmesh.ops.create_cone(bm, cap_ends=False, segments=sides, radius1=ra, radius2=rb, depth=d.length, matrix=m)
    return res["verts"]


def blob(bm, centre, radii, seed, subdiv=2, amp=0.28):
    """A faceted leaf clump: an icosphere squashed to radii and pushed with noise."""
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    for v in res["verts"]:
        d = v.co.normalized()
        p = d * 1.3 + Vector((seed, seed * 0.6, seed * 1.4))
        r = 1.0 + amp * R.fbm(p, 2)
        v.co = Vector((d.x * radii[0] * r, d.y * radii[1] * r, d.z * radii[2] * r)) + Vector(centre)
    return res["verts"]


def paint(obj, trunk_count, height, shade_floor=0.55):
    """Materials (bark, leaf, leaf_light) and baked 'Col' shading, trunk faces first."""
    me = obj.data
    me.materials.clear()
    for m in ("bark", "leaf", "leaf_light"):
        me.materials.append(P.material_vc(m))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        c = poly.center
        if poly.index < trunk_count:
            poly.material_index = 0
            k = 0.8 + 0.2 * max(0.0, poly.normal.dot(L))
        else:
            up = poly.normal.z
            poly.material_index = 2 if (up > 0.25 and noise.noise(c * 1.7) > -0.15) else 1
            k = shade_floor + (1 - shade_floor) * min(1.0, max(0.0, c.z / height)) * 0.6 + 0.3 * max(0.0, poly.normal.dot(L))
            k += 0.06 * noise.noise(c * 3.1)
        k = max(0.3, min(1.0, k))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)


# -- broadleaf trees -------------------------------------------------------------

def broadleaf(name, height, seed):
    rng = random.Random(seed)
    s = height / 4.4
    wood = bmesh.new()
    leaves = bmesh.new()
    fork_z = height * rng.uniform(0.30, 0.36)
    # Trunk: three segments with a little lean, tapering toward the fork.
    pts = [Vector((0, 0, -0.05))]
    lean = Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 0)) * s
    for k in range(1, 4):
        t = k / 3
        pts.append(Vector((lean.x * t * t, lean.y * t * t, fork_z * t)) + Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), 0)))
    radii = [0.17 * s, 0.14 * s, 0.115 * s, 0.1 * s]
    # A flared root at the base.
    tube(wood, pts[0] + Vector((0, 0, 0)), pts[1], radii[0] * 1.35, radii[1], 7)
    for k in range(1, 3):
        tube(wood, pts[k], pts[k + 1], radii[k], radii[k + 1], 7)
    fork = pts[3]
    limbs = rng.choice((3, 3, 4))
    base_angle = rng.uniform(0, math.tau)
    ends = []
    for k in range(limbs):
        a = base_angle + k * math.tau / limbs + rng.uniform(-0.3, 0.3)
        out = rng.uniform(0.5, 0.95) * s
        up = rng.uniform(0.9, 1.5) * s
        mid = fork + Vector((math.cos(a) * out * 0.5, math.sin(a) * out * 0.5, up * 0.45))
        end = fork + Vector((math.cos(a) * out, math.sin(a) * out, up))
        tube(wood, fork, mid, 0.1 * s, 0.075 * s, 5)
        tube(wood, mid, end, 0.075 * s, 0.04 * s, 5)
        ends.append(end)
    # A leader straight up from the fork.
    top = fork + Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 1.4 * s))
    tube(wood, fork, top, 0.085 * s, 0.035 * s, 5)
    ends.append(top)
    # Canopy: a clump at every limb end, a few filling the middle and a cap.
    for i, e in enumerate(ends):
        r = rng.uniform(0.85, 1.25) * s
        blob(leaves, e + Vector((0, 0, 0.35 * s)), (r, r * rng.uniform(0.9, 1.1), r * 0.78), seed + i * 3.1)
    for i in range(3):
        a = rng.uniform(0, math.tau)
        c = fork + Vector((math.cos(a) * 0.5 * s, math.sin(a) * 0.5 * s, rng.uniform(1.0, 1.6) * s))
        r = rng.uniform(0.7, 1.0) * s
        blob(leaves, c, (r, r, r * 0.8), seed + 20 + i)
    cap = top + Vector((0, 0, 0.55 * s))
    blob(leaves, cap, (0.8 * s, 0.8 * s, 0.65 * s), seed + 40)
    bmesh.ops.recalc_face_normals(wood, faces=wood.faces[:])
    bmesh.ops.recalc_face_normals(leaves, faces=leaves.faces[:])
    trunk_count = len(wood.faces)
    wood.faces.ensure_lookup_table()
    # Merge both into one mesh, trunk faces first.
    mesh = bpy.data.meshes.new(name)
    wood.to_mesh(mesh)
    wood.free()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    tmp = bpy.data.meshes.new(name + "_leaves")
    leaves.to_mesh(tmp)
    leaves.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    P.link(obj)
    paint(obj, trunk_count, height + 1.0)
    return obj


# -- shrubs -----------------------------------------------------------------------

def shrub(name, size, seed, clumps=6):
    rng = random.Random(seed)
    bm = bmesh.new()
    for i in range(clumps):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(0.0, 0.45) * size
        r = rng.uniform(0.28, 0.45) * size
        blob(bm, (math.cos(a) * d, math.sin(a) * d, r * 0.55 + rng.uniform(0.0, 0.18) * size), (r, r, r * 0.75), seed + i * 2.3, subdiv=2, amp=0.3)
    # Flatten the bottom so it sits on the ground, with the lowest ring a touch below it.
    for v in bm.verts:
        if v.co.z < 0.04:
            v.co.z = 0.0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    me = obj.data
    me.materials.clear()
    for m in ("leaf", "leaf_light"):
        me.materials.append(P.material_vc(m))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector((0.35, -0.55, 0.75)).normalized()
    for poly in me.polygons:
        c = poly.center
        poly.material_index = 1 if (poly.normal.z > 0.3 and noise.noise(c * 2.0) > -0.2) else 0
        k = 0.55 + 0.45 * min(1.0, c.z / size) * 0.7 + 0.3 * max(0.0, poly.normal.dot(L)) + 0.06 * noise.noise(c * 3.0)
        k = max(0.3, min(1.0, k))
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)
    return obj


def shrub_dead(name, size, seed):
    """Bare twigs: a handful of forking sprigs with no leaves, for the snowy acts."""
    rng = random.Random(seed)
    bm = bmesh.new()

    def sprig(start, direction, length, radius, depth):
        end = start + direction * length
        tube(bm, start, end, radius, radius * 0.6, 4)
        if depth == 0:
            return
        for k in range(2):
            d = (direction + Vector((rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7), rng.uniform(0.0, 0.4)))).normalized()
            sprig(end, d, length * rng.uniform(0.55, 0.75), radius * 0.62, depth - 1)

    for i in range(6):
        a = i / 6 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1.0)).normalized()
        sprig(Vector((rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), -0.02)), d, size * 0.42, 0.016, 2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    me = obj.data
    me.materials.clear()
    me.materials.append(P.material_vc("twig_grey"))
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        k = 0.7 + 0.3 * min(1.0, poly.center.z / size)
        for li in poly.loop_indices:
            col.data[li].color = (k, k, k, 1.0)
    P.shade_flat(obj)
    return obj


# -- pines with needle cards --------------------------------------------------------

def make_needle_texture(size=128, seed=3):
    """A needle spray on a transparent background, saved as a PNG next to the script."""
    import numpy as np
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), dtype=np.float32)

    def line(p0, p1, width, colour):
        n = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1])) * 3) + 2
        for t in np.linspace(0.0, 1.0, n):
            x = p0[0] + (p1[0] - p0[0]) * t
            y = p0[1] + (p1[1] - p0[1]) * t
            x0, x1 = int(max(0, x - width)), int(min(size, x + width + 1))
            y0, y1 = int(max(0, y - width)), int(min(size, y + width + 1))
            img[y0:y1, x0:x1] = colour

    stem = (0.28, 0.2, 0.08, 1.0)
    cx = size / 2
    line((cx, 2), (cx, size - 4), 1.2, stem)
    steps = 22
    for i in range(steps):
        t = i / steps
        y = 8 + t * (size - 22)
        length = (size * 0.46) * (1.0 - 0.8 * t) * float(rng.uniform(0.85, 1.1))
        for side in (-1, 1):
            ang = math.radians(float(rng.uniform(38, 62)))
            tip = (cx + side * math.sin(ang) * length, y + math.cos(ang) * length * 0.55)
            g = float(rng.uniform(0.0, 1.0))
            colour = (0.07 + 0.10 * g, 0.26 + 0.20 * g, 0.06 + 0.05 * g, 1.0)
            line((cx, y), tip, 1.7, colour)
    # Straight needles at the tip.
    line((cx, size - 10), (cx - 6, size - 2), 1.0, (0.1, 0.3, 0.08, 1.0))
    line((cx, size - 10), (cx + 6, size - 2), 1.0, (0.1, 0.3, 0.08, 1.0))
    os.makedirs(os.path.dirname(TEXTURE_PATH), exist_ok=True)
    image = bpy.data.images.new("pine_needles", size, size, alpha=True)
    image.pixels = img.flatten().tolist()
    image.filepath_raw = TEXTURE_PATH
    image.file_format = "PNG"
    image.save()
    return image


def card_material(image):
    mat = bpy.data.materials.new("mat_pine_cards")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Closest"
    uvnode = nt.nodes.new("ShaderNodeUVMap")      # explicit, or the exporter writes texCoord -1
    uvnode.uv_map = "UVMap"
    nt.links.new(uvnode.outputs["UV"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.9
    # Alpha-masked and two-sided (the exporter reads these).
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.5
    mat.use_backface_culling = False
    return mat


def needle_cards(name, height, seed, mat):
    """Cards hanging off each tier of a pine built like S.pine(height)."""
    rng = random.Random(seed + 100)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    tiers = 5 if height > 4 else 4
    trunk_h = height * 0.16
    z = trunk_h
    for t in range(tiers):
        f = t / tiers
        r = height * (0.27 - 0.2 * f)
        h = (height - trunk_h) / tiers * 1.75
        count = max(11, int(24 - 3 * t))
        for k in range(count):
            a = k / count * math.tau + rng.uniform(-0.2, 0.2)
            rr = r * rng.uniform(0.88, 1.0)
            zz = z + h * rng.uniform(0.0, 0.12)
            base = Vector((math.cos(a) * rr, math.sin(a) * rr, zz))
            out = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-math.sin(a), math.cos(a), 0))
            length = height * rng.uniform(0.12, 0.17) * (1.0 - 0.3 * f)
            width = length * rng.uniform(1.0, 1.25)
            tilt = rng.uniform(0.25, 0.65)     # how far the card droops from horizontal
            tip_dir = (out * math.cos(tilt) + Vector((0, 0, -1)) * math.sin(tilt)).normalized()
            tip = base + tip_dir * length
            # Texture stem runs bottom (v 0, at the hem) to top (v 1, the tip of the spray).
            corners = [base - side * width / 2, base + side * width / 2, tip + side * width * 0.4, tip - side * width * 0.4]
            uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
            verts = [bm.verts.new(c) for c in corners]
            face = bm.faces.new(verts)
            for loop, u in zip(face.loops, uvs):
                loop[uv].uv = u
        z += (height - trunk_h) / tiers * 0.82
    mesh = bpy.data.meshes.new(name + "_cards")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name + "_cards", mesh)
    P.link(obj)
    mesh.materials.append(mat)
    # The pines carry a baked "Col" layer that Godot multiplies in; without one on the cards
    # the joined mesh would have them black.
    col = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for li in range(len(mesh.loops)):
        col.data[li].color = (0.9, 0.9, 0.9, 1.0)
    return obj


def pine_with_cards(name, height, seed, mat):
    base = S.pine(name + "_base", height, seed)
    cards = needle_cards(name, height, seed, mat)
    o = S.join(name, [base, cards])
    return o


def patch_alpha_mask(path, material_name, cutoff=0.5):
    """Blender 5.3's glTF exporter writes this material as BLEND; Godot needs a
    cut-out (MASK) so the cards sort and cast shadows properly."""
    import json
    import struct
    data = open(path, "rb").read()
    jlen = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + jlen])
    for m in doc["materials"]:
        if m["name"] == material_name:
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = cutoff
            m["doubleSided"] = True
    blob = json.dumps(doc, separators=(",", ":")).encode()
    blob += b" " * ((4 - len(blob) % 4) % 4)
    rest = data[20 + jlen:]
    total = 12 + 8 + len(blob) + len(rest)
    out = data[:8] + struct.pack("<I", total) + struct.pack("<I", len(blob)) + data[16:20] + blob + rest
    open(path, "wb").write(out)


def build():
    P.reset_scene()
    image = make_needle_texture()
    mat = card_material(image)
    pieces = [broadleaf("broadleaf_a", 4.4, 5.0), broadleaf("broadleaf_b", 3.6, 9.0),
              shrub("shrub_a", 0.9, 3.0, 6), shrub("shrub_b", 0.7, 8.0, 5), shrub_dead("shrub_dead", 0.8, 2.0),
              pine_with_cards("pine_a_cards", 4.6, 1, mat), pine_with_cards("pine_b_cards", 3.3, 2, mat)]
    for i, o in enumerate(pieces):
        o.location.x = i * 5.0
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    for o in pieces:
        saved = o.location.copy()
        o.location = (0, 0, 0)
        path = os.path.join(EXPORT_DIR, o.name + ".glb")
        P.export_glb(path, [o])
        if o.name.endswith("_cards"):
            patch_alpha_mask(path, "mat_pine_cards")
        o.location = saved
        print(f"{o.name}: {P.triangle_count([o])} triangles")
    print(f"saved {BLEND_PATH}")


if __name__ == "__main__":
    build()
