class_name StoryScene
extends Control
## A short story told in panels, full screen: a picture and a caption per
## panel, or one of June's register pages on old paper (LoreText). Used for
## the opening, the summit register, Juniper House and being sent down.
##
## Pictures are Orange's painted art when it's there
## (assets/ui/story/<name>, see ArtSlots); until then a code-drawn
## placeholder in the scene's colours stands in.
##
## Keys: Enter, Space, → or a click for the next panel (the first press
## finishes the line being written), ← for the one before, Esc to skip the
## rest, or hold Enter, Space or the mouse button to skip it all (a ring
## fills). [method play] returns when it's over.
##
## Captions write themselves in and the painting slowly pushes in (the
## prologue polish, 24 Dec 2026). June's pages are in her handwriting
## (UIStyle.hand_font) on the page's ruled lines, and the ink goes down
## line by line, wet and then drying (InkWriter, v0.2). The morning at the inn
## (RunOpening) ends on a "tally" panel: a black screen with the run's tally
## marks, the newest chalking itself on. A panel with "auto" turns by itself
## once its line has been read ("auto_after": seconds to wait).
##
## A panel of kind "film" plays WalkOutFilm (Jeff walking out of the inn,
## v0.2): full width in a film's letterbox, no caption, and it turns by
## itself when the film ends. Enter, Space or a click skips the film.

signal finished
## A panel came up (AudioDirector: page turns, the tin lid, the inn door).
signal panel_shown(index: int, panel: Dictionary)

## Tests and captures that don't want to wait on a story set this.
static var auto_skip: bool = false

const ART_FOLDER := "story"
const FADE := 0.22
## Captions write in at this many characters a second (June's ink: InkWriter.CPS).
const REVEAL_CPS := 60.0
## June's handwriting: size at Normal text size, the smallest a long page
## may shrink to, and the ruled line's height for each pixel of font.
const HAND_SIZE := 25
const HAND_MIN_SIZE := 16
const HAND_LINE := 1.2
## Her ink: brown once dry, near black while wet.
const INK_DRY := Color("3b2a1e")
const INK_WET := Color("120a12")
## How far a painting pushes in over PUSH_TIME seconds.
const PUSH_IN := 0.06
const PUSH_TIME := 12.0
## Holding Enter, Space or the mouse this long skips the whole scene.
const HOLD_TO_SKIP := 0.8
## An "auto" panel waits this long after its line is written (at least).
const AUTO_WAIT := 2.6
## The tally on black: when the newest mark starts and how long it takes.
const TALLY_MARK_AT := 0.35
const TALLY_MARK_TIME := 0.5
## June's painted vignette on a page: distance from the paper's top, and size (both times the scale).
const PAGE_VIGNETTE_TOP := 18.0
const PAGE_VIGNETTE_SIZE := Vector2(190, 106)

var panels: Array = []
var index: int = 0
var _open: bool = false
var _picture: Control
var _caption: Label
var _page_heading: Label
var _page_text: Label
var _hint: Label
var _time: float = 0.0
## Seconds since this panel came up, and how much of its words are written (0 to 1).
var _panel_time: float = 0.0
var _reveal: float = 1.0
## Held to skip: the key (or -1 for the mouse) and for how long.
var _hold_key: int = 0
var _hold_time: float = 0.0
## June's handwriting on a page: the writer, where its first line sits on
## the paper (inside _picture), the ruled line height, and how many seconds
## of writing have gone by.
var _ink: InkWriter
var _ink_origin: Vector2 = Vector2.ZERO
var _ink_line_h: float = 26.0
var _ink_time: float = 0.0
## The film playing on a "film" panel, or null.
var _film: WalkOutFilm


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_picture = Control.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.draw.connect(_draw_picture)
	add_child(_picture)
	_caption = UIStyle.label(self, "", 19, UIStyle.CREAM, UIStyle.body_bold(), 0, 760)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_heading = UIStyle.label(self, "", 15, UIStyle.INK_SOFT, UIStyle.body_heavy(), 0)
	_page_text = UIStyle.label(self, "", 16, UIStyle.INK, UIStyle.body_bold(), 0, 640)
	_hint = UIStyle.label(self, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 3)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_layout)


## Shows [param p_panels] one by one and returns once they've been read or
## skipped. Returns at once with nothing to show or when [member auto_skip].
func play(p_panels: Array) -> void:
	if auto_skip or p_panels.is_empty():
		return
	panels = p_panels
	index = 0
	_open = true
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE)
	_show_panel()
	await finished


func is_open() -> bool:
	return _open


func current() -> Dictionary:
	return panels[index] if index >= 0 and index < panels.size() else {}


func next() -> void:
	if not _open:
		return
	# The first press finishes the line being written.
	if _reveal < 1.0:
		_set_reveal(1.0)
		return
	if index >= panels.size() - 1:
		_finish()
		return
	index += 1
	MenuSounds.play(&"click")
	_show_panel()


func back() -> void:
	if not _open or index <= 0:
		return
	index -= 1
	MenuSounds.play(&"hover")
	_show_panel()


## Esc: skip what's left.
func skip() -> void:
	if _open:
		MenuSounds.play(&"back")
		_finish()


func _finish() -> void:
	_drop_film()
	_open = false
	_hold_key = 0
	_hold_time = 0.0
	visible = false
	panels = []
	finished.emit()


## True when the current page has June's painted vignette (not the sprig).
func _page_has_painting() -> bool:
	return ArtSlots.texture(ART_FOLDER, art_names(current())) != null


## The picture names to try for panel [param p]: its "art", then its
## "art_fallback" (a painting it borrows until its own is saved).
static func art_names(p: Dictionary) -> Array:
	return [StringName(p.get("art", &"")), StringName(p.get("art_fallback", &""))]


func _is_tally() -> bool:
	return String(current().get("kind", "panel")) == "tally"


func _is_page() -> bool:
	return String(current().get("kind", "panel")) == "page"


func _is_film() -> bool:
	return String(current().get("kind", "panel")) == "film"


## The film on screen (null when the panel isn't one).
func film() -> WalkOutFilm:
	return _film


func _drop_film() -> void:
	if _film != null:
		_film.stop()
		_film.queue_free()
		_film = null


## A "film" panel: the film starts from the beginning, behind the hint.
func _start_film(p: Dictionary) -> void:
	_film = WalkOutFilm.new()
	_film.name = "WalkOutFilm"
	_film.full = bool(p.get("full", true))
	_film.mountain = p.get("mountain", null) as Mesh
	add_child(_film)
	move_child(_film, _hint.get_index())
	_film.play()


func _show_panel() -> void:
	var p := current()
	_drop_film()
	if _is_film():
		_start_film(p)
	panel_shown.emit(index, p)
	var page := _is_page()
	_caption.visible = not page and not _is_film()
	_page_heading.visible = page
	# The page's words are drawn as ink on the paper (_draw_paper); the
	# label only keeps the text.
	_page_text.visible = false
	if page:
		_page_heading.text = String(p.get("heading", "")).to_upper()
		_page_text.text = String(p.get("text", ""))
	else:
		_caption.text = String(p.get("text", ""))
	var last := index >= panels.size() - 1
	_hint.text = "%d of %d   ·   Enter %s   ·   ← back   ·   hold Enter or Esc to skip" % [index + 1, panels.size(), "continue" if last else "next"]
	# The tally on black is only the marks; the film says only how to skip it.
	_hint.visible = not _is_tally()
	if _is_film():
		_hint.text = "Enter skip   ·   hold Enter or Esc to skip all"
	_panel_time = 0.0
	_set_reveal(1.0 if _is_film() else 0.0)
	for c in [_picture, _caption, _page_heading]:
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, FADE)
	_layout()


func _k() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.7, 1.8)


func _layout() -> void:
	if _picture == null:
		return
	var k := _k()
	var page := _is_page() if _open else false
	if _film != null:
		# A film's letterbox, as wide as the screen.
		var fh := minf(size.x / WalkOutFilm.ASPECT, size.y - 80.0 * k)
		_film.position = Vector2(0.0, (size.y - fh) * 0.5)
		_film.size = Vector2(size.x, fh)
	if page:
		var pw := 720.0 * k
		var ph := minf(size.y - 90.0 * k, 600.0 * k)
		_picture.position = Vector2((size.x - pw) * 0.5, (size.y - ph) * 0.5 - 14.0 * k)
		_picture.size = Vector2(pw, ph)
		# A painted vignette sits in the top right corner (see _draw_paper):
		# the heading stops short of it and the text starts below it.
		var top := 74.0 * k
		var heading_w := pw - 96 * k
		if _page_has_painting():
			top = (PAGE_VIGNETTE_TOP + PAGE_VIGNETTE_SIZE.y + 14.0) * k
			heading_w = pw - (48.0 + PAGE_VIGNETTE_SIZE.x + 80.0) * k
		_page_heading.position = _picture.position + Vector2(48, 40) * k
		_page_heading.size = Vector2(heading_w, 20 * k)
		var ts := UIStyle.text_scale()
		_page_heading.add_theme_font_size_override("font_size", int(15 * k * ts))
		# June's hand on the ruled lines, as big as the page allows.
		var w := pw - 96 * k
		var room := ph - top - 30 * k
		var fs := roundi(HAND_SIZE * ts)
		while true:
			_ink = InkWriter.new(UIStyle.hand_font(), int(fs * k))
			_ink.set_text(_page_text.text, w)
			_ink_line_h = roundf(fs * k * HAND_LINE)
			if fs <= HAND_MIN_SIZE or _ink.lines.size() * _ink_line_h <= room:
				break
			fs -= 1
		_ink_origin = Vector2(48 * k, top + _ink_line_h * 0.82)
	else:
		var pw := minf(820.0 * k, size.x - 80.0)
		var ph := pw * 9.0 / 16.0
		var top := maxf(24.0, (size.y - ph - 170.0 * k) * 0.5)
		_picture.position = Vector2((size.x - pw) * 0.5, top)
		_picture.size = Vector2(pw, ph)
		_caption.position = Vector2((size.x - pw) * 0.5, top + ph + 18.0 * k)
		_caption.size = Vector2(pw, 110.0 * k)
		_caption.custom_minimum_size.x = pw
		_caption.add_theme_font_size_override("font_size", int(18 * k * UIStyle.text_scale()))
	_hint.position = Vector2(0, size.y - 34.0 * k)
	_hint.size = Vector2(size.x, 20)
	_picture.queue_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	if not _open:
		return
	_time += delta
	_panel_time += delta
	# June's ink goes down line by line.
	if _is_page():
		_ink_time += delta
		if _reveal < 1.0:
			_reveal = clampf(_ink_time / maxf(_ink_total(), 0.01), 0.0, 1.0)
	# The words write themselves in, after the fade.
	elif _reveal < 1.0:
		var n := maxf(1.0, _words().length())
		_set_reveal(clampf((_panel_time - FADE) * REVEAL_CPS / n, 0.0, 1.0))
	if _hold_key != 0:
		_hold_time += delta
		if _hold_time >= HOLD_TO_SKIP:
			skip()
			return
		queue_redraw()
	# A film turns the panel when it ends.
	if _film != null and _film.is_done() and _hold_key == 0:
		next()
		return
	# A panel that turns by itself, once its line has had time to be read.
	if bool(current().get("auto", false)) and _reveal >= 1.0 and _hold_key == 0:
		var wait: float = float(current().get("auto_after", maxf(AUTO_WAIT, _words().length() / 16.0)))
		if _panel_time >= _written_time() + wait:
			next()
			return
	_picture.queue_redraw()


## The words this panel writes in.
func _words() -> String:
	return String(current().get("text", ""))


## When the words finish writing, in seconds after the panel came up.
func _written_time() -> float:
	if _is_page():
		return FADE + _ink_total()
	return FADE + _words().length() / REVEAL_CPS


## Seconds June's pen takes over this page.
func _ink_total() -> float:
	return _ink.total_time() if _ink != null else 0.0


## How much of the words are written (0 to 1). On a page, 0 starts the pen
## after the fade, and 1 puts all the ink down, already dry.
func _set_reveal(v: float) -> void:
	_reveal = v
	if _caption != null:
		_caption.visible_ratio = v
	if v <= 0.0:
		_ink_time = -FADE
	elif v >= 1.0:
		_ink_time = maxf(_ink_time, _ink_total() + InkWriter.DRY_TIME)


## Seconds the current hold has lasted (0 when nothing is held).
func hold_time() -> float:
	return _hold_time if _hold_key != 0 else 0.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.02, 0.02) if _open and (_is_tally() or _is_film()) else Color(0.04, 0.03, 0.03, 0.96))
	# Holding to skip: a ring fills in the bottom right.
	if _hold_key != 0 and _hold_time > 0.05:
		var k := _k()
		var c := Vector2(size.x - 60.0 * k, size.y - 60.0 * k)
		var r := 20.0 * k
		draw_arc(c, r, 0.0, TAU, 40, Color(UIStyle.CREAM, 0.18), 4.0 * k, true)
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_hold_time / HOLD_TO_SKIP, 0.0, 1.0), 40, UIStyle.GOLD, 4.0 * k, true)
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), c + Vector2(0, r + 18.0 * k), "SKIP", int(12 * k), UIStyle.CREAM_DIM)


func _draw_picture() -> void:
	var r := Rect2(Vector2.ZERO, _picture.size)
	var p := current()
	var art := StringName(p.get("art", &""))
	if _is_page():
		_draw_paper(r, art)
		return
	if _is_film():
		return  # the film draws itself
	if _is_tally():
		# The last beat of the morning: the tally on black, the newest mark
		# chalking itself on.
		var mark := clampf((_panel_time - TALLY_MARK_AT) / TALLY_MARK_TIME, 0.0, 1.0)
		var tally := p.get("tally", {}) as Dictionary
		var runs := int(tally.get("runs", 0))
		StoryArt.draw_tally_marks(_picture, r.get_center(), 54.0 * _k(), _k(), runs, mark)
		_draw_board_lines(r, tally.get("board", []) as Array, ceili(runs / 50.0))
		return
	var tex := ArtSlots.texture(ART_FOLDER, art_names(p))
	if tex != null:
		# A slow push in, like a camera easing towards the painting.
		var t := clampf(_panel_time / PUSH_TIME, 0.0, 1.0)
		_draw_cover_zoom(_picture, tex, r, 1.0 + PUSH_IN * (t * t * (3.0 - 2.0 * t)))
	else:
		StoryArt.draw_placeholder(_picture, r, art)
	_picture.draw_rect(r, Color(UIStyle.GOLD, 0.55), false, 2.0)


## New tally board lines (TallyBoard) chalked on under the marks, one
## after another once the newest mark is down.
func _draw_board_lines(r: Rect2, lines: Array, mark_rows: int) -> void:
	if lines.is_empty():
		return
	var k := _k()
	var start := TALLY_MARK_AT + TALLY_MARK_TIME + 0.2
	var y := r.get_center().y + (40.0 + 34.0 * maxi(mark_rows, 1)) * k
	var head := clampf((_panel_time - start) / 0.3, 0.0, 1.0)
	UIStyle.draw_text_centered(_picture, UIStyle.body_heavy(), Vector2(r.get_center().x, y), "NEW ON THE BOARD", int(13 * k), Color(UIStyle.GOLD, 0.8 * head))
	var hand := UIStyle.hand_font()
	var fs := int(30 * k)
	for i in lines.size():
		var t := clampf((_panel_time - start - 0.3 - i * RunOpening.BOARD_LINE_TIME * 0.7) / 0.6, 0.0, 1.0)
		if t <= 0.0:
			break
		var text := String(lines[i])
		var w := hand.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(r.get_center().x - w * 0.5, y + (36.0 + i * 40.0) * k)
		# Chalk goes on left to right: draw the line clipped to how far it's got.
		var shown := text.substr(0, ceili(text.length() * t))
		_picture.draw_string(hand, pos, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.93, 0.92, 0.86, 0.92))
		if t >= 1.0:
			_picture.draw_line(pos + Vector2(0, 8 * k), pos + Vector2(w, 6 * k), Color(0.93, 0.92, 0.86, 0.35), 1.5 * k)


## Like ArtSlots.draw_cover, but showing the middle 1 / [param zoom] of it.
static func _draw_cover_zoom(ci: CanvasItem, tex: Texture2D, rect: Rect2, zoom: float) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y) * maxf(zoom, 1.0)
	var src_size := rect.size / k
	ci.draw_texture_rect_region(tex, rect, Rect2((ts - src_size) * 0.5, src_size))


func _draw_paper(r: Rect2, art: StringName) -> void:
	var paper := Color("efe2c4")
	_picture.draw_rect(r.grow(4), Color(0, 0, 0, 0.35))
	_picture.draw_rect(r, paper)
	# Ruled lines (her writing sits on them) and a soft age stain.
	var k := _k()
	var lh := maxf(_ink_line_h, 12.0)
	var y := _ink_origin.y + 3.0 * k
	while y - lh > r.position.y + 64.0 * k:
		y -= lh
	while y < r.end.y - 24.0:
		_picture.draw_line(Vector2(r.position.x + 30, y), Vector2(r.end.x - 30, y), Color("cdbb96", 0.55), 1.0)
		y += lh
	_picture.draw_circle(r.position + r.size * Vector2(0.82, 0.78), 90.0 * k, Color("d9c49b", 0.35))
	# June's painted vignette, or her juniper sprig.
	var tex := ArtSlots.texture(ART_FOLDER, [art])
	var corner := Vector2(r.end.x - 150 * k, r.position.y + PAGE_VIGNETTE_TOP * k)
	if tex != null:
		ArtSlots.draw_cover(_picture, tex, Rect2(corner + Vector2(-60 * k, 0), PAGE_VIGNETTE_SIZE * k), Color(1, 1, 1, 0.85))
	else:
		StoryArt.draw_juniper(_picture, corner + Vector2(90, 30) * k, 22.0 * k, Color(UIStyle.INK_SOFT, 0.75))
	if _ink != null:
		_ink.draw(_picture, r.position + _ink_origin, _ink_line_h, _ink_time, INK_DRY, INK_WET)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				next()
				hold_start(-1)
			else:
				hold_end(-1)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			back()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree():
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			handle_key(event.keycode)
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				hold_start(event.keycode)
		elif not event.pressed:
			hold_end(event.keycode)
		get_viewport().set_input_as_handled()


## A key (or the mouse, -1) went down: held long enough, it skips it all.
func hold_start(key: int) -> void:
	if _open:
		_hold_key = key
		_hold_time = 0.0


## The held key came up before the ring filled.
func hold_end(key: int) -> void:
	if _hold_key == key:
		_hold_key = 0
		_hold_time = 0.0
		queue_redraw()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT, KEY_D:
			next()
		KEY_LEFT, KEY_A, KEY_BACKSPACE:
			back()
		KEY_ESCAPE:
			skip()
