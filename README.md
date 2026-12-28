# Summit Tally

A stylised mountain-climbing roguelike deck-builder. Jeff climbs Old Tally, a mountain that keeps score, to bring back his Nana June's memories; the story is in [documentation/LORE.md](documentation/LORE.md). The climber climbs automatically; the player builds the expedition's cards, equipment and decisions. Built in **Godot 4.8**.

## Layout

| Folder | What lives there |
| --- | --- |
| `godot_project/` | The Godot 4.8 project (open `godot_project/project.godot`) |
| `godot_project/scripts/` | GDScript: `sim/` (simulation), `data/` (beat and route resources), `cards/` (card system), `expedition/` (map and encounter generation), `mountain/` (route map screen), `main/` (game flow), `presentation/` and `ui/` (climbing view), `debug/`, `tools/` |
| `godot_project/resources/` | Data: `expedition/` (acts, section patterns, beat pieces), `encounters/` (hand-made routes), `cards/`, `relics/` |
| `godot_project/scenes/` | Scenes: `main/` (the game), `climbing/`, `debug/`; `character/`, `ui/` later |
| `godot_project/assets/` | Game-ready exports (`.glb`, textures, audio, UI) |
| `godot_project/tests/` | Headless test runner and unit tests |
| `blender_source/` | Editable `.blend` files and the Python scripts that build them |
| `concept_art/` | Concept art and visual references |
| `documentation/` | Design doc, architecture, asset pipeline and asset inventory |

## Quick start

1. Open `godot_project/project.godot` in Godot 4.8 and press **Play** (F5). The **main menu** opens (`scenes/main/main_menu.tscn`): **Start run**, **Load save**, **How to play**, **Progress**, **Settings**, **Quit** (**↑ ↓** and **Enter**, or the mouse).
   - **Opening:** when the game launches, Nana's watch ticks over the mountain wind and the title chalks itself in. The first Start run plays the prologue; every Start run then opens on a morning at the Sent-Down Inn: Mags with a line about your last run, then the run's tally mark chalked on a black screen, and the map camera glides from the inn to base camp. Tap to finish a line, hold Enter or Esc to skip; **Settings → Run opening** picks Auto, Full, Short or Off, and **Jeff's voice** and **Jeff's speech bubbles** turn his climbing lines off separately. See [documentation/RUN_OPENING.md](documentation/RUN_OPENING.md).
   - **Settings:** Music and Sound effects volume (the Music and SFX buses; ambience follows Sound effects) and Brightness with a test picture. Saved between sessions in `user://settings.cfg`.
   - **How to play:** the whole v0.3 game on 14 pages (the goal, the route map, a turn, the mountain's move, Grip and Brace, metres, Flow and terrain, your cards, the gear rack, topping out, your deck, camps, Prue and events, above the summit, saving, controls); **↑ ↓** pick a topic, **Esc** back. Also in the pause menu. Numbers on the pages come from the rules' constants (`TutorialPages.pitch_guide`), and every page has an in-game picture with numbered marks (`scripts/debug/guide_picture_capture_v03.gd` makes them). A v0.2 game (`ExpeditionGame.use_pitch = false`) keeps the v0.2 pages (`TutorialPages.v02_guide`).
   - **Guided climb** (How to play → **Play the guided climb**, or **Enter** there): a real run on a fixed mountain (seed 28, `GameShell.GUIDED_SEED`). In v0.3 it always plays the first pitch's four-step turn lesson, then tips the first time each thing comes up: the map, the reward pick, the deck view (D), back on the mountain, the second pitch (rock bands, Flow, the count), Prue's stall and the gear rack (`TutorialPages.PITCH_LESSON_ORDER`). The v0.2 game's tips (below) are kept for `use_pitch = false`. v0.2: The first time each thing comes up (the map, the first decision, the first hazard, a resting ledge, topping out, the reward, the deck editor, back on the mountain, a trader) the game pauses for a short tip and lights up the part of the screen it's about. **Enter** next tip, **Esc** closes the tip, **X** turns tips off. What's been seen is kept in `user://tutorial.cfg`, so Load save of a guided run keeps its tips; starting the guided climb again shows them all again. Start run never shows tips.
   - **Progress between runs:** milestones (clear Act I, finish 3 runs, reach the summit and more) unlock cards and starting kits, and reaching the summit opens harder **grades** (Grade 1 to 8, each adds one rule). **Progress** on the main menu opens the Summit Log: your milestones as flags on a trail up the mountain and the grades as stars over it (point at one, or **← →**). Once there's a choice, **Start run** opens Choose your climb: a grade (the mountain darkens, snows and storms as it rises) and a starting kit (dealt out as its cards); **↑ ↓ ← →**, **Enter** begins. Kept in `user://profile.json`. See [documentation/PROGRESSION.md](documentation/PROGRESSION.md).
   - **Saves:** the run saves itself at every stop on the map (`user://run_save.json`, one slot). **Esc** anywhere in a run (map, climb, rewards, trader) pauses the game and opens the pause menu: where the run stands, Resume, Settings, and quit to menu. Esc first clears what it already clears there (a picked point, option or card) and closes the deck editor. On the map, quitting saves the run as it is; mid-climb or at a trader the button says **Quit to menu** and the note says your save is from the stop before. The **Menu** plaque on the map opens it too. **Load save** puts you back on the map where you left. A finished run deletes its save; Start run over a save asks first.
   - **End of a run:** **Success** (summit) or **Failed** (a fall) with the score, height climbed and sections cleared. **Show stats** (or **S**) lists the rest; **Done** (**Enter**) goes back to the main menu. Height is a placeholder scale, 12 m per move (`RunStats.METRES_PER_MOVE`).
   - Starting a run, you're at base camp below a generated three-act mountain (Lower Slopes, The Glacier, Summit Ridge). See [documentation/ROUTE_MAP.md](documentation/ROUTE_MAP.md).
   - **Route map:** hover any route point to see its section (moves, costs, hazards, completion bonus) or what a camp gives. Click a glowing point to select it, then click it again, press **Enter** or press the plaque to go. **Enter** with nothing selected picks the first point in reach, **← →** cycle the points in reach, the mouse wheel or **↑ ↓** look up and down, **Home** jumps back to you, **N** starts a new expedition (press it twice mid-expedition, so a stray key can't end a run).
   - Grip and Stamina carry between sections; Momentum and the multiplier start fresh each section. A fall ends the expedition; the last act's major challenge is the summit.
   - **Climbing view:** the climber climbs the section by itself. The top HUD shows the encounter, route progress, Grip, Stamina, Momentum, score and combo; feedback appears next to the climber; your passive build sits at the bottom in resolution order.
   - **Decision windows** (before the climb, before each hazard, on each resting ledge) pause the climb. Hover a card to preview exactly what it changes. Each section deals a **hand of 6** from your climbing deck. **Drag a card onto the climb** to play it, or press **Q W E R T Y** (or click) to select one and press the same key again, **Enter**, or the **Confirm** plaque. Up to **2 cards per window**. **S** takes the safer route at a hazard (it ends the window); **Esc** clears the selection; **Enter** with nothing selected continues. If continuing would make the next move a fall that a card or the safer route could stop, it asks for a second press first.
   - **Build order** can change only between encounters: before the first move and after the section ends. Drag a card, or press **1-4** then **← →**. The order carries over. After the section, **Enter** goes back to the mountain.
   - **Your deck** starts as the starter deck: 3 techniques and Summiteer's Watch in the passive row, and 7 active cards in the climbing deck. Press **D** on the map, before the first move or after the section to open the deck editor: choose your passive row (up to 3 techniques plus one item each for Hands, Feet and Pack), your climbing deck (up to 10 active cards) and what sits on the bench. Click a card or press **Tab** to select it, **Enter** to take it in or bench it, **← →** or drag to reorder, **D** or **Esc** to close.
   - **Points target:** every section on the map has one (the TARGET chip under the score). Reach the top to pass; miss the target and you slip near the top and lose Grip. A slip that takes your last Grip is a fall.
   - **Rewards:** after a completed section the reward pops up by itself: pick 1 of 3 cards or take Supplies, then **Next** (or **Enter**) goes back to the mountain. **1-4** or a click select, **D** opens the deck. Beating the target by a quarter improves the rarity odds and the Supplies.
   - **Card upgrades:** rewards and traders can offer a card you already have. Taking it asks: **Merge** (**1**) into its stronger "+" version in the same place, or **Keep both** (**2**) as two separate cards; **Esc** goes back. Each card upgrades once. See [documentation/DESIGN_DECISIONS.md](documentation/DESIGN_DECISIONS.md#card-upgrades-orange-s-idea-21-december-2026).
   - **Hazard kinds:** most hazards take Grip. **Draining** ones take Stamina, **Rattling** ones half the Grip and all your Momentum, **Numbing** ones half the Grip and make you **Numb** (your next 2 moves cost extra Grip; a resting ledge clears it). The pause before a hazard names its kind. See [documentation/DESIGN_DECISIONS.md](documentation/DESIGN_DECISIONS.md#hazard-kinds-and-card-batch-3-22-december-2026).
   - **Card art:** save a painted picture as `godot_project/assets/ui/cards/<card id>.png` (or .webp / .jpg) and it replaces that card's placeholder everywhere; `assets/ui/hazards/<name>.png` does the same for a hazard. Prompts for the newest cards: [documentation/NEW_CARD_ART_PROMPTS.md](documentation/NEW_CARD_ART_PROMPTS.md).
   - **Loading screens:** Start run, Load save, the guided climb, each climb and the way back to the map show a loading screen when there's something to wait for: a painting, where you're going, a tip or a line of story, and a bar that follows the real loading (files read on threads, then building the scene and drawing its first frame), with the time so far and, once timed before, about how long is left. Quick loads skip it; the first climb of each act always shows it, with the act's line. Paintings drop in by name: [documentation/ART_PROMPTS.md](documentation/ART_PROMPTS.md#full-screen-paintings-act-backdrops-loading-key-art) (`scripts/ui/loading_screen.gd`, `scripts/ui/screen_art.gd`).
   - **Traders:** every act has at least one Trader on the map. It sells six cards (two techniques, two equipment, two active cards; one of them on sale) and a hot meal for Supplies. Hover a card to see it full size, click it twice (or press its number twice) to buy it, **Next** or **Enter** to leave.
   - **Audio:** sounds and ambience are cloud-made files (`audio_source/`, 23 Dec 2026); music, voice lines and five voice or animal sounds still play from placeholders made in code. To use real audio, save files under the names in [documentation/AUDIO_PROMPTS.md](documentation/AUDIO_PROMPTS.md) into `godot_project/assets/audio/` (MP3 is fine) and press F5; each real file replaces its placeholder. Volume buses are Music and SFX.
   - Other keys: **Space** playback speed (it carries over to the next climb), **F** skip to the next choice, **D** deck. Hover Grip, Stamina, Momentum or the combo for what each does. To play The Broken Ridge on its own (with **R** restart), open `scenes/climbing/climbing_encounter.tscn` and press F6.
2. For the numbers behind each beat, open `scenes/debug/encounter_debug.tscn` and press F6: tick cards and the ward, then **Run encounter** or **Step one beat**.

Headless:

```bash
cd godot_project
godot --headless --import                                  # first time only: registers class names
godot --headless --script res://tests/run_tests.gd         # run the tests (exit code 0 = pass)
godot --headless --script res://tests/run_flow_tests.gd    # play the real screens by key: map, climb, reward, deck, end
godot --headless --script res://tests/run_menu_flow_tests.gd   # main menu, settings, save and load, pause, end screen and back
godot --headless --script res://tests/run_tutorial_flow_tests.gd   # How to play and the guided climb's tips, by key
godot --headless --script res://tests/run_controller_flow_tests.gd   # controller presses, display settings, card keyword tooltips
godot --headless res://scenes/debug/encounter_debug.tscn -- --autorun   # print the debug encounter twice
godot --headless -- --smoke                                # play The Broken Ridge's climbing view fast and check it finishes
godot --headless -- --smoke --ward                         # same, playing Calculated Risk at the hazard (--safer: safer route)
godot --headless -- --smoke-expedition --seed=3            # play a whole expedition through the map and climbing screens
godot --headless --script res://scripts/tools/balance_report.gd -- --runs=200   # how far 200 autopilot expeditions get
godot --headless --script res://scripts/tools/balance_report.gd -- --quick --grade=3 --kit=alpinist   # a grade and a starting kit
godot --headless --script res://scripts/tools/balance_report.gd -- --quick --set=trail_stamina=10 --set=act2.cost_scale=1.3   # try numbers without editing files
```

Preview screenshots (needs a display; on a server use `xvfb-run -a` and `--rendering-driver opengl3`):

```bash
godot --resolution 1280x720 -- --capture=/tmp/shots       # plays a scripted climb and saves 10 screenshots
godot --resolution 1280x720 -- --capture-deck=/tmp/shots  # deck editor and reward screen
godot --resolution 1280x720 -- --seed=7 --capture-map=/tmp/map   # route map and generated climbs in each act
godot --resolution 1280x720 -- --capture-menu=/tmp/menu   # main menu, settings, pause menu and end screens
godot --resolution 1280x720 -- --capture-progress=/tmp/progress   # Progress, the run setup and an end screen with unlocks
godot --resolution 1280x720 -- --capture-profiles=/tmp/profiles   # Profiles, Saved runs, deleting and replacing
godot --resolution 1280x720 -- --capture-tutorial=/tmp/tutorial   # How to play and every tip of the guided climb
godot --resolution 1280x720 -- --capture-guide=/tmp/guide --guide-enlarge   # every How to play page (and its picture, bigger)
godot --resolution 1280x720 --script res://scripts/debug/polish_capture.gd -- --out=/tmp/polish   # display settings, controller focus, card tooltips
godot --resolution 1280x720 -- --capture-guide-pictures=/tmp/guide_pictures   # remake the How to play pictures and their marks (then run godot --import)
godot --resolution 1280x720 -s res://scripts/debug/art_capture.gd -- --out=/tmp/art --art-seed=7   # art: menu, map and a climb in each act
godot --resolution 1280x720 -s res://scripts/debug/scale_capture.gd -- --out=/tmp/scale --art-seed=7   # mountain scale: start, partway and top of a climb in each act
godot --resolution 1280x720 -s res://scripts/debug/animation_capture.gd -- --out=/tmp/anim   # climber animation: climb, slip, fall, fall off the top, summit (add --write-movie clip.avi --fixed-fps 30 for a video)
godot --resolution 1280x720 -s res://scripts/debug/new_cards_capture.gd -- --out=/tmp/new_cards   # card batch 3, their + versions, and a climb at each new hazard kind
```

Current previews: [documentation/previews/encounter_ui](documentation/previews/encounter_ui), [documentation/previews/deck_and_rewards](documentation/previews/deck_and_rewards), [documentation/previews/route_map](documentation/previews/route_map), [documentation/previews/tutorial](documentation/previews/tutorial), [documentation/previews/guide_pictures](documentation/previews/guide_pictures), [documentation/previews/art_upgrade](documentation/previews/art_upgrade), [documentation/previews/mountain_scale](documentation/previews/mountain_scale) and [documentation/previews/new_cards](documentation/previews/new_cards).

The smoke check and `--capture` use the fixed build from the scene (so their numbers stay comparable); add `--deck` to smoke-test with the starter deck.

## Windows build

The project has a **Windows Desktop** export preset (`godot_project/export_presets.cfg`): one `SummitTally.exe` with the game packed inside it, the Summit Tally icon and version info. To export it from the editor:

1. Install the export templates once: **Editor → Manage Export Templates → Download and Install** (they must match Godot 4.8).
2. **Project → Export…**, pick **Windows Desktop**, then **Export Project…**, untick **Export With Debug**, and save as `SummitTally.exe` (the default path is `builds/windows/`, beside `godot_project/`, which git ignores).
3. Zip the `.exe` and send it. It needs nothing else installed.

The export leaves out `tests/`, `scripts/debug/` and `scenes/debug/`. For a release, set `GameVersion.DEV` to false and keep `NUMBER`, `project.godot` and `export_presets.cfg` in step (`tests/unit/test_version.gd` checks them). Strip account names and song ids from any new music file's tags before sharing a build.

Headless: `godot --headless --export-release "Windows Desktop" ../builds/windows/SummitTally.exe` (from `godot_project/`).

The icon is `godot_project/assets/ui/icon/` (`summit_tally.ico` for the .exe, the PNG for the window and the boot screen); its master, a size sheet and the script that draws it are in `concept_art/icon/`.

## Docs

- [Game design doc](documentation/GDD.md): the design source of truth.
- [Architecture](documentation/ARCHITECTURE.md): systems, event flow, assumptions, open questions.
- [Art prompts](documentation/ART_PROMPTS.md): Forge prompts for the map event pictures and starting kit emblems, with the file name each one needs; drop a picture into `godot_project/assets/ui/` and it replaces the drawn placeholder.
- [Runs that build on each other](documentation/PROGRESSION.md): unlocks, starting kits and difficulty grades.
- [New card and hazard art prompts](documentation/NEW_CARD_ART_PROMPTS.md): Forge prompts for card batch 3 and the new hazards, and where the pictures go.
- [Route map and generated encounters](documentation/ROUTE_MAP.md): map generation, route points, encounter generation, balance.
- [Asset pipeline](documentation/ASSET_PIPELINE.md), [asset inventory](documentation/ASSET_INVENTORY.md) and [asset audit](documentation/ASSET_AUDIT.md) (what is still missing and who makes it, with lists per maker in `documentation/asset_queue/`).
