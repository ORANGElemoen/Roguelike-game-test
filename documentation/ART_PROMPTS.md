# Climbing roguelike art prompts

Prompts for the pictures that are still drawn in code: the 17 map event pictures and the 4 starting kit emblems. Card and hazard pictures (`cards/` and `hazards/`) have their own prompts in [NEW_CARD_ART_PROMPTS.md](NEW_CARD_ART_PROMPTS.md) and the "Card art prompts for Forge" doc. Each one has the file name the game looks for. Written for Forge, but any image tool works.

## How to use these prompts

Generate each picture, save it under the exact name shown, and put it in `godot_project/assets/ui/`. The game uses your picture in place of its code-drawn one the next time you press F5.

- **Paths:** every name below is relative to `godot_project/assets/ui/`, so `events/storm.webp` goes in `godot_project/assets/ui/events/storm.webp`. Make the `events` and `kits` folders if they aren't there yet.
- **Format:** `.webp`, `.png` or `.jpg`, any of them under the same name.
- **Placeholders:** until a file is there, the game keeps drawing its own picture, so there is nothing to delete or switch on. A missing file never stops the game. You can add them one at a time.
- **Shared pictures:** the stranded climber and the other expedition can share one picture. If `events/stranded_climber` is missing, the game tries `events/climber`; the same goes for every event and its scene name in brackets in the table.

## The look (paste this before every prompt)

Put this in Forge's style field, or at the start of each prompt, so every picture matches the main menu painting:

> Stylised low-poly faceted digital painting, like a 3D render of a papercraft mountain: flat-shaded triangular facets, soft golden-hour light, warm palette of burnt orange (#d8692c), sandstone (#c98a55), cream (#f6ead2) and a dusky violet sky (#7c5a6a), deep brown shadows (#2e1f15), gentle atmospheric haze, painterly game art. No text, no letters, no logos, no watermark, no frame or border.

**Negative prompt** (if Forge has one): text, letters, words, watermark, signature, frame, border, photograph, photorealistic, blurry, extra limbs, deformed hands.

**The climber** (Jeff, the hero), where a prompt shows him: a lone mountaineer in an orange hooded jacket, a vented helmet with a headlamp, a teal backpack with a coiled rope, and an ice axe. Use the same words each time so he looks the same.

## Map event pictures

- **Size:** 1024 × 1024, square. The game shows them at 300 × 300, so keep the main subject in the middle and big. The bottom fifth gets a soft dark fade, so keep nothing important at the very bottom.
- **Acts:** each event uses the same picture in every act it appears in. The "Acts" column says where it turns up, so the scenery fits.

| File | Event (scene) | Acts | Prompt |
| --- | --- | --- | --- |
| `events/storm.webp` | The Storm Rolls In (storm) | All | A violent mountain storm rolling over a jagged rock ridge: black clouds pouring over the crest, white hail streaking sideways in the wind, a fork of lightning far off. In the lower middle a small lone climber in an orange jacket crouches against the rock. Warm orange rock lit by the last light under a dark purple-grey sky, dramatic contrast. |
| `events/stranded_climber.webp` | A Stranded Climber (climber) | All | A climber sitting on a narrow rock ledge, one ankle wrapped in a bandage, an empty flattened backpack beside them, waving one arm to call someone over. A coil of rope at their side, the cliff dropping away below, a friendly, worried face, warm afternoon light. |
| `events/buried_cache.webp` | A Half-Buried Cache (cache) | All | A rusted old tin supply box half-buried in loose grey scree on a mountain slope, its lid stamped with a faded crest of crossed ice axes (no readable letters). A few tins and an old coil of rope spill out. Small pine trees below, low sun glinting on the metal. |
| `events/fixed_rope.webp` | An Old Fixed Rope (rope) | I, II | Looking up a steep orange rock pitch at an old fixed climbing rope anchored to rusty pitons, frayed and patched with tape in places, swaying a little in the wind. The rope leads up to a sunlit ledge. Tempting and a bit risky. |
| `events/mountain_hut.webp` | A Mountain Hut (hut) | II, III | A small stone mountain hut tucked under a towering cliff and a frozen icefall, smoke curling from its chimney, warm yellow light in one small window, firewood stacked by the door, snow on the roof. A burly keeper in a knitted hat stands in the doorway, arms folded. Blue dusk, cosy against the cold. |
| `events/abandoned_camp.webp` | An Abandoned Camp (camp) | All | An abandoned high camp: a torn tent flapping in the wind, climbing kit left behind in a hurry (carabiners, a small stove, a sleeping bag, spare gloves). In front, a cheeky marmot sits on a food bag looking straight at us. Windswept grass and rock, late afternoon light. |
| `events/practice_boulder.webp` | A Practice Boulder (boulder) | I, II | A big rounded boulder beside a mountain trail, covered in old white chalk marks and handprints, a chalk bag and a folded crash pad at its foot. Pine trees and a sunlit valley behind. Calm and inviting. |
| `events/cairn.webp` | The Old Cairn (cairn) | All | A tall stone cairn marking a mountain trail, stones carefully stacked and balanced, small offerings tucked between them: a faded ribbon, a brass button, a sprig of heather. Thin strips of coloured cloth flutter from a stick on top. A wide valley behind in golden light. Quiet and a little sacred. |
| `events/other_expedition.webp` | Another Expedition (climber) | All | A big, well-funded climbing team resting beside a trail: four climbers in matching bright teal jackets with shiny new gear, one flying a small camera drone, a pile of matching duffel bags with plain logos (no readable text). Friendly and a bit showy. A rocky ridge behind them. |
| `events/ice_cave.webp` | An Ice Cave (cave) | II | The mouth of a glowing blue ice cave in a glacier, smooth turquoise walls, icicles hanging at the entrance, something small glinting gold deep inside. Wind-blown snow outside the entrance. Cold, still and a little magical. Here the palette turns cool: turquoise and deep blue, with the gold glint as the warm accent. |
| `events/snow_bridge.webp` | A Snow Bridge (crevasse) | II, III | A narrow bridge of old snow spanning a deep blue crevasse in a glacier, sagging in the middle, dark depths below, a faint line of boot prints leading onto it. Jagged ice towers on both sides. Tense and quiet, cool blues with warm light on the far side. |
| `events/high_view.webp` | The View from the Ridge (view) | III | The view from a high summit ridge as the clouds part: the whole mountain range lies below in layers of warm haze, a sea of clouds with peaks poking through. A lone climber in an orange jacket sits on a rock in the foreground with their back to us. Peaceful and vast. |
| `events/gerald_revenge.webp` | Gerald's Revenge (camp) | I | A plump, furious marmot sitting on a sunlit sandstone boulder above a mountain trail, cheeks stuffed, holding a biscuit in both paws and glaring straight at us. A small round chalk bag dangles from the rock beside him, an open rucksack lies spilled on the trail below. Pines and warm afternoon light. |
| `events/biscuit_runs_off.webp` | Biscuit Runs Off (climber) | I, II | A sturdy brown mule with a brass bell and flapping saddlebags trotting away along a rocky mountain trail, tins bouncing out of one bag. Far behind, a trader in a wide-brimmed hat runs after it holding a halter. Dust kicked up, warm golden light, funny and lively. |
| `events/apex_drone.webp` | The Apex Drone Crashes (climber) | II, III | A small camera drone crashed nose-first in the snow of a glacier, one propeller still spinning, a strip of tape on its arm. Further up the slope a climber in a bright teal expedition jacket waves both arms. Leaning ice towers and a deep blue sky behind. Cool blues with a warm accent on the drone. |
| `events/letter_in_tin.webp` | A Letter in a Tin (cache) | All | A small rusted tin wedged in a crack of warm orange rock, its lid open and stamped with a faded sprig of juniper. Inside lies an old cream envelope, a little yellowed, addressed in careful handwriting (no readable letters). Soft afternoon light on the stone, quiet and tender. |
| `events/mags_old_route.webp` | Mags's Old Route (rope) | I, II | Looking up a steep sandstone wall at an old forgotten climbing line: a row of rusty bolts climbing the rock, each with faded white chalk marks and little chalk scribbles beside it (no readable letters), an old frayed sling hanging from one bolt. The main trail winds away below. Inviting and a bit cheeky. |

The prompts leave room for the lore's cast if you want them in: the stranded climber can be Dez, the hut keeper Hennie, the other expedition Kasia's Apex team, and the marmot Gerald.

**Story versions:** [LORE_INTEGRATION.md](LORE_INTEGRATION.md) has its own prompts for the same twelve events, with the lore's characters and the juniper crest, saved as `event_storm.png` and so on at 16:9. Use whichever set you like. Either way, put the picture in `godot_project/assets/ui/events/`: the game takes both sets of names, and shows the middle square of a 16:9 picture.

## Starting kit emblems

- **Size:** 512 × 512, square, the emblem centred on a plain dark background (#1d1a1c).
- **Shown:** in round seals about 48 px across on the Choose Your Climb screen. The game crops them to a circle, so keep the design inside the middle 80% and use bold, simple shapes that still read when small. Locked kits show the emblem dimmed with a lock.

| File | Kit | Prompt |
| --- | --- | --- |
| `kits/starter.webp` | Starter | A round emblem: a brass pocket watch with cracked glass in front of a crossed ice axe and a chalk bag. Warm brass, burnt orange and cream, bold simple shapes, centred. |
| `kits/alpinist.webp` | Alpinist (light and fast) | A round emblem: a light climbing shoe with a small wing at the heel, in front of a sharp snowy peak with a speed line across it. Teal, cream and a touch of orange, bold simple shapes, centred. |
| `kits/traders_purse.webp` | Trader's Purse | A round emblem: a worn leather coin purse tied with string, a few gold coins spilling out, and a small brass mule bell. Sandstone, gold and warm brown, bold simple shapes, centred. |
| `kits/big_wall.webp` | Big Wall (heavy and safe) | A round emblem: a heavy, battered haul bag with a coil of rope and a row of pitons hanging from it, against a sheer rock wall. Deep brown, burnt orange and steel grey, bold simple shapes, centred. |

## Full-screen paintings (act backdrops, loading, key art)

Wide paintings that fill the screen, 1920 x 1080 or larger (1824 x 1248 from Forge crops fine). Save them in `godot_project/assets/ui/screens/` (or `panels/`); the prompts are the ACT, LOAD and KEY lines in `concept_art/cards/forge_prompts/extras_index.txt`. Keep the bottom third fairly calm: the loading screen's words and bar sit there.

| File | Shows | Prompt line |
| --- | --- | --- |
| `screens/act1_backdrop.webp` | Behind the trader and event screens in Act I, and on the loading screen before Act I climbs | ACT1 |
| `screens/act2_backdrop.webp` | The same for Act II | ACT2 |
| `screens/act3_backdrop.webp` | The same for Act III | ACT3 |
| `screens/loading_canyon.webp` | Loading screen when a run starts or a save loads (add `loading_1` to `loading_6` for more; they take turns) | LOAD1 |
| `screens/key_art.webp` | Loading screen when there's no loading picture | KEY1 |

## Checking them in the game

- Event pictures: start a run and take a "?" stop on the map. To see every event, run `godot --resolution 1280x720 -- --seed=7 --capture-events=DIR` from `godot_project/` (it saves each event screen).
- Kit emblems: unlock a second kit (or clear Act I once), then Start run opens Choose Your Climb.
