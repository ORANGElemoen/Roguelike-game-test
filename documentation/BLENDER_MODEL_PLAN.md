# Blender model plan: what gets modelled and where it shows

Written 22 December 2026, before any modelling, from the game as it is on main (983b0fa) and the lore bible ([LORE.md](LORE.md)). Orange's ask: get the whole picture of where the game is 3D first, so we only model what actually shows up in the 3D game, then wire the models in once the Forge art is done.

The live, editable copy is the Claude Doc "Blender model plan for Summit Tally".

## The short version

- **Only two places are live 3D:** the climbing view and the route map. The main menu is a Blender render saved as four flat pictures. Every other screen is 2D: paintings, portraits and panels.
- **One character must be modelled: Jeff.** He is the climber in every climb, on the map and in the menu render.
- **Every other character is 2D only today.** Mags, June, Dez, Hennie, Prue, Biscuit, Gerald, Kasia and the Apex lot appear only on story panels, event and trader screens and portraits. Their Forge sheets become portraits, not models, unless Orange picks one of the new 3D moments below.
- **Two props have a real 3D home:** the summit register box (at the top of the final climb) and the Sent-Down Inn (at base camp on the map, and in the menu render). Orange picked both on 22 December 2026 (see Decisions).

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

The map's base camp tent is a code-drawn shape, now only the fallback behind the inn. The flags on climbed points were code-drawn too; since 23 December 2026 they are a Blender model (`map_flag.glb`, built by `blender_source/props/build_map_flag.py`, see ASSET_AUDIT.md).

## Decisions (Orange, 22 December 2026: "Go with your picks")

1. **Register box at the summit:** yes. It stands on the shoulder beside where Jeff tops out on the final climb (the Act III major challenge).
2. **The inn:** on the route map at base camp, in place of the drawn tent. The menu render stays as it is.
3. **Cameos:** Gerald by the Act I base camp tent and the Apex tents come first. Prue and Biscuit, Hennie's hut and June's tin are not being built for now.
4. **Jeff's head in climbs:** he keeps the helmet and headlamp.

## Built so far

Built 22 December 2026 by `blender_source/props/build_lore_kit.py` from the lore descriptions (no Forge art needed). Previews: `documentation/previews/lore_kit.png`, `sent_down_inn.png`, and the in-game before and after pictures in `documentation/previews/lore_props/`.

| Model | File | Where it is wired in | Notes |
| --- | --- | --- | --- |
| Summit register | `assets/props/summit_register.glb` | `SceneryStage._summit_register`, only on the last climb (`climbing_encounter.summit_climb`, set by `ExpeditionGame` for `map.summit()`) | A red tin box with a lid, hinges, a hasp and a paper label, chained to an iron stake, on a cairn of four flat stones. Stands about 1 m to Jeff's right and a step back from the lip, so the camera sees it beside him. On the summit climb the cornices keep 4.8 m clear of the top (2.6 m elsewhere), so the camera sees the register beside Jeff. Any rock or shrub that would poke into it is cleared |
| Sent-Down Inn | `assets/props/sent_down_inn.glb` | `MountainView` (`INN`, `INN_SCALE` 0.17, `INN_OFFSET`, `INN_YAW`), at base camp | Stone ground floor, half-timbered upper storey, slate roof, chimney, lit windows, porch, a bench by the door and the hanging sign with a chalk tally. The map's pines keep clear of it. The drawn tent is only a fallback if the file is missing |
| Apex tents | `assets/props/apex_tent.glb` | `SceneryStage._apex_camp`, every Act III climb except the summit climb | Teal domes with a white band, crossing poles, a vestibule and short guy lines. Two or three on the shoulder behind the crest, at least 3.6 m to the side of where Jeff tops out, with room between them |

Checked by the flow test `every_prop_stands_on_the_ground` (the register on the summit climb, the tents in Act III, nothing clipping them, the inn clear of the climber and the base camp badge) and by `scripts/debug/lore_capture.gd`.

## Jeff and Gerald (23 December 2026)

Built from the Forge sheets in `concept_art/characters/` (`jeff_turnaround.png`, the `jeff_turnaround_31` pick; `jeff_head_neutral.png` and `jeff_head_joyful.png`; `gerald_sheet.png` and `gerald_standing.png`).

| Model | File | Where it shows | Notes |
| --- | --- | --- | --- |
| Jeff | `assets/characters/climber_placeholder.glb` (same name), built by `build_climber_placeholder.py` | Every climb, the route map, the menu crag (re-rendered) and the How to play pictures (retaken) | The sheet's rust-orange jacket, brown cargo trousers, dark gaiters, tan gloves and canvas pack; the head studies' beard, moustache and teal helmet. He keeps the helmet and headlamp (Orange's pick), and the lens still uses `mat_lamp_glow`. Kevin the chalk bag on his left hip and June's brass watch on his left wrist. Same node names, joints and sizes, so the animation is unchanged |
| Gerald | `assets/characters/gerald.glb`, built by `build_gerald.py` | By the base camp tent at the start of every Act I climb (`SceneryStage._gerald`) | Sitting up like a sentry with a stolen biscuit, turned a little towards the camera. Kept clear of Jeff's start, the tent, stove, rope, lanterns and the wall; ferns or shrubs that would poke into him are cleared |

The flow test `every_prop_stands_on_the_ground` checks Gerald too: there in Act I (and on The Broken Ridge) only, standing on the ledge, clipping nothing and leaving Jeff room. Before and after pictures: `documentation/previews/jeff_gerald/`.
