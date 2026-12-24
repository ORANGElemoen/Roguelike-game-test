# The run opening

Orange's pick on 24 December 2026, from the plan in the Claude Doc "Summit Tally opening scene plan": the prologue once (Option A's polish), a short morning at the Sent-Down Inn before every run (Option B), and a beat when the game launches. Option C, a short 3D film of Jeff walking out of the inn, was added for v0.2 the same night (Orange: "we can do C in full, always having the option to skip prologues and cut scenes by pressing a key or holding a key").

## What plays when

| Moment | What plays | Code |
| --- | --- | --- |
| The game launches | About 4 s: a dark screen and the ridge's wind, Nana's watch ticking, Old Tally's outline, then the title chalks itself in letter by letter with its five tally marks and the tagline, and fades to the menu. Once per launch; any key or click skips it | `scripts/menu/launch_beat.gd` (LaunchBeat), started in `GameShell._ready()` |
| First Start run on a profile | The four prologue panels (as before), now with the words writing themselves in and each painting slowly pushing in | `StoryScene`, `LoreText.OPENING` |
| Every Start run | The morning at the inn: the inn painting with one Mags line picked from what happened last run. In full: then Jeff winds the watch, the mountain shifts, and today's weather and grade show. Last, before the map: a black screen with a chalk mark for every run, the newest chalking itself on (Orange's change, 24 Dec 2026: the chalk board over the painting didn't fit) | `scripts/lore/run_opening.gd` (RunOpening), `StoryArt.draw_tally_marks`, played from `GameShell._begin_game(..., morning = true)` under the loading screen |
| Every Start run, after Mags (and the watch) | **The walk out of the inn** (v0.2), a 3D film in a letterbox: the inn's door swings open, Jeff steps out onto the doorstep and down, turns along the path towards base camp, and the camera rises behind him to today's mountain (the run's own mountain mesh, far off); he stops, thumbs under his pack straps, and looks up at it; fade to black. Full: 7 s. Short: 3.6 s, the door already open and Jeff walking off | `scripts/lore/walk_out_film.gd` (WalkOutFilm), a StoryScene panel of kind `film` |
| After the morning | The map camera starts close on the Sent-Down Inn model and glides out to base camp (2.6 s) while Jeff, small on the map, walks from the inn's door to his place at base camp; any key skips it; then the map takes input | `MountainView.glide_from_inn()` |
| Load save, the guided climb, N on the map | No morning | |

## Which line Mags says

First match wins. Lines 1 to 5 play once each (`PlayerProfile.morning_seen`); the pools skip the last 3 lines played (`PlayerProfile.morning_recent`).

1. The first run on the profile.
2. The first run at a grade (1 to 8), tied to June's page for it.
3. The morning after a summit that brought back a new page: Mags asks "How was she?" and Jeff answers with what Nana remembered.
4. Run 10, 25, 50 or 100 on the board, or the tenth fall (the cushion on the doorstep).
5. The first run with a starting kit (Dez's rack, Prue's credit, the Apex lot's kit).
6. After a fall, by the act he fell in (3 lines per act).
7. After a summit with no new page (3 lines).
8. Any other morning (10 lines).

All lines are in `LoreText` (the "morning at the inn" block) with voice ids `mags_morning_*` and `jeff_morning_page_*` in `lines.csv` and `VOICE_SCRIPT.md` (50 new lines; regenerate with `scripts/tools/write_voice_script.gd`). Until they're recorded, the caption shows and the line is silent: a speaker who already has recorded lines never falls back to the computer's own voice (`VoiceDirector.speaker_recorded`), so Mags never sounds like someone else. Record them in the same Kokoro voices as the cast (`C:\kokoro\cast.json` on Orange's PC).

## Full or short

Settings → Story → **Run opening**: **Auto** (default: in full on runs 1 to 3 and on special mornings, lines 1 to 5 above; otherwise Mags, the short walk out and the tally), **Full**, **Short** (Mags, the short walk out, the tally) or **Off** (straight to the map, no film; the run still counts on the tally).

Settings → Story also has **Jeff's voice** and **Jeff's speech bubbles** (On or Off each): his lines while climbing, spoken and shown, turn off separately (Orange's ask, 24 Dec 2026). Story scenes and the other characters are not affected.

## Skipping

- Every story scene: the first Enter, Space, → or click finishes the line being written, the next turns the panel. Esc skips the rest. Holding Enter, Space or the mouse button for 0.8 s skips the whole scene, with a gold ring filling in the bottom right.
- The morning's panels turn by themselves once their line has had time to be read.
- The walk out of the inn: Enter, Space, → or a click skips the film and goes on to the tally; Esc skips the rest of the morning; holding Enter, Space or the mouse skips it all. It turns by itself when it ends.
- The launch beat and the camera glide: any key or click.

## Art and sound

- The inn scene shows `assets/ui/story/inn_morning` when that painting exists, and the inn door painting (`opening_4_inn_door`, Mags behind the bar) until then. The tally on black is drawn in code.
- Music: `music/sent_down_inn` under the morning. Sounds reuse `watch_tick`, `slip_scrape` (pitched up, as chalk) and `rockfall` (pitched down, as the mountain shifting). The launch beat plays the ridge's wind ambience and no music, then the menu theme fades in.

## The walk (v0.2)

Jeff has no skeleton: his parts hang off each other and `ClimberAnimator` poses them in code. The walk is a real gait there (`ClimberAnimator.walk_pose`): each foot stays put on the ground for 62 % of its stride while the body passes over it, then swings through with the knee lifting; the hips dip as a foot lands, the arms swing against the legs and the shoulders turn with them. Driven by distance (`drive(State.WALK, metres / WALK_STRIDE)`), the feet never slide. The top-out walk at the end of a climb uses it too. `State.LOOK_UP`: standing, thumbs hooked under the pack straps, looking up.

The film's stage is the inn model at full size (its own door is covered by an open doorway and a separate door panel that swings), Act I's look in low morning light, the painted screen pass, pines, shrubs, a worn path and the base camp tent, lantern and rope, the far ranges, and today's mountain (a copy of the route map's mesh) 600 m off to the east. Everything is worked out from the film's clock, so `seek()` can show any moment. Sounds: the inn door, footsteps on the path, a soft gust as the camera rises (`AudioDirector`). No new art.

## Save data

`profile.json` gains `runs_started`, `morning_seen` and `morning_recent`; each entry of `recent` gains `acts` (major challenges climbed) and `new_page`. Older profiles load with `runs_started` = their finished runs. `settings.cfg` gains `ui/run_opening`.

## Tests and pictures

- `tests/unit/test_run_opening.gd`: every rule above.
- `tests/run_menu_flow_tests.gd`: the prologue with its writing-in words, the first morning, holding Enter to skip, the glide, the short morning and Off.
- `godot --resolution 1280x720 -- --capture-opening=/tmp/opening` saves the screens in `documentation/previews/opening_scene/`.
- `tests/unit/test_walk_out_film.gd`: a standing foot doesn't slide, the swing, the film's length and path. The menu flow test checks the short film plays, Enter skips it, and Jeff walks to base camp in the glide.
- `godot --resolution 1280x720 -- --capture-film=/tmp/film` saves stills of the full and short film and of the glide walk; add `--write-movie /tmp/film/film.avi --fixed-fps 30` before `--` and `--film-video` after it for a video of both. Saved in `documentation/previews/walk_out_film/`.
