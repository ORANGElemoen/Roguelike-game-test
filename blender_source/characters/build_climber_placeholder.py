"""Builds the FIRST-PASS placeholder climber and exports it for Godot.

Not the final character: the final look waits on the main-climber concept art.
This gives the climbing scene a readable stand-in: orange jacket, teal
backpack with a rope coil, white helmet, chunky hands and boots.

Run (desktop Blender):  blender --background --python build_climber_placeholder.py
Run (bpy module):       python build_climber_placeholder.py

Writes:
  blender_source/characters/climber_placeholder.blend
  godot_project/assets/characters/climber_placeholder.glb

Conventions: 1 unit = 1 m, origin at the feet, front faces -Y in Blender
(+Z in Godot after glTF export). Arms and legs are separate meshes whose
origins sit at the shoulder and hip joints, so Godot can swing them for
simple placeholder climbing animation before a rigged model exists.
"""
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
import palette as P  # noqa: E402

BLEND_PATH = os.path.join(HERE, "climber_placeholder.blend")
GLB_PATH = os.path.join(ROOT, "godot_project", "assets", "characters", "climber_placeholder.glb")


def _active():
    return bpy.context.view_layer.objects.active


def box(name, size, loc, mat, bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    o = _active()
    o.name = name
    o.scale = size
    P.apply_transforms(o)
    if bevel > 0:
        m = o.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = 2
    P.shade_smooth(o)
    return P.assign(o, mat)


def ball(name, radius, loc, mat, scale=(1, 1, 1), segments=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=segments, ring_count=rings)
    o = _active()
    o.name = name
    o.scale = scale
    P.apply_transforms(o)
    P.shade_smooth(o)
    return P.assign(o, mat)


def tube(name, radius, depth, loc, mat, rot=(0, 0, 0), verts=12):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=loc, rotation=rot, vertices=verts)
    o = _active()
    o.name = name
    P.apply_transforms(o)
    P.shade_smooth(o)
    return P.assign(o, mat)


def join(name, parts, pivot):
    """Join parts into one mesh named `name` with its origin at `pivot`."""
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = _active()
    o.name = name
    o.data.name = name
    bpy.context.scene.cursor.location = pivot
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


def build():
    P.reset_scene()
    root = bpy.data.objects.new("climber_placeholder", None)
    root.empty_display_type = "PLAIN_AXES"
    P.link(root)

    # Torso and hips. Front is -Y.
    torso = box("torso", (0.42, 0.28, 0.52), (0, 0, 1.17), "jacket_orange", bevel=0.11)
    collar = tube("collar", 0.12, 0.08, (0, 0, 1.44), "jacket_orange", verts=14)
    zip_line = box("zip", (0.025, 0.01, 0.44), (0, -0.135, 1.17), "trousers_charcoal", bevel=0.0)
    hips = box("hips_mesh", (0.38, 0.24, 0.18), (0, 0, 0.88), "trousers_charcoal", bevel=0.05)
    harness = box("harness", (0.40, 0.26, 0.05), (0, 0, 0.94), "rope_yellow", bevel=0.015)
    body = join("body", [torso, collar, zip_line, hips, harness], (0, 0, 0.88))

    # Head: slightly oversized for readability at small screen size.
    head = ball("head_mesh", 0.13, (0, 0, 1.58), "skin", scale=(1, 0.95, 1.05))
    helmet = ball("helmet", 0.145, (0, 0.005, 1.62), "helmet_white", scale=(1.05, 1.05, 0.85))
    # Cut the lower half of the helmet sphere so the face shows.
    bpy.context.view_layer.objects.active = helmet
    bpy.ops.object.mode_set(mode="EDIT")
    import bmesh
    bm = bmesh.from_edit_mesh(helmet.data)
    # Mesh coordinates are local to the sphere's centre (z = 1.62).
    doomed = [v for v in bm.verts if v.co.z < -0.02]
    bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    bmesh.update_edit_mesh(helmet.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    goggles = box("goggles", (0.20, 0.04, 0.045), (0, -0.115, 1.61), "ice_blue", bevel=0.015)
    head_obj = join("head", [head, helmet, goggles], (0, 0, 1.46))

    # Backpack with rope coil and a bedroll on top.
    pack = box("pack_main", (0.36, 0.20, 0.52), (0, 0.24, 1.14), "pack_teal", bevel=0.06)
    pocket = box("pack_pocket", (0.26, 0.06, 0.20), (0, 0.36, 1.02), "pack_teal", bevel=0.03)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.13, minor_radius=0.035, location=(0, 0.355, 1.24),
                                     rotation=(math.radians(90), 0, 0), major_segments=20, minor_segments=8)
    rope = P.assign(_active(), "rope_yellow")
    rope.name = "rope_coil"
    P.apply_transforms(rope)
    P.shade_smooth(rope)
    bedroll = tube("bedroll", 0.07, 0.40, (0, 0.24, 1.45), "jacket_orange", rot=(0, math.radians(90), 0))
    backpack = join("backpack", [pack, pocket, rope, bedroll], (0, 0.14, 1.14))

    # Arms: origin at the shoulder. Hanging slightly outwards.
    arms = []
    for side, sx in (("l", 1), ("r", -1)):
        shoulder = (0.25 * sx, 0, 1.36)
        upper = tube(f"upper_{side}", 0.065, 0.30, (0.27 * sx, 0, 1.22), "jacket_orange",
                     rot=(0, math.radians(-8 * sx), 0))
        lower = tube(f"lower_{side}", 0.058, 0.28, (0.30 * sx, 0, 0.95), "jacket_orange",
                     rot=(0, math.radians(-8 * sx), 0))
        cuff = tube(f"cuff_{side}", 0.062, 0.04, (0.315 * sx, 0, 0.82), "trousers_charcoal")
        glove = ball(f"glove_{side}", 0.075, (0.32 * sx, 0, 0.74), "trousers_charcoal", scale=(0.9, 0.8, 1.1))
        arms.append(join(f"arm_{side}", [upper, lower, cuff, glove], shoulder))

    # Legs: origin at the hip.
    legs = []
    for side, sx in (("l", 1), ("r", -1)):
        hip = (0.10 * sx, 0, 0.82)
        thigh = tube(f"thigh_{side}", 0.085, 0.42, (0.10 * sx, 0, 0.60), "trousers_charcoal")
        shin = tube(f"shin_{side}", 0.075, 0.30, (0.10 * sx, 0, 0.28), "trousers_charcoal")
        boot = box(f"boot_{side}", (0.14, 0.26, 0.14), (0.10 * sx, -0.04, 0.07), "boot_brown", bevel=0.04)
        sole = box(f"sole_{side}", (0.15, 0.27, 0.03), (0.10 * sx, -0.04, 0.015), "rock_grey", bevel=0.01)
        legs.append(join(f"leg_{side}", [thigh, shin, boot, sole], hip))

    # Chalk bag on the harness (orange gear accent on the back).
    chalk = tube("chalk_bag", 0.06, 0.12, (0, 0.17, 0.90), "helmet_white", verts=12)
    chalk.name = "chalk_bag"
    chalk_obj = join("chalk_bag", [chalk], (0, 0.17, 0.90))

    parts = [body, head_obj, backpack, chalk_obj] + arms + legs
    for o in parts:
        # Re-parent keeping world transform.
        o.parent = root
    bpy.context.scene.cursor.location = (0, 0, 0)

    # Apply bevel modifiers into the meshes, then export.
    for o in parts:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)

    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    P.export_glb(GLB_PATH, [root] + parts)
    print(f"climber_placeholder: {len(parts)} parts, {P.triangle_count(parts)} triangles")
    print(f"saved {BLEND_PATH}\nexported {GLB_PATH}")


if __name__ == "__main__":
    build()
