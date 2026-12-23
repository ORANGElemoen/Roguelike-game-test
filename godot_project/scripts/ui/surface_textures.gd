class_name SurfaceTextures
extends RefCounted
## Painted surface textures from Forge (TEX1 to TEX3 in
## concept_art/cards/forge_prompts/extras_index.txt), dropped in by name:
##
##   assets/ui/textures/parchment   card faces, the Progress map's notes (UIStyle.draw_parchment)
##   assets/ui/textures/rock        the cliff walls, ledges and boulders (rock_surface.gdshader)
##   assets/ui/textures/ice         icicles, seeps, ice blades, cornice ice (ice_surface.gdshader)
##
## (.webp, .png or .jpg, seamless, about 1024 x 1024.) With no file the
## code-drawn look stays exactly as it was.
##
## Rock and ice are used as light and dark only, never as colour: each act
## recolours its rock (Act III's slate, Act II's teal ice), so a sandstone
## photo's orange would fight Act III. The texture's brightness is divided
## by its own average, so it adds detail without making the wall darker or
## lighter. Parchment keeps its colour, laid thinly over the card's cream so
## the ink stays easy to read.

const FOLDER := "textures"

## How strongly each texture shows (0 = not at all). Tuned against the
## Forge files with before / after screenshots (documentation/previews/forge_textures).
const ROCK_STRENGTH := 0.55
const ICE_STRENGTH := 0.45
const PARCHMENT_STRENGTH := 0.42
## Rock and ice: how many times the texture repeats per pattern unit of the
## shader (rock: one unit is about 3 m of wall; ice: about 1.8 m).
const ROCK_SCALE := 0.5
const ICE_SCALE := 0.5
## Parchment: screen pixels per texture pixel (2 = the paper's grain at half size).
const PARCHMENT_PIXEL := 1.0

## name -> Texture2D with mipmaps, or null.
static var _cache: Dictionary = {}
## name -> average brightness (0..1).
static var _mean: Dictionary = {}


static func rock() -> Texture2D:
	return _texture(&"rock")


static func ice() -> Texture2D:
	return _texture(&"ice")


static func parchment() -> Texture2D:
	return _texture(&"parchment")


## Average brightness of [param name]'s texture (0.5 when there is none).
static func mean_brightness(name: StringName) -> float:
	_texture(name)
	return float(_mean.get(name, 0.5))


## Forgets what was looked up (tests, or files added while running).
static func clear_cache() -> void:
	_cache.clear()
	_mean.clear()


## Sets [param sm]'s detail uniforms from [param name]'s texture, or turns
## the detail off when there is none.
static func apply_detail(sm: ShaderMaterial, name: StringName, strength: float, scale: float) -> void:
	var tex := _texture(name)
	if tex == null:
		sm.set_shader_parameter("detail_strength", 0.0)
		return
	sm.set_shader_parameter("detail_tex", tex)
	sm.set_shader_parameter("detail_mean", _mean[name])
	sm.set_shader_parameter("detail_strength", strength)
	sm.set_shader_parameter("detail_scale", scale)


static func _texture(name: StringName) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var tex := ArtSlots.texture(FOLDER, [name])
	var img: Image = null
	if tex != null:
		img = tex.get_image()
		if img != null and img.is_compressed():
			img = img.duplicate()
			if img.decompress() != OK:
				img = null
	if tex != null and img != null and not img.is_empty():
		# A file copied in but not yet imported loads without mipmaps:
		# make them, so the tiled texture doesn't shimmer in the distance.
		if not img.has_mipmaps() and tex is ImageTexture:
			img = img.duplicate()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
		_mean[name] = _average(img)
	elif tex != null:
		_mean[name] = 0.5
	_cache[name] = tex
	return tex


static func _average(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var total := 0.0
	var n := 0
	for gy in 32:
		for gx in 32:
			var c := img.get_pixel(int((gx + 0.5) * w / 32.0), int((gy + 0.5) * h / 32.0))
			total += c.get_luminance()
			n += 1
	return clampf(total / maxf(n, 1), 0.05, 1.0)
