"""Helpers for the second-pass (art upgrade) rock and scenery meshes.

The look: stylised low-poly rock, faceted by decimating a finely displaced
mesh, with sandstone strata, shelves and cracks, and colour baked into a
"Col" colour attribute (darker undersides and cracks, light and dark
bands). Faces that point up get the "cover" material (moss, or snow up the
mountain), which Godot recolours per act. Not a standalone script.
"""
import math

import bpy
import bmesh  # noqa: E402  (bmesh needs bpy loaded first)
from mathutils import Vector, noise

import palette as P


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def fbm(p, octaves=3):
    total, amp, freq = 0.0, 1.0, 1.0
    for _ in range(octaves):
        total += noise.noise(p * freq) * amp
        amp *= 0.5
        freq *= 2.1
    return total


def _hash(i, seed):
    v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
    return v - math.floor(v)


def _band_coord(z, x, seed, band):
    # Warp the height so bands vary in thickness, and tilt them gently.
    wob = 0.22 * noise.noise(Vector((x * 0.3, seed, 0.0))) + 0.04 * x
    zz = z + 0.35 * math.sin(z * 0.9 + seed) + 0.15 * math.sin(z * 2.3 + seed * 2.0)
    return zz / band + wob + seed * 0.13


def strata_offset(z, x, seed, band=0.62, lip=0.16):
    """How far the rock juts out at height z: a shelf lip at the top of some
    sandstone bands, so the face reads as layered and gives holds."""
    t = _band_coord(z, x, seed, band)
    b = math.floor(t)
    s = t - b
    r = _hash(b, seed)
    k = lip * (0.35 + 1.1 * r) if r > 0.4 else lip * 0.18
    # Each band bulges a little in its middle, then steps back.
    bulge = 0.35 * lip * math.sin(s * math.pi) * (0.5 + _hash(b + 31, seed))
    return k * smoothstep(0.6, 0.93, s) - k * 0.4 * smoothstep(0.93, 1.0, s) + bulge


def band_index(z, x, seed, band=0.62):
    return int(math.floor(_band_coord(z, x, seed, band)))


def cracks(x, z, seed, xs, width=0.07):
    """Vertical cracks at the given x positions, wobbling with height."""
    d = 0.0
    for i, cx in enumerate(xs):
        wx = cx + 0.12 * noise.noise(Vector((z * 0.5, seed + i, 1.0)))
        d = max(d, math.exp(-((x - wx) / width) ** 2))
    return d


def relief_wall(name, width, height, front_y, back_y, seed, res=0.11, crack_xs=(), amp=0.22,
                band=0.62, lip=0.16, top_jag=0.28, crack_depth=0.22, crack_width=0.07):
    """A wall slab: a displaced heightfield front (towards -Y) closed at the back.

    The front sits around y = front_y; the back is flat at y = back_y. The
    top edge is jagged, the sides are ragged. Origin at the bottom centre.
    """
    nx = max(4, int(width / res))
    nz = max(4, int(height / res))
    bm = bmesh.new()
    grid = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx
            v = j / nz
            x = (u - 0.5) * width
            z = v * height
            if j == nz:
                z += top_jag * (fbm(Vector((x * 0.6, seed, 3.0)), 2))
            p = Vector((x * 0.45, z * 0.45, seed))
            off = amp * fbm(p, 3) + strata_offset(z, x, seed, band, lip) - crack_depth * cracks(x, z, seed, crack_xs, crack_width)
            # Ease the relief out at the very bottom and sides so pieces sit
            # and butt together.
            edge = smoothstep(0.0, 0.08, u) * smoothstep(0.0, 0.08, 1.0 - u)
            off *= 0.55 + 0.45 * edge
            y = front_y - off
            if i in (0, nx):
                x += 0.10 * noise.noise(Vector((z * 0.8, seed, 7.0)))
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    front = []
    for j in range(nz):
        for i in range(nx):
            front.append(bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])))
    # Boundary loop (bottom, right, top, left) pushed back to the flat back.
    loop = [grid[0][i] for i in range(nx + 1)] + [grid[j][nx] for j in range(1, nz + 1)] + \
           [grid[nz][i] for i in range(nx - 1, -1, -1)] + [grid[j][0] for j in range(nz - 1, 0, -1)]
    back = [bm.verts.new((v.co.x, back_y, v.co.z)) for v in loop]
    n = len(loop)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((loop[k2], loop[k], back[k], back[k2]))
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=[
        bm.edges.get((back[k], back[(k + 1) % n])) for k in range(n)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = P.mesh_object(name, bm)
    return obj


def rock_lump(name, size, seed, subdiv=3, amp=0.28, flat_bottom=True, strata=0.0):
    """A boulder: an icosphere squashed to size and pushed with noise."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=0.5)
    for v in bm.verts:
        d = v.co.normalized()
        p = d * 1.4 + Vector((seed, seed * 0.7, seed * 1.3))
        r = 0.5 * (1.0 + amp * fbm(p, 3))
        if strata:
            r *= 1.0 + strata * (0.5 - abs(((v.co.z + 0.5) * 3.0 + seed) % 1.0 - 0.5))
        v.co = Vector((d.x * r * size[0] * 2, d.y * r * size[1] * 2, d.z * r * size[2] * 2))
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= zmin
        if flat_bottom and v.co.z < size[2] * 0.12:
            v.co.z = max(0.0, v.co.z - size[2] * 0.06) * 0.3
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return P.mesh_object(name, bm)


def decimate(obj, ratio):
    """Collapse-decimate (triangulated): the irregular facets of the style."""
    bpy.context.view_layer.objects.active = obj
    tri = obj.modifiers.new("tri", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=tri.name)
    m = obj.modifiers.new("decimate", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = ratio
    m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=m.name)
    P.shade_flat(obj)
    return obj


def bake_rock(obj, rock_mat, cover_mat=None, seed=0.0, cover_dot=0.62, band=0.62, light=(0.35, -0.55, 0.75),
              dark_bands=True, cover_min_z=-1e9):
    """Colours the faces: strata bands, dark undersides and hollows, light
    tops, a little noise. Faces that point up (normal.z > cover_dot) get the
    cover material. Colour goes into the "Col" face-corner attribute."""
    obj.data.materials.clear()
    obj.data.materials.append(P.material_vc(rock_mat))
    if cover_mat:
        obj.data.materials.append(P.material_vc(cover_mat))
    me = obj.data
    if "Col" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["Col"])
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    L = Vector(light).normalized()
    cx = sum((v.co.x for v in me.vertices), 0.0) / max(1, len(me.vertices))
    for poly in me.polygons:
        n = poly.normal
        c = poly.center
        patch = noise.noise(c * 0.9 + Vector((seed * 3.0, 0, 5.0)))
        if cover_mat and n.z > cover_dot and c.z > cover_min_z and patch > -0.15:
            poly.material_index = 1
            k = 0.86 + 0.14 * noise.noise(c * 2.3 + Vector((seed, 0, 0)))
            rgb = (k, k, k)
        else:
            poly.material_index = 0
            k = 0.82
            if dark_bands:
                b = band_index(c.z, c.x - cx, seed, band)
                k = 0.66 + 0.34 * _hash(b + 7, seed)
            k *= 0.80 + 0.22 * max(0.0, n.dot(L))
            if n.z < -0.35:
                k *= 0.62  # undersides of shelves
            k += 0.06 * noise.noise(c * 3.1 + Vector((0, seed, 0)))
            k = max(0.35, min(1.0, k))
            # Warmer in the light, a touch cooler in shade.
            rgb = (k, k * (0.97 + 0.03 * k), k * (0.92 + 0.08 * k))
        for li in poly.loop_indices:
            col.data[li].color = (rgb[0], rgb[1], rgb[2], 1.0)
    return obj
