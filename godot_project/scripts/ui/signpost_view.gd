class_name SignpostView
extends ChoiceTile
## The safer route: a route choice, not a card, so it looks like a wooden
## trail signpost instead of a card frame.

const SIZE := Vector2(156, 232)

var _art: CardArt
var _body: Label


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE


func _ready() -> void:
	super._ready()
	_art = CardArt.new()
	_art.art_id = &"safer_route"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.clip_contents = true
	_art.position = Vector2(20, 56)
	_art.size = Vector2(SIZE.x - 50, 58)
	add_child(_art)
	_body = UIStyle.label(self, "Avoid hazard damage. Half points, no Momentum, combo kept.", 13, UIStyle.CREAM, UIStyle.body_bold(), 0, SIZE.x - 42)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.position = Vector2(16, 120)
	_body.size = Vector2(SIZE.x - 42, 60)
	_body.add_theme_constant_override("line_spacing", -2)


func _draw() -> void:
	var wood := Color("7a5236")
	var wood_dark := Color("4a2e1c")
	# Post.
	var post := Rect2(SIZE.x * 0.5 - 9, 150, 18, SIZE.y - 150)
	draw_rect(post.grow(2), UIStyle.INK)
	UIStyle.draw_vgradient(self, post, wood.darkened(0.1), wood_dark)
	# Board: an arrow-shaped plank pointing up the route.
	var tip := SIZE.x - 4
	var board := PackedVector2Array([Vector2(6, 8), Vector2(tip - 22, 8), Vector2(tip, 96), Vector2(tip - 22, 186), Vector2(6, 186)])
	var shadow := PackedVector2Array()
	for p in board:
		shadow.append(p + Vector2(0, 5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	var rim := PackedVector2Array()
	for p in board:
		rim.append(p)
	draw_colored_polygon(rim, UIStyle.INK)
	var inner := PackedVector2Array([Vector2(9, 11), Vector2(tip - 24, 11), Vector2(tip - 4, 96), Vector2(tip - 24, 183), Vector2(9, 183)])
	draw_polygon(inner, PackedColorArray([wood.lightened(0.15), wood.lightened(0.1), wood, wood_dark, wood_dark]))
	# Wood grain lines.
	for i in 7:
		var y := 22.0 + i * 24.0
		draw_line(Vector2(12, y), Vector2(tip - 30, y + sin(i * 1.7) * 3.0), Color(0, 0, 0, 0.12), 1.0, true)
	draw_texture_rect(UIStyle.grain(), Rect2(10, 12, tip - 36, 170), true, Color(0, 0, 0, 0.12))
	# Nails.
	for p in [Vector2(16, 20), Vector2(16, 174), Vector2(tip - 34, 20), Vector2(tip - 34, 174)]:
		draw_circle(p, 2.5, Color("2a1a10"))
		draw_circle(p + Vector2(-0.6, -0.6), 1.0, Color(1, 1, 1, 0.3))
	# Title.
	var f := UIStyle.display_font(800)
	draw_string(f, Vector2(18, 34), "SAFER ROUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM)
	draw_string(UIStyle.body_heavy(), Vector2(18, 50), "ROUTE CHOICE · FREE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(UIStyle.CREAM, 0.7))
	var ar := Rect2(_art.position, _art.size) if _art else Rect2()
	draw_style_box(UIStyle.box(UIStyle.INK, 4), ar.grow(2))
	# Key.
	if key_text != "":
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(SIZE.x * 0.5 - kw * 0.5, SIZE.y - 32), Vector2(kw, 22)), key_text)
	if selected:
		var pulse := _selection_pulse()
		var outline := PackedVector2Array([Vector2(2, 4), Vector2(tip - 20, 4), Vector2(tip + 4, 96), Vector2(tip - 20, 190), Vector2(2, 190), Vector2(2, 4)])
		draw_polyline(outline, Color(UIStyle.GOLD, 0.5 + 0.5 * pulse), 4.0, true)
	elif _hovered:
		var outline := PackedVector2Array([Vector2(3, 5), Vector2(tip - 21, 5), Vector2(tip + 2, 96), Vector2(tip - 21, 189), Vector2(3, 189), Vector2(3, 5)])
		draw_polyline(outline, Color(UIStyle.CREAM, 0.6), 2.0, true)
	if _body:
		_body.visible = playable or reason == ""
	if not playable and reason != "":
		var rr := Rect2(4, 128, tip - 12, 34)
		UIStyle.draw_ribbon(self, rr, Color(UIStyle.BAD.darkened(0.45), 0.96), 7.0)
		draw_string(UIStyle.body_heavy(), Vector2(12, 150), reason, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x - 16, 12, UIStyle.CREAM)
	if flash_amount > 0.0:
		draw_colored_polygon(inner, Color(1, 0.95, 0.8, 0.35 * flash_amount))
