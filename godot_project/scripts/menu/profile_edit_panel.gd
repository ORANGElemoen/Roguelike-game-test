class_name ProfileEditPanel
extends MenuPanel
## Edit a profile (its name, colour and picture) or rename a saved run (its
## name only). Opened from Edit / Rename beside a row on the Profiles and
## Saved runs screens (SlotsScreen); GameShell saves what comes back.
##
## Keys: ↑ ↓ move between the name, the colours, the pictures and the
## buttons; ← → pick a colour or a picture (picking is moving); type the
## name when the name row has focus; Enter saves; Esc cancels. The mouse
## clicks a colour or a picture. An empty name goes back to "Profile N" /
## "Run N".
##
## The last six pictures open on the chalk line (ChalkLine, Stage 7): until
## then they show locked, with the total that opens them, and the keys and
## the mouse pass them by.

signal saved(new_name: String, color_index: int, avatar_index: int)

enum Mode { PROFILE, RUN }

const ROW_NAME := 0
const ROW_COLOR := 1
const ROW_PICTURE := 2
const ROW_BUTTONS := 3
const GRID_COLS := 6

var mode: int = Mode.PROFILE
var name_field: LineEdit
var save_button: MenuPlaque
var cancel_button: MenuPlaque
var color_index: int = 0
var avatar_index: int = 0
## The placeholder shown in an empty name field ("Profile 2").
var default_name: String = ""
var _row: int = ROW_NAME
var _button: int = 0
var _art: Control
var _name_label: Label
var _hint: Label
var _swatch_rects: Array = []
var _tile_rects: Array = []
## The profile being edited, for which pictures are open (null = only the
## first twelve).
var profile: PlayerProfile = null


func _build() -> void:
	panel_size = Vector2(760, 566)
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_PASS
	_art.draw.connect(_draw_art)
	_art.gui_input.connect(_on_art_input)
	body.add_child(_art)
	_name_label = UIStyle.label(body, "NAME", 13, UIStyle.CREAM_DIM, UIStyle.body_heavy())
	name_field = LineEdit.new()
	name_field.max_length = ProfileLook.NAME_MAX
	name_field.add_theme_font_override("font", UIStyle.body_bold())
	name_field.add_theme_font_size_override("font_size", 20)
	name_field.add_theme_color_override("font_color", UIStyle.CREAM)
	name_field.add_theme_color_override("font_placeholder_color", Color(UIStyle.CREAM_DIM, 0.6))
	name_field.add_theme_color_override("caret_color", UIStyle.GOLD)
	for spec in [["normal", UIStyle.EDGE], ["focus", UIStyle.GOLD]]:
		var sb := UIStyle.box(UIStyle.EARTH_DEEP, 6, spec[1], 2)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		name_field.add_theme_stylebox_override(spec[0], sb)
	name_field.text_submitted.connect(func(_t: String) -> void: _on_name_submitted())
	name_field.focus_entered.connect(func() -> void: _set_row(ROW_NAME, false))
	body.add_child(name_field)
	save_button = MenuPlaque.new()
	save_button.text = "SAVE"
	save_button.primary = true
	save_button.pressed.connect(confirm)
	save_button.hovered.connect(func() -> void: _set_row(ROW_BUTTONS, false, 0))
	body.add_child(save_button)
	cancel_button = MenuPlaque.new()
	cancel_button.text = "CANCEL"
	cancel_button.pressed.connect(close)
	cancel_button.hovered.connect(func() -> void: _set_row(ROW_BUTTONS, false, 1))
	body.add_child(cancel_button)
	_hint = UIStyle.label(body, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold())


## Opens on a profile: [param p_kicker] like "PROFILE 2", its name ("" =
## the default), colour and picture.
func open_profile(p_kicker: String, p_name: String, p_default: String, p_color: int, p_avatar: int) -> void:
	mode = Mode.PROFILE
	kicker = p_kicker
	title = "EDIT PROFILE"
	panel_size = Vector2(760, 566 + _extra_rows() * 106)
	_open_with(p_name, p_default, p_color, p_avatar)


## Opens on a saved run: only its name.
func open_run(p_kicker: String, p_name: String, p_default: String) -> void:
	mode = Mode.RUN
	kicker = p_kicker
	title = "RENAME RUN"
	panel_size = Vector2(560, 290)
	_open_with(p_name, p_default, 0, 0)


func _open_with(p_name: String, p_default: String, p_color: int, p_avatar: int) -> void:
	default_name = p_default
	name_field.text = p_name
	name_field.placeholder_text = p_default
	color_index = clampi(p_color, 0, ProfileLook.COLORS.size() - 1)
	avatar_index = clampi(p_avatar, 0, ProfileLook.AVATARS.size() - 1)
	if not picture_open(avatar_index):
		avatar_index = 0
	open()
	_set_row(ROW_NAME, false)
	name_field.caret_column = name_field.text.length()


## Picture rows past the first two.
func _extra_rows() -> int:
	return maxi(ceili(ProfileLook.AVATARS.size() / float(GRID_COLS)) - 2, 0)


func picture_open(i: int) -> bool:
	return ProfileLook.avatar_open(i, profile)


## The next open picture from [param from] going [param d] (wraps).
func _step_picture(from: int, d: int) -> int:
	var n := ProfileLook.AVATARS.size()
	var i := from
	for _k in n:
		i = posmod(i + d, n)
		if picture_open(i):
			return i
	return from


## The name as it would be saved ("" = the default).
func chosen_name() -> String:
	return ProfileLook.clean_name(name_field.text)


func confirm() -> void:
	if not is_open():
		return
	var n := chosen_name()
	var c := color_index
	var a := avatar_index
	name_field.release_focus()
	saved.emit(n, c, a)
	close()


func close() -> void:
	if name_field != null:
		name_field.release_focus()
	super.close()


func _on_name_submitted() -> void:
	if mode == Mode.RUN:
		confirm()
	else:
		_set_row(ROW_COLOR)


func _layout_body() -> void:
	if name_field == null:
		return
	_art.position = Vector2.ZERO
	_art.size = panel_size
	var y := content_top() + 4
	var x := 30.0
	var field_w := panel_size.x - 60.0
	if mode == Mode.PROFILE:
		x = 150.0
		field_w = panel_size.x - x - 30.0
	_name_label.position = Vector2(x, y)
	name_field.position = Vector2(x, y + 20)
	name_field.size = Vector2(field_w, 44)
	_swatch_rects.clear()
	_tile_rects.clear()
	if mode == Mode.PROFILE:
		var sy := y + 98
		var sw := 40.0
		for i in ProfileLook.COLORS.size():
			_swatch_rects.append(Rect2(x + i * (sw + 12), sy, sw, sw))
		var ty := content_top() + 168
		var tw := 84.0
		var gap := (panel_size.x - 60.0 - GRID_COLS * tw) / (GRID_COLS - 1)
		for i in ProfileLook.AVATARS.size():
			_tile_rects.append(Rect2(30 + (i % GRID_COLS) * (tw + gap), ty + (i / GRID_COLS) * (tw + 22), tw, tw))
	for b in [save_button, cancel_button]:
		b.size = Vector2(220, 50)
	save_button.position = Vector2(panel_size.x * 0.5 - 230, panel_size.y - 86)
	cancel_button.position = Vector2(panel_size.x * 0.5 + 10, panel_size.y - 86)
	_hint.position = Vector2(30, panel_size.y - 32)
	_hint.text = "Type a name   ·   Enter save   ·   Esc cancel" if mode == Mode.RUN else "↑ ↓ choose a row   ·   ← → pick   ·   Enter save   ·   Esc cancel"
	_art.queue_redraw()


func _draw_art() -> void:
	if mode != Mode.PROFILE:
		return
	var col := ProfileLook.color_of(color_index)
	# The profile as the menus will show it.
	var preview := Rect2(30, content_top() + 8, 96, 96)
	ProfileLook.draw_avatar(_art, preview, avatar_index, col)
	var f := UIStyle.body_heavy()
	var x: float = _swatch_rects[0].position.x if not _swatch_rects.is_empty() else 150.0
	_art.draw_string(f, Vector2(x, _swatch_rects[0].position.y - 8), "COLOUR  ·  %s" % ProfileLook.color_name(color_index).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	for i in _swatch_rects.size():
		var r: Rect2 = _swatch_rects[i]
		var c := r.get_center()
		var picked := i == color_index
		if picked and _row == ROW_COLOR:
			_art.draw_circle(c, r.size.x * 0.5 + 6, Color(UIStyle.GOLD, 0.45))
		_art.draw_circle(c, r.size.x * 0.5 + 2, UIStyle.INK)
		_art.draw_circle(c, r.size.x * 0.5, ProfileLook.color_of(i))
		if picked:
			_art.draw_arc(c, r.size.x * 0.5 + 3, 0, TAU, 32, UIStyle.CREAM, 2.5, true)
	var ty: float = _tile_rects[0].position.y
	_art.draw_string(f, Vector2(30, ty - 10), "PICTURE  ·  %s" % ProfileLook.avatar_name(avatar_index).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	for i in _tile_rects.size():
		var r: Rect2 = _tile_rects[i]
		var picked := i == avatar_index
		ProfileLook.draw_avatar(_art, r, i, col if picked else UIStyle.EDGE, picked and _row == ROW_PICTURE)
		if not picture_open(i):
			# Locked: dark, a padlock, and the chalk line total that opens it.
			_art.draw_rect(r, Color(0.05, 0.03, 0.03, 0.78))
			HudIcon.paint(_art, HudIcon.Kind.LOCK, r.get_center() + Vector2(0, -8), 22, Color(UIStyle.CREAM, 0.75))
			var at := ChalkLine.picture_at(String(ProfileLook.AVATARS[i].id))
			UIStyle.draw_text_centered(_art, UIStyle.body_heavy(), r.get_center() + Vector2(0, 22), UIStyle.thousands(at), 12, UIStyle.GOLD, 3)
		elif not picked:
			_art.draw_rect(r, Color(0.05, 0.03, 0.03, 0.35))


func _on_art_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in _swatch_rects.size():
		if _swatch_rects[i].grow(4).has_point(event.position):
			MenuSounds.play(&"click")
			color_index = i
			_set_row(ROW_COLOR, false)
			return
	for i in _tile_rects.size():
		if _tile_rects[i].has_point(event.position):
			if not picture_open(i):
				MenuSounds.play(&"back")
				return
			MenuSounds.play(&"click")
			avatar_index = i
			_set_row(ROW_PICTURE, false)
			return


func focused_row() -> int:
	return _row


func _set_row(row: int, sound: bool = true, button: int = -1) -> void:
	if mode == Mode.RUN and (row == ROW_COLOR or row == ROW_PICTURE):
		row = ROW_BUTTONS if row > _row else ROW_NAME
	if sound and row != _row:
		MenuSounds.play(&"hover")
	_row = row
	if button >= 0:
		_button = button
	if _row == ROW_NAME:
		if not name_field.has_focus():
			name_field.grab_focus()
		if name_field.has_method("edit"):
			name_field.call("edit")
	elif name_field.has_focus():
		name_field.release_focus()
	save_button.focused = _row == ROW_BUTTONS and _button == 0
	cancel_button.focused = _row == ROW_BUTTONS and _button == 1
	_art.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


## The name field takes letters itself; these are the keys left over.
func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE:
			MenuSounds.play(&"back")
			close()
		KEY_ENTER, KEY_KP_ENTER:
			if _row == ROW_BUTTONS and _button == 1:
				cancel_button.press()
			elif _row == ROW_NAME and mode == Mode.PROFILE:
				_set_row(ROW_COLOR)
			else:
				save_button.press()
		KEY_UP:
			if _row == ROW_PICTURE and avatar_index >= GRID_COLS and picture_open(avatar_index - GRID_COLS):
				avatar_index -= GRID_COLS
				_set_row(ROW_PICTURE)
			else:
				_set_row(maxi(_row - 1, ROW_NAME))
		KEY_DOWN:
			if _row == ROW_PICTURE and avatar_index + GRID_COLS < ProfileLook.AVATARS.size() and picture_open(avatar_index + GRID_COLS):
				avatar_index += GRID_COLS
				_set_row(ROW_PICTURE)
			else:
				_set_row(mini(_row + 1, ROW_BUTTONS))
		KEY_LEFT, KEY_RIGHT:
			var d := -1 if keycode == KEY_LEFT else 1
			match _row:
				ROW_COLOR:
					color_index = posmod(color_index + d, ProfileLook.COLORS.size())
					MenuSounds.play(&"hover")
				ROW_PICTURE:
					avatar_index = _step_picture(avatar_index, d)
					MenuSounds.play(&"hover")
				ROW_BUTTONS:
					_set_row(ROW_BUTTONS, true, 1 - _button)
			_art.queue_redraw()
		KEY_SPACE:
			if _row == ROW_BUTTONS:
				(save_button if _button == 0 else cancel_button).press()
