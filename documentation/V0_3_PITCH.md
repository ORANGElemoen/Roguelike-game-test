# v0.3: the turn-based pitch

Plan: Claude Doc "Summit Tally v0.3 vision and plan". Roadmap and audit: Claude Doc "Summit Tally project audit, December 2026" (summary in AUDIT_V0_3.md). Orange's v0.4 blueprint is the improvement roadmap on top of it.

## Rules (all numbers are first-pass, tuned in the study)

| Rule | Detail | Where |
|---|---|---|
| Turn | Draw 5 cards (`HAND_SIZE`), get 3 Stamina (`STAMINA`) | `PitchRunner.begin_turn` |
| Cards | Moves gain metres, Skills do something else, Powers last the pitch, Status cards can't be played | `PitchCard`, `PitchCardLibrary` |
| The mountain | Shows its move for the end of this turn and the next one: Rockfall, Gust (-1 Stamina next turn), Pump (adds a Pumped card), Serac (x1.8, Act II on) | `PitchDefinition.intent` |
| Storm | Each turn's hit grows 20% (`escalate`) | `PitchDefinition` |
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
