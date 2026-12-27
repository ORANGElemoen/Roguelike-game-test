# v0.3 balance (December 25, 2026)

## The dashboard

`scripts/debug/balance_dashboard.gd` plays whole runs on the real mountain with `PitchExpeditionSim` (the real map, `ExpeditionState`, card and gear offers, Prue's stall, events and camps) and prints one report:

```
godot --headless --script res://scripts/debug/balance_dashboard.gd -- --runs=60 --label=NAME --out=DIR [--grade=G] [--only=smart,first,novice]
```

- Players: **smart** (skilled bot, picks for its build, buys gear first), **first** (skilled bot, takes the first card and gear, what `--smoke-expedition` does), **novice** (novice bot, first picks). Four kits each, so 240 runs per player at `--runs=60`. About 80 seconds for all three.
- Each report: summit rate by kit, how far runs get, Grip on reaching each act, turns and damage per stop kind and act, where runs fall, end deck and rack size, Fingertips use, card pick and play rates, gear pick rates. `--out` saves `NAME.json` and `NAME.md` for comparison.
- The game's `--smoke-expedition` now chooses stops with `PitchExpeditionSim.choose` and its pitch autoplay re-plans after a draw like `PitchBot.play_turn`, so it gives the same runs as the dashboard's "first" player: 5 of the same 15 seeds summit in both.

Reports for each step are in `documentation/balance_reports/`; the chart is `summit_rate_by_fix.png`.

## Targets at Grade 0

Skilled with good picks 45 to 60%; skilled with careless picks 20 to 35%; a novice gets through Act I nearly always. Higher Grades take the rate down.

## Fixes, one at a time

| Step | Skilled, good picks | Skilled, first card | Novice reaches Act III |
|---|---|---|---|
| Before | 11% | 5% | 3% |
| 1. Camp above each crux | 17% | 7% | 5% |
| 2. Softer crux hits | 24% | 12% | 8% |
| 3. Shorter cruxes | 32% | 15% | 16% |
| 4. Softer Acts II and III | 47% | 32% | 19% |

Grade 4 after all four: 28% and 15%.

| Step | Skilled, good picks | Skilled, first card | Plain pitch turns | Grade 4 (good / first) |
|---|---|---|---|---|
| After step 4 | 47% | 32% | 2.8 | 28% / 15% |
| 5. Longer pitches | 45% | 32% | 3.4 | 23% / 13% |

### 1. The camp above each crux gives back 75% of the missing Grip (was +10)

- **Problem:** runs reached Act III with 22 of 60 Grip on average.
- **Why:** damage per pitch doubles from Act I to II (9 to 18) but Grip never refills; the act camp gave back only 10.
- **Solution:** `ExpeditionState.PITCH_ACT_CAMP_SHARE = 0.75` of the missing Grip.
- **Gain:** each act starts near full (Act III arrival 22 to 48), so a run is lost to the act you're in, not to an earlier act's leftovers. A big heal between acts is usual for the genre.
- **Risk:** Grip carried between acts matters less. Within an act it still matters, and Fingertips is still once a run.
- **Test:** `test_the_camp_above_a_crux_gives_back_most_of_the_missing_grip`; dashboard 01.

### 2. A crux's hits start at the act's top damage (was top + 2)

- **Problem:** Act II's crux took 46 Grip from climbers arriving with 40; it ended a third of all runs.
- **Why:** a crux added +2 to every hit before the 20% a turn growth, so its late turns hit very hard.
- **Solution:** crux base damage is the act's top damage.
- **Gain:** the crux stays the act's hardest climb, but a prepared deck can take it.
- **Risk:** Act I's crux is now gentle (about 9 Grip for a skilled player). Fine for the first act; watch it in playtests.
- **Test:** `test_crux_hits_start_at_the_acts_top_damage`; dashboard 02.

### 3. Cruxes are 1.6x the act's tallest pitch (was 1.9x)

- **Problem:** cruxes lasted 5 to 6 turns, and the hit grows 20% each turn, so turns 5 and 6 decided runs.
- **Why:** the length, more than the starting hit, made cruxes a Grip tax.
- **Solution:** `PitchRunSim.CRUX_FACTOR = 1.6` (Act I crux 87 to 74 m, Act II 175 to 147 m, Act III 350 to 294 m).
- **Gain:** cruxes take 4 to 5 turns; long enough to need a plan, short enough to finish.
- **Risk:** fewer metres to score on the crux. The overshoot reward still pays for sending it.
- **Test:** dashboard 03; the map's act panel shows the new heights.

### 4. Acts II and III hit softer at Grade 0 (Act II 5 to 8, Act III 7 to 10; were 6 to 9 and 9 to 12)

- **Problem:** with the cruxes fixed, Act III's plain pitches became the top killer (16 damage each on 36 Grip).
- **Why:** Act III's range was set for v0.2's longer runs; Grades add 6% a Grade on top.
- **Solution:** `PitchDefinition.HIT_RANGES = [[4, 6], [5, 8], [7, 10]]`.
- **Gain:** skilled play summits about half the time at Grade 0, and the Grades have room to climb (Grade 4: 28%).
- **Risk:** expert players may find Grade 0 easy; that's what the Grades are for.
- **Test:** dashboard 04 at Grade 0 and Grade 4.

### 5. Plain pitches take 3 to 4 turns (heights x1.25, storms 1.2x, the hit grows 15% a turn)

- **Problem:** a plain pitch took about 2.8 turns; the target is 3 to 4, so each pitch has a turn to set up and a turn to cash in.
- **Why:** pitches were short for the deck's climb per turn, so most were over before the mountain's moves mattered.
- **Solution:** Act I plain heights 38 to 58 m (were 30 to 46), still doubling each act; storm pitches 1.2x a plain pitch (were 1.4x); cruxes unchanged (`PitchRunSim.CRUX_BASE`); the hit grows 15% a turn (was 20%) so the extra turn isn't a Grip tax.
- **Gain:** plain 3.4 turns, storms 4.1, cruxes 4.6 for a skilled player, with the summit rate held (45% and 32%).
- **Risk:** the Grades bite harder (Grade 4: 23% and 13%, were 28% and 15%). Trimming Flow (0.25 to 0.2 a move) was tried and dropped: it hit the Hum build hardest (28%).
- **Test:** dashboard runs 05 to 12 with `--set=` knobs (escalate, height, storm, flow), and 05_longer_pitches on the baked numbers.

The dashboard takes `--set=escalate=0.15 --set=height=1.25 --set=storm=1.2 --set=flow=0.2` to try numbers without editing code; the report prints the knobs it used.

### 6. Five weak cards made playable

- **Problem:** Body Weight, Hang Tough, Let Go, Run It Out and Lock Off were rarely played (Lock Off 0.17 times a run) and the Iron Grip and On the Edge builds had few cards worth a slot.
- **Why:** each was dead in a common case: Body Weight with no Brace, Hang Tough at full Grip, Let Go cost too much Grip, Lock Off cost 2 for one effect.
- **Solution:** Body Weight climbs 3 m plus 1 m per Brace (was 1.5 m per Brace, nothing without); Hang Tough Braces 3 plus half your missing Grip (was 0.4 of it); Let Go loses 4 Grip and draws a card (was 5, no draw); Run It Out climbs 8 m (was 7); Lock Off costs 1, 0 upgraded (was 2 and 1). The bot also plays Lock Off after the other Brace cards.
- **Gain:** plays a run rose for all five (Lock Off 0.17 to 1.09, Run It Out 0.64 to 0.90, Let Go 0.49 to 0.69); summit 45% to 47% with good picks and 32% to 36% with first picks; Iron Grip decks 50% to 60%.
- **Risk:** small. These are commons and one uncommon.
- **Test:** `test_hang_tough_braces_at_least_three`, `test_upgrades_raise_numbers`; dashboard 13 (before) and 14 (after).
- **Tried and dropped:** a new Hum Brace card, Dead Point (Brace 2 plus 3 per move played this turn). With the bot playing it after its moves, it still cost runs (first picks 35% to 21% with it alone), because it took a common slot from stronger cards and rarely beat Chalk Up for one Stamina.
- **What pick rates can't show:** the dashboard's picker chooses by rarity and build, not by card strength, so these cards' pick rates didn't move (about 11%). Plays and summit by build are the useful signals until people playtest.

### 7. The same five cards, a second pass (Orange asked to rework the numbers)

- **Problem:** after step 6 the five cards were usable but plain: each did a bit more of what it did before.
- **Why:** a build card should pay off most inside its build, so picking it is a real choice.
- **Solution:**
  - Body Weight: 2 m plus 1.5 m per Brace (upgraded 2 m per Brace). Weaker alone, much stronger in a Brace deck.
  - Hang Tough+: costs 0 (was Brace 6).
  - Let Go: draws 2 (was 1).
  - Run It Out: 10 m, lose 4 Grip (upgraded 14 m, lose 3). Lower Grip feeds On the Edge's other cards.
  - Lock Off: doubles Brace and draws a card.
- **Gain:** first-pick runs 36% to 43%; good picks hold at 47%; Iron Grip decks 60% to 65%. Grade 4: 23% and 16%.
- **Risk:** the gap between good and careless picks narrows (47% against 43%), so picks matter a little less. Watch in playtests.
- **Test:** each card alone and all five together on 160 runs per player, then 15_cards_rework on 240.

### 8. The Hum build gets some Brace

- **Problem:** Hum decks summited 25% of the time against 53 to 68% for the other builds, and the Alpinist kit (which starts as Hum) only 32%.
- **Why:** Hum decks were reaching Act III and falling there. They climb fast but had no Brace of their own, so every Act III hit landed in full.
- **Tried first:** five single-card speed buffs, Hum-aware gear picks, a Brace-per-move power card, and making Flow State easier to find. None lifted Hum more than a few points, and some lowered the total.
- **Solution:** Flash, the Hum card every Alpinist run starts with, now also gives Brace 3 (Brace 5 upgraded).
- **Gain:** Hum decks 25% to 41%; Alpinist kit 32% to 52%, now level with the other kits; good picks 47% to 52%; first-pick runs 43% to 46%. Grade 4: 30% and 18%.
- **Risk:** Grade 0 is a little easier. Grade 4 is still hard, so I left it.
- **Test:** each variant on 160 runs per player, then 16_hum_flash_brace on 240.

### 9. Route hints for new players (Grade 0)

- **Problem:** a careful new player (the dashboard's careful bot) clears Act I, falls in Act II and never summits.
- **Why:** the gap is planning a turn, not the numbers. Easing the whole mountain lifted good picks to 61% (Escalation 0.10), 73% (Grip 80) or 86% (hits x0.75) but careful players only to 2%, 8% and 9%. A Fingertips in every act gave careful 1%.
- **Solution:** at Grade 0, the pitch screen has a "Show a good line (H)" button (the controller's left stick press too). It numbers the cards of the best line for this hand on the cards, says what the line climbs and what End turn would then say, and gives one tip on why (Flow order, Brace for a big hit). It never plays for you, stays on until turned off, and can be turned off in Settings (Route hints). The first pitch's last lesson step mentions it.
- **Gain:** a careful player who follows the line only on turns where End turn warns of a fall or a big hit summits 24% of the time, up from 0%. Good players aren't affected: it uses the same planner as the skilled bot.
- **Risk:** players may lean on it instead of learning. It's limited to Grade 0, says why each line works, and is off on every higher grade.
- **Test:** pitch flow test h_shows_a_good_line_and_it_climbs_what_it_says (the line climbs the metres it says); dashboard 17_route_hints_careful (--set=hints=-1).

### 10. A Grade ladder for the turn-based climb

- **Problem:** the eight Grade rules were v0.2 rules (points targets, trail Stamina, slips, v0.2 camps and caches). The pitch has none of those, so in a v0.3 run they did nothing, and the only change per grade was a hidden 6% more damage. The Choose your climb screen still described the v0.2 rules.
- **Why:** Grades are the long ladder that keeps people climbing (like Ascension). Each one has to change something you can feel and read.
- **Solution:** a v0.3 ladder (DifficultyGrades.pitch_rules), each grade keeping the ones below it:
  1. Thin air: the mountain hits 5% harder.
  2. Cold hands: 55 Grip to start and at most, not 60.
  3. Short rests: rest camps give back 25% of your most Grip, not 30%.
  4. Steep pitches: every pitch is 5% taller.
  5. Cold camps: the camp above each crux gives back 60% of the missing Grip, not 75%.
  6. Scarce caches: supply caches give no Grip and half their Supplies.
  7. Storm season: the mountain's hits grow 3% more each turn.
  8. Loose rock: every hit is 1 Grip bigger.
  The grade names and rule text on Choose your climb, Progress and Kit ladders follow the v0.3 rules; v0.2 mode keeps the old ones.
- **Gain:** good picks 57/49/46/42/35/32/29/25/14% at grades 0 to 8; first picks 46/40/36/36/31/24/22/17/14%. Each grade is a step (v0.2's skilled ladder was 62 to 12%).
- **Risk:** Grade 8's single extra Grip per hit is a big jump (25% to 14%), on purpose, as the last step.
- **Test:** unit test test_v03_grades_change_the_pitch_run; dashboard at every grade (18_v03_grades.json, v03_grade_ladder.png).

### 11. Daily Climb twists and challenge routes in the turn-based climb

- **Problem:** several Daily Climb twists and challenge route rules were v0.2 rules that did nothing in a v0.3 run: the gift card (a v0.2 card), Long Light (trail Stamina), Warm Camps and Cold Snap (v0.2 camps and starting Grip), Glass Grip (60 Grip is v0.3's normal), The Long Haul (trail Stamina), Free Solo (v0.2 equipment) and Storm Front (v0.2 hazards). The routes' mountains were proven climbable only in v0.2.
- **Why:** the Daily Climb and the routes are the "something new today" reasons to come back. A twist that does nothing breaks the promise on the card.
- **Solution (SpecialRuns.pitch_rules_on, on top of the grade's v0.3 rules):**
  - Gift: one of six v0.3 climbing cards joins your deck. Long Light: each walk gives 3 Grip back (shown on the map). Warm Camps: rest camps give back 15% more of your most Grip. Cold Snap: you start 10 Grip below your most.
  - Glass Grip: 50 Grip at most. The Long Haul: camps give back twice as much, but the camp above each crux gives nothing. Free Solo: no gear from rewards or Prue; you start each pitch with Pace +3 and 10 more Grip at most. Storm Front: every hit is 2 Grip bigger.
  - Each route climbs a v0.3 mountain (pitch_seed) that the skilled bot summits both picking well and taking the first card.
- **Gain:** skilled summit on 40 other mountains with each route's rules: Prue's Run 60%, Glass Grip 43%, The Long Haul 50%, Lean Season 65%, Free Solo 28% (8% with no Pace), Big Wall Only 48%, Storm Front 30%. Daily Climbs across eleven days of twists: 35 to 60% (20 mountains each).
- **Risk:** the routes no longer get harder strictly in their unlock order (Lean Season is easier than Glass Grip). Their order is a lore order too, so I left it.
- **Test:** unit tests test_daily_twists_work_in_a_pitch_run, test_challenge_routes_work_in_a_pitch_run, test_every_challenge_route_can_be_summited_in_v03.

### 12. Above the summit (endless)

- **Problem:** the v0.3 plan has an endless mode, but a summit simply ended the run, so a good run had nowhere to go and a strong deck was never tested to its limit.
- **Why:** a run that can keep going gives every summit a score to chase and makes the last cards and gear picks still matter. In the lore, the mountain keeps going and starts keeping Jeff's memories.
- **Solution:** after a v0.3 summit the game asks "Climb above the summit / Head down". Above, the run climbs one named pitch after another (a storm pitch every third, a crux-hard one every fifth), each hitting 10% harder and 4% taller than the last, with a card pick after each, gear after storm and crux pitches, a rest at the summit register first (like the camp above each crux) and a camp every fourth pitch. A fall ends it, and the summit still counts. Metres above add to the score; the profile keeps the most pitches above (best_above), and the end screen says how far you got.
- **Gain:** summit rates unchanged (52% and 46%). Summited skilled runs climb 4.2 pitches above on average (median 3, most 34); first-card runs 2.6 (median 2, most 10). A good deck goes clearly further, so picks matter to the end.
- **Risk:** a run now saves before each pitch above the summit (ExpeditionGame.above_checkpoint) and Continue carries on up there with no question (resume_above). The save round trip has a unit test; loading through the menu hasn't been played end to end yet.
- **Test:** unit test test_pitches_above_the_summit_get_harder_and_end_on_a_fall; pitch flow test after_the_summit_enter_climbs_above_until_a_fall; dashboard 19_above_the_summit.

## Not changed yet

- New players (route hints in step 9 are the first answer). The dashboard now has a fourth player, **careful**: it takes the first card offered and plays its biggest moves first, but Braces first whenever the End turn button warns of a fall or a hit worth over a third of its Grip. It clears Act I every time, then falls in Act II (71% of runs), and never summits. Easing the whole mountain doesn't fix that: Escalation 0.10 or storm height 1.0 lift good picks from 52% to 61% but careful only to 2%. The gap is skill (planning a turn around the intent), so the answer is teaching and a beginner option, not lower numbers. Not built yet.
- Fingertips catches 62 to 67% of skilled runs (it was over 80% before steps 6 to 8) and 100% of careful runs. It works as a safety net.

## Step 13: camps choose Rest or Train, Prue lightens the pack (25 Dec 2026)

- **Problem:** in v0.3 a rest camp only healed, and the deck could only grow. The keep/cut/add review found no decision between pitches except card and gear picks, and no way to upgrade a starter card.
- **Why it matters:** choices about the deck between fights are where deck-builders get their replay value; "heal or get stronger" is a real trade when Grip is fine.
- **Solution:** a rest camp offers Rest (the old heal) or Train (upgrade one card: up to six different cards, the build's own first, each shown as its upgraded version; no Grip back). Prue's stall adds "Lighten the pack": for 60 Supplies she takes one card out (starter cards offered first), never below 6 cards. Supply caches are unchanged.
- **Gain (400 runs per kit, Grade 0):** the good-picks player, who trains when Grip is at 70% or more and has a spare Chalk Up removed when Supplies are left, summits 50% → 55% (training alone 54%). The take-the-first-card player always rests and is unchanged at 42%, so the gain is for skill, not free.
- **Risk:** a player who trains at low Grip can fall in the next act; the Rest tile shows the heal and current Grip. Grade 0 gets a little easier for skilled play.
- **Test:** unit test test_camps_train_a_card_and_prue_lightens_the_pack; the Prue flow test now expects the sixth tile; Free Solo's v0.3 mountain seed moved 37 → 41 so the skilled bot still proves it climbable. Dashboard knobs: --set=train=9 turns training off, --set=lighten=0 turns removal off.

## Step 14: longer pitches (26 Dec 2026, Orange's pick from the playtest)

- **Problem:** a pitch ended in about 3 turns (dashboard: plain 3.3, storm 4.1, crux 4.4; 1.8 to 3.5 by build in pitch_diag). Powers (they last the pitch), Pace, the two-turn serac warning and the storm's growing hits rarely mattered, and a deck barely cycled once.
- **Why it matters:** the turn is the game's decision. Three turns a pitch leaves one real plan (climb or Brace) and no time for anything set up to pay.
- **Solution:** plain and storm pitches are 1.4 times taller (Act I 53 to 81 m, was 38 to 58), cruxes 1.3 times (96, 191 and 383 m, were 74, 147 and 294), the mountain's first hit is 10% lighter (`PitchDefinition.hit_scale` 0.9) and its hits grow 9% a turn instead of 15% (`escalate_default`), so a whole pitch hurts about as much as before.
- **Gain (120 runs per kit, Grade 0):** turns per pitch plain 4.5, storm 5.6, crux 5.6 (was 3.3, 4.1, 4.4). Summit rates held: good picks 57% (was 59%), first picks 49% (46%), careful 1% (1%). Powers get played more (good picks per run: Belay 1.0 → 1.4, Iron Will 0.4 → 0.8, Train 0.2 → 0.5).
- **Grades** still step down: good picks 57/49/39/36/31/25/22/19/12% at grades 0 to 8 (40 runs per kit from Grade 1), first picks 49/43/40/39/39/38/29/22/8%.
- **Risk:** runs take about a third longer to play. Long Haul with good picks summits 50% (58% before) while first-pick Long Haul rose to 48% (36%), so Pace didn't gain as much as hoped: a Pace deck Braces little, and more turns mean more hits. Train is still rarely worth its 2 Stamina.
- **Test:** all suites, including `test_every_challenge_route_can_be_summited_in_v03`; dashboard `--set=height=`, `--set=crux=`, `--set=hits=`, `--set=escalate=` try other numbers.

## Step 15: each major challenge has its own moves (26 Dec 2026, Orange's pick)

- **Problem:** the three major challenges played like a tall plain pitch: the same rockfall, gusts and pump, only harder from turn 1. The game's three biggest moments didn't feel different from each other.
- **Why it matters:** the lore gives each its own character (the Old Buttress's loose rock and pumped forearms, the Icefall's shifting seracs and bitter cold, the Summit's wind and whiteout), and a boss you learn is a reason to come back.
- **Solution (`PitchDefinition._crux_move`, all shown ahead like any move):**
  - The Old Buttress: a loose block every third turn (x1.6, warned two turns ahead like a serac), pumped forearms between (adds 2 Pumped cards).
  - The Great Icefall: a serac every third turn, each 0.15 bigger than the last (the icefall shifts), bitter cold between (-1 Stamina next turn).
  - The Summit: a cornice breaks every fourth turn (x1.8), a whiteout hides a card (draw 1 fewer next turn), ridge wind takes Stamina.
  - The mountain panel names the challenge, the map's route panel and act panel list its moves, and long moves shrink to fit the panel (Gust and Pump lines ran off its edge before).
- **Gain (120 runs per kit, Grade 0):** summit rates unchanged (good picks 58%, first picks 47%). Damage per crux: Act I 5.8 → 8.3, Act II 15.9 → 21.3 (falls there 4% → 7% of runs), Act III 23.0 → 19.2 (falls 8% → 4%), so the Icefall is now the hardest of the three, as in the lore.
- **Risk:** Act II's crux is harder for new players. The pitches above the summit that are crux-hard use the Summit's moves.
- **Test:** unit `test_each_major_challenge_has_its_own_moves`; pictures `scripts/debug/crux_moves_capture.gd`.

## Step 16: a first Prue's stall you can use (26 Dec 2026, Orange's pick)

- **Problem:** in the playtest the first stall came after two pitches with 34 Supplies, and nothing cost less than 50, so the first visit was a shop you could only look at.
- **Why it matters:** the stall is where a player first steers a build on purpose; a dead first visit teaches them to skip it. Prue's own line already promised a sale ("Whatever's on sale, she'll tell you it's a mistake") that v0.3 didn't have.
- **Solution:** one of Prue's three cards is on sale at half price, rounded to 5 Supplies (25, 40 or 55 by rarity; `ExpeditionState.PRUE_SALE`, `sale_price`). The card wears a SALE tag and the full price is struck through under the sale price. How to play, the map's stall panel and the stall all say so.
- **Gain (120 runs per kit, Grade 0):** good picks 58% → 59%, first picks 47% → 50%: a small lift, mostly for players who would have left the stall empty-handed.
- **Risk:** cheaper cards make decks grow a little faster; Lighten the pack (60) still costs full price.
- **Test:** unit `test_prue_puts_one_card_on_sale`.

## Step 17: Pace stays (27 Dec 2026, the v0.3 plan's open question, Orange's pick)

- **Problem:** v0.3 has two ways for moves to grow: Flow (a multiplier that rises with each move in a turn and resets at the mountain's turn) and Pace (flat metres on every move, built up over the whole pitch). The plan asked whether Pace earns its place or is clutter to cut, since Orange likes v0.3 simple.
- **Study:** `scripts/debug/pace_study.gd`, 150 runs per kit per rule (600 per player), Grade 0, good-picks and first-pick players, with `PitchRunner.measure_sources` scoring each move again without Pace and without Flow. Four rules: as now, Pace off (every Pace gain x0), Pace x1.5, Flow off. Results in `documentation/balance_reports/pace_study/`.
- **What it showed:**
  - Pace carries one build and only that one: 45% of a Long Haul deck's metres come from Pace (Flow 11%), against 2 to 4% in the other builds, where Flow gives 12 to 25%. The two don't overlap: Flow rewards many moves in one turn (The Hum), Pace rewards setting up over a long pitch (Long Haul), which is what step 14's longer pitches were for.
  - Cutting Pace breaks the game: Long Haul decks summit 57% → 19% and the Big Wall kit 61% → 16% (good picks); all runs 58% → 43% for good picks and 52% → 28% for first picks, because Warm Up and Grind are taken by every kind of deck.
  - Flow off costs less (good picks 58% → 47%, The Hum 49% → 32%), so Pace is the bigger of the two.
  - Pace x1.5 lifts Long Haul to 70% and first picks to 60%: too generous for Grade 0.
- **Decision:** keep Pace as it is; no rule change. It is the only thing that makes a long pitch reward planning, it is the Long Haul build, and the numbers sit right (Long Haul 57% beside Iron Grip 78%, On the Edge 64%, The Hum 49%).
- **Follow-ups the study points to:** The Hum is now the weakest build for good picks (49%); Train is still rarely played (0.4 a run).
- **Test:** the game's rules are unchanged (`pace_scale` 1.0 and `measure_sources` off by default); all suites. Charts: `pace_study_charts.py`.

## Step 18: Train becomes Pace Yourself (27 Dec 2026, Orange's pick)

- **Problem:** the Long Haul power Train (2 Stamina, Pace +3 from the next turn on) was played 0.4 times a run. It cost two of a turn's three Stamina and did nothing the turn it was played, and the camp's new Train action shared its name.
- **Why:** two causes. The card was slow and dear, and the balance players undervalued it: their planner scored a new power at a flat 6 points, so a power that pays only from next turn never looked worth 2 Stamina. The planner now counts about two more turns of a power's Pace per turn; with that alone, Train is played 1.4 times a run.
- **Study:** five versions with the improved planner, 150 runs per kit each, Grade 0 (`--set=train_card=cost/now/per_turn` on the dashboard). Good picks, plays per run and Long Haul summit: 2/0/3 (before) 1.38, 54%; 2/4/3 1.62, 56%; 1/2/2 1.69, 58%; 1/0/3 1.66, 59%; 1/3/3 1.80, 60%. All runs: 58% → 60% good picks, 52% → 54% first picks.
- **Solution:** 1/3/3. The card is renamed Pace Yourself (its painting's own name, and no clash with the camp's Train): 1 Stamina, "Pace +3 now, and +3 every turn this pitch"; upgraded +4 and +4. Its id stays `train`, so saves, chalk marks and its painting carry over.
- **Gain:** Long Haul good picks 54% → 60%, still below Iron Grip (73%) and On the Edge (78%); played 1.38 → 1.80 a run.
- **Risk:** a Long Haul deck that draws it early climbs faster; first-pick Long Haul barely moves (51% → 52%), so it rewards building for it.
- **Test:** all suites; chart `train_card_charts.py`; card picture `card_before_after_capture.gd`.

## Step 19: Daily Climbs are fair; Long Light toned down (27 Dec 2026, Orange's pick)

- **Problem:** in v0.2 some Daily Climbs summited far less often than normal runs (Alpinist days about 8%). The question was whether v0.3's Daily Climbs still do.
- **Study (`scripts/debug/daily_study.gd`):**
  - 330 real days (from 1 January and 10 August 2027) played as Daily Climbs and, on the same mountain and kit, with normal rules. Good picks: 62% daily against 57% normal; first picks 54% against 54%. Borrowed-Alpinist days now summit 62% (good picks) and 67% (first picks), so v0.2's problem is gone. Days spread from about 30% to 80% by twist pair, but the same mountains with normal rules spread the same way, so the spread is the mountain, not the twists.
  - Each twist alone on 300 different mountains against no twist (`DailyClimb.force_twists`, study only). No twist: good picks 61%, first picks 50%. Every twist sits within a few points of that or a little above, except Long Light at 3 Grip a walk: 75% and 64%, the only twist that changed a day a lot. Borrowed Rack is 56% for good picks because the Alpinist kit itself is a little weaker, not because of the twist.
- **Solution:** Long Light gives 1 Grip a walk, not 3 (`DailyClimb.PITCH_TRAIL_GRIP`).
- **Gain:** Long Light days 75% → 68% (good picks) and 64% → 55% (first picks), now in line with the other kind twists (Prue's Day 66 and 58, Hard Rock 66 and 57). Tried 2 Grip first: 73% and 61%, still the kindest by far.
- **Risk:** Long Light now reads as a small gift, as the other twists do.
- **Test:** unit Daily Climb tests (Long Light's Grip comes from the constant); chart `daily_study_charts.py`; results in `documentation/balance_reports/daily_study/`.

## Step 20: five new cards and three pieces of gear (27 Dec 2026, Orange's pick)

- **Problem:** each build had six or seven cards, and three builds had no gear of their own, so runs of one build played much the same.
- **What's new** (each widens a build with a second way to play it):

  | Piece | Build | What it does |
  |---|---|---|
  | Plant Your Feet (0, uncommon skill) | Iron Grip | Pace +1 for every 3 Brace you hold (a bridge to Long Haul). |
  | Tick Marks (0, common skill) | The Hum | Brace 2, plus 3 for each move already played this turn. Draw 1. |
  | Crescendo (1, uncommon crimp move) | The Hum | Climb 3 m, plus 3 m for every 0.25 Flow above x1. |
  | Fixed Line (1, common jug move) | Long Haul | Pace +2, then climb 4 m. |
  | Dig Deep (0, uncommon skill) | On the Edge | +1 Stamina, +1 more for every 6 Grip missing. Draw 1. Gone for this pitch. |
  | Camp Stove (common gear) | Long Haul | Start every pitch with Pace 2. |
  | Torn Mitts (common gear) | On the Edge | +4 m on every move while Grip is below half. |
  | Worry Beads (uncommon gear) | The Hum | +2 m on every move for each move already played this turn. |

- **How they were tuned:** a head-to-head test. Every run starts with the new piece (cards given twice, so once upgraded) against an existing piece of the same kind and rarity, 600 runs for each player. Round 1 found five pieces too weak: the first Plant Your Feet (lose all Brace for Pace) did worse than no card at all, and the three gear pieces each cost the whole game 1 to 5 points. Three rounds of changes brought every piece within about 5 points of its partner (chart `new_cards_head_to_head.png`; Dig Deep, at +6 on Let Go, is the strongest).
- **Gain:** whole game (600 runs each): good picks 60% → 59%, first picks 54% → 59%; Grade 4: 35% → 38% and 33% → 38%. First-pick Hum decks 51% → 62%. Every new card is played (Tick Marks 5 times a run, Fixed Line 3 to 6, the rest 1 to 2).
- **Risk:** good-pick Hum decks stay at 48%, so The Hum is still the weakest build for a careful player; the test players' card picker goes by rarity and build, not strength, so a person may find some pieces stronger or weaker than these numbers say. Two challenge routes needed new v0.3 mountains (Lean Season 33 → 34, Big Wall Only 192 → 193) because the new pieces changed what their fixed seeds offer.
- **Art:** stand-ins until Forge is back. The cards borrow unused v0.2 paintings (`PitchCardView.ART`), Camp Stove and Torn Mitts borrow `warm_hands` and `down_mittens`, Worry Beads is a Blender stand-in (`build_gear_icons.py`). Forge prompts are in `NEW_CARD_ART_PROMPTS.md` ("v0.3 batch 2").
- **Test:** 8 new unit tests (one per piece); dashboard knobs `give=` and `without=`; `pitch_cards_capture.gd` and `new_cards_charts.py`; results in `documentation/balance_reports/new_cards/`.

## Step 21: The Hum keeps up (27 Dec 2026, Orange's pick)

- **Problem:** careful (good-picks) Hum decks summited 48% against 63 to 76% for the other builds, and 30% at Grade 4.
- **Why (`scripts/debug/build_diag.gd`, 600 good-picks runs):** Hum decks fall on the Act II and III cruxes. On the Act II crux they take 24 Grip of damage against 16 to 18 for the other builds and top it 87% of the time against 97%. They climb no faster than Iron Grip (27 m a turn there, Long Haul 53) but block far less (45 against 59), so they are neither quick enough to get off the crux nor tough enough to stay on it. A careful Hum deck is mostly starter cards, Flash and a few small Hum cards.
- **Tried and dropped:** single stronger Hum cards each moved careful Hum decks 1 to 2 points at most (Quick Feet 3 m, Send It 5 m a move, Flow State 0.4, In the Zone 3, Flash 4 m, Crescendo 4 a step), because careful decks hold about 0.3 of each. The careful player's habits weren't the cause either: not thinning Chalk Ups gave +2, never training gave −1.
- **Solution:** the two Hum cards a Hum deck holds most. Flash, which every Alpinist run starts with, Braces 5 instead of 3 (7 upgraded). Find the Rhythm costs 0 instead of 1 (its upgrade now draws 3 instead of costing 0).
- **Gain (600 runs each):** careful Hum decks 48% → 61%, level with Long Haul (62%); first-pick Hum 62% → 68%. Grade 4: careful Hum 30% → 43%, first-pick 37% → 45%. All runs: 59% → 65% for both players, 38% → 44% and 38% → 45% at Grade 4. Flash alone gave careful Hum 56%; adding In the Zone 3, Flash 4 m and Tick Marks 4 a move as well reached 65% but made the whole game easier still, so they were left out.
- **Risk:** the game is about 6 points easier at every Grade, mostly because the Alpinist kit's Flash also helps runs that end up in another build. Iron Grip is still the strongest build for careful players (79%).
- **Test:** unit and flow suites; dashboard knob `card=id.field.value`; chart `hum_study_charts.py`; results in `documentation/balance_reports/hum_study/`.
