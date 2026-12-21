# Roguelike-game-test

A stylised mountain-climbing roguelike deck-builder (working title only). The climber climbs automatically; the player builds the expedition's cards, equipment and decisions. Built in **Godot 4.8**.

## Layout

| Folder | What lives there |
| --- | --- |
| `godot_project/` | The Godot 4.8 project (open `godot_project/project.godot`) |
| `godot_project/scripts/` | GDScript: `sim/` (simulation), `data/` (beat and route resources), `cards/` (card system), `debug/` |
| `godot_project/resources/` | Data: `encounters/` (routes), `cards/`, `relics/` |
| `godot_project/scenes/` | Scenes: `debug/` now; `main/`, `climbing/`, `mountain/`, `character/`, `ui/` later |
| `godot_project/assets/` | Game-ready exports (`.glb`, textures, audio, UI) |
| `godot_project/tests/` | Headless test runner and unit tests |
| `blender_source/` | Editable `.blend` files and the Python scripts that build them |
| `concept_art/` | Concept art and visual references |
| `documentation/` | Design doc, architecture, asset pipeline and asset inventory |

## Quick start

1. Open `godot_project/project.godot` in Godot 4.8 and press **Play** (F5). The main scene is the climbing view: the placeholder climber climbs The Broken Ridge by itself while the HUD shows Grip, Stamina, Momentum, combo, score and card triggers. The climb pauses for decision windows before it starts, before the Loose Rock hazard and on the Resting Ledge: **Q W E** play an active card (Calculated Risk, Adrenaline Rush, Last Push), **S** takes the safer route at a hazard, **Enter** continues. Other keys: **1-4** then **← →** reorder the passive cards, **R** restart, **Space** playback speed.
2. For the numbers behind each beat, open `scenes/debug/encounter_debug.tscn` and press F6: tick cards and the ward, then **Run encounter** or **Step one beat**.

Headless:

```bash
cd godot_project
godot --headless --import                                  # first time only: registers class names
godot --headless --script res://tests/run_tests.gd         # run the tests (exit code 0 = pass)
godot --headless res://scenes/debug/encounter_debug.tscn -- --autorun   # print the debug encounter twice
godot --headless -- --smoke                                # play the climbing view fast and check it finishes
godot --headless -- --smoke --ward                         # same, playing Calculated Risk at the hazard (--safer: safer route)
```

## Docs

- [Game design doc](documentation/GDD.md): the design source of truth.
- [Architecture](documentation/ARCHITECTURE.md): systems, event flow, assumptions, open questions.
- [Asset pipeline](documentation/ASSET_PIPELINE.md) and [asset inventory](documentation/ASSET_INVENTORY.md).
