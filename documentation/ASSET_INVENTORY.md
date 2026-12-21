# Asset inventory

One row per asset. Status: `placeholder`, `first-pass`, `final`. Triangle counts are after export.

| Asset | Purpose | Blender source | Godot export | Status | Tris | Dependencies | Known issues |
| --- | --- | --- | --- | --- | --- | --- | --- |
| climber_placeholder | Stand-in main climber: orange jacket, teal pack with rope coil, white helmet | `blender_source/characters/climber_placeholder.blend` (built by `build_climber_placeholder.py`) | `godot_project/assets/characters/climber_placeholder.glb` | first-pass | ~3.5k | `materials/palette.py` | No rig or animations. Limbs are separate meshes pivoting at shoulders and hips for simple tween animation. No face. Final look waits on the main-climber concept art. |
| cliff_face | 4 x 6 m layered sandstone wall section with snow cap | `blender_source/environments/cliff_kit.blend` (built by `build_cliff_kit.py`) | `godot_project/assets/environments/cliff_face.glb` | first-pass | ~2.8k | `materials/palette.py` | Flat-shaded, base colours only, no textures. No collision shape yet. |
| ledge_small | Narrow ledge (e.g. Long Reach) | same as above | `godot_project/assets/environments/ledge_small.glb` | first-pass | ~0.5k | `materials/palette.py` | As above. |
| ledge_rest | Wide ledge with snow cap (Resting Ledge) | same as above | `godot_project/assets/environments/ledge_rest.glb` | first-pass | ~1k | `materials/palette.py` | As above. |
| loose_rock | Loose boulder cluster (Loose Rock hazard) | same as above | `godot_project/assets/environments/loose_rock.glb` | first-pass | ~0.5k | `materials/palette.py` | As above. |

UI fonts (in `godot_project/assets/ui/fonts/`, SIL Open Font License, licence files alongside): Cinzel (display) and Alegreya Sans Regular, Bold and ExtraBold (body). All other UI art (card illustrations, icons, panels) is drawn in code in `scripts/ui/` and is placeholder until concept art arrives in `concept_art/cards/` and `concept_art/ui/`.

Shared materials (all assets): `mat_sandstone`, `mat_sandstone_dark`, `mat_rock_grey`, `mat_snow`, `mat_ice_blue`, `mat_jacket_orange`, `mat_pack_teal`, `mat_trousers_charcoal`, `mat_boot_brown`, `mat_skin`, `mat_helmet_white`, `mat_rope_yellow`, `mat_metal`, defined once in `blender_source/materials/palette.py`.

Previews: `documentation/previews/climber_placeholder.png`, `documentation/previews/route_kit.png`. In Godot: `godot_project/scenes/climbing/route_kit_preview.tscn`.
