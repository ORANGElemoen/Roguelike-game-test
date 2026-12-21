# Asset creation and art pipeline

Adopted from Orange's pipeline note (2026-12-21). Applies to all 3D and 2D assets.

## Who does what

- **Claude + Blender:** real 3D game assets: climber and equipment, mountain sections, cliffs and ledges, rocks, trees, tents and camps, props, character animations, environment lighting and composition.
- **Orange (art director) + image generation:** art direction, concept art for environments and characters, card and relic illustrations, UI concepts and references.
- **Godot 4.8:** importing Blender exports, materials and shaders, scene composition, cameras, lighting, UI and gameplay integration, optimisation and testing.

## Where files live

| Kind | Location |
| --- | --- |
| Editable `.blend` sources (and the scripts that build them) | `blender_source/{characters,environments,equipment,props,materials}/` |
| Game-ready exports (`.glb` preferred) | `godot_project/assets/{characters,environments,equipment,props}/` |
| Textures, audio, UI art | `godot_project/assets/{textures,audio,ui}/` |
| Concept art and references | `concept_art/{environments,characters,cards,ui}/` |
| Godot scenes, scripts and data | `godot_project/scenes/`, `scripts/`, `resources/` |

No exports outside these folders.

## Export checklist

Every exported asset has: sensible scale (1 unit = 1 metre), correct orientation (Godot: +Y up, -Z forward), clean geometry, sensible material assignments, appropriate polygon counts, origins and pivots set (characters at the feet), consistent snake_case naming, and correct animation setup where it applies. Reuse materials and textures; don't duplicate them.

## Art direction

- Stylised, not hyperrealistic; detailed but approachable; miniature diorama feel.
- Warm sandstone and orange-brown rock; snowy whites and cool blues for contrast.
- Orange expedition clothing and equipment.
- Soft atmospheric lighting, strong silhouettes, readable climbing routes.
- Avoid empty ultra-low-poly scenes and avoid hyperrealism.
- Use supplied concept art as the target. Don't invent a new style per asset. A concept render is not a game asset.

## Order of work

1. Basic climbing character. 2. One small climbing environment. 3. Route and ledges. 4. Basic climbing animations. 5. Simple props. 6. More environment once the encounter works.

Use placeholders where needed. Before making a new asset, check whether an existing one can be reused or modified. Record every asset in [ASSET_INVENTORY.md](ASSET_INVENTORY.md).

## The rule that matters most

Visuals and animation stay separate from the climbing simulation. The simulation decides the result of a movement; Blender animations and Godot presentation only show it. No gameplay outcome may depend on an animation or model.
