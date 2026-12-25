"""Renders Jeff in climbing poses for the pitch screen's wall (v0.3, 25 Dec 2026).

Uses the game's own Jeff (godot_project/assets/characters/climber_placeholder.glb,
built by build_climber_placeholder.py from his turnaround sheet: teal helmet,
rust-orange jacket, canvas pack, brown cargos). Each limb is its own mesh with
its origin at the joint, so poses are set by turning the limbs.

Poses: reach_l and reach_r (seen from behind, on the wall; the screen swaps
them as he moves), top (arms up in a V, turned toward us), fall (flung off).
Key light from the top left, plum fill, as in the style guide.

Run (bpy module, cloud):  python3.11 render_jeff_wall_sprites.py OUT_DIR
Then: python3 paint_jeff_wall_sprites.py OUT_DIR  (flat colour, outline, game files)
"""
import math
import os
import sys

import bpy
from mathutils import Euler, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
GLB = os.path.join(ROOT, "godot_project", "assets", "characters", "climber_placeholder.glb")
SIZE = 512
D = math.radians

# Joint turns in degrees: (about X = forward/back, about Y = out to the side).
# For a limb hanging down, Y -160 lifts the left arm overhead, +160 the right.
POSES = {
    "reach_l": {
        "facing": 180, "tilt": 0,
        "arm_l": (8, -168), "forearm_l": (0, -8),
        "arm_r": (10, 55), "forearm_r": (-15, 85),
        "leg_l": (-8, -8), "shin_l": (20, 0),
        "leg_r": (-45, 48), "shin_r": (100, 0),
    },
    "reach_r": {
        "facing": 180, "tilt": 0,
        "arm_r": (8, 168), "forearm_r": (0, 8),
        "arm_l": (10, -55), "forearm_l": (-15, -85),
        "leg_r": (-8, 8), "shin_r": (20, 0),
        "leg_l": (-45, -48), "shin_l": (100, 0),
    },
    "top": {
        "facing": 20, "tilt": 0,
        "arm_l": (0, -145), "forearm_l": (0, -12),
        "arm_r": (0, 145), "forearm_r": (0, 12),
        "leg_l": (0, -6), "shin_l": (0, 0),
        "leg_r": (0, 6), "shin_r": (0, 0),
    },
    "fall": {
        "facing": 160, "tilt": -28,
        "arm_l": (-30, -120), "forearm_l": (0, -40),
        "arm_r": (20, 110), "forearm_r": (0, 50),
        "leg_l": (-40, -25), "shin_l": (70, 0),
        "leg_r": (25, 20), "shin_r": (40, 0),
    },
}


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB)
    return {o.name: o for o in bpy.data.objects}


def pose(objs, p):
    for name, turn in p.items():
        if name in ("facing", "tilt"):
            continue
        ax, ay = turn
        o = objs[name]
        o.rotation_mode = "XYZ"
        o.rotation_euler = Euler((D(ax), D(ay), 0), "XYZ")
    root = objs["climber_placeholder"]
    root.rotation_mode = "XYZ"
    root.rotation_euler = Euler((0, D(p["tilt"]), D(p["facing"])), "XYZ")
    root.location = (0, 0, 0)


def setup(out_path):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = SIZE
    sc.render.resolution_y = SIZE
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = out_path
    world = bpy.data.worlds.new("world")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.32, 0.24, 0.38, 1)
    bg.inputs["Strength"].default_value = 0.7
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.7
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    cam.location = (0, -6, 1.05)
    cam.rotation_euler = (D(90), 0, 0)
    sc.camera = cam
    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 4.5
    sun_data.color = (1.0, 0.87, 0.70)
    sun = bpy.data.objects.new("sun", sun_data)
    sc.collection.objects.link(sun)
    sun.rotation_euler = (D(50), D(-40), D(-30))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = argv[0] if argv else "jeff_wall_renders"
    os.makedirs(out_dir, exist_ok=True)
    for name, p in POSES.items():
        objs = load()
        pose(objs, p)
        path = os.path.join(out_dir, f"raw_jeff_{name}.png")
        setup(path)
        bpy.ops.render.render(write_still=True)
        print("rendered", path)


if __name__ == "__main__":
    main()
