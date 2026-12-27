class_name UIStyle
extends RefCounted
## Shared look for the climbing UI: palette, fonts and drawing helpers.
##
## Direction (Orange's redesign brief, 21 Dec 2026): illustrated, stylised
## fantasy roguelike. Warm sandstone, burnt orange, earthy brown and
## parchment; deep charcoal panels for contrast; cream text with restrained
## orange highlights; blue for Stamina and cool resources.
##
## Fonts: Cinzel (display) and Alegreya Sans (body), both SIL Open Font
## License, in assets/ui/fonts with their licence files.

# ---- Palette ----------------------------------------------------------------

const CHARCOAL := Color("1d1a1c")
const CHARCOAL_2 := Color("2b2629")
const CHARCOAL_3 := Color("3a3235")
const EDGE := Color("54443a")
const EARTH := Color("5b3b27")
const EARTH_DEEP := Color("3a2518")
const SANDSTONE := Color("c98a55")
const SANDSTONE_LIGHT := Color("e3b27c")
const BURNT := Color("d8692c")
const BURNT_DEEP := Color("9e4119")
const PARCHMENT := Color("efdfba")
const PARCHMENT_DARK := Color("d5bb8a")
const CREAM := Color("f6ead2")
const CREAM_DIM := Color("cbb99b")
const INK := Color("2e1f15")
const INK_SOFT := Color("5e4636")
## An upgraded card's name, on card paper and on dark panels. Blue against
## brown ink stays apart in every common kind of color blindness, and the
## "+" says it too.
const UPGRADE_INK := Color("0b5288")
const UPGRADE_LIGHT := Color("7cc4ff")

const GRIP := Color("e0803a")
const GRIP_DEEP := Color("8f3c1b")
const STAMINA := Color("58ade0")
const STAMINA_DEEP := Color("1f5a87")
const MOMENTUM := Color("f2b542")
const MOMENTUM_DEEP := Color("a5671a")
const GOOD := Color("9acb6c")
const BAD := Color("e85d43")
const GOLD := Color("ecc66e")
const COOL := Color("a9d4f0")

## Each card's colour identity (frame band, art tint, ticker stripe).
const CARD_ACCENTS := {
	&"calculated_risk": Color("5b8fb0"),
	&"adrenaline_rush": Color("d6493a"),
	&"last_push": Color("e9a93b"),
	&"dynamic_climber": Color("d8692c"),
	&"flow_state": Color("6f7fd0"),
	&"summiteers_watch": Color("b8954a"),
	&"precision_footwork": Color("6aa06a"),
	&"safer_route": Color("7e9a5a"),
}


## Rarity colours: common cream, uncommon cool blue, rare gold.
static func rarity_color(rarity: int) -> Color:
	match rarity:
		1:
			return COOL
		2:
			return GOLD
	return CREAM_DIM


static func card_accent(id: StringName) -> Color:
	if CARD_ACCENTS.has(id):
		return CARD_ACCENTS[id]
	# Newer cards take the accent from their art palette.
	if CardArt.SCENES.has(id):
		return CardArt.SCENES[id][2]
	return SANDSTONE


# ---- Fonts --------------------------------------------------------------------

static var _display: Dictionary = {}
static var _body: Font
static var _body_bold: Font
static var _body_heavy: Font
static var _hand: Font


## Cinzel at a given weight (400-900).
static func display_font(weight: int = 700) -> Font:
	if not _display.has(weight):
		var base: FontFile = load("res://assets/ui/fonts/Cinzel-Variable.ttf")
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_display[weight] = v
	return _display[weight]


static func body_font() -> Font:
	if _body == null:
		_body = load("res://assets/ui/fonts/AlegreyaSans-Regular.ttf")
	return _body


static func body_bold() -> Font:
	if _body_bold == null:
		_body_bold = load("res://assets/ui/fonts/AlegreyaSans-Bold.ttf")
	return _body_bold


static func body_heavy() -> Font:
	if _body_heavy == null:
		_body_heavy = load("res://assets/ui/fonts/AlegreyaSans-ExtraBold.ttf")
	return _body_heavy


## June's handwriting on her register pages: Caveat (SIL Open Font
## License, assets/ui/fonts/OFL-Caveat.txt) at a medium weight.
static func hand_font() -> Font:
	if _hand == null:
		var base: FontFile = load("res://assets/ui/fonts/Caveat-Variable.ttf")
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
		_hand = v
	return _hand


## A Label with the given font, size and colour. With [param wrap_width],
## the label wraps at that width (set before the text, so it never grows
## to one long line).
## The Text size setting's factor for small text (hints, tooltips, story).
static func text_scale() -> float:
	return GameSettings.text_scale()


## Font size for the hint lines along the bottom of a screen (13 at Normal).
static func hint_size() -> int:
	return roundi(13.0 * text_scale())


static func label(parent: Node, text: String, size: int, color: Color, font: Font = null, outline: int = 0, wrap_width: float = 0.0) -> Label:
	var l := Label.new()
	if wrap_width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_width, 0)
		l.size = Vector2(wrap_width, 0)
	l.text = text
	l.add_theme_font_override("font", font if font != null else body_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.95))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(l)
	return l


## Height of [param text] wrapped at [param width].
static func text_height(text: String, font: Font, size: int, width: float, line_spacing: float = 0.0) -> float:
	if text == "":
		return 0.0
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
	return h


# ---- Textures ------------------------------------------------------------------

static var _grain: ImageTexture


## A small tileable grain texture laid over panels for a painted feel.
static func grain() -> ImageTexture:
	if _grain == null:
		var size := 96
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7341
		for y in size:
			for x in size:
				var v := rng.randf()
				# Soft fibres: a little horizontal streaking.
				var streak := 0.5 + 0.5 * sin(float(y) * 0.9 + sin(float(x) * 0.13) * 2.0)
				var a := clampf((v * 0.7 + streak * 0.3) - 0.35, 0.0, 1.0)
				var c := 1.0 if v > 0.5 else 0.0
				img.set_pixel(x, y, Color(c, c, c, a))
		_grain = ImageTexture.create_from_image(img)
	return _grain


# ---- Drawing helpers (call from a CanvasItem's _draw) ----------------------------

static var _box_cache: Dictionary = {}


static func box(fill: Color, radius: int = 8, border: Color = Color.TRANSPARENT, border_width: int = 0, shadow: int = 0) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d|%d" % [fill.to_html(), radius, border.to_html(), border_width, shadow]
	if not _box_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(radius)
		sb.corner_detail = 6
		sb.anti_aliasing = true
		if border_width > 0:
			sb.border_color = border
			sb.set_border_width_all(border_width)
		if shadow > 0:
			sb.shadow_color = Color(0, 0, 0, 0.45)
			sb.shadow_size = shadow
			sb.shadow_offset = Vector2(0, shadow * 0.4)
		_box_cache[key] = sb
	return _box_cache[key]


## A deep charcoal panel: soft shadow, bevelled edge, grain and corner rivets.
static func draw_panel(ci: CanvasItem, rect: Rect2, radius: int = 10, fill: Color = CHARCOAL, rivets: bool = true) -> void:
	ci.draw_style_box(box(fill.darkened(0.35), radius + 2, Color.TRANSPARENT, 0, 10), rect.grow(2))
	ci.draw_style_box(box(fill, radius, EDGE, 2), rect)
	# Top highlight and lower inner shade for a carved look.
	var inner := rect.grow(-4)
	ci.draw_line(inner.position + Vector2(radius * 0.5, 0), Vector2(inner.end.x - radius * 0.5, inner.position.y), Color(1, 0.9, 0.75, 0.08), 1.0)
	ci.draw_texture_rect(grain(), inner, true, Color(1, 0.92, 0.8, 0.05))
	if rivets:
		for p in [rect.position + Vector2(7, 7), Vector2(rect.end.x - 7, rect.position.y + 7), Vector2(rect.position.x + 7, rect.end.y - 7), rect.end - Vector2(7, 7)]:
			draw_diamond(ci, p, 2.6, BURNT_DEEP.lightened(0.15))


## A parchment surface (cards, plaques). With Forge's parchment texture in
## assets/ui/textures (SurfaceTextures) the paper is laid thinly over the
## cream, in place of the code-drawn grain; without it the look is unchanged.
static func draw_parchment(ci: CanvasItem, rect: Rect2, radius: int = 6, tint: Color = PARCHMENT) -> void:
	ci.draw_style_box(box(tint, radius), rect)
	var paper := SurfaceTextures.parchment()
	if paper != null:
		# Keep a caller's own tint: shade the paper by how far the tint is from cream.
		var k := Color(clampf(tint.r / PARCHMENT.r, 0.0, 1.0), clampf(tint.g / PARCHMENT.g, 0.0, 1.0), clampf(tint.b / PARCHMENT.b, 0.0, 1.0), SurfaceTextures.PARCHMENT_STRENGTH * tint.a)
		draw_rounded_texture(ci, paper, rect.grow(-1), maxf(radius - 1, 0), k, SurfaceTextures.PARCHMENT_PIXEL)
	var top := Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45))
	ci.draw_style_box(box(Color(1, 1, 1, 0.10), radius), top.grow(-1))
	if paper == null:
		ci.draw_texture_rect(grain(), rect.grow(-2), true, Color(0.45, 0.3, 0.15, 0.10))


## Draws [param tex] over [param rect] with rounded corners, one texture pixel
## to [param pixel] screen pixels from the rect's top left (shrunk to fit
## when the rect is bigger than the texture, so it never needs to repeat).
static func draw_rounded_texture(ci: CanvasItem, tex: Texture2D, rect: Rect2, radius: float, modulate: Color = Color.WHITE, pixel: float = 1.0) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var span := ts * pixel
	var fit := maxf(1.0, maxf(rect.size.x / span.x, rect.size.y / span.y))
	span *= fit
	var pts := rounded_rect_points(rect, radius)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - rect.position) / span)
	ci.draw_colored_polygon(pts, modulate, uvs, tex)


## The outline of a rounded rectangle, clockwise from the top left.
static func rounded_rect_points(rect: Rect2, radius: float, steps: int = 5) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	if r < 0.5:
		return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var centres := [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for c in 4:
		var a0 := PI + c * PI * 0.5
		for i in steps + 1:
			var a := a0 + PI * 0.5 * float(i) / steps
			pts.append(centres[c] + Vector2(cos(a), sin(a)) * r)
	return pts


static func draw_diamond(ci: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return
	ci.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)]), color)


## A faceted gem (cost and Momentum sockets).
static func draw_gem(ci: CanvasItem, center: Vector2, r: float, color: Color, deep: Color) -> void:
	ci.draw_circle(center + Vector2(0, 1.5), r + 2.5, Color(0, 0, 0, 0.45))
	ci.draw_circle(center, r + 2.0, INK)
	ci.draw_circle(center, r, deep)
	ci.draw_circle(center + Vector2(-r * 0.12, -r * 0.12), r * 0.82, color)
	ci.draw_arc(center, r * 0.6, PI * 1.05, PI * 1.6, 10, Color(1, 1, 1, 0.45), r * 0.18, true)


## A horizontal gradient-free ribbon with notched ends.
static func draw_ribbon(ci: CanvasItem, rect: Rect2, color: Color, notch: float = 8.0) -> void:
	var y0 := rect.position.y
	var y1 := rect.end.y
	var ym := (y0 + y1) * 0.5
	var x0 := rect.position.x
	var x1 := rect.end.x
	var shadow := PackedVector2Array([Vector2(x0, y0 + 3), Vector2(x1, y0 + 3), Vector2(x1 - notch, ym + 3), Vector2(x1, y1 + 3), Vector2(x0, y1 + 3), Vector2(x0 + notch, ym + 3)])
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1 - notch, ym), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0 + notch, ym)])
	ci.draw_colored_polygon(pts, color)
	ci.draw_line(Vector2(x0 + 2, y0 + 1.5), Vector2(x1 - 2, y0 + 1.5), Color(1, 1, 1, 0.18), 1.0)


## Vertical gradient rectangle.
static func draw_vgradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	ci.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


## A small keycap ("Q", "Enter").
static func draw_keycap(ci: CanvasItem, rect: Rect2, text: String, size: int = 13) -> void:
	ci.draw_style_box(box(INK, 4), Rect2(rect.position + Vector2(0, 2), rect.size))
	ci.draw_style_box(box(CREAM_DIM, 4), rect)
	ci.draw_style_box(box(CREAM, 3), Rect2(rect.position + Vector2(2, 1), rect.size - Vector2(4, 4)))
	var f := body_heavy()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var baseline := rect.position.y + rect.size.y * 0.5 + size * 0.33
	ci.draw_string(f, Vector2(rect.position.x + (rect.size.x - w) * 0.5, baseline - 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)


## Width of a keycap for [param text].
static func keycap_width(text: String, size: int = 13) -> float:
	return maxf(22.0, body_heavy().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0)


## Text centred on a point (baseline adjusted).
static func draw_text_centered(ci: CanvasItem, font: Font, center: Vector2, text: String, size: int, color: Color, outline: int = 0, outline_color: Color = Color(0.08, 0.05, 0.04)) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(center.x - w * 0.5, center.y + size * 0.35)
	if outline > 0:
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, outline_color)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## "1,234"
## A multiplier as players read it: 1.2, 1.44, 2 (no trailing zeros).
static func mult_text(value: float) -> String:
	var v := snappedf(value, 0.01)
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	var t := "%.2f" % v
	return t.trim_suffix("0") if t.ends_with("0") else t


static func thousands(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if value < 0 else "") + s + out


## "+5", "-12", "0"
static func signed(value: int) -> String:
	return ("+%d" % value) if value > 0 else str(value)
