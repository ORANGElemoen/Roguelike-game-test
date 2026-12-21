class_name MomentumDisplay
extends Control
## Momentum: an amber hexagonal gem with the value, a pulse and spark ring
## when it rises, and the previewed value while a choice is considered.

var value: int = 0
var preview: int = -1
var _tween: Tween
var shown: float = 0.0:
	set(v):
		shown = v
		queue_redraw()
var _pulse: float = 0.0:
	set(v):
		_pulse = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(150, 62)


func set_value(v: int, animate: bool = true) -> void:
	if animate and v > value:
		_pulse = 1.0
		create_tween().tween_property(self, "_pulse", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	value = v
	if _tween and _tween.is_valid():
		_tween.kill()
	if animate and is_inside_tree():
		_tween = create_tween()
		_tween.tween_property(self, "shown", float(v), 0.45).set_trans(Tween.TRANS_CUBIC)
	else:
		shown = v


func set_preview(v: int) -> void:
	preview = v
	queue_redraw()


## Screen position of the gem.
func anchor() -> Vector2:
	return global_position + Vector2(24, 31)


func _draw() -> void:
	var c := Vector2(24, 31)
	var r := 20.0 + _pulse * 4.0
	var hex := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		hex.append(c + Vector2(cos(a), sin(a)) * (r + 4))
		inner.append(c + Vector2(cos(a), sin(a)) * r)
	if _pulse > 0.0:
		draw_circle(c, r + 12 * _pulse, Color(UIStyle.MOMENTUM, 0.3 * _pulse))
	draw_colored_polygon(hex, UIStyle.INK)
	draw_polygon(inner, PackedColorArray([UIStyle.MOMENTUM_DEEP, UIStyle.MOMENTUM_DEEP, UIStyle.MOMENTUM.darkened(0.1), UIStyle.MOMENTUM, UIStyle.MOMENTUM, UIStyle.MOMENTUM_DEEP]))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), c + Vector2(0, -1), str(roundi(shown)), 18, UIStyle.CREAM, 5)
	draw_string(UIStyle.body_heavy(), c + Vector2(r + 10, -6), "MOMENTUM", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM)
	HudIcon.paint(self, HudIcon.Kind.MOMENTUM, c + Vector2(r + 18, 12), 14, UIStyle.MOMENTUM)
	if preview >= 0 and preview != value:
		draw_string(UIStyle.body_heavy(), c + Vector2(r + 28, 17), "→ %d" % preview, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.GOOD if preview > value else UIStyle.BAD)
