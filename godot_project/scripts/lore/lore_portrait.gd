class_name LorePortrait
extends Control
## A round portrait with a name plate for someone Jeff meets (LoreText
## CHARACTERS): Prue at the trader, Dez, Hennie, Gerald and Kasia at their
## events, and June's juniper crest at her caches and ropes. Orange's
## painted portrait (assets/ui/portraits/<id>, ArtSlots) takes the place of
## the drawn one when it's there.

const ART_FOLDER := "portraits"
const SIZE := Vector2(104, 122)

var character: StringName = &"":
	set(v):
		character = v
		visible = character != &"" and LoreText.CHARACTERS.has(character)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE


func _draw() -> void:
	if not LoreText.CHARACTERS.has(character):
		return
	var info: Dictionary = LoreText.CHARACTERS[character]
	var r := minf(size.x, size.y - 22.0) * 0.5 - 4.0
	var c := Vector2(size.x * 0.5, r + 4.0)
	draw_circle(c + Vector2(0, 3), r + 4.0, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 3.0, UIStyle.GOLD)
	var tex := ArtSlots.texture(ART_FOLDER, [character])
	if tex != null:
		ArtSlots.draw_circle_texture(self, tex, c, r)
	else:
		_draw_figure(c, r, info)
	# Name plate.
	var plate := Rect2(Vector2(size.x * 0.5 - 44.0, c.y + r - 6.0), Vector2(88, 24))
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL, 6, UIStyle.GOLD, 2), plate)
	UIStyle.draw_text_centered(self, UIStyle.display_font(800), plate.get_center() + Vector2(0, 1), String(info.name), 13, UIStyle.CREAM, 0)


func _draw_figure(c: Vector2, r: float, info: Dictionary) -> void:
	draw_circle(c, r, Color("3a4d6e"))
	draw_circle(c + Vector2(0, r * 0.2), r * 0.92, Color("5b78a8"))
	if character == &"june":
		draw_circle(c, r, Color("efe2c4"))
		StoryArt.draw_juniper(self, c, r * 0.5, Color("4d6b45"))
		return
	var coat: Color = info.coat
	var skin: Color = info.skin
	if character == &"gerald":
		# A marmot, glaring.
		draw_circle(c + Vector2(0, r * 0.35), r * 0.6, coat)
		draw_circle(c + Vector2(0, -r * 0.15), r * 0.42, coat.lightened(0.1))
		draw_circle(c + Vector2(-r * 0.3, -r * 0.5), r * 0.12, coat.darkened(0.2))
		draw_circle(c + Vector2(r * 0.3, -r * 0.5), r * 0.12, coat.darkened(0.2))
		draw_line(c + Vector2(-r * 0.26, -r * 0.28), c + Vector2(-r * 0.08, -r * 0.2), Color.BLACK, 2.0)
		draw_line(c + Vector2(r * 0.26, -r * 0.28), c + Vector2(r * 0.08, -r * 0.2), Color.BLACK, 2.0)
		draw_circle(c + Vector2(0, -r * 0.02), r * 0.08, Color("2b1d14"))
		return
	# Shoulders and head.
	var body := PackedVector2Array()
	var a0 := asin(0.42)
	for i in 17:
		var t := lerpf(a0, PI - a0, i / 16.0)
		body.append(c + Vector2(cos(t), sin(t)) * (r - 1.0))
	for i in 17:
		var t := lerpf(PI, TAU, i / 16.0)
		body.append(c + Vector2(0, r * 0.62) + Vector2(cos(t) * r * 0.7, sin(t) * r * 0.32))
	draw_colored_polygon(body, coat)
	draw_circle(c + Vector2(0, -r * 0.1), r * 0.38, skin)
	if bool(info.get("hat", false)):
		draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.42), Vector2(r * 1.1, r * 0.12)), coat.darkened(0.35))
		draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.7), Vector2(r * 0.64, r * 0.3)), coat.darkened(0.35))
	if character == &"hennie":
		draw_circle(c + Vector2(0, r * 0.14), r * 0.22, Color("6b5a4a"))
	if character == &"kasia":
		draw_rect(Rect2(c + Vector2(-r * 0.36, -r * 0.48), Vector2(r * 0.72, r * 0.12)), Color("1d1d22"))
	if character == &"dez":
		draw_rect(Rect2(c + Vector2(-r * 0.4, -r * 0.36), Vector2(r * 0.8, r * 0.1)), Color("e8a02a"))
