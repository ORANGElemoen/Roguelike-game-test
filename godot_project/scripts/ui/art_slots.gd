class_name ArtSlots
extends RefCounted
## Painted pictures dropped in by name. A picture saved under
## godot_project/assets/ui/<folder>/<name>.webp (or .png, .jpg) takes the
## place of the code-drawn placeholder the next time the game starts; with
## no file the placeholder stays. Same idea as the audio placeholders.
##
## Slots (prompts and sizes in documentation/ART_PROMPTS.md):
##   events/<event id or picture>   map event pictures (EventArt)
##   kits/<kit id>                  starting kit emblems (Choose your climb)
##   cards/<card id>                card pictures (CardArt; NEW_CARD_ART_PROMPTS.md)
##   hazards/<hazard name>          hazard pictures, e.g. hazards/snagged_rope (HazardPanel)
##   story/<picture>                story panels and June's page pictures (StoryScene)
##   portraits/<character>          prue, dez, hennie, gerald, kasia, june (LorePortrait)
##
## Imported files load as usual; a file Godot hasn't imported yet (just
## copied in, editor not reopened) is read straight from disk.

const ROOT := "res://assets/ui/"
const EXTENSIONS := ["webp", "png", "jpg", "jpeg"]

## Where to look (tests point it elsewhere).
static var root: String = ROOT
## path → Texture2D, or null when nothing is there.
static var _cache: Dictionary = {}


## The first picture found for [param names] in [param folder] (in order),
## or null when none is there.
static func texture(folder: String, names: Array) -> Texture2D:
	for n in names:
		if String(n) == "":
			continue
		var base := root.path_join(folder).path_join(String(n))
		if _cache.has(base):
			if _cache[base] != null:
				return _cache[base]
			continue
		var tex := _load(base)
		_cache[base] = tex
		if tex != null:
			return tex
	return null


## Forgets what was looked up (after adding files while the game runs).
static func clear_cache() -> void:
	_cache.clear()


static func _load(base: String) -> Texture2D:
	for ext in EXTENSIONS:
		var path := "%s.%s" % [base, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is Texture2D:
				return res
		elif FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null


## Draws [param tex] to fill [param rect], cropping the overflow (like a
## TextureRect's "keep aspect covered").
static func draw_cover(ci: CanvasItem, tex: Texture2D, rect: Rect2, modulate: Color = Color.WHITE) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var src_size := rect.size / k
	var src := Rect2((ts - src_size) * 0.5, src_size)
	ci.draw_texture_rect_region(tex, rect, src, modulate)


## Draws [param tex] cropped to a circle of [param radius] at [param center].
static func draw_circle_texture(ci: CanvasItem, tex: Texture2D, center: Vector2, radius: float, modulate: Color = Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var ts := tex.get_size()
	# Centre square of the picture, in UV terms.
	var side := minf(ts.x, ts.y)
	var u0 := Vector2((ts.x - side) * 0.5 / ts.x, (ts.y - side) * 0.5 / ts.y)
	var us := Vector2(side / ts.x, side / ts.y)
	for i in 48:
		var a := i * TAU / 48.0
		var d := Vector2(cos(a), sin(a))
		pts.append(center + d * radius)
		uvs.append(u0 + (d * 0.5 + Vector2(0.5, 0.5)) * us)
	ci.draw_colored_polygon(pts, modulate, uvs, tex)
