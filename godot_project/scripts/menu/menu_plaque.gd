class_name MenuPlaque
extends Control
## A wide carved plaque for the main menu and pause menu: notched ribbon,
## bevel, hover glow, an optional second line and a disabled state.

signal pressed

var text: String = "":
	set(v):
		text = v
		queue_redraw()
var subtitle: String = "":
	set(v):
		subtitle = v
		queue_redraw()
var disabled: bool = false:
	set(v):
		disabled = v
		mouse_default_cursor_shape = Control.CURSOR_ARROW if v else Control.CURSOR_POINTING_HAND
		queue_redraw()
## Highlighted by the keyboard (↑ ↓) as well as the mouse.
var focused: bool = false:
	set(v):
		if v == focused:
			return
		focused = v
		create_tween().tween_property(self, "_glow", 1.0 if v else 0.0, 0.12)
		if is_inside_tree() and not disabled:
			UIFeel.hover(self, v)
			if v:
				_shine = 0.0
				create_tween().tween_property(self, "_shine", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
var primary: bool = false
var _glow: float = 0.0:
	set(v):
		_glow = v
		queue_redraw()
var _shine: float = 0.0:
	set(v):
		_shine = v
		queue_redraw()
var _down: float = 0.0:
	set(v):
		_down = v
		queue_redraw()

## Emitted when the mouse moves onto this button (the menu moves focus).
signal hovered


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(120, 40)
	if size.x < 1.0:
		size = Vector2(320, 54)
	mouse_entered.connect(func() -> void: hovered.emit())
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5


func _draw() -> void:
	var base := UIStyle.BURNT if primary else UIStyle.EARTH
	var face := FeelButton.paint_plaque(self, size, base, _glow, _shine, _down, disabled)
	# A small diamond marks the focused button.
	if _glow > 0.01 and not disabled:
		UIStyle.draw_diamond(self, Vector2(30, face.get_center().y), 5.0 * _glow, UIStyle.GOLD)
	var f := UIStyle.display_font(800)
	var col := UIStyle.CREAM_DIM.darkened(0.25) if disabled else UIStyle.CREAM
	var fs := 21
	# A long label on a narrow plaque steps down until it fits inside the notches.
	while fs > 14 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 52.0:
		fs -= 1
	var cy := face.get_center().y
	if subtitle == "":
		UIStyle.draw_text_centered(self, f, Vector2(size.x * 0.5, cy - 1), text, fs, col, 4)
	else:
		# Two lines share the face: on a low plaque (the main menu's) both
		# step down a little so neither touches its edge.
		var low := face.size.y < 48.0
		if low:
			fs = mini(fs, 19)
		UIStyle.draw_text_centered(self, f, Vector2(size.x * 0.5, cy - (6.5 if low else 8.0)), text, fs, col, 4)
		var sub_col := FeelButton.subtitle_colour(base, _glow, disabled)
		var ss := 12 if low else 13
		while ss > 10 and UIStyle.body_bold().get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x > size.x - 48.0:
			ss -= 1
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, cy + (11.0 if low else 13.0)), subtitle, ss, sub_col, 0 if disabled else 3)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not disabled:
			press()


## Presses the button (mouse, Enter or a test).
func press() -> void:
	if disabled:
		return
	var t := text.to_lower()
	if "save" in t:
		MenuSounds.play(&"save")
	elif t in ["back", "quit", "cancel", "keep my save", "resume"]:
		MenuSounds.play(&"back")
	else:
		MenuSounds.play(&"click")
	UIFeel.press(self)
	_down = 1.0
	if is_inside_tree():
		create_tween().tween_property(self, "_down", 0.0, 0.16).set_delay(0.06)
	pressed.emit()
