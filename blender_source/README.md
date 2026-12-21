# Blender sources

Every asset here is built by a Python script, so it can be rebuilt and tweaked reproducibly. The `.blend` files are the editable result; open them in Blender to adjust by hand. If you hand-edit a `.blend`, re-export the `.glb` from Blender (glTF Binary, +Y Up, Apply Modifiers) and note it in the asset inventory, because re-running the script would overwrite your edits.

| Script | Builds |
| --- | --- |
| `characters/build_climber_placeholder.py` | `climber_placeholder.blend` → `godot_project/assets/characters/climber_placeholder.glb` |
| `environments/build_cliff_kit.py` | `cliff_kit.blend` → `godot_project/assets/environments/{cliff_face,ledge_small,ledge_rest,loose_rock}.glb` |
| `render_previews.py` | `documentation/previews/*.png` (renders the exported `.glb` files with Cycles) |
| `materials/palette.py` | Shared materials and helpers (imported by the scripts above) |

Run from this folder with desktop Blender:

```bash
blender --background --python characters/build_climber_placeholder.py
blender --background --python environments/build_cliff_kit.py
blender --background --python render_previews.py
```

or with Blender's Python module (`pip install bpy`, Python 3.13): `python characters/build_climber_placeholder.py`, and so on.

Built and rendered with Blender 5.3.1 (the official `bpy` module). Conventions: 1 unit = 1 m, origin at the bottom centre or feet, front faces -Y in Blender (+Z in Godot).
