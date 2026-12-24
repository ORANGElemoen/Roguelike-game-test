# Architecture (first pass)

Covers the design doc's section 19 asks: concept summary, project structure, systems, and risks and open questions. Anything marked **PROPOSAL** or **ASSUMPTION** is a placeholder for you to confirm or change; it is not a final design decision.

## 1. Concept summary

- Mountain-climbing roguelike deck-builder inspired by Slay the Spire (route choice, deck-building) and Balatro (synergies, multipliers).
- The player is the expedition leader and build-crafter. **The climber climbs automatically**; there are no hand or foot controls.
- A climbing section is a short sequence of **beats** (one significant movement each). Each beat emits events; cards, equipment and relics react to them.
- Four core values: **Grip** (safety), **Stamina** (energy), **Momentum** (combo fuel), **Score** (performance). Score never protects you: a big combo can still fall.
- Death resets the expedition. Single-player first; multiplayer later.
- Presentation (later phases): isometric 3D mountain overview plus a side-on 2.5D climbing view, stylised art.

## 2. Project and scene structure

```
godot_project/
  project.godot                 main scene = scenes/main/expedition.tscn
  scripts/
    sim/                        pure simulation, no nodes
      run_state.gd              RunState: Grip, Stamina, Momentum, Score, multiplier, chain
      climb_event.gd            ClimbEvent: typed event + data
      climb_resolver.gd         ClimbResolver: resolves one beat, emits events
      beat_resolution.gd        BeatResolution: everything that happened on one beat
      encounter_runner.gd       EncounterRunner: runs a route, routes events to cards
      encounter_result.gd       EncounterResult: summary for the result screen
      trigger_context.gd        TriggerContext: what a card can see and change
      trigger_record.gd         TriggerRecord: one trigger-log entry
      trigger_log.gd            TriggerLog: ordered trigger history
    data/
      beat_definition.gd        BeatDefinition (Resource)
      route_definition.gd       RouteDefinition (Resource)
    cards/
      card_definition.gd        CardDefinition (Resource)
      card_trigger.gd           CardTrigger (Resource): event + conditions + effects
      card_manager.gd           CardManager: build, event index, dispatch
      conditions/               TriggerCondition base + ConsecutiveSuccessCondition
      effects/                  CardEffect base + 4 reusable effects
    debug/
      encounter_debug.gd        debug panel (also --autorun headless)
      encounter_report.gd       formats runs as readable text
    expedition/                 pure: map and encounter generation, expedition state
    mountain/                   the 3D route map screen
    main/expedition_game.gd     game flow: map → encounter → map
  resources/
    expedition/                 acts, section patterns, beat pieces (see ROUTE_MAP.md)
    encounters/broken_ridge.tres
    cards/*.tres                Dynamic Climber, Flow State, Summiteer's Watch, Precision Footwork
  scenes/debug/encounter_debug.tscn
  tests/                        plain headless test runner (no GUT)
```

Climbing view (Phase 2): `scenes/climbing/climbing_encounter.tscn` (the main scene until the route map) with `scripts/presentation/` (`climbing_encounter.gd`, `climb_presenter.gd`, `climber_animator.gd`, `follow_camera.gd`) and the encounter UI in `scripts/ui/` (see "Encounter UI" below).

Deck and rewards: `scripts/deck/` (`player_deck.gd`, `deck_preset.gd`, `card_pool.gd`, `reward_generator.gd`, `reward_offer.gd`), `scripts/ui/reward_screen.gd`, `scripts/ui/deck_editor.gd`, `resources/decks/starter_deck.tres`, cards in `resources/cards/` (techniques), `resources/cards/equipment/` and `resources/cards/active/`.

Game flow (21 Dec 2026): `scenes/main/expedition.tscn` is the main scene. `ExpeditionGame` shows the route map (`scripts/mountain/`), swaps in the climbing scene for each section and back. See [ROUTE_MAP.md](ROUTE_MAP.md).

### How the climbing view plays a beat

1. The HUD shows the upcoming beat.
2. `EncounterRunner.step()` resolves it: the outcome, resources, score and card triggers are final at this point.
3. `ClimbPresenter.play_beat()` animates the result along the route `Path3D`. `beat_end_points` lists which curve point each beat ends on, so the path can have extra shaping points.
4. The HUD shows the beat's `state_after` snapshot, the outcome banner and the triggers in order, and flashes the cards that fired.

Animation never feeds back into the simulation. Swapping the procedural `ClimberAnimator` for a rigged model with an `AnimationPlayer` only changes how `set_state()` is implemented.

Animation pass (22 Dec 2026): the climber model has `forearm_l/r` (elbow) and `shin_l/r` (knee) children under its arms and legs, and `ClimberAnimator` hangs the arms, head and pack off `body` at runtime so leaning carries the shoulders. Each beat is one or more reach-and-pull moves driven by `ClimbPresenter` (`drive()` with the move's phase); the climber rises up the route only on the pull (`ClimbPresenter.moves_progress`). States: IDLE (chalks up at the foot), CLIMB/REACH (moves), HANG (waiting on the wall, shakes out a hand), SLIP (foot pops, hangs off one hand, scrambles back), REST (turns round and sits on the ledge), FALL (peels off, tumbles to the ground; the camera follows via `FollowCamera.focus`), DOWN (dazed on his back, sent down), CELEBRATE (jump, arms in a V, fist pump; two jumps when the target is beaten well or at the summit), TOP_SLIP (stumble at the top for a missed points target; if that slip takes the last Grip he falls back over the edge). `ClimbPresenter.moment` (&"slip", &"fall", &"land", &"top_slip") lets the encounter shake the camera and have Jeff speak as it happens. Previews: `documentation/previews/climber_animation` (`scripts/debug/animation_capture.gd`).

## 3. Systems and responsibilities

| Design doc system | Built as | Status |
| --- | --- | --- |
| Resource Manager / Run State | `RunState` | Built |
| Route / Beat Data | `RouteDefinition`, `BeatDefinition` resources | Built |
| Climb Resolver | `ClimbResolver` | Built |
| Encounter Manager | `EncounterRunner` (pure, steppable) | Built |
| Card Manager | `CardManager` | Built (passive triggers) |
| Effect Resolver | `CardEffect` subclasses applied by `CardManager` | Built (4 effects) |
| Combo Manager | Chain and multiplier live in `RunState`; score windows in `ClimbResolver` | Built (basic) |
| Character Presentation | `ClimbPresenter` (moves the climber along the route Path3D), `ClimberAnimator` (climb, reach, hang, slip, rest sit, fall, down, celebrate, top stumble), `FollowCamera` | Built (placeholder animation) |
| Climbing HUD | `ExpeditionHUD` and its components (see "Encounter UI") | Built (redesign, 21 Dec 2026) |
| Decision UI | `DecisionWindowUI` with `HazardPanel`, `ActiveCard`s, the safer-route signpost, the Continue seal and `OutcomePreview` | Built |
| Outcome forecasts | `EncounterForecast` (runs a choice on `EncounterRunner.fork()`) | Built |
| Reward Manager | `RewardGenerator` + `RewardOffer` (scripts/deck), `RewardScreen` (ui) | Built (see "Deck, rewards and the card pool") |
| Deck / build screen | `PlayerDeck`, `DeckPreset`, `CardPool` (scripts/deck), `DeckEditor` (ui) | Built |
| Mountain Map Manager | `MountainMapGenerator`, `MountainMap`, `MapNode`, `ExpeditionState` | Built (21 Dec 2026) |
| Encounter generation | `EncounterGenerator` from `SectionPattern`s and `BeatPiece`s, test-climbed by `EncounterRunner` | Built |
| Route map screen | `MapScreen`, `MountainView`, `MountainShape`, `MapMarkerLayer`, `MapTopBar`, `MapLegend`, `MapIcon` | Built |
| Map events | `MapEventLibrary`, `MapEventDefinition`, `MapEventChoice`, `MapEventOutcome`, `MapEventVisit` (scripts/events), `EventScreen` + `EventArt` (ui) | Built (22 Dec 2026, see "Map events" in DESIGN_DECISIONS.md) |
| Game flow | `ExpeditionGame` (map → encounter → map; carry-over; end screen) | Built |

### The rule that matters most

The simulation decides; presentation only plays the result back. `EncounterRunner` has no nodes and no animation. A future climbing scene listens to `beat_resolved(resolution)` and animates the climber from the `BeatResolution` (outcome, deltas, triggers). Changing animations can never change outcomes, and the whole simulation runs in tests without a 3D scene.

### Event flow for one movement beat

```
movement_started
hazard_encountered → hazard_avoided | hazard_hit        (hazard beats)
stamina_changed, grip_changed
movement_failed                                         (slip or fall: stops here)
movement_succeeded   ← the scoring pass: all scoring cards resolve here, left to right
momentum_changed, score_awarded                         (commit)
```

Rest beats emit `movement_started`, `rest_started`, then resource changes. The section ends with `section_completed` + `score_awarded` (completion points) or `section_failed`.

### Strict left-to-right card resolution (decided 21 Dec 2026)

Card order is a build mechanic, like Balatro's Jokers. `CardManager` resolves every event like this:

1. Every card listening for the event resolves in build order, left to right. Within a card, triggers run in the order listed.
2. Effects read and change live values: the movement's pending Momentum and points, the score multiplier, Grip and Stamina. The next card sees what the cards before it did. With a base of 5 Momentum on a difficult third success, `Flow State → Dynamic Climber` gives 5 × 2 + 10 = 20, and `Dynamic Climber → Flow State` gives (5 + 10) × 2 = 30.
3. After the pass, the movement commits: Momentum gained = pending Momentum, and points awarded = pending points × the multiplier.
4. An effect can raise a follow-up event: `ChangeGripEffect` raises `grip_changed`. Follow-ups wait until every card has had its turn on the current event, then resolve in the order raised, each with its own left-to-right pass (breadth-first).
5. Safeguards: a chain stops at `MAX_CHAIN_DEPTH` (4) follow-ups deep or `MAX_TRIGGERS_PER_CHAIN` (64) triggers, and the trigger log gets one "chain stopped" note.
6. The trigger log numbers every trigger and shows before → after values, e.g. `5. Flow State on movement_succeeded: Momentum x2 (15 → 30)`.

Players reorder cards with ▲ ▼ in the debug panel, or by pressing a card's number and then ← → in the climbing view. In code, use `CardManager.move_card()` or `set_order()`.

Difficult and perfect are no longer separate events: they are conditions (`BeatFlagCondition`) on `movement_succeeded`, so every scoring card shares one ordered pass. Event numbers 8, 9, 10 and 12 are retired.

### Decision windows and active cards

`EncounterRunner` opens a `DecisionWindow` before the climb, before each hazard beat and after each resting ledge (decision 8). While it's open the player may do one thing (decision 23): play one of up to three active cards taken into the section, each once per section (decision 22), or take the safer route at a hazard (decision 9). Then they call `continue_climb()`. `step()` and `run_to_end()` continue past any open window, so code that ignores windows still works.

- Active cards are `CardDefinition`s with category ACTIVE, `play_windows` flags, a Momentum or Stamina cost (decision 24) and `play_effects`. Playing one pays the cost, applies its effects, then raises `active_card_played` so passive cards can react, left to right.
- **Calculated Risk** (10 Momentum; before the climb or at a hazard): cancels the next hazard (decision 29).
- **Adrenaline Rush** (15 Stamina; any window): +20 Momentum now.
- **Last Push** (20 Momentum; hazard or resting ledge): the next movement's points x2, applied after its card pass.
- **Safer route:** normal Stamina and Grip costs, no hazard damage, half the base points (times the multiplier), no Momentum, no scoring pass, and the chain is kept: neither broken nor extended.

On The Broken Ridge with the default build, the Loose Rock choice now spans three results: do nothing and slip (385), take the safer route (698), or play Calculated Risk (960).

PROPOSALS: the costs, which windows each card allows, and "one action per window" covering the safer route too. If the route's first beat is a hazard, only the before-climb window opens.

### Encounter UI (redesign brief, 21 Dec 2026)

Inspired by the hierarchy and feel of Slay the Spire and Balatro; none of their art, layouts or branding is used. Everything is drawn in code (no image assets apart from two OFL fonts), so it scales cleanly: the project uses `canvas_items` stretch with `expand` aspect, laid out for 1280x720 and checked at 1280x800, 1600x900 and 1920x1080.

| Component | Script | What it does |
| --- | --- | --- |
| ExpeditionHUD | `ui/expedition_hud.gd` | The CanvasLayer that composes everything below and routes beat feedback. Shows values handed to it; never changes the simulation. |
| TopHud | `ui/top_hud.gd` | The top band: header, two bars, Momentum, combo, plus chips for a ready hazard ward or a boosted next move. |
| EncounterHeader | `ui/encounter_header.gd` | Encounter name, act and section (placeholders until the map exists), route progress pips by beat type; the next beat pulses when it is a hazard. |
| ResourceBar | `ui/resource_bar.gd` | Grip or Stamina: icon socket, segmented bar, animated value, delta chip, ghost preview of a choice. |
| MomentumDisplay | `ui/momentum_display.gd` | Amber gem, pulse when Momentum rises, previewed value. |
| ComboDisplay | `ui/combo_display.gd` | Score and the multiplier plaque with chain length; punch when the multiplier rises; previews. |
| PassiveCardRow | `ui/passive_card_row.gd` | The build in true left-to-right order, numbered, with arrows; hover inspects ("resolves 2 of 4, after X, before Y"); drag or keys reorder, only between encounters; lock shown while climbing. |
| DecisionWindowUI | `ui/decision_window_ui.gd` | The decision window (the simulation's window is the `DecisionWindow` class, hence the name): header ribbon, panels, the hand, hover / select / confirm, play animation. |
| HazardPanel | `ui/hazard_panel.gd` | What's ahead: hazard illustration, heading, one-sentence danger with its damage, and what doing nothing costs. |
| ActiveCard | `ui/active_card.gd` (on `ui/card_view.gd`) | Illustrated card: art, name, cost gem, effect, where it can be played, key, affordability with the reason on a ribbon. `CardView` is shared with the passive row at compact size. |
| OutcomePreview | `ui/outcome_preview.gd` | With nothing focused: how each choice plays out on the next move. With an option focused: its cost now, the next move's outcome, Grip, Stamina, Momentum, points, combo, the rest of the section with no more choices, and the difference from doing nothing. Confirm plaque when selected. |
| Others | `signpost_view.gd`, `continue_seal.gd`, `choice_tile.gd`, `info_panel.gd`, `plaque_button.gd`, `next_move_plate.gd`, `trigger_ticker.gd`, `feedback_layer.gd`, `card_art.gd`, `hud_icon.gd`, `ui_style.gd` | Safer route as a trail signpost (a route choice, not a card), the Continue medallion, shared tile behaviour and panels, the next-move plate, the numbered trigger chain, popups / sparks / orbs / shield rings next to the climber, code-drawn card art and icons, palette and fonts. |

**Previews are exact.** `EncounterRunner.fork()` copies the encounter at its current point (resources, build order, window, used cards). `EncounterForecast.make(runner, choice, card)` applies a choice to the fork and plays the next movement and the rest of the section with no further choices. The simulation has no randomness, so the preview is what will happen; nothing is hardcoded. These were the only simulation changes: `RunState.copy()`, `CardManager.copy()`, `DecisionWindow.copy()`, `EncounterRunner.fork()` and `has_started_climbing()`, plus `wards` and `points_factor` in `RunState.snapshot()`. No calculation changed; the three smoke runs give the same results as before (385, 960 with Calculated Risk, 698 with the safer route).

**Flow.** The simulation applies a choice first, then the UI animates what already happened: the played card flies to the climber, then the effect lands (ring, sparks, popups), passive reactions fire in order (the card flashes, an orb carries its effect to the climber, the ticker numbers the chain).

**Reordering.** `climbing_encounter.gd: can_reorder()` allows it before the first beat resolves and after the section ends. Before the climb the running encounter takes the new order at once (nothing has resolved), so the window's previews update; after the section it applies to the next climb.

### Card data model

A card is a `CardDefinition` resource with a list of `CardTrigger`s. A trigger is **event type + conditions + effects**. The starter cards all listen on `movement_succeeded`:

- Dynamic Climber: if `BeatFlagCondition(difficult)` → `AddPendingMomentumEffect(10)`
- Flow State: if `ConsecutiveSuccessCondition(every_nth = 3)` → `MultiplyPendingMomentumEffect(2)`
- Summiteer's Watch: if `ConsecutiveSuccessCondition(min_count = 2)` → `AddScoreMultiplierEffect(0.5)`
- Precision Footwork: if `BeatFlagCondition(perfect)` → +5 Momentum, +15 points

Reusable effects: add or multiply pending Momentum, add or multiply pending points, add or multiply the score multiplier, and change Grip or Stamina (these raise follow-ups). Conditions: `ConsecutiveSuccessCondition`, `BeatFlagCondition`, `ResourceThresholdCondition`. New cards are made in the Inspector by combining these; a new *kind* of effect is one small script extending `CardEffect`.

**Event type numbers are saved in the .tres files.** Never renumber `ClimbEvent.Type`; add new types at the end.

### Deck, rewards and the card pool (21 Dec 2026)

Rules in [DESIGN_DECISIONS.md](DESIGN_DECISIONS.md#deck-rewards-and-the-card-pool-built-21-december-2026). None of this touches the simulation: the encounter still receives an ordered `Array[CardDefinition]` build and up to three actives.

| Piece | Script | What it does |
| --- | --- | --- |
| CardPool | `deck/card_pool.gd` | Loads every `CardDefinition` under `resources/cards` (sub-folders too). A new card is just a new `.tres`. |
| DeckPreset | `deck/deck_preset.gd` | A starting deck resource (build order, actives, Supplies). Specialities will each be one. |
| PlayerDeck | `deck/player_deck.gd` | Owned cards, the build (≤ 3 techniques + one item per Hands / Feet / Pack slot, one ordered row), the climbing deck `actives` (≤ 10), the bench and Supplies. `draw_hand(seed)` deals a section's hand of 6 (seeded, kept in deck order). `add_card`, `take` (equipment swaps in place), `bench_card`, `move_in_build`, `build_cards()`, `active_cards()`, `validate()`, `to_dict()` / `from_dict()`. |
| RewardGenerator | `deck/reward_generator.gd` | Seeded offer from an `EncounterResult`: tier from score, rarity odds, 3 unowned cards with at most 2 of a kind, Supplies. `apply_choice()`. |
| RewardScreen | `ui/reward_screen.gd` | Pick 1 of 3 or the Supplies cache; shows where each card would go. |
| DeckEditor | `ui/deck_editor.gd` | Build row with empty sockets, Hands / Feet / Pack plates, hand, scrolling bench, full-size detail panel with the action. |

`CardDefinition` gained `equipment_slot` (Hands 1, Feet 2, Pack 3; saved in .tres, never renumber). Cards without a hand-drawn scene get a generated emblem in `CardArt` (`EMBLEMS`), and their accent comes from their palette.

**Hooks for the run flow (map → encounter → reward → map).**

```gdscript
# Before an encounter: feed the loadout in.
encounter.deck = run_deck                      # PlayerDeck; or set cards / active_cards yourself
# After it: the scene emits encounter_ended(result: EncounterResult).
encounter.standalone_rewards = false           # the map shows the reward instead:
var screen := RewardScreen.new()
canvas_layer.add_child(screen)
screen.show_rewards(run_deck, result, run_seed)
var choice: Dictionary = await screen.finished # {card, supplies, place, text}; already applied
# Between encounters, e.g. a Deck button on the map:
var editor := DeckEditor.new()
canvas_layer.add_child(editor)
editor.open(run_deck)
var changed: bool = await editor.closed
```

`screen.deck_requested` fires when the player presses D on the reward screen; open the editor on a layer above it. A failed section's offer is empty, so `show_rewards` emits `finished` at once.

When the climbing scene runs on its own it does all of this itself: it builds a `PlayerDeck` from the starter preset, D opens the editor before the first move (closing it restarts the not-yet-started climb with the new loadout) or after the section, and a completed section shows the reward. `--smoke` and `--capture` keep the scene's fixed exported build so their numbers stay comparable (385 / 960 / 698); `--smoke --deck` uses the starter deck.

The passive row overlaps its cards when the build is longer than 1240 px (up to 11 cards), like a fanned hand.

**Hand and drag to play (21 Dec 2026).** The scene deals `deck.draw_hand(hand_seed)`; the expedition sets `hand_seed` from `ExpeditionAutopilot.hand_seed(expedition, node)` so the game and the autopilot deal the same hand. `DecisionWindow.plays` counts cards played in a window (`MAX_PLAYS` 2); `acted` is now true once the plays are used or the safer route is taken. In the UI, `ActiveCard` starts a Godot drag (`play_drag_enabled`), and `DecisionWindowUI` has a `DropZone` above the hand that only catches the mouse during a drag and calls `drop_play(id, at)`, which goes through the same confirm path as a key or a click. `godot -- --capture-hand=<folder>` sends a real mouse drag through `Input` and fails if the card wasn't played.

### Audio (21 Dec 2026)

`scripts/audio/` holds all of it; no screen calls audio itself.

- **AudioManager** (autoload `Audio`) plays music (two players crossfading, plus an optional synced `_layer` stem that fades in with Momentum), ambience (a bed per act plus a weather layer), stings, and pooled one-shot sounds. It looks for `res://assets/audio/<key>.mp3` (or `.ogg`/`.wav`; variants `<key>_01`, `_02` ...) and falls back to **PlaceholderSynth**, which makes every sound in code. Music and ambience placeholders are built on a worker thread at start. Buses: `Music`, `SFX` and `Ambience` (sends into SFX), created only if the bus layout lacks them; `AudioManager.set_bus_volume(bus, 0..1)` is there for settings sliders.
- **AudioDirector** (child of the autoload) watches the tree. Nodes are matched by class name and signal, so a screen that changes only loses its sound, never crashes:
  - buttons and PlaqueButtons: hover, click; text with back/close/cancel/quit plays `ui_back`, text with save plays `ui_save`; sliders: `ui_slider_tick`
  - CardView and ChoiceTile: `card_hover`, `card_pickup`, `card_reorder`; a played active card: `card_drop_play`
  - map: marker hover `map_hover`, route confirmed `route_chosen` then `trail_footsteps`; a new act `act_change`; arriving at a camp or cache `grip_restored` + `stamina_restored`; Supplies spent `buy`
  - reward screen: `reward_popup` when it opens, `card_picked` or `coins` for the choice; trader opens `coins`; deck editor opens `card_shuffle`
  - climb: shuffle and draw as the section opens; each beat (ClimbPresenter.beat_started) plays a hand/tool sound for the act's terrain (rock `grab_rock`, ice `ice_axe` + `crampon_step`, ridge `grab_rock` + `crampon_step`), `pullup_grunt` on difficult moves, `rope_clip` every third move, the hazard by name (rock `rockfall`, ice/snow/crevasse/cornice `ice_crack`, wind `wind_gust`; quieter when warded), `slip_scrape` + `grip_lost`, `fall_rope_whip`, `stamina_restored` on ledges; after the beat, one `trigger_tick` per card in the chain rising two semitones each, `score_tick`s, `score_mult_hit` or `combo_big` (4+ triggers), `momentum_gain`; each rise of the multiplier (`ComboDisplay.multiplier_stepped`) rings `score_mult_hit` a semitone higher than the last (Stage 6); the count passing the target plays `target_reached`, a quarter past `combo_big` + coins, twice it (SMASHED) `combo_big` low and full + `target_reached` an octave up + coins; `stamina_low_breath` loops under 25% Stamina; the section end plays `target_reached`/`target_missed`, `run_failed` or, on the last major challenge, `summit_reached`
  - music: a scene whose path contains "menu" gets `menu_theme`; the map plays `map_actN` (`rest_camp` while standing at a rest camp); climbs play `climb_actN`, major challenges `challenge_actN`; ambience `amb_actN` with `weather_snow` (fresh snow, cold snap) or `weather_storm` (whiteout, high winds)
- `-- --audio-log` prints every sound and music change, marking placeholders. `tests/unit/test_audio.gd` checks that every file named in AUDIO_PROMPTS.md has a placeholder and that real files replace them.

### Art and scenery (art upgrade, 21 Dec 2026)

Presentation only; the simulation never reads any of it.

- `scripts/presentation/act_mood.gd` (`ActMood`): the look of each act, keyed by `ActDefinition.id`: procedural sky with a sun disc, sun and a soft cool fill light, AgX tonemapping, depth haze, glow, SSAO (Forward+ only; the Compatibility renderer ignores it) and light colour grading. Act I is a warm golden afternoon, Act II a crisp blue glacier, Act III a deep sky with a rosy horizon. No act (the authored Broken Ridge) gets Act I.
- `scripts/presentation/scenery_stage.gd` (`SceneryStage.dress(scene, act)`), called by `climbing_encounter.gd` after `RouteStage`: applies the mood, swaps the flat ground for a faceted ground with hills, rings the scene with four far ranges and scatters pines and boulders (Act I), ice blades and snowy boulders (Acts II and III) beside and far behind the wall, never between the camera and the face. It recolours `mat_cover` (moss / snow), `mat_ground` and `mat_far_rock` per act. `RouteStage` now mixes three cliff variants and leaves `mat_cover` to `SceneryStage`.
- `MountainView` (the route map) uses the mood of the act the climber is in, a ring of far ranges, a muted plain and MultiMesh scenery: pines on Act I's forest patches (`MountainShape.cover_at`, the same rule as the mesh colours) and around the foot, ice blades and boulders higher up. Scenery keeps 0.95 units from route points and 0.55 from trails.
- `MenuArt` draws the Blender-rendered menu layers (`assets/ui/menu/*.webp`) as Sprite2Ds (not Controls, which Godot snaps to whole pixels and which made the layers shake) with mouse parallax through a frame-rate independent spring (`MenuArt.smooth_damp`) and a slow sway, code clouds between the massif and the forest, motes in front and a soft shade behind the title. Without the images it falls back to the old code-drawn picture.
- Screenshots of all of it: `godot --path godot_project --resolution 1280x720 -s res://scripts/debug/art_capture.gd -- --out=<folder> --seed=7` (menu, map in each act, a climb in each act, the Broken Ridge). Forward+ needs Vulkan; on a server, Mesa's lavapipe works under `xvfb-run -a`.

### Lighting, effects and weather (effects pass, 22 Dec 2026)

Code and shaders, plus a first batch of Blender props added afterwards (camp kit and ice kit: the modelled lantern, base camp, Act II ice and Act III cornices). Details, tuning knobs and the Blender job list are in `documentation/EFFECTS.md`.

- `scripts/presentation/effects/`: `GraphicsQuality` (the Graphics setting, Low / Medium / High), `ProceduralTextures` (noise, sprites and foliage drawn in code), `SurfaceFX` (swaps the kit's `mat_sandstone*`, `mat_rock_grey`, `mat_cover`, `mat_ground`, `mat_bark` for shaders), `FoliageKit` (fractal trees, ferns, vines), `WeatherFX` (snow, motes, wind streaks, spindrift, mist, ground fog), `ClimbLights` (headlamp, lanterns), `EffectsRig` (the climbing view's "Effects" node that puts it together and runs gusts and flicker).
- Shaders in `assets/shaders/`: `rock_surface` (carved beds and joints by parallax occlusion, crack shadows traced toward the sun, moss and snow), `ground_surface`, `bark_surface`, `foliage_card` (alpha cut-out, sway), `soft_particle`.
- `SceneryStage.dress` ends with `FoliageKit.decorate` and `EffectsRig.install`. `ActMood.make_environment(mood, fog_scale, climb)` reads the Graphics level: SSAO, SSIL, volumetric haze (climb only) and the sun's size for soft shadows. Snowfall moved from `RouteStage` to `WeatherFX` (same node name, `Camera/Snowfall`).
- Screenshots: `godot --path godot_project --resolution 1280x720 -s res://scripts/debug/effects_capture.gd -- --out=<folder> --levels`.

### Mountain scale (22 Dec 2026)

Orange asked whether the climbs feel like scaling one continuous huge mountain range; they didn't (each section was a short wall on flat ground). Presentation only, no simulation change.

- `scripts/presentation/mountain_backdrop.gd` (`MountainBackdrop.build`, called by `SceneryStage.dress` in place of the old flat ground and distant-range ring). The wall becomes the prow of a buttress: the face is filled out to arêtes on both sides that turn back (`ARETE_TURN`), and carries on about 30 m below the climb (`FACE_BOTTOM`). The climb starts on a bivouac ledge made of two scaled `ledge_rest` pieces; the foot lantern and the base camp (`ClimbLights.base_camp`) stand on it. Below it, the section just climbed: a fixed rope (`FixedRope`) past two small ledges to last camp, whose lantern still glows (`LastCampGlow`). Above the crest, a shoulder topped with the act's cover, then the next step of cliff (`UpperMountain`) and the massif. Far below, a cloud sea (`assets/shaders/cloud_sea.gdshader`, two layers) over a valley floor, and two rings of distant ranges. Per act (`ACTS`): the higher the act, the lower the clouds and the shorter the distant peaks, so Act I looks up at the range and Act III looks down on it.
- Standing surfaces: `build` returns the triangles of the bivouac ledge and the shoulder (also kept as the backdrop node's `standing_faces` meta). `SceneryStage._scatter`, `FoliageKit` trees and ferns and the end-of-wall shrubs check `SceneryStage.on_ground` so nothing is placed over the drop.
- Haze below the climb: `ActMood.DROP_FOG_HEIGHT` / `DROP_FOG_DENSITY` (height fog, climb only, every Graphics level) and the volumetric fog bank, moved from the ground to just under the start ledge (`EffectsRig._build_weather`).
- Camera (`FollowCamera`): offset `(5.0, 3.8, 8.6)`, look `(1.0, 0.1, 0.0)`, field of view 54 (was `(2.2, 1.4, 8.5)`, `(0.6, 1.0, 0)`, 50): off to the side and above, looking across and down the face, so rock runs off the top and bottom and the drop shows past the arête.
- Test: `run_flow_tests.gd` scenario `every_climb_hangs_high_on_the_mountain` (each act and the Broken Ridge). Screenshots: `godot --path godot_project --resolution 1280x720 -s res://scripts/debug/scale_capture.gd -- --out=<folder> --art-seed=7` (start, partway and top of a climb in each act, and the Broken Ridge). Previews in `documentation/previews/mountain_scale/{before,after}`.

### How to play pictures (22 Dec 2026)

Orange asked for in-game screenshots in every section of the How to play guide, to explain each one visually.

- Every page (`TutorialPages.guide`) has a 16:9 picture, `assets/ui/how_to_play/<page id>.webp`, beside its text. `TutorialPages.PICTURE_MARKS` names the numbered marks on each picture and what the key under it calls them; where each mark sits is in `assets/ui/how_to_play/pictures.json` (rects in fractions of the picture), loaded by `TutorialPages.picture(id)`.
- `scripts/tutorial/guide_picture.gd` (`GuidePicture`) draws the picture, a numbered badge on each mark and the key; pointing at a badge, a mark or a key line lights that mark up and dims the rest. `HowToPlayPanel` puts it to the right of the text (47% of the page width; the panel grew to 1232 x 680 at most) and shows it bigger over the whole panel on a click or **V** (**V**, **Esc**, **Enter** or a click go back; **↑ ↓** keep paging in the big view).
- The pictures are made by `scripts/debug/guide_picture_capture.gd` (`-- --capture-guide-pictures=<folder>`): it plays a normal run on the guided seed and stops at each moment (map, mid-climb, hazard window, resting ledge, top out, rewards, deck editor, a trader, the pause menu), takes the marks' rects from the live UI, and writes a check copy with the marks drawn into the folder. Rerun it after a UI or art change, then `godot --headless --import`.
- Tests: `test_tutorial.gd` `test_every_guide_page_has_a_picture_with_its_marks`; `run_tutorial_flow_tests.gd` checks every page shows its picture, the picture doesn't cover the text, and V/click/Esc on the big view. Previews: `-- --capture-guide=<folder> --guide-enlarge`, in `documentation/previews/guide_pictures/{before,after}`.

## 4. Resolution rules (all PROPOSALS, numbers are placeholders)

- **Deterministic.** No dice. Outcomes come from resources, beat data, preparation and cards, as the doc asks.
- **Costs:** each movement costs its Stamina and Grip. Missing Stamina is paid in Grip, point for point (exhaustion).
- **Hazards:** a hazard not avoided costs its severity in Grip and counts as a **slip**: the movement scores nothing, earns no Momentum and breaks the chain. A hazard ward (stand-in for Calculated Risk) cancels one hazard.
- **Fall:** Grip at 0 is a fall. The section fails and stops. (The doc leaves the full failure model open.)
- **Perfect movement:** the beat allows it, no hazard hit, Stamina before the move was at least twice its cost, and Grip after the move is at or above the beat's threshold. Adds a 50-point bonus (doc table lists perfect as 50).
- **Score:** awarded = (base points + bonuses) × current multiplier. Section completion = completion points × multiplier.
- **Chain:** consecutive successes count up; rests neither extend nor break it; a slip or fall resets the count and the multiplier to x1.0.
- **Trigger order:** strict left to right, Orange's decision of 21 Dec 2026 (see above).

With these numbers The Broken Ridge with no cards scores 310 and ends at Grip 62 / Stamina 72 / Momentum 25. With the four cards in their default order and a hazard ward it scores 960 at a peak multiplier of x2.5; without the ward, the Loose Rock slip resets the chain and it scores 385. So the hazard decision already changes the result.

## 5. Testing

`test_card_pool.gd` (every card loads with a unique id, is well formed for its kind, and plays The Broken Ridge to the end; specific checks for Chalk Up, Steady Breathing, Hazard Reader, Sticky Gloves, Guide Rope), `test_player_deck.gd` (starter make-up and order, slot and hand limits, equipment swaps in place, bench, no duplicates, reorder, save round trip) and `test_rewards.gd` (tiers and Supplies, three unowned distinct cards, kind mix, same seed same offer, rarer cards for better scores, failed sections, apply). Screenshots of the deck editor and reward screen: `godot -- --capture-deck=<folder>`.

`tests/unit/test_expedition.gd` (13 tests) checks the map (same seed same mountain, everything reachable, trails climb one row and never cross, kind rules), that every generated section passes its test climb and is deterministic, that generation never changes the templates, the Broken Ridge set piece, the carry-over rules, camps, falls, the summit and whole autopilot expeditions. `godot --headless -- --smoke-expedition --seed=N` plays a whole expedition through the real map and climbing screens at 20x. `--capture-map=<folder>` saves map screenshots.

`tests/unit/test_forecast.gd` checks that forecasts match the real play exactly (Calculated Risk, the safer route, the whole section), that they never change the real encounter, that unaffordable cards give their reason, and that a fork keeps the build order and used cards. Screenshots: `godot -- --capture=<folder>` (see README).

Plain headless runner, no plugin: `godot --headless --script res://tests/run_tests.gd` (run `godot --headless --import` once first so class names register). `godot --headless -- --smoke` also plays the climbing view at 20x speed and fails if it doesn't finish or the climber doesn't reach the end of the path. 38 tests cover RunState, card order (both of Orange's arrangements, multiplier and points order, reordering, follow-ups, both chain limits, the numbered log), the resolver rules and event order, each card, the Momentum Machine chain and totals, build order, failure and stepping. Chosen over GUT to keep the repo dependency-free; switching to GUT later is easy because tests are plain methods.

## 6. Technical risks

- **Hand-edited enums in .tres.** Renumbering `ClimbEvent.Type`, `CardDefinition.Category` or `Rarity` silently breaks saved cards. Mitigated by fixed values and comments.
- **Long chains.** Follow-up events are capped by depth and trigger count. The limits (4 and 64) are guesses to tune once real relics exist.
- **Balance numbers live in data**, so rebalancing changes the expected totals in `test_encounter_runner.gd`. Those tests are meant to be updated on purpose.
- **Animation sync.** The presentation will play back beats after they resolve. Decision windows will need the runner to pause between steps; the steppable API is there for that.

## 7. Open questions hit while building

Beyond doc section 16:

1. Does a slip (hazard hit without falling) reset the score multiplier, or only the consecutive count?
2. What spends Momentum? Nothing does yet; it only grows.
3. Do Grip and Stamina carry over between sections, and do rests cap at max?
4. Should completion points use the multiplier?
5. Is Summiteer's Watch equipment, a passive card or a relic? (Set to equipment for now.)
6. How does Calculated Risk work exactly: cancel one hazard (current stand-in), or reduce its severity?
7. Should "perfect" depend on Stamina reserve and Grip as proposed, or on something the player controls more directly?
