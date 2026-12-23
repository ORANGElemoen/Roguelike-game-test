# Audio files

Drop real audio here under the names in [documentation/AUDIO_PROMPTS.md](../../../documentation/AUDIO_PROMPTS.md), for example `music/menu_theme.mp3` or `sfx/grab_rock_01.mp3`. MP3, OGG and WAV all work. The game plays a real file in place of its code-made placeholder as soon as it is here (press F5 again). Music and ambience loop by themselves.

- `music/` the menu, map, climbing, major-challenge and camp music, plus the summit and failed-run stings
- `sfx/` card, score, climbing, map and menu sounds (`_01`, `_02`, `_03` are variants of one sound). The `.ogg` files here are cloud-made stand-ins (see `audio_source/README.md`); an `.mp3` with the same name wins
- `ambience/` one loop per act, plus snow and storm weather layers (cloud-made `.ogg`, replaceable the same way)
