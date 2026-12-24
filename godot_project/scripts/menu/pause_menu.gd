class_name PauseMenu
extends MenuPanel
## Esc anywhere in a run (the map, a climb, the rewards, a trader): resume,
## settings, how to play, Mags's guidebook (Stage 7), or quit to the main menu. The game is paused underneath. A line
## at the top shows where the run stands; the note at the bottom says what
## quitting keeps (on the map: everything; mid-climb or at a trader: the run
## as it was at the stop before, see GameShell.open_pause).

signal resume_requested
signal settings_requested
signal how_to_play_requested
signal guidebook_requested
signal quit_to_menu_requested

const MAP_NOTE := "Your run saves at every stop on the map."
const SAVE_QUIT := "SAVE AND QUIT TO MENU"
const QUIT := "QUIT TO MENU"
## Where the quit button sits in [member buttons].
const QUIT_INDEX := 4

var buttons: Array = []
var _note: Label
var _info: Label
var _focus: int = 0


func _build() -> void:
	kicker = "THE MOUNTAIN"
	title = "PAUSED"
	panel_size = Vector2(480, 480)
	_info = UIStyle.label(body, "", 16, UIStyle.SANDSTONE_LIGHT, UIStyle.body_bold(), 0, 420)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for spec in [["RESUME", "Esc", resume_requested], ["SETTINGS", "", settings_requested], ["HOW TO PLAY", "", how_to_play_requested], ["MAGS'S GUIDEBOOK", "", guidebook_requested], [SAVE_QUIT, "", quit_to_menu_requested]]:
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
	_note = UIStyle.label(body, MAP_NOTE, 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, 420)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _layout_body() -> void:
	if buttons.is_empty():
		return
	var y := content_top()
	_info.position = Vector2(30, y)
	_info.size = Vector2(panel_size.x - 60, 24)
	y += 36.0
	for b in buttons:
		b.size = Vector2(panel_size.x - 80, 52)
		b.position = Vector2(40, y)
		y += 62.0
	_note.position = Vector2(30, y + 4)
	_note.size = Vector2(panel_size.x - 60, 40)


func open() -> void:
	super.open()
	_set_focus(0)


## [param info]: where the run stands. [param note]: what quitting keeps.
## [param saves]: quitting saves the run as it is now (only on the map).
func set_context(info: String, note: String, saves: bool) -> void:
	if buttons.is_empty():
		return
	_info.text = info
	_note.text = note
	_note.add_theme_color_override("font_color", UIStyle.CREAM_DIM if saves else UIStyle.GOLD)
	buttons[QUIT_INDEX].text = SAVE_QUIT if saves else QUIT


func note_text() -> String:
	return _note.text if _note != null else ""


func quit_label() -> String:
	return buttons[QUIT_INDEX].text if buttons.size() > QUIT_INDEX else ""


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
