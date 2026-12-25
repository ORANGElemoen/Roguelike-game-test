# Blender sources

Every asset here is built by a Python script, so it can be rebuilt and tweaked reproducibly. The `.blend` files are the editable result; open them in Blender to adjust by hand. If you hand-edit a `.blend`, re-export the `.glb` from Blender (glTF Binary, +Y Up, Apply Modifiers) and note it in the asset inventory, because re-running the script would overwrite your edits.

| Script | Builds |
| --- | --- |
| `characters/build_climber_placeholder.py` | `climber_placeholder.blend` → `godot_project/assets/characters/climber_placeholder.glb` |
| `characters/build_gerald.py` | `gerald.blend` → `godot_project/assets/characters/gerald.glb` (Gerald the marmot; imports helpers from `build_climber_placeholder.py`) |
| `environments/build_cliff_kit.py` | `cliff_kit.blend` → `godot_project/assets/environments/{cliff_face,ledge_small,ledge_rest,loose_rock}.glb` |
| `environments/build_scenery_kit.py` | `scenery_kit.blend` → `godot_project/assets/environments/scenery/{pine_a,pine_b,boulder,ice_shard,far_range,ground}.glb` |
| `environments/build_cliff_deep_kit.py` | `cliff_deep_kit.blend` → `godot_project/assets/environments/{cliff_face_d,cliff_face_e,cliff_overhang}.glb` (deep cracks and a real overhang) |
| `environments/build_tree_kit.py` | `tree_kit.blend` → `.../scenery/{broadleaf_a,broadleaf_b,shrub_a,shrub_b,shrub_dead,pine_a_cards,pine_b_cards}.glb` (needs numpy, which Blender bundles) |
| `environments/build_ice_kit.py` | `ice_kit.blend` → `godot_project/assets/environments/scenery/{ice_icicles,ice_icicles_small,ice_seep,crest_cornice}.glb` |
| `props/build_camp_kit.py` | `camp_kit.blend` → `godot_project/assets/props/{camp_lantern,camp_tent,camp_stove,rope_coil}.glb` |
| `props/build_lore_kit.py` | `lore_kit.blend` → `godot_project/assets/props/{summit_register,sent_down_inn,apex_tent}.glb` (the story's props; imports helpers from `build_camp_kit.py`) |
| `environments/build_menu_backdrop.py` | renders the main menu layers → `godot_project/assets/ui/menu/{sky,massif,forest,crag}.webp` (`--quick` for a small layout preview, `--only=crag` to re-render just some layers) |
| `environments/build_pitch_walls.py` + `paint_pitch_walls.py` | renders the pitch screen's painted rock bands (jug, crimp, dyno, two each), then flattens and grains them → `godot_project/assets/ui/pitch_wall/{jug,crimp,dyno}_{1,2}.webp` (`--only=jug_1` for one) |
| `characters/render_jeff_wall_sprites.py` + `paint_jeff_wall_sprites.py` | renders Jeff (from `climber_placeholder.glb`) in four wall poses, then flat colour and outline → `godot_project/assets/ui/pitch_wall/jeff_{reach_l,reach_r,top,fall}.png` |
| `materials/rock_tools.py` | Faceted rock helpers: displaced strata walls, boulders, decimation, baked vertex-colour shading |
| `render_previews.py` | `documentation/previews/*.png` (renders the exported `.glb` files with Cycles) |
| `materials/palette.py` | Shared materials and helpers (imported by the scripts above) |

Run from this folder with desktop Blender:

```bash
blender --background --python characters/build_climber_placeholder.py
blender --background --python characters/build_gerald.py
blender --background --python environments/build_cliff_kit.py
blender --background --python environments/build_scenery_kit.py
blender --background --python environments/build_cliff_deep_kit.py
blender --background --python environments/build_tree_kit.py
blender --background --python environments/build_ice_kit.py
blender --background --python props/build_camp_kit.py
blender --background --python props/build_lore_kit.py
blender --background --python environments/build_menu_backdrop.py   # after the climber
blender --background --python render_previews.py             # or: ... render_previews.py -- camp ice cliff tree lore gerald climber
```

or with Blender's Python module (`pip install bpy`, Python 3.13): `python characters/build_climber_placeholder.py`, and so on.

Built and rendered with Blender 5.3.1 (the official `bpy` module). Conventions: 1 unit = 1 m, origin at the bottom centre or feet, front faces -Y in Blender (+Z in Godot).

Art upgrade (21 Dec 2026): rock and scenery bake their shading into a "Col" colour attribute (exported as COLOR_0) that multiplies the material colour, so Godot can still recolour the material per act. Materials Godot recolours: `mat_sandstone*`/`mat_rock_grey` (the act's rock), `mat_cover` (moss or snow, the act's cover colour), `mat_ground`, `mat_far_rock` (see `scripts/presentation/scenery_stage.gd` and `act_mood.gd`). The menu render needs Pillow for WebP output (`pip install pillow`); without it the layers are written as PNG.
