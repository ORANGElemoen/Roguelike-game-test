# Runs that build on each other

Built 22 December 2026 (Orange chose "Do all five" from the list of next steps; this is item 4). Every number here is a **proposal** to tune after playtests.

Two things carry from run to run, and neither makes you stronger on its own (decision 42: no power carries between runs):

1. **Unlocks:** milestones you reach on the mountain open new cards (they join rewards and traders) and new **starting kits** (other decks to start a run with).
2. **Grades:** harder ways to climb, like Slay the Spire's Ascension. Since Stage 8 each starting kit climbs its own ladder: reaching the summit with a kit opens Grade 1 for that kit; reaching it at Grade N with a kit opens Grade N + 1 for that kit, up to Grade 8. Each grade keeps every rule below it and adds one. See Kits and ladders below.

## Where it lives

| What | Where |
| --- | --- |
| The profile: totals, milestones, open grades, last picks, the last 8 runs, June's pages | `user://profiles/profile_N/profile.json` (`scripts/progress/player_profile.gd`), one per profile (see Profiles and saved runs below) |
| Profiles and run slots | `scripts/progress/save_profiles.gd`; screens in `scripts/menu/slots_screen.gd`, `scripts/menu/profile_edit_panel.gd`; colours and pictures in `scripts/menu/profile_look.gd` |
| Grades and their rules | `scripts/progress/difficulty_grades.gd` |
| Milestones, locked cards, kits | `scripts/progress/unlocks.gd`; kits are `DeckPreset`s in `resources/decks/` |
| Making a run from a grade and kit | `scripts/progress/run_setup.gd` |
| Kit ladders and card marks (Stage 8) | `PlayerProfile.kit_grades`, `kit_summits`, `card_grades`; grid in `scripts/menu/ladder_panel.gd` |
| Screens | `scripts/menu/progress_panel.gd` (the Summit Log), `scripts/menu/run_setup_panel.gd` (Choose your climb), both on `scripts/menu/art_screen.gd` (the painting, fades, sounds); `scripts/menu/unlock_reveal.gd` on the end screen |

- Only **finished** runs count (a summit or a fall). A run that is replaced or deleted, or still saved, adds nothing yet.
- The run save keeps the run's grade and kit, so Load save rebuilds the same harsher mountain.
- **N** on the map starts the next mountain with the same grade and kit.
- The guided climb is always Grade 0 with the starter deck.
- A new profile's first **Start run** is the guided climb (24 December 2026: a playtester never found How to play). It plays after the opening and the morning at the inn and counts on the tally like any run. Once a profile has started a run, finished one, has unlocks or has had the guided climb, Start run works as usual (`GameShell.is_first_run`).
- Tests point `SaveProfiles.root` at their own folder (or `PlayerProfile.path` at their own file), so running them never touches the player's progress.

## Main menu

Both screens sit on the main menu's own painting, with its parallax, rather than in a box (Orange asked on 22 December 2026 for them to feel like part of the game, not tables).

- **Progress** (under How to play) opens the **Summit Log**. Each milestone is a flag on a trail that switches back and forth up the big peak, from base camp to the summit flag. Opening it draws the trail up the mountain, pops the flags in on the way and walks a little climber up to the highest flag reached; reached flags burn gold and the lit trail runs up to them with sparks moving along it. The eight grades are stars over the peak, lit once open, joined like a constellation. Point at a flag or a star (or step with **← →**) and a parchment note shows what it takes, how far along you are, and what it unlocks: the real card, or the kit's cards fanned out, dimmed with LOCKED until reached. The Grade III summit milestone hangs on star III. Your totals sit on the left. Flags and stars are placed on the painting itself (`MenuArt.layer_point`), so they stay on the mountain at any window shape.
- **Start run** works as before until there's something to choose. Then it opens **Choose your climb**. On the left, the grade is a row of carved tablets (0, then I to VIII; locked ones carry a lock) with every rule in force. On the right, the starting kit: a seal for each kit (locked ones carry a lock and say how to open them), its passive row dealt out as real cards in a fan (hover one to lift it), and its climbing deck and Supplies. The mountain answers the grade: the light cools and darkens as it rises, snow starts at Grade III, wind streaks from Grade VI and the storm flashes at Grade VII and VIII. Switching kits deals the new cards in. **↑ ↓** choose a row, **← →** change it (or click a tablet or a seal), **Enter** begins the climb, **Esc** goes back. The last picks come up again next time.
- The end screen turns over what the run unlocked, one by one with a burst of light, under **New on the mountain**: a card as the card, a kit as its first cards, a grade as a star, each with the milestone that opened it. Show stats takes its room.
- The pause menu and the Load save line show the grade when it's above 0.

## Profiles and saved runs (built 22 December 2026, Orange's ask)

Four **profiles**, so different people (or different attempts) each keep their own progress. Each profile has its own:

- unlocks (milestones, so the cards and kits they open), open grades, the Summit Log totals and last 8 runs, the last grade and kit picked
- June's register pages and whether the opening has played
- guided-climb tips seen (a new profile gets the guided climb fresh)
- up to **3 saved runs** (run slots), each saved at every stop on the map as before

Settings (sound, brightness, graphics, display, card tooltips, side panels) stay **shared** by every profile.

A new run on a profile starts with that profile's unlocks only. Profile 1 at Grade 3 with the Alpinist open keeps them; Profile 2 that hasn't cleared Act I starts with the starter kit, the Standard grade and none of the locked cards, whatever Profile 1 has.

On disk, in the game's user folder:

| File | What |
| --- | --- |
| `profiles/profiles.json` | which profile was played last (the game opens on it) |
| `profiles/profile_N/profile.json` | that profile's progress (`PlayerProfile`) |
| `profiles/profile_N/tutorial.cfg` | its guided-climb tips (`TutorialProgress`) |
| `profiles/profile_N/run_1.json` to `run_3.json` | its saved runs (`RunSave`) |

**Main menu.** A **Profile** plaque (between Progress and Settings) says which profile is played and how far it has got ("Profile 1 · Grade 3 open · 4 summits · 9 runs", or "Profile 2 · new"). It opens **Profiles**: four rows, each with its progress and saved runs, the one being played marked PLAYING with a gold mark. Enter plays the picked profile (an empty one starts fresh); **Delete** beside a row (or D, or Y on a controller) asks first ("Delete profile 2? Its unlocks, grades, June's pages, Summit Log and 1 saved run are deleted for good"), then clears everything of that profile. Deleting the profile being played leaves it played, empty. An empty profile can't be deleted.

**Load save** says where the newest run stands, and how many runs are saved ("2 saved runs · newest: Act I · Section 5 of 7 ..."). It opens **Saved runs**: the profile's three slots, focus on the newest. Enter continues a run; Enter on an empty slot starts a new run there; **Delete** asks first, then deletes that run only (unlocks and progress stay).

**Start run** takes the first free slot, so starting never loses a save. With all three slots full it opens Saved runs and asks which run to replace, then asks again before replacing it. The guided climb from How to play does the same.

A finished run (summit or fall) empties its slot, as before. Quitting from the pause menu saves back into the slot the run came from.

**Moving in.** The first time this version starts, the files from before profiles (`run_save.json`, `profile.json`, `tutorial.cfg`) move into Profile 1 (the run into run slot 1), so nobody loses a run, an unlock or a page. It happens once; files Profile 1 already has are kept. This runs after the Summit Tally rename's own move (`UserDataMove`), so a save from the working-title folder ends up in Profile 1 too.

**Names, colours and pictures** (Orange's ask, 22 December 2026). **Edit** beside a profile (or E) opens Edit profile: type a name (up to 18 letters; empty goes back to "Profile N"), pick one of 8 colours and one of 12 pictures. The pictures are square crops of the card and hazard art already in the game (`ProfileLook.AVATARS`: The Brace, Steady Hands, Ledge Rest, Second Wind, Snow Step, The Leap, Storm Line, June's Watch, Chalk Bag, Old Gloves, Crampons, Carabiner; `concept_art/` holds no images yet). Each profile starts on its own colour and picture. The picture shows beside the profile's row in its colour, lit for the profile being played; the name shows on the row and on the main menu's Profile plaque. An empty profile can be named before it's played. **Rename** beside a saved run (or E) names that run ("Run N" when empty); the name is saved in the run (`ExpeditionState.run_name`) and stays as it's played on. Keys on Edit profile: ↑ ↓ name, colours, pictures, buttons; ← → pick; Enter saves; Esc cancels. The name is typed on the keyboard.

Proposals: 3 run slots per profile, the 8 colours and the 12 pictures.

Screenshots: `documentation/previews/profiles/` (remake with `godot --resolution 1280x720 -- --capture-profiles=DIR`).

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
| Reach the summit (also opens Grade 1 for that kit) | Unstoppable Pace and Mirror Move (techniques) |
| Reach the summit at Grade 3 or higher | Crux Master (technique) |

Locked cards stay in the game's card pool, so a saved run, a kit or an upgrade can still hold them; rewards and traders just don't offer them until their milestone (`Unlocks.filter_pool`). Every other card, and any card added later, is open from the start unless it's listed here. The ten locked cards are rare or niche ones, so the early pool keeps all the hazard answers. Two more (Bold Line and Big Reach) open on the chalk line since Stage 7; see Every run counts below. Four of them came with card batch 3 (22 December 2026, Orange's ask): Patient Line, Ice in the Veins, Send It and Mirror Move open alongside a milestone's first card (the milestone's `also` list), so the Progress trail keeps its flags. The new hazard answers (Climbing Helmet, Down Mittens, Insulated Boots, Locking Carabiner, Grit, Warm Hands, Dig Deep) stay open.

## Every run counts: the chalk line and Mags's guidebook (Stage 7, 24 December 2026)

Every run, a fall too, should leave something to show for it and a visible next thing to reach for. Built from the replayability research (Slay the Spire pays score toward unlocks from every run; Hades makes every run count; Balatro unlocks from discovery), within its ethics: no login rewards or streaks that break, no timers, nothing starts by itself, no fake near misses, bars that fill at an honest rate, and celebrations no bigger than the play behind them.

### The chalk line

Every finished run adds its score to the profile's lifetime total (`PlayerProfile.lifetime_score`, saved). Profiles from before Stage 7 start from their best score, since earlier runs were never added up. Mags chalks the total along a line on the tally board, and at marks along it something opens (`scripts/progress/chalk_line.gd`). Nothing on the line decays or is timed; the bar is the plain points total.

| Mark | Opens | Runs to reach it: new player (7,000 a run) · decent (25,000) · skilled (33,000) |
| --- | --- | --- |
| 12,000 | Bold Line (card) | 2 · 1 · 1 |
| 40,000 | Profile picture: Rockfall | 6 · 2 · 2 |
| 70,000 | Big Reach (card) | 10 · 3 · 3 |
| 100,000 | Tally board line: 100,000 on the chalk line | 15 · 4 · 4 |
| 150,000 | Profile picture: Read the Rock | 22 · 6 · 5 |
| 200,000 | Profile picture: The Cornice | 29 · 8 · 7 |
| 270,000 | Profile picture: The Crux | 39 · 11 · 9 |
| 350,000 | Profile picture: Spindrift | 50 · 14 · 11 |
| 500,000 | Tally board line: Half a million on the chalk line | 72 · 20 · 16 |
| 700,000 | Profile picture: Thin Air | 100 · 28 · 22 |
| 1,000,000 | Tally board line: A million on the chalk line | 143 · 40 · 31 |

- **Cards:** Bold Line and Big Reach were open from the start before Stage 7. Both are uncommon, so a new player rarely saw them; neither is a hazard answer, a build card or in a starting kit. They now join rewards and traders at their mark (`Unlocks.locked_cards` adds `ChalkLine.locked_cards`). Every other card is as before.
- **Pictures:** six more profile pictures (18 in all), cropped from hazard and card art. On Edit profile the locked ones show dark with a padlock and the total that opens them; the keys and the mouse pass them by.
- **Board lines:** three new tally board lines open on the line; like every board line they're chalked on in the next morning's tally beat.
- **Not on the line:** the starting kits (all four open from milestones within the first few runs, so a second way to open them would show nothing for most players) and June's pages (they open one per grade at the summit, which the lore keeps).
- **Where it shows:** on the end screen, under the headline numbers, the bar fills from the old total to the new one with the run's points (what was there before is fainter), says "+8,400 this run" and "72,400 of 100,000", and names the next mark. A mark the run passes turns over under New on the mountain with the other unlocks. On the Progress screen (the Summit Log) the left column shows the marks reached, the bar and the next mark.

### Mags's guidebook

Nineteen short goals, each written in by someone at the Sent-Down Inn (`scripts/progress/guidebook.gd`). Each is checked from the finished run's own state (its climb log, route, deck, kit and counters). A goal done is ticked once, for good (`PlayerProfile.goals_done`), and the reward is its writer's line. Ticking all nineteen chalks a tally board line. The guidebook opens from Progress (G or the Mags's Guidebook plaque) and from the pause menu during a run, where the counted goals also say how this run stands ("4 of 10 this run").

| Goal | What to do | Written by |
| --- | --- | --- |
| Bet on yourself | Raise the stakes before a climb, then meet the higher target | Kasia |
| The hard way | Meet the points target on a technical climb | Dez |
| Not a slip | Clear an act without a slip or a missed target | Hennie |
| Lighten up | Drop 10 cards for Stamina in one run | Mags |
| On a roll | Six clean climbs in a row in one run | Kasia |
| Up on the ridge | Reach the Summit Ridge, Act III | Mags |
| Big numbers | Finish a climb at x5 or more | Prue |
| Sharp as Prue | Have Prue sharpen three cards in one run | Prue |
| Travel light | Have Prue take two cards off you in one run | Prue |
| Curious | Stop at three "?" stops in one run | Dez |
| By the fingertips | Get caught by Fingertips, then reach the summit anyway | Mags |
| No fire | Reach the summit without stopping at a rest camp | Hennie |
| Iron Grip summit | Reach the summit with Iron Grip as your build (`CardBuilds.leading` at the end) | Mags |
| Long Haul summit | The same with Long Haul | Hennie |
| The Hum summit | The same with The Hum | Mags |
| On the Edge summit | The same with On the Edge | Kasia |
| Light and fast | Reach the summit with the Alpinist kit | Dez |
| Paid in full | Reach the summit with the Trader's Purse kit | Prue |
| Heavy and safe | Reach the summit with the Big Wall kit | Kasia |

New tracking: `ExpeditionState.cards_sharpened` (Prue's sharpening, saved with the run), and three keys on each climb log line: `technical`, `stakes` and `peak` (the climb's highest multiplier). With the autopilot (100 runs, Grade 0) a careful player ticks The hard way in 41% of runs, Up on the ridge 56%, Big numbers 51%, Not a slip 32%; a sloppy one 13%, 22%, 2% and 6%. The goals about the stakes, drops, Prue and rest camps need a person's choices (the autopilot never makes them).

### Climb again

The end screen has three plaques: Show stats, **Climb again** and Done. Climb again (N, or ← then Enter, which a controller's D-pad and A do too) goes straight to Choose your climb, with the last grade and kit picked, or straight into a new run when there's nothing to choose yet. Esc on Choose your climb goes back to the main menu. Done still goes to the main menu and has focus when the screen opens, so Enter is still Done. Nothing starts by itself.

## Kits and ladders (Stage 8, 24 December 2026)

Long-term goals for players who have summited, the healthy way: honest progress, no streaks, no timers. From the replayability research (Balatro's stakes per deck and stake stickers on Jokers; Slay the Spire's Ascension per character): one global ladder becomes a grid with many next steps.

### Each kit climbs its own ladder

- `PlayerProfile.kit_grades` keeps, per kit, the highest grade open (a kit not listed has only Grade 0). A summit with a kit at that kit's highest open grade opens the next grade **for that kit only**; the end screen says so ("Grade 2 · Cold hands is open for the Alpinist kit") and the turned-over star names the kit.
- `PlayerProfile.kit_summits` keeps, per kit, the grades it has reached the summit at (the ticks).
- `highest_grade` is now the highest grade open on any kit (the main menu's Profile plaque, the Progress stars, Start run's "is there a choice" check). Setting it opens grades 0 to N on every kit (what an old profile had; tests and captures use it as a shortcut).
- **Moving in:** a profile from before Stage 8 keeps its open grades on **every** kit. Under the old rule a summit opened the grade for every kit, so the player earned it on every kit; giving it to the starter alone would take away grades a player was already climbing with another kit, and nothing earned is taken back. Ticks are honest: the summits in the profile's last 8 runs kept their kit, so those are ticked; older summits didn't, so they get no tick (their grades stay open, shown as open boxes).
- June's pages are unchanged: the page for Grade N comes with the first summit at Grade N, with any kit.

**Choose your climb.** The grade row is the chosen kit's ladder ("GRADE · ALPINIST LADDER"): tablets open up to that kit's highest grade, a chalk tick on the corner of each grade that kit has summited, and a line under the grade name ("Alpinist ladder: summited at Standard · up to Grade I open"). Switching to a kit with fewer grades open brings the grade down to that kit's top. The last kit and grade are offered again, the grade clamped to that kit's ladder.

**Progress (the Summit Log).** The fourth total is now **KIT LADDERS · L**: the ticks counted ("3 of 36") beside a small chalk grid, a row of dots per kit (filled: summited; gold ring: next; faint ring: open; dot: not yet). **L** (or a click on the small grid) opens **Kit ladders**, a chalkboard: the four kits down the side (seal, name, best grade) by the nine grades across, a chalk tick where that kit summited at that grade, a dashed gold NEXT box on each kit's next grade, faint boxes for open grades not yet summited (old profiles), a lock and the milestone on a locked kit's row. Under the grid, the card marks.

### Chalk grade marks on cards

- On a summit, every card in the deck (`deck.owned`, by card family, so a "+" card counts for its card) keeps the grade in `PlayerProfile.card_grades`, raised if higher, never lowered. A fall marks nothing.
- `CardView.show_chalk` (set by the deck editor, the rewards, Prue's stall and her "lighten your pack" picker) draws a small slate tag over the art's top-left corner: a chalk peak and the grade's number. Cards with no summit show nothing. The cards on the climb itself (hand, passive row) don't show it.
- Kit ladders shows the count: "Cards summited with: 18 of 59" (59 card families today).
- A summit at Grade 0 counts as a mark of 0, so the mark says "this card has been up the mountain" from the first summit.

Files: `scripts/progress/player_profile.gd` (ladders, ticks, marks, moving in), `scripts/menu/ladder_panel.gd`, `scripts/menu/run_setup_panel.gd`, `scripts/menu/progress_panel.gd`, `scripts/ui/card_view.gd` (`draw_chalk_mark`). Tests: `tests/unit/test_kits_and_ladders.gd`; menu flows `each_kit_picks_its_own_grade_in_run_setup`, `kit_ladders_open_from_progress`. Screenshots: `godot --resolution 1280x720 -- --capture-stage8=DIR` (Progress, Kit ladders, Choose your climb per kit, a reward and the deck with marks; uses a throwaway profile).

## Daily Climb and challenge routes (Stage 9, 24 December 2026)

The main menu's **Daily Climb** plaque (between How to play and Progress) shows today's two twists and your best today. It's greyed out, saying what opens it, until the profile has finished a run. It opens one screen on the menu's painting:

- **Today's mountain** (left): the date, the mountain's number, the kit (the starter unless a twist lends one), Grade 0, the day's two twists in words with their numbers, and three numbers: best today, best Daily Climb ever, Daily Climbs played. **Climb today's mountain** starts it in a free run slot (with every slot full, the run slots open to pick one to replace, like Start run).
- **Challenge routes** (right): seven rows, each with a chalk tick once summited, a padlock and what opens it until then, and under them the picked route's odd rule, mountain and the line of the regular who chalked it up. **Climb this route** starts it.
- **↑ ↓** move between today's climb and the routes, **← →** jump between the two sides, **Enter** climbs, **Esc** goes back. Nothing starts by itself and nothing is timed.

| Piece | Where |
| --- | --- |
| Date, seed, twists, gift card | `scripts/progress/daily_climb.gd` (`DailyClimb`) |
| The routes, their rules and the chain | `scripts/progress/challenge_routes.gd` (`ChallengeRoutes`) |
| Building the run, its card pool and its label | `scripts/progress/special_runs.gd` (`SpecialRuns`) |
| The screen | `scripts/menu/daily_screen.gd` (`DailyScreen`) |
| Bookkeeping | `PlayerProfile.daily_best` ({"YYYY-MM-DD": score}), `daily_played`, `challenges_done`, `record_daily`, `finish_challenge`, `ladder_grade_of` |
| On the run | `ExpeditionState.special` (`""`, `daily` or a route id) and `daily_date`, saved with the run; `RunSave.from_dict` rebuilds the rules |

Every twist and rule changes only a copy of the config (with its acts copied too) or the starting deck, like a grade. The only new rule is Free Solo's: rewards and traders offer no equipment (`SpecialRuns.filter_pool`).

How hard each is (autopilot, careful, best card, 100 mountains each; a normal Grade 0 run is 15% with every card, 19% with a new profile's cards):

| Daily twists | Summit | Avg score |
| --- | --- | --- |
| Prue's Purse + Rich Caches | 20% | 23,800 |
| Prue's Day + A Gift from Mags | 20% | 22,500 |
| Long Light + Borrowed Rack | 8% | 10,400 |
| Full Pockets + Hard Rock | 17% | 23,200 |
| Warm Camps + Cold Snap | 22% | 18,700 |
| Curious Mountain + Prue's Purse | 25% | 25,200 |
| Rich Caches + Prue's Day | 24% | 23,200 |
| A Gift from Mags + Long Light | 17% | 23,000 |
| Borrowed Rack + Full Pockets | 9% | 9,700 |
| Hard Rock + Warm Camps | 18% | 24,900 |
| Cold Snap + Curious Mountain | 18% | 16,700 |

The two Borrowed Rack days measure harder, because the autopilot plays the Alpinist kit badly (see Starting kits); a person who plays to the kit should do better. Worth watching in playtests.

| Route (in order) | Summit, any mountain | Own mountain |
| --- | --- | --- |
| Prue's Run | 15% | summited (41,900) |
| Glass Grip | 27% | summited (48,400) |
| The Long Haul | 14% | summited (58,600) |
| Lean Season | 6% | summited (30,100) |
| Free Solo | 4% | summited (35,400) |
| Big Wall Only | 4% | summited (24,000) |
| Storm Front | 2% | summited (41,500) |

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

| Grade | Name | Adds | Summit, skilled player |
| --- | --- | --- | --- |
| 0 | Standard | The game as it is | 62% |
| 1 | Thin air | Points targets 10% higher | 54% |
| 2 | Cold hands | Start with 90 Grip, not 100 | 52% |
| 3 | Short trails | Walks restore 13 Stamina, not 20 | 46% |
| 4 | Hard slips | A missed target costs 10% more Grip | 36% |
| 5 | Cold camps | Rest camps restore 60% of their Grip and Stamina | 25% |
| 6 | Scarce caches | Supply caches give 35% of their Supplies, Grip and Stamina | 22% |
| 7 | Storm season | Every hazard hits for 4 more Grip | about 19% |
| 8 | Heavy packs | Every move costs 10% more Stamina and Grip | 12% |

Measured on 24 December 2026 after Stage 4 and the v0.2 balance pass, with the study bot (looks ahead inside each climb, drops cards for Stamina, picks rewards sensibly; 200 seeds each; Grade 7 interpolated from an earlier pass at 24%). Grades 3 to 6 were softened in that pass (trails 0.5, slips x1.5, camps 0.67 and caches 0.5 before), because with Stage 4's steeper targets Grade 4 fell from 44% to 9% in one step. Storm season also raises the Grip each section's test climb starts from by 15, because otherwise the generator rebuilds stormy sections into gentler ones and the rule does nothing.

## Checking it

```bash
godot --headless --script res://tests/run_tests.gd               # test_progression.gd: grades, kits, milestones, profile, saves; test_every_run_counts.gd: the chalk line and the guidebook; test_daily_climb.gd: the Daily Climb and the routes
godot --headless --script res://tests/run_menu_flow_tests.gd     # Progress, the run setup, a fall recorded with its unlock
godot --headless --script res://scripts/tools/balance_report.gd -- --quick --grade=4 --kit=alpinist
godot --resolution 1280x720 -- --capture-progress=/tmp/progress  # the screens (uses a throwaway profile)
godot --resolution 1280x720 -- --capture-stage7=/tmp/stage7      # the chalk line, the guidebook, Climb again
godot --headless --script res://scripts/tools/special_report.gd -- --runs=100   # the Daily twists and challenge routes (--routes: routes only)
godot --resolution 1280x720 -- --capture-daily=/tmp/daily        # the Daily Climb screen, the menu plaque, the end screen
```

## Open for Orange

- The milestone list and which cards start locked.
- Whether Grade 0 at 50% for careful play and Grade 8 at 5% is the right range. Grades VI and VII measure about the same now.
- Cosmetics (decision 42) aren't in yet.

## Grade 8 and the Old Buttress (23 Dec 2026)

At Grade 8 the Old Buttress ended about one careful run in five (22% of the runs that reached it, autopilot, 200 runs), more than the Summit per attempt, though the story calls the Summit the hardest climb. Orange asked for a gentler Buttress there. At Grade 8 the Buttress's test climb now gets no extra Grip and Stamina (`ActDefinition.crux_test_bonus`, `DifficultyGrades.BUTTRESS_TEST_BONUS`), so the generator builds a gentler one. Same 200 runs, careful play: the Buttress ends 8% (best card) and 6% (random card) of the runs that reach it, the Icefall 21% and 9%, the Summit 15% and 15%; summits 11 of 200 in both (was 8 and 9). Grades 0 to 7 are unchanged.
