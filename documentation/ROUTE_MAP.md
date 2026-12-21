# Route map and generated encounters

How the expedition is laid out up the mountain, how its climbing sections are generated, and the numbers behind it. Built 21 December 2026 from Orange's ask for a Slay the Spire style route choice up the mountain, within the agreed decisions (36 to 40: three acts of about six points, climb / rest camp / supply cache / shop, weather per act, a 3D mountain rather than a flat node map). Everything marked **PROPOSAL** is a placeholder for Orange to confirm or change.

## The flow

Base camp → choose a route point you can reach → climb its section in the climbing view (or rest at a camp or cache) → back to the map → … → the act's major challenge → the next act → … → the summit.

- **Carry-over** (decisions 11, 14, 19): Grip and Stamina carry from section to section. Momentum, the multiplier and the combo chain start fresh in every section. The score is the expedition's total.
- **A fall ends the expedition** (decision 6, no rescue item yet). Enter or N starts a new one on a new mountain.
- **Reaching the summit wins** (decision 35): the last act's major challenge is "The Summit".
- **PROPOSAL, trail Stamina:** walking from one route point to the next restores 10 Stamina (not Grip). It was 20 until the balance pass of 21 December 2026 (see "Balance today"). Without any, Stamina drains faster than camps can refill it and the run turns into paying Stamina in Grip.
- **PROPOSAL, camp between acts:** after each act's major challenge the expedition makes camp: +30 Grip and full Stamina before the next act.
- **Rewards and the deck:** the expedition carries a `PlayerDeck` (the starter deck to begin with). After every completed section `ExpeditionGame.reward_step()` shows the `RewardScreen` (one of three cards or Supplies) before the map comes back. **D** opens the `DeckEditor` on the map, on the reward screen, and in the climbing view before the first move or after the section.

## The map

`MountainMapGenerator` builds one mountain per seed (same seed, same mountain):

1. **Trails.** Per act, 6 trails start on random columns (7 columns) of row 0 and climb one row at a time, each step moving at most one column left or right and never crossing a trail already drawn. Points shared by trails merge, so routes branch and rejoin.
2. **Major challenge.** Every top-row point leads to the act's major challenge (crux), and a crux leads to every first-row point of the next act.
3. **Kinds** (decision 39). Row 0 is always climbs. The row before the crux is all rest camps (a breather before the big one). The middle rows roll from the act's weights (climb 45, technical 18, rest camp 12, supply cache 18) with three rules: no technical climb or rest camp on the first two rows, no camp or cache straight after the same kind, and points that share a parent offer different non-climb kinds.
4. **Set pieces.** Hand-made sections can replace a generated climb. The Broken Ridge is Act I's set piece (60% of mountains, rows 1 to 4) and plays on its authored set.
5. **Weather** (decision 40). Each act rolls one weather from its list. It changes every generated section in that act.

Route points:

| Kind | What it is |
| --- | --- |
| Climb | A generated section of 4 to 6 moves. |
| Technical climb | 5 to 7 moves with more hard moves, hazards +4 Grip, points and completion bonus x1.4. |
| Rest camp | +30 Grip, +60 Stamina (capped). |
| Supply cache | **PROPOSAL**: +20 Supplies (decision 16, for shops later), +15 Grip, +30 Stamina. |
| Major challenge | The act's crux: 9 or 10 moves, completion bonus x2.5. |
| Shop | Reserved; arrives with Supplies. Never generated yet. |

## Generated encounters

`EncounterGenerator` builds each climbing section from reusable pieces, all in `resources/expedition/` and editable in the Inspector:

- **Section patterns** (`SectionPattern`): the shape, as slots: Opener, Build, Hazard, Rest, Crux, Finish. Eight patterns: Steady line (the Broken Ridge's shape), Quick dash, Long haul, Twin hazards, Technical wall, Hard start, The long climb and The gauntlet. Each says which route points it suits.
- **Beat pieces** (`BeatPiece`): 38 template moves, about 13 per terrain (rock for Act I, ice for Act II, ridge for Act III), each tagged with the roles it can fill. A hazard piece carries its own hazard (Loose Rock, Rockfall, Wet Slab, Brittle Ice, Hidden Crevasse, Falling Ice, Cornice, Gusting Wind, Rotten Snow).
- **Scaling.** Costs scale with the act (x1.05, x1.2, x1.4) and +4% per row inside the act; hazards add the act's bonus (+2, +6, +10) plus the weather's; points scale with the act (x1.0, x1.35, x1.75) and +5% per row. Templates are copied, never changed.
- **Names** from each act's word lists ("The Mossy Gully", "The Glass Serac", "The Knife Notch"); unique within a mountain. Each act's crux has a fixed name.

The library already gives over 150,000 different move sequences before names, rows and weather. Adding one piece or one pattern multiplies that, with no code.

**The test climb.** The simulation has no randomness, so every generated section is climbed once by the real `EncounterRunner` before it's offered: no cards, no choices, from the act's test Grip and Stamina (55, 72 and 82; +20 for a crux, capped at 100). A section that falls is rebuilt from a new seed, 6% easier each time. Every section on the map has passed. The test Grip is also a difficulty dial: the higher it is, the harder a section may be and still pass, so Acts II and III were raised from 60 and 65 in the balance pass.

**PROPOSAL:** generated moves cost about two thirds of the Grip of the hand-made Broken Ridge, because Grip now carries across 12 to 16 sections. Hazards keep their full damage, so hazard choices decide most of a run.

## Balance today

`godot --headless --script res://scripts/tools/balance_report.gd -- --runs=200` plays 200 expeditions (seeds 1000 to 1199) with five autopilots. "Careful" never misjudges a hazard (Calculated Risk when it can, the safer route otherwise) and makes camp when low; "sloppy" is the same but climbs straight into one hazard in four, a stand-in for a person still learning. Rewards: the first card offered, a random card (or the Supplies), or none. Try other numbers without editing files with `--set`, for example `-- --quick --set=trail_stamina=20 --set=act3.test_start_grip=65`.

### Balance pass, 21 December 2026

The goal was a summit that's a real challenge without touching the card rules or the left-to-right order. Two changes, both data:

| Number | Before | After | Why |
| --- | --- | --- | --- |
| Trail Stamina between route points (PROPOSAL) | 20 | 10 | The biggest lever: route choice and camps now matter for Stamina. |
| Act II test-climb Grip and Stamina | 60 | 72 | Lets harder Act II sections pass the quality gate. |
| Act III test-climb Grip and Stamina | 65 | 82 | Same for Act III, the hardest act. |

Act I is unchanged on purpose, so a first expedition doesn't end in the first act.

| Autopilot | Clears Act I (after) | Clears Act II (after) | Summit before | Summit after | Average score after |
| --- | --- | --- | --- | --- | --- |
| Careful, first card | 91% | 68% | 83% | **45%** | about 26,600 |
| Careful, random card | 92% | 66% | 77% | **41%** | about 23,400 |
| Sloppy, random card | 78% | 44% | 52% | **17%** | about 12,500 |
| Careful, no rewards | 89% | 46% | 48% | **12%** | about 12,800 |
| Passive (no choices, no rewards) | 30% | 1% | 0% | **0%** | about 1,450 |

What it means: a player who answers every hazard well and keeps taking cards reaches the summit a bit under half the time; skipping rewards or misreading hazards makes it rare. Rewards are now worth a lot (12% → 45%). Most falls happen on ordinary climbs in Acts II and III as Grip wears down; almost nobody falls on a major challenge, because the row before it is all rest camps.

Numbers tried and set aside (careful + first card, summit): trail 5 → 58%; trail 0 → 47% but Act I falls to 80% for careful and 63% for sloppy; trail 10 with Start Grip 85 → 59% but a lower Grip cap all run; higher act cost scales or hazard damage barely moved it, because the test climb rebuilds sections that get too hard.

Unchanged PROPOSALS still waiting for Orange: camp after each act (+30 Grip, full Stamina), supply cache (+20 Supplies, +15 Grip, +30 Stamina), generated moves at about two thirds of the Broken Ridge's Grip cost.

### Next steps (not built)

- **Shops** to spend Supplies (the reward screen now says Supplies are saved for shops that aren't in yet).
- **Major challenges** hardly ever end a run, since an all-rest-camp row comes right before each one. Options: a different row before the crux, or a harder crux test climb (its +20 test bonus is fixed in `EncounterGenerator.passes_test_climb`).
- **The autopilot** only plays Calculated Risk and the safer route. A smarter one (Last Push, Emergency Supplies, choosing rewards by value) would show how much skill can add.
- **A human playtest** of the new numbers: people misjudge more than the careful autopilot and less than the sloppy one, maybe.

## The map screen

`scenes/main/expedition.tscn` is the main scene (`ExpeditionGame`). The map is `MapScreen`:

- **MountainView** (3D): a flat-shaded mountain built in code (`MountainShape`), coloured in three act bands (sandstone and pine, blue ice and snow, grey rock and snow), trails drawn as dashes on its surface (orange = climbed, cream = open now, dark = the rest), flags on climbed points, the climber beside the current point and a tent at base camp. Orthographic three-quarter camera that scrolls up the mountain.
- **MapMarkerLayer** (2D): route point badges with code-drawn icons (`MapIcon`); points in reach glow, climbed points get a tick, points left behind fade.
- **Panels** in the climbing HUD's style: top bar (act, weather, Grip, Stamina, sections climbed, Supplies, seed, expedition score), weather panel, route point panel (what the section takes, the moves in order, the completion bonus, or what a camp gives), legend, hints, and the end panel. The panels block the mouse, so the pointer over a panel never picks a route point hidden underneath.
- **"With no choices you end on"** (route panel, points in reach): the real simulation climbs the section from your Grip and Stamina after the walk, with your build and no choices, and shows the Grip you'd finish on, or the move you'd fall on. It's exact, like the climbing view's previews; your active cards and the safer route can only improve on it.

Controls: hover to inspect any point. Click a glowing point to select it, then click it again, press Enter or press the plaque to go. ← → cycle the points in reach, the mouse wheel or ↑ ↓ look up and down, Home jumps back to the climber, Esc clears the selection, D opens the deck, N starts a new expedition (twice mid-expedition).

In the climbing view, a generated section gets its own set (`RouteStage`): a climb path with one point per move, cliff faces stacked to the route's height, ledges under hard moves and rests, loose rock at hazards, and the act's rock colour, sky, ground and snowfall.

## Adding content

- **A move:** add a `BeatPiece` to `expedition_config.tres` → pieces (template beat, roles, terrain, weight, first act).
- **A section shape:** add a `SectionPattern` (slots and which route points it suits).
- **A hand-made section:** make a `RouteDefinition` and add it to an act's Set pieces. It plays on a generated set unless it has its own scene.
- **An act's feel:** edit `resources/expedition/acts/*.tres` (rows, weights, scaling, weather list, names, colours).

`scripts/tools/build_expedition_content.gd` wrote the first version of these files. Running it again overwrites Inspector edits.
