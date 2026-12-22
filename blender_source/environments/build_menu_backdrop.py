"""Builds and renders the main menu's painted backdrop (art upgrade, 21 Dec 2026).

The same scene the code-drawn menu showed, as a lit 3D render: a golden-hour
sky with a low sun on the right, hazy far ranges, a big faceted peak with a
snow cap and a summit flag, a pine forest band, and a sandstone crag in the
right foreground with the climber on it. Title and buttons sit over the
darker left third.

It renders four layers with transparent film so the menu can move them a
little against each other (parallax): sky, massif (with the far ranges),
forest, crag (with the climber). Each is written to
godot_project/assets/ui/menu/<layer>.webp (or .png without Pillow).

Run (desktop Blender):  blender --background --python build_menu_backdrop.py
Run (bpy module):       python build_menu_backdrop.py [--quick]

--only=crag (comma list) re-renders just those layers.

--quick renders one small combined preview to /tmp/menu_quick.png for
layout work. The climber model comes from build_climber_placeholder.py's
.glb, so rebuild that first.
"""
import math
import os
import random
import sys

import bpy
import bmesh  # noqa: E402
from mathutils import Vector, noise, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402
import rock_tools as R  # noqa: E402

OUT_DIR = os.path.join(ROOT, "godot_project", "assets", "ui", "menu")
CLIMBER_GLB = os.path.join(ROOT, "godot_project", "assets", "characters", "climber_placeholder.glb")
QUICK = "--quick" in sys.argv
# --only=crag,forest re-renders just those layers (the others stay as they are).
ONLY = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")), None)

# Direction towards the sun (upper right of the frame, low).
SUN_DIR = Vector((0.43, 0.86, 0.27)).normalized()
HAZE = (1.0, 0.62, 0.38)
LAYERS = ["sky", "massif", "forest", "crag"]


def srgb(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1.0,)


# ---- Materials -------------------------------------------------------------------------

def hazed_material(name, base, haze_dist, haze_max=1.0, roughness=0.9, snow=None, snow_from=0.0,
                   use_vc=False):
    """Principled surface that fades into the warm haze with distance (aerial
    perspective) and, optionally, turns to snow on high, flat-ish faces."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    out = nodes["Material Output"]
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = roughness
    col_out = None
    rgb = nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = base
    col_out = rgb.outputs[0]
    if use_vc:
        vc = nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mul = nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        links.new(col_out, mul.inputs[6])
        links.new(vc.outputs["Color"], mul.inputs[7])
        col_out = mul.outputs[2]
    if snow is not None:
        geo = nodes.new("ShaderNodeNewGeometry")
        sep = nodes.new("ShaderNodeSeparateXYZ")
        links.new(geo.outputs["Position"], sep.inputs[0])
        sepn = nodes.new("ShaderNodeSeparateXYZ")
        links.new(geo.outputs["True Normal"], sepn.inputs[0])
        # Snow where high and not too steep, with a noisy line.
        tex = nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = 0.004
        links.new(geo.outputs["Position"], tex.inputs["Vector"])
        h = nodes.new("ShaderNodeMath")
        h.operation = "MULTIPLY_ADD"
        links.new(tex.outputs["Fac"], h.inputs[0])
        h.inputs[1].default_value = 140.0
        links.new(sep.outputs["Z"], h.inputs[2])
        hm = nodes.new("ShaderNodeMapRange")
        links.new(h.outputs[0], hm.inputs["Value"])
        hm.inputs["From Min"].default_value = snow_from + 70
        hm.inputs["From Max"].default_value = snow_from + 100
        sm = nodes.new("ShaderNodeMapRange")
        links.new(sepn.outputs["Z"], sm.inputs["Value"])
        sm.inputs["From Min"].default_value = 0.25
        sm.inputs["From Max"].default_value = 0.45
        both = nodes.new("ShaderNodeMath")
        both.operation = "MULTIPLY"
        links.new(hm.outputs["Result"], both.inputs[0])
        links.new(sm.outputs["Result"], both.inputs[1])
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        links.new(both.outputs[0], mix.inputs["Factor"])
        links.new(col_out, mix.inputs[6])
        mix.inputs[7].default_value = snow
        col_out = mix.outputs[2]
    links.new(col_out, bsdf.inputs["Base Color"])
    # Aerial perspective: mix toward an emission of the haze colour.
    cam = nodes.new("ShaderNodeCameraData")
    fade = nodes.new("ShaderNodeMath")
    fade.operation = "DIVIDE"
    links.new(cam.outputs["View Distance"], fade.inputs[0])
    fade.inputs[1].default_value = haze_dist
    expn = nodes.new("ShaderNodeMath")
    expn.operation = "EXPONENT"
    neg = nodes.new("ShaderNodeMath")
    neg.operation = "MULTIPLY"
    links.new(fade.outputs[0], neg.inputs[0])
    neg.inputs[1].default_value = -1.0
    links.new(neg.outputs[0], expn.inputs[0])
    inv = nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    links.new(expn.outputs[0], inv.inputs[1])
    cap = nodes.new("ShaderNodeMath")
    cap.operation = "MULTIPLY"
    links.new(inv.outputs[0], cap.inputs[0])
    cap.inputs[1].default_value = haze_max
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = HAZE + (1.0,) if len(HAZE) == 3 else HAZE
    em.inputs["Strength"].default_value = 0.85
    mixs = nodes.new("ShaderNodeMixShader")
    links.new(cap.outputs[0], mixs.inputs["Fac"])
    links.new(bsdf.outputs[0], mixs.inputs[1])
    links.new(em.outputs[0], mixs.inputs[2])
    links.new(mixs.outputs[0], out.inputs["Surface"])
    return mat


def world_sky():
    """A painted golden-hour gradient with a sun disc and glow."""
    world = bpy.data.worlds.new("menu_sky")
    world.use_nodes = True
    nt = world.node_tree
    nodes, links = nt.nodes, nt.links
    bg = nodes["Background"]
    tc = nodes.new("ShaderNodeTexCoord")
    norm = nodes.new("ShaderNodeVectorMath")
    norm.operation = "NORMALIZE"
    links.new(tc.outputs["Generated"], norm.inputs[0])
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(norm.outputs["Vector"], sep.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    stops = [(0.0, "f3c891"), (0.04, "f6d49a"), (0.12, "eba36a"), (0.26, "b8766f"), (0.42, "6e4f6b"),
             (0.65, "2b3150"), (1.0, "1a1f36")]
    cr.elements[0].position, cr.elements[0].color = stops[0][0], srgb(stops[0][1])
    cr.elements[1].position, cr.elements[1].color = stops[-1][0], srgb(stops[-1][1])
    for pos, c in stops[1:-1]:
        e = cr.elements.new(pos)
        e.color = srgb(c)
    clamp = nodes.new("ShaderNodeMath")
    clamp.operation = "MAXIMUM"
    links.new(sep.outputs["Z"], clamp.inputs[0])
    clamp.inputs[1].default_value = 0.0
    links.new(clamp.outputs[0], ramp.inputs["Fac"])
    # Sun glow: dot(view, sun) shaped into a wide glow and a tight disc.
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    links.new(norm.outputs["Vector"], dot.inputs[0])
    dot.inputs[1].default_value = SUN_DIR
    glow = nodes.new("ShaderNodeMath")
    glow.operation = "POWER"
    mx = nodes.new("ShaderNodeMath")
    mx.operation = "MAXIMUM"
    links.new(dot.outputs["Value"], mx.inputs[0])
    mx.inputs[1].default_value = 0.0
    links.new(mx.outputs[0], glow.inputs[0])
    glow.inputs[1].default_value = 28.0
    disc = nodes.new("ShaderNodeMapRange")
    links.new(dot.outputs["Value"], disc.inputs["Value"])
    disc.inputs["From Min"].default_value = 0.99855
    disc.inputs["From Max"].default_value = 0.99880
    add = nodes.new("ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    links.new(glow.outputs[0], add.inputs[0])
    add.inputs[1].default_value = 0.9
    disc_k = nodes.new("ShaderNodeMath")
    disc_k.operation = "MULTIPLY"
    links.new(disc.outputs["Result"], disc_k.inputs[0])
    disc_k.inputs[1].default_value = 7.0
    links.new(disc_k.outputs[0], add.inputs[2])
    sunc = nodes.new("ShaderNodeMix")
    sunc.data_type = "RGBA"
    sunc.blend_type = "ADD"
    links.new(add.outputs[0], sunc.inputs["Factor"])
    links.new(ramp.outputs["Color"], sunc.inputs[6])
    sunc.inputs[7].default_value = srgb("fff0c8")
    links.new(sunc.outputs[2], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.0
    bpy.context.scene.world = world


# ---- Geometry --------------------------------------------------------------------------

def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def move_to(obj, coll):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    coll.objects.link(obj)


def peak(name, centre, radius, height, seed, segs=72, rings=36, ridges=7, decim=0.25):
    """A mountain: a cone with sharp ridges and gullies, faceted."""
    bm = bmesh.new()
    grid = []
    for j in range(rings + 1):
        v = j / rings
        row = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ridge = 1.0 - abs(math.sin(a * ridges * 0.5 + seed + v * 1.3))
            r = radius * (1.0 - v) ** 1.25 * (0.75 + 0.35 * ridge + 0.25 * R.fbm(Vector((math.cos(a) * 2, math.sin(a) * 2, v * 3 + seed)), 3))
            z = height * v + height * 0.06 * noise.noise(Vector((a * 2, v * 5, seed)))
            row.append(bm.verts.new((centre[0] + math.cos(a) * r, centre[1] + math.sin(a) * r, z)))
        grid.append(row)
    top = bm.verts.new((centre[0], centre[1], height * 1.02))
    for j in range(rings):
        for i in range(segs):
            i2 = (i + 1) % segs
            bm.faces.new((grid[j][i], grid[j][i2], grid[j + 1][i2], grid[j + 1][i]))
    for i in range(segs):
        bm.faces.new((grid[rings][i], grid[rings][(i + 1) % segs], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = P.mesh_object(name, bm)
    R.decimate(o, decim)
    return o


def ridge_line(name, dist, width, height, seed, x0=0.0):
    """A far ridgeline: a strip facing the camera at distance `dist`."""
    bm = bmesh.new()
    n = 120
    top, bot = [], []
    for i in range(n + 1):
        u = i / n
        x = x0 + (u - 0.5) * width
        h = height * (0.35 + 0.45 * max(0.0, R.fbm(Vector((u * 6, seed, 0)), 3) + 0.4) +
                      0.35 * abs(math.sin(u * 11 + seed)) ** 4)
        top.append(bm.verts.new((x, dist + 30 * noise.noise(Vector((u * 9, seed, 1))), h)))
        bot.append(bm.verts.new((x, dist, -60)))
    for i in range(n):
        bm.faces.new((bot[i], bot[i + 1], top[i + 1], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = P.mesh_object(name, bm)
    return o


def hills(name, seed):
    """The forested foothills band in front of the massif."""
    bm = bmesh.new()
    nx, ny = 70, 24
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = (i / nx - 0.5) * 1700
            y = 120 + (j / ny) * 900
            z = 14 * math.sin(x / 140 + seed) + 22 * R.fbm(Vector((x / 300, y / 300, seed)), 3) + (y - 120) * 0.05
            row.append(bm.verts.new((x, y, z - 62)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    o = P.mesh_object(name, bm)
    R.decimate(o, 0.5)
    return o


def hill_height(obj, x, y):
    """Ground height of the hills object under (x, y) by casting a ray down."""
    ok, loc, _n, _i = obj.ray_cast(Vector((x, y, 500)), Vector((0, 0, -1)))
    return loc.z if ok else -40.0


def pine_mesh():
    import importlib
    import build_scenery_kit as S  # noqa: E402  (same folder)
    importlib.reload(S)
    o = S.pine("menu_pine", 1.0, 3)
    return o


def crag(seed):
    """The sandstone crag in the right foreground: a big layered rock."""
    body = R.relief_wall("crag", 14.0, 12.0, -1.0, 6.0, seed, res=0.22, crack_xs=(-2.5, 1.8),
                         amp=0.9, band=1.6, lip=0.55, top_jag=1.4)
    # Shape it into a crag: lean the top back and taper the left side, so
    # its left edge is a steep face rising from bottom left to top right.
    for v in body.data.vertices:
        z = v.co.z
        t = z / 12.0
        v.co.y += t * 2.0
        if v.co.x < 0:
            v.co.x = v.co.x * (1.0 - 0.55 * t)
    R.decimate(body, 0.3)
    return body


# Where the climber stands: the crag's top, seen just below its skyline at
# this point on screen (share across, share down). Menu fix (22 Dec 2026):
# the climber used to hang off the crag's left edge with one straight arm up
# and a leg kicked out, which read as floating. With rigid limbs a standing
# victory pose on the crag's top, arms up in a V against the bright sky,
# reads much better.
TOP_SPOT = (0.882, 0.378)
CLIMBER_SCALE = 1.0
CLIMBER_YAW = math.radians(-28)   # turned a little to the left, toward the far summit
VICTORY_POSE = {
    # (x, y, z) in degrees, added to the model's rest rotation. Arms hang
    # down from the shoulder; a Y turn swings them out and up in the
    # frontal plane, an X turn brings the hands a little forward.
    "arm_l": (-12, -148, 0), "arm_r": (-12, 148, 0),
    "leg_l": (4, -8, 0), "leg_r": (-6, 8, 0),
    "head": (-14, 0, 0),
}


def _screen_ray(cam, u, v_down):
    scene = bpy.context.scene
    frame = [cam.matrix_world @ p for p in cam.data.view_frame(scene=scene)]
    # view_frame: top-right, bottom-right, bottom-left, top-left.
    top = frame[3].lerp(frame[0], u)
    bot = frame[2].lerp(frame[1], u)
    on_plane = bot.lerp(top, 1.0 - v_down)
    return (on_plane - cam.location).normalized()


def place_climber_on_top(cam, coll):
    """Stands the climber on the crag's top in a victory pose."""
    dg = bpy.context.view_layer.depsgraph
    ray = _screen_ray(cam, *TOP_SPOT)
    hit, loc, _n, _i, _o, _m = bpy.context.scene.ray_cast(dg, cam.location, ray)
    if not hit:
        raise RuntimeError("TOP_SPOT does not land on the crag")
    # Look around that point for the flattest bit of the top that the camera
    # can see, so the boots stand on level rock, not a steep facet.
    scene = bpy.context.scene
    best = None
    for i in range(-5, 6):
        for j in range(-5, 6):
            xy = Vector((loc.x + i * 0.2, loc.y + j * 0.2, 0.0))
            hit, p, n, _i, o, _m = scene.ray_cast(dg, xy + Vector((0, 0, 30.0)), Vector((0, 0, -1)))
            if not hit or o.name.split(".")[0] != "crag":
                continue
            to_p = p - cam.location
            seen, p2, _n2, _i2, _o2, _m2 = scene.ray_cast(dg, cam.location, to_p.normalized())
            if not seen or (p2 - p).length > 0.15:
                continue
            score = n.z - 0.05 * (xy.xy - loc.xy).length
            if best is None or score > best[0]:
                best = (score, p, n)
    if best is None:
        raise RuntimeError("no crag top under the climber")
    _score, top, normal = best
    print("climber stands at", tuple(round(c, 2) for c in top), "slope", round(normal.z, 2))
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=CLIMBER_GLB)
    new = [o for o in bpy.data.objects if o not in before]
    croot = [o for o in new if o.parent is None][0]
    for o in new:
        move_to(o, coll)
    croot.location = top - Vector((0, 0, 0.04))
    croot.rotation_euler = (0, 0, CLIMBER_YAW)
    croot.scale = (CLIMBER_SCALE,) * 3
    for o in new:
        base = o.name.split(".")[0]
        if base in VICTORY_POSE:
            o.rotation_mode = "XYZ"
            rx, ry, rz = (math.radians(a) for a in VICTORY_POSE[base])
            o.rotation_euler = (o.rotation_euler.x + rx, o.rotation_euler.y + ry, o.rotation_euler.z + rz)


def build_scene():
    P.reset_scene()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12 if QUICK else 64
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 960 if QUICK else 2048
    scene.render.resolution_y = 540 if QUICK else 1152
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    scene.cycles.max_bounces = 4
    world_sky()

    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 32
    cam_data.clip_end = 8000
    cam = bpy.data.objects.new("cam", cam_data)
    cam.location = (0, 0, 2.0)
    cam.rotation_euler = (math.radians(96.5), 0, 0)
    P.link(cam)
    scene.camera = cam

    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 4.6
    sun_data.color = srgb("ffc890")[:3]
    sun_data.angle = math.radians(2.0)
    sun = bpy.data.objects.new("sun", sun_data)
    # Painterly licence: the light comes from the right, a little in front of
    # the peaks, so their facets catch it; the visible sun disc sits in the sky
    # above the crag.
    light_dir = Vector((0.82, -0.12, 0.42)).normalized()
    sun.rotation_euler = (-light_dir).to_track_quat("-Z", "Y").to_euler()
    P.link(sun)

    cols = {k: collection(k) for k in LAYERS}

    # Far ranges and the massif.
    far_mat = hazed_material("far", srgb("7d6280"), 3600, 0.75, use_vc=False)
    for k, (d, w, h, s, x0) in enumerate(((5600, 12000, 760, 1.0, 0), (4300, 9000, 520, 2.5, -1200))):
        o = ridge_line(f"far_{k}", d, w, h, s, x0)
        o.data.materials.append(far_mat)
        move_to(o, cols["massif"])
    rock = hazed_material("massif_rock", srgb("c4824f"), 6500, 0.42, snow=srgb("fff6ea"), snow_from=560)
    for name, c, r, h, s, rid in (("summit", (520, 3400), 1300, 1180, 0.7, 7),
                                  ("shoulder_l", (-300, 2900), 820, 560, 2.1, 6),
                                  ("shoulder_r", (1500, 3100), 900, 700, 3.3, 5),
                                  ("knoll_l", (-1300, 2400), 640, 330, 4.4, 5)):
        o = peak(name, c, r, h, s, ridges=rid)
        o.data.materials.append(rock)
        move_to(o, cols["massif"])
    # Summit flag.
    pole = bpy.data.objects.new("flag_pole", bpy.data.meshes.new("flag_pole"))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=1.6, radius2=1.6, depth=60,
                          matrix=Matrix.Translation((520, 3400, 1200 + 30)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((520 + 26, 3400, 1200 + 52)) @
                          Matrix.Diagonal((50, 2, 26, 1)))
    bm.to_mesh(pole.data)
    pole.data.materials.append(hazed_material("flag", srgb("d8692c"), 5000, 0.4))
    cols["massif"].objects.link(pole)

    # Forest band.
    ground_mat = hazed_material("hills", srgb("3b3a24"), 1600, 0.5)
    # A plain under everything, so no sky shows between the hills and the massif.
    bpy.ops.mesh.primitive_plane_add(size=16000, location=(0, 6000, -70))
    plain = bpy.context.view_layer.objects.active
    plain.data.materials.append(hazed_material("plain", srgb("4a3d2b"), 3000, 0.55))
    move_to(plain, cols["forest"])
    hl = hills("hills", 1.7)
    hl.data.materials.append(ground_mat)
    move_to(hl, cols["forest"])
    pine = pine_mesh()
    pine_mat = hazed_material("pines", srgb("2f3a26"), 1600, 0.5, use_vc=True)
    pine_light = hazed_material("pines_light", srgb("53603a"), 1600, 0.5, use_vc=True)
    pine.data.materials.clear()
    pine.data.materials.append(pine_mat)
    pine.data.materials.append(pine_mat)
    pine.data.materials.append(pine_light)
    move_to(pine, cols["forest"])
    pine.hide_render = True
    rng = random.Random(4)
    count = 500 if QUICK else 1500
    bpy.context.view_layer.update()
    for i in range(count):
        y = 130 + 770 * rng.random() ** 1.6
        x = rng.uniform(-1.0, 1.0) * (y * 0.62 + 40)
        z = hill_height(hl, x, y)
        o = bpy.data.objects.new(f"pine_{i}", pine.data)
        s = rng.uniform(11, 20) * (1.0 + y / 900)
        o.location = (x, y, z - 0.5)
        o.scale = (s, s, s * rng.uniform(0.9, 1.25))
        o.rotation_euler.z = rng.uniform(0, 6.28)
        cols["forest"].objects.link(o)

    # The crag and the climber.
    crag_mat = hazed_material("crag_rock", srgb("b27448"), 600, 0.6, use_vc=True)
    moss = hazed_material("crag_moss", srgb("5d6a3a"), 600, 0.6, use_vc=True)
    cr = crag(5.5)
    R.bake_rock(cr, "sandstone", "cover", seed=5.5, cover_dot=0.7, band=1.6, light=(-0.4, -0.6, 0.6))
    cr.data.materials.clear()
    cr.data.materials.append(crag_mat)
    cr.data.materials.append(moss)
    move_to(cr, cols["crag"])
    # Where the climber hangs: a point on screen (0.77 across, 0.665 down)
    # at 15 m from the camera. The crag's face is turned to face left and a
    # little towards us, and moved so its face passes just behind that point.
    from bpy_extras.object_utils import world_to_camera_view  # noqa: F401
    bpy.context.view_layer.update()
    frame = [cam.matrix_world @ v for v in cam.data.view_frame(scene=bpy.context.scene)]
    # view_frame: top-right, bottom-right, bottom-left, top-left.
    u, v = 0.77, 1.0 - 0.665
    top = frame[3].lerp(frame[0], u)
    bot = frame[2].lerp(frame[1], u)
    on_plane = bot.lerp(top, v)
    ray = (on_plane - cam.location).normalized()
    target = cam.location + ray * 15.0
    yaw = math.radians(-62)
    cr.rotation_euler = (0, 0, yaw)
    rot = Matrix.Rotation(yaw, 4, "Z")
    anchor = Vector((-2.6, -1.0, 9.6))
    cr.location = target - (rot @ anchor)
    bpy.context.view_layer.update()
    normal = (rot @ Vector((0, -1, 0))).normalized()
    hit, loc, _n, _i, _o, _m = bpy.context.scene.ray_cast(bpy.context.view_layer.depsgraph, target + normal * 4.0, -normal)
    if hit:
        cr.location += normal * ((target - loc).dot(normal) - 0.38)
    bpy.context.view_layer.update()
    place_climber_on_top(cam, cols["crag"])
    return cols


def render_layers(cols):
    scene = bpy.context.scene
    if QUICK:
        scene.render.film_transparent = False
        scene.render.filepath = "/tmp/menu_quick.png"
        bpy.ops.render.render(write_still=True)
        return
    os.makedirs(OUT_DIR, exist_ok=True)
    for layer in LAYERS:
        if ONLY and layer not in ONLY:
            continue
        for name, c in cols.items():
            c.hide_render = name != layer
        scene.render.film_transparent = layer != "sky"
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGB" if layer == "sky" else "RGBA"
        path = os.path.join("/tmp", f"menu_{layer}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        _save_webp(path, os.path.join(OUT_DIR, f"{layer}.webp"))


def _save_webp(src, dst):
    try:
        from PIL import Image
    except ImportError:
        import shutil
        shutil.copy(src, dst.replace(".webp", ".png"))
        print("Pillow missing: kept PNG", dst)
        return
    im = Image.open(src)
    im.save(dst, "WEBP", quality=90, method=6)
    print("wrote", dst, os.path.getsize(dst) // 1024, "KB")


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    cols = build_scene()
    render_layers(cols)
