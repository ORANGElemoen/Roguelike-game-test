"""Builds the lore kit (Blender model plan, 22 Dec 2026) and exports one .glb
per piece for Godot. These are the story's places, built from the lore bible
(documentation/LORE.md); none of them needs Forge art.

Pieces (origin at the bottom centre, 1 unit = 1 m, front faces -Y):
  summit_register  the summit register: a tin box painted red once, chained
                   to an iron stake, on a small cairn of flat stones.
                   About 0.8 m across and 0.85 m to the top of the stake.
                   Stands on the shoulder beside where Jeff tops out on the
                   final climb (SceneryStage._summit_register).
  sent_down_inn    the Sent-Down Inn: a stone ground floor, a half-timbered
                   upper storey, a slate roof, a chimney, warm lit windows,
                   a porch over the door and the hanging sign with a chalk
                   tally. About 9.4 x 6 m, 9.3 m to the chimney top. Shown at
                   base camp on the route map (MountainView), scaled down.
  apex_tent        one of the Apex expedition's tents: a teal dome with a
                   white band, crossing poles, a vestibule with its door and
                   short guy lines. 2.3 x 2.6 m, 1.3 m tall. Stands on the
                   shoulder above Act III climbs (SceneryStage._apex_camp).

Run (desktop Blender):  blender --background --python build_lore_kit.py
Run (bpy module):       python build_lore_kit.py
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
sys.path.insert(0, HERE)
import palette as P  # noqa: E402
from build_camp_kit import cyl, finish, tube  # noqa: E402

BLEND_PATH = os.path.join(HERE, "lore_kit.blend")
EXPORT_DIR = os.path.join(ROOT, "godot_project", "assets", "props")


# -- helpers -------------------------------------------------------------------

def box(bm, sx, sy, sz, x=0.0, y=0.0, z0=0.0, rot_x=0.0, rot_y=0.0, rot_z=0.0, cuts=0):
    """A box sx * sy * sz whose bottom centre is at (x, y, z0) (before turning
    round its own centre). Returns its faces. cuts > 0 splits it into a grid
    (for per-face colour variation: stones, planks)."""
    m = (Matrix.Translation((x, y, z0 + sz / 2))
         @ Matrix.Rotation(rot_z, 4, "Z") @ Matrix.Rotation(rot_y, 4, "Y") @ Matrix.Rotation(rot_x, 4, "X")
         @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    verts = set(res["verts"])
    if cuts:
        edges = {e for v in verts for e in v.link_edges}
        sub = bmesh.ops.subdivide_edges(bm, edges=list(edges), cuts=cuts, use_grid_fill=True)
        verts = {v for v in verts if v.is_valid}
        verts |= {v for v in sub["geom"] if isinstance(v, bmesh.types.BMVert) and v.is_valid}
    return {f for v in verts for f in v.link_faces}


def ring(bm, major, minor, m, segs=8, tube_segs=4):
    """A torus (chain link, eye) in its local XZ plane, placed by matrix m."""
    loops = []
    for i in range(segs):
        a = i / segs * math.tau
        loop = []
        for j in range(tube_segs):
            b = j / tube_segs * math.tau
            r = major + minor * math.cos(b)
            loop.append(bm.verts.new(m @ Vector((r * math.cos(a), minor * math.sin(b), r * math.sin(a)))))
        loops.append(loop)
    faces = set()
    for i in range(segs):
        n = (i + 1) % segs
        for j in range(tube_segs):
            k = (j + 1) % tube_segs
            faces.add(bm.faces.new((loops[i][j], loops[i][k], loops[n][k], loops[n][j])))
    return faces


class Builder:
    """Collects faces per material slot, then makes one object with baked
    shading (like the camp kit). shade(poly, slot) may darken faces."""

    def __init__(self, mats):
        self.bm = bmesh.new()
        self.mats = mats
        self.slot_of = {}

    def add(self, slot, faces):
        for f in faces:
            self.slot_of[f] = slot
        return faces

    def tri(self, slot, *pts):
        vs = [self.bm.verts.new(p) for p in pts]
        f = self.bm.faces.new(vs)
        self.slot_of[f] = slot
        return f

    def build(self, name, shade=None):
        bm = self.bm
        bm.faces.ensure_lookup_table()
        order = {f: i for i, f in enumerate(bm.faces)}
        values = [0] * len(bm.faces)
        for f, s in self.slot_of.items():
            if f.is_valid:
                values[order[f]] = s
        mats = self.mats
        return finish(name, bm, mats, lambda poly: values[poly.index],
                      shade=(lambda p: shade(p, values[p.index])) if shade else None)


# -- the summit register -------------------------------------------------------

def summit_register(name, seed=7):
    rng = random.Random(seed)
    b = Builder(["cairn_stone", "tin_red", "tin_rust", "iron", "register_label"])
    # The cairn: four flat stones, each a squat faceted disc, stacked a
    # little off centre. The bottom stone sinks 4 cm into the ground.
    z = -0.04
    for i, (r, h) in enumerate([(0.40, 0.12), (0.34, 0.1), (0.29, 0.09), (0.24, 0.07)]):
        faces = cyl(b.bm, r, r * 0.9, h, z, segs=7, x=rng.uniform(-0.03, 0.03), y=rng.uniform(-0.03, 0.03))
        # Turn each stone a little so the facets don't line up.
        verts = {v for f in faces for v in f.verts}
        bmesh.ops.rotate(b.bm, verts=list(verts), cent=(0, 0, z), matrix=Matrix.Rotation(rng.uniform(0, 1.0), 3, "Z"))
        b.add(0, faces)
        z += h * 0.92
    top = z  # about 0.31 m
    # The iron stake rising out of the back of the cairn, with an eye on top.
    stake_x, stake_y = 0.13, 0.12
    b.add(3, tube(b.bm, (stake_x, stake_y, 0.05), (stake_x, stake_y, 0.80), 0.016, segs=6))
    b.add(3, ring(b.bm, 0.032, 0.008, Matrix.Translation((stake_x, stake_y, 0.83)), segs=10))
    # The tin box: body, a slightly wider lid, worn rust along the bottom edge,
    # hinges at the back, a hasp at the front and a little paper label.
    bx, by = -0.05, -0.04
    bw, bd, bh = 0.34, 0.22, 0.16
    yaw = math.radians(-12)
    b.add(1, box(b.bm, bw, bd, bh, bx, by, top, rot_z=yaw))
    b.add(2, box(b.bm, bw + 0.006, bd + 0.006, 0.025, bx, by, top, rot_z=yaw))        # rust band at the base
    b.add(1, box(b.bm, bw + 0.02, bd + 0.02, 0.035, bx, by, top + bh, rot_z=yaw))     # lid
    fwd = Matrix.Rotation(yaw, 3, "Z") @ Vector((0, -1, 0))
    side = Matrix.Rotation(yaw, 3, "Z") @ Vector((1, 0, 0))
    centre = Vector((bx, by, 0))
    front = centre + fwd * (bd / 2 + 0.008)
    b.add(3, box(b.bm, 0.03, 0.012, 0.06, front.x, front.y, top + bh - 0.035, rot_z=yaw))       # hasp
    lab = centre + fwd * (bd / 2 + 0.003)
    b.add(4, box(b.bm, 0.15, 0.006, 0.065, lab.x - side.x * 0.06, lab.y - side.y * 0.06, top + 0.05, rot_z=yaw))  # label
    back = centre - fwd * (bd / 2 + 0.008)
    for s in (-0.1, 0.1):
        p = back + side * s
        b.add(3, box(b.bm, 0.04, 0.014, 0.03, p.x, p.y, top + bh - 0.012, rot_z=yaw))     # hinges
    # A handle on the right end, and the chain from it to the stake.
    hand = centre + side * (bw / 2 + 0.012)
    b.add(3, ring(b.bm, 0.022, 0.005, Matrix.Translation((hand.x, hand.y, top + bh * 0.62))
                  @ Matrix.Rotation(yaw + math.pi / 2, 4, "Z"), segs=8))
    a = Vector((hand.x + side.x * 0.02, hand.y + side.y * 0.02, top + bh * 0.62))
    c = Vector((stake_x - 0.02, stake_y, 0.55))
    links = 7
    for i in range(links):
        t0, t1 = i / links, (i + 1) / links
        p0 = a.lerp(c, t0)
        p1 = a.lerp(c, t1)
        # A little sag in the middle of the chain.
        p0.z -= 0.06 * math.sin(math.pi * t0)
        p1.z -= 0.06 * math.sin(math.pi * t1)
        mid = (p0 + p1) / 2
        d = (p1 - p0).normalized()
        rot = d.to_track_quat("X", "Z").to_matrix().to_4x4()
        twist = Matrix.Rotation(math.pi / 2 if i % 2 else 0.0, 4, "X")
        m = Matrix.Translation(mid) @ rot @ twist @ Matrix.Diagonal((1.0, 1.0, 0.55, 1.0))
        b.add(3, ring(b.bm, (p1 - p0).length * 0.55, 0.0045, m, segs=8, tube_segs=4))

    def shade(poly, slot):
        if slot == 0:   # lichen-dark undersides, lighter tops
            return 0.65 + 0.35 * max(0.0, poly.normal.z) * rng.uniform(0.85, 1.0)
        if slot == 1:   # faded paint: a few patches
            return rng.choice((1.0, 1.0, 0.85, 0.72))
        return 1.0
    return b.build(name, shade)


# -- the Sent-Down Inn ---------------------------------------------------------

def sent_down_inn(name, seed=11):
    rng = random.Random(seed)
    S_STONE, S_PLASTER, S_TIMBER, S_ROOF, S_DOOR, S_GLOW, S_SIGN, S_CHALK, S_IRON = range(9)
    b = Builder(["inn_stone", "inn_plaster", "inn_timber", "inn_roof", "inn_door", "window_glow",
                 "sign_board", "chalk", "iron"])
    W, D = 8.0, 5.0          # ground floor footprint (x, y)
    H1, H2 = 3.0, 2.3        # ground floor and upper storey heights
    RISE = 2.8               # roof rise above the eaves
    over = 0.15              # the upper storey jetties out a little
    # A plinth sunk 0.3 m so the inn never shows a gap on uneven ground.
    b.add(S_STONE, box(b.bm, W + 0.3, D + 0.3, 0.45, z0=-0.3, cuts=2))
    # Stone ground floor (grid of faces for block-to-block shading).
    b.add(S_STONE, box(b.bm, W, D, H1, z0=0.0, cuts=5))
    # Half-timbered upper storey.
    W2, D2 = W + over * 2, D + over * 2
    b.add(S_PLASTER, box(b.bm, W2, D2, H2, z0=H1))
    b.add(S_TIMBER, box(b.bm, W2 + 0.08, D2 + 0.08, 0.22, z0=H1 - 0.05))               # floor beam
    b.add(S_TIMBER, box(b.bm, W2 + 0.08, D2 + 0.08, 0.18, z0=H1 + H2 - 0.18))          # wall plate
    for i in range(7):
        x = -W2 / 2 + 0.1 + i * (W2 - 0.2) / 6
        for y in (-D2 / 2 - 0.03, D2 / 2 + 0.03):
            b.add(S_TIMBER, box(b.bm, 0.2, 0.08, H2, x, y, H1))                         # posts, front and back
    for i in range(4):
        y = -D2 / 2 + 0.1 + i * (D2 - 0.2) / 3
        for x in (-W2 / 2 - 0.03, W2 / 2 + 0.03):
            b.add(S_TIMBER, box(b.bm, 0.08, 0.2, H2, x, y, H1))                         # posts, ends
    # Diagonal braces on the front, between the outer posts.
    for sx in (-1, 1):
        x = sx * (W2 / 2 - 0.1 - (W2 - 0.2) / 12)
        b.add(S_TIMBER, box(b.bm, 0.16, 0.07, H2 * 1.12, x, -D2 / 2 - 0.05, H1 - 0.12,
                            rot_y=sx * math.atan((W2 - 0.2) / 6 / H2)))
    # Gable ends (plaster triangles up to the ridge), front and back faces both ways.
    ridge_z = H1 + H2 + RISE
    for x in (-W2 / 2, W2 / 2):
        p0, p1, p2 = (x, -D2 / 2, H1 + H2), (x, D2 / 2, H1 + H2), (x, 0.0, ridge_z - 0.05)
        b.tri(S_PLASTER, p0, p1, p2)
        b.tri(S_PLASTER, p2, p1, p0)
        b.add(S_TIMBER, box(b.bm, 0.09, 0.16, RISE * 0.92, x + math.copysign(0.05, x), 0.0, H1 + H2))  # king post
    # Slate roof: two thick slabs meeting at a ridge beam, eaves overhanging.
    eave = 0.55
    half = D2 / 2 + eave
    ang = math.atan(RISE / (D2 / 2))
    length = half / math.cos(ang)
    z_eave = H1 + H2 - eave * math.tan(ang)
    for sy in (-1, 1):
        cy = sy * half / 2
        cz = (z_eave + ridge_z) / 2 + 0.12
        b.add(S_ROOF, box(b.bm, W2 + 0.9, length + 0.1, 0.22, 0.0, cy, cz - 0.11, rot_x=-sy * ang, cuts=3))
    b.add(S_TIMBER, box(b.bm, W2 + 1.0, 0.3, 0.26, 0.0, 0.0, ridge_z + 0.05))           # ridge
    # Chimney at the right end, poking through the back slope.
    cx, cyy = W / 2 - 1.3, 0.9
    b.add(S_STONE, box(b.bm, 0.95, 0.95, ridge_z + 1.3 - H1, cx, cyy, H1, cuts=3))
    b.add(S_STONE, box(b.bm, 1.12, 1.12, 0.18, cx, cyy, ridge_z + 1.3))
    for dx in (-0.2, 0.2):
        b.add(S_ROOF, cyl(b.bm, 0.12, 0.11, 0.35, ridge_z + 1.48, segs=6, x=cx + dx, y=cyy))  # pots
    # Front: the door in the middle under a little porch, lit windows either side.
    fy = -D / 2
    b.add(S_STONE, box(b.bm, 2.0, 0.6, 0.18, 0.0, fy - 0.3, -0.05))                       # doorstep
    b.add(S_TIMBER, box(b.bm, 1.5, 0.1, 2.5, 0.0, fy - 0.03, 0.0))                        # door frame
    b.add(S_DOOR, box(b.bm, 1.15, 0.12, 2.25, 0.0, fy - 0.05, 0.0))                       # door
    b.add(S_GLOW, box(b.bm, 0.5, 0.13, 0.35, 0.0, fy - 0.06, 1.65))                        # door light
    for sx in (-1, 1):
        b.add(S_TIMBER, box(b.bm, 0.14, 0.14, 2.75, sx * 0.95, fy - 1.05, 0.0))           # porch posts
    b.add(S_ROOF, box(b.bm, 2.5, 1.45, 0.14, 0.0, fy - 0.62, 2.82, rot_x=math.radians(14)))  # porch roof
    for x in (-3.0, -1.75, 1.75, 3.0):
        b.add(S_TIMBER, box(b.bm, 1.05, 0.12, 1.3, x, fy - 0.03, 0.95))                   # window frame
        b.add(S_GLOW, box(b.bm, 0.85, 0.14, 1.1, x, fy - 0.04, 1.05))                      # warm glass
        b.add(S_TIMBER, box(b.bm, 0.07, 0.16, 1.1, x, fy - 0.05, 1.05))                    # glazing bar
        b.add(S_STONE, box(b.bm, 1.2, 0.3, 0.1, x, fy - 0.1, 0.85))                        # sill
    for x in (-2.6, 0.0, 2.6):
        b.add(S_TIMBER, box(b.bm, 0.95, 0.12, 1.0, x, -D2 / 2 - 0.05, H1 + 0.55))         # upper windows
        b.add(S_GLOW if x != 0.0 else S_DOOR, box(b.bm, 0.75, 0.14, 0.8, x, -D2 / 2 - 0.06, H1 + 0.65))
    # A lit window on each end so the inn reads from the side too.
    for x in (-W / 2, W / 2):
        b.add(S_TIMBER, box(b.bm, 0.12, 1.05, 1.3, x + math.copysign(0.03, x), -0.6, 0.95))
        b.add(S_GLOW, box(b.bm, 0.14, 0.85, 1.1, x + math.copysign(0.04, x), -0.6, 1.05))
    # The hanging sign on an iron bracket, left of the door: a dark board
    # with a chalk tally (four strokes and the stroke across them).
    sx0, sz = -2.4, -0.2   # clear of the porch roof and below the jettied floor beam
    b.add(S_IRON, tube(b.bm, (sx0, fy, 3.05 + sz), (sx0, fy - 1.25, 3.05 + sz), 0.035, segs=5))
    b.add(S_IRON, tube(b.bm, (sx0, fy, 2.55 + sz), (sx0, fy - 0.8, 3.05 + sz), 0.025, segs=5))
    sign_y = fy - 0.95
    for dx in (-0.12, 0.12):
        b.add(S_IRON, tube(b.bm, (sx0 + dx * 2.6, sign_y, 3.05 + sz), (sx0 + dx * 2.6, sign_y, 2.85 + sz), 0.012, segs=4))
    b.add(S_SIGN, box(b.bm, 0.95, 0.08, 0.7, sx0, sign_y, 2.15 + sz))
    b.add(S_TIMBER, box(b.bm, 1.03, 0.1, 0.78, sx0, sign_y + 0.012, 2.11 + sz))                # frame
    # Chalk on both faces of the board.
    for face_y in (sign_y - 0.045, sign_y + 0.045):
        for i in range(4):
            b.add(S_CHALK, box(b.bm, 0.045, 0.012, 0.42, sx0 - 0.22 + i * 0.13, face_y, 2.29 + sz,
                               rot_y=rng.uniform(-0.08, 0.08)))
        b.add(S_CHALK, box(b.bm, 0.62, 0.014, 0.045, sx0 - 0.03, face_y, 2.48 + sz, rot_y=math.radians(-28)))
    # A bench by the door (the doorstep where the sent-down wake up).
    bxx = 1.55
    b.add(S_TIMBER, box(b.bm, 1.6, 0.42, 0.08, bxx, fy - 0.45, 0.42))
    for dx in (-0.65, 0.65):
        b.add(S_TIMBER, box(b.bm, 0.1, 0.36, 0.42, bxx + dx, fy - 0.45, 0.0))

    def shade(poly, slot):
        if slot == S_STONE:   # stone blocks: each face its own shade, darker low down
            return rng.uniform(0.72, 1.0) * (0.85 + 0.15 * min(1.0, poly.center.z / 2.0))
        if slot == S_ROOF:
            return rng.uniform(0.8, 1.0)
        if slot == S_PLASTER:
            return 0.9 + 0.1 * min(1.0, (poly.center.z - H1) / H2)
        return 1.0
    return b.build(name, shade)


# -- the Apex tent ------------------------------------------------------------

def apex_tent(name, seed=5):
    rng = random.Random(seed)
    S_FLY, S_BAND, S_POLE, S_DOOR, S_FLOOR = range(5)
    b = Builder(["apex_teal", "apex_white", "apex_dark", "tent_dark", "tent_dark"])
    RX, RY, RZ = 1.15, 1.05, 1.3
    # The dome: the top half of a sphere, squashed to the tent's size.
    res = bmesh.ops.create_uvsphere(b.bm, u_segments=14, v_segments=10, radius=1.0)
    verts = res["verts"]
    low = [v for v in verts if v.co.z < -1e-4]
    bmesh.ops.delete(b.bm, geom=low, context="VERTS")
    dome = [v for v in b.bm.verts]
    for v in dome:
        v.co = Vector((v.co.x * RX, v.co.y * RY, v.co.z * RZ))
    rim = [e for e in b.bm.edges if e.is_boundary]
    fill = bmesh.ops.edgeloop_fill(b.bm, edges=rim)
    for f in fill["faces"]:
        b.slot_of[f] = S_FLOOR
    for f in b.bm.faces:
        if f not in b.slot_of:
            z = f.calc_center_median().z
            b.slot_of[f] = S_BAND if 0.42 < z < 0.62 else S_FLY
    # The vestibule over the door, sloping from the dome down to the ground.
    top = (0.0, -RY * 0.72, RZ * 0.68)
    gl, gr = (-0.7, -RY * 0.62, 0.0), (0.7, -RY * 0.62, 0.0)
    fl, fr = (-0.3, -1.55, 0.0), (0.3, -1.55, 0.0)
    b.tri(S_FLY, gl, fl, top)
    b.tri(S_FLY, fr, gr, top)
    b.tri(S_DOOR, fl, fr, top)
    b.tri(S_FLOOR, gl, gr, fr)
    b.tri(S_FLOOR, gl, fr, fl)
    # Two poles crossing over the top, and one over the vestibule.
    for k in range(2):
        a0 = math.radians(45 + 90 * k)
        pts = []
        for i in range(13):
            t = i / 12 * math.pi
            px, py = math.cos(t) * math.cos(a0), math.cos(t) * math.sin(a0)
            pts.append(Vector((px * RX * 1.02, py * RY * 1.02, math.sin(t) * RZ * 1.02)))
        for p0, p1 in zip(pts, pts[1:]):
            b.add(S_POLE, tube(b.bm, p0, p1, 0.016, segs=5))
    b.add(S_POLE, tube(b.bm, gl, top, 0.014, segs=5))
    b.add(S_POLE, tube(b.bm, gr, top, 0.014, segs=5))
    # Short guy lines out to pegs from the band (kept close in, so the whole
    # tent fits on a small patch of shoulder).
    for k in range(4):
        a = math.radians(45 + 90 * k) + rng.uniform(-0.1, 0.1)
        start = Vector((math.cos(a) * RX * 0.86, math.sin(a) * RY * 0.86, 0.6))
        peg = Vector((math.cos(a) * (RX + 0.25), math.sin(a) * (RY + 0.25), 0.0))
        b.add(S_POLE, tube(b.bm, start, peg, 0.006, segs=4))
        b.add(S_POLE, cyl(b.bm, 0.014, 0.014, 0.08, -0.02, segs=4, x=peg.x, y=peg.y))
    return b.build(name, shade=lambda p, slot: (0.72 + 0.28 * min(1.0, p.center.z / 0.8)) if slot == S_FLY else 1.0)


def build():
    P.reset_scene()
    pieces = [summit_register("summit_register"), sent_down_inn("sent_down_inn"), apex_tent("apex_tent")]
    for i, o in enumerate(pieces):
        o.location.x = i * 12.0
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    for o in pieces:
        saved = o.location.copy()
        o.location = (0, 0, 0)
        P.export_glb(os.path.join(EXPORT_DIR, o.name + ".glb"), [o])
        o.location = saved
        print(f"{o.name}: {P.triangle_count([o])} triangles, size {tuple(round(d, 2) for d in o.dimensions)}")
    print(f"saved {BLEND_PATH}")


if __name__ == "__main__":
    build()
