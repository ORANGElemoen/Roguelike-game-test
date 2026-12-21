class_name ContinueSeal
extends ChoiceTile
## "Continue": a carved stone medallion with an upward arrow. Proceeds
## without playing an active card. After the player acts it reads
## "Climb on"; while another option is selected it shows how to cancel.

const SIZE := Vector2(132, 176)

var label_text: String = "CONTINUE":
	set(v):
		label_text = v
		queue_redraw()
var sub_text: String = "without a card":
	set(v):
		sub_text = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE


func _draw() -> void:
	var c := Vector2(SIZE.x * 0.5, 64)
	var r := 50.0
	draw_circle(c + Vector2(0, 5), r + 6, Color(0, 0, 0, 0.45))
	draw_circle(c, r + 5, UIStyle.INK)
	# Notched rim.
	var rim := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var rr := r + (3.0 if i % 2 == 0 else 0.0)
		rim.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(rim, UIStyle.SANDSTONE.darkened(0.25))
	draw_circle(c, r - 4, UIStyle.CHARCOAL_3)
	draw_circle(c + Vector2(0, -3), r - 8, UIStyle.CHARCOAL_2.lightened(0.05))
	draw_texture_rect(UIStyle.grain(), Rect2(c - Vector2(r - 10, r - 10), Vector2(r - 10, r - 10) * 2), true, Color(1, 0.9, 0.8, 0.06))
	var glow := 0.0
	if selected:
		glow = _selection_pulse()
	elif _hovered:
		glow = 0.6
	if glow > 0.0:
		draw_arc(c, r + 8, 0, TAU, 48, Color(UIStyle.GOLD, 0.35 + 0.5 * glow), 3.0, true)
	HudIcon.paint(self, HudIcon.Kind.ARROW_UP, c, 52, UIStyle.SANDSTONE_LIGHT.lerp(UIStyle.GOLD, glow))
	if flash_amount > 0.0:
		draw_circle(c, r, Color(1, 0.95, 0.8, 0.35 * flash_amount))
	var f := UIStyle.display_font(800)
	UIStyle.draw_text_centered(self, f, Vector2(SIZE.x * 0.5, 130), label_text, 15, UIStyle.CREAM, 5)
	UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(SIZE.x * 0.5, 146), sub_text, 12, UIStyle.CREAM_DIM, 4)
	if key_text != "":
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(SIZE.x * 0.5 - kw * 0.5, SIZE.y - 22), Vector2(kw, 22)), key_text)
