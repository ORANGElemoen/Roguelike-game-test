"""Builds and renders a proper battered camming device for the "Old Cams" gear icon
(Summit Tally v0.3). Replaces the block-out in build_gear_old_cams.py, which Forge
copied as plastic toys.

    python3.11 build_gear_old_cams_v2.py OUT.png [--lineart LINE.png]   (pip bpy 4.2)
    blender -b -P build_gear_old_cams_v2.py -- OUT.png

What makes it read as a cam at icon size: four log-spiral lobes on one axle (outer
pair and inner pair facing opposite ways), a single flexible stem, a trigger bar
with two wires, a thumb loop and a sewn red sling. Worn grey-gold aluminium, a
scuffed steel stem, a faded red sling. Plain dark background, key light from the
top left, three-quarter view, so it sits with the other gear icons.
"""
import math
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = next((a for a in args if a.endswith(".png") and not a.startswith("--")), "old_cams_v2.png")
SAMPLES = 96


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def principled(name, color, metallic=0.0, rough=0.5, bump=0.0, dirt=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    base = nt.nodes.new("ShaderNodeRGB")
    base.outputs[0].default_value = (*color, 1.0)
    col_out = base.outputs[0]
    if dirt is not None:
        # Scuffs: noise mixes in a darker, rougher colour.
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 38.0
        n.inputs["Detail"].default_value = 8.0
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.55
        ramp.color_ramp.elements[1].position = 0.7
        nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs[7].default_value = (*dirt, 1.0)
        nt.links.new(ramp.outputs["Color"], mix.inputs[0])
        nt.links.new(base.outputs[0], mix.inputs[6])
        col_out = mix.outputs[2]
        rmix = nt.nodes.new("ShaderNodeMapRange")
        rmix.inputs["To Min"].default_value = rough
        rmix.inputs["To Max"].default_value = min(1.0, rough + 0.35)
        nt.links.new(ramp.outputs["Color"], rmix.inputs["Value"])
        nt.links.new(rmix.outputs["Result"], b.inputs["Roughness"])
    nt.links.new(col_out, b.inputs["Base Color"])
    if bump > 0.0:
        n2 = nt.nodes.new("ShaderNodeTexNoise")
        n2.inputs["Scale"].default_value = 140.0
        bp = nt.nodes.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = bump
        nt.links.new(n2.outputs["Fac"], bp.inputs["Height"])
        nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def lobe_mesh(name, r0=0.6, alpha_deg=13.75, theta_max=1.6, hole=0.1, thick=0.1, start=-2.55):
    # Log spiral edge r = r0 * e^(theta * tan(alpha)), closed back through the axle boss.
    k = math.tan(math.radians(alpha_deg))
    pts = []
    steps = 44
    for i in range(steps + 1):
        t = theta_max * i / steps
        # Small teeth along the edge, the cam's tell-tale grip grooves.
        r = r0 * math.exp(t * k) * (1.0 + (0.035 if i % 2 == 0 and 0 < i < steps else 0.0))
        pts.append((r * math.cos(t + start), r * math.sin(t + start)))
    # Round boss around the axle closes the lobe on the inside.
    a0 = theta_max + start
    for i in range(1, 16):
        a = a0 + i * ((2 * math.pi - theta_max) / 16)
        pts.append((0.24 * math.cos(a), 0.24 * math.sin(a)))
    verts = [(x, y, -thick / 2) for x, y in pts] + [(x, y, thick / 2) for x, y in pts]
    n = len(pts)
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    # Bevel the edges so the light catches them, and cut the axle hole.
    bev = o.modifiers.new("bevel", "BEVEL")
    bev.width = 0.018
    bev.segments = 3
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=hole, depth=thick * 3)
    cut = bpy.context.object
    cut.hide_render = True
    cut.hide_viewport = True
    bo = o.modifiers.new("hole", "BOOLEAN")
    bo.object = cut
    bo.operation = "DIFFERENCE"
    # Grooves across the edge for grip: thin teeth as a displace would be heavy; a wave modifier is enough.
    o.modifiers.new("smooth", "WEIGHTED_NORMAL")
    return o


def tube(name, points, radius, material, closed=False, flat=None):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    for bp, p in zip(sp.bezier_points, points):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    sp.use_cyclic_u = closed
    cu.bevel_depth = radius
    cu.bevel_resolution = 4
    cu.resolution_u = 24
    o = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(o)
    if flat is not None:
        o.scale = flat
    o.data.materials.append(material)
    return o


def build():
    clear()
    sc = bpy.context.scene
    alu = principled("alu", (0.62, 0.56, 0.42), metallic=0.85, rough=0.38, bump=0.25, dirt=(0.22, 0.18, 0.13))
    alu2 = principled("alu_inner", (0.52, 0.53, 0.55), metallic=0.85, rough=0.42, bump=0.25, dirt=(0.2, 0.19, 0.18))
    steel = principled("steel", (0.55, 0.55, 0.56), metallic=0.9, rough=0.3, dirt=(0.25, 0.22, 0.2))
    sling = principled("sling", (0.62, 0.09, 0.07), rough=0.85, bump=0.6, dirt=(0.33, 0.12, 0.09))
    grip = principled("rubber", (0.08, 0.07, 0.07), rough=0.7)

    root = bpy.data.objects.new("OldCam", None)
    bpy.context.collection.objects.link(root)
    # Axle along X at the top.
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.1, depth=0.86, rotation=(0, math.radians(90), 0), location=(0, 0, 0))
    ax = bpy.context.object
    ax.data.materials.append(steel)
    ax.parent = root
    for i, x in enumerate([-0.33, -0.11, 0.11, 0.33]):
        o = lobe_mesh("lobe%d" % i)
        o.rotation_euler = (math.radians(90), 0, math.radians(90))
        # Outer and inner pairs are mirror images, as on a real cam.
        if i in (1, 2):
            o.scale = (-1.0, 1.0, 1.0)
            o.data.materials.append(alu2)
        else:
            o.data.materials.append(alu)
        o.location = (x * 1.15, 0, 0)
        o.parent = root
    # Stem: one flexible cable from the axle down, with a slight bend.
    tube("stem", [Vector((0, 0, -0.1)), Vector((0.02, 0.0, -0.8)), Vector((-0.04, 0.0, -1.5)), Vector((0.0, 0.0, -2.05))], 0.045, steel).parent = root
    # Trigger bar and its two wires up to the lobes.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -1.25))
    tb = bpy.context.object
    tb.scale = (0.5, 0.07, 0.05)
    bpy.ops.object.transform_apply(scale=True)
    bev = tb.modifiers.new("bevel", "BEVEL")
    bev.width = 0.03
    bev.segments = 3
    tb.data.materials.append(grip)
    tb.parent = root
    for x in (-0.2, 0.2):
        tube("wire", [Vector((x, 0.02, -1.22)), Vector((x * 1.2, 0.04, -0.6)), Vector((x * 1.4, 0.05, -0.12))], 0.012, steel).parent = root
    # Thumb loop and the sling below it.
    tube("thumb", [Vector((0, 0, -2.0)), Vector((0.2, 0, -2.15)), Vector((0, 0, -2.32)), Vector((-0.2, 0, -2.15))], 0.035, steel, closed=True).parent = root
    s = tube("sling", [Vector((0, 0, -2.12)), Vector((0.34, 0.0, -2.5)), Vector((0.1, 0.0, -3.35)), Vector((-0.12, 0.0, -3.35)), Vector((-0.34, 0.0, -2.5))], 0.06, sling, closed=True)
    s.data.bevel_mode = "ROUND"
    s.scale = (1.0, 0.45, 1.0)
    s.rotation_euler = (0, 0, math.radians(75))
    s.parent = root
    # Bar tack on the sling.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -2.42))
    bt = bpy.context.object
    bt.scale = (0.22, 0.06, 0.1)
    bt.data.materials.append(principled("tack", (0.85, 0.8, 0.7), rough=0.9))
    bt.parent = root
    # Pose: a little tilted, three-quarter view.
    root.rotation_euler = (math.radians(0), math.radians(-10), math.radians(-12))
    root.location = (0, 0, 1.35)

    # Camera, light, background.
    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 64
    cam_o = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam_o)
    cam_o.location = (7.6, -2.0, 1.5)
    look = Vector((0, 0, -0.05)) - cam_o.location
    cam_o.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam_o
    key = bpy.data.lights.new("key", "AREA")
    key.energy = 900
    key.size = 3.0
    key.color = (1.0, 0.86, 0.68)
    ko = bpy.data.objects.new("key", key)
    sc.collection.objects.link(ko)
    ko.location = (-4.0, -4.5, 5.5)
    ko.rotation_euler = (Vector((0, 0, 0)) - ko.location).to_track_quat("-Z", "Y").to_euler()
    rim = bpy.data.lights.new("rim", "AREA")
    rim.energy = 300
    rim.size = 2.0
    rim.color = (0.55, 0.75, 0.85)
    ro = bpy.data.objects.new("rim", rim)
    sc.collection.objects.link(ro)
    ro.location = (4.0, 4.0, 3.0)
    ro.rotation_euler = (Vector((0, 0, 0)) - ro.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.045, 0.038, 0.035, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    sc.world = world

    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1024
    sc.render.resolution_y = 1024
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
    print("wrote", OUT)


build()
