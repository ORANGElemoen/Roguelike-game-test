# Summit Tally style guide (draft for approval, 24 Dec 2026)

One rule above all: every picture should look as if one painter made the whole game. This guide writes down the look the game already has (Orange's Forge paintings, the painted 3D shaders, the parchment UI) so new art matches it.

## 1. The look in one line
A painted field journal on a cold mountain: painterly, textured brushwork, bold readable silhouettes, warm light against cold rock, never photo-real.

## 2. Palette
| Use | Colours |
|---|---|
| UI (fixed, from UIStyle) | charcoal #1d1a1c, sandstone #c98a55, burnt orange #d8692c, parchment #efdfba, cream #f6ead2, ink #2e1f15 |
| Game values | Grip orange #e0803a, Stamina blue #58ade0, Brace cool blue #a9d4f0, gold for metres #ecc66e, danger red #e85d43 |
| Act I, Lower Slopes | sandstone, terracotta, rust; shade in muted plum; warm golden-hour light |
| Act II, The Glacier | teal ice, slate rock, pale cyan streaks; shade in deep teal; low cold sun |
| Act III, Summit Ridge | dark slate, snow white, storm grey; shade in slate blue; thin hard light |
| Warm places (inn, Prue, camps) | amber lamplight, wood browns, soft cream |
| Builds (card accents) | Iron Grip orange, The Hum gold, Long Haul blue, On the Edge red, any build green |

## 3. Light and shape
- One key light from the top left, warm in Act I, colder higher up. Shade is coloured (plum, teal, slate), never grey.
- Three steps of light on surfaces: lit, half-tone, shade. Soft edges inside shapes, crisp silhouettes outside.
- Big simple shapes first; detail only where the eye should land.

## 4. Jeff (the reference is concept_art/characters/jeff_turnaround.png)
Mid-thirties, short dark beard, teal vented helmet with a headlamp, rust-orange jacket, brown cargo trousers, gaiters, tan gloves, canvas pack, brass watch, Kevin the chalk bag at his hip. Proportions: slightly stylised, about 7 heads tall, hands a little large so grips read. Always use the turnaround as an image reference (img2img or reference control), never text alone.

## 5. Cards
- Landscape picture, 3:2 (generate 1216x832, shown at about 140x84 on the card face).
- One action, one subject, centred: a hand on a hold, a foot on a smear, a carabiner clipping. Hold type visible (crimp edge, jug, ice).
- Background simple and darker than the subject. No text, no border, no frame: the game draws the frame.
- Build colour appears as an accent in the light or the gear, not as a tint over everything.

## 6. Gear
- One object, three-quarter view from slightly above, centred, on a plain parchment-toned background with a soft contact shadow.
- Same light (top left) and same angle for every item, so the rack reads as one set.
- Made in Blender as a render first (exact shape and angle every time), then painted over in Forge at low denoise if it needs the painted look.
- Shown at 104x84 on the rack: silhouette must read at that size.

## 7. Environments and the climb
- Each pitch has three bands, and each band must be recognisable at a glance: jug ledges (warm brown, big flat holds), crimpy slab (grey, fine horizontal edges), ice corner (teal-white, vertical streaks).
- Readability beats beauty: no detail may hide Jeff, a hold or a number.

## 8. Events, cruxes, story
- Event pictures: wide 16:11, a moment from Jeff's point of view or a small figure in a big place.
- Crux pictures: the obstacle itself as the subject (the serac, the chimney), dramatic but readable.

## 9. UI materials
Parchment panels with charcoal frames and brass rivets; keycaps for keys; tally marks as the game's motif; Cinzel-like display font for titles, a clear humanist sans for rules text. Never colour alone for meaning: pair it with an icon or a word.

## 10. Never
Text or letters in pictures, watermarks, borders, photo-realism, glossy 3D-render plastic, anime faces, neon colours, busy backgrounds behind a subject, a different Jeff.

## 11. Approval steps
1. Make the six samples in forge_style_samples.json (4 takes each).
2. Put them side by side with three existing card paintings on one contact sheet.
3. Orange picks one take per sample or says what to change.
4. Only then make any batch.

## Sample review (Orange, 2026-12-25: "Keep 3, redo 4")

- Kept: S2 pitch bands take 2 (the climb wall's look), S5 serac event take 3 (event pictures), S6 parchment panel take 2 (panels), A1 climbing base loop (final/a1_climb_base_loop.wav).
- Redo: S1 Jeff (cap and standing pose; needs the teal helmet and a climbing pose), S3 Body Weight card (stray jars and chains), S4 Old Cams icon (copied the plastic-looking block-out), A2 storm layer (no pulse at 96 BPM, so it can't sit on the base loop).
- Jobs: documentation/v03_asset_jobs/redo_after_review.json. No batch until the redos are approved.
- Kept (Orange, 2026-12-25: "Sounds good, keep it"): A2 storm layer v2, final/a2_storm_layer_v2_loop.wav. A pulse-free Stable Audio texture with synthesized tom and taiko hits on the A1 beat grid, because none of the four redo takes measured 95-97 BPM. Checked in the cloud: 30.0 s, strongest pulse at about 96 BPM.
- Kept (Orange left it to Claude, 2026-12-25): S3 Body Weight redo take 3, a climber hanging straight-armed from one hold under an overhang. Sets the look for card pictures.
- Picked (Forge's third round, Orange said carry on, 2026-12-25): S1 Jeff s1_jeff_reach_redo3_take7, teal helmet, beard, one arm reaching high on sandstone. Takes 4 and 5 are backups. Note for later Jeff art: in take 7 his jacket came out teal; the reference jacket is rust-orange, so keep 'rust-orange jacket' in every Jeff prompt.
- S4 Old Cams: 28 text-only tries failed (shields, a controller, a camera). New plan: a proper cam built in Blender (blender_source/equipment/build_gear_old_cams_v2.py, render s4_gear_old_cams_blender_v2.png) painted over at low denoise, job documentation/v03_asset_jobs/forge_old_cams_paintover.json. Stand-in until then: s4_gear_old_cams_redo4_take1.
