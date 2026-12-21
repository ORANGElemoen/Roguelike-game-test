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

1. Open `godot_project/project.godot` in Godot 4.8 and press **Play** (F5). The main scene is the climbing view: the placeholder climber climbs The Broken Ridge by itself. The top HUD shows the encounter, route progress, Grip, Stamina, Momentum, score and combo; feedback appears next to the climber; your passive build sits at the bottom in resolution order.
   - **Decision windows** (before the climb, before the Loose Rock hazard, on the Resting Ledge) pause the climb. Hover a card to preview exactly what it changes. **Q W E** (or a click) select Calculated Risk, Adrenaline Rush or Last Push, **S** the safer route at a hazard. Press the same key again, **Enter**, or the **Confirm** plaque to play it; **Esc** clears the selection. **Enter** with nothing selected continues.
   - **Build order** can change only between encounters: before the first move and after the section ends. Drag a card, or press **1-4** then **← →**. After the section, **Enter** climbs again.
   - Other keys: **R** restart, **Space** playback speed.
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

Preview screenshots (needs a display; on a server use `xvfb-run -a` and `--rendering-driver opengl3`):

```bash
godot --resolution 1280x720 -- --capture=/tmp/shots     # plays a scripted climb and saves 10 screenshots
```

Current previews: [documentation/previews/encounter_ui](documentation/previews/encounter_ui).

## Docs

- [Game design doc](documentation/GDD.md): the design source of truth.
- [Architecture](documentation/ARCHITECTURE.md): systems, event flow, assumptions, open questions.
- [Asset pipeline](documentation/ASSET_PIPELINE.md) and [asset inventory](documentation/ASSET_INVENTORY.md).
