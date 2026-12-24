# Bringing the lore into the game

Planned 22 December 2026, from [LORE.md](LORE.md). Phases 1 (words), 2 (story moments), 3 (characters on the mountain) and 5 (the title, Summit Tally) are built: every line lives in `godot_project/scripts/lore/lore_text.gd`, the scenes in `scripts/lore/story_scene.gd`, painted story pictures go in `godot_project/assets/ui/story/` and portraits in `assets/ui/portraits/<prue|dez|hennie|gerald|kasia|june>` under the file names below; the live, editable copy is the Claude Doc of the same name.

The story goes in through words first, then story moments at the summit and after a fall, then characters and finally Orange’s art. Each phase is playable on its own.

## Plan

Five phases, each merged into main on its own so the game stays playable the whole way. Phases 1 to 3 need no new art from you; they use code-drawn placeholders that your art replaces in phase 4.

| Phase | What changes | Needs your art? |
| --- | --- | --- |
| 1. Words | Every screen’s text speaks the lore: the inn as base camp, “Sent down” instead of “You fell”, the twelve events rewritten around Dez, Prue, Hennie, Gerald, the Apex lot and June’s caches, flavour lines on cards, Mags’s tips on loading, the Progress screen as the tally board | No |
| 2. Story moments | An opening scene (the watch and June’s note) before the first run; the summit register scene with June’s page after each first summit at a grade; a Juniper House scene where Jeff reads it and June answers; a short “sent down” wake-up with Mags after a fall; the register as a book on the Progress screen, one page per grade | No: placeholder panels first |
| 3. Characters on the mountain | Jeff’s short lines during a climb (perfect move, slip, ledge, crux, summit); portraits on the event, trader and hut screens; the juniper crest on caches; Gerald turning up | No: placeholder portraits first |
| 4. Art swap-in | Your concept art becomes the event pictures, portraits and story panels; I build the matching 3D pieces in Blender (the register box on the summit, June’s juniper tin, the inn for the menu) | Yes: the prompts below |
| 5. Title and polish | Pick the title (Old Tally, Sent Down or another), update the menu, store text and credits; tie the unlock messages to the people who give them | A logo, if you want one |

Which Blender models phase 4 builds, and where each one stands in the 3D game, is in [BLENDER_MODEL_PLAN.md](BLENDER_MODEL_PLAN.md) (22 December 2026).

**What stays the same**

No rule, number or balance changes. The story explains the systems the game already has, so phases 1 to 3 are text, screens and a little saved progress (which pages you have read). The simulation never reads any of it.

**One fix to the lore bible**

Your art direction says orange expedition clothing, so Jeff’s jacket is orange, not “a sensible colour”. I’ve changed that line in the lore bible to match.

## Where the story shows up

Every screen in the game today gets a part of the story; the phase column says when.

| Screen | Today | With the lore | Phase |
| --- | --- | --- | --- |
| Main menu | Working title, “A climbing roguelike” | Working title kept until you choose; tagline “A mountain that keeps score”. Later, the inn and its tally board behind the painting | 1, then 4 |
| First Start run | Straight to the map | The opening: June’s shoebox note and the watch (four short panels), then Mags at the inn. Shown once; replayable from Progress | 2 |
| Every Start run | Straight to the map | The morning at the Sent-Down Inn: Mags at the tally board with a line about the last run, the watch, then the camera glides from the inn to base camp ([RUN_OPENING.md](RUN_OPENING.md), 24 Dec 2026) | 2 |
| Guided climb | Coach tips | Mags talks Jeff through his first morning: “Don’t name anything. You’ll get attached.” | 1 |
| Run setup (Choose your climb) | Grade and kit | Each grade shows the page it earns (“June’s page, 1968”); kits say who gave them (Dez’s rack, Prue’s credit, the Apex lot’s big-wall kit) | 1 |
| Map | Act names, weather | Act intro line in Jeff’s or Mags’s words, the weather as the mountain’s mood (“Old Tally’s in a temper”) | 1 |
| Climb | Moves, hazards, ledges | Jeff’s short lines on perfect moves, slips and ledges; ledge names from the lore (pine ledge, humming ice cave) | 3 |
| Major challenge window | Rules in full | One line of lore above the rules: Arthur’s saying for the Icefall, “There’s no way round the Buttress” | 1 |
| Reward | “Section complete” | Same layout, plus where the card came from when the lore says (a juniper tin, Dez) | 1 |
| Trader | “Travelling trader” | “Prue and Biscuit”, Prue’s portrait, her sale line, “Prue’s stew” for the hot meal | 1, portrait in 3 |
| Events | Generic story text | All twelve rewritten for the cast; the stranded climber is Dez, the camp is Gerald’s, the cache has June’s crest | 1 |
| Rest camp and act camp | Toast line | A short camp line, sometimes a memory from June’s pages you’ve already read | 1 |
| Summit | “Summit reached” end screen | The register scene: the tin box, June’s page fades up for the grade you climbed (new pages only), Jeff signs, then the end screen | 2 |
| After a summit | Back to the menu | Juniper House: Jeff reads the page; June answers with her line from the lore bible | 2 |
| Fall | “You fell” | “Sent down”: Jeff wakes on the inn’s doorstep; Mags has a line (several, picked by how far he got); “Morning, Mags” | 1, scene in 2 |
| Progress | Totals, grades, milestones | The tally board above the bar, and the register as a book: nine pages, blank until earned, each readable again | 1, book in 2 |
| Unlocks | “Unlocked: the Alpinist kit” | Said by whoever gives it: “Dez left you their old rack” | 1 |
| Cards | Rules text | A short flavour line on cards with a story (Summiteer’s Watch: “Nana’s. Still ticking.”) | 1 |

**What gets saved**

The player profile gains the pages read, the opening seen, and which Juniper House scenes have played. Runs and saves are unchanged.

**How long each phase is**

Phase 1 is mostly writing and a few labels, so it’s the quickest. Phase 2 is the biggest: two new scene types and the register book. Phase 3 is small once phase 2’s portraits exist.

## Art prompts

Start with the five marked first: Jeff, Nana June, Mags, the register and the inn. Those five set the look for everything else, and phase 2 needs them most.

**How to use these**

- Paste the style line at the end of every prompt, so all the pieces match the menu painting and the art direction.
- Save each picture in the folder named under it, with the file name given. I’ll crop, size and import them.
- Characters: ask for a turnaround (front, side, back) on a plain background, so I can model them in Blender and cut portraits.
- If a picture comes out with text or a logo in it, run it again; I add all words in the game.

**Style line (add to every prompt)**

```text
Stylised painterly illustration with a miniature-diorama feel, warm golden sandstone and orange-brown rock, snowy whites and cool blues for contrast, soft atmospheric light, strong readable silhouettes, detailed but approachable, gentle humour, not photorealistic, no text, no lettering, no logos, no watermark.
```

### Characters

Save in `concept_art/characters/`. Turnaround sheets at 3:2; portraits at 1:1.

**1. Jeff Morrow (first)** · `jeff_turnaround.png`

```text
Character turnaround sheet, front, side and back views on a plain light background: Jeff Morrow, a 36-year-old office clerk turned mountain climber, average build, slightly soft, friendly tired face with a few days of stubble, kind eyes, a little anxious but determined. Brand-new orange expedition jacket with the sleeves rolled up, grey climbing trousers, beanie, harness with a few carabiners, a small round chalk bag on his hip, sturdy new boots. An old brass wristwatch with a cracked glass face on his left wrist, clearly visible.
```

**2. Nana June Morrow, aged 92 (first)** · `june_92_portrait.png`

```text
Warm portrait of Nana June Morrow, a sharp, funny 92-year-old woman sitting in an armchair by a window in a care home room, white hair in a loose bun, bright clever eyes, a knitted cardigan, a crossword and a pen on her lap, a cup of tea on the side table. Through the window behind her, a great three-banded mountain: warm rocky slopes, a blue glacier and a sharp snowy summit ridge. Afternoon light, cosy and a little bittersweet.
```

**3. June Morrow, aged 32, in 1966** · `june_1966_turnaround.png`

```text
Character turnaround sheet, front, side and back: June Morrow in 1966, a 32-year-old pioneering mountaineer, wiry and confident, short practical hair, a big grin, a hand-knitted wool jumper under a canvas anorak, hemp rope coiled over one shoulder, wooden-shafted ice axe, leather boots, a brass wristwatch with a clear new glass face. Faded 1960s colours, the same character as an old lady who still has that grin.
```

**4. Mags, landlady of the Sent-Down Inn (first)** · `mags_turnaround.png`

```text
Character turnaround sheet: Mags, a weathered, broad-shouldered woman in her sixties who runs a mountain pub, grey hair cropped short, forearms like a climber's, a tea towel over one shoulder, an apron over a faded fleece, an old scar across one knuckle, a dry, unimpressed expression with a hint of warmth. She holds a big brown teapot.
```

**5. Prue Aldana and Biscuit the mule** · `prue_and_biscuit.png`

```text
Character sheet: Prue Aldana, a travelling mountain trader of uncertain age, wiry and sun-browned, wide-brimmed hat, many-pocketed waistcoat, a pencil behind one ear, a shrewd but fond smile, beside Biscuit, a small stubborn grey mule loaded with packs, ropes, tins, lanterns and a little hand-painted sale board with no writing on it. Show Prue front and side, Biscuit side on.
```

**6. Dez** · `dez_turnaround.png`

```text
Character turnaround sheet: Dez, a lean, capable climber in their late twenties, androgynous, cheerful and a bit sheepish, mismatched patched gear, bright headband, an ankle strapped with tape, an almost empty rucksack, a whistle on a cord. They look like someone who is very good at climbing and always ends up stuck on a ledge helping somebody else.
```

**7. Hennie, the hut keeper** · `hennie_turnaround.png`

```text
Character turnaround sheet: Hennie, a huge, quiet, gentle man in his fifties who keeps a stone mountain hut, big beard flecked with grey, wool hat, thick jumper with patched elbows, leather apron, a wooden spoon in one huge hand and a split log under the other arm. Calm, kind eyes.
```

**8. Kasia and the Apex lot** · `apex_expedition.png`

```text
Group character sheet: a flashy sponsored climbing expedition of four in matching glossy teal jackets with bold stripes, expensive gear, a small camera drone hovering above them. Their leader, Kasia, a confident woman in her thirties with mirrored sunglasses pushed up on her head, holds a steaming mug and is smiling despite herself. The others are filming each other.
```

**9. Gerald the marmot** · `gerald_sheet.png`

```text
Character sheet of Gerald, a plump, furious alpine marmot, roughly the size of a loaf of bread, poses: glaring, running off with a packet of biscuits, standing up on hind legs in outrage, peeking out of a torn tent. Expressive and funny, still a believable animal.
```

**10. Arthur “Arty” Morrow** · `arthur_1971.png`

```text
Faded colour snapshot style illustration from 1971: Arthur Morrow, a lanky, cheerful man with big ears and a terrible knitted scarf, standing outside a stone mountain hut holding a dented kettle, beaming at the viewer, a pot of stew steaming badly on a camp stove behind him.
```

### Props

Save in `concept_art/ui/`. 1:1.

**11. The summit register (first)** · `register_box.png`

```text
Prop concept: a weathered tin box once painted red, chained to an iron stake hammered into summit rock, the lid open, inside a fat old notebook wrapped in clear plastic, its pages yellowed, one page faintly glowing as if ink is rising up through the paper. Snow dusting the rock, deep navy sky.
```

**12. June’s juniper tin and crest** · `juniper_tin.png`

```text
Prop concept sheet: a rusted 1960s food tin half buried in scree, its lid stamped with a simple emblem of a juniper sprig with three berries inside a circle. Next to it, the juniper emblem alone as a clean flat icon on plain background, and a frayed old fixed rope with a brass hook stamped with the same sprig.
```

**13. The Summiteer’s Watch** · `summiteers_watch.png`

```text
Prop close-up: an old brass mountaineering wristwatch on a worn leather strap, cracked glass, a cloudy face with a small mountain motif, scratched case, still ticking. Shown flat and also on a wrist, catching warm light.
```

### Places

Save in `concept_art/environments/`. 16:9.

**14. The Sent-Down Inn at dawn (first)** · `inn_exterior_dawn.png`

```text
Environment concept: a small stone and timber pub at the very end of a mountain road where the tarmac gives up, warm light in the windows at dawn, a cushion and a teapot on the doorstep, a hand-painted sign with only a picture of a falling boot, ropes and old ice axes hanging from the porch. Behind it, a huge three-banded mountain: warm sandstone slopes with pines, a blue glacier, and a sharp snowy ridge catching the first sun.
```

**15. Inside the inn: the tally board** · `inn_interior_tally_board.png`

```text
Environment concept: the cosy interior of a climbers' pub, low beams hung with frayed ropes, snapped ice axes and old boots, a crackling fire, mismatched chairs, tired climbers with bruises drinking tea, and above the bar a giant chalkboard reaching the ceiling covered in rows of chalk tally marks and little symbols, with a wooden ladder leaning against it. No readable words.
```

**16. Nana June’s room at Juniper House** · `juniper_house_room.png`

```text
Environment concept: a small, warm care home room, an armchair by a big open window, a side table with a teacup and a crossword, framed faded photos of a mountain on the wall, an empty chair beside the armchair for a visitor, and filling the window, the great mountain in late afternoon light.
```

**17. Hennie’s hut under the Icefall** · `hennie_hut.png`

```text
Environment concept: a squat stone mountain hut tucked under a cliff, smoke curling from the chimney, a woodpile the size of a bus, a lantern in the window, snow all around, and above it the towering blue seracs of a great icefall leaning over everything. Warm interior glow against cold blue dusk.
```

**18. The summit** · `summit_platform.png`

```text
Environment concept: the tiny snowy summit of a great mountain, a platform the size of a kitchen table, an iron stake with a red tin box chained to it, a sheer drop on all sides, a deep navy sky with a rosy band along the horizon, and the whole range spread out far below with a tiny town in the valley.
```

### Story scenes

Save in `concept_art/ui/story/`. 16:9. These are the panels for the opening, falls, summits and Juniper House. Keep Jeff, June and Mags looking like their sheets above.

**19. Opening: the shoebox** · `opening_1_shoebox.png`

```text
Story panel: a small cottage kitchen table at dusk, an open shoebox holding an old brass wristwatch nestled in tissue paper and a folded handwritten note, a mug of tea going cold beside it. Through the kitchen window, a great mountain fills the view, its summit catching the last light.
```

**20. Opening: the note** · `opening_2_note.png`

```text
Story panel, close-up over the shoulder of a man in an orange jacket holding a folded handwritten letter in shaky old-lady handwriting (the writing unreadable, just loops and lines), a faint sprig of juniper drawn in the corner, his thumb resting on it.
```

**21. Opening: the watch ticks** · `opening_3_watch.png`

```text
Story panel: a man's wrist close up as he winds an old brass watch with a cracked glass face, and in the window behind, slightly out of focus, the great mountain seems to turn very slightly towards him, like a cat hearing a sound. A touch of quiet magic in the light.
```

**22. Opening: the inn door** · `opening_4_inn_door.png`

```text
Story panel: Jeff in his too-new orange jacket, price tag still hanging from the sleeve, stepping through the door of a cosy climbers' pub; the landlady Mags behind the bar looks him up and down, teapot in hand, unimpressed; climbers turn to look; a giant chalk tally board above the bar.
```

**23. Sent down** · `sent_down_doorstep.png`

```text
Story panel: dawn on the doorstep of a stone mountain pub, Jeff sitting up dazed with a bruise and an empty rucksack, a cushion under him, a steaming cup of tea set down beside him, Mags leaning in the doorway with her arms folded and a dry half-smile. The mountain behind them has visibly changed shape overnight, a new ridge where a gully was.
```

**24. The register at the summit** · `summit_register_reading.png`

```text
Story panel: Jeff kneeling on a tiny snowy summit, the red tin box open beside him, holding the old notebook as a page of faded ink slowly appears and softly glows, his face lit from below, tears frozen on his stubble, the whole range far below under a navy and rose sky.
```

**25. Reading to Nana** · `juniper_house_reading.png`

```text
Story panel: in a warm care home room, Jeff sits beside his 92-year-old grandmother's armchair reading aloud from a notebook; she has her eyes closed and is smiling, one hand resting on his wrist over the old brass watch; the mountain fills the open window behind them in golden light.
```

**25b. Nana June's reply** · `juniper_house_reply.png` (added 23 Dec 2026)

The last panel at the summit, and the second panel when a page is read again from June's pages. It shows her answer to the page, so it should read as a different moment from Reading to Nana: she is awake and talking. Until it is saved the panel borrows `juniper_house_reading`.

```text
Story panel: the same warm care home room a moment later, Nana June awake and laughing in her armchair, turned towards the open window where the mountain glows in late afternoon light, one finger tapping the cracked glass of the old brass watch on Jeff's wrist while he listens beside her with the open notebook on his knee.
```

**26 to 34. June’s pages, one per grade** · `june_page_0_1966.png` to `june_page_8_1990.png`

These show as small faded pictures on the register’s pages. Use one prompt per page, each starting with this line:

```text
Faded watercolour vignette, soft edges fading into old yellowed paper, like a memory painted in a diary, of young June Morrow on the mountain:
```

Then add the scene:

| Page | File | Scene to add |
| --- | --- | --- |
| Grade 0 · 1966 | `june_page_0_1966.png` | sitting on the summit at sunrise sharing a cheese-and-pickle sandwich with a raven |
| Grade 1 · 1968 | `june_page_1_1968.png` | climbing in perfect flow up a slab, carrying a full cup of tea in one hand without spilling a drop |
| Grade 2 · 1971 | `june_page_2_1971.png` | wearing comically bad knitted gloves, laughing at her wedding outside the stone hut, Arthur holding a pot of terrible stew |
| Grade 3 · 1974 | `june_page_3_1974.png` | striding along a short trail between pitches, looking back down at a tiny cottage in the valley with a baby’s washing on the line |
| Grade 4 · 1977 | `june_page_4_1977.png` | on a ledge with raw fingers after a long slip, looking back up the rock, stubborn and grinning |
| Grade 5 · 1984 | `june_page_5_1984.png` | alone at a cold, dark camp in winter, a single candle in the tent, Arthur’s terrible scarf around her neck |
| Grade 6 · 1987 | `june_page_6_1987.png` | burying a tin stamped with a juniper sprig in the scree and fixing a rope on a steep pitch for climbers who will come later |
| Grade 7 · 1989 | `june_page_7_1989.png` | climbing through a fierce hailstorm, head down, determined, a small knitted baby bootee tied to her pack |
| Grade 8 · 1990 | `june_page_8_1990.png` | at the summit with a heavy pack, setting the old notebook into the red tin box, a newborn’s photo tucked in its pages |

**35. The end of the beginning** · `ending_jeff_page.png`

```text
Story panel: morning outside a mountain pub, Jeff in weathered, no-longer-new orange gear winding his old brass watch and shouldering his pack, a little juniper sprig chalked beside his name on the tally board visible through the window, the great mountain bright and inviting ahead.
```

### Event pictures

Save in `concept_art/ui/events/`. 16:9. These replace the code-drawn pictures on the twelve map events; I’ll crop them to the event screen. To see one in the game straight away, put a copy in `godot_project/assets/ui/events/` under the same name: the game picks it up and shows its middle square (see [ART_PROMPTS.md](ART_PROMPTS.md), which also has a non-story version of each prompt).

| Event | File | Prompt (then the style line) |
| --- | --- | --- |
| The Storm Rolls In | `event_storm.png` | Black storm clouds pouring over a rocky ridge, the first hail bouncing off warm sandstone, a small climber in an orange jacket looking up from a crack in the rock |
| A Stranded Climber | `event_stranded_climber.png` | Dez sitting on a narrow ledge above a crevasse with a taped ankle and an empty pack, waving cheerfully at the viewer |
| A Half-Buried Cache | `event_buried_cache.png` | A rusted tin box stamped with a juniper sprig poking out of orange scree, a pickaxe beside it, warm afternoon light |
| An Old Fixed Rope | `event_fixed_rope.png` | An old frayed rope hanging down a steep sandstone pitch from a brass hook stamped with a juniper sprig, sun behind it |
| A Mountain Hut | `event_mountain_hut.png` | Hennie in the doorway of his stone hut under the icefall, stew steaming, woodpile beside him, smoke from the chimney |
| An Abandoned Camp | `event_abandoned_camp.png` | A torn tent flapping on a pine ledge, scattered kit, and Gerald the marmot glaring out from inside with a biscuit in his mouth |
| A Practice Boulder | `event_practice_boulder.png` | A big boulder beside a trail covered in old white chalk marks and handprints, pines around, golden light |
| The Old Cairn | `event_old_cairn.png` | A tall stone cairn beside a mountain trail with a small cloth bag of offerings on top, the mountain looming quietly behind as if watching |
| Another Expedition | `event_other_expedition.png` | The Apex expedition in matching teal jackets resting around a stove on a ridge, a camera drone hovering, Kasia offering a mug |
| An Ice Cave | `event_ice_cave.png` | A glowing blue ice cave mouth in a glacier wall, something glinting deep inside, gentle humming light |
| A Snow Bridge | `event_snow_bridge.png` | A thin arch of old snow over a deep blue crevasse, footprints leading onto it, the long way round snaking off into the distance |
| The View from the Ridge | `event_view_from_ridge.png` | Clouds parting on a knife-edge summit ridge to reveal the whole range below and a tiny town in the valley, a climber sitting quietly on the ridge |
| Gerald's Revenge | `event_gerald_revenge.png` | Gerald the marmot on a sunlit sandstone boulder above the trail, cheeks stuffed, a biscuit in both paws, glaring at the viewer, Kevin the round chalk bag dangling from the rock beside him, Jeff's rucksack spilled open on the trail below, pines, warm afternoon light |
| Biscuit Runs Off | `event_biscuit_runs_off.png` | Biscuit the mule trotting off along a rocky trail with his bell swinging and saddlebags flapping, tins bouncing out, Prue in her wide-brimmed hat and orange waistcoat running after him far behind holding a halter, dust in golden light |
| The Apex Drone Crashes | `event_apex_drone.png` | The Apex expedition's camera drone crashed nose-first in glacier snow, one propeller still spinning, while Kasia in her teal Apex jacket waves both arms further up the slope, ice towers and a navy sky behind |
| A Letter in a Tin | `event_letter_in_tin.png` | A small rusted tin stamped with a juniper sprig wedged in a crack of orange sandstone, lid open, an old cream envelope inside addressed in careful capitals (no readable letters), soft afternoon light, quiet and tender |
| Mags's Old Route | `event_mags_old_route.png` | Looking up a steep sandstone wall at Mags's forgotten old route: a line of rusty bolts, each with a small chalk mark and faded chalk scribbles beside it (no readable letters), an old frayed sling on one bolt, the main trail winding away below |

### Card pictures with a story

Save in `concept_art/cards/`. 4:3, the subject centred so I can crop it into the card frame. You lead card illustration, so these are only the six starter cards that carry the story; the rest can follow your own designs.

| Card | File | Prompt (then the style line) |
| --- | --- | --- |
| Summiteer’s Watch | `card_summiteers_watch.png` | An old brass mountaineering watch with cracked glass on a worn leather strap, lying on rock in warm light |
| Calculated Risk | `card_calculated_risk.png` | A climber looking up a cliff as a loose block starts to fall, already shifting to the side, calm and ready |
| Chalk Up | `card_chalk_up.png` | A round chalk bag with a little face sewn on it (Kevin), a hand dipping in, a puff of white chalk |
| Dynamic Climber | `card_dynamic_climber.png` | A climber mid-leap between two holds on golden sandstone, motion lines, joyful |
| Flow State | `card_flow_state.png` | A climber moving smoothly up a slab, soft glowing ribbons of light following their hands and feet like a hum |
| Emergency Supplies | `card_emergency_supplies.png` | An open dented tin stamped with a juniper sprig, holding chocolate, a bandage and a flask |
