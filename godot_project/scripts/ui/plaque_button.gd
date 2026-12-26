class_name PlaqueButton
extends Control
## A carved plaque button with a keycap: used to confirm a choice.
## Not a flat rectangle: notched ribbon ends on a dark lip, a hover that
## leans in with a shine, and a press that pushes the face down and springs
## back (the shared look, FeelButton.paint_plaque, 26 Dec 2026).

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
var _shine: float = 0.0:
	set(v):
		_shine = v
		queue_redraw()
var _down: float = 0.0:
	set(v):
		_down = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		create_tween().tween_property(self, "_hover", 1.0, 0.12)
		_shine = 0.0
		create_tween().tween_property(self, "_shine", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	mouse_exited.connect(func() -> void: create_tween().tween_property(self, "_hover", 0.0, 0.12))
	UIFeel.attach(self)
	_fit()


func _fit() -> void:
	var w := UIStyle.display_font(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 48
	if key_text != "":
		w += UIStyle.keycap_width(key_text) + 10
	custom_minimum_size = Vector2(w, 40)
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	var face := FeelButton.paint_plaque(self, size, color, _hover, _shine, _down, false)
	var f := UIStyle.display_font(800)
	draw_string(f, Vector2(24, face.get_center().y + 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.CREAM)
	if key_text != "":
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(size.x - kw - 20, face.get_center().y - 11), Vector2(kw, 21)), key_text)


## The press's motion: the face pushes down and the plaque squashes and
## springs back. Keys that act like this button can call it too.
func show_press() -> void:
	UIFeel.press(self)
	_down = 1.0
	if is_inside_tree():
		create_tween().tween_property(self, "_down", 0.0, 0.16).set_delay(0.06)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		show_press()
		pressed.emit()
		accept_event()
