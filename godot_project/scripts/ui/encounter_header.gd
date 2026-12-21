class_name EncounterHeader
extends Control
## Top-left of the HUD: the mountain/encounter name, act and section, and a
## hanging tab with one pip per beat (icon by beat type, the next beat
## ringed). The next beat pulses softly when it holds a hazard.

const BAND_H := 62.0

var _title: String = ""
var _subtitle: String = ""
var _beats: Array[BeatDefinition] = []
var _done: int = 0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(440, 100)


func setup(route: RouteDefinition, act_text: String, section_text: String) -> void:
	_title = route.display_name.to_upper()
	_subtitle = "%s  ·  %s  ·  %s danger" % [act_text, section_text, route.danger_label]
	_beats = route.beats
	_done = 0
	queue_redraw()


## [param done] beats resolved so far.
func set_progress(done: int) -> void:
	_done = done
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _done < _beats.size() and _beats[_done].has_hazard():
		queue_redraw()


func _draw() -> void:
	var crest := Vector2(36, 31)
	draw_circle(crest, 23, UIStyle.INK)
	draw_circle(crest, 21, UIStyle.EARTH)
	draw_arc(crest, 21, 0, TAU, 32, UIStyle.SANDSTONE, 2.0, true)
	HudIcon.paint(self, HudIcon.Kind.SCORE, crest + Vector2(0, 2), 28, UIStyle.SANDSTONE_LIGHT)
	draw_string(UIStyle.display_font(800), Vector2(68, 30), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UIStyle.CREAM)
	draw_string(UIStyle.body_bold(), Vector2(69, 50), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM_DIM)
	_draw_progress_tab()


func _draw_progress_tab() -> void:
	if _beats.is_empty():
		return
	var n := _beats.size()
	var gap := 34.0
	var tab := Rect2(52, BAND_H - 4, 46 + gap * (n - 1) + 74, 34)
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL, 8, UIStyle.EDGE, 2), tab)
	draw_rect(Rect2(tab.position.x + 2, tab.position.y, tab.size.x - 4, 6), UIStyle.CHARCOAL)
	var y := tab.position.y + 19
	var x0 := tab.position.x + 22
	draw_line(Vector2(x0, y), Vector2(x0 + gap * (n - 1), y), UIStyle.EDGE, 3.0)
	if _done > 0:
		draw_line(Vector2(x0, y), Vector2(x0 + gap * mini(_done, n - 1), y), UIStyle.BURNT, 3.0)
	for i in n:
		var beat := _beats[i]
		var c := Vector2(x0 + gap * i, y)
		var is_done := i < _done
		var is_next := i == _done
		var r := 11.0 if is_next else 9.0
		var fill := UIStyle.BURNT if is_done else (UIStyle.EARTH if is_next else UIStyle.CHARCOAL_3)
		if is_next and beat.has_hazard():
			var pulse := 0.5 + 0.5 * sin(_time * 4.0)
			UIStyle.draw_diamond(self, c, r + 6 + 2 * pulse, Color(UIStyle.BAD, 0.25 + 0.2 * pulse))
		UIStyle.draw_diamond(self, c, r + 2, UIStyle.INK)
		UIStyle.draw_diamond(self, c, r, fill)
		if is_next:
			draw_polyline(PackedVector2Array([c + Vector2(0, -r - 3), c + Vector2(r + 3, 0), c + Vector2(0, r + 3), c + Vector2(-r - 3, 0), c + Vector2(0, -r - 3)]), UIStyle.GOLD, 1.5, true)
		var kind := HudIcon.Kind.MOVE
		var col := UIStyle.CREAM
		if beat.is_rest():
			kind = HudIcon.Kind.REST
			col = UIStyle.COOL
		elif beat.has_hazard():
			kind = HudIcon.Kind.HAZARD
			col = UIStyle.GOLD
		elif beat.is_difficult:
			kind = HudIcon.Kind.DIFFICULT
			col = UIStyle.SANDSTONE_LIGHT
		HudIcon.paint(self, kind, c, 12 if kind != HudIcon.Kind.MOVE else 8, UIStyle.CREAM if is_done else col)
	draw_string(UIStyle.body_heavy(), Vector2(x0 + gap * (n - 1) + 22, y + 5), "%d / %d" % [mini(_done, n), n], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM_DIM)
