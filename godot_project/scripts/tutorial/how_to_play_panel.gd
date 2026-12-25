class_name HowToPlayPanel
extends MenuPanel
## How to play: the whole game on one screen, a topic list on the left and
## the page on the right (TutorialPages.guide). From the main menu it also
## offers the guided climb, a real run with tips as you go (TutorialCoach).
## The pause menu opens it too, without the guided climb.
##
## Every page shows an in-game picture beside its text, with numbered
## marks and a key under it (GuidePicture, pictures from TutorialPages).
## Click the picture or press V to see it bigger.
##
## Keys: ↑ ↓ (or ← →) topics · V the picture, bigger · Enter plays the
## guided climb (main menu only) · Esc back. Everything works by mouse.

signal guided_requested

const ROW_H := 34.0
const LIST_W := 230.0
## Share of the page's width the picture takes.
const PICTURE_SHARE := 0.47
const PICTURE_GAP := 26.0

var pages: Array[Dictionary] = []
var page_index: int = 0
## Whether the guided-climb plaque shows (main menu, not the pause menu).
var offers_guided: bool = true
var guided_button: MenuPlaque
var back_button: PlaqueButton
var _list: Control
var _hover_row: int = -1
var _page_title: Label
var _page_count: Label
var _page_text: RichTextLabel
var _hint: Label
var _picture: GuidePicture
## The big view of the page's picture, over the whole panel.
var _zoom: Control
var _zoom_picture: GuidePicture
var _zoom_title: Label
var _zoom_close: PlaqueButton


func _build() -> void:
	kicker = "THE CLIMBER'S GUIDE"
	title = "HOW TO PLAY"
	panel_size = Vector2(980, 620)
	pages = TutorialPages.guide()
	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.draw.connect(_draw_list)
	_list.gui_input.connect(_list_input)
	_list.mouse_exited.connect(func() -> void:
		_hover_row = -1
		_list.queue_redraw())
	body.add_child(_list)
	_page_title = UIStyle.label(body, "", 28, UIStyle.SANDSTONE_LIGHT, UIStyle.display_font(800), 3)
	_page_count = UIStyle.label(body, "", 13, UIStyle.CREAM_DIM, UIStyle.body_heavy())
	_page_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_page_text = RichTextLabel.new()
	_page_text.bbcode_enabled = true
	_page_text.scroll_active = true
	_page_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_page_text.add_theme_font_override("normal_font", UIStyle.body_bold())
	_page_text.add_theme_font_override("bold_font", UIStyle.body_heavy())
	_page_text.add_theme_font_size_override("normal_font_size", 18)
	_page_text.add_theme_font_size_override("bold_font_size", 18)
	_page_text.add_theme_color_override("default_color", UIStyle.CREAM)
	_page_text.add_theme_constant_override("line_separation", 3)
	body.add_child(_page_text)
	guided_button = MenuPlaque.new()
	guided_button.text = "PLAY THE GUIDED CLIMB"
	guided_button.subtitle = "A real run, with tips as you go"
	guided_button.primary = true
	guided_button.focused = true
	guided_button.pressed.connect(func() -> void: guided_requested.emit())
	body.add_child(guided_button)
	back_button = PlaqueButton.new()
	back_button.text = "BACK"
	back_button.key_text = "Esc"
	back_button.color = UIStyle.EARTH
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"back")
		close())
	body.add_child(back_button)
	_hint = UIStyle.label(body, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold())
	_picture = GuidePicture.new()
	_picture.enlarge_requested.connect(open_zoom)
	body.add_child(_picture)
	_build_zoom()
	resized.connect(_fit_size)
	_show_page(0)


## Opens on the first page. [param with_guided]: offer the guided climb.
func open_guide(with_guided: bool, page: int = 0) -> void:
	offers_guided = with_guided
	# The pages follow the game being played (v0.3's turn-based climb or v0.2's).
	pages = TutorialPages.guide()
	if _list != null:
		_list.queue_redraw()
	if _zoom != null:
		_zoom.visible = false
	_fit_size()
	_show_page(page)
	open()


func _build_zoom() -> void:
	_zoom = Control.new()
	_zoom.visible = false
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	_zoom.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _zoom.size)
		UIStyle.draw_panel(_zoom, r, 12)
		_zoom.draw_rect(Rect2(12, 5, r.size.x - 24, 3), accent))
	_zoom.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_zoom()
			_zoom.accept_event())
	body.add_child(_zoom)
	_zoom_title = UIStyle.label(_zoom, "", 26, UIStyle.SANDSTONE_LIGHT, UIStyle.display_font(800), 3)
	_zoom_picture = GuidePicture.new()
	_zoom_picture.big = true
	_zoom_picture.clickable = false
	_zoom.add_child(_zoom_picture)
	_zoom_close = PlaqueButton.new()
	_zoom_close.text = "BACK"
	_zoom_close.key_text = "V"
	_zoom_close.color = UIStyle.EARTH
	_zoom_close.pressed.connect(close_zoom)
	_zoom.add_child(_zoom_close)


## Shows the page's picture over the whole panel. Returns false when the
## page has no picture.
func open_zoom() -> bool:
	if not _picture.has_picture():
		return false
	MenuSounds.play(&"click")
	_zoom.visible = true
	_fill_zoom()
	_layout_body()
	return true


func close_zoom() -> void:
	if _zoom.visible:
		MenuSounds.play(&"back")
		_zoom.visible = false


func zoom_open() -> bool:
	return _zoom != null and _zoom.visible


## Whether the page on show has its picture.
func picture_shown() -> bool:
	return _picture != null and _picture.visible and _picture.has_picture()


## The picture's marks on the page on show (tests).
func picture_marks() -> Array[Dictionary]:
	return _picture.marks if _picture != null else []


func _fill_zoom() -> void:
	_zoom_title.text = String(pages[page_index].title).to_upper()
	_zoom_picture.set_picture(_picture.texture, _picture.marks)


func _fit_size() -> void:
	if size.x < 1.0:
		return
	var want := Vector2(minf(1232.0, size.x - 48.0), minf(680.0, size.y - 40.0)).floor()
	if want != panel_size:
		panel_size = want


func _layout_body() -> void:
	if _page_text == null or _zoom == null:
		return
	var top := content_top()
	var w := panel_size.x
	var h := panel_size.y
	var bottom := h - 62.0
	_list.position = Vector2(20, top)
	_list.size = Vector2(LIST_W, bottom - top)
	var px := LIST_W + 44.0
	var pw := w - px - 28.0
	var with_picture := _picture.has_picture()
	var tw := pw
	if with_picture:
		var pic_w := floorf(pw * PICTURE_SHARE)
		tw = pw - pic_w - PICTURE_GAP
		_picture.position = Vector2(px + tw + PICTURE_GAP, top + 42)
		_picture.size = Vector2(pic_w, minf(_picture.height_for(pic_w), bottom - top - 50))
	_picture.visible = with_picture
	_page_title.position = Vector2(px, top - 6)
	_page_title.size = Vector2(tw, 0)
	_page_count.position = Vector2(w - 28 - 160, top + 4)
	_page_count.size = Vector2(160, 20)
	_page_text.position = Vector2(px, top + 42)
	_page_text.size = Vector2(tw, bottom - top - 50)
	var fs := 17 if with_picture else 18
	_page_text.add_theme_font_size_override("normal_font_size", fs)
	_page_text.add_theme_font_size_override("bold_font_size", fs)
	_zoom.position = Vector2.ZERO
	_zoom.size = Vector2(w, h)
	_zoom_title.position = Vector2(24, 20)
	_zoom_close.position = Vector2(w - 24 - _zoom_close.size.x, h - 16 - _zoom_close.size.y)
	_zoom_picture.position = Vector2(24, 64)
	_zoom_picture.size = Vector2(w - 48, h - 64 - 70)
	_zoom.queue_redraw()
	back_button.position = Vector2(w - 24 - back_button.size.x, h - 16 - back_button.size.y)
	guided_button.visible = offers_guided
	guided_button.size = Vector2(minf(380.0, w - 340.0), 58)
	guided_button.position = Vector2(w - 28 - guided_button.size.x, 14)
	_hint.text = "↑ ↓ topics   ·   V picture   ·   %sEsc back" % ("Enter guided climb   ·   " if offers_guided else "")
	_hint.position = Vector2(24, h - 40)
	_list.queue_redraw()


func _show_page(i: int) -> void:
	page_index = clampi(i, 0, pages.size() - 1)
	var p: Dictionary = pages[page_index]
	_page_title.text = String(p.title).to_upper()
	_page_count.text = "PAGE %d OF %d" % [page_index + 1, pages.size()]
	var bb := "[color=#%s]%s[/color]\n" % [UIStyle.SANDSTONE_LIGHT.to_html(false), p.lead]
	for point in p.points:
		bb += "\n[color=#%s]•[/color]  %s\n" % [UIStyle.BURNT.to_html(false), point]
	_page_text.text = bb
	_page_text.scroll_to_line(0)
	var pic := TutorialPages.picture(p.id)
	if pic.is_empty():
		_picture.set_picture(null, [] as Array[Dictionary])
	else:
		_picture.set_picture(pic.texture, pic.marks)
	if zoom_open():
		if _picture.has_picture():
			_fill_zoom()
		else:
			_zoom.visible = false
	_layout_body()
	_list.queue_redraw()


## The page's plain text (tests and screenshots).
func page_text() -> String:
	return _page_text.get_parsed_text() if _page_text != null else ""


func _draw_list() -> void:
	var w := _list.size.x
	for i in pages.size():
		var r := Rect2(0, i * ROW_H, w, ROW_H - 4)
		var on := i == page_index
		if on:
			UIStyle.draw_ribbon(_list, r, UIStyle.BURNT_DEEP, 10)
		elif i == _hover_row:
			_list.draw_rect(r, Color(1, 0.9, 0.75, 0.06))
		var num := "%d" % (i + 1)
		_list.draw_string(UIStyle.body_heavy(), Vector2(12, r.position.y + 21), num, HORIZONTAL_ALIGNMENT_RIGHT, 18, 13, UIStyle.CREAM_DIM if not on else UIStyle.GOLD)
		_list.draw_string(UIStyle.body_heavy(), Vector2(40, r.position.y + 21), String(pages[i].title), HORIZONTAL_ALIGNMENT_LEFT, w - 48, 16, UIStyle.CREAM if on else UIStyle.CREAM_DIM)
	# A rule between the list and the page.
	_list.draw_line(Vector2(w + 12, 0), Vector2(w + 12, _list.size.y), Color(UIStyle.EDGE, 0.8), 1.0)


func _list_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var row := int(event.position.y / ROW_H)
		row = row if row >= 0 and row < pages.size() else -1
		if row != _hover_row:
			_hover_row = row
			_list.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row := int(event.position.y / ROW_H)
		if row >= 0 and row < pages.size() and row != page_index:
			MenuSounds.play(&"hover")
			_show_page(row)
		_list.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_UP, KEY_LEFT:
			if page_index > 0:
				MenuSounds.play(&"hover")
				_show_page(page_index - 1)
		KEY_DOWN, KEY_RIGHT, KEY_TAB:
			if page_index < pages.size() - 1:
				MenuSounds.play(&"hover")
				_show_page(page_index + 1)
		KEY_HOME:
			_show_page(0)
		KEY_V:
			if zoom_open():
				close_zoom()
			else:
				open_zoom()
		KEY_ENTER, KEY_KP_ENTER:
			if zoom_open():
				close_zoom()
			elif offers_guided:
				guided_button.press()
		KEY_ESCAPE, KEY_BACKSPACE:
			if zoom_open():
				close_zoom()
				return
			MenuSounds.play(&"back")
			close()
