# v0.3: the turn-based pitch

Plan: Claude Doc "Summit Tally v0.3 vision and plan". Roadmap and audit: Claude Doc "Summit Tally project audit, December 2026" (summary in AUDIT_V0_3.md). Orange's v0.4 blueprint is the improvement roadmap on top of it.

## Rules (all numbers are first-pass, tuned in the study)

| Rule | Detail | Where |
|---|---|---|
| Turn | Draw 5 cards (`HAND_SIZE`), get 3 Stamina (`STAMINA`) | `PitchRunner.begin_turn` |
| Cards | Moves gain metres, Skills do something else, Powers last the pitch, Status cards can't be played | `PitchCard`, `PitchCardLibrary` |
| The mountain | Shows its move for the end of this turn and the next one: Rockfall, Gust (-1 Stamina next turn), Pump (adds a Pumped card), Serac (x1.8, Act II on) | `PitchDefinition.intent` |
| Storm | Each turn's hit grows 9% (`escalate`; 15% before 26 Dec 2026) | `PitchDefinition` |
| Brace | Blocks the hit, clears between turns unless a card or gear keeps it | `PitchRunner.end_turn` |
| Metres | (card metres + Pace + In the Zone) x Flow x terrain, then the gear rack left to right on the running total, then the card's own multipliers and hits | `PitchRunner.score_move` |
| Flow | x1 each turn, +0.25 per move (+gear, +powers, +card) | `PitchRunner.play` |
| Terrain | Three bands per pitch; a move whose hold type matches the band x1.5 | `PitchDefinition.band_at` |
| Gear rack | Up to 5, fires left to right; an add after a multiplier is worth less | `PitchGear` |
| Top out | Height reached; metres past the top are the Sent it bonus | `PitchRunner.overshoot` |
| Fall | Grip 0; Fingertips catches the first one in a run at 5 Grip and the pitch goes on | `PitchRunner.end_turn` |
| Preview | Every preview runs the real rules on a copy (`fork`) | `preview_play`, `preview_end_turn` |

## Files

- Rules: `scripts/pitch/` (pitch_card, pitch_card_library, pitch_gear, pitch_definition, pitch_runner, pitch_result)
- Players and studies: `pitch_bot.gd`, `pitch_run_sim.gd`, `scripts/debug/pitch_study.gd` (summit rates by player), `scripts/debug/pitch_diag.gd` (damage, blocked share, Pace, falls by act)
- Screen: `scenes/pitch/pitch_screen.tscn`, `scripts/pitch/ui/` (pitch_screen, pitch_wall, pitch_card_view, pitch_panel, pitch_format)
- Tests: `tests/unit/test_pitch.gd`

## Commands

    godot --headless --path godot_project --script res://scripts/debug/pitch_study.gd -- --runs=200 --grade=0
    godot --headless --path godot_project --script res://scripts/debug/pitch_diag.gd -- --runs=150
    godot --headless --path godot_project res://scenes/pitch/pitch_screen.tscn -- --smoke
    godot --path godot_project res://scenes/pitch/pitch_screen.tscn -- --capture-pitch=DIR   (needs a display)

## Status

The pitch runs on its own (F6 on pitch_screen.tscn). Putting it into the run (map, rewards, Prue, events, saves) is the next pull request.

## The pitch in the full run (wiring, 2026-12-25)

- `ExpeditionGame.use_pitch` (default true) puts every new run in pitch mode: `ExpeditionState.begin_pitch_run()` gives the 10-card starter deck (plus the kit's card), an empty 5-slot rack and 60 Grip. The old climb stays behind `use_pitch = false`; the four older flow suites run with it off until their scenarios are ported.
- A climb on the map opens `PitchScreen` with the run's deck, rack and Grip. Heights come from `PitchRunSim.pitch_height` (storm x1.4) and `crux_height`. The result goes back through `finish_pitch`: Grip, metres (also the score), Supplies, Fingertips, the act camp (+10 Grip) and the win on the last crux.
- After a topped pitch: a gear pick (storm or crux only), then a card pick. A second copy of a card you already own becomes its + version.
- Rest camps heal 30% of max Grip, caches 10% plus Supplies. Prue sells 3 cards and 2 gear (prices in `PitchCardLibrary.PRUE_PRICES` and `PitchGear.PRUE_PRICES`). Events scale their rewards to pitch numbers.
- D on the map shows the deck and rack (`PitchDeckView`). The map's act panel and route panels describe pitches, not the v0.2 climb.
- Tests: `tests/run_pitch_flow_tests.gd` (8 scenarios). Screenshots: `scripts/debug/pitch_run_capture.gd -- --out=DIR` under xvfb.
- Balance is not done: the `--smoke-expedition` autopilot fell in all 15 seeds tried, mostly in Act II (The Great Icefall). The pitch-only sim summits 38% with a skilled player, so the gap is in the run around the pitches (picks, healing, Act II). That's the next task.

## Turn clarity (2026-12-25)

- **End turn** shows what ending the turn now does, with an icon and words, coloured by state: SAFE (green, "Brace blocks all 6"), HIT (gold, "-4 Grip (Brace blocks 2)"), FINGERTIPS and YOU FALL (red). `PitchRunner.end_turn_outlook()`, `PitchScreen.end_turn_words()`.
- **A move's breakdown before you play it:** hovering or picking a move fills the count panel with "IF YOU PLAY ..." and its chips (card metres, Flow, terrain, each gear piece), the total, and the metres left after it or "Tops out!".
- **Seracs are warned two turns ahead** (a red tag on the mountain's panel), and "Next turn" turns gold the turn before.
- **The first pitch teaches the turn** (profile flag `pitch_lesson_done`): four coach steps with a gold outline on what they're about (moves, Brace against the hit, End turn, reading the mountain). The first hand always holds a move and Chalk Up, and the first hit is 5 so Chalk Up shows SAFE.
- **Layout:** Jeff past the top stands on the wall's top edge, with "+N m past the top" inside the wall, instead of rising into the header; the wall, stats and End turn sit higher so a lifted card no longer covers them.
- Screenshots: `scripts/debug/pitch_clarity_capture.gd -- --out=DIR` under xvfb.

## The tutorial for v0.3 (2026-12-25)

- **How to play** has 14 v0.3 pages (`TutorialPages.pitch_guide`): the goal, the route map, a turn, the mountain's move, Grip and Brace, metres, Flow and terrain, your cards, the gear rack, topping out, your deck, camps, Prue and events, above the summit, saving and controls. Numbers come from the rules' constants. Pictures: `assets/ui/how_to_play_v03/`, made by `scripts/debug/guide_picture_capture_v03.gd` (a real run on the guided seed; marks from the live UI).
- **The guided climb** plays the first pitch's turn lesson every time (even on a profile that has had it), then the coach's v0.3 lessons in order: map_first, pick_first, deck_first, map_back, pitch_second (rock bands, Flow, the count), trader_first (Prue) and gear_first (`PITCH_LESSON_ORDER`). The tips light up the wall, the stats, the count, the rack or the offered cards.
- **Names on the map:** Storm pitch (was Technical climb) and Prue's stall (was Trader) in a v0.3 game; the pitch header says "Stop 2 of 7" (was Section).
- **Controller:** ← → (the D-pad) step through the hand and the reward or Prue's offer; A (Enter) plays or takes. The hidden pitch screen no longer eats Enter while the reward pick is up.
- Screenshots: `scripts/debug/how_to_play_capture.gd` (each page), `scripts/debug/guided_v03_capture.gd` (each guided tip).
- Tests: unit `test_tutorial.gd` (both guides, numbers, pictures, no v0.2 words), tutorial flow `the_v03_guided_climb_teaches_its_moments`, pitch flow `arrows_pick_a_card_and_enter_plays_it`.

## Progression for v0.3 (2026-12-26)

- **Milestones** (`Unlocks.milestones()`): in v0.3 the six card milestones open gear instead of v0.2 cards (`Unlocks.PITCH_GEAR`): Three runs → Headlamp, Sharpened → Prusik Knot, Clear Act II → Summiteer's Watch, High score (2,500 m in one run) → Summit Flag, The summit → Tally Stick, Grade III summit → Belay Plate. The other seven gear are open from the start. Locked gear stays out of rewards and Prue (`ExpeditionState.locked_gear`, set by GameShell from the profile; empty in tests and the balance tools, so the balance numbers are for a player with everything open).
- **Chalk line in metres** (`ChalkLine.PITCH_STEPS`, `PlayerProfile.pitch_lifetime_metres`): kept apart from v0.2's points. Marks at 1,000 m (Big Wall card), 3,200 (picture), 5,600 (Lock Off card), 8,000 (board line) up to 80,000. Pictures and board lines opened on either line stay open.
- **Guidebook** (`Guidebook.PITCH_GOALS`): 18 goals. New: Send it (15 m past the top), Into the storm (a storm pitch with no Grip lost), Not a scratch (three clean pitches in a row), Big numbers (a 40 m move), Fully racked, Travel light (Act III with 14 cards or fewer), Higher still (three pitches above the summit). Build goals read the v0.3 deck (`pitch_leading_build`). v0.2 ticks still load.
- **End screen**: metres climbed, pitches topped, biggest move; rows for pitches, above the summit, best pitch, deck and rack. Unlocks show the gear or the v0.3 card itself.
- **Tally board** lines read in pitches and metres; Progress shows the best run in metres.
- Tests: `tests/unit/test_v03_progression.gd`. v0.2's progression tests run with `use_pitch` off (`v02_only` in test_case.gd). Screenshots: `scripts/debug/v03_progress_capture.gd`.

## Mags's tips and the last v0.2 words (2026-12-26)

- **Mags's first-time tips in v0.3** (`MagsTips.PITCH_ORDER`): the first storm pitch, the first serac warning, Prue's stall (v0.2's line), the first major challenge and the first Fingertips catch. Text only for now: the four new lines aren't in the voice script yet (`voice_lines.gd`, `lines.csv`), so a Kokoro pass can add them later. Screenshots: `scripts/debug/mags_tips_v03_capture.gd`.
- **The map's act panel** in v0.3 shows only the act's scene ("Rock, pine forest and warm air."), not v0.2's weather rules ("Damp holds cost a little more Grip").
- **Daily Climb** Hard Rock and Prue's Day, and the **Prue's Run** route, speak of storm pitches and Prue's stall in v0.3.
- Still v0.2 in words: Mags's morning lines for each grade (`LoreText.MORNING_GRADE`, e.g. "Grade four. Slips cost more now.") are recorded voices, so they wait for a voice pass.

## Mags's v0.3 voice lines (2026-12-26)

- Recorded her four v0.3 tips (storm pitch, serac warning, major pitch, Fingertips) and re-recorded her grade 1, 3, 4 and 8 mornings, whose words now name that grade's v0.3 rule (thin air, short rests, steeper pitches, loose rock). Grades 2, 5, 6 and 7 already fit and keep their recordings.
- Recorded in the cloud with Kokoro v1.0 (kokoro-onnx), voice af_nicole, speed 0.9, American English: the closest match to her existing PC recordings by far. Each sentence is rendered on its own and joined with 0.9 s of quiet, with 0.29 s before and 0.75 s after, then loudness-matched to her other lines (about -19.5 LUFS, peaks at -1 dB), mono 24 kHz Ogg Vorbis.
- The voice catalog now lists the v0.3 tips too, so VOICE_SCRIPT.md and lines.csv include them (regenerated with scripts/tools/write_voice_script.gd).

## Playtest polish (2026-12-26)

Three full runs at real speed (`scripts/debug/feel_driver.gd`: a new player through the guided climb, a returning player, a careful player), then these fixes:

- **Floating numbers show.** +12 m, -5 Grip, Blocked 6, Brace 5 and FINGERTIPS were drawn under the panels and the wall, so none of them showed. They now draw on their own layer on top, with a small pop; the metres float sits left of Jeff instead of on him.
- **The mountain's move lands on screen.** For End turn's half second the mountain panel shows the move that hit ("Rockfall 6 · Brace blocked 5. You lose 1 Grip.") and the header keeps the turn it hit on, before the next turn's move appears. Before, the next move replaced it at once.
- **Result panel:** "Topped a 38 m pitch in 3 turns" (was "38 of 38 m in 3 turns"), "Fell at 31 of 120 m on turn 3", and a dim veil behind it so the empty panels recede.
- **Same rock, one band.** Two or three bands of the same rock in a row are painted as one stretch with one name (the wall) and listed once with where it sits, e.g. "Crimpy slab (lower two thirds)" (the map's route panel). `PitchDefinition.stretches()`. The terrain bonus is unchanged.
- **The gear rack can be reordered** in the deck view (D on the map): click a piece or press Tab (RB/LB), then ← → or click a slot, Enter or a click to put it down. The rack shows as tiles with the firing order, and a line says what a plain Reach climbs with the rack as it stands (`PitchDeckView.rack_example`). The rule said order matters, but the rack was read-only and kept pick order.
- **A full rack asks which piece to swap.** Taking gear with five on the rack used to do nothing, silently (rewards) or refund at Prue's stall. Now "YOUR RACK IS FULL" asks which piece to take off; the new piece takes its slot. `ExpeditionGame._rack_gear`, `ExpeditionState.replace_gear`, `move_gear`, `rack_full`.
- **Gear paintings:** Sticky Rubber, Belay Plate, Headlamp and Crimp Tape borrow v0.2 card paintings of the same kit (approach shoes, a bolt and carabiner, a helmet, crimps) until they have their own. Ice Axe, Prusik Knot, Nana June's Rope, Tally Stick and Summit Flag got cloud stand-ins later the same day (below).
- **End screen:** a kit unlocked in v0.3 shows its v0.3 card (Alpinist: Flash), not three v0.2 cards.
- **Mags's pitch tips** close when the pitch ends; her major-challenge note sat over the gear pick after the crux.
- **Long map messages** (the camp above a crux and the next act's line) wrap on a dark plate between the side panels instead of running across the map.
- Tests: unit `test_same_rock_bands_join_into_one_stretch`, `test_the_rack_moves_and_swaps_in_place`; pitch flow `the_rack_reorders_in_the_deck_view`, `a_full_rack_asks_which_piece_to_swap`. Pictures: `scripts/debug/playtest_polish_capture.gd -- --out=DIR` under xvfb.

## Cards that fly (2026-12-26, Orange's pick from the playtest)

- A played card flies from the hand to what it acts on (a move to Jeff on the wall, a skill to your stats, a power to the powers line), shrinks and fades; the cards left slide together at once.
- New cards are dealt in from the bottom left one after another (with a draw sound), and at End turn the cards left in the hand are swept off to the bottom right as the mountain moves.
- The autopilot at full speed (`auto_play` with no delay) skips all of it. `PitchScreen._fly_card`, `_close_gap`, `_sweep_hand`, `_slide`.
- Test: pitch flow `a_played_card_flies_and_the_hand_closes_up`. Frames: `scripts/debug/flying_cards_capture.gd`.

## Act I rock and gear art (2026-12-26, Orange's pick from the playtest)

- **Act I's dyno band is an overhang, not an ice corner.** Ice on the Lower Slopes didn't fit the act. An Act I dyno band is now called "Overhang" and painted as a dark leaning roof of warm sandstone with a few big holds (`overhang_1/2.webp`, from `build_pitch_walls.py` `build_overhang`). Acts II and III keep the ice corner. The terrain bonus is unchanged. `PitchDefinition.ACT_BAND_NAMES`, `PitchWall.art_name`.
- **Every gear piece has a picture.** Ice Axe, Prusik Knot, Tally Stick and Summit Flag get flat-faceted Blender props on a painted sandstone backdrop (`blender_source/props/build_gear_icons.py`, then `paint_gear_icons.py`); Nana June's Rope uses a crop of the tutorial rope painting. Saved as `assets/ui/gear/<id>.webp`.
- **Waits for Forge (PC art session, back about Dec 30):** real paintings for these five gear and for the four that borrow v0.2 card paintings (Sticky Rubber, Belay Plate, Headlamp, Crimp Tape); a painted pass over the overhang would also help, since in game it reads close to Jug Ledges.
- Tests: unit `test_act_one_has_an_overhang_not_an_ice_corner`, `test_every_gear_has_a_picture`. Picture: `scripts/debug/act1_art_capture.gd`.

## Map and event screen feel (2026-12-27, Orange's pick from the cloud list)

The climb's UI pass (PRs #170 to #172) left the map and the event screen as they were. They now share its motion and look. No rules or numbers changed.

- **Route points** lean in under the pointer (they grow, light up and drop a deeper shadow, a glint runs round the rim, the name rises in), pop with a gold ripple when picked, burst with a ring and sparks when you set off, and shake when you click one out of reach. `MapMarkerLayer` (`hover_amount`, `pop_amount`, `deny`, `burst`).
- **Map panels** slide in from the edges whenever the map comes up (a new run, or back from a climb), and the route panel slides the last few pixels in when it turns to another point. The go plaque pops up and breathes gold like the climb's End turn. Messages rise in. Metres and Supplies in the top bar count up with a gold flash. `MapScreen.play_intro`, `PlaqueButton.attention` and `pop_in`, `MapTopBar`.
- **A beat before an event:** the event screen opens 0.3 s after you choose the point, so the burst reads.
- **The event screen** rises in and deals its choices in one after another. Each choice is a carved slab in the plaques' look: a dark lip, a shine on hover, a press that pushes it down, a gold breath while picked, a colour notch (blue for a gamble). Taking one keeps it a beat while the others slide away; then the result writes in, each change stamps in with a tick, a gamble's PAID OFF or WENT WRONG stamp slams onto the picture, and Next pops up glowing. A card it gives turns over onto the picture. Next fades back to the map. `EventScreen` (`EventChoiceRow`, `EventStamp`, `_reveal`).
- Keys work all the way through: Enter takes or leaves at once, even mid-animation.
- Tests: unit (`test_ui_feel.gd`: pop, lean, shake, plaque glow, rows dealing in) and the flow test for events (the taken row stays a beat, one line per change, clicks pass to the map while it closes). Pictures: `scripts/debug/map_event_feel_capture.gd` (`--frames` saves clip frames).
