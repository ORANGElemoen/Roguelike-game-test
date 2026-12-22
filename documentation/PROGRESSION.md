# Runs that build on each other

Built 22 December 2026 (Orange chose "Do all five" from the list of next steps; this is item 4). Every number here is a **proposal** to tune after playtests.

Two things carry from run to run, and neither makes you stronger on its own (decision 42: no power carries between runs):

1. **Unlocks:** milestones you reach on the mountain open new cards (they join rewards and traders) and new **starting kits** (other decks to start a run with).
2. **Grades:** harder ways to climb, like Slay the Spire's Ascension. Reaching the summit opens Grade 1; reaching it at Grade N opens Grade N + 1, up to Grade 8. Each grade keeps every rule below it and adds one.

## Where it lives

| What | Where |
| --- | --- |
| The profile: totals, milestones, open grades, last picks, the last 8 runs | `user://profile.json` (`scripts/progress/player_profile.gd`), beside the one-slot run save `user://run_save.json` |
| Grades and their rules | `scripts/progress/difficulty_grades.gd` |
| Milestones, locked cards, kits | `scripts/progress/unlocks.gd`; kits are `DeckPreset`s in `resources/decks/` |
| Making a run from a grade and kit | `scripts/progress/run_setup.gd` |
| Screens | `scripts/menu/progress_panel.gd` (the Summit Log), `scripts/menu/run_setup_panel.gd` (Choose your climb), both on `scripts/menu/art_screen.gd` (the painting, fades, sounds); `scripts/menu/unlock_reveal.gd` on the end screen |

- Only **finished** runs count (a summit or a fall). A run abandoned with Start run over a save, or still saved, adds nothing yet.
- The run save keeps the run's grade and kit, so Load save rebuilds the same harsher mountain.
- **N** on the map starts the next mountain with the same grade and kit.
- The guided climb is always Grade 0 with the starter deck.
- Tests point `PlayerProfile.path` at their own file, so running them never touches the player's progress.

## Main menu

Both screens sit on the main menu's own painting, with its parallax, rather than in a box (Orange asked on 22 December 2026 for them to feel like part of the game, not tables).

- **Progress** (under How to play) opens the **Summit Log**. Each milestone is a flag on a trail that switches back and forth up the big peak, from base camp to the summit flag. Opening it draws the trail up the mountain, pops the flags in on the way and walks a little climber up to the highest flag reached; reached flags burn gold and the lit trail runs up to them with sparks moving along it. The eight grades are stars over the peak, lit once open, joined like a constellation. Point at a flag or a star (or step with **← →**) and a parchment note shows what it takes, how far along you are, and what it unlocks: the real card, or the kit's cards fanned out, dimmed with LOCKED until reached. The Grade III summit milestone hangs on star III. Your totals sit on the left. Flags and stars are placed on the painting itself (`MenuArt.layer_point`), so they stay on the mountain at any window shape.
- **Start run** works as before until there's something to choose. Then it opens **Choose your climb**. On the left, the grade is a row of carved tablets (0, then I to VIII; locked ones carry a lock) with every rule in force. On the right, the starting kit: a seal for each kit (locked ones carry a lock and say how to open them), its passive row dealt out as real cards in a fan (hover one to lift it), and its climbing deck and Supplies. The mountain answers the grade: the light cools and darkens as it rises, snow starts at Grade III, wind streaks from Grade VI and the storm flashes at Grade VII and VIII. Switching kits deals the new cards in. **↑ ↓** choose a row, **← →** change it (or click a tablet or a seal), **Enter** begins the climb, **Esc** goes back. The last picks come up again next time.
- The end screen turns over what the run unlocked, one by one with a burst of light, under **New on the mountain**: a card as the card, a kit as its first cards, a grade as a star, each with the milestone that opened it. Show stats takes its room.
- The pause menu and the Load save line show the grade when it's above 0.

## Milestones

| Milestone | Unlocks |
| --- | --- |
| Clear Act I (climb the Lower Slopes' major challenge) | Alpinist starting kit |
| Finish 3 runs | Guide Rope (equipment) and Patient Line (technique) |
| Visit 5 traders, over any number of runs | Trader's Purse starting kit |
| Finish a run with a "+" card in your deck | Crimp Focus (active) |
| Clear Act II | Precision Crampons (equipment) and Ice in the Veins (technique) |
| Climb 25 sections, over any number of runs | Big Wall starting kit |
| Score 30,000 in one run | All In and Send It (actives) |
| Reach the summit (also opens Grade 1) | Unstoppable Pace and Mirror Move (techniques) |
| Reach the summit at Grade 3 or higher | Crux Master (technique) |

Locked cards stay in the game's card pool, so a saved run, a kit or an upgrade can still hold them; rewards and traders just don't offer them until their milestone (`Unlocks.filter_pool`). Every other card, and any card added later, is open from the start unless it's listed here. The ten locked cards are rare or niche ones, so the early pool keeps all the hazard answers. Four of them came with card batch 3 (22 December 2026, Orange's ask): Patient Line, Ice in the Veins, Send It and Mirror Move open alongside a milestone's first card (the milestone's `also` list), so the Progress trail keeps its flags. The new hazard answers (Climbing Helmet, Down Mittens, Insulated Boots, Locking Carabiner, Grit, Warm Hands, Dig Deep) stay open.

## Starting kits

All four are about as strong; they play differently (autopilot, 100 runs, Grade 0, careful play with the best card):

| Kit | Passive row | Climbing deck | Summit | Avg score |
| --- | --- | --- | --- | --- |
| Starter | Dynamic Climber, Flow State, Chalk Up, Summiteer's Watch | 7 cards | 51% | 37,067 |
| Alpinist: light and fast | Climbing Rhythm, Precision Footwork, Second Wind, Approach Shoes | Calculated Risk, Brace, Dyno, Warm Up, Deep Breath, Rest Step, Chalk Pause | 49% | 15,386 |
| Trader's Purse | The starter's passive row | 5 cards, plus 80 Supplies | 48% | 36,500 |
| Big Wall: heavy and safe | Hazard Reader, Steady Breathing, Chalk Up, Sticky Gloves, Trail Rations | Calculated Risk, Brace, Bolt Anchor, Emergency Supplies, Deep Breath, Chalk Pause | 37% | 10,183 |

Big Wall scores little, so the points targets are its danger: it misses them and slips. The autopilot plays every kit the same way, so a person who plays to a kit's strengths should do better than this.

These aren't the three specialities of decision 33 (Speed Climber, Technical Climber, Expedition Specialist), which were meant to be open from the start. If Orange wants those, they can be three more kits that start open.

## Grades

Each grade changes only numbers in a copy of the expedition config, so the map, the sections' test climbs, the points targets and the camps all follow with no other code. The same seed makes the same mountain shape; the grade makes it harsher.

| Grade | Name | Adds | Summit (careful, best card) | Summit (sloppy) |
| --- | --- | --- | --- | --- |
| 0 | Standard | The game as it is | 50% | 19% |
| 1 | Thin air | Points targets 10% higher | 43% | 17% |
| 2 | Cold hands | Start with 90 Grip, not 100 | 34% | 15% |
| 3 | Short trails | Walks restore 10 Stamina, not 20 | 21% | 9% |
| 4 | Hard slips | A missed target costs half as much Grip again | 17% | 2% |
| 5 | Cold camps | Rest camps restore 20 Grip and 40 Stamina, not 30 and 60 | 10% | 2% |
| 6 | Scarce caches | Supply caches give 10 Supplies, 8 Grip and 15 Stamina, not 20, 15 and 30 | 9% | 2% |
| 7 | Storm season | Every hazard hits for 4 more Grip | 9% | 2% |
| 8 | Heavy packs | Every move costs 10% more Stamina and Grip | 5% | 0% |

Autopilot, 100 runs each, `balance_report.gd -- --quick --grade=N`, measured again on 22 December 2026 after map events and the major challenges' special rules landed (both made every grade harder; Grade 0 sloppy play went from 30% to 19%). Storm season also raises the Grip each section's test climb starts from by 15, because otherwise the generator rebuilds stormy sections into gentler ones and the rule does nothing (it measured no harder before that).

## Checking it

```bash
godot --headless --script res://tests/run_tests.gd               # test_progression.gd: grades, kits, milestones, profile, saves
godot --headless --script res://tests/run_menu_flow_tests.gd     # Progress, the run setup, a fall recorded with its unlock
godot --headless --script res://scripts/tools/balance_report.gd -- --quick --grade=4 --kit=alpinist
godot --resolution 1280x720 -- --capture-progress=/tmp/progress  # the screens (uses a throwaway profile)
```

## Open for Orange

- The milestone list and which cards start locked.
- Whether Grade 0 at 50% for careful play and Grade 8 at 5% is the right range. Grades VI and VII measure about the same now.
- Cosmetics (decision 42) aren't in yet.
