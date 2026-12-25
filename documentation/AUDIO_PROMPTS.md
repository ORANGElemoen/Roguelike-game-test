# Climbing roguelike audio prompts

Generation prompts for every music track, sound and ambience loop in the game, with the file name each one needs. The same list is in the shared doc.

## How to use these prompts

Generate each sound from its prompt, save it as an MP3 under the exact file name shown, and drop it into the game's `godot_project/assets/audio/` folder. The game plays your file in place of its placeholder the next time you press F5.

- **Paths:** every name below is relative to `godot_project/assets/audio/`, so `music/menu_theme.mp3` goes in `godot_project/assets/audio/music/menu_theme.mp3`.
- **Format:** MP3 is what the names below use. `.ogg` and `.wav` under the same name work too.
- **Variants:** names ending `_01`, `_02`, `_03` are alternates of one sound. The game picks one at random and avoids playing the same one twice in a row. You can supply just `_01` and add more later.
- **Loops:** the game loops music and ambience itself. Trim silence from both ends and ask the tool for a seamless loop, so the end flows into the start.
- **Placeholders:** until a file is there, the game makes a simple beep, hum or noise for it in code, so there is nothing to delete when the real file arrives. A missing file never stops the game.
- **Cloud-made sounds (23 Dec 2026):** every sound and ambience loop below has a cloud-made `.ogg` already, except the pull-up grunts, Biscuit's bray and the speech blip (scripts and notes in `audio_source/`). An `.mp3` saved under the same name wins over the `.ogg`, so a better sound needs nothing deleted. Music has no files yet.

**Sound direction for every prompt:** warm, earthy, hand-made fantasy mountain. Acoustic instruments (nylon and steel guitar, hammered dulcimer, wooden flutes, frame drums, cello, low strings, soft wordless choir), no vocals with words, no EDM or modern synth leads. All music sits around D (D major, D dorian, D minor) so tracks crossfade cleanly.

**Good tools:** Suno, Udio or Stable Audio for music; ElevenLabs Sound Effects or Stable Audio for sounds and ambience. If a tool asks for a style field and a prompt field, put the first sentence in style and the rest in the prompt.

## Music

Nineteen tracks cover the ten pieces, with one version per act where the act changes the mood. Every prompt is instrumental.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `music/menu_theme.mp3` | 2:00 | Yes | Calm, wide, hopeful fantasy folk theme for a mountain-climbing game's title screen. Fingerpicked nylon guitar, hammered dulcimer, soft wooden flute melody, warm cello drone, distant wordless choir pad. 72 BPM, D major, slow build, feels like dawn over a valley. Instrumental, seamless loop. |
| `music/map_act1_lower_slopes.mp3` | 1:45 | Yes | Quiet planning music for studying a trail map in green foothills. Light fingerpicked guitar, gentle dulcimer, soft shaker, airy flute phrases with space between them. 84 BPM, D major, curious and unhurried, never busy. Instrumental, seamless loop. |
| `music/map_act2_glacier.mp3` | 1:45 | Yes | Quiet planning music on a glacier. Sparse celesta and glass harmonica over sustained cello and bowed bass, soft breathy flute, faint chimes like ice. 76 BPM, D dorian, cool, careful, a little lonely. Instrumental, seamless loop. |
| `music/map_act3_summit_ridge.mp3` | 1:45 | Yes | Quiet planning music high on a summit ridge. Low string drone, slow solo cello, distant horn call, soft timpani swells, thin wind-like flute. 70 BPM, D minor, solemn and focused, the air feels thin. Instrumental, seamless loop. |
| `music/climb_act1.mp3` | 2:00 | Yes | Steady rhythmic climbing music for a card game in forested foothills. Driving strummed acoustic guitar, frame drum and hand percussion groove, dulcimer riff, flute melody on top. 96 BPM, D major, determined and upbeat, room to build. Instrumental, seamless loop. |
| `music/climb_act2.mp3` | 2:00 | Yes | Steady rhythmic climbing music on a glacier. Plucked strings and pizzicato cello ostinato, muted frame drum, crystalline mallet percussion, airy flute line. 100 BPM, D dorian, cold, focused, forward momentum. Instrumental, seamless loop. |
| `music/climb_act3.mp3` | 2:00 | Yes | Steady rhythmic climbing music on a windswept summit ridge. Low tom and frame drum pulse, staccato low strings, solo cello melody, horn swells. 104 BPM, D minor, tense, heroic, high stakes. Instrumental, seamless loop. |
| `music/climb_act1_layer.mp3` | same as climb_act1 | Yes | (Optional) Percussion-only layer for the act 1 climbing track: frame drums, shakers, hand claps. Exactly 96 BPM, same length as climb_act1. The game fades it in as Momentum rises. Easiest made by splitting the drums out of climb_act1 in your tool. |
| `music/climb_act2_layer.mp3` | same as climb_act2 | Yes | (Optional) Percussion-only layer for the act 2 climbing track: muted toms, mallet percussion, ticking shaker. Exactly 100 BPM, same length as climb_act2. |
| `music/climb_act3_layer.mp3` | same as climb_act3 | Yes | (Optional) Percussion-only layer for the act 3 climbing track: big toms, taiko hits, driving snare rolls. Exactly 104 BPM, same length as climb_act3. |
| `music/challenge_act1.mp3` | 1:30 | Yes | Tense major-challenge music for the hardest climb in the foothills. Fast strummed guitar, urgent frame drums, low string ostinato, flute and fiddle trading short phrases. 112 BPM, D minor, nervous energy, a big rock face ahead. Instrumental, seamless loop. |
| `music/challenge_act2.mp3` | 1:30 | Yes | Tense major-challenge music for an ice wall. Fast pizzicato strings, metallic mallets, deep taiko hits, sustained dissonant cello. 116 BPM, D minor, sharp and cold, danger in every move. Instrumental, seamless loop. |
| `music/challenge_act3.mp3` | 1:30 | Yes | Tense major-challenge music for the final summit push. Pounding taiko and low toms, aggressive staccato strings, brass swells, wordless choir. 120 BPM, D minor, epic and desperate, last stretch to the top. Instrumental, seamless loop. |
| `music/summit_reached.mp3` | 0:06 | No | Short triumphant victory sting for reaching a mountain summit. Rising strings and horn fanfare, cymbal swell, bright dulcimer flourish, resolving on a warm D major chord with a long ring-out. Instrumental. |
| `music/run_failed.mp3` | 0:06 | No | Short somber sting for a failed climb. Falling solo cello line, soft low drum hit, fading wind, ending on a quiet unresolved D minor chord. Gentle, not harsh. Instrumental. |
| `music/rest_camp.mp3` | 1:45 | Yes | Warm, cosy campfire music for resting at a mountain camp. Soft fingerpicked guitar, gentle accordion or harmonium, low hummed choir, slow and close. 66 BPM, D major, safe, quiet, a cup of something hot. Instrumental, seamless loop. |
| `music/story_juniper_house.mp3` | 1:45 | Yes | Tender, intimate theme for Nana June's story scenes and her register pages. Solo fingerpicked nylon guitar and a soft music-box or celesta melody, warm cello underneath, a hint of a kettle-warm accordion. 60 BPM, D major, nostalgic and loving, a grandmother's kitchen with the mountain in the window. Instrumental, seamless loop. |
| `music/sent_down_inn.mp3` | 1:45 | Yes | Cosy, slightly rueful tavern music for waking on the Sent-Down Inn's doorstep after a fall and the end-of-run screen. Upright piano or harmonium, plucked double bass, brushed snare, a fiddle playing a simple tune. 68 BPM, D dorian, warm and wry, tea is on, try again tomorrow. Instrumental, seamless loop. |
| `music/trader_prue.mp3` | 1:30 | Yes | Bouncy, cheerful market-stall music for a travelling trader and her mule. Strummed mandolin, oom-pah tuba or bass, light hand percussion, a whistled or penny-whistle tune, the clip-clop of hooves in the rhythm. 92 BPM, D major, playful, a good bargain. Instrumental, seamless loop. |

If you skip the optional `_layer` files, the climbing track still plays and simply gets a little louder as Momentum rises.

## Card and score sounds

These should sound like wood, canvas, chalk and brass rather than glossy UI blips, so the cards feel like part of a climber's kit. Keep each one dry, with no reverb tail.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `sfx/card_draw_01.mp3` to `_03` | 0.3 s | No | A single thick paper playing card slid off a deck and flicked onto a wooden table, soft papery swish, close and dry. |
| `sfx/card_hover_01.mp3` to `_02` | 0.1 s | No | Very soft, short paper rustle, a card lifted a few millimetres, barely there, close and dry. |
| `sfx/card_pickup.mp3` | 0.2 s | No | A playing card picked up off a wooden table, quick papery lift with a tiny tap, close and dry. |
| `sfx/card_drop_play.mp3` | 0.3 s | No | A playing card slapped down firmly onto a canvas mat, satisfying thump with a light chalk puff. |
| `sfx/card_reorder_01.mp3` to `_02` | 0.2 s | No | A card slid sideways across a wooden table into a new slot, short smooth scrape ending in a soft click. |
| `sfx/card_shuffle.mp3` | 0.9 s | No | A small deck of thick cards riffle-shuffled and squared on a table, quick and tidy, close and dry. |
| `sfx/trigger_tick.mp3` | 0.12 s | No | A single bright wooden marimba knock with a tiny brass shimmer, clean attack, short decay, pitched around D5. The game raises its pitch with each card in a chain, so keep it neutral and tonal. |
| `sfx/score_tick.mp3` | 0.06 s | No | A tiny crisp poker-chip clack, high and dry, very short, used many times in quick succession as a move's metres count up; the game pitches it up with each step. |
| `sfx/score_mult_hit.mp3` | 0.4 s | No | A punchy brass bell strike layered with a deep wooden thump, a multiplier being applied, bright and satisfying. The game also plays it a semitone higher for each rise of the multiplier in a climb (up to an octave), so keep it clearly pitched, around D. |
| `sfx/momentum_gain.mp3` | 0.6 s | No | A rising whoosh of wind with a short upward plucked-string arpeggio, energy building, hopeful. |
| `sfx/combo_big.mp3` | 1.2 s | No | A big satisfying combo: layered bell chime, rising string swell and a warm drum hit, ending in a sparkling ring-out. Celebratory but short. |
| `sfx/target_reached.mp3` | 1.0 s | No | A warm two-note rising horn call with a soft cymbal swell, a points goal met, confident and clean. |
| `sfx/target_missed.mp3` | 1.0 s | No | A soft descending two-note wooden flute phrase with a muted drum, a goal narrowly missed, disappointed but not harsh. |

## v0.3 climb sounds

Added 25 Dec 2026 for the turn-based climb (Orange: "a real click or a ching when cards activate, rising in pitch, like Balatro"). The pitch screen plays `card_ching` for every card and raises it one step up a D major pentatonic scale for each card in the same turn; the count's clicks and chings follow the same pitch. Keep these clearly pitched around D.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `sfx/card_ching_01.mp3` to `_02` | 0.5 s | No | A card firing: a crisp poker-chip click and a bright small-bell ching that rings briefly. The game pitches it up along a scale with each card played in a turn. |
| `sfx/terrain_bonus.mp3` | 0.6 s | No | A move that matches the rock: a stone knock and a quick rising glockenspiel shimmer. |
| `sfx/gear_clink_01.mp3` to `_02` | 0.15 s | No | Two carabiners knocking together, short and bright: a piece of gear adding to a move. |
| `sfx/metres_land.mp3` | 0.7 s | No | The count lands and the climber moves up: a short upward rush ending in a deep, satisfying thock. |
| `sfx/grab_crimp_01.mp3` to `_02` | 0.3 s | No | Fingertips pinching a thin rock edge: a tight chalky tick and a tiny scrape. |
| `sfx/grab_dyno.mp3` | 0.6 s | No | A dynamic leap: a whoosh up through the air, then a hard hand slap catching a hold. |
| `sfx/brace_set.mp3` | 0.5 s | No | Bracing: a carabiner clips, the rope creaks tight, a low settling thud. |
| `sfx/brace_block.mp3` | 0.9 s | No | A heavy metal shield clang that rings out: Brace soaking up a hit. |
| `sfx/pace_up.mp3` | 0.5 s | No | A quick upward whoosh with two rising plucked notes. |
| `sfx/flow_up.mp3` | 0.3 s | No | A soft rising two-note marimba between moves. |
| `sfx/turn_end.mp3` | 0.9 s | No | The mountain's turn: a low drum hit with a short dark swell. |
| `sfx/fingertips.mp3` | 1.5 s | No | Hanging on by the fingertips: two heartbeats, a scrape and a tight held string chord. |
| `sfx/hint_show.mp3` | 0.5 s | No | Three soft rising marimba notes: a good line lights up. |
| `sfx/above_enter.mp3` | 2.0 s | No | Climbing on above the summit: rising wind and a distant two-note horn. |
| `sfx/chain_peak.mp3` | 0.9 s | No | A bright glockenspiel flourish and a soft cymbal: four or more cards chained in one turn. |

## Climbing sounds

Close, physical and grounded: you should hear skin on rock and metal on ice. Generate three variants of anything that repeats often, so moves don't sound like a loop.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `sfx/grab_rock_01.mp3` to `_03` | 0.4 s | No | A chalked bare hand slapping onto a granite hold and gripping, gritty skin-on-rock scuff, a few grains of sand falling. Close and dry. |
| `sfx/ice_axe_01.mp3` to `_03` | 0.5 s | No | An ice axe pick swung and struck firmly into hard glacier ice, sharp metallic thunk with small ice chips scattering. |
| `sfx/crampon_step_01.mp3` to `_03` | 0.35 s | No | A mountaineering boot with steel crampons kicked into firm snow and ice, crunchy bite with a faint metallic scrape. |
| `sfx/rope_clip_01.mp3` to `_02` | 0.4 s | No | A climbing rope clipped into a carabiner on a bolt, crisp metallic snap of the gate with a short rope rustle. |
| `sfx/pullup_grunt_01.mp3` to `_03` | 0.6 s | No | A short effortful grunt of a climber pulling up onto a ledge, breathy, neutral voice, no words, with a soft body scrape on rock. |
| `sfx/rockfall_01.mp3` to `_02` | 2.0 s | No | Loose rocks breaking off a cliff face and tumbling down, clattering and bouncing, fading away below. Dangerous but not an avalanche. |
| `sfx/ice_crack_01.mp3` to `_02` | 1.0 s | No | Glacier ice cracking under strain, a sharp deep creak and splintering snap with a low groan underneath. |
| `sfx/slip_scrape_01.mp3` to `_02` | 0.8 s | No | A climber's boot and hand slipping off a rock hold, fast scraping skid with pebbles skittering, a sharp startled breath. |
| `sfx/wind_gust_01.mp3` to `_02` | 2.5 s | No | A single strong mountain wind gust rushing past, rising and falling, buffeting fabric of a jacket. |
| `sfx/fall_rope_whip.mp3` | 2.5 s | No | A climber falling a long way: a short gasp, rushing air, then the rope suddenly snapping taut with a heavy twang and creak of the harness, gear rattling, swinging to a stop. |
| `sfx/grip_lost.mp3` | 0.6 s | No | A worried sharp inhale over a quick rough skin slide on rock and a low dull thud, losing hold strength. |
| `sfx/stamina_low_breath.mp3` | 4.0 s | Yes | Heavy, ragged breathing of an exhausted climber at altitude, steady rhythm, neutral voice, no words. Seamless loop. |
| `sfx/grip_restored.mp3` | 0.7 s | No | Hands rubbed in a chalk bag and clapped once, a soft white puff, followed by a short warm rising chime. |
| `sfx/stamina_restored.mp3` | 0.8 s | No | A deep relieved exhale, then a short soft rising string chord, feeling refreshed. |

## Map and menu sounds

Soft and tactile, like handling a paper map, a leather journal and a few brass coins. Menu sounds play often, so keep them quiet and very short.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `sfx/map_hover.mp3` | 0.1 s | No | A very soft tap of a fingertip on thick parchment, barely audible, close and dry. |
| `sfx/route_chosen.mp3` | 0.6 s | No | A pencil mark drawn firmly across a parchment map with a small wooden tap at the end, a decision made. |
| `sfx/trail_footsteps.mp3` | 3.0 s | No | A few seconds of steady hiking boot footsteps on a gravel and dirt mountain trail, relaxed walking pace, with a light backpack jostle, fading out at the end. Plays once per walk between route points. |
| `sfx/act_change.mp3` | 3.0 s | No | A deep resonant horn call echoing across mountains, with a wind swell rising beneath it, a new stage of the journey beginning. |
| `sfx/reward_popup.mp3` | 0.8 s | No | A small leather pouch opened with a soft flap, followed by a bright rising three-note glockenspiel chime, a reward appearing. |
| `sfx/card_picked.mp3` | 0.5 s | No | A playing card tucked firmly into a leather journal, papery slide and a soft thud, with a tiny warm chime. |
| `sfx/coins_01.mp3` to `_02` | 0.6 s | No | A few old brass and copper coins dropped into a palm and jingling, close and dry. |
| `sfx/buy.mp3` | 0.7 s | No | Coins set down on a wooden counter followed by an item slid across it and a soft satisfied bell ding, a trade done. |
| `sfx/ui_hover.mp3` | 0.05 s | No | A tiny soft wooden tick, very quiet, the lightest possible button hover. |
| `sfx/ui_click.mp3` | 0.12 s | No | A firm short wooden click like a toggle on an old field instrument, clean and satisfying. |
| `sfx/ui_back.mp3` | 0.15 s | No | A soft low wooden click followed by a short paper page turning back, a gentle cancel. |
| `sfx/ui_slider_tick.mp3` | 0.04 s | No | A tiny clean metallic tick like a dial clicking one notch, very short. |
| `sfx/ui_save.mp3` | 0.6 s | No | A leather journal closed with a soft thump and a brass clasp clicking shut, progress saved. |

## Story, events and characters

Added 23 Dec 2026 (polish item 5) for moments that only clicked before. Same direction as the rest: close, dry, hand-made. The story sounds sit under the narration, so keep them soft.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `sfx/page_turn_01.mp3` to `_02` | 0.4 s | No | One page of an old thick paper notebook turned slowly, soft papery swish with a faint crinkle, close and dry. |
| `sfx/tin_lid_open.mp3` | 0.6 s | No | A small old painted tin box with a stiff hinged lid prised open on a mountain top, a short metallic creak and a light tinny clunk. |
| `sfx/ink_reveal.mp3` | 1.2 s | No | A soft magical shimmer like ink slowly soaking up through paper: a faint breathy whisper and three quiet rising glass-like notes. Gentle, warm, not sparkly. |
| `sfx/watch_tick.mp3` | 2.0 s | No | An old brass pocket watch ticking, close to the ear, four clear ticks with a tiny metallic resonance. |
| `sfx/inn_door.mp3` | 1.2 s | No | A heavy old wooden inn door creaking open and thudding shut, with a small brass bell above it ringing once. |
| `sfx/event_open.mp3` | 0.7 s | No | A worn leather journal flipped open on a rock, a soft thump, followed by a short curious two-note plucked string phrase. |
| `sfx/gamble_win.mp3` | 0.8 s | No | A quick bright rising three-note dulcimer flourish, a risky choice paying off, light and happy. |
| `sfx/gamble_lose.mp3` | 0.8 s | No | A short falling two-note wooden flute phrase over a soft low drum thud, a risky choice going wrong, gentle not harsh. |
| `sfx/card_upgrade.mp3` | 0.9 s | No | Two cards pressed together and stamped with a brass seal: a solid thunk, a bright metallic ring and a short rising chime, a card made stronger. |
| `sfx/unlock_reveal.mp3` | 1.4 s | No | A wax seal cracked and a parchment unrolled, then a warm rising four-note bell and string arpeggio, something new unlocked. |
| `sfx/hazard_warded.mp3` | 0.6 s | No | A climbing rope snapping taut and holding, a firm thump of the harness, then a bright clean bell chime, a danger safely answered. |
| `sfx/crux_reveal.mp3` | 1.4 s | No | A deep single frame-drum hit with a long low horn swell under it, a hard climb ahead, serious but not scary. |
| `sfx/top_out.mp3` | 0.7 s | No | A climber hauling over the top of a rock face onto flat ground, a relieved breath and a short two-note rising guitar strum. |
| `sfx/sale_stamp.mp3` | 0.4 s | No | A rubber stamp pressed firmly onto a paper price tag on a wooden counter, one solid thump. |
| `sfx/biscuit_bell.mp3` | 1.0 s | No | A small brass bell on a mule's collar jingling twice as the mule shakes its head. |
| `sfx/biscuit_bray.mp3` | 1.4 s | No | A short good-natured donkey or mule bray, not too loud, slightly comic. |
| `sfx/gerald_squeak_01.mp3` to `_02` | 0.4 s | No | A cross marmot's short sharp chirping squeak, indignant and a little funny. |
| `sfx/pause_in.mp3` | 0.25 s | No | A soft low wooden clack and a short falling whoosh, a game pausing, very quiet. |
| `sfx/pause_out.mp3` | 0.25 s | No | A soft wooden clack and a short rising whoosh, a game resuming, very quiet. |
| `sfx/gust_soft.mp3` | 1.8 s | No | A gentle mountain wind gust passing, rising and falling, soft and airy, plays every few seconds under the music. |
| `sfx/speech_blip.mp3` | 0.3 s | No | A few soft quick mumbled syllables in a friendly male voice, no real words, like a character starting to speak in a cartoon. Used until real voice lines exist. |

## Ambience

Ambience plays quietly under the music, one bed per act, with weather laid on top when it shows up. Long loops avoid an obvious repeat, so ask for 60 to 90 seconds.

| File | Length | Loops | Prompt |
| --- | --- | --- | --- |
| `ambience/amb_act1_forest.mp3` | 1:30 | Yes | Mountain foothill forest ambience: gentle breeze in pine trees, scattered birdsong, a distant stream, occasional creak of branches. Peaceful, no voices, no music. Seamless loop. |
| `ambience/amb_act2_glacier.mp3` | 1:30 | Yes | High glacier ambience: steady cold wind across open ice, faint creaks and groans of the glacier, occasional distant ice crack, crisp and empty. No voices, no music. Seamless loop. |
| `ambience/amb_act3_ridge.mp3` | 1:30 | Yes | Exposed summit ridge ambience: strong howling wind with gusts whistling over rock, flapping fabric, thin cold air, vast and lonely. No voices, no music. Seamless loop. |
| `ambience/weather_snow.mp3` | 1:00 | Yes | Soft steady snowfall in the mountains, muffled hush, light flakes ticking on a jacket hood, a calm quiet wind. Seamless loop. |
| `ambience/weather_storm.mp3` | 1:00 | Yes | A mountain blizzard: roaring wind, driving snow and ice pellets hitting rock and fabric, deep rumbling gusts. Intense but not deafening. Seamless loop. |

## How the game uses them

See the Audio section of documentation/ARCHITECTURE.md for which event plays which sound.

**The big moment (Stage 6, 24 Dec 2026)** uses no new files, only pitch:

- Each rise of the score multiplier in a climb plays `sfx/score_mult_hit` one semitone higher than the last (`MultiplierSteps.pitch_for`: 1.0, 1.06, 1.12... up to 2.0, an octave), back to the first note when a slip breaks the combo or a new climb starts. That move's flat multiplier hit is left out so the two don't ring together.
- Twice the points target (SMASHED IT, once a climb): `sfx/combo_big` at pitch 0.94 and +2 dB, `sfx/target_reached` an octave up (pitch 2.0), and three coin drops (`coins_02`, `coins_01` at 1.15, `coins_02` at 1.3). No music sting: those stop the climbing music.
- All on the SFX bus, so the SFX volume setting covers them; quiet while skipping (F).
