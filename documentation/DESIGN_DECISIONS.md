# Design decisions

Agreed by Orange on 21 December 2026, from the review of the 50 open design questions. The route map and generated encounters are described in [ROUTE_MAP.md](ROUTE_MAP.md). These sit alongside [GDD.md](GDD.md) and win where they are more specific. Numbers are prototype placeholders for balancing.

**Status** says what the code on `main` does today: **Built**, **Partly** or **Not yet**.

## Principles

| Decision | Status |
| --- | --- |
| Rules are data-driven where practical: card effects, beats, hazards, equipment and relics live in reusable resources. | Partly: beats, routes, cards, effects and conditions are resources. Hazards are fields on a beat. Equipment and relics don't exist yet. |
| The prototype goal is one fun climbing encounter, not a full 30 to 40 minute run. | Built, and now a full expedition: generated sections on a three-act map. |
| Isometric 3D for the mountain overview, side-on 2.5D for climbing; same character, camera changes to suit. | Built: orthographic three-quarter 3D mountain with the climber on it, side-on climbing view. |
| Keep the simulation free of single-player assumptions so co-op can come later. No networking now. | Partly: nothing blocks it, but `RunState` is one climber. |
| Title: **Summit Tally** (Orange's pick, 22 Dec 2026: the summit you reach, and the tally you keep over many runs). The mountain is Old Tally; lore in LORE.md. | Built: menu, window and project name |

## 1. Climbing encounter rules

| # | Decision | Status |
| --- | --- | --- |
| 1 | An unprepared hazard always deals its Grip damage. No dice. | Built |
| 2 | A hazard hit that doesn't kill is a slip: no points, no Momentum, combo broken, climb continues. | Built |
| 3 | A slip resets both the combo chain and the multiplier. | Built |
| 4 | Missing Stamina is paid in Grip, point for point. | Built |
| 5 | Perfect: no hazard hit, Stamina before the move at least twice its cost, Grip after above the beat's threshold. +50 points. | Built |
| 6 | A fall ends the expedition, unless a genuinely rare rescue item turns it into a heavy Grip and Stamina loss. | Partly: a fall ends the expedition. No rescue item yet. |
| 7 | A near-fall event fires when Grip drops below 20. | Not yet |
| 8 | Decision windows: before the climb, at each hazard and at each resting ledge. | Built |
| 9 | Safer route at a hazard: no hazard damage, half points, no Momentum, chain kept. | Built |
| 10 | No randomness inside a beat. | Built |

## 2. Resources

| # | Decision | Status |
| --- | --- | --- |
| 11 | Grip and Stamina carry over between sections. | Built. PROPOSALS: the walk between route points restores 20 Stamina; finishing an act makes camp (+30 Grip, full Stamina). |
| 12 | Grip and Stamina cap at their maximum unless a card says otherwise. | Built |
| 13 | Active cards cost Momentum or Stamina. Momentum above 50 gives a small bonus to dangerous moves. | Partly: active card costs built; the bonus above 50 Momentum isn't. |
| 14 | Momentum resets to 0 between sections unless a card keeps some. | Built (no card keeps some yet) |
| 15 | No Momentum decay during a section. | Built |
| 16 | Supplies are the run currency for camps and shops, kept simple. No temperature, fatigue or injuries in the prototype. | Partly: earned as a reward and at supply caches, kept on the deck; nothing spends them yet. |

## 3. Scoring and combos

| # | Decision | Status |
| --- | --- | --- |
| 17 | Score decides reward quality and is the run's final result. | Built: the section's score sets the reward tier; the expedition score is the run's result on the end screen. |
| 18 | Section completion points use the multiplier. | Built |
| 19 | The multiplier resets to x1 at the start of each section. | Built: `ExpeditionState.make_run_state()` |
| 20 | No multiplier cap for now; watch it in balancing. | Built |
| 21 | Card order is a build mechanic. Cards fire left to right, players can rearrange them, and the same cards in a different order can play differently. Event ordering is predictable, and cards can react to effects earlier in the same chain without infinite loops. | Built: strict left to right, see below. |

### Card resolution: strict left to right (decided 21 December 2026)

Card order works like Balatro's Jokers. Same cards, different order, different result.

1. All card effects resolve strictly left to right in the build.
2. Each card reads the current values produced by the cards before it in the same chain.
3. Cards can change values that later cards use: Momentum, points, the score multiplier, Grip, Stamina, and relic effects later.
4. Players can rearrange their passive cards between encounters.
5. Trigger chains have safeguards against infinite or very long chains.
6. The game shows the exact order effects fired in, so players understand their combos.
7. The system stays data-driven and open to new cards and relics.

Example, from a base of 5 Momentum on a difficult third success in a row:

| Arrangement | Steps | Momentum |
| --- | --- | --- |
| Flow State → Dynamic Climber | 5 × 2 = 10, then + 10 | 20 |
| Dynamic Climber → Flow State | 5 + 10 = 15, then × 2 | 30 |

Status: Built.

## 4. Cards, deck, equipment and relics

| # | Decision | Status |
| --- | --- | --- |
| 22 | Take up to three active cards into each section; each can be used once. | Changed 21 Dec 2026 (Orange's playtest): a climbing deck of up to 10 active cards deals a hand of 6 each section; each card in hand once per section. See "Hand and passive row" below. |
| 23 | One active card per decision window. | Changed 21 Dec 2026: up to 2 per window (PROPOSAL). The safer route still ends the window. |
| 24 | Active cards cost Momentum or Stamina; no separate energy. | Built |
| 25 | Every passive card in the build is always active; no draw. | Built |
| 26 | Eight passive slots and three active slots. | Changed 21 Dec 2026: 3 technique slots plus the 3 equipment slots, and a climbing deck of 10 with a hand of 6. |
| 27 | Passive cards are techniques; equipment fills three fixed slots; relics have no limit. | Partly: techniques and equipment slots built (equipment sits in the same left-to-right row). No relics yet. |
| 28 | Summiteer's Watch is equipment. | Built |
| 29 | Calculated Risk cancels the next hazard completely. | Built |
| 30 | Each card has one numeric upgrade (prototype). | Built 21 Dec 2026: merge a duplicate into the "+" card, see "Card upgrades" below. |
| 31 | After a section, pick one of three cards or take Supplies. | Built: RewardScreen. |
| 32 | Start with four passive cards, one equipment item and two active cards, set by the speciality. | Changed 21 Dec 2026: three techniques, one equipment item and a climbing deck of seven. Specialities not yet. |
| — | Equipment slots: Hands (gloves, chalk, ice axes), Feet (shoes, crampons, traction), Pack (supplies, rope, emergency gear). | Built: `CardDefinition.equipment_slot`; two items per slot so far. |
| — | Relics can change the rules: e.g. carry Momentum between sections, turn a near-fall into Momentum, better rewards for a slip-free section, a fourth active card. | Not yet: effects today can only change numbers, not rules. |

## 5. Starting specialities

| # | Decision | Status |
| --- | --- | --- |
| 33 | Speed Climber (Dynamic Climber, Flow State), Technical Climber (Precision Footwork, better Grip), Expedition Specialist (extra Supplies, better resting ledges). | Not yet: the cards exist, the specialities don't. |
| 34 | All three available from the start; starting advantages, not locked classes. | Not yet |

## 6. Mountain and progression

| # | Decision | Status |
| --- | --- | --- |
| 35 | Reaching the summit wins. | Built: the last act's major challenge is The Summit. |
| 36 | Three acts of about six nodes, 30 to 40 minutes a run (later target). | Built: three acts of six rows plus a major challenge; 12 to 16 sections a run. Time not measured. |
| 37 | 4 to 7 beats per section; about 10 for a major challenge. | Built: generated sections have 4 to 7, major challenges 9 or 10. |
| 38 | Handcrafted mountain shape with changing routes, hazards, weather and camps. | Partly: the mountain's shape and act bands are fixed; routes, sections, camps and weather change with the seed. Hand-made set pieces (The Broken Ridge) mix in. |
| 39 | First node types: climbing section, rest camp, supply cache, shop. | Partly: climb, technical climb, rest camp, supply cache and major challenge. Shops are next: Supplies exist but nothing spends them yet. |
| 40 | Each act has weather that changes hazards. | Built: three weathers per act, one rolled per expedition. |
| 41 | No lasting injuries in the first version. | Built (none exist) |
| 42 | No power carries between runs; unlock cards, relics and cosmetics. | Partly: milestones unlock cards and starting kits, and summits open eight difficulty grades. No relics or cosmetics yet. See [PROGRESSION.md](PROGRESSION.md). |
| — | Acts look distinct: Lower Slopes (rock, forest, warmer), The Glacier (ice, crevasses, cold), Summit Ridge (exposed, severe). The mountain is a 3D place, not a flat node map. | Built (placeholder art): act colour bands on the 3D mountain, and each act's rock colour, sky and snowfall in the climbing view. |

## 7. Multiplayer

| # | Decision | Status |
| --- | --- | --- |
| 43 | Co-op first, later: two climbers on one rope with shared Momentum. | Not yet (on purpose) |

## 8. Art, camera and presentation

| # | Decision | Status |
| --- | --- | --- |
| 44 | About one second per beat, with speed-up and skip-to-decision. | Partly: 1.2 s per beat and x1/x2/x4 speed; no skip-to-decision yet. |
| 45 | Side-on camera follows the climber; short zoom on big combos. | Partly: following camera, no zoom. |
| 46 | Card pop-ups next to the score in trigger order, plus a trigger log you can open. | Partly: numbered pop-ups in the climbing view; the full log is only in the debug panel. |
| 47 | One main climber; outfit colour changes by speciality. | Partly: one placeholder climber. |
| 48 | Code animation until the concept art is final, then a Blender rig and animations. | Built |
| 49 | Orange leads card illustration; Claude builds the card frame and layout in Godot. | Not yet: placeholder card panels. |

## 9. Naming

| # | Decision | Status |
| --- | --- | --- |
| 50 | Title **Summit Tally**; the mountain is Old Tally, above the town of Tallyford; lore in [LORE.md](LORE.md). | Built |

## Deck, rewards and the card pool (built 21 December 2026)

Proposed by Claude from decisions 17, 22, 26, 27, 31 and 32, and shared with Orange in the task thread. Numbers are placeholders for balancing.

| Rule | Detail |
| --- | --- |
| Deck | Every card you own, one copy of each for now. |
| Build | Up to 3 techniques plus equipment, one item per Hands, Feet and Pack slot, in one left-to-right row so equipment takes part in combos (was 8 techniques). |
| Climbing deck and hand | Up to 10 active cards; each section deals a hand of 6, each once per section, up to 2 per decision window (was a fixed hand of 3, one per window). |
| Bench | Owned cards you aren't taking. |
| When | The deck changes only between encounters: before the first move, after a section, or on the map. |
| New cards | Go straight into the loadout when there's room (equipment only into an empty slot), otherwise onto the bench. |
| Reward | 3 cards you don't own (at most 1 technique, 1 equipment and 2 active), or Supplies. |
| Tier | On the map: from the section's points target (see "Points targets and slips"). Without a target (The Broken Ridge alone): score under 400 Steady, 400 to 799 Strong, 800+ Outstanding. Rarity odds common/uncommon/rare: 70/25/5, 55/35/10, 40/40/20. Outstanding always shows an uncommon or rare. |
| Supplies | 15 + 1 per 25 points, +10 Strong, +25 Outstanding. |
| Starter deck | Passive row: Dynamic Climber, Flow State, Summiteer's Watch, Chalk Up. Climbing deck: Calculated Risk, Adrenaline Rush, Last Push, Chalk Pause, Deep Breath, Rest Step, Emergency Supplies. |
| Card pool | 48 cards: 18 techniques, 11 equipment, 19 active (35 at first; 13 more in card batch 3, see "Hazard kinds and card batch 3"). |

## Points targets and slips (decided 21 December 2026)

Orange chose "the mix" (timeline, 21 December 2026): reaching the top is still the pass, and each section adds a points target.

| Rule | Detail |
| --- | --- |
| Pass | Reaching the top of the section. |
| Points target | Every section on the map has one, shown on the map's route panel, in the climbing view (TARGET chip under the score) and on the result. The section's points count: score gained there, completion bonus included. |
| Miss | You still top out, but slip near the top and lose Grip: Act I 10, Act II 14, Act III 18; a major challenge half as much again (15, 21, 27). No card reacts to this slip. |
| Fall | A slip that takes the last Grip is a fall and ends the expedition, like any other. |
| Rewards | Missed: Steady rewards. Met: Strong. Beaten by a quarter or more: Outstanding (better rarity odds and more Supplies). |
| Target size | What the section scores with no cards from full Grip when every hazard is avoided, times the act's factor: Act I x1.4, Act II x2.0, Act III x2.5, rounded to 10. A build that doesn't grow keeps missing later targets and bleeds Grip. |
| Previews | Exact, like everything else: the climbing view's previews and the map's "with no choices" line include the slip. |
| Broken Ridge alone | Played from its own scene (F6, the smoke check) it has no target, so its numbers stay comparable. |

The numbers live in the act resources (`target_factor`, `slip_grip`) and are placeholders for playtesting.

### Stakes and the big number (Stages 1 and 2 of the builds plan, 24 December 2026)

Orange picked Stages 1 and 2 after their father's playtest (the goal wasn't clear, Act I was too easy, wrong cards had no cost) and a note on Balatro: the number should climb where you can see it. These change the table above:

| Rule | Detail |
| --- | --- |
| Grip back | Meeting the target gives +4 Grip back; beating it by a quarter gives +12 (`EncounterRunner.TARGET_MET_GRIP`, `TARGET_BEATEN_GRIP`). Good scoring now keeps you on the wall. |
| Bigger misses cost more | The slip is the act's slip times (1 + 2 × the share of the target missed): a near miss in Act I costs about 10 Grip, scoring nothing costs 30 (`EncounterRunner.slip_for`). The tally bar's warning and the goal panel use the same sum. |
| Streak | A clean climb (target met, no slip) adds one to the streak; the next climb starts at x1.2 per streak step (x1.2, x1.44, x1.73, x2.07), capped at four steps (`ExpeditionState.STREAK_CAP`, added in Stage 4 after the v0.2 playtest found Act III starting near x3). A miss or a slip resets it. Saved with the run (`ExpeditionState.streak`). |
| Steeper acts | Target factors Act I x1.8, Act II x3.0, Act III x5.0 (were 1.4, 2.0, 2.5; Act II and III were 2.6 and 3.6 until Stage 4). |
| Top-ups cost more | Chalk Pause 12 Momentum (was 5), Deep Breath 10 (5), Emergency Supplies 15 (10), Rest Step 5 (free), Bolt Anchor 25 (20). Crux Master is x1.3 (was x1.5). Survival is still there, but it now costs the Momentum a score build wants. |
| The goal, shown | Each climb opens with a YOUR GOAL panel (target, what meeting and beating it give, the slip range, the streak); it fades on the first move and P brings it back. Esc and the keys pass through it. |
| Tally bar | Under the score: the climb's points fill a bar toward the target mark and a quarter-past mark, the streak sits on the right, and past the quarter mark it catches fire. |
| Count-up | The score counts up in steps (`ComboDisplay.ticked`) instead of jumping; each step clicks higher as the points near the target. Crossing the target chimes and pops TARGET MET; beating it by a quarter shows ON FIRE!, a flash, sparks and a short freeze. It runs faster at x2 and x4 and F (skip) finishes it at once. |
| First run | A new profile's first Start run is the guided climb, after the opening and the morning at the inn. |

Study numbers (local bot, 200 seeds each; documentation/ROUTE_MAP.md has the details): a skilled player summits 64% (was 86%), someone picking at random 24% (was 63%), a novice clears Act I 64% and doesn't summit (was 3%).

## Every hand counts (Stage 4 of the fun plan, 24 December 2026)

Orange picked Stage 4 from "Summit Tally fun and replayability plan" (24 Dec), after a study of 22 deck-builders and 200 simulated runs per version. Today's measures: in 28% of pauses the best play barely beat doing nothing, only 15% of runs that dropped below 30 Grip came back, and one fall in four came right after a climb started on 60+ Grip.

| Rule | Detail |
| --- | --- |
| Drop a card | Once per pause, before its plays are used up, a hand card can be dropped for +5 Stamina (`EncounterRunner.DROP_STAMINA`, `drop_card`). It's spent for the climb like a played card and fires nothing. It works on cards that can't be played there, which is the point. Pick the card, then C (rebindable), the controller's X, or the DROP IT plaque over the hand. Not when Stamina is full. Study: close choices 33% to 72% of pauses; +10 was too strong. |
| Fingertips | The first time Grip runs out in a run, the climber hangs on with 5 Grip (`ExpeditionState.FINGERTIPS_GRIP`) instead of falling. The climb still fails (no reward, the streak ends). A fall on a major challenge puts the climber back on the stop below it to try again. The result panel says FINGERTIPS! and its plaque HANG ON; the map says the next fall ends the run. Saved with the run (`fingertips_used`). |
| Steeper later acts | Act II x3.0, Act III x5.0 (see the table above). With the drop and Fingertips, this keeps a good player's summit rate near where it was while the runs get closer. |
| Streak cap | x2.07 (four steps), Orange's yes, so Act III is the hardest act again. |
| What got you | After a fall, the end screen lists the climbs that cost the most Grip, the fatal one first, with the honest numbers ("missing the target by 635 points (175 of 810)"). From `ExpeditionState.climb_log`. |
| Run log | Every finished run writes a JSON file to user://run_logs/ (`RunLog`): seed, grade, kit, result, score, build, the deck, every climb's Grip in and out, slips, targets, drops, and every reward offer with what was taken. For playtesters to send back; nothing is sent anywhere. The newest 300 are kept. |

## Risk you choose (Stage 5 of the fun plan, 24 December 2026)

Claude's pick, after Orange handed v0.2's design over. Choices on the route and before a climb where the player bets on their build, and a fairer stream of rare cards.

| Rule | Detail |
| --- | --- |
| Technical climbs pay | A technical climb (harder, more points) whose target is met offers its reward at the best tier with at least one rare card (`RewardGenerator.make_offer(..., rare_pick)`). The reward screen says TECHNICAL CLIMB DONE. Before this, technical climbs were only harder. |
| Rarity pity | Every common card offered without a rare adds 2 to the rare weight of later offers (from the commons), up to 30; an offer with a rare resets it (`RewardGenerator.PITY_STEP`, `PITY_MAX`, `ExpeditionState.rare_pity`, saved with the run). From Slay the Spire's card rewards. |
| Raise the stakes | Before the first move of a climb with a target (not a major challenge, not the guided climb), B (rebindable), the controller's RB or the plaque under the header raises the target by a quarter, rounded to 10 (`EncounterRunner.STAKES_FACTOR`). Meet it and a second reward pick follows (STAKES WON); miss it and the bigger shortfall means a bigger slip. |
| The act's major challenge, shown | From an act's first stop the map's act panel names its major challenge and rules (PR #130). |
| Prue sharpens a card | 60 Supplies at her stall upgrades one card to its "+" version, once a visit (PR #130). Runs ended with about 395 unspent Supplies. |

## The big moment (Stage 6, 24 December 2026)

Claude's pick, after Orange handed v0.2's design over: Balatro's lesson, the number going up should feel big when a build comes together, and the player should see which card did what. Presentation only: no card number, reward, Grip or score changed.

| Rule | Detail |
| --- | --- |
| Cards nudge as they fire | When a card in the build row changes a move's score, it hops (a short flash and lift, about 0.3 s) and a chip rises off it: "+15" or "x2" for the move's points, "+0.5 mult" or "x1.5 mult" for the multiplier (gold for points, orange for the multiplier). Strictly left to right, 0.2 s apart at x1 (0.1 at x2, 0.05 at x4); a chip lasts 0.5 s. Momentum, Grip and Stamina are not score: those cards only flash, as before. `CardManager` measures each effect as it applies (`ScoreNudge`, on `TriggerRecord.nudges`, with the card's place in the build so the right copy of a doubled card hops). |
| A rising note | Each time the multiplier on the flame plaque goes up in a climb, its bell (`sfx/score_mult_hit`) rings a semitone higher than the last, up to an octave, and the plaque punches a little harder each time (`MultiplierSteps`, owned by `ComboDisplay`). A slip that breaks the combo, or a new climb, starts again from the first note. |
| SMASHED IT | When the counted-up points reach twice the target (`EncounterRunner.SMASHED_TARGET_RATIO`), once a climb: a chalk plaque SMASHED IT, DOUBLE THE TARGET, with a five-bar tally either side; the biggest sound (combo hit, the target's horn an octave up, coins); a gold edge glow (softer with Reduce flashes); sparks off the tally bar; a 0.12 s freeze and a small camera shake (Screen shake setting). The tally bar reads SMASHED. If one count-up passes a quarter past and double together, only SMASHED shows; if it comes with the completion bonus, it stands in for TOPPED OUT!. |
| Recorded | `EncounterResult.smashed`, the climb log's `smashed` (run logs carry it), the result panel's "Smashed it: double the target" row, and the end screen's Sections cleared ("7 of 9 · 2 smashed"). Runs saved before Stage 6 count no smashed climbs. |
| Out of the way | Nothing takes input or waits: chips and the banner ignore the mouse and keys, the freeze is skipped at x4 and when skipping, and while skipping (F) the build row only flashes (no hops or chips) and the notes stay quiet. Tests and the autopilot run as before. |

## Something new today (Stage 9, 24 December 2026)

Claude's pick, after Orange handed v0.2's design over. Two ways to climb something other than your own next mountain, built only from rules the game already has: a mountain of the day that everyone shares, and a short chain of hand-built challenge routes. Rules in PROGRESSION.md "Daily Climb and challenge routes".

| Rule | Detail |
| --- | --- |
| The Daily Climb | One mountain a calendar day, from the local date (`DailyClimb.seed_for`, plain arithmetic, so it never changes between builds), with the starter kit at Grade 0 and two gentle twists picked from the date. The same for everyone that day, card offers too: it offers the cards a new profile has open, not yours (`SpecialRuns.card_pool`), so two players see the same rewards on the same choices. |
| Eleven twists in a ring | Prue's Day (traders x3), A Gift from Mags (one card from six added to the deck), Long Light (walks +10 Stamina), Borrowed Rack (Alpinist kit), Full Pockets (+60 Supplies), Hard Rock (technical climbs x2), Warm Camps (camps +15 Grip), Cold Snap (90 Grip, +50 Supplies), Curious Mountain ("?" stops x2), Prue's Purse (Trader's Purse kit), Rich Caches (caches x2 Supplies). Day d takes entries 2d and 2d+1 (mod 11): every neighbouring pair comes up once in 11 days, no twist two days running, and the two borrowed kits never meet. Shown on the Daily Climb screen, on the main menu plaque and in the morning before you set out. |
| Nothing to lose | Climb it as often as you like; the profile keeps the best score per date and a count of Daily Climbs played. Never "days in a row", no countdown to tomorrow, nothing lost by missing a day, and a run only starts on Enter. A run started before midnight counts for its own date. Opens after the profile's first finished run (a new profile meets the guided climb first). |
| End screen | A gold line says it was today's Daily Climb (or the one for its date) and whether it was the day's first score, a new best (with the old one) or below the best. Climb again climbs today's mountain again. |
| Seven challenge routes | Each a fixed mountain, kit and one odd rule, chalked up by a regular: Prue's Run (Prue; Trader's Purse; traders x4, caches hold no Supplies), Glass Grip (Mags; start and top out at 60 Grip), The Long Haul (Hennie; walks restore nothing, camps twice as much), Lean Season (Hennie; no supply caches), Free Solo (Kasia; no equipment, none offered, +10 Grip), Big Wall Only (Kasia; Big Wall kit at Grade 3), Storm Front (Dez; Alpinist kit, Grade 7's storm alone). |
| Unlock chain | The first opens with the first summit; each next one when you summit the one before. A summited route gets a chalk tick for good and turns over on the end screen like a guidebook goal. |
| A ramp, proven climbable | Ordered by how hard they measured with the autopilot (`special_report.gd`, 100 mountains each): Prue's Run 15% and Glass Grip 27% (about a normal Grade 0 run, 15 to 19%), The Long Haul 14%, Lean Season 6%, Free Solo 4%, Big Wall Only 4%, Storm Front 2%. Glass Grip looks scary but plays fair: sections are built to be climbable from your Grip, so its cruxes come gentler. Each route's seed is a mountain the careful autopilot summits with the route's rules (a unit test checks it). |
| Counts like a run, not a grade | Special runs count for the chalk line, milestones, the guidebook and the Summit Log, but on the kit ladders (Stage 8), for card chalk marks and for June's pages they count as a Grade 0 summit with their kit, so Big Wall Only (Grade 3 rules) can't open Grade 4 early; a summit there can open Grade I for the Big Wall kit, as any Grade 0 summit with it would. |
| Saved like a run | The run remembers what it is (`ExpeditionState.special`, `daily_date`), so a saved Daily Climb or route reloads with its rules, and Load save, the pause menu and the loading screen say which it is. |
| Where | A Daily Climb plaque on the main menu (between How to play and Progress), opening one screen: today's mountain on the left, the challenge routes on the right. Kept out of Choose your climb and Progress so those stay as they are. |
| Left out | No online leaderboard (no network), no seed sharing, no daily rewards. |

## Every run counts (Stage 7, 24 December 2026)

Claude's pick, after Orange handed v0.2's design over. The pull to play one more run, the healthy way: every run, a fall too, leaves something to show for it and a visible next thing to reach for. From the replayability research's top ten (items 2, 6 and 10) and its ethics section. Details and the full lists in [PROGRESSION.md](PROGRESSION.md).

| Rule | Detail |
| --- | --- |
| The chalk line | Every finished run adds its score to a lifetime total (`PlayerProfile.lifetime_score`; old profiles start from their best score). Eleven marks from 12,000 to 1,000,000 open two cards (Bold Line, Big Reach, uncommon cards that were open before), six profile pictures and three tally board lines (`ChalkLine.STEPS`). About one mark a run early, the last after about 40 runs of a decent player. |
| Shown honestly | The end screen fills the bar from the old total to the new one with the run's points and names the next mark; the Summit Log shows the bar and the next mark. The numbers are always shown; nothing decays, nothing is timed, and the gaps between marks never shrink, so no mark is a cheap pop. |
| Mags's guidebook | Nineteen short goals that point at different ways to play (the stakes, technical climbs, drops, Prue, the four builds, the three kits, no rest camps), each written in by someone at the inn, ticked once with their line as the reward (`Guidebook`). Readable from Progress and from the pause menu, with this run's counts. |
| Climb again | A plaque on the end screen beside Done goes straight to Choose your climb (or a new run when there's nothing to choose). Done keeps focus, so the next run only starts on a press. |
| Celebrations to scale | A mark or a milestone turns over with its light burst; a goal is a small chalk tick with a soft sound. |
| Left out | Kits and June's pages don't open on the line (kits come from milestones early; pages are the summit's, one per grade). No streaks, daily rewards or timers of any kind. |

## Kits and ladders (Stage 8, 24 December 2026)

Claude's pick, after Orange handed v0.2's design over. Long-term goals for players who have summited, the healthy way. From the replayability research's per-character ladders (Slay the Spire's Ascension per character, Balatro's stakes per deck and stake stickers on Jokers) and its ethics section. Details in [PROGRESSION.md](PROGRESSION.md).

| Rule | Detail |
| --- | --- |
| A ladder per kit | Each starting kit keeps its own grade ladder (`PlayerProfile.kit_grades`). A summit with a kit at its highest open grade opens the next grade for that kit alone. Grade rules and numbers are unchanged. |
| Moving in | Profiles from before keep their open grades on every kit (the old rule opened them for every kit, so they were earned on every kit; nothing earned is taken back). Only the last 8 runs' summits, which kept their kit, are ticked; nothing is made up. |
| The grid | Progress shows a small 4 x 9 chalk grid with the ticks counted; L opens Kit ladders, the full grid with a tick per kit and grade and a NEXT box on each kit's next grade. Run setup's grade row is the chosen kit's ladder, with ticks. |
| Chalk marks on cards | Every card in the deck at a summit keeps the highest grade it has been up (`card_grades`, by card family), shown as a small chalk tag in the deck editor, rewards and Prue's stall, and counted ("Cards summited with: 18 of 59"). A fall marks nothing. |
| Healthy | No streaks, timers or decay; marks and ticks are only ever added, and each shows exactly what was done. The grid gives many next steps instead of one wall. |
| Left out | Kit rule changes (Big Wall's extra slot, Trader's Purse's every-second-stop Prue) from the same research: they change balance, so they wait for a playtest. No reward for a full row or column yet. |

## The v0.2 balance pass (24 December 2026)

Orange handed v0.2's design to Claude. After Stage 4, a study bot (200 seeds per version) found that sticking to one build summited less often (37 to 49%) than mixing cards (57%), and that Grade 4 dropped a skilled player from 44% to 9% in one step. Changes:

| Build | Card | Was | Now |
| --- | --- | --- | --- |
| Iron Grip | Iron Grip | 80+ Grip: +0.25 multiplier | 75+ Grip: +0.4 |
| Iron Grip | White Knuckles | 90+ Grip: +0.5 | 85+ Grip: +0.75 |
| Long Haul | Long Haul | 50+ Stamina: +0.5 | +0.75 |
| Long Haul | Second Lungs | +8 Momentum | +10 |
| Long Haul | Grind | 25 Stamina for +15 Grip | 20 Stamina |
| Long Haul | Big Push | 30 Stamina for +1 multiplier | 25 Stamina |
| The Hum | Ride It Out | +2 Grip per 5 Momentum left | per 3 |
| The Hum | Unstoppable Pace | 50+ Momentum: +0.5 | 30+ Momentum: +0.75 |
| The Hum | Send It | +0.2 multiplier per 10 Momentum | +0.5 per 10 |
| The Hum | All In | 30 Momentum | 15 Momentum |
| The Hum | Quick Thinking | +6 Momentum per active card | +10 |

Results (Grade 0, skilled bot): Iron Grip 42% to 54%, Long Haul 44% to 54%, The Hum 37% to 44%, On the Edge 49%, mixing 57% to 62%. The Hum stays the hardest build: its cards and the survival top-ups want the same Momentum. Grades: see PROGRESSION.md (Grades 3 to 6 softened).

## The four builds (Stage 3 of the builds plan, 24 December 2026)

Orange picked Stage 3: four builds, each turning one resource into points or into another resource, like a Slay the Spire archetype. Eleven new cards (card batch 4, `scripts/tools/build_card_batch_4.gd`), the build named on every card face (`CardBuilds`), rewards that lean toward a build you've started, and card removal at traders (see Traders). Cards can now cost Grip (`CardDefinition.cost_grip`); a Grip cost can't take your last Grip.

| Build | How it wins | New cards | Other cards in it |
| --- | --- | --- | --- |
| Iron Grip | Stay high on Grip and turn the extra into points. | Iron Grip (success at 80+ Grip: +0.25 multiplier), White Knuckles (90+ Grip: +0.5), Death Grip (pay 12 Grip: next movement x2), Shake Out (pay 10 Grip: +25 Stamina, +10 Momentum) | Chalk Up, Chalk Bag |
| Long Haul | Keep a big Stamina tank and spend it. | Long Haul (success at 50+ Stamina: +0.5 multiplier), Second Lungs (60+ Stamina: +8 Momentum), Grind (pay 25 Stamina: +15 Grip), Big Push (pay 30 Stamina: +1 multiplier) | Approach Shoes, Steady Breathing, Crimp Focus |
| The Hum | Build Momentum, spend it on multiplier, bank the rest as Grip. | Ride It Out (top out: +2 Grip per 5 Momentum left) | Unstoppable Pace, Send It, All In, Flow State, Dynamic Climber, Quick Thinking |
| On the Edge | Climb low on Grip for a big multiplier. | Hanging On (success with Grip below 55: +1 multiplier), Let Go (pay 10 Grip: +25 Momentum, +1 multiplier) | Nerves of Steel, Ice in the Veins, Grit, Sticky Gloves, Climbing Helmet |

| Rule | Detail |
| --- | --- |
| Leaning | Each build has four key cards (its new cards; for The Hum, Ride It Out and its Momentum spenders). Own one and the first card of every reward comes from that build. Key cards of two builds: the one you have more of leads; a tie leans nowhere. The starter deck leans nowhere. |
| Card face | The full card's kind ribbon names the build ("TECHNIQUE · IRON GRIP"). |
| Pictures | The eleven new cards use the code-drawn placeholder until they're painted; prompts in NEW_CARD_ART_PROMPTS.md. |

Simulated (study bot that looks ahead at every choice, starts with two of the build's cards and prefers its cards, 200 runs each): Grade 0 summit Iron Grip 74%, Long Haul 61%, good cards with no build 59%, The Hum 54%, On the Edge 48%, random picks 22%, a novice 0%. At Grade 4 the order flips: On the Edge 27%, Long Haul 22%, The Hum 17%, Iron Grip 13% (no build 24%), because the harsher grades keep Grip low. The bot values Grip highly, so it likely undersells On the Edge and The Hum for players who like risk.

Research ideas looked at and left out for now (from the deck-builder research doc): cards that wear in (Griftlands) overlaps the merge upgrades, and dropping a card for Stamina needs a new choice in every decision window and would undo the pricier top-ups. Both are noted for a later stage.

## Traders (built 21 December 2026)

From Orange's ask for money to spend "at a shop, a local vendor or a travelling merchant". The currency stays Supplies (rewards and caches already give it); it could be renamed later.

| Rule | Detail |
| --- | --- |
| Where | A Trader route point on the map (weight 10 per act, against climb 45, technical 18, rest camp 12, cache 18). Not on an act's first two rows, never straight after another trader. Every act has at least one: if the roll gave none, a supply cache on a middle row becomes a trader (a climb if there's no cache). |
| Stock | Six cards you don't own, two of each kind (techniques, equipment, active cards) where the pool allows, rarity drawn like a Strong reward (55/35/10), and a hot meal. The same point always has the same stock. |
| Prices | Common 50, uncommon 75, rare 110 Supplies. Hot meal: 40 Supplies for +25 Grip and +40 Stamina, once per visit. |
| Sale | One card per trader is on sale at 30, 40 or 50% off (rounded to 5), with a SALE ribbon and the old price shown. |
| Buying | Click or press a number to pick, click or press again (or Buy) to buy, Next or Enter to leave. A bought card goes into your build, hand or bench like a reward. |
| Lighten your pack | (24 Dec 2026, Stage 3 of the builds plan) R, the controller's X or the plaque opens every card you own; Prue takes one off you per visit for 50 Supplies, 25 more for each card already removed this run. The climbing deck keeps at least a full hand (6). |
| Sharpen a card | (24 Dec 2026, v0.2) S, the controller's LT or the plaque opens the same picker: Prue turns one card into its "+" version (the same upgrade as a merge, in the same place) for 60 Supplies (`TraderStock.SHARPEN_PRICE`), once per visit. "+" cards are listed but dimmed with the reason. Playtests ended runs with about 395 Supplies unspent; this gives them a use. The autopilot sharpens its rarest loadout card when it has 60 left after shopping. |

## Map events (built 22 December 2026)

From Orange's pick of "map events" on 22 December 2026: "?" stops on the route map with a short story and a choice, like a storm, a stranded climber or a hidden cache, for more variety between runs. All numbers are PROPOSALS.

| Rule | Detail |
| --- | --- |
| Where | An Event route point ("?" on a purple badge), weight 10 per act against climb 45, technical 18, rest camp 12, cache 18 and trader 10. Never on an act's first row or the row of rest camps before the crux, never straight after another event, and points that share a parent offer different non-climb kinds (the usual kind rules). About 1.6 per act; roughly one act in six has none. |
| Which event | Rolled when the mountain is made, from the events the act allows, with no repeats on one mountain while the act has unused ones. It uses its own random numbers, so it never changes the rest of the map. The map shows "Something on the trail" until you've been there. |
| Choices | Two or three per event. Each shows exactly what it does before you pick: Grip, Stamina, Supplies, points, max Grip, and the card it gives, upgrades or takes, by name (hover or pick it to see the card). A choice that needs Supplies is greyed out with the reason until you have them. |
| Gambles | Some choices are a gamble: "60%: ... Else: ...". The roll comes from the expedition's seed and the route point, so quitting and loading the save gives the same result. |
| Safety | An event can hurt but can't make you fall: Grip never drops below 1 there. Max Grip never goes below 20. |
| Cards | A card an event gives is one you don't own yet where the pool allows; if you already have it, it merges into the "+" version. An upgrade picks a loadout card that isn't "+" yet (techniques first, then equipment, then active cards). A trade gives away a random active card (needs at least two). |
| Controls | 1-3 pick a choice, the same key again (or Enter, or Choose) takes it, Esc clears the pick, Enter or Next leaves, D opens the deck. |
| Saving | Like a trader: the run saves at the stop before, so quitting mid-event undoes it and the event plays out the same way again. Events met count in the run's stats ("Camps, traders, events"). |

The seventeen events (five added for v0.2, see [V0_2_STORY.md](V0_2_STORY.md)), all in `scripts/events/map_event_library.gd` (add one there and the map starts using it):

| Event | Acts | Choices |
| --- | --- | --- |
| The Storm Rolls In | all | +5 Grip, -30 Stamina · 60%: +400 points, +10 Stamina, else -18 Grip · -15 Stamina |
| A Stranded Climber | all | 15 Supplies for an uncommon card · -35 Stamina, +45 Supplies · nothing |
| A Half-Buried Cache | all | -15 Stamina, +35 Supplies · 50%: a rare card, else -12 Grip, +15 Supplies · nothing |
| An Old Fixed Rope | I, II | 70%: +25 Stamina, +200 points, else -20 Grip · -15 Stamina, +150 points · nothing |
| A Mountain Hut | II, III | 35 Supplies for +25 Grip, +45 Stamina · -20 Stamina, +15 Grip · +25 Stamina |
| An Abandoned Camp | all | -20 Stamina, upgrade a card · a common equipment card · 50%: +40 Supplies, else -15 Grip |
| A Practice Boulder | I, II | -30 Stamina, upgrade a card · +8 Grip, -15 Stamina · +20 Stamina |
| The Old Cairn | all | +5 max Grip, +5 Grip · +40 Supplies, -5 max Grip · nothing |
| Another Expedition | all | trade an active card for an uncommon card · 25 Supplies for +20 Grip · +15 Stamina, +100 points |
| An Ice Cave | II | +30 Stamina · 50%: a rare card, else -15 Grip, -10 Stamina · nothing |
| A Snow Bridge | II, III | 65%: +300 points, else -20 Grip · -25 Stamina |
| The View from the Ridge | III | +20 Grip · +500 points · +30 Stamina |
| Gerald's Revenge | I | 10 Supplies for +10 Grip · 50%: +30 Supplies, +200 points, else -15 Grip, -10 Stamina · +10 Stamina |
| Biscuit Runs Off | I, II | -25 Stamina, an uncommon card · 50%: +40 Supplies, else -15 Grip · +10 Supplies |
| The Apex Drone Crashes | II, III | -25 Stamina, an uncommon card · 60%: +400 points, else -20 Stamina, -5 Grip · nothing |
| A Letter in a Tin | all | +15 Grip · -15 Stamina, +300 points · nothing |
| Mags's Old Route | I, II | 65%: +350 points, +15 Stamina, else -18 Grip · -20 Stamina, upgrade a card · nothing |

Pictures are code-drawn placeholders (`scripts/ui/event_art.gd`) in the act's colours, to swap for painted art later.

## Hand and passive row (Orange's playtest, 21 December 2026)

Orange: "The passive card should be less than the cards you actually play. At the moment I had 10 passive cards and only 2 or 3 cards in my hand." And: drag cards from the hand and drop them to play them.

All numbers are PROPOSALS, each one constant to change:

| Rule | Number | Where |
| --- | --- | --- |
| Technique slots in the passive row | 3 (was 8), plus Hands, Feet and Pack | `PlayerDeck.MAX_TECHNIQUES` |
| Climbing deck (active cards you take) | up to 10 (was a hand of 3) | `PlayerDeck.MAX_ACTIVES` |
| Hand dealt each section | 6, seeded per route point so previews stay exact | `PlayerDeck.HAND_SIZE`, `EncounterRunner.MAX_ACTIVE_CARDS` |
| Cards per decision window | 2 (was 1); the safer route ends the window | `DecisionWindow.MAX_PLAYS` |
| Reward mix | at most 1 technique, 1 equipment, 2 active | `RewardGenerator.MAX_PER_KIND` |

**Drag to play:** drag a card out of the hand and let go anywhere above the hand. A ring around the climber says what letting go does, or why the card can't be played. Keys and clicks still work (Q W E R T Y, then the same key or Enter).

**New active cards:** Brace (cancel the next hazard for 12 Stamina), Rest Step (free on a ledge: +6 Grip, +12 Stamina), Warm Up, Big Reach, Bolt Anchor, Crimp Focus.

**Balance** (`balance_report.gd`, 200 expeditions, with points targets and traders on every act). The autopilot now plays any hazard card in its hand (else the safer route) and Grip and Stamina cards when they wouldn't be wasted, and takes a reward card that fits the loadout.

| Autopilot | Summit before (main with traders on every act) | Summit now |
| --- | --- | --- |
| Careful, first card | 53% | 39% |
| Careful, random card | 51% | 46% |
| Sloppy, random card | 11% | 26% |
| Careful, no rewards | 13% | 45% |
| Passive | 0% | 0% |

What it means: a careful climber summits a bit less often than before, and a sloppy one more often, because the hand's Grip and Stamina cards forgive mistakes. Rewards barely change the autopilot's summit rate now. It only plays survival cards, and with 3 technique slots most score cards wait on the bench. A person who plays the score cards well will hit more points targets than the autopilot. Tried and set aside: a starter climbing deck of 5 (no Rest Step or Emergency Supplies) gave careful 33 to 38% and no rewards 29%; 4 technique slots gave careful 34% before the points targets; 3 cards per window changed nothing.

## Card upgrades (Orange's idea, 21 December 2026)

Orange: "Maybe we need a way to upgrade cards ... if you get the duplicate, you can merge them together for an upgraded version, or you can have multiple of the same cards in your deck."

- **Duplicates come up:** rewards and traders can offer a card you already have (they used to skip owned cards). "+" cards are never offered.
- **Merge or keep both:** taking one opens a choice. **Merge** turns your copy into its "+" version in the same place (build slot, climbing deck position or bench). **Keep both** adds a second card with the same rules; each copy is played on its own. If you only have the "+" version, the new card is simply kept as a second copy.
- **One level:** a card upgrades once. A later duplicate can merge with another plain copy, never into "++".
- **What "+" does** (proposals, `CardUpgrades`): flat amounts x1.5, rounded to 5 from 20 up (+10 Momentum becomes +15, +20 Grip becomes +30); multipliers grow by half their bonus (x2 becomes x2.5, x1.5 becomes x1.75, +0.5 score multiplier becomes +0.75). Cards with nothing to scale, the hazard wards, cost about a third less instead (Brace 12 to 8 Stamina). The card text is rewritten to match; a unit test checks every card.
- **No new card files:** "+" cards (`<id>_plus`) and copies (`<id>@2`) are made in code from the original, so every new card gets a "+" version for free and saved runs load them by id. Art and colours follow the original.

## Major challenges (built 22 December 2026)

From Orange's "Do all five" (22 December 2026), item 2: one big, harder climb at the end of each act with its own rules, like a boss fight. Each act's major challenge (crux) already existed as the top point of the act (9 or 10 moves, completion bonus x2.5), but it almost never ended a run. It now has two special rules each, a harder hazard set and better loot. All numbers are PROPOSALS for playtesting.

| Act | Major challenge | Rule | What it does |
| --- | --- | --- | --- |
| I | The Old Buttress | Pumped Forearms | Each move costs 1 more Grip than the one before (+0, +1, +2 ...). A resting ledge shakes it out. |
| I | | One Way Up | No safer route at hazards: only cards (Calculated Risk, Brace ...) answer them. The signpost shows "No way round". |
| II | The Great Icefall | Shifting Seracs | Every hazard that hits you makes each later hazard hit 6 harder. Answered hazards don't count. |
| II | | Bitter Cold | Resting ledges restore half the Stamina and no Grip. |
| III | The Summit | Thin Air | Every move costs a quarter more Stamina (rounded up). |
| III | | The Final Pitch | The last three moves score double points, and their hazards hit half again as hard. |

Other changes for major challenges:

- **Harder hazards:** +4 Grip on every crux hazard (`ExpeditionConfig.crux_hazard_add`), on top of the act's and the weather's.
- **A boss's test climb:** every generated section must survive a test climb before it's offered. Ordinary sections still do it with no cards and no choices. A crux now only has to be survivable for a climber who answers every hazard, from the act's test Grip and Stamina +15 (`crux_test_bonus`; it was +20 with hazards ignored). So ignoring its hazards can kill you, which is what makes it a boss.
- **Boss loot:** a crux's reward is one tier better (Steady → Strong → Outstanding).
- **Shown from the act's first stop** (v0.2, 24 Dec 2026): the map's act panel on the left names the act's major challenge under its weather ("AT THE TOP: THE OLD BUTTRESS") with each rule in a few words, so you can build toward it from the start of the act (`MapScreen.crux_rows`).
- **Shown everywhere:** the map's route panel lists the rules under SPECIAL RULES and says the reward is a tier better; the climbing view opens on a "MAJOR CHALLENGE" window with each rule in full; a gold plate under the next move lists the rules during the climb, and adds "Hazards now hit N harder" once the seracs shift. Every preview stays exact: the rules built into the moves change the move list itself, and the runner applies the others in forecasts too.

Screenshots: `documentation/previews/act_cruxes` (remake with `scripts/debug/crux_capture.gd`).

**How it's built:** a rule is a `CruxRule` resource (`resources/expedition/crux_rules/*.tres`), listed in each act's `crux_rules`. Rules that are built into the moves (Grip ramp, Stamina and rest factors, the final pitch) change the generated moves; the rest (no safer route, hazard escalation) are applied by `EncounterRunner` during the climb, through `RunState.hazard_bonus`. A new rule is a new resource plus, for a new kind of effect, a field on `CruxRule`.

**Balance** (`balance_report.gd`, the same 200 expeditions on main with map events, before → after):

| Autopilot | Summit | Falls on a major challenge |
| --- | --- | --- |
| Careful, best card | 57% → 48% | 0 → 10 |
| Careful, first card | 51% → 49% | 0 → 5 |
| Careful, random card | 54% → 53% | 0 → 5 |
| Sloppy, random card | 34% → 23% | 6 → 24 |
| Careful, no rewards | 48% → 43% | 0 → 10 |
| Passive | 0% → 0% | 25 → 37 (almost all Act I) |

What it means: a climber who answers hazards still gets through almost every major challenge (2 to 5% of runs end on one), and a sloppy one now falls on one in about one run in eight. The Summit is the hardest (most careful falls there), the Icefall punishes hazards you ignore, and the Old Buttress stays gentle enough for a first expedition. `scripts/tools/crux_report.gd` prints each act's crux from full Grip with no cards: Act I survives with hazards ignored, Acts II and III almost never do (2% and 4%), and with hazards answered they end on about 67, 36 and 24 Grip. Tried and set aside: Thin Air at x1.5 Stamina made the Summit fail its test climb even from full Grip.

## Hazard kinds and card batch 3 (22 December 2026)

From Orange's "Do all five" (timeline, 22 December 2026), item 3: more cards and hazards. All numbers are PROPOSALS for playtesting.

### Hazard kinds

Every hazard still pauses the climb first, and a ward (Calculated Risk, Brace, Read the Rock) or the safer route answers every kind the same way. An unprepared hit is always a slip: no points, no Momentum, combo and multiplier reset. What differs is what the hit takes (`BeatDefinition.hazard_kind`).

| Kind | Unprepared hit | Hazards |
| --- | --- | --- |
| Grip (unchanged) | Its damage in Grip. | Loose Rock, Rockfall, Wet Slab, Brittle Ice, Hidden Crevasse, Falling Ice, Cornice, Gusting Wind, Rotten Snow |
| **Draining** | Its damage in Stamina. Missing Stamina is paid in Grip, as always. | Midday Heat (Act I, Baking Wall), Altitude (Act III, Breathless Step) |
| **Rattling** | Half its damage in Grip (rounded up) and all your Momentum. | Snagged Rope (Act I, Rope Drag), Spindrift (Act II, Spindrift Gully) |
| **Numbing** | Half its damage in Grip and you go **Numb**: your next 2 movements each cost a quarter of its damage in extra Grip. A resting ledge clears it. | Verglas (Act II, Verglas Slab), Rime Ice (Act III, Rime-Coated Holds) |

- Two new hazards per act join the beat library (`scripts/tools/add_hazard_kinds.gd`, safe to run again). They fill Hazard slots like the old ones, so about two in five hazards are now a new kind.
- Weather and the act add to their damage as for any hazard. Every generated section still passes its no-cards test climb.
- Previews stay exact: Numb and Paced are part of `RunState` and are copied into every forecast.
- Where it shows: the "What's ahead" panel names the kind and says what a hit does; the map's route list and the next-move plate say "-9 Grip, Numb" and so on; the top HUD shows a chip while you're Numb or Paced.

### Keywords

Card and panel text uses these words exactly. Each one except Paced has a tooltip file in `resources/keywords`, so the card tooltips explain it.

| Keyword | Meaning |
| --- | --- |
| Draining | A hazard that takes Stamina instead of Grip. |
| Rattling | A hazard that takes half its damage in Grip and all your Momentum. |
| Numbing | A hazard that takes half its damage in Grip and makes you Numb. |
| Numb | Your next 2 movements cost extra Grip. A resting ledge or Warm Hands clears it. |
| Paced | Your next movements cost less Stamina (Pace Yourself). Shown on the HUD chip only, so it has no tooltip file. |
| Copies | Mirror Move fires the card to its left again, in its own place. |
| Spend all Momentum | Dig Deep and Send It use every full step of your Momentum; the rest stays. |

### Card batch 3

New mechanics: copying the card to the left, points that scale with a live value, lowering a hazard's damage before it lands, answers to one hazard kind, spending all Momentum, and "next N moves" effects. Built by `scripts/tools/build_card_batch_3.gd`; every card gets its "+" version from `CardUpgrades` as usual.

| Card | Kind | Rarity | Text |
| --- | --- | --- | --- |
| Mirror Move | Technique | Rare | Copies the card to its left. (+: copies that card's + version.) |
| Ice in the Veins | Technique | Uncommon | A success: +2 points for every 5 Grip you're missing. |
| Pitch by Pitch | Technique | Common | A success: +5 points for each success in a row. |
| Grit | Technique | Common | After a slip: +12 Momentum. |
| Patient Line | Technique | Uncommon | When you take the safer route: x2 its points. |
| Climbing Helmet | Equipment, Pack | Common | A hazard that hits you does 6 less damage. |
| Down Mittens | Equipment, Hands | Common | A Numbing hazard that hits you: 4 less damage, and no Numb. |
| Insulated Boots | Equipment, Feet | Common | A Draining hazard that hits you does 10 less damage. |
| Locking Carabiner | Equipment, Pack | Common | A Rattling hazard that hits you: keep your Momentum, +5 Grip back. |
| Dig Deep | Active (start, hazard, ledge) | Common, free | Spend all Momentum: +2 Grip per 3 spent. |
| Send It | Active (hazard, ledge) | Uncommon, free | Spend all Momentum: +0.2 multiplier per 10 spent. |
| Warm Hands | Active (start, hazard, ledge) | Common, 5 Momentum | Clear Numb and +10 Grip now. |
| Pace Yourself | Active (start, ledge) | Common, free | Your next 3 movements cost 4 less Stamina each. |

Rules worth knowing:

- **Mirror Move** follows strict left to right: it fires where it sits, under its own name, reading the values the cards before it left. Two Mirror Moves in a row both copy the nearest real card to their left; at the far left it copies nothing. Moving it changes what it copies, so it rewards arranging the row.
- **Hazard damage cards** fire on `hazard_hit`, before the hit lands, so a Climbing Helmet lowers the Stamina of a Draining hit and the Grip of the others. The kind cards only react to their own kind.
- **Patient Line** reacts when the safer-route move is climbed (not when you pick it), doubling the half points.
- The three kind-specific items are Common because they only help against one kind.
- **Locked at first** (Orange's ask, 22 December 2026): Patient Line opens with Guide Rope (finish 3 runs), Ice in the Veins with Precision Crampons (clear Act II), Send It with All In (score 30,000), Mirror Move with Unstoppable Pace (reach the summit). See PROGRESSION.md. The hazard answers stay open from the start.

Painted art: [NEW_CARD_ART_PROMPTS.md](NEW_CARD_ART_PROMPTS.md) has a Forge prompt for each new card and hazard. Pictures saved as `godot_project/assets/ui/cards/<card id>.png` (and `assets/ui/hazards/<name>.png`) replace the code-drawn placeholder with no code change, through the same `ArtSlots` as event and kit pictures (older cards too).

### Balance

`balance_report.gd`, 600 expeditions each, on main with map events and major challenges, before and after. The autopilot now also plays Dig Deep and Pace Yourself when they would help, like its other Grip and Stamina cards.

| Autopilot | Summit before | Summit after | Avg score before → after |
| --- | --- | --- | --- |
| Careful, best card | 48% | 37% | 30,400 → 33,900 |
| Careful, first card | 50% | 44% | 18,500 → 17,500 |
| Careful, random card | 55% | 47% | 18,000 → 17,000 |
| Sloppy, random card | 25% | 24% | 11,900 → 11,700 |
| Careful, no rewards | 44% | 41% | 16,100 → 15,700 |
| Passive | 0% | 0% (clears Act I 17%, was 7%) | 900 → 1,200 |

What it means:

- **The new hazards change little.** Tested on their own (old card pool, new hazards) and the other way round, the drop comes from the cards. The careful autopilot answers every hazard with a ward or the safer route, so a hazard's kind rarely matters to it; the sloppy one, which takes hits, is unchanged. The Act I hazards are gentler on Grip, so the passive autopilot gets further.
- **The bigger card pool lowers the careful autopilot's summit rate.** Most new cards answer hazard hits (Helmet, Mittens, Boots, Carabiner, Grit) or build score (Mirror Move, Pitch by Pitch, Ice in the Veins, Patient Line, Send It). The careful autopilot never takes a hit and only plays survival cards, so to it these are empty picks, and with 48 cards instead of 35 each offer holds fewer of the cards it uses and fewer duplicates to upgrade. Removing any one group of new cards didn't bring it back; it's the pool size.
- **"Best card" scores more but summits less:** it takes the rare Mirror Move over a survival technique.
- A person who takes hits or plays for points gets real use from these cards, so expect a smaller effect in play. Four of the new cards are now locked behind milestones (see "Locked at first" above), so a first run's offers stay closer to the old pool. The autopilot plays with every card open, so these numbers don't change.

Next to tune after a human playtest: how often the new hazard kinds appear (piece weight 1.0 each) and Numb's size (a quarter of the damage per move).

## Profiles and saved runs (Orange's ask, 22 December 2026)

- Four profiles. Each keeps its own unlocks, grades, June's pages, Summit Log, guided-climb tips and saved runs; a new run uses only that profile's unlocks. Settings are shared.
- Three saved runs per profile (proposal). Start run takes a free slot; with all full, the player picks one to replace.
- Deleting a run or a profile always asks first. Deleting a profile clears everything of it, for good.
- The save, profile and tips from before profiles move into Profile 1 once, so nobody loses progress.
- Profiles and saved runs can be renamed; each profile has a colour (8) and a picture (12, cropped from the card and hazard art).
- Rules and file layout in PROGRESSION.md "Profiles and saved runs".

## Past runs (v0.3, Orange's ask, 27 December 2026)

- Progress → Past runs (H, or the fifth plaque) lists every finished run of the profile, newest first, numbered by the profile's runs. The page beside the list shows the chosen run: how it ended ("Grip ran out on Pine Crack, Act II", "Summit, then fell 3 pitches above it"), its height, biggest move and pitches topped, its best pitch and time, every card in the deck with how often it was played (most played first, the top three marked in gold, unplayed cards greyed), and its gear. Totals across the top: runs, summits, highest run, biggest move and the most played card over the whole log.
- Kept per profile in `history.json` beside `profile.json`, the newest 100 runs. Deleting a profile deletes it. Only finished runs go in, the same ones the Summit Log counts.
- Pitches now count plays per card (PitchResult.plays, by deck key so a "+" card counts apart), and RunStats keeps them per pitch. No rule or balance numbers changed.
- A profile from before the log keeps its last 8 runs (the old recent list) as older lines with only result, grade, kit and tally; they say so on the page.
- Screenshots: `scripts/debug/run_history_capture.gd` (fills a throwaway profile with real headless v0.3 runs). Tests: `tests/unit/test_run_history.gd` and the menu flow scenario `past_runs_open_from_progress_and_list_every_finished_run`.
