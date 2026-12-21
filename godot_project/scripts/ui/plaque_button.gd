class_name PlaqueButton
extends Control
## A carved plaque button with a keycap: used to confirm a choice.
## Not a flat rectangle: notched ribbon ends, a bevel and a hover glow.

signal pressed

var text: String = "CONFIRM":
	set(v):
		text = v
		_fit()
var key_text: String = "":
	set(v):
		key_text = v
		_fit()
var color: Color = UIStyle.BURNT:
	set(v):
		color = v
		queue_redraw()
var _hover: float = 0.0:
	set(v):
		_hover = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: create_tween().tween_property(self, "_hover", 1.0, 0.12))
	mouse_exited.connect(func() -> void: create_tween().tween_property(self, "_hover", 0.0, 0.12))
	_fit()


func _fit() -> void:
	var w := UIStyle.display_font(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 48
	if key_text != "":
		w += UIStyle.keycap_width(key_text) + 10
	custom_minimum_size = Vector2(w, 38)
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UIStyle.draw_ribbon(self, r.grow(1), UIStyle.INK, 12)
	UIStyle.draw_ribbon(self, r.grow(-2), color.lightened(0.12 * _hover), 11)
	UIStyle.draw_vgradient(self, Rect2(16, 4, size.x - 32, size.y * 0.4), Color(1, 1, 1, 0.14 + 0.08 * _hover), Color(1, 1, 1, 0))
	var f := UIStyle.display_font(800)
	draw_string(f, Vector2(24, 25), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.CREAM)
	if key_text != "":
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(size.x - kw - 22, 8), Vector2(kw, 21)), key_text)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
