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

- **Doesn't pause or take keys.** The note fades in, stays long enough to read (a little longer for longer lines, and always until Mags has finished speaking) and fades out. A click on it closes it early. It also closes when its screen goes (the stall closes, the climb ends).
- **Where:** on a climb, low in the middle between the hazard panel and the outcome preview, just above the hand. At Prue's stall, bottom left under the cards.
- **Settings:** the words grow with Text size. The voice follows the Voices setting; until Mags's tip lines are recorded they show as text only, with no computer stand-in voice (her other lines are recorded, so `VoiceDirector.speaker_recorded` keeps them silent). Jeff's voice and bubble switches don't touch it: these are Mags's lines.
- **Not in the guided climb:** its coach teaches the same moments there.
- **Per profile:** what has shown is kept in the profile's folder as `mags_tips.cfg`, so a new profile hears them fresh.
- **Portrait:** `assets/ui/portraits/mags.webp`, cut from `concept_art/characters/mags_turnaround.png`. A painted portrait under the same name replaces it.

Code: `scripts/lore/mags_tips.gd` (lines and what has shown), `scripts/lore/mags_tip_toast.gd` (the note, owned by GameShell). Tests: `tests/unit/test_mags_tips.gd` and `mags_tips_show_once_per_profile` in the menu flow tests. Screenshots: `godot --path godot_project --rendering-driver opengl3 --resolution 1280x720 --script res://scripts/debug/mags_tips_capture.gd -- --out=DIR` (on a machine with no screen, put `xvfb-run -a` in front).

## Five new story events (item 21)

Five more "?" stops on the route map, from the lore bible's list of hooks, built like the first twelve in `scripts/events/map_event_library.gd`. Each has three choices: one that costs something for a reward, one gamble, and one that costs nothing. The numbers stay inside the first twelve's range (no choice takes more than 25 Grip or 35 Stamina, or gives more than 500 points or 45 Supplies). The map picks them up by itself.

| Event | Acts | Who | Choices |
| --- | --- | --- | --- |
| Gerald's Revenge | I | Gerald (Jeff speaks) | 10 Supplies for +10 Grip · 50%: +30 Supplies, +200 points, else -15 Grip, -10 Stamina · +10 Stamina |
| Biscuit Runs Off | I, II | Prue | -25 Stamina, an uncommon card · 50%: +40 Supplies, else -15 Grip · +10 Supplies |
| The Apex Drone Crashes | II, III | Kasia | -25 Stamina, an uncommon card · 60%: +400 points, else -20 Stamina, -5 Grip · nothing |
| A Letter in a Tin | all | June's tin, Arthur's letter (Jeff speaks) | +15 Grip · -15 Stamina, +300 points · nothing |
| Mags's Old Route | I, II | Mags's chalk (Jeff speaks) | 65%: +350 points, +15 Stamina, else -18 Grip · -20 Stamina, upgrade a card · nothing |

Lore notes: Arthur's letter to June never reached the top, which keeps the rule that June's own pages only appear at the summit. Mags isn't on the mountain; her old bolts and chalk notes are.

**Spoken lines.** Each new event has its own line under the story in place of the usual greeting (`LoreText.EVENT_LINES`, voice id `<speaker>_event_<event id>`). Jeff's three follow the Jeff's voice setting. Until recorded they show as text only.

| Voice id | Speaker | Line |
| --- | --- | --- |
| `jeff_event_gerald_revenge` | Jeff | That's my biscuit. That's my other biscuit. Gerald, that's Kevin! |
| `prue_event_biscuit_runs_off` | Prue | Biscuit! You absolute pudding! Grab his halter, love, he likes you. |
| `kasia_event_apex_drone` | Kasia | Is it still recording? Please tell me it's still recording. |
| `jeff_event_letter_in_tin` | Jeff | That's Grandad's writing. |
| `jeff_event_mags_old_route` | Jeff | 'Left foot. No, the other left.' Thanks, Mags. |

**Pictures.** Until Forge paints `events/event_<id>.webp`, each borrows a painting that fits (`EventArt.STAND_INS`): the abandoned camp's Gerald, Prue's camp from the map, the Apex expedition, June's buried cache and the old fixed rope. Prompts are in [ART_PROMPTS.md](ART_PROMPTS.md) and [LORE_INTEGRATION.md](LORE_INTEGRATION.md). The portraits beside them are Gerald, Prue, Kasia, June's juniper crest and Mags.
