# Main climber: Forge prompts

The seven reference images requested for the 3D climber (written 22 Dec 2026). The delivered images live outside the repo in `C:\sd-forge\project_summit_art\Main character concept art`. The model built from them is `blender_source/characters/build_climber.py`.

Here's a set for Forge. They go in the order I'd need them, and each has a short note on why.

## How to use these

Reuse the same **character block** in every prompt so the climber stays consistent. Only the **view block** changes. Generate the front view first, pick the best one, then use it as a reference for the other views. Forge's IP-Adapter or img2img at about 0.4 to 0.5 denoise both work, and you can also use "Last Push" as the reference. Make them on a plain background with flat, even lighting and no dramatic sun. Shadows and painterly effects hide the shapes I need to model.

**Character block (paste into every prompt):**
```
a mountaineer rock climber, adult, athletic build, burnt red-orange technical jacket with a small chest pocket, olive green climbing trousers with knee patches, brown leather mountaineering boots, tan cream climbing helmet with a headlamp mounted on the front, tan webbing climbing harness with leg loops and metal carabiners, small olive backpack with a water bottle on the side and a teal shoulder strap, simple stylized game character design, clean readable silhouette
```

**Shared settings:** portrait 832×1216 for full-body shots and 1024×1024 for close-ups. Add a plain neutral grey background, even studio lighting, no motion blur and no scenery.

**Negative prompt (use everywhere):**
```
dramatic lighting, cast shadows, background scenery, mountains, clouds, text, watermark, extra limbs, extra fingers, cropped, cut off, motion blur, blurry, multiple people, fantasy armor, weapons, cape
```

## The prompts

**1. Front view, neutral pose (most important)**
*Why: this sets the proportions: height versus width, head size, and how long the arms and legs are. I build the body from this.*
```
[character block], full body front view, standing straight, arms hanging slightly away from the body in a relaxed A-pose, feet shoulder width apart, character turnaround reference, plain neutral grey background, flat even lighting
```

**2. Side view (left profile), same pose**
*Why: I can't get body depth, the lean of the pack, or the helmet shape from the front. It also fixes how far the jacket and pack stick out.*
```
[character block], full body side view, left profile, standing straight, arms hanging slightly away from the body in a relaxed A-pose, character turnaround reference, plain neutral grey background, flat even lighting
```

**3. Back view, same pose**
*Why: the game camera sees the climber from behind almost all the time, so this is the view that matters most in play. It shows the pack, straps, bottle and rope.*
```
[character block], full body back view, seen from behind, standing straight, arms hanging slightly away from the body in a relaxed A-pose, backpack clearly visible with straps and water bottle, character turnaround reference, plain neutral grey background, flat even lighting
```

**4. Helmet and headlamp close-up (front and three-quarter)**
*Why: this is the one part the job calls out. I need the housing shape, the lens, the strap, and where the lamp sits on the helmet. The glowing lens and the light come from here.*
```
close-up of a tan cream climbing helmet with a headlamp, front view, headlamp housing with a round lens and an elastic strap, head and shoulders only, red-orange jacket collar visible, simple stylized game design, plain neutral grey background, flat even lighting
```
Run it again with "three-quarter view" in place of "front view".

**5. Pack and harness detail**
*Why: these have the most small parts: straps, buckles, carabiners, bottle, hip pouch.*
```
[character block], torso and waist close-up, back three-quarter view, small olive backpack with water bottle and shoulder straps, tan climbing harness with metal carabiners, small brown hip pouch, plain neutral grey background, flat even lighting
```

**6. Climbing pose from behind (for animation)**
*Why: it shows how the body bends against the wall. I use it for the climb, reach and rest animations. "Last Push" is close, but I'd like it on a plain background.*
```
[character block], seen from behind, climbing a vertical rock wall, one arm reaching up and the other bent, one foot on a hold, plain neutral grey background, flat even lighting, full body
```

**7. Optional: hands and boots close-up**
*Why: only needed if you want gloves, laces or sole details. Otherwise I'll keep them simple.*
```
close-up of gloved climbing hands and brown leather mountaineering boots with laces and a thick sole, simple stylized game design, plain neutral grey background, flat even lighting
```

## What I'll do with them

- Images 1 to 3 give me the model's shape. I'll line them up in Blender as flat reference pictures and build the body over them.
- Images 4 and 5 give me the headlamp, the pack and the harness.
- Image 6 gives me the poses for the animations.
- Please keep the final colours consistent. I'll take the jacket, trousers, helmet and pack colours straight from the images, so tell me if any should differ from the "Last Push" look.

If Forge struggles to keep the character consistent across views, don't worry about perfect matches. As long as the silhouette, the jacket, the helmet with headlamp, and the pack with its straps are recognisable, I can build one consistent model from them.

Want me to save these as a file in `concept_art/characters/` so they live with the project?
