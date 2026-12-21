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
  project.godot                 main scene = scenes/debug/encounter_debug.tscn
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
  resources/
    encounters/broken_ridge.tres
    cards/*.tres                Dynamic Climber, Flow State, Summiteer's Watch, Precision Footwork
  scenes/debug/encounter_debug.tscn
  tests/                        plain headless test runner (no GUT)
```

Climbing view (Phase 2): `scenes/climbing/climbing_encounter.tscn` (main scene) with `scripts/presentation/` (`climbing_encounter.gd`, `climb_presenter.gd`, `climber_animator.gd`, `follow_camera.gd`) and `scripts/ui/climb_hud.gd`.

Planned (not built yet): `scenes/mountain/` (route map), `scenes/ui/` (decision windows, reward screen), `scenes/main/` (game flow).

### How the climbing view plays a beat

1. The HUD shows the upcoming beat.
2. `EncounterRunner.step()` resolves it: the outcome, resources, score and card triggers are final at this point.
3. `ClimbPresenter.play_beat()` animates the result along the route `Path3D`. `beat_end_points` lists which curve point each beat ends on, so the path can have extra shaping points.
4. The HUD shows the beat's `state_after` snapshot, the outcome banner and the triggers in order, and flashes the cards that fired.

Animation never feeds back into the simulation. Swapping the procedural `ClimberAnimator` for a rigged model with an `AnimationPlayer` only changes how `set_state()` is implemented.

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
| Character Presentation | `ClimbPresenter` (moves the climber along the route Path3D), `ClimberAnimator` (climb, reach, slip, rest, fall, celebrate), `FollowCamera` | Built (placeholder animation) |
| Climbing HUD | `ClimbHUD`: section info, Grip/Stamina bars, Momentum, combo, score, upcoming beat, card row, trigger feed, outcome banner | Built |
| Decision UI | Active-card and hazard windows | Not built (Phase 3/4). `RunState.hazard_wards` is a stand-in for Calculated Risk |
| Reward Manager | | Not built (Phase 4) |
| Mountain Map Manager | | Not built (Phase 5) |

### The rule that matters most

The simulation decides; presentation only plays the result back. `EncounterRunner` has no nodes and no animation. A future climbing scene listens to `beat_resolved(resolution)` and animates the climber from the `BeatResolution` (outcome, deltas, triggers). Changing animations can never change outcomes, and the whole simulation runs in tests without a 3D scene.

### Event flow for one movement beat

```
movement_started
hazard_encountered → hazard_avoided | hazard_hit        (hazard beats)
stamina_changed, grip_changed
movement_failed                                         (slip or fall: stops here)
movement_succeeded
difficult_movement_succeeded                            (difficult beats)
perfect_movement                                        (perfect only)
momentum_resolving   ← modifier window (e.g. Flow State)
momentum_changed
score_resolving      ← modifier window (e.g. Summiteer's Watch)
score_awarded
```

Rest beats emit `movement_started`, `rest_started`, then resource changes. The section ends with `section_completed` + `score_awarded` (completion points) or `section_failed`.

The two *resolving* windows exist so additive cards (Dynamic Climber: +10 Momentum) always act before multiplying cards (Flow State: x2). That gives the doc's chain in the right order: `Dynamic Climber → Flow State → Summiteer's Watch`.

### Card data model

A card is a `CardDefinition` resource with a list of `CardTrigger`s. A trigger is **event type + conditions + effects**:

- Dynamic Climber: on `difficult_movement_succeeded` → `AddPendingMomentumEffect(10)`
- Flow State: on `momentum_resolving`, if `ConsecutiveSuccessCondition(every_nth = 3)` → `MultiplyPendingMomentumEffect(2)`
- Summiteer's Watch: on `score_resolving`, if `ConsecutiveSuccessCondition(min_count = 2)` → `AddScoreMultiplierEffect(0.5)`
- Precision Footwork (doc 7.1): on `perfect_movement` → +5 Momentum, +15 points

New cards are made in the Inspector by combining effects; a new *kind* of effect is one small script extending `CardEffect`. `CardManager` indexes triggers by event type, so there is no growing `match` statement. Every trigger that fires is written to the `TriggerLog` with the effect text, so the player can see why it fired.

**Event type numbers are saved in the .tres files.** Never renumber `ClimbEvent.Type`; add new types at the end.

## 4. Resolution rules (all PROPOSALS, numbers are placeholders)

- **Deterministic.** No dice. Outcomes come from resources, beat data, preparation and cards, as the doc asks.
- **Costs:** each movement costs its Stamina and Grip. Missing Stamina is paid in Grip, point for point (exhaustion).
- **Hazards:** a hazard not avoided costs its severity in Grip and counts as a **slip**: the movement scores nothing, earns no Momentum and breaks the chain. A hazard ward (stand-in for Calculated Risk) cancels one hazard.
- **Fall:** Grip at 0 is a fall. The section fails and stops. (The doc leaves the full failure model open.)
- **Perfect movement:** the beat allows it, no hazard hit, Stamina before the move was at least twice its cost, and Grip after the move is at or above the beat's threshold. Adds a 50-point bonus (doc table lists perfect as 50).
- **Score:** awarded = (base points + bonuses) × current multiplier. Section completion = completion points × multiplier.
- **Chain:** consecutive successes count up; rests neither extend nor break it; a slip or fall resets the count and the multiplier to x1.0.
- **Trigger order:** cards fire in build order within the same event (Balatro-style left to right).

With these numbers The Broken Ridge with no cards scores 310 and ends at Grip 62 / Stamina 72 / Momentum 25. With the four cards and a hazard ward it scores 960 at a peak multiplier of x2.5; without the ward, the Loose Rock slip resets the chain and it scores 385. So the hazard decision already changes the result.

## 5. Testing

Plain headless runner, no plugin: `godot --headless --script res://tests/run_tests.gd` (run `godot --headless --import` once first so class names register). `godot --headless -- --smoke` also plays the climbing view at 20x speed and fails if it doesn't finish or the climber doesn't reach the end of the path. 27 tests cover RunState, the resolver rules and event order, each card, the Momentum Machine chain and totals, build order, failure and stepping. Chosen over GUT to keep the repo dependency-free; switching to GUT later is easy because tests are plain methods.

## 6. Technical risks

- **Hand-edited enums in .tres.** Renumbering `ClimbEvent.Type`, `CardDefinition.Category` or `Rarity` silently breaks saved cards. Mitigated by fixed values and comments.
- **Re-entrant triggers.** Effects today only change pending values, so a card cannot set off another event. When effects start emitting events (e.g. "gain Grip" triggering `grip_changed` cards), `CardManager` needs a depth limit to prevent loops.
- **Effect timing.** Additive vs multiplicative effects depend on listening to the right event. More windows (e.g. grip_resolving) may be needed as cards grow.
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
