# Painted look (shading pass, 22 Dec 2026)

Orange's ask: make the 3D world match the painted art from Stable Diffusion
Forge (the act backdrops, key art and loading screen in
`godot_project/assets/ui/screens`), so a climb looks like one of those
paintings come to life.

## What the paintings do that the 3D did not

| In the paintings | In the 3D before | Now |
|---|---|---|
| Big flat planes of light and shade with soft edges | Smooth light with lots of fine detail | The sun and fill light fall in three soft steps (lit, half-tone, shade) on rock, ground, bark, ice and snow |
| Shade has colour: plum in Act I, deep teal in Act II, slate blue in Act III | Shade was a darker, greyer version of the rock | The screen pass leans every shadow towards the act's shade colour and the light towards its light colour |
| Long brush strokes | Fine grain and speckle | Long strokes down the walls (and along slopes), fine grain toned down, colour laid down in a handful of patches |
| Distance in flat layers of haze (the mauve mesas, the teal cloud ranges) | Thin depth fog | Far things fade into the act's haze colour as flat layers; the sky is left alone |
| No bright green on the sandstone | Bright green moss on every ledge | Moss and grass take on some of the rock's ochre |
| Glacier ice in teal strokes with pale streaks | Plain blue plastic | Painted ice: vertical strokes, pale streaks, sky-lit rims, a cool glow in the shade and a hard painted highlight |
| Brushwork that merges small detail | Every pixel sharp | A brush-blending filter (Kuwahara) merges flat areas into dabs of paint and keeps edges sharp |

## Where it lives

| Part | File |
|---|---|
| Shared helpers: stepped light, strokes, colour patches | `assets/shaders/painted.gdshaderinc` |
| Rock, moss and snow cover | `assets/shaders/rock_surface.gdshader` (`paint_*`, `stroke_*` uniforms) |
| Ground and bark | `assets/shaders/ground_surface.gdshader`, `bark_surface.gdshader` |
| Ice and snow (new) | `assets/shaders/ice_surface.gdshader`, picked by `SurfaceFX` for `mat_ice*` and `mat_snow` |
| Screen pass: brush blending, shade and light colour, painted distance | `assets/shaders/painted_screen.gdshader`, put on the camera by `PaintedLook` |
| Colours per act | `ActMood.MOODS`: `paint_shadow`, `paint_light`, `paint_haze` and their amounts |
| Brush size per Graphics level | `GraphicsQuality` knob `paint_radius` |

The climbing view gets everything. The route map gets only the act's shade
and light colours, with no brush blending or haze, so its paths, flags and
labels stay crisp. Snow, mist, spindrift, the cloud sea and the HUD are drawn
after the screen pass and are not blurred by it.

## Graphics setting

| | Low | Medium | High |
|---|---|---|---|
| Stepped light, strokes, colour patches | on | on | on |
| Shade and light colours, painted distance | on | on | on |
| Brush blending | off | 5×5 | 7×7 |

The brush blending reads the same number of pixels at any window size (the
samples are spaced further apart on bigger screens), so 1080p and 1440p cost
the same as 720p: about 49 samples per pixel on High. On an RTX 4050 that
should be well under a millisecond, but it has not been measured on real
hardware: the previews were rendered on a CPU. If High feels slower than
before, Medium halves the cost and Low skips it.

## Comparing

- **F9** in a climb turns the painted look off and on again, so you can see the
  plain 3D view side by side.
- Start the game with `-- --plain-look` to begin with it off (the capture
  scripts use this for "before" pictures).

## Tuning

- Act III's rock is pulled towards the dark slate of its painting:
  `paint_rock`, `paint_rock_mix` (0.65) in `ActMood.MOODS`.
- Colours per act: `ActMood.MOODS` (`paint_shadow`, `paint_light`,
  `paint_haze`, `paint_shadow_amount`, `paint_light_amount`,
  `paint_haze_amount`, `paint_haze_start` / `_end` in metres, `paint_vivid`).
- How many steps of light: `paint_steps` (3) in the surface shaders.
- Stroke strength and length on rock: `stroke_strength` (0.16) and
  `stroke_length` (6) in `rock_surface.gdshader`.
- Colour patches: `paint_levels` (7); fewer gives a bolder poster look.
- Brush blending strength: `brush` (0.85) in `painted_screen.gdshader`.

## Screenshots

`documentation/previews/painted_look/`:

- `before/` and `after/`: the same views of a climb in each act (start, mid
  climb, close look at the rock) on main before this pass and with it.
- `levels/`: Act I at Low, Medium and High.
- `map/`: the route map in each act, plain and painted.
- `reference/`: the act paintings they were matched to, side by side.
