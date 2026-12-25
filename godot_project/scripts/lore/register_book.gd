class_name RegisterBook
extends MenuPanel
## June's summit register, from the Progress screen: her nine pages, one per
## grade, blank until a summit at that grade brings them back. Pick a page
## you've read to read it again (GameShell shows it as a StoryScene), or
## watch the opening again.
##
## Keys: ↑ ↓ choose a page, Enter read it, O the opening, Esc back.

signal page_requested(grade: int)
signal opening_requested

const ROW_H := 38.0
const LIST_W := 330.0

var profile: PlayerProfile
var selected: int = 0
var _rows: Control
var _preview: Label
var _status: Label
var read_button: MenuPlaque
var opening_button: MenuPlaque
var back_button: MenuPlaque


func _build() -> void:
	kicker = "THE SUMMIT REGISTER"
	title = "JUNE'S PAGES"
	accent = UIStyle.GOLD
	panel_size = Vector2(860, 480)
	dim = 0.88  # the Summit Log's own buttons mustn't show through
	_rows = Control.new()
	_rows.mouse_filter = Control.MOUSE_FILTER_STOP
	_rows.draw.connect(_draw_rows)
	_rows.gui_input.connect(_rows_input)
	body.add_child(_rows)
	_status = UIStyle.label(body, "", 13, UIStyle.SANDSTONE_LIGHT, UIStyle.body_heavy(), 3)
	_preview = UIStyle.label(body, "", 15, UIStyle.CREAM, UIStyle.body_bold(), 0, 420)
	read_button = _plaque("READ THIS PAGE", "Enter", func() -> void: _read())
	read_button.primary = true
	opening_button = _plaque("THE OPENING", "O", func() -> void:
		MenuSounds.play(&"click")
		opening_requested.emit())
	back_button = _plaque("BACK", "Esc", func() -> void:
		MenuSounds.play(&"back")
		close())


func _plaque(text: String, sub: String, on_press: Callable) -> MenuPlaque:
	var b := MenuPlaque.new()
	b.text = text
	b.subtitle = sub
	b.pressed.connect(on_press)
	body.add_child(b)
	return b


func open_for(p: PlayerProfile) -> void:
	profile = p
	selected = 0
	for g in LoreText.PAGES.size():
		if not _is_read(g):
			break
		selected = g
	open()
	_refresh()


func _is_read(grade: int) -> bool:
	return profile != null and profile.has_read_page(grade)


func pages_read() -> int:
	var n := 0
	for g in LoreText.PAGES.size():
		if _is_read(g):
			n += 1
	return n


func select(i: int) -> void:
	selected = posmod(i, LoreText.PAGES.size())
	MenuSounds.play(&"hover")
	_refresh()


func _read() -> void:
	if _is_read(selected):
		MenuSounds.play(&"click")
		page_requested.emit(selected)


func _refresh() -> void:
	var read := _is_read(selected)
	_status.text = ("%s  ·  READ" % LoreText.page_heading(selected).to_upper()) if read else ("%s  ·  STILL BLANK" % LoreText.page_heading(selected).to_upper())
	if read:
		var text: String = LoreText.PAGES[selected]
		var first := text.split("\n")[0]
		_preview.text = first if first.length() < 320 else first.substr(0, 317) + "..."
	else:
		_preview.text = "This page is still blank. Reach the summit at %s to bring it back." % ("Grade %d" % selected if selected > 0 else "any grade")
	read_button.disabled = not read
	read_button.focused = read
	_rows.queue_redraw()
	_layout_body()


func _layout_body() -> void:
	if _rows == null:
		return
	var top := content_top() + 6.0
	_rows.position = Vector2(24, top)
	_rows.size = Vector2(LIST_W, ROW_H * LoreText.PAGES.size())
	var rx := 24.0 + LIST_W + 28.0
	var rw := panel_size.x - rx - 28.0
	_status.position = Vector2(rx, top + 4)
	_status.size = Vector2(rw, 20)
	_preview.position = Vector2(rx, top + 34)
	_preview.size = Vector2(rw, 220)
	_preview.custom_minimum_size.x = rw
	read_button.size = Vector2(rw, 54)
	read_button.position = Vector2(rx, top + 270)
	var bw := (rw - 12.0) * 0.5
	opening_button.size = Vector2(bw, 50)
	opening_button.position = Vector2(rx, top + 334)
	back_button.size = Vector2(bw, 50)
	back_button.position = Vector2(rx + bw + 12.0, top + 334)


func _draw_rows() -> void:
	for g in LoreText.PAGES.size():
		var r := Rect2(0, g * ROW_H, LIST_W, ROW_H - 4)
		var read := _is_read(g)
		var sel := g == selected
		_rows.draw_style_box(UIStyle.box(Color("efe2c4") if read else Color(1, 1, 1, 0.04), 6, Color(UIStyle.GOLD, 0.9) if sel else Color.TRANSPARENT, 2 if sel else 0), r)
		var ink := UIStyle.INK if read else UIStyle.CREAM_DIM
		var label := ("Grade %d · %s" % [g, DifficultyGrades.name_of(g)]) if g > 0 else "First summit"
		_rows.draw_string(UIStyle.body_heavy(), Vector2(14, g * ROW_H + 23), label, HORIZONTAL_ALIGNMENT_LEFT, LIST_W - 90, 14, ink)
		_rows.draw_string(UIStyle.body_bold(), Vector2(LIST_W - 64, g * ROW_H + 23), str(LoreText.PAGE_YEARS[g]) if read else "blank", HORIZONTAL_ALIGNMENT_RIGHT, 52, 13, ink)


func _rows_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := int(event.position.y / ROW_H)
		if i >= 0 and i < LoreText.PAGES.size():
			if i == selected:
				_read()
			else:
				select(i)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_UP, KEY_LEFT:
			select(selected - 1)
		KEY_DOWN, KEY_RIGHT:
			select(selected + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_read()
		KEY_O:
			opening_button.press()
		KEY_ESCAPE:
			back_button.press()
