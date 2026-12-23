# Cloud-made sounds

The sound effects and ambience loops in `godot_project/assets/audio/sfx/` and `ambience/` are made from scratch by these scripts: noise, sines and small physical models (wood and metal resonators, plucked strings, breath, wind shaped over time). No recordings or sample packs are used, so there is no licence to track.

They are stand-ins until better sounds arrive. The game looks for `.mp3` first, then `.ogg`, then `.wav`, so an `.mp3` saved under the same name (see `documentation/AUDIO_PROMPTS.md`) takes over with nothing to delete. The pull-up grunts, Biscuit's bray, the speech blip and all music are not made here (`documentation/asset_queue/orange.json`).

Rebuild (Python 3 with numpy, scipy and soundfile, plus ffmpeg with libvorbis):

```
python3 audio_source/render.py .                         # every sound in documentation/asset_queue/cloud_sfx.json
python3 audio_source/render.py . sfx/ice_axe sfx/coins   # just these
python3 audio_source/ambience.py .                       # the five ambience loops
cd godot_project && godot --headless --import
```

- `recipes.py`: one recipe per sound key, following its prompt in AUDIO_PROMPTS.md. Variants (`_01`, `_02`...) get their own seed, so they differ.
- `placeholder_rms.txt`: the loudness of each code-made placeholder. Every file is levelled to match it, so the mix the game was tuned with stays the same.
- `sheet.py`: draws a spectrogram sheet of a set of files, to check them by eye.
