# Lighting, effects and weather (effects pass, 22 Dec 2026)

Orange's list, item by item, and what the game does now. Everything here is
Godot code and shaders on Forward+; no new Blender models were made. Planar
reflections (7) and flow maps (8) were dropped at Orange's request, since the
game has no pool or river.

| # | Effect | In the game now | Where |
|---|--------|-----------------|-------|
| 1 | Carved cracks | Sandstone beds with a lip above each bedding line and a groove under it, plus vertical joints in places, carved by parallax occlusion mapping (Godot 4 has no tessellation, so this is the displacement stand-in). | `assets/shaders/rock_surface.gdshader` |
| 2 | Fractal trees | Trunks that split into 2 or 3 limbs, five levels deep, with leaf cards at the tips (Act I) or bare snags (Acts II and III). | `FoliageKit.tree_mesh` |
| 3 | Alpha-masked cards | Leaf clusters, fern fronds and hanging vines drawn in code and cut out by alpha; they sway, harder in gusts, and cast cut-out shadows. | `ProceduralTextures`, `foliage_card.gdshader` |
| 4 | Procedural textures | Rock grain, bed colours, joints, moss, snow, soil, pebbles and bark grain from noise made at start-up. | `ProceduralTextures.rock_noise`, `rock/ground/bark_surface.gdshader` |
| 5 | Soft shadows | The sun has a real size (PCSS), so a ledge's shadow is crisp where it starts and softer further down. Inside the carved relief, the rock shader traces the sun through the height field, so each bed's lip shades the groove under it: higher cracks throw shadows onto lower ones. | `ActMood.light`, `rock_surface.gdshader` `light()` |
| 6 | Ambient occlusion | Stronger SSAO, plus carved grooves darkened in the shader, plus SSIL (warm light bouncing off the rock into the shade) on High. | `ActMood.make_environment` |
| 9 | Particles | Snow that tumbles on turbulent air (Acts II and III), dust and pollen in the sun (Act I), wind gusts every 5 to 11 seconds with streaks across the view, spindrift torn off the crest, and slow mist along the foot of the wall. | `WeatherFX`, `EffectsRig` |
| 10 | Volumetric lighting | Volumetric haze the sun lights up, with shafts where the wall, trees and climber block it, and a low fog bank at the foot of the wall. | `ActMood.make_environment`, `WeatherFX.ground_fog` |
| 11 | Bloom and emissive | The climber's headlamp glows and lights a small pool on the rock; a camp lantern stands on every resting ledge and at the foot of each route, glowing and flickering. | `ClimbLights`, `EffectsRig` |

## Graphics setting

Settings has a new Graphics row: Low, Medium or High (the default). It
applies at once, also mid-climb, and is saved with the other settings.

| Knob | Low | Medium | High |
|------|-----|--------|------|
| Sun shadow map | 2048, soft low | 4096, soft medium | 4096, soft high |
| Sun size (soft shadows) | off | 0.9° | 1.6° |
| SSAO / SSIL | off / off | on / off | on / on |
| Volumetric haze and fog bank | off | on (64×64) | on (128×96) |
| Carved-crack steps / crack-shadow steps | 0 (bump only) / 0 | 12 / 6 | 24 / 10 |
| Particles | 40% | 70% | 100% |
| Lantern shadows | off | off | on |

Not measured: the real frame rate on Orange's RTX 4050 laptop. The previews
were rendered on a CPU (Mesa lavapipe), so they show the look, not the speed.
If High stutters, Medium drops the costliest parts first.

## Tuning

- Rock relief: `carve_depth` (0.2 m), `strata_per_metre` (1.55), `crack_width`,
  `strata_strength` in `rock_surface.gdshader`; `rock_grey` blocks use fewer beds.
- Crack shadows: `shadow_softness`, `shadow_min_light` (only lights brighter than
  this trace shadows, so the cool fill light doesn't).
- Haze per act: `vol_density` and `shaft_energy` in `ActMood.MOODS`.
- Gusts: `EffectsRig.GUST_MIN`, `GUST_MAX`, `GUST_LENGTH`.

## Blender jobs (22 Dec 2026, on Orange's PC)

The list below was saved for when Claude could run Blender on Orange's computer
(Blender 5.3.1, run from the command line with `--background`). Status:

1. **Done.** Modelled camp lantern (`props/camp_lantern.glb`, emissive glass; the light and flicker stay in `ClimbLights`) and a base camp set: tent, stove and rope coil (`props/camp_*.glb`, `rope_coil.glb`), placed at the foot of each route by `ClimbLights.base_camp`. Built by `blender_source/props/build_camp_kit.py`.
2. **Done.** Cliff pieces with deeper real geometry (`blender_source/environments/build_cliff_deep_kit.py`): `cliff_face_d` and `cliff_face_e` wall tiles with fissures 0.55 to 0.75 m deep (now among the tiles `RouteStage` picks from), and `cliff_overhang`, a rock roof placed on the wall by `SceneryStage._overhangs` away from the climb line. Their shadow-map shadows now follow the carved relief up close. The rock shader's own carving still draws on top.
3. Done (22 Dec 2026, from the Forge concept art): rigged main climber `climber_main.glb` with a headlamp housing, lens and battery, a 19-bone skeleton and seven IK-driven animation clips (about 26k triangles, smooth shaded, ink outline in Godot). The climber also probes the rock in front of him and stays ahead of ledges and overhangs. His hands and feet plant on real holds found in the rock (`climber_limb_ik.gd`: probes for ledge tops and edges, steps in a safe order, two-bone IK). Gravity is simulated in `climb_presenter.gd`: his weight sags on the hands and settles after each step, a slip is free fall until the grip catches, and a fall is free fall (9.81 m/s2) that bounces off the wall and ledges, tumbles, and lands on his back. The pack swings on its straps. All presentation only; the simulation decides the outcomes. The camera follows closer (`follow_camera.gd` offset z 5.6, was 8.5). The headlamp light rides on the head bone. `climber_placeholder.glb` stays for the map view.
4. **Done.** Hand-modelled broadleaf trees and shrubs, and pine needle cards (`blender_source/environments/build_tree_kit.py`): `broadleaf_a/b`, `shrub_a/b`, a bare `shrub_dead` for Acts II and III, and `pine_a_cards` / `pine_b_cards`, the existing pines with alpha-masked needle cards that the climbing view now uses. All placed by `SceneryStage.dress`; the code-grown trees stay. The map still uses the plain pines.
5. **Done.** Ice formations for Act II (`ice_icicles`, `ice_icicles_small`, `ice_seep`) and a cornice for Act III (`crest_cornice`), built by `blender_source/environments/build_ice_kit.py` and dressed on by `SceneryStage._ice_on_wall` and `SceneryStage._cornices`. The spindrift does not yet tear off the cornice; it is a static piece for now.
6. Not started, only if wanted: waterfall, pool or wooden deck, with the reflection and flow-map shaders that were skipped.

Previews: `documentation/previews/camp_kit.png`, `ice_kit.png`, `cliff_deep_kit.png`, `tree_kit.png`, and in the game `documentation/previews/blender_jobs/`.

## Screenshots

`documentation/previews/effects_pass/`:

- `before/` and `after/`: the same art-capture views (a climb in each act and
  the Broken Ridge) on main at 92176f7 and with this pass.
- `effects/`: each act with and without the HUD, a close look at the carved
  beds (`*_cracks`), a wind gust (`*_gust`), Act I at each Graphics level and
  the new Graphics row in Settings.

Re-render with `godot --path godot_project --resolution 1280x720 -s
res://scripts/debug/effects_capture.gd -- --out=<folder> --levels`.

## Climber polish round 3 (impacts, falling rock, chalk, expressions)

- Falls and landings now shake the camera by impact speed and play synthesized `sfx/body_impact`; bouncing debris plays `sfx/rock_bounce`.
- Hazard beats named Loose Rock, Rockfall, Falling Ice or Cornice drop real debris (`falling_debris.gd`): gravity, tumbling, bounces off wall, ledges and ground, dust on knocks. The simulation still decides whether it hits; the "Loose Rock" on the wall is the one that comes away.
- Chalk puffs on hand grabs (throttled, hands only) and a larger dust puff on landings (`climb_dust.gd`, scaled by the Graphics particle level).
- Face: `climber_main.glb` has 10 blend shapes (brows, lids, mouth, sweat); `climber_face.gd` blends them from Grip and Stamina (confident when high, tired or scared when low, fear on slips/falls, joy at the top) and blinks. Before the first beat he faces the camera with a close-up, then turns to the wall as the camera pulls back.
- Dev capture: `climb_sequence_capture.gd --mode=faces|rock|fall|slip`.
