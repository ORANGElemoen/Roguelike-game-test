class_name MenuPanel
extends Control
## Base for the menu's modal screens (settings, pause, confirm, end of run):
## a dimmed full-screen backdrop that eats the mouse, and a centred
## charcoal panel with an accent stripe, a kicker and a title. Subclasses
## add their content to [member body] and set [member panel_size].

signal closed

var kicker: String = ""
var title: String = ""
var title_color: Color = UIStyle.SANDSTONE_LIGHT
var title_centered: bool = false
var accent: Color = UIStyle.BURNT
var panel_size: Vector2 = Vector2(520, 360):
	set(v):
		panel_size = v
		_layout()
## How dark the backdrop is (0..1).
var dim: float = 0.62
## Holds the panel's content, positioned at the panel's top-left.
var body: Control
var _open: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	body = Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	resized.connect(_layout)
	_build()
	_layout()


## Subclasses create their controls here (body exists).
func _build() -> void:
	pass


func panel_rect() -> Rect2:
	return Rect2(((size - panel_size) * 0.5).round(), panel_size)


func _layout() -> void:
	if body == null:
		return
	var r := panel_rect()
	body.position = r.position
	body.size = r.size
	_layout_body()
	queue_redraw()


## Subclasses position their controls inside body here.
func _layout_body() -> void:
	pass


func open() -> void:
	_open = true
	visible = true
	_layout()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed.emit()


func is_open() -> bool:
	return _open


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, dim))
	var r := panel_rect()
	UIStyle.draw_panel(self, r, 12)
	draw_rect(Rect2(r.position.x + 12, r.position.y + 5, r.size.x - 24, 3), accent)
	var y := r.position.y + 22.0
	if kicker != "":
		draw_string(UIStyle.body_heavy(), Vector2(r.position.x + 24, y + 10), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
		y += 18.0
	if title != "":
		var align := HORIZONTAL_ALIGNMENT_CENTER if title_centered else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(UIStyle.display_font(800), Vector2(r.position.x + 24, y + 26), title, align, r.size.x - 48, 28, title_color)


## Top of the content area under the kicker and title.
func content_top() -> float:
	return 22.0 + (18.0 if kicker != "" else 0.0) + (44.0 if title != "" else 0.0)


func _gui_input(event: InputEvent) -> void:
	# The backdrop swallows clicks so nothing underneath reacts.
	if event is InputEventMouseButton:
		accept_event()


## Keyboard for focusable [MenuPlaque]s in [param buttons]: ↑ ↓ move,
## Enter presses. Returns the new focus index.
static func nav(buttons: Array, focus: int, keycode: Key) -> int:
	if buttons.is_empty():
		return focus
	match keycode:
		KEY_UP:
			focus = _step(buttons, focus, -1)
		KEY_DOWN:
			focus = _step(buttons, focus, 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if focus >= 0 and focus < buttons.size():
				buttons[focus].press()
			return focus
	for i in buttons.size():
		buttons[i].focused = i == focus
	if keycode in [KEY_UP, KEY_DOWN]:
		MenuSounds.play(&"hover")
	return focus


static func _step(buttons: Array, focus: int, dir: int) -> int:
	for i in buttons.size():
		focus = posmod(focus + dir, buttons.size())
		if not buttons[focus].disabled:
			return focus
	return focus
