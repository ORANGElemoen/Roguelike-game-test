# Route map and generated encounters

How the expedition is laid out up the mountain, how its climbing sections are generated, and the numbers behind it. Built 21 December 2026 from Orange's ask for a Slay the Spire style route choice up the mountain, within the agreed decisions (36 to 40: three acts of about six points, climb / rest camp / supply cache / shop, weather per act, a 3D mountain rather than a flat node map). Everything marked **PROPOSAL** is a placeholder for Orange to confirm or change.

## The flow

Base camp → choose a route point you can reach → climb its section in the climbing view (or rest at a camp or cache) → back to the map → … → the act's major challenge → the next act → … → the summit.

- **Carry-over** (decisions 11, 14, 19): Grip and Stamina carry from section to section. Momentum, the multiplier and the combo chain start fresh in every section. The score is the expedition's total.
- **A fall ends the expedition** (decision 6, no rescue item yet). Enter or N starts a new one on a new mountain.
- **Reaching the summit wins** (decision 35): the last act's major challenge is "The Summit".
- **PROPOSAL, trail Stamina:** walking from one route point to the next restores 20 Stamina (not Grip). Without it, Stamina drains faster than camps can refill it and the run turns into paying Stamina in Grip.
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

**The test climb.** The simulation has no randomness, so every generated section is climbed once by the real `EncounterRunner` before it's offered: no cards, no choices, from the act's test Grip and Stamina (55, 60 and 65; +20 for a crux). A section that falls is rebuilt from a new seed, 6% easier each time. Every section on the map has passed.

**PROPOSAL:** generated moves cost about two thirds of the Grip of the hand-made Broken Ridge, because Grip now carries across 12 to 16 sections. Hazards keep their full damage, so hazard choices decide most of a run.

## Balance today

`godot --headless --script res://scripts/tools/balance_report.gd -- --runs=200` plays 200 expeditions with the starter deck:

| Policy | Clears Act I | Clears Act II | Summit | Average score |
| --- | --- | --- | --- | --- |
| Careful (camps when low, Calculated Risk or the safer route at every hazard), takes the first reward card each time | 97% | 92% | 83% | about 37,400 |
| Careful, no rewards | 96% | 73% | 48% | about 19,400 |
| Passive: no choices inside a section, no rewards | 33% | 1% | 0% | about 1,560 |

Choices inside a section matter most, and rewards add a lot of power. The careful autopilot never misjudges a hazard, so people will do worse than its numbers. All of these levers are data (act scaling, weather, camps, trail Stamina, piece costs), so they're easy to retune after playtesting.

## The map screen

`scenes/main/expedition.tscn` is the main scene (`ExpeditionGame`). The map is `MapScreen`:

- **MountainView** (3D): a flat-shaded mountain built in code (`MountainShape`), coloured in three act bands (sandstone and pine, blue ice and snow, grey rock and snow), trails drawn as dashes on its surface (orange = climbed, cream = open now, dark = the rest), flags on climbed points, the climber beside the current point and a tent at base camp. Orthographic three-quarter camera that scrolls up the mountain.
- **MapMarkerLayer** (2D): route point badges with code-drawn icons (`MapIcon`); points in reach glow, climbed points get a tick, points left behind fade.
- **Panels** in the climbing HUD's style: top bar (act, weather, Grip, Stamina, sections climbed, Supplies, seed, expedition score), weather panel, route point panel (what the section takes, the moves in order, the completion bonus, or what a camp gives), legend, hints, and the end panel.

Controls: hover to inspect any point. Click a glowing point to select it, then click it again, press Enter or press the plaque to go. ← → cycle the points in reach, the mouse wheel or ↑ ↓ look up and down, Home jumps back to the climber, Esc clears the selection, D opens the deck, N starts a new expedition.

In the climbing view, a generated section gets its own set (`RouteStage`): a climb path with one point per move, cliff faces stacked to the route's height, ledges under hard moves and rests, loose rock at hazards, and the act's rock colour, sky, ground and snowfall.

## Adding content

- **A move:** add a `BeatPiece` to `expedition_config.tres` → pieces (template beat, roles, terrain, weight, first act).
- **A section shape:** add a `SectionPattern` (slots and which route points it suits).
- **A hand-made section:** make a `RouteDefinition` and add it to an act's Set pieces. It plays on a generated set unless it has its own scene.
- **An act's feel:** edit `resources/expedition/acts/*.tres` (rows, weights, scaling, weather list, names, colours).

`scripts/tools/build_expedition_content.gd` wrote the first version of these files. Running it again overwrites Inspector edits.
