"""Builds Gerald the marmot (23 Dec 2026) and exports him for Godot.

From his Forge sheets (concept_art/characters/gerald_sheet.png and
gerald_standing.png): a stout marmot sitting up on his haunches like a
sentry, rust-brown back, tan belly, pale muzzle, small round ears, dark paws
and a bushy dark tail. He holds a stolen biscuit to his chest (LORE.md: he
steals Jeff's lunch). About 0.5 m tall. In the game he sits by the base camp
tent at the start of Act I climbs (SceneryStage._gerald).

Run (desktop Blender):  blender --background --python build_gerald.py
Run (bpy module):       python build_gerald.py

Writes:
  blender_source/characters/gerald.blend
  godot_project/assets/characters/gerald.glb

Conventions as the climber: 1 unit = 1 m, origin between his feet on the
ground, front faces -Y in Blender (+Z in Godot). One mesh, no rig.
"""
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "materials"))
sys.path.insert(0, HERE)
import palette as P  # noqa: E402
from build_climber_placeholder import ball, join, limb, tube  # noqa: E402

BLEND_PATH = os.path.join(HERE, "gerald.blend")
GLB_PATH = os.path.join(ROOT, "godot_project", "assets", "characters", "gerald.glb")


def build():
    P.reset_scene()
    fur, belly, dark, muzzle = "marmot_fur", "marmot_belly", "marmot_dark", "marmot_muzzle"
    parts = []
    # Body: one tall bean, sitting up, widening into the haunches.
    parts.append(ball("body", 0.13, (0, 0.0, 0.245), fur, scale=(1.0, 0.88, 1.75), segments=22, rings=16))
    parts.append(ball("haunches", 0.145, (0, 0.015, 0.13), fur, scale=(1.05, 0.95, 0.85), segments=20, rings=12))
    parts.append(ball("belly", 0.105, (0, -0.052, 0.24), belly, scale=(0.82, 0.62, 1.75), segments=18, rings=12))
    # Head, a little forward and up, with a pale muzzle, dark nose and eyes.
    parts.append(ball("head", 0.08, (0, -0.022, 0.465), fur, scale=(1.0, 1.05, 0.85), segments=18, rings=12))
    parts.append(ball("crown", 0.062, (0, 0.002, 0.495), "marmot_crown", scale=(1.0, 1.05, 0.6), segments=14, rings=8))
    parts.append(ball("muzzle", 0.042, (0, -0.082, 0.448), muzzle, scale=(1.0, 0.95, 0.8), segments=14, rings=8))
    parts.append(ball("nose", 0.014, (0, -0.122, 0.458), dark, scale=(1.3, 0.8, 0.8), segments=10, rings=6))
    for s, sx in (("l", 1), ("r", -1)):
        parts.append(ball(f"eye_{s}", 0.011, (0.04 * sx, -0.075, 0.49), "eye", segments=8, rings=5))
        parts.append(ball(f"ear_{s}", 0.022, (0.058 * sx, -0.005, 0.522), dark, scale=(0.7, 0.45, 0.75),
                          segments=10, rings=6))
        # Front legs held up to the chest, paws round the biscuit.
        parts += limb(f"arm_{s}", (0.075 * sx, -0.055, 0.37), (0.035 * sx, -0.115, 0.30), 0.03, 0.022, fur, verts=10)
        parts.append(ball(f"paw_{s}", 0.022, (0.03 * sx, -0.122, 0.295), dark, scale=(0.9, 1.0, 0.8),
                          segments=10, rings=6))
        # Hind feet, flat on the ground, toes forward.
        parts.append(ball(f"foot_{s}", 0.035, (0.075 * sx, -0.075, 0.018), dark, scale=(0.75, 1.5, 0.5),
                          segments=12, rings=6))
    # The biscuit, held up in front of his chest.
    parts.append(tube("biscuit", 0.034, 0.014, (0, -0.138, 0.30), "biscuit", rot=(math.radians(80), 0, 0), verts=14))
    # A bushy dark tail curling out behind and resting on the ground.
    parts += limb("tail_root", (0, 0.11, 0.07), (0, 0.19, 0.04), 0.045, 0.04, dark, verts=12)
    parts += limb("tail_tip", (0, 0.19, 0.04), (0.02, 0.26, 0.035), 0.04, 0.026, dark, verts=12)
    gerald = join("gerald", parts, (0, 0, 0))
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    P.export_glb(GLB_PATH, [gerald])
    print(f"gerald: {P.triangle_count([gerald])} triangles, size {tuple(round(d, 3) for d in gerald.dimensions)}")
    print(f"saved {BLEND_PATH}\nexported {GLB_PATH}")


if __name__ == "__main__":
    build()
