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
var primary: bool = false
var _glow: float = 0.0:
	set(v):
		_glow = v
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


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var base := UIStyle.BURNT if primary else UIStyle.EARTH
	if disabled:
		base = UIStyle.CHARCOAL_3
	var fill := base.lightened(0.14 * _glow)
	# Glow behind when focused.
	if _glow > 0.01 and not disabled:
		UIStyle.draw_ribbon(self, r.grow(4), Color(UIStyle.GOLD, 0.35 * _glow), 16)
	UIStyle.draw_ribbon(self, r.grow(1), UIStyle.INK, 16)
	UIStyle.draw_ribbon(self, r.grow(-2), fill, 15)
	UIStyle.draw_vgradient(self, Rect2(20, 4, size.x - 40, size.y * 0.42), Color(1, 1, 1, 0.12 + 0.08 * _glow), Color(1, 1, 1, 0))
	draw_texture_rect(UIStyle.grain(), Rect2(18, 4, size.x - 36, size.y - 8), true, Color(1, 0.9, 0.75, 0.06))
	# A small diamond marks the focused button.
	if _glow > 0.01 and not disabled:
		UIStyle.draw_diamond(self, Vector2(30, size.y * 0.5), 5.0 * _glow, UIStyle.GOLD)
	var f := UIStyle.display_font(800)
	var col := UIStyle.CREAM_DIM.darkened(0.25) if disabled else UIStyle.CREAM
	var fs := 21
	if subtitle == "":
		UIStyle.draw_text_centered(self, f, Vector2(size.x * 0.5, size.y * 0.5 - 1), text, fs, col, 4)
	else:
		UIStyle.draw_text_centered(self, f, Vector2(size.x * 0.5, size.y * 0.5 - 8), text, fs, col, 4)
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, size.y * 0.5 + 13), subtitle, 13, UIStyle.CREAM_DIM if not disabled else UIStyle.CREAM_DIM.darkened(0.35))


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
	pressed.emit()
