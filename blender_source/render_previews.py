"""Renders preview PNGs of the placeholder assets from their exported .glb
files (so the previews show exactly what Godot receives).

Run after the build scripts:
  blender --background --python render_previews.py      (or: python render_previews.py)

Writes documentation/previews/climber_placeholder.png, route_kit.png, camp_kit.png and ice_kit.png
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "materials"))
import palette as P  # noqa: E402

ASSETS = os.path.join(ROOT, "godot_project", "assets")
OUT = os.path.join(ROOT, "documentation", "previews")


def import_glb(rel_path, location=(0, 0, 0), rot_z=0.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS, rel_path))
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    holder = bpy.data.objects.new("holder_" + os.path.basename(rel_path), None)
    P.link(holder)
    for r in roots:
        r.parent = holder
    holder.location = location
    holder.rotation_euler.z = rot_z
    return holder


def setup_render(width, height, samples=48):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.42, 0.60, 0.85, 1.0)
    bg.inputs["Strength"].default_value = 0.9
    scene.world = world


def sun(rot, energy=4.0, color=(1.0, 0.86, 0.70)):
    data = bpy.data.lights.new("sun", "SUN")
    data.energy = energy
    data.color = color
    data.angle = math.radians(8)
    o = bpy.data.objects.new("sun", data)
    o.rotation_euler = [math.radians(a) for a in rot]
    P.link(o)


def camera(loc, target, lens=50, ortho_scale=None):
    data = bpy.data.cameras.new("cam")
    data.lens = lens
    if ortho_scale:
        data.type = "ORTHO"
        data.ortho_scale = ortho_scale
    cam = bpy.data.objects.new("cam", data)
    cam.location = loc
    direction = Vector(target) - Vector(loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    P.link(cam)
    bpy.context.scene.camera = cam


def ground(size, z=0.0, mat="snow"):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    P.assign(bpy.context.view_layer.objects.active, mat)


def render(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.context.scene.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)
    print("rendered", bpy.context.scene.render.filepath)


def climber_preview():
    P.reset_scene()
    setup_render(1280, 720)
    # Front three-quarter and back three-quarter (shows the backpack).
    import_glb("characters/climber_placeholder.glb", (-0.55, 0, 0), math.radians(-25))
    import_glb("characters/climber_placeholder.glb", (0.55, 0, 0), math.radians(180 + 30))
    ground(12, mat="snow")
    sun((50, 10, 35))
    sun((60, 0, -140), energy=1.2, color=(0.7, 0.8, 1.0))
    camera((0, -5.6, 1.35), (0, 0, 0.92), lens=55)
    render("climber_placeholder.png")


def _pose_from_action(arm, action, frame):
    """Poses `arm` as the exported clip `action` is at `frame` (a global frame can't differ per copy)."""
    import re
    arm.animation_data_clear()
    cb = action.layers[0].strips[0].channelbag(action.slots[0])
    for fc in cb.fcurves:
        m = re.match(r'pose\.bones\["(.+)"\]\.(\w+)', fc.data_path)
        if m:
            pb = arm.pose.bones[m.group(1)]
            getattr(pb, m.group(2))[fc.array_index] = fc.evaluate(frame)


def climber_main_preview():
    P.reset_scene()
    setup_render(1600, 800)
    # Rest pose: front, three-quarter, side and back.
    for x, rz in [(-1.5, 0.0), (-0.5, 45.0), (0.5, 90.0), (1.5, 180.0)]:
        h = import_glb("characters/climber_main.glb", (x, 0, 0), math.radians(rz))
        for a in [o for o in bpy.data.objects if o.type == "ARMATURE" and o.parent == h]:
            a.animation_data_clear()
    ground(14, mat="sandstone_dark")
    sun((50, 10, 35))
    sun((60, 0, -140), energy=1.2, color=(0.7, 0.8, 1.0))
    camera((0, -6.0, 1.0), (0, 0, 0.93), lens=50)
    render("climber_main.png")


def climber_poses_preview():
    P.reset_scene()
    setup_render(2000, 560)
    # Each clip seen from the side (the wall is on the camera's left), at a frame that shows it best.
    clips = [("idle_loop", 18), ("climb_loop", 5), ("climb_loop", 23), ("reach_loop", 20), ("slip_loop", 4), ("rest_loop", 52), ("fall_loop", 6), ("celebrate_loop", 9)]
    for i, (name, frame) in enumerate(clips):
        h = import_glb("characters/climber_main.glb", (-3.85 + i * 1.1, 0, 0), math.radians(-90))
        for a in [o for o in bpy.data.objects if o.type == "ARMATURE" and o.parent == h]:
            _pose_from_action(a, bpy.data.actions[name], frame)
    ground(16, mat="sandstone_dark")
    sun((50, 10, 35))
    sun((60, 0, -140), energy=1.2, color=(0.7, 0.8, 1.0))
    camera((0, -13.5, 1.1), (0, 0, 1.0), lens=50)
    render("climber_main_poses.png")


def route_preview():
    P.reset_scene()
    setup_render(1280, 720)
    # A short wall: two cliff faces, ledges for the route beats, loose rock.
    import_glb("environments/cliff_face.glb", (-2.0, 0, 0))
    import_glb("environments/cliff_face.glb", (2.0, 0.3, -0.6))
    import_glb("environments/ledge_small.glb", (-1.2, -0.65, 2.25))
    import_glb("environments/ledge_rest.glb", (1.6, -0.45, 3.45))
    import_glb("environments/loose_rock.glb", (2.3, -1.25, 3.95))
    import_glb("environments/loose_rock.glb", (-2.6, -1.0, 0.0), math.radians(60))
    # Climber on the wall facing it (back to the camera), mid-route.
    import_glb("characters/climber_placeholder.glb", (-0.9, -1.05, 2.6), math.radians(180))
    ground(30, mat="sandstone_dark")
    sun((55, 0, 30))
    sun((70, 0, -150), energy=1.0, color=(0.7, 0.8, 1.0))
    camera((3.8, -11.5, 4.6), (0.0, 0.0, 3.0), lens=40)
    render("route_kit.png")


def camp_preview():
    P.reset_scene()
    setup_render(1280, 720)
    import_glb("props/camp_tent.glb", (-2.6, 1.2, 0), math.radians(-14))
    import_glb("props/camp_stove.glb", (0.55, -0.7, 0), math.radians(10))
    import_glb("props/rope_coil.glb", (1.45, -0.2, 0), math.radians(25))
    import_glb("props/camp_lantern.glb", (0.15, -1.15, 0), math.radians(-20))
    import_glb("props/camp_lantern.glb", (0.95, 0.55, 0), math.radians(40))
    ground(14, mat="sandstone_dark")
    sun((55, 10, 35), energy=3.0)
    sun((65, 0, -140), energy=1.0, color=(0.7, 0.8, 1.0))
    camera((0.6, -4.6, 1.7), (-0.3, 0.2, 0.5), lens=40)
    render("camp_kit.png")


def ice_preview():
    P.reset_scene()
    setup_render(1280, 720)
    import_glb("environments/cliff_face.glb", (-0.4, 1.0, 0))
    import_glb("environments/scenery/ice_seep.glb", (-1.3, 0.0, 4.3))
    import_glb("environments/scenery/ice_icicles.glb", (0.6, 0.0, 3.6))
    import_glb("environments/scenery/ice_icicles_small.glb", (1.5, 0.0, 2.2))
    import_glb("environments/scenery/crest_cornice.glb", (4.6, 0.2, 0.0), math.radians(-60))
    ground(30, mat="snow")
    # Godot recolours "cover" per act; show the Act III snow.
    for cover in [m for m in bpy.data.materials if m.name.startswith("mat_cover")]:
        for n in cover.node_tree.nodes:
            if n.type == "MIX":      # the glTF importer keeps the colour factor in the vertex-colour multiply
                n.inputs[7].default_value = (0.85, 0.89, 0.95, 1.0)
    sun((55, 0, 30), energy=3.5)
    sun((70, 0, -150), energy=1.0, color=(0.7, 0.8, 1.0))
    camera((1.8, -11.0, 3.2), (1.6, 0.0, 2.3), lens=36)
    render("ice_kit.png")


def cliff_preview():
    P.reset_scene()
    setup_render(1280, 720)
    # The old tile next to the two deep ones, and an overhang on a fourth, lit from the side so depth shows.
    import_glb("environments/cliff_face.glb", (-6.6, 0, 0))
    import_glb("environments/cliff_face_d.glb", (-2.2, 0, 0))
    import_glb("environments/cliff_face_e.glb", (2.2, 0, 0))
    import_glb("environments/cliff_face.glb", (6.6, 0, 0))
    import_glb("environments/cliff_overhang.glb", (6.6, -0.86, 2.6))
    ground(40, mat="sandstone_dark")
    sun((60, 0, 62), energy=4.0)
    sun((70, 0, -150), energy=0.8, color=(0.7, 0.8, 1.0))
    camera((0.5, -16.0, 4.2), (0.5, 0.0, 3.0), lens=38)
    render("cliff_deep_kit.png")


def tree_preview():
    P.reset_scene()
    setup_render(1280, 720)
    S = "environments/scenery/"
    import_glb(S + "pine_a.glb", (-6.2, 0, 0))
    import_glb(S + "pine_a_cards.glb", (-2.8, 0, 0))
    import_glb(S + "broadleaf_a.glb", (1.0, 0, 0))
    import_glb(S + "broadleaf_b.glb", (4.8, 0, 0), math.radians(70))
    import_glb(S + "shrub_a.glb", (-0.6, -2.6, 0))
    import_glb(S + "shrub_b.glb", (2.4, -2.6, 0), math.radians(40))
    import_glb(S + "shrub_dead.glb", (3.8, -2.6, 0))
    import_glb(S + "pine_b.glb", (-7.8, -2.6, 0))
    import_glb(S + "pine_b_cards.glb", (-4.6, -2.6, 0))
    ground(30, mat="sandstone_dark")
    sun((55, 10, 35), energy=3.5)
    sun((65, 0, -140), energy=1.0, color=(0.7, 0.8, 1.0))
    camera((-0.5, -16.0, 3.2), (-0.5, 0.0, 2.0), lens=40)
    render("tree_kit.png")


PREVIEWS = {"tree": tree_preview, "cliff": cliff_preview, "climber": climber_preview, "climber_main": climber_main_preview, "climber_poses": climber_poses_preview, "route": route_preview, "camp": camp_preview, "ice": ice_preview}

if __name__ == "__main__":
    # Optional: name the previews to render after "--", e.g.  blender -b -P render_previews.py -- camp ice
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(PREVIEWS)
    for key in wanted:
        PREVIEWS[key]()
