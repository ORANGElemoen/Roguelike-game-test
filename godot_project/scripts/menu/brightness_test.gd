class_name BrightnessTest
extends Control
## The brightness check: three mountain marks on black at very dark
## shades. With the right brightness the middle one is just visible, the
## left one isn't, and the right one is clear. It sits under the brightness
## layer like everything else, so it changes as the slider moves.

const SHADES := [0.008, 0.03, 0.09]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIStyle.box(UIStyle.INK, 8), r.grow(3))
	draw_style_box(UIStyle.box(Color.BLACK, 6), r)
	var cw := size.x / 3.0
	for i in 3:
		var c := Vector2(cw * (i + 0.5), size.y * 0.55)
		var s: float = SHADES[i]
		var col := Color(s, s * 0.95, s * 0.9)
		var k := size.y * 0.34
		draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 1.1, k * 0.7), c + Vector2(-k * 0.15, -k * 0.75), c + Vector2(k * 0.25, -k * 0.2), c + Vector2(k * 0.5, -k * 0.5), c + Vector2(k * 1.1, k * 0.7)]), col)
