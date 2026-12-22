class_name SlotsScreen
extends ArtScreen
## A list of save slots on the painted mountain, used two ways:
##   PROFILES   the four profiles: pick one to play it, or delete one
##   RUNS       the active profile's saved runs: continue one, start a new
##              run in an empty slot, or delete one. With [member replacing]
##              (Start run with every slot full) only full slots can be
##              picked, to be replaced.
## Each row is a plaque with Edit (profiles) or Rename (runs) and Delete
## plaques beside it (greyed out when the slot is empty; an empty profile
## can still be edited, to name it before it's played). Profile rows show the
## profile's picture in its colour (ProfileLook), lit for the one played. GameShell fills the rows (set_rows) and does the asking
## and deleting; this screen only reports what was picked.
##
## Keys: ↑ ↓ choose a row, ← → between the slot, Edit / Rename and Delete,
## Enter picks, E edits or renames, D or Delete deletes the row's slot, Esc
## goes back. On a controller: D-pad, A picks, Y deletes, B back.

signal chosen(index: int)
signal delete_requested(index: int)
signal edit_requested(index: int)

enum Mode { PROFILES, RUNS }

var mode: int = Mode.RUNS
## Start run with every run slot full: pick a run to replace.
var replacing: bool = false
var kicker_text: String = ""
var title_text: String = ""
var note_text: String = ""
## One per slot: {"title", "line", "filled": bool, "active": bool}, and for
## profiles "avatar" and "color" (ProfileLook indexes). The active one (the
## profile being played) has its picture lit.
var rows: Array = []
var slot_buttons: Array = []
var delete_buttons: Array = []
var edit_buttons: Array = []
var back_button: MenuPlaque
## Keys go to the screen (false while a confirm is open on top).
var accepting_input: bool = true
var _row: int = 0
var _col: int = 0
## The mouse moved since the screen opened: only then does hovering move
## the focus (a resting pointer mustn't steal it from the keys).
var _mouse_moved: bool = false
var _shade: Control
var _head: Control
var _hint: Label
var _note: Label


func _build() -> void:
	_shade = Control.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.draw.connect(_draw_head)
	add_child(_head)
	_note = UIStyle.label(self, "", 15, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4, 620)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.pressed.connect(func() -> void: close())
	back_button.hovered.connect(func() -> void: _hover(-1, 0))
	add_child(back_button)
	_hint = UIStyle.label(self, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)


## Fills the list. [param p_rows]: one dictionary per slot (see [member rows]).
func set_rows(p_rows: Array) -> void:
	rows = p_rows
	while slot_buttons.size() < rows.size():
		var i := slot_buttons.size()
		var b := MenuPlaque.new()
		b.pressed.connect(func() -> void: chosen.emit(i))
		b.hovered.connect(func() -> void: _hover(i, 0))
		add_child(b)
		slot_buttons.append(b)
		var e := MenuPlaque.new()
		e.pressed.connect(func() -> void: edit_requested.emit(i))
		e.hovered.connect(func() -> void: _hover(i, 1))
		add_child(e)
		edit_buttons.append(e)
		var d := MenuPlaque.new()
		d.text = "DELETE"
		d.pressed.connect(func() -> void: delete_requested.emit(i))
		d.hovered.connect(func() -> void: _hover(i, 2))
		add_child(d)
		delete_buttons.append(d)
	for i in slot_buttons.size():
		var shown := i < rows.size()
		slot_buttons[i].visible = shown
		edit_buttons[i].visible = shown
		delete_buttons[i].visible = shown
		if not shown:
			continue
		var r: Dictionary = rows[i]
		var b: MenuPlaque = slot_buttons[i]
		b.text = String(r.get("title", ""))
		b.subtitle = String(r.get("line", ""))
		b.disabled = replacing and not bool(r.get("filled", false))
		edit_buttons[i].text = "EDIT" if mode == Mode.PROFILES else "RENAME"
		edit_buttons[i].disabled = mode == Mode.RUNS and not bool(r.get("filled", false))
		delete_buttons[i].disabled = not bool(r.get("filled", false))
	_note.text = note_text
	_update_hints()
	_layout()
	_set_focus(clampi(_row, -1, rows.size() - 1), _col)


## Opens on [param focus_row] (the active profile, or the newest run).
func open_with(p_rows: Array, focus_row: int = 0) -> void:
	accepting_input = true
	_mouse_moved = false
	_row = clampi(focus_row, 0, maxi(p_rows.size() - 1, 0))
	_col = 0
	open()
	set_rows(p_rows)
	if slot_buttons.size() > _row and slot_buttons[_row].disabled:
		_set_focus(_first_enabled(), 0)


func focused_row() -> int:
	return _row


func focused_col() -> int:
	return _col


func _first_enabled() -> int:
	for i in rows.size():
		if not slot_buttons[i].disabled:
			return i
	return -1


func _update_hints() -> void:
	if _hint == null:
		return
	if InputMode.using_pad():
		_hint.text = "%s choose   ·   %s %s   ·   %s delete   ·   %s back" % [InputMode.pad_name("dpad"), InputMode.pad_name("accept"), _pick_word(), InputMode.pad_name("y"), InputMode.pad_name("back")]
		back_button.subtitle = InputMode.pad_name("back")
	else:
		_hint.text = "↑ ↓ choose   ·   ← → %s and delete   ·   Enter %s   ·   E %s   ·   D delete   ·   Esc back" % ["edit" if mode == Mode.PROFILES else "rename", _pick_word(), "edit" if mode == Mode.PROFILES else "rename"]
		back_button.subtitle = "Esc"


func _pick_word() -> String:
	if mode == Mode.PROFILES:
		return "play"
	return "replace" if replacing else "continue"


func _k() -> float:
	return clampf(size.y / 720.0, 0.8, 1.6)


func _layout() -> void:
	if _shade == null:
		return
	for c in [_shade, _head]:
		c.position = Vector2.ZERO
		c.size = size
	var k := _k()
	var x := maxf(48.0, size.x * 0.075)
	var bh := 58.0 * k
	var bx := x + ((bh + 14 * k) if mode == Mode.PROFILES else 0.0)
	var bw := (500.0 if mode == Mode.PROFILES else 540.0) * k
	var ew := 140.0 * k
	var dw := 140.0 * k
	var gap := 12.0 * k
	var y := size.y * 0.3
	_note.position = Vector2(x, y - 34 * k)
	_note.size = Vector2(bx - x + bw + ew + dw + 28 * k, 24)
	for i in slot_buttons.size():
		slot_buttons[i].size = Vector2(bw, bh)
		slot_buttons[i].position = Vector2(bx, y)
		edit_buttons[i].size = Vector2(ew, bh)
		edit_buttons[i].position = Vector2(bx + bw + 14 * k, y)
		delete_buttons[i].size = Vector2(dw, bh)
		delete_buttons[i].position = Vector2(bx + bw + ew + 28 * k, y)
		if i < rows.size():
			y += bh + gap
	back_button.size = Vector2(250 * k, 54 * k)
	back_button.position = Vector2(x, maxf(y + 10 * k, size.y - 54 * k - 44))
	_hint.position = Vector2(x, size.y - 30)
	_shade.queue_redraw()
	_head.queue_redraw()


func _draw_shade() -> void:
	_shade.draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.1, 0.18))
	ArtScreen.draw_left_shade(_shade, size, 0.72, 0.8)
	UIStyle.draw_vgradient(_shade, Rect2(0, size.y * 0.82, size.x, size.y * 0.18), Color(0.05, 0.03, 0.03, 0), Color(0.05, 0.03, 0.03, 0.6))


func _draw_head() -> void:
	var k := _k()
	var x := maxf(48.0, size.x * 0.075)
	var y := size.y * 0.08
	if kicker_text != "":
		var kf := UIStyle.body_heavy()
		var kw := kf.get_string_size(kicker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k)).x
		UIStyle.draw_ribbon(_head, Rect2(Vector2(x - 4, y), Vector2(kw + 46 * k, 28 * k)), UIStyle.BURNT_DEEP, 10 * k)
		_head.draw_string(kf, Vector2(x + 16 * k, y + 19 * k), kicker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), UIStyle.CREAM)
	var f := UIStyle.display_font(900)
	var fs := int(48 * k)
	var pos := Vector2(x, y + 40 * k + fs)
	_head.draw_string_outline(f, pos + Vector2(0, 4), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.08, 0.04, 0.03, 0.55))
	_head.draw_string_outline(f, pos, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UIStyle.INK)
	_head.draw_string(f, pos, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.SANDSTONE_LIGHT)
	# A chalk tally of the slots in use, like the inn's board.
	var used := 0
	for r in rows:
		if bool(r.get("filled", false)):
			used += 1
	if used > 0:
		var tw := f.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		StoryArt.draw_tally(_head, Vector2(x + tw + 18 * k, pos.y - fs * 0.34), fs * 0.6, k, used)
	# Each profile's picture in its colour, beside its row; the one played is lit.
	if mode == Mode.PROFILES:
		for i in mini(rows.size(), slot_buttons.size()):
			var b: MenuPlaque = slot_buttons[i]
			var side := b.size.y - 6 * k
			var r := Rect2(Vector2(x + 3 * k, b.position.y + 3 * k), Vector2(side, side))
			ProfileLook.draw_avatar(_head, r, int(rows[i].get("avatar", 0)), ProfileLook.color_of(int(rows[i].get("color", 0))), bool(rows[i].get("active", false)))


func _hover(row: int, col: int) -> void:
	if not accepting_input or not _mouse_moved:
		return
	if row >= 0 and _cell(row, col).disabled:
		return
	if row != _row or col != _col:
		MenuSounds.play(&"hover")
	_set_focus(row, col)


## The plaque in [param col] of [param row]: 0 the slot, 1 Edit / Rename, 2 Delete.
func _cell(row: int, col: int) -> MenuPlaque:
	return [slot_buttons, edit_buttons, delete_buttons][col][row]


## Focus on [param row] (-1 = Back), column 0 the slot, 1 Edit / Rename, 2 Delete.
func _set_focus(row: int, col: int) -> void:
	_row = row
	_col = col if row >= 0 else 0
	for i in slot_buttons.size():
		slot_buttons[i].focused = i == _row and _col == 0
		edit_buttons[i].focused = i == _row and _col == 1
		delete_buttons[i].focused = i == _row and _col == 2
	back_button.focused = _row == -1
	_head.queue_redraw()


func _input(event: InputEvent) -> void:
	if is_open() and event is InputEventMouseMotion and event.relative.length() > 0.5:
		_mouse_moved = true


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree() or not accepting_input:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if not accepting_input:
		return
	match keycode:
		KEY_ESCAPE:
			back_button.press()
		KEY_UP:
			_step(-1)
		KEY_DOWN:
			_step(1)
		KEY_LEFT, KEY_RIGHT:
			if _row >= 0:
				var d := -1 if keycode == KEY_LEFT else 1
				var c := _col
				for i in 2:
					c = posmod(c + d, 3)
					if not _cell(_row, c).disabled:
						MenuSounds.play(&"hover")
						_set_focus(_row, c)
						break
		KEY_D, KEY_DELETE, KEY_BACKSPACE:
			if _row >= 0:
				delete_buttons[_row].press()
		KEY_E:
			if _row >= 0:
				edit_buttons[_row].press()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _row == -1:
				back_button.press()
			else:
				_cell(_row, _col).press()


## Moves through the rows and Back, skipping what can't be focused.
func _step(dir: int) -> void:
	var count := rows.size() + 1  # the rows, then Back
	var idx := _row if _row >= 0 else rows.size()
	for i in count:
		idx = posmod(idx + dir, count)
		if idx == rows.size():
			MenuSounds.play(&"hover")
			_set_focus(-1, 0)
			return
		var col := _col
		if _cell(idx, col).disabled:
			col = -1
			for c in 3:
				if not _cell(idx, c).disabled:
					col = c
					break
			if col < 0:
				continue
		MenuSounds.play(&"hover")
		_set_focus(idx, col)
		return
