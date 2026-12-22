# Blender model plan: what gets modelled and where it shows

Written 22 December 2026, before any modelling, from the game as it is on main (983b0fa) and the lore bible ([LORE.md](LORE.md)). Orange's ask: get the whole picture of where the game is 3D first, so we only model what actually shows up in the 3D game, then wire the models in once the Forge art is done.

The live, editable copy is the Claude Doc "Blender model plan for Summit Tally".

## The short version

- **Only two places are live 3D:** the climbing view and the route map. The main menu is a Blender render saved as four flat pictures. Every other screen is 2D: paintings, portraits and panels.
- **One character must be modelled: Jeff.** He is the climber in every climb, on the map and in the menu render.
- **Every other character is 2D only today.** Mags, June, Dez, Hennie, Prue, Biscuit, Gerald, Kasia and the Apex lot appear only on story panels, event and trader screens and portraits. Their Forge sheets become portraits, not models, unless Orange picks one of the new 3D moments below.
- **Two props have a real 3D home:** the summit register box (at the top of the final climb) and the Sent-Down Inn (at base camp on the map, and in the menu render). Both are proposals for where they stand.

## Step 1: every scene and screen today

Sizes are how tall things look at 1280 x 720, measured on the preview screenshots in `documentation/previews`.

### Live 3D

| Scene | Script | Camera | What's in it | How big things look |
| --- | --- | --- | --- | --- |
| Climbing view (every section, including the three major challenges) | `presentation/climbing_encounter.gd`, `route_stage.gd`, `scenery_stage.gd`, `mountain_backdrop.gd`, `effects/climb_lights.gd` | Perspective follow camera, field of view 54, off to the side and above (`FollowCamera` offset 5, 3.8, 8.6), painted screen pass | The climber, cliff tiles (a to e), ledges, overhangs, loose rock, the bivouac start ledge with base camp (tent, stove, rope coil, lanterns), the fixed rope and last camp below, trees, shrubs, boulders, Act II ice, Act III cornices, the shoulder and upper mountain, cloud sea, far ranges | Climber about 70 px mid-climb, 110 px on the start ledge, 140 px when he tops out. The tent on the start ledge is about 150 px wide |
| Route map | `mountain/mountain_view.gd` | Orthographic, three-quarter view from 24 degrees, 18.5 units tall on screen | The mountain mesh, trails, the climber on a rock perch, a base camp tent (a code-drawn prism, not the Blender tent), flags on climbed points (code-drawn), pines, boulders and ice as MultiMesh scenery, far ranges. Route points are 2D badges drawn on top | Climber about 30 px. Pines about 15 px. Anything on the map is small |

### Blender renders shown as pictures

| Screen | How it's made | What's in it |
| --- | --- | --- |
| Main menu | `blender_source/environments/build_menu_backdrop.py` renders four layers with Cycles into `assets/ui/menu/*.webp`; `MenuArt` slides them for parallax | Sky, massif, forest, crag, and the climber model standing on the crag with his arms up. Re-render whenever the climber changes |

### 2D only (no 3D model would ever show)

| Screen | Script | Pictures it uses | Characters on it |
| --- | --- | --- | --- |
| Story scenes: opening, summit register, Juniper House, sent down | `lore/story_scene.gd`, `story_art.gd` | Painted panels in `assets/ui/story/` (code placeholders until then) | Jeff, June (92), Mags |
| June's pages (the register as a book) | `lore/register_book.gd` | Page pictures, `june_page_0_1966` to `june_page_8_1990` | Young June |
| Map events (twelve) | `ui/event_screen.gd`, `event_art.gd` | Event paintings in `assets/ui/events/`, act backdrop behind, portrait | Dez, Hennie, Gerald, Kasia and the Apex lot, June's crest |
| Trader | `ui/trader_screen.gd` | `trader_stall` painting, act backdrop, portrait | Prue (and Biscuit in the painting) |
| Rest camp, supply cache, act camp | Map toasts (`expedition_game.gd`) | None | None |
| Rewards, deck editor, duplicate choice | `ui/reward_screen.gd`, `deck_editor.gd` | Card paintings | None |
| Loading screen | `ui/loading_screen.gd` | Act backdrop, `loading_canyon`, key art | None |
| Success and Failed screens | `menu/run_end_screen.gd` | `end_summit`, `end_fall` | None |
| Progress, run setup, profiles, settings, pause, unlocks | `scripts/menu/` | Code-drawn | Unlock lines from Mags, Dez, Hennie, Kasia (words only) |
| How to play | `scripts/tutorial/` | Screenshots of the game | Whatever the screenshots show; they need retaking after any model swap |

## Step 2: each candidate, where it would show, and whether 3D is worth it

### Keep: models with a place in the 3D game

| Priority | Model | Where it shows | Size on screen | Verdict |
| --- | --- | --- | --- | --- |
| 1 | **Jeff** (replaces `climber_placeholder`) | Every climb, the route map, the menu render | 70 to 140 px in climbs, 30 px on the map | Build. The most-seen model in the game |
| 2 | **Summit register box** (red tin on a chained iron stake) | Proposal: on the crest of the Act III major challenge, the summit, where Jeff celebrates before the register story panels play | About 40 to 60 px beside a 140 px Jeff | Build if Orange agrees. Small, cheap, and the lore's payoff moment happens right there |
| 3 | **Sent-Down Inn** | Proposal: (a) at base camp on the route map, in place of today's code-drawn prism tent, since the lore makes the inn base camp; (b) in the main menu render | About 50 px on the map; as big as Orange wants in the menu | Build if Orange wants either use. Only (a) is live 3D; (b) is a picture |

### New 3D moments (proposals for Orange, nothing decided)

Each of these would put a lore piece into a 3D scene where it isn't today. Ranked by what it adds for the work.

| Rank | Model | Proposed moment | Size on screen | Notes |
| --- | --- | --- | --- | --- |
| 1 | **Gerald the marmot** | Sitting by the tent on the start ledge in Act I climbs, sometimes with a biscuit | About 25 px | Small animal, quick to model, a running joke and the game's mascot in waiting |
| 2 | **Prue and Biscuit** | Standing beside trader points on the route map | About 25 to 30 px | Needs two models (a person and a mule). At map size only the hat and the mule's packs will read |
| 3 | **Apex camp** | Teal tents on the shoulder above Act III climbs | 30 to 60 px | No new model: the existing Blender tent recoloured teal. Cheapest of the set |
| 4 | **Hennie's hut** | Near The Great Icefall at the top of Act II on the route map | About 40 px | A building, so more work than its size suggests |
| 5 | **June's juniper tin** | On some resting ledges in Acts I and II (her caches) | 15 to 20 px | The crest won't read at that size; better as a card or relic painting |

### Don't model: 2D only

These appear only on 2D screens today. Their Forge sheets become portraits (`assets/ui/portraits/<id>`) and story or event paintings, not models.

| Character or prop | Where it appears | Why not 3D |
| --- | --- | --- |
| Mags | Opening and sent-down story panels, unlock lines | No 3D scene has the inn's inside or doorstep. If the menu render becomes the inn, a painted Mags in the doorway does the same job |
| Nana June (92) and June in 1966 | Juniper House panels, June's pages, the June crest portrait | Only story panels and page pictures |
| Dez | A Stranded Climber event, unlock line | Event screen only |
| Hennie (the person) | A Mountain Hut event, unlock line | Event screen only; the hut is the 3D candidate, not Hennie |
| Kasia and the Apex climbers | Another Expedition event, unlock line | Event screen only; their tents are the cheap 3D option above |
| Arthur | June's pages, Hennie's stories | Pictures only |
| Biscuit (on its own) | Trader painting | Only needed if Prue and Biscuit go on the map |
| Summiteer's Watch | Card picture | Too small on Jeff's wrist to show in 3D (a few pixels) |

## Step 3: the reference each kept model needs

The turnaround sheets are on Orange's PC from the Stable Diffusion Forge session; the names below are that session's current picks as relayed to me. I haven't seen the images.

| Model | Forge reference | Status | What I need to check on the sheet |
| --- | --- | --- | --- |
| Jeff | `jeff_turnaround_31` | Picked | Helmet or beanie (the game's climber wears a helmet whose headlamp casts a warm pool on the rock in every climb; the lore says beanie), pack colour (teal today), harness, chalk bag |
| Summit register box | `register_box.png` (prompt 11) or `summit_platform.png` (prompt 18) | Not in the relayed queue | Whether Forge has made either; a plain description is enough for a box this size |
| Sent-Down Inn | `inn_exterior_dawn.png` (prompt 14) | Not in the relayed queue | Whether Forge has made it; the roof and sign are what read at map size |
| Gerald (if picked) | Gerald turnaround | Rerunning | Side view for the silhouette |
| Prue and Biscuit (if picked) | Prue and Biscuit turnarounds | Rerunning | Hat and pack outline |
| Hennie's hut (if picked) | `hennie_hut.png` (prompt 17) | Not in the relayed queue | Whether it exists |
| June's tin (if picked) | `juniper_tin.png` (prompt 12) | Not in the relayed queue | Whether it exists |
| Mags, Dez, June | `mags_206`, `dez_turnaround`, `june_1966_turnaround` | Picked | Used for portraits and panels only |

## Rules for building the models

**Jeff (`climber_placeholder.glb`, same file name so nothing else changes)**

- Keep the node names the animator drives: `body`, `head`, `backpack`, `arm_l`, `arm_r`, `forearm_l`, `forearm_r`, `leg_l`, `leg_r`, `shin_l`, `shin_r`. Each limb stays a separate mesh pivoting at the shoulder, elbow, hip or knee (`ClimberAnimator.JOINTS`).
- Keep a lamp lens using `mat_lamp_glow` if he keeps the headlamp (`ClimbLights.headlamp` looks for it).
- About 25k triangles, like today. Shapes that read at 70 px matter most: the orange jacket, the pack, the head silhouette. The watch and Kevin the chalk bag can be simple.
- After the swap: re-render the menu (`build_menu_backdrop.py`), retake the How to play pictures (`--capture-guide-pictures`), and run the climber animation and grounded props tests.

**Props**

- Stand on the ground the same way as the camp kit: origin at the base, and `Grounding.mark` when placed, so the grounded props check covers them.
- Use the shared palette (`blender_source/materials/palette.py`) so the painted look and per-act recolouring work.
- One build script per kit, like the others (`build_*_kit.py`), so models can be rebuilt rather than hand-edited.

## Cheap fixes that don't need Forge

The map's base camp tent and flags are code-drawn shapes. The Blender camp tent (`camp_tent.glb`) could replace the map tent today if the inn isn't wanted there. That's a code change, so it isn't part of this plan.

## Decisions for Orange

1. **Register box at the summit:** put it on the crest of the final climb? I suggest yes.
2. **The inn:** at base camp on the route map, re-rendered into the menu, both, or neither? I suggest the map at least, since the lore makes the inn base camp.
3. **Cameos:** which of Gerald at the Act I base camp, Prue and Biscuit on the map, the Apex tents, Hennie's hut and June's tin? I suggest Gerald and the Apex tents first.
4. **Jeff's head in climbs:** helmet and headlamp (as now) or the lore's beanie? I suggest the helmet in climbs, since its headlamp lights the rock in front of him in every climb.
