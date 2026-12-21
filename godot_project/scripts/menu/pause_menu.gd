class_name PauseMenu
extends MenuPanel
## Esc on the mountain map: resume, settings, or save and go back to the
## main menu. (The run also saves by itself at every stop on the map.)

signal resume_requested
signal settings_requested
signal quit_to_menu_requested

var buttons: Array = []
var _note: Label
var _focus: int = 0


func _build() -> void:
	kicker = "THE MOUNTAIN"
	title = "PAUSED"
	panel_size = Vector2(440, 320)
	for spec in [["RESUME", "Esc", resume_requested], ["SETTINGS", "", settings_requested], ["SAVE AND QUIT TO MENU", "", quit_to_menu_requested]]:
		var b := MenuPlaque.new()
		b.text = spec[0]
		var sig: Signal = spec[2]
		b.pressed.connect(func() -> void: sig.emit())
		body.add_child(b)
		buttons.append(b)
	buttons[0].primary = true
	for i in buttons.size():
		var idx := i
		buttons[i].hovered.connect(func() -> void: _set_focus(idx))
	_note = UIStyle.label(body, "Your run saves at every stop on the map.", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, 380)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _layout_body() -> void:
	if buttons.is_empty():
		return
	var y := content_top() + 6.0
	for b in buttons:
		b.size = Vector2(panel_size.x - 80, 52)
		b.position = Vector2(40, y)
		y += 62.0
	_note.position = Vector2(30, y + 4)
	_note.size = Vector2(panel_size.x - 60, 24)


func open() -> void:
	super.open()
	_set_focus(0)


func _set_focus(i: int) -> void:
	_focus = i
	for j in buttons.size():
		buttons[j].focused = j == i


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		MenuSounds.play(&"click")
		resume_requested.emit()
		return
	_focus = MenuPanel.nav(buttons, _focus, keycode)
