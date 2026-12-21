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

1. Open `godot_project/project.godot` in Godot 4.8 and press **Play** (F5). The main scene is the encounter debug panel.
2. Tick cards, optionally tick the hazard ward, then press **Run encounter** or **Step one beat**.

Headless:

```bash
cd godot_project
godot --headless --import                                  # first time only: registers class names
godot --headless --script res://tests/run_tests.gd         # run the tests (exit code 0 = pass)
godot --headless -- --autorun                              # print the debug encounter twice and quit
```

## Docs

- [Game design doc](documentation/GDD.md): the design source of truth.
- [Architecture](documentation/ARCHITECTURE.md): systems, event flow, assumptions, open questions.
- [Asset pipeline](documentation/ASSET_PIPELINE.md) and [asset inventory](documentation/ASSET_INVENTORY.md).
