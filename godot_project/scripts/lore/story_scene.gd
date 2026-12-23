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
## Keys: Enter, Space, → or a click for the next panel, ← for the one
## before, Esc to skip the rest. [method play] returns when it's over.

signal finished
## A panel came up (AudioDirector: page turns, the tin lid, the inn door).
signal panel_shown(index: int, panel: Dictionary)

## Tests and captures that don't want to wait on a story set this.
static var auto_skip: bool = false

const ART_FOLDER := "story"
const FADE := 0.22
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
	_open = false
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


func _is_page() -> bool:
	return String(current().get("kind", "panel")) == "page"


func _show_panel() -> void:
	var p := current()
	panel_shown.emit(index, p)
	var page := _is_page()
	_caption.visible = not page
	_page_heading.visible = page
	_page_text.visible = page
	if page:
		_page_heading.text = String(p.get("heading", "")).to_upper()
		_page_text.text = String(p.get("text", ""))
	else:
		_caption.text = String(p.get("text", ""))
	var last := index >= panels.size() - 1
	_hint.text = "%d of %d   ·   Enter %s   ·   ← back   ·   Esc skip" % [index + 1, panels.size(), "continue" if last else "next"]
	for c in [_picture, _caption, _page_heading, _page_text]:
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
		_page_text.position = _picture.position + Vector2(48 * k, top)
		_page_text.size = Vector2(pw - 96 * k, ph - top - 36 * k)
		_page_text.custom_minimum_size.x = pw - 96 * k
		var fs := roundi(16 * ts)
		var w := pw - 96 * k
		while fs > 11 and UIStyle.text_height(_page_text.text, UIStyle.body_bold(), int(fs * k), w) > ph - top - 46 * k:
			fs -= 1
		_page_text.add_theme_font_size_override("font_size", int(fs * k))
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
	if _open:
		_time += delta


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.03, 0.96))


func _draw_picture() -> void:
	var r := Rect2(Vector2.ZERO, _picture.size)
	var p := current()
	var art := StringName(p.get("art", &""))
	if _is_page():
		_draw_paper(r, art)
		return
	var tex := ArtSlots.texture(ART_FOLDER, art_names(p))
	if tex != null:
		ArtSlots.draw_cover(_picture, tex, r)
	else:
		StoryArt.draw_placeholder(_picture, r, art)
	_picture.draw_rect(r, Color(UIStyle.GOLD, 0.55), false, 2.0)


func _draw_paper(r: Rect2, art: StringName) -> void:
	var paper := Color("efe2c4")
	_picture.draw_rect(r.grow(4), Color(0, 0, 0, 0.35))
	_picture.draw_rect(r, paper)
	# Ruled lines and a soft age stain.
	var k := _k()
	var y := r.position.y + 70.0 * k
	while y < r.end.y - 24.0:
		_picture.draw_line(Vector2(r.position.x + 30, y), Vector2(r.end.x - 30, y), Color("cdbb96", 0.55), 1.0)
		y += 26.0 * k
	_picture.draw_circle(r.position + r.size * Vector2(0.82, 0.78), 90.0 * k, Color("d9c49b", 0.35))
	# June's painted vignette, or her juniper sprig.
	var tex := ArtSlots.texture(ART_FOLDER, [art])
	var corner := Vector2(r.end.x - 150 * k, r.position.y + PAGE_VIGNETTE_TOP * k)
	if tex != null:
		ArtSlots.draw_cover(_picture, tex, Rect2(corner + Vector2(-60 * k, 0), PAGE_VIGNETTE_SIZE * k), Color(1, 1, 1, 0.85))
	else:
		StoryArt.draw_juniper(_picture, corner + Vector2(90, 30) * k, 22.0 * k, Color(UIStyle.INK_SOFT, 0.75))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			next()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			back()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT, KEY_D:
			next()
		KEY_LEFT, KEY_A, KEY_BACKSPACE:
			back()
		KEY_ESCAPE:
			skip()
