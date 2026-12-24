# v0.2 story additions

Polish plan items 17 and 21, built 24 December 2026 for v0.2 from the lore bible ([LORE.md](LORE.md)).

## Mags's first-time tips (item 17)

The first time a profile meets each of these moments, Mags says one short line about it in a small note with her portrait. It shows once per profile and never comes back.

| Moment | When it shows | Mags says | Voice file |
| --- | --- | --- | --- |
| First hazard | A hazard window opens | "That's the mountain asking you a question, love. Answer it with a card, take the long way round, or take the knock. Best have your answer before it lands." | `voice/mags/mags_tip_hazard` |
| First slip | Jeff's foot pops on a hazard hit | "A slip's not a fall, love. June's words. It costs you Grip and breaks the hum, that's all. Run out of Grip, though, and it's my doorstep." | `voice/mags/mags_tip_slip` |
| First trader | Prue's stall opens | "That's Prue and Biscuit. She takes Supplies, not money. Whatever's on sale, she'll tell you it's a mistake. Buy it anyway." | `voice/mags/mags_tip_trader` |
| First major challenge | The window before a crux climb opens | "This is one of the big three, love. Each one plays by its own rules, so read them before you start. And breathe." | `voice/mags/mags_tip_major` |

How it behaves:

- **Doesn't pause or take keys.** The note fades in, stays long enough to read (a little longer for longer lines) and fades out. A click on it closes it early. It also closes when its screen goes (the stall closes, the climb ends).
- **Where:** on a climb, low in the middle between the hazard panel and the outcome preview, just above the hand. At Prue's stall, bottom left under the cards.
- **Settings:** the words grow with Text size. The voice follows the Voices setting; until Mags's tip lines are recorded they show as text only, with no computer stand-in voice (her other lines are recorded, so `VoiceDirector.speaker_recorded` keeps them silent). Jeff's voice and bubble switches don't touch it: these are Mags's lines.
- **Not in the guided climb:** its coach teaches the same moments there.
- **Per profile:** what has shown is kept in the profile's folder as `mags_tips.cfg`, so a new profile hears them fresh.
- **Portrait:** `assets/ui/portraits/mags.webp`, cut from `concept_art/characters/mags_turnaround.png`. A painted portrait under the same name replaces it.

Code: `scripts/lore/mags_tips.gd` (lines and what has shown), `scripts/lore/mags_tip_toast.gd` (the note, owned by GameShell). Tests: `tests/unit/test_mags_tips.gd` and `mags_tips_show_once_per_profile` in the menu flow tests. Screenshots: `godot --path godot_project --rendering-driver opengl3 --resolution 1280x720 --script res://scripts/debug/mags_tips_capture.gd -- --out=DIR` (on a machine with no screen, put `xvfb-run -a` in front).
