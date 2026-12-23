class_name LaunchBeat
extends Control
## A short beat when the game launches (Orange's yes, 24 Dec 2026), before
## the main menu takes input: a dark screen and mountain wind, Nana's watch
## ticking, then the title chalks itself in, letter by letter, with its
## tally marks, and the screen fades to the menu. About 4 seconds; any key
## or click skips it. Once per launch (not when coming back to the menu).
##
## AudioDirector plays the ridge's wind and no music while it shows.

signal finished

## True while it shows (AudioDirector).
static var showing: bool = false
## It has played since the game launched.
static var played: bool = false

const LENGTH := 4.0
const FADE_IN := 0.35
const TICKS_AT := [0.35, 1.0]
const TITLE_FROM := 1.15
const TITLE_TO := 2.35
const MARKS_FROM := 2.4
const MARKS_TO := 3.0
const TAGLINE_AT := 2.9
const FADE_OUT := 0.6
const SKIP_FADE := 0.25

var _t: float = 0.0
var _open: bool = false
var _out: float = -1.0
var _sounds: Array = []


## Whether it should play now: once per launch, not in tests or captures.
static func wanted() -> bool:
	return not played and not StoryScene.auto_skip and OS.get_cmdline_user_args().is_empty()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


## Plays it and returns when it's over.
func play() -> void:
	played = true
	showing = true
	_open = true
	_t = 0.0
	_out = -1.0
	_sounds = [false, false, false]
	visible = true
	modulate.a = 1.0
	await finished


func is_open() -> bool:
	return _open


func skip() -> void:
	if _open and _out < 0.0:
		_out = _t
		_end_fade(SKIP_FADE)


func _end_fade(time: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, time)
	tw.tween_callback(_finish)


func _finish() -> void:
	if not _open:
		return
	_open = false
	showing = false
	visible = false
	finished.emit()


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		for i in TICKS_AT.size():
			if not _sounds[i] and _t >= TICKS_AT[i]:
				_sounds[i] = true
				audio.sfx("sfx/watch_tick", 1.0, -4.0 if i == 0 else -7.0)
		if not _sounds[2] and _t >= MARKS_FROM:
			_sounds[2] = true
			audio.sfx("sfx/slip_scrape", 1.9, -10.0)
	if _out < 0.0 and _t >= LENGTH - FADE_OUT:
		_out = _t
		_end_fade(FADE_OUT)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree():
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		skip()
		get_viewport().set_input_as_handled()


func _k() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.7, 1.8)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.028, 0.026))
	var k := _k()
	var a := clampf(_t / FADE_IN, 0.0, 1.0)
	var c := size * 0.5
	# Old Tally in the dark, growing out of the night behind the title.
	var ma := clampf((_t - 0.3) / 1.6, 0.0, 1.0)
	if ma > 0.0:
		var hy := size.y
		var ridge := PackedVector2Array([Vector2(0, hy), Vector2(0, hy * 0.78), Vector2(size.x * 0.16, hy * 0.7), Vector2(size.x * 0.3, hy * 0.74), Vector2(size.x * 0.43, hy * 0.6), Vector2(size.x * 0.5, hy * 0.5), Vector2(size.x * 0.56, hy * 0.58), Vector2(size.x * 0.64, hy * 0.55), Vector2(size.x * 0.78, hy * 0.7), Vector2(size.x * 0.9, hy * 0.66), Vector2(size.x, hy * 0.74), Vector2(size.x, hy)])
		draw_colored_polygon(ridge, Color(0.075, 0.068, 0.075, ma))
		var snow := PackedVector2Array([Vector2(size.x * 0.455, hy * 0.565), Vector2(size.x * 0.5, hy * 0.5), Vector2(size.x * 0.535, hy * 0.545), Vector2(size.x * 0.51, hy * 0.535), Vector2(size.x * 0.49, hy * 0.555)])
		draw_colored_polygon(snow, Color(0.16, 0.15, 0.17, ma))
	# Nana's watch, ticking.
	var wc := c + Vector2(0, -130.0 * k)
	var r := 50.0 * k
	var wa := a * (1.0 - 0.35 * clampf((_t - TITLE_FROM) / 0.8, 0.0, 1.0))
	draw_circle(wc, r * 1.12, Color("8a6a35", wa))
	draw_circle(wc, r, Color("e9dfc8", wa))
	draw_arc(wc, r * 1.12, 0, TAU, 48, Color("c9a35a", wa), 2.0 * k, true)
	for i in 12:
		var ang := TAU * i / 12.0
		draw_line(wc + Vector2.from_angle(ang) * r * 0.82, wc + Vector2.from_angle(ang) * r * 0.92, Color("3b2f25", wa), 1.5 * k)
	var steps := floori(_t / 0.65)
	var sec := -PI * 0.5 + TAU * steps / 60.0
	draw_line(wc, wc + Vector2.from_angle(-PI * 0.5 + TAU * 0.83) * r * 0.5, Color("2b2b2b", wa), 2.5 * k)
	draw_line(wc, wc + Vector2.from_angle(-PI * 0.5 + TAU * 0.06) * r * 0.72, Color("2b2b2b", wa), 2.0 * k)
	draw_line(wc, wc + Vector2.from_angle(sec) * r * 0.8, Color(UIStyle.BURNT, wa), 1.5 * k)
	draw_circle(wc, 2.5 * k, Color("2b2b2b", wa))
	# A crack across the glass.
	draw_polyline(PackedVector2Array([wc + Vector2(-r * 0.55, -r * 0.2), wc + Vector2(-r * 0.1, r * 0.05), wc + Vector2(r * 0.25, r * 0.5)]), Color(1, 1, 1, 0.55 * wa), 1.0 * k, true)
	# The title, chalked in letter by letter.
	var f := UIStyle.display_font(900)
	var fs := int(64 * k)
	var title := LoreText.GAME_TITLE
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var marks_w := fs * 0.62 * (0.3 * 4.0)
	var x0 := c.x - (tw + 18.0 * k + marks_w) * 0.5
	var base := c.y + 22.0 * k
	var p := clampf((_t - TITLE_FROM) / (TITLE_TO - TITLE_FROM), 0.0, 1.0)
	var n := int(round(p * title.length()))
	if n > 0:
		var shown := title.substr(0, n)
		draw_string_outline(f, Vector2(x0, base + 4.0 * k), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.5))
		draw_string(f, Vector2(x0, base), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIStyle.CREAM, 0.95))
	# Then the tally marks, one stroke at a time.
	var m := clampf((_t - MARKS_FROM) / (MARKS_TO - MARKS_FROM), 0.0, 1.0)
	var strokes := int(floor(m * 5.0 + 0.001))
	if m > 0.0:
		StoryArt.draw_tally(self, Vector2(x0 + tw + 18.0 * k, base - fs * 0.34), fs * 0.62, k, strokes)
	# The tagline.
	var ta := clampf((_t - TAGLINE_AT) / 0.4, 0.0, 1.0)
	if ta > 0.0:
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(c.x, base + 44.0 * k), LoreText.TAGLINE, int(15 * k), Color(UIStyle.SANDSTONE_LIGHT, 0.85 * ta))
