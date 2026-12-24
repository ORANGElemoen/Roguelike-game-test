# Route map and generated encounters

How the expedition is laid out up the mountain, how its climbing sections are generated, and the numbers behind it. Built 21 December 2026 from Orange's ask for a Slay the Spire style route choice up the mountain, within the agreed decisions (36 to 40: three acts of about six points, climb / rest camp / supply cache / shop, weather per act, a 3D mountain rather than a flat node map). Everything marked **PROPOSAL** is a placeholder for Orange to confirm or change.

## The flow

Base camp → choose a route point you can reach → climb its section in the climbing view (or rest at a camp or cache) → back to the map → … → the act's major challenge → the next act → … → the summit.

- **Carry-over** (decisions 11, 14, 19): Grip and Stamina carry from section to section. Momentum, the multiplier and the combo chain start fresh in every section. The score is the expedition's total.
- **A fall ends the expedition** (decision 6, no rescue item yet). Enter or N starts a new one on a new mountain.
- **Reaching the summit wins** (decision 35): the last act's major challenge is "The Summit".
- **PROPOSAL, trail Stamina:** walking from one route point to the next restores 20 Stamina (not Grip). The first balance pass of 21 December 2026 cut it to 10; with points targets the slips do the wearing down, so it's back to 20 (see "Balance today"). Without any, Stamina drains faster than camps can refill it and the run turns into paying Stamina in Grip.
- **Points targets:** every climb has a points target. Reaching the top passes; missing the target there is a slip that costs Grip, and a slip that takes the last Grip is a fall. See "Points targets and slips" in DESIGN_DECISIONS.md.
- **After a section** the reward pops up by itself (1.6 seconds on the top, or press the See rewards plaque or Enter): pick a card or Supplies, then **Next** goes back to the map.
- **PROPOSAL, camp between acts:** after each act's major challenge the expedition makes camp: +30 Grip and full Stamina before the next act.
- **Rewards and the deck:** the expedition carries a `PlayerDeck` (the starter deck to begin with). After every completed section `ExpeditionGame.reward_step()` shows the `RewardScreen` (one of three cards or Supplies) before the map comes back. **D** opens the `DeckEditor` on the map, on the reward screen, and in the climbing view before the first move or after the section.

## The map

`MountainMapGenerator` builds one mountain per seed (same seed, same mountain):

1. **Trails.** Per act, 6 trails start on random columns (7 columns) of row 0 and climb one row at a time, each step moving at most one column left or right and never crossing a trail already drawn. Points shared by trails merge, so routes branch and rejoin.
2. **Major challenge.** Every top-row point leads to the act's major challenge (crux), and a crux leads to every first-row point of the next act.
3. **Kinds** (decision 39). Row 0 is always climbs. The row before the crux is all rest camps (a breather before the big one). The middle rows roll from the act's weights (climb 45, technical 18, rest camp 12, supply cache 18, trader 10, event 10) with three rules: no technical climb, rest camp or trader on the first two rows, no camp, cache, trader or event straight after the same kind, and points that share a parent offer different non-climb kinds. Each event point then gets its event from the act's list (no repeats on one mountain while the list lasts).
4. **Set pieces.** Hand-made sections can replace a generated climb. The Broken Ridge is Act I's set piece (60% of mountains, rows 1 to 4) and plays on its authored set.
5. **Weather** (decision 40). Each act rolls one weather from its list. It changes every generated section in that act.

Route points:

| Kind | What it is |
| --- | --- |
| Climb | A generated section of 4 to 6 moves. |
| Technical climb | 5 to 7 moves with more hard moves, hazards +4 Grip, points and completion bonus x1.4. |
| Rest camp | +30 Grip, +60 Stamina (capped). |
| Supply cache | **PROPOSAL**: +20 Supplies (decision 16, for shops later), +15 Grip, +30 Stamina. |
| Major challenge | The act's crux, like a boss: 9 or 10 moves, completion bonus x2.5, hazards +4 Grip, two special rules per act and a reward one tier better. See "Major challenges" in DESIGN_DECISIONS.md. |
| Event ("?") | A short story and two or three choices (cards, Supplies, Grip, Stamina, points; some are gambles). Can't make you fall. About 1.6 per act. See "Map events" in DESIGN_DECISIONS.md. |
| Trader | Spend Supplies on six cards, two of each kind (50, 75 or 110 by rarity, one card 30 to 50% off), or a hot meal (40: +25 Grip, +40 Stamina). At least one per act. See "Traders" in DESIGN_DECISIONS.md. |

## Generated encounters

`EncounterGenerator` builds each climbing section from reusable pieces, all in `resources/expedition/` and editable in the Inspector:

- **Section patterns** (`SectionPattern`): the shape, as slots: Opener, Build, Hazard, Rest, Crux, Finish. Eight patterns: Steady line (the Broken Ridge's shape), Quick dash, Long haul, Twin hazards, Technical wall, Hard start, The long climb and The gauntlet. Each says which route points it suits.
- **Beat pieces** (`BeatPiece`): 38 template moves, about 13 per terrain (rock for Act I, ice for Act II, ridge for Act III), each tagged with the roles it can fill. A hazard piece carries its own hazard (Loose Rock, Rockfall, Wet Slab, Brittle Ice, Hidden Crevasse, Falling Ice, Cornice, Gusting Wind, Rotten Snow).
- **Scaling.** Costs scale with the act (x1.05, x1.2, x1.4) and +4% per row inside the act; hazards add the act's bonus (+2, +6, +10) plus the weather's; points scale with the act (x1.0, x1.35, x1.75) and +5% per row. Templates are copied, never changed.
- **Names** from each act's word lists ("The Mossy Gully", "The Glass Serac", "The Knife Notch"); unique within a mountain. Each act's crux has a fixed name.

The library already gives over 150,000 different move sequences before names, rows and weather. Adding one piece or one pattern multiplies that, with no code.

**The test climb.** The simulation has no randomness, so every generated section is climbed once by the real `EncounterRunner` before it's offered: no cards, no choices, from the act's test Grip and Stamina (55, 72 and 82). A major challenge is climbed with every hazard answered instead, from 15 more (capped at 100), so ignoring its hazards can kill you. A section that falls is rebuilt from a new seed, 6% easier each time. Every section on the map has passed. The test Grip is also a difficulty dial: the higher it is, the harder a section may be and still pass, so Acts II and III were raised from 60 and 65 in the balance pass.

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

### Second pass: points targets and traders (21 December 2026, evening)

Orange chose the mix of survival and score targets. Changes: every section has a points target (Act I x1.4, Act II x2.0, Act III x2.5 of a clean no-card climb), a miss costs 10, 14 or 18 Grip (major challenge x1.5), traders sell cards and a meal for Supplies, and trail Stamina is back to 20. Same 200 seeds; the autopilots now use traders (a meal when low, then the first card they can pay for).

| Autopilot | Clears Act I | Clears Act II | Summit (first pass) | Summit now | Targets missed |
| --- | --- | --- | --- | --- | --- |
| Careful, first card | 97% | 81% | 45% | **51%** | 16% |
| Careful, random card | 97% | 81% | 41% | **50%** | 19% |
| Sloppy, random card | 79% | 41% | 17% | **11%** | 46% |
| Careful, no rewards | 93% | 50% | 12% | **13%** | 29% |
| Passive | 8% | 0% | 0% | **0%** | 100% |

What changed in feel: a run is now about growing your score engine as well as staying on the wall. Skipping rewards or misreading hazards makes you miss targets about a third to a half of the time, and those slips add up. Target factors tried: Act III x1.4 to x1.7 barely bit (careful players missed under 6%), x2.8 dropped careful + rewards to 25%.

### Traders on every act (21 December 2026, later)

Every act now has at least one trader (a cache turns into one when the roll gave none), with six cards and one on sale. Same 200 seeds: careful + first card 53%, careful + random card 51%, sloppy 11%, careful no rewards 13%, passive 0%. Turning a climb rather than a cache into the trader made the summit easier (58%), so caches go first.

### Third pass: a bigger hand, a smaller passive row (21 December 2026, night)

Orange's playtest asked for fewer passive cards than cards you play. The passive row is now 3 techniques plus equipment, and each section deals a hand of 6 from a climbing deck of up to 10. Careful + first card summits 39% (was 53%), careful + random card 46% (was 51%), sloppy 26% (was 11%), careful without rewards 45% (was 13%). Details, and why rewards matter less to the autopilot now, are in [DESIGN_DECISIONS.md](DESIGN_DECISIONS.md#hand-and-passive-row-orange-s-playtest-21-december-2026).

### Fourth pass: do rewards still matter? (21 December 2026, late)

The autopilot used to take the first or a random reward card and drop it into the climbing deck. With the hand of 6, more active cards mostly dilute the hand, so rewards looked useless. A new pick, `RewardPick.BEST`, takes the rarest card and swaps rewarded techniques and equipment into the 3-slot build over weaker ones. On 100 seeds: careful + best card summits 48% and misses 35% of targets (average score 23,357); careful without rewards summits 41% and misses 43% (17,220). Careful + first card 37%, careful + random card 42%, sloppy + random 29%. So rewards matter when they change the build; numbers stay as they are. Bigger slips and higher targets (tried 12/20/26 and 14/24/32 Grip) dropped every policy to 20-29% without separating them. Card upgrades from duplicates are next (Orange's idea).

### Card upgrades (21 December 2026, late)

Rewards and traders now offer cards you already have, and the autopilots merge them into "+" cards. Same 100 seeds: careful + best card summits 51% (was 48%), misses 23% of targets (was 35%) and averages 37,067 points (was 23,357). Careful + first card 47% (was 37%), careful + random card 45% (was 42%), sloppy + random 30% (was 29%), careful without rewards 41% (unchanged). Rewards now clearly pay off, mostly in score.

### Major challenges (22 December 2026)

Each act's crux now has two special rules, harder hazards, a test climb that assumes you answer its hazards, and a better reward (details in DESIGN_DECISIONS.md, "Major challenges"). Same 200 seeds (main with map events): careful + best card summits 48% (was 57%), careful + first card 49% (51%), careful + random card 53% (54%), sloppy + random card 23% (34%), careful without rewards 43% (48%). Falls on a major challenge: careful 5 to 10 runs in 200 (was 0), sloppy 24 (was 6).

### Stakes and the big number (24 December 2026)

Stages 1 and 2 of the builds plan (see "Stakes and the big number" in DESIGN_DECISIONS.md): Grip back for meeting (+4) or beating (+12) a target, slips that grow with the miss (up to three times), a streak that starts the next climb at x1.2 per clean climb, target factors x1.8 / x3.0 / x5.0 (Act II and III raised in Stage 4), a streak capped at x2.07, and pricier top-up cards.

A study bot that looks ahead at every choice (fork and play out, like a careful human) on 200 seeds:

| Player | Summit before | Summit now | Notes |
| --- | --- | --- | --- |
| Skilled (looks ahead) | 86% | **64%** | Grade 4: 28% |
| Picks cards at random | 63% | **24%** | |
| Novice (rarely plays a card) | 3% | **0%** | clears Act I 64% |

The old autopilots here only play cards that keep them alive, so they now summit rarely (balance_report, 200 seeds: careful + best card 10%, careful + first card 11%, careful + random card 10%, sloppy 2%, no rewards 6%, passive 0%). That's expected: the new rules reward score builds, which those autopilots don't make. A smarter autopilot is a job for a later pass.

### The four builds (24 December 2026)

Stage 3 added four builds, eleven cards, rewards that lean toward your build and card removal at traders (see "The four builds" in DESIGN_DECISIONS.md). Same study bot, 200 seeds:

| Player | Grade 0 summit | Grade 4 summit |
| --- | --- | --- |
| Iron Grip build | **74%** | 13% |
| Long Haul build | **61%** | 22% |
| Good cards, no build | **59%** | 24% |
| The Hum build | **54%** | 17% |
| On the Edge build | **48%** | 27% |
| Random card picks | 22% | |
| Novice | 0% (clears Act I 63%) | |

Tuning on the way: Iron Grip first summited 90% (+0.5 at 70+ Grip stacks every move while Grip back keeps you high), so it's +0.25 at 80+ now; On the Edge started at 30% and The Hum at 42%. Removing cards at traders changed the bot's results by under a point.

### Next steps (not built)

- **Spending Supplies** beyond the trader: removing a card or a rescue (upgrades now come from duplicate cards).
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

### Map events, 22 December 2026

Map events took about one route point in ten from the other kinds, mostly from climbs, and on average give a little more than they cost, so runs got slightly easier. Weight 14 was tried first and made the summit too easy for a sloppy player (29% to 39%), so it's 10, and the most generous choices were trimmed. 200 expeditions, seeds 1000 to 1199, the autopilot picking the event choice worth most (`ExpeditionAutopilot.event`):

| Autopilot | Summit without events | Summit with events |
| --- | --- | --- |
| Careful, best card | 54% | 57% |
| Careful, first card | 49% | 51% |
| Careful, random card | 48% | 54% |
| Sloppy, random card | 29% | 34% |
| Careful, no rewards | 45% | 48% |
| Passive | 0% | 0% |

To see a mountain without events: `-- --set=act1.weight_event=0 --set=act2.weight_event=0 --set=act3.weight_event=0`. Screenshots: `-- --seed=7 --capture-events=DIR` (under xvfb with `--rendering-driver opengl3`), saved in `documentation/previews/map_events` (as JPEG).
