# Asset audit

Every picture, model, sound, music track and voice line the game asks for, what fills each one today, and who makes what's missing. Checked on 23 December 2026 against main at `d4534f3` (after PR #72) and the voice and music update (PRs #75 to #77), which is now on main too. Updated the same day as the cloud-made sounds landed.

**How a slot gets filled.** Pictures and sounds drop in by file name: the game looks for the file, and with none it uses a stand-in drawn or made in code, so nothing is ever blank or silent and a missing file never stops the game. That's why "missing" below never means a crash. It means the player sees or hears a stand-in.

The machine-readable lists, one per maker, are in [asset_queue/](asset_queue/): `forge.json`, `kokoro.json`, `blender.json`, `cloud_sfx.json` and `orange.json`. The Forge prompts are also in `concept_art/cards/forge_prompts/audit_index.txt` in the same `ID|Name|prompt` form as `extras_index.txt`.

## Summary

| Kind | Slots | Real file today | Stand-in or reused | Who makes the rest |
| --- | --- | --- | --- | --- |
| Card paintings | 48 | 48 | 0 | Done |
| Hazard paintings | 17 hazards | 12 | 5 borrow another hazard's painting | Forge |
| Map event paintings | 12 | 12 | 0 | Done |
| Starting kit emblems | 4 | 4 | 0 | Done |
| Story panels and June's pages | 17 | 17 | 0 | Done |
| Portraits | 6 | 6 | 0 | Done |
| Map stop, trader and end paintings | 8, plus 4 per-act versions | 8 | 4 per-act versions borrow a picture | Forge |
| Full-screen paintings | 5, plus 6 extra loading slots | 5 | Extra loading slots empty (optional) | Forge (optional) |
| Tutorial paintings and textures | 3 tips, 3 textures | 6 | 0 | Done |
| How to play screenshots | 15 | 15 | 0 | Retake after visual changes |
| Main menu painting | 4 layers | 4 (Blender render) | 0 | Done |
| Fonts | 2 families | 2 (SIL Open Font License) | 0 | Done |
| 3D models | 36 files | 36 | 0 (map flag modelled 23 Dec 2026) | Done |
| Sound effects | 61 sounds, 81 files | 76 cloud-made (23 Dec 2026) | 5 still code-made: pull-up grunts, Biscuit's bray, speech blip | Orange (those 5); anyone can replace a cloud sound with a better `.mp3` |
| Ambience | 5 loops | 5 cloud-made (23 Dec 2026) | 0 | Done, replaceable |
| Music | 16 tracks and 3 optional layers | **0** | All play a code-made drone or chord | Orange |
| Voice lines | 94 | 94 Kokoro recordings (23 Dec 2026, PR #80; 7 summit lines that repeated June's page were dropped the same day) | 0 | Done; re-record any line by saving over its `.ogg` |

**The top gaps**

1. **Music.** 16 tracks and 3 optional layers, none made. Only Orange can make these (Suno, Udio or Stable Audio). Until 23 December 2026 no real audio file was in the game at all; the cloud-made sounds and ambience now cover everything but music, voices and 5 sounds.
2. **Five sounds that need a real voice or animal:** the three pull-up grunts, Biscuit's bray and the speech blip.
3. **Voices** are done: all the voice lines (94 since the repeated summit lines were dropped) were recorded with Kokoro on Orange's PC on 23 December 2026.
4. **Five hazards borrow another hazard's painting:** Rockfall (uses Loose Rock), Wet Slab and Cornice (use Crumbling Ledge), Brittle Ice (uses Falling Ice), Gusting Wind (uses Storm Squall).
5. **Act II and III map stops borrow pictures:** a move shows that act's backdrop and a rest camp shows the Act I campfire picture.

## Pictures

All live under `godot_project/assets/ui/` and load through `ArtSlots` (`scripts/ui/art_slots.gd`).

| Folder | What the game asks for | What's there | Notes |
| --- | --- | --- | --- |
| `cards/` | One per card id (48 in `resources/cards/`) | All 48 | Upgraded cards and copies use the original's picture |
| `hazards/` | One per hazard name (17) | 12 painted | Rockfall, Wet Slab, Brittle Ice, Cornice and Gusting Wind borrow a painting through `CardArt.ALIASES`. When each has its own, remove its alias line |
| `events/` | One per map event (12 in `MapEventLibrary`) | All 12 | |
| `kits/` | starter, alpinist, traders_purse, big_wall | All 4 | |
| `story/` | Opening 1 to 4, summit register, Juniper House reading and reply, sent-down doorstep, June's pages 0 to 8 | All 17 | |
| `portraits/` | prue, dez, hennie, gerald, kasia, june | All 6 | Mags has no portrait slot (she speaks in story panels and unlock lines only) |
| `panels/` | map_climb, map_rest, map_supply, map_trader, map_summit, trader_stall, end_summit, end_fall | All 8 | `map_climb_act2`, `map_climb_act3`, `map_rest_act2`, `map_rest_act3` are empty, so Act II and III moves show the act backdrop and rests show the Act I campfire |
| `screens/` | act1 to act3 backdrops, loading_canyon, key_art | All 5 | `loading_1` to `loading_6` are optional extra loading pictures, none saved |
| `tutorial/`, `textures/` | grip, read_the_route, rope; rock, ice, parchment | All 6 | 3 of the 24 guided-climb tips have a painting; the rest are text only by design |
| `how_to_play/` | 15 page screenshots | All 15 | Screenshots of the game: retake (`-- --capture-guide-pictures`) after any visual change |
| `menu/` | sky, massif, forest, crag | All 4 | Blender render (`build_menu_backdrop.py`) |
| `fonts/` | Cinzel, Alegreya Sans | Both, with licence files | |

Drawn in code with no picture slot (fine as they are, listed for completeness): HUD icons, card frames and buttons, route map badges, the Progress, unlocks, settings and pause screens.

## 3D models

All 36 `.glb` files the code loads are in the repo and are first pass (see [ASSET_INVENTORY.md](ASSET_INVENTORY.md)): Jeff, Gerald, five cliff tiles, the overhang, ledges, loose rock, 19 scenery pieces, the camp kit, the summit register, the Sent-Down Inn and the Apex tents.

Still made in code: the trail dashes, the sky and cloud sea, and the drawn tent the map falls back to if the inn file is missing. The flags on climbed points were code-drawn until 23 December 2026 and are now `map_flag.glb` (`build_map_flag.py`).

Not being built, by Orange's choice on 22 December 2026: Prue and Biscuit on the map, Hennie's hut, June's tin. Jeff has no rig; his limbs are separate pieces moved by code, which works.

## Sound, ambience and music

The game asks for 61 sounds (81 files with variants), 5 ambience loops and 19 music files (16 tracks and 3 optional percussion layers), every one named in [AUDIO_PROMPTS.md](AUDIO_PROMPTS.md). Since 23 December 2026, 76 sound files and all 5 ambience loops are cloud-made `.ogg` files (scripts in `audio_source/`, levelled to the placeholders' loudness). `assets/audio/music` is still empty, so `PlaceholderSynth` makes every track in code, along with the 5 sounds no file exists for.

**Voice lines:** 94 lines in `assets/audio/voice/lines.csv` (Jeff 29, Prue 21, June 17, Mags 9, narrator 9, Dez 3, Hennie 3, Kasia 3), all recorded with Kokoro (PR #80). A missing line would be skipped quietly and its words still show.

## Who makes what

| Maker | What | List |
| --- | --- | --- |
| **Forge on Orange's PC** | 5 hazard paintings and 4 per-act map stop paintings; optional: 2 more loading pictures | `asset_queue/forge.json` |
| **Kokoro on Orange's PC** | The 94 voice lines. Done 23 December 2026 | `asset_queue/kokoro.json` points to `lines.csv` and `VOICE_SCRIPT.md` |
| **Cloud Blender** | The map flag. Done 23 December 2026 | `asset_queue/blender.json` |
| **Cloud synthesis** | 58 sounds (76 files) and all 5 ambience loops, made from scratch with code, so there's no licence to track. Done 23 December 2026 | `asset_queue/cloud_sfx.json`, scripts in `audio_source/` |
| **Orange only** | All music (19 files); the pull-up grunts, Biscuit's bray and the speech blip, which need a real voice or animal | `asset_queue/orange.json` |

Cloud-made sounds are saved as `.ogg`. The game looks for `.mp3` first, then `.ogg`, then `.wav`, so a better `.mp3` Orange saves later under the same name takes over by itself, with nothing to delete.

## Could add (not used by the game yet)

| Idea | What it needs | Maker |
| --- | --- | --- |
| Story panel "The end of the beginning" (`story/ending_jeff_page`, prompt 35 in LORE_INTEGRATION.md) | A story moment that shows it, such as after the final summit at Grade 8 | Forge, then code |
| A Mags portrait | A portrait slot where she speaks; could be cut from `concept_art/characters/mags_turnaround.png` | Cloud, then code |
| Per-act versions of the supply, trader and summit map stops | `CardArt.act_art` to cover them, like moves and rests | Forge, then code |
| More guided-climb tip paintings (21 tips have none) | A picture name on each tip in `TutorialPages` | Forge, then code |
| Inn interior tally board, June's room, Arthur in 1971, the summit platform, Hennie's hut (prompts 14 to 18, 10 in LORE_INTEGRATION.md) | A screen that shows them | Forge, then code |
| Prue and Biscuit, Hennie's hut, June's tin as 3D cameos | Orange's yes (said no for now) | Cloud Blender |
