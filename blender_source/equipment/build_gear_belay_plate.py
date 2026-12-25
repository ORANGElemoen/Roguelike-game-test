"""Belay Plate gear base for Summit Tally v0.3: a tube-style belay plate with a
bight of red rope through one slot, clipped to a locking carabiner, resting on
a warm sandstone ledge. Rendered in the cloud, then painted over in Forge.

    python3.11 build_gear_belay_plate.py OUT.png   (pip bpy 4.2)
"""
import math, sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = next((a for a in args if a.endswith(".png")), "belay_plate.png")


def mat(name, color, metallic=0.0, rough=0.5, noise=None, bump=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    if noise is None:
        b.inputs["Base Color"].default_value = (*color, 1)
    else:
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = noise[0]; n.inputs["Detail"].default_value = 10
        r = nt.nodes.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].color = (*color, 1); r.color_ramp.elements[1].color = (*noise[1], 1)
        nt.links.new(n.outputs["Fac"], r.inputs["Fac"]); nt.links.new(r.outputs["Color"], b.inputs["Base Color"])
    if bump:
        n2 = nt.nodes.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = 60
        bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
        nt.links.new(n2.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def curve(name, pts, radius, m, closed=False):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"
    sp = cu.splines.new("BEZIER"); sp.bezier_points.add(len(pts) - 1)
    for bp, p in zip(sp.bezier_points, pts):
        bp.co = p; bp.handle_left_type = bp.handle_right_type = "AUTO"
    sp.use_cyclic_u = closed
    cu.bevel_depth = radius; cu.bevel_resolution = 6; cu.resolution_u = 32
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o)
    o.data.materials.append(m); return o


bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
alu = mat("anodised", (0.78, 0.22, 0.06), metallic=0.8, rough=0.35, noise=(30, (0.45, 0.12, 0.04)), bump=0.15)
steel = mat("steel", (0.62, 0.62, 0.6), metallic=0.95, rough=0.28, noise=(40, (0.35, 0.33, 0.3)))
gold = mat("sleeve", (0.85, 0.65, 0.25), metallic=0.9, rough=0.35)
rope = mat("rope", (0.62, 0.07, 0.05), rough=0.9, noise=(90, (0.85, 0.55, 0.25)), bump=0.5)
rock = mat("rock", (0.42, 0.22, 0.13), rough=0.95, noise=(1.2, (0.30, 0.15, 0.11)), bump=0.3)

# Plate body: a tapered block with two slots.
bpy.ops.mesh.primitive_cube_add(size=1)
body = bpy.context.object; body.scale = (0.62, 0.3, 0.5)
bpy.ops.object.transform_apply(scale=True)
for v in body.data.vertices:
    if v.co.z < 0:
        v.co.x *= 0.78; v.co.y *= 0.85
for x in (-0.14, 0.14):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, 0, 0)); s = bpy.context.object
    s.scale = (0.1, 0.17, 1.0); s.hide_render = True; s.hide_viewport = True
    bo = body.modifiers.new("slot", "BOOLEAN"); bo.object = s; bo.operation = "DIFFERENCE"
bev = body.modifiers.new("bev", "BEVEL"); bev.width = 0.03; bev.segments = 4
body.data.materials.append(alu)
# Keeper wire loop out of the top.
curve("keeper", [(-0.18, 0.02, 0.24), (-0.25, 0.05, 0.55), (0, 0.06, 0.72), (0.25, 0.05, 0.55), (0.18, 0.02, 0.24)], 0.018, steel)
# Locking carabiner below: a D shape through the rope bight.
d = [(-0.05, 0, -0.55), (-0.32, 0, -0.75), (-0.36, 0, -1.25), (-0.15, 0, -1.55), (0.15, 0, -1.55), (0.33, 0, -1.2), (0.22, 0, -0.7)]
cara = curve("carabiner", d, 0.045, steel, closed=True)
bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=0.28, location=(0.3, 0, -1.0), rotation=(0, math.radians(-12), 0))
bpy.context.object.data.materials.append(gold)
# Rope: comes in from the left, down through the left slot, round the carabiner spine, back up the right slot and off.
r = curve("rope", [(-1.9, 0.6, 0.35), (-0.9, 0.3, 0.55), (-0.14, 0, 0.45), (-0.14, 0, -0.3), (-0.3, 0, -0.75),
                   (-0.1, -0.05, -0.95), (0.14, 0, -0.6), (0.14, 0, 0.3), (0.2, 0, 0.6), (0.9, 0.5, 0.75), (1.8, 1.2, 0.6)], 0.07, rope)

grp = [o for o in bpy.context.collection.objects if not o.hide_render]
root = bpy.data.objects.new("root", None); bpy.context.collection.objects.link(root)
for o in grp:
    o.parent = root
root.rotation_euler = (math.radians(-80), 0, math.radians(-20)); root.location = (0, 0.2, -0.12)

# Ledge.
bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, -0.42))
pl = bpy.context.object; pl.data.materials.append(rock)
bpy.ops.object.modifier_add(type="SUBSURF"); pl.modifiers[-1].levels = 5; pl.modifiers[-1].subdivision_type = "SIMPLE"
tex = bpy.data.textures.new("rockdisp", "CLOUDS"); tex.noise_scale = 0.8
dm = pl.modifiers.new("disp", "DISPLACE"); dm.texture = tex; dm.strength = 0.18

world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.3, 0.2, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.25
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); bpy.context.collection.objects.link(sun)
sun.data.energy = 3.2; sun.data.color = (1.0, 0.82, 0.6); sun.data.angle = math.radians(6)
sun.rotation_euler = (math.radians(45), math.radians(-35), math.radians(-30))
fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "AREA")); bpy.context.collection.objects.link(fill)
fill.data.energy = 250; fill.data.color = (0.6, 0.45, 0.8); fill.data.size = 4; fill.location = (3, -2, 2)
fill.rotation_euler = (math.radians(60), 0, math.radians(55))

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam)
cam.data.lens = 50; sc.camera = cam
cam.location = (0.4, -3.6, 2.6)
tgt = Vector((0.0, -0.2, -0.25))
cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = 64; sc.cycles.device = "CPU"
sc.render.resolution_x = 1216; sc.render.resolution_y = 832
sc.view_settings.view_transform = "Standard"
sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
