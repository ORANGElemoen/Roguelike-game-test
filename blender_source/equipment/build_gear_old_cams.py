"""Builds and renders the "Old Cams" gear icon sample (Summit Tally v0.3 style test).

Run with Blender's Python module or Blender itself:
    python3.11 build_gear_old_cams.py OUT.png          (pip package bpy 4.2)
    blender -b -P build_gear_old_cams.py -- OUT.png

Same rules as the style guide: one object set, three-quarter view from slightly
above, plain parchment background, one key light from the top left.
"""
import math
import sys

import bpy
from mathutils import Vector

OUT = sys.argv[-1] if sys.argv[-1].endswith(".png") else "old_cams_render.png"


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color, metallic=0.0, rough=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    return m


def lobe(radius, thickness, angle, offset, material, parent):
    # A cam lobe: a flat, curved wedge made from a cylinder slice.
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=thickness)
    o = bpy.context.object
    o.scale = (1.0, 0.62, 1.0)
    o.rotation_euler = (math.radians(90), 0, angle)
    o.location = parent + offset
    o.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return o


def cam(origin, size, colour, sling_colour, alu, steel):
    parts = []
    # Axle.
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.05 * size, depth=0.9 * size, location=origin, rotation=(0, math.radians(90), 0))
    a = bpy.context.object
    a.data.materials.append(steel)
    parts.append(a)
    lob = mat("lobe_%s" % str(colour), colour, metallic=0.75, rough=0.35)
    for i, x in enumerate([-0.33, -0.11, 0.11, 0.33]):
        ang = math.radians(25 if i % 2 == 0 else -25)
        parts.append(lobe(0.34 * size, 0.09 * size, ang, Vector((x * size, 0.0, 0.0)), lob, origin))
    # Stem down to the sling.
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.035 * size, depth=1.3 * size, location=origin + Vector((0, 0, -0.7 * size)))
    s = bpy.context.object
    s.data.materials.append(steel)
    parts.append(s)
    # Trigger bar.
    bpy.ops.mesh.primitive_cube_add(size=1, location=origin + Vector((0, 0, -0.55 * size)))
    t = bpy.context.object
    t.scale = (0.5 * size, 0.06 * size, 0.05 * size)
    t.data.materials.append(alu)
    parts.append(t)
    # Sling.
    bpy.ops.mesh.primitive_torus_add(major_radius=0.22 * size, minor_radius=0.045 * size, location=origin + Vector((0, 0, -1.55 * size)))
    sl = bpy.context.object
    sl.scale = (0.7, 1.0, 2.4)
    sl.rotation_euler = (math.radians(90), 0, 0)
    sl.data.materials.append(mat("sling_%s" % str(sling_colour), sling_colour, rough=0.8))
    bpy.ops.object.shade_smooth()
    parts.append(sl)
    return parts


def main():
    clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.device = "CPU"
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    # Parchment world and floor.
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.94, 0.86, 0.70, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -2.6))
    floor = bpy.context.object
    floor.data.materials.append(mat("parchment", (0.93, 0.84, 0.66), rough=0.9))
    alu = mat("aluminium", (0.78, 0.78, 0.8), metallic=0.9, rough=0.4)
    steel = mat("steel", (0.55, 0.55, 0.58), metallic=1.0, rough=0.3)
    # Three cams, small to large, leaning on one another (Camalot-like colours: red, gold, blue).
    sets = [((-1.0, 0.25, -1.2), 0.75, (0.72, 0.16, 0.12), (0.55, 0.12, 0.10)),
            ((0.05, -0.05, -0.85), 1.0, (0.85, 0.62, 0.15), (0.75, 0.55, 0.20)),
            ((1.2, 0.3, -0.6), 1.2, (0.17, 0.35, 0.62), (0.60, 0.15, 0.12))]
    for i, (o, size, col, sling) in enumerate(sets):
        parts = cam(Vector(o), size, col, sling, alu, steel)
        # Group under an empty, then lay the cam down on the table.
        bpy.ops.object.empty_add(location=Vector(o))
        holder = bpy.context.object
        for p in parts:
            p.parent = holder
            p.matrix_parent_inverse = holder.matrix_world.inverted()
        holder.rotation_euler = (math.radians(90), 0, math.radians(-20 + i * 18))
        holder.location = Vector((o[0] * 1.1, o[1] * 2.0 - 0.6 + i * 0.5, -2.6 + 0.32 * size))
    # Key light from the top left, soft fill from the right.
    bpy.ops.object.light_add(type="AREA", location=(-5, 4, 6))
    key = bpy.context.object
    key.data.energy = 900
    key.data.size = 4
    key.data.color = (1.0, 0.93, 0.82)
    key.rotation_euler = (math.radians(40), math.radians(-35), 0)
    bpy.ops.object.light_add(type="AREA", location=(5, -2, 3))
    fill = bpy.context.object
    fill.data.energy = 220
    fill.data.size = 6
    fill.data.color = (0.75, 0.85, 1.0)
    fill.rotation_euler = (math.radians(60), math.radians(40), 0)
    # Camera: three-quarter from slightly above.
    bpy.ops.object.camera_add(location=(3.2, -4.6, 4.2))
    camo = bpy.context.object
    camo.data.lens = 68
    direction = Vector((0.55, 0.35, -2.35)) - camo.location
    camo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = camo
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
    print("rendered", OUT)


main()
