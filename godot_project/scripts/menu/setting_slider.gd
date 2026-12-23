class_name SettingSlider
extends Control
## One settings row: a name, a carved track with a gem knob and the value.
## Drag or click the track, or ← → while the row has focus.

signal value_changed(value: float)
signal hovered

var label_text: String = ""
var min_value: float = 0.0
var max_value: float = 1.0
var step: float = 0.05
## Snap to whole steps (a row of named levels, like Graphics).
var whole_steps: bool = false
var value: float = 0.5:
	set(v):
		value = clampf(snappedf(v, 0.0001), min_value, max_value)
		queue_redraw()
## Formats the value for display.
var formatter: Callable = func(v: float) -> String: return GameSettings.percent(v)
var fill_color: Color = UIStyle.SANDSTONE
var focused: bool = false:
	set(v):
		focused = v
		queue_redraw()
## Greyed out and ignores input (Resolution while the game fills the screen).
var disabled: bool = false:
	set(v):
		disabled = v
		queue_redraw()
## Room for the value on the right (wider for "1920 × 1080").
var value_width: float = VALUE_W
## A row of named choices (Display, Graphics, On/Off): drawn as ◀ value ▶
## instead of a track, and a click on either half steps once.
var picker: bool = false
var _dragging: bool = false

const LABEL_W := 170.0
const VALUE_W := 64.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(460, 44)
	if size.y < 1.0:
		size = custom_minimum_size
	mouse_entered.connect(func() -> void: hovered.emit())


func _track() -> Rect2:
	return Rect2(LABEL_W, size.y * 0.5 - 6, size.x - LABEL_W - value_width - 12, 12)


func fraction() -> float:
	return (value - min_value) / maxf(0.0001, max_value - min_value)


func _draw() -> void:
	modulate = Color(1, 1, 1, 0.45) if disabled else Color.WHITE
	if focused:
		draw_style_box(UIStyle.box(Color(1, 0.85, 0.6, 0.07), 6), Rect2(Vector2(-10, 0), size + Vector2(20, 0)))
		UIStyle.draw_diamond(self, Vector2(-2, size.y * 0.5), 4.0, UIStyle.GOLD)
	draw_string(UIStyle.body_heavy(), Vector2(10, size.y * 0.5 + 6), label_text, HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 14, 17, UIStyle.CREAM if focused else UIStyle.CREAM_DIM.lightened(0.1))
	if picker:
		_draw_picker()
		return
	var t := _track()
	draw_style_box(UIStyle.box(UIStyle.INK, 6), t.grow(2))
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL_3, 5), t)
	var fr := Rect2(t.position, Vector2(t.size.x * fraction(), t.size.y))
	if fr.size.x > 1.0:
		draw_style_box(UIStyle.box(fill_color, 5), fr)
		UIStyle.draw_vgradient(self, Rect2(fr.position + Vector2(2, 1), Vector2(maxf(0.0, fr.size.x - 4), 4)), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0))
	# Ticks every quarter, or at each level.
	var ticks := roundi((max_value - min_value) / step) if whole_steps else 4
	for i in range(1, ticks):
		var x := t.position.x + t.size.x * i / float(ticks)
		draw_line(Vector2(x, t.end.y + 4), Vector2(x, t.end.y + 7), Color(UIStyle.CREAM_DIM, 0.4), 1.0)
	UIStyle.draw_gem(self, Vector2(t.position.x + t.size.x * fraction(), t.get_center().y), 8.0, UIStyle.GOLD if focused else UIStyle.PARCHMENT, UIStyle.BURNT_DEEP)
	var vt: String = formatter.call(value)
	var vw := UIStyle.body_heavy().get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(UIStyle.body_heavy(), Vector2(size.x - vw, size.y * 0.5 + 6), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.GOLD if focused else UIStyle.CREAM)


## ◀ value ▶ across the track and value area; arrows fade at the ends.
func _draw_picker() -> void:
	var r := Rect2(LABEL_W, size.y * 0.5 - 15, size.x - LABEL_W, 30)
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL_3, 6, UIStyle.INK, 2), r)
	var cy := r.get_center().y
	var col := UIStyle.GOLD if focused else UIStyle.CREAM_DIM
	var can_left := value > min_value + 0.001
	var can_right := value < max_value - 0.001
	_arrow(Vector2(r.position.x + 16, cy), -1, Color(col, 1.0 if can_left else 0.25))
	_arrow(Vector2(r.end.x - 16, cy), 1, Color(col, 1.0 if can_right else 0.25))
	var vt: String = formatter.call(value)
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(r.get_center().x, cy + 6), vt, 17, UIStyle.GOLD if focused else UIStyle.CREAM)


func _arrow(c: Vector2, dir: int, col: Color) -> void:
	var s := 6.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(s * dir, 0), c + Vector2(-s * dir, -s), c + Vector2(-s * dir, s)]), col)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if picker:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.position.x >= LABEL_W:
				nudge(-1 if event.position.x < LABEL_W + (size.x - LABEL_W) * 0.5 else 1)
			accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_set_from_x(event.position.x)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_set_from_x(event.position.x)
		accept_event()


func _set_from_x(x: float) -> void:
	var t := _track()
	set_value_and_notify(min_value + clampf((x - t.position.x) / t.size.x, 0.0, 1.0) * (max_value - min_value))


## ← → nudge by one step.
func nudge(dir: int) -> void:
	set_value_and_notify(value + step * dir)


func set_value_and_notify(v: float) -> void:
	if disabled:
		return
	if whole_steps:
		v = min_value + roundf((v - min_value) / step) * step
	var old := value
	value = v
	if not is_equal_approx(old, value):
		MenuSounds.play(&"tick")
		value_changed.emit(value)
