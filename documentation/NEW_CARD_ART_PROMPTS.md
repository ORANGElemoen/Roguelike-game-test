# New card and hazard art prompts for Forge

Prompts for the 13 cards and 6 hazards added on 22 December 2026 (card batch 3 and the new hazard kinds, see [DESIGN_DECISIONS.md](DESIGN_DECISIONS.md#hazard-kinds-and-card-batch-3-22-december-2026)). They follow the "Card art prompts for Forge" doc: same settings, same warm and cold style text, same negative prompt.

## Where the pictures go

Save each picture in `godot_project/assets/ui/cards/` under the name given with its prompt, as `.webp`, `.png` or `.jpg`, then press F5. This is the same picture slot system as the event and kit pictures in [ART_PROMPTS.md](ART_PROMPTS.md): with no file the code-drawn placeholder stays. A picture there shows everywhere that card does: hand, passive row, deck editor, rewards and traders. Upgraded "+" cards and second copies use the same picture. Pictures are cropped to fill the card's art box, so keep the subject near the middle.

The same folder works for the older 35 cards too: `cards/<card id>.png`, for example `cards/dynamic_climber.png` or `cards/summiteers_watch.png` (the id is the card's `.tres` file name). The lore plan's names work too: `cards/card_summiteers_watch.png` is found the same way.

Hazard pictures go in `godot_project/assets/ui/hazards/` as `<name>.png` (the hazard's name in lower case, spaces as underscores) and show in the "What's ahead" panel before that hazard. The Loose Rock picture from the first doc works too, as `hazards/loose_rock.png`.

## How to use these

- Make every card and hazard at **1216 x 832**.
- Paste the prompt, then replace **[WARM]** or **[COLD]** with the matching style text below.
- Leave the card's name out of what you paste, or SDXL may try to draw it as text.
- Keep the seed you used for the first batch, so the new cards look like the same family.

## Settings

```
UI: xl    Checkpoint: sd_xl_base_1.0
Sampler: DPM++ 2M    Schedule: Karras    Steps: 28    CFG: 6
Batch count 1, batch size 1
Size: 1216 x 832
Hires. fix: R-ESRGAN 4x+, upscale 1.5, hires steps 15, denoising 0.35
```

## Warm style: paste where [WARM] stands

```
stylised painterly fantasy illustration, expressive textured brushwork, bold readable silhouette, illustrated adventure book art, dramatic warm golden-hour directional sunlight, soft atmospheric haze, rich earthy colour palette, burnt orange and warm sandstone, terracotta, rust red, muted purple shadows, subtle chalk dust particles, high contrast focal point, full bleed, edge to edge
```

## Cold style: paste where [COLD] stands

```
stylised painterly fantasy illustration, expressive textured brushwork, bold readable silhouette, illustrated adventure book art, cold diffuse morning light, drifting snow haze, glacier blue, slate grey, pale teal ice, small warm accent of burnt orange, muted violet shadows, high contrast focal point, full bleed, edge to edge
```

## Negative prompt (all cards and hazards)

```
text, typography, letters, numbers, watermark, logo, signature, border, white border, frame, margin, poster border, card border, UI, hud, icons, photorealistic, hyperrealistic, 3d render, glossy plastic, low poly, flat vector, anime, chibi, neon colours, flat lighting, blurry, cluttered composition, extra fingers, deformed hands, extra limbs
```

## Techniques

**Mirror Move** (`cards/mirror_move.png`)

```
climber in an orange jacket on a sandstone wall, the exact same pose echoed by a faint glowing double just beside them, symmetrical composition, [WARM]
```

**Ice in the Veins** (`cards/ice_in_the_veins.png`)

```
climber in an orange jacket hanging calmly from one frost-covered hand above a deep crevasse, cold steady eyes, frost creeping up the sleeve, [COLD]
```

**Pitch by Pitch** (`cards/pitch_by_pitch.png`)

```
tall sandstone wall split into stages by small ledges and belay anchors, climber in an orange jacket partway up, rope zigzagging up the route, [WARM]
```

**Grit** (`cards/grit.png`)

```
climber in an orange jacket with scraped knuckles gritting their teeth and hauling back onto the wall after a slip, dust and pebbles falling away, [WARM]
```

**Patient Line** (`cards/patient_line.png`)

```
climber in an orange jacket taking a long winding detour along a ledge around a crumbling section of cliff, safe path, calm and unhurried, [WARM]
```

## Equipment

**Climbing Helmet** (`cards/climbing_helmet.png`)

```
battered burnt orange climbing helmet hanging from a harness, scratched and dented by falling stones, small rocks bouncing off it, [WARM]
```

**Down Mittens** (`cards/down_mittens.png`)

```
thick puffy down mittens with burnt orange cuffs gripping an ice axe, frost crystals on the fabric, snow drifting past, [COLD]
```

**Insulated Boots** (`cards/insulated_boots.png`)

```
pair of heavy insulated mountaineering boots on a sun-baked rock ledge, heat shimmer in the air, a dented water bottle beside them, [WARM]
```

**Locking Carabiner** (`cards/locking_carabiner.png`)

```
close-up of a steel locking carabiner with its gate screwed shut on a taut orange rope, glint of light on the metal, cliff dropping away behind, [WARM]
```

## Climbing deck (actives)

**Dig Deep** (`cards/dig_deep.png`)

```
exhausted climber in an orange jacket clinging to the wall with eyes closed, gathering a last burst of strength, warm glow rising from their chest, [WARM]
```

**Send It** (`cards/send_it.png`)

```
climber in an orange jacket bursting over a bulge of rock in one explosive move, a spiral of golden light and chalk dust whirling behind them, [WARM]
```

**Warm Hands** (`cards/warm_hands.png`)

```
climber in an orange jacket cupping their hands around a small stove flame on an icy ledge, steam and breath in the air, warm glow on cold fingers, [COLD]
```

**Pace Yourself** (`cards/pace_yourself.png`)

```
climber in an orange jacket walking slowly and steadily up a long snow ridge, a neat even line of footprints behind, measured breathing, [COLD]
```

## The four builds (card batch 4, 24 December 2026)

Eleven cards for Stage 3 of the builds plan. Until they're painted, the game draws a placeholder.

**Iron Grip** (`cards/iron_grip.png`)

```
close-up of a climber's chalked hand clamped firmly on a sandstone edge, knuckles white, forearm tendons standing out, calm and in control, [WARM]
```

**White Knuckles** (`cards/white_knuckles.png`)

```
climber in an orange jacket locked onto a steep overhang with both hands, white-knuckled grip, chalk dust drifting, a long drop below, [WARM]
```

**Death Grip** (`cards/death_grip.png`)

```
climber in an orange jacket hauling hard on a single small hold, face straining, chalk bursting from the fingers, rock flakes breaking off, [WARM]
```

**Shake Out** (`cards/shake_out.png`)

```
climber in an orange jacket hanging from one arm on a ledge, shaking out the other arm loosely, deep breath, a bright gap in the cloud, [WARM]
```

**Long Haul** (`cards/long_haul.png`)

```
lone climber in an orange jacket with a big pack on a very long ridge that winds into the distance, steady stride, [COLD]
```

**Second Lungs** (`cards/second_lungs.png`)

```
climber in an orange jacket pausing on a snowy ridge, breath steaming in a big cloud, chest open, sunrise behind the peaks, [COLD]
```

**Grind** (`cards/grind.png`)

```
climber in an orange jacket grinding up a long steep snow gully, head down, crampons biting, rope trailing behind, [COLD]
```

**Big Push** (`cards/big_push.png`)

```
climber in an orange jacket powering up a steep ice step with ice axes swinging, snow spraying, the summit glowing above, [COLD]
```

**Ride It Out** (`cards/ride_it_out.png`)

```
climber in an orange jacket topping out onto a sunlit ledge with a wide grin, arms spread, a warm golden wind lifting the dust, [WARM]
```

**Hanging On** (`cards/hanging_on.png`)

```
climber in an orange jacket dangling by the fingertips of one hand over a vast canyon, tense but smiling, frayed rope swinging, [WARM]
```

**Let Go** (`cards/let_go.png`)

```
climber in an orange jacket leaping off the wall mid-dyno into open air toward a distant hold, rope snaking behind, bold and reckless, [WARM]
```

## v0.3 batch 2 (27 December 2026)

Five cards and three pieces of gear from [BALANCE_V0_3.md](BALANCE_V0_3.md) step 20. Until they're painted, the cards borrow unused v0.2 paintings (`PitchCardView.ART`), Camp Stove and Torn Mitts borrow `warm_hands` and `down_mittens` (`PitchCardView.GEAR_ART`), and Worry Beads has a Blender stand-in (`blender_source/props/build_gear_icons.py`). A painting saved under the name below replaces the stand-in. Gear goes in `godot_project/assets/ui/gear/`.

**Plant Your Feet** (`cards/plant_your_feet.png`)

```
a climber in an orange jacket planting heavy leather boots squarely on a broad sandstone ledge under a big pack, settling the weight before the next step, steady and unhurried, [WARM]
```

**Tick Marks** (`cards/tick_marks.png`)

```
close-up of white chalk tick marks dabbed on a row of small holds up a sandstone face, a chalk brush hanging from a cord beside them, a path of marks leading upward, [WARM]
```

**Crescendo** (`cards/crescendo.png`)

```
a climber in an orange jacket mid-sequence on a steep crack, body in fluid motion, a trail of chalk puffs from each hold below showing the quick run of moves, rising energy, [WARM]
```

**Fixed Line** (`cards/fixed_line.png`)

```
a fixed rope running up a long sandstone ramp, clipped to old bolts every few metres, a climber in an orange jacket far up it pulling along the line, [WARM]
```

**Dig Deep** (`cards/dig_deep.png`)

```
close-up of a tired climber in an orange hood, eyes closed, breathing hard against the rock, gathering the last of their strength, [WARM]
```

**Camp Stove** (`gear/camp_stove.png`)

```
a small brass camping stove with a blue flame and a dented tin pot of tea steaming on it, set on a flat rock at dawn, [COLD]
```

**Torn Mitts** (`gear/torn_mitts.png`)

```
a pair of worn leather climbing mitts with the fingertips torn off, chalk-white fingers poking through, lying on cold granite, [COLD]
```

**Worry Beads** (`gear/worry_beads.png`)

```
a loop of polished wooden worry beads on a red cord with one large cream bead and a red tassel, hanging from a nail on an old inn's wooden wall, warm lamplight, [WARM]
```

## Hazards

**Midday Heat** (Draining, Act I: `hazards/midday_heat.png`)

```
blazing sun over a south-facing sandstone wall, heat shimmer rising from the rock, bleached sky, a lone water bottle on a ledge, oppressive heat, [WARM]
```

**Snagged Rope** (Rattling, Act I: `hazards/snagged_rope.png`)

```
climbing rope jammed tight in a narrow crack, frayed sheath, the rope yanking sideways across the sandstone face, sense of a sudden jolt, [WARM]
```

**Verglas** (Numbing, Act II: `hazards/verglas.png`)

```
rock slab coated in a thin glassy glaze of ice, cold light reflecting off it, frozen drips hanging from the edges, treacherous, [COLD]
```

**Spindrift** (Rattling, Act II: `hazards/spindrift.png`)

```
a stream of powder snow pouring down a steep ice gully like a waterfall, swirling white spray, [COLD]
```

**Altitude** (Draining, Act III: `hazards/altitude.png`)

```
narrow ridge high above the clouds, deep blue-black sky with faint stars at midday, thin wisps of frozen breath, dizzying altitude, [COLD]
```

**Rime Ice** (Numbing, Act III: `hazards/rime_ice.png`)

```
close-up of rock holds covered in feathery rime ice crystals grown sideways by the wind, frozen and brittle, [COLD]
```
