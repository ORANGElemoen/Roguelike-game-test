class_name LoadingScreen
extends CanvasLayer
## The loading screen between screens: Start run, Load save, the guided
## climb, going into a climb and coming back to the mountain. A painting
## fills the screen (the act's backdrop before a climb, a loading picture or
## the key art when a run starts, the main menu's painting if none is saved),
## with where you're going, a line of story or a tip, and a progress bar.
##
## The bar shows real progress, not a timer:
##   1. Files: the scene and everything it uses load on threads
##      (ResourceLoader.load_threaded_request), and the bar follows
##      load_threaded_get_status's progress. Files already in memory skip this.
##   2. Setup steps: building the mountain or the climb, then drawing its
##      first frame (where the graphics card prepares its shaders). Each step
##      moves the bar on when it has really finished.
## Under the bar: the step under way, the time taken so far, and, once this
## kind of load has been timed before (user://load_times.cfg), about how long
## is left, from how long it took last time.
##
## It only shows when it's worth it: when files have to load, or this kind
## of load took longer than SHOW_IF_SLOWER_MS last time, or the caller asks
## (the first climb of each act, for its backdrop). Otherwise everything
## happens exactly as fast as before and nothing is drawn.
##
##   loading.begin(&"climb", "ACT II · SECTION 3", "The Pale Couloir", line, picture, [path], 2)
##   var files := await loading.load_files()
##   await loading.run_step("Setting up the climb", build_it)
##   await loading.frame_step("Drawing the climb")
##   await loading.finish()

const TIMES_PATH := "user://load_times.cfg"
## A load that took less than this last time (and has no files to read)
## doesn't show the screen.
const SHOW_IF_SLOWER_MS := 250
## Share of the bar for the files when there are files to load.
const FILES_WEIGHT := 0.6
const FADE_IN := 0.12
const FADE_OUT := 0.22

## Lines under the title: tips and bits of story, one per load, in turn.
## Tips repeat the rules on the How to play pages.
const LINES := [
	"Grip and Stamina carry from one section to the next. Momentum and the multiplier start fresh every climb.",
	"Old Tally moves in the night. No two mountains are the same.",
	"Cards in the passive row resolve strictly from left to right, so their order matters.",
	"Miss a section's points target and you still top out, but you slip near the top and lose Grip.",
	LoreText.TRADER_GREETING,
	"Up to two cards per decision window: drag one onto the climb, or press its key twice.",
	"Old Tally doesn't kill anyone. It sends them down.",
	"Take a card you already have and you can merge it into its stronger + version.",
	"Press F during a climb to skip ahead to the next choice, and Space to change the speed.",
	"The run saves itself at every stop on the map.",
]

## The same for v0.3's pitches (until 27 Dec 2026 a v0.3 run showed the
## v0.2 tips above, about rules and keys it doesn't have).
const PITCH_LINES := [
	"Grip carries from one pitch to the next, so a pitch that costs a lot of it costs the next one too.",
	"Old Tally moves in the night. No two mountains are the same.",
	"Gear fires left to right on every move. Additions go further when they sit before a multiplier.",
	"Flow rises with every move in a turn, so save your biggest move for last.",
	LoreText.TRADER_GREETING,
	"Brace blocks the mountain's hit at the end of the turn. Look top right to see what's coming.",
	"Old Tally doesn't kill anyone. It sends them down.",
	"Take a card you already have and it becomes its stronger + version.",
	"A move that matches the rock Jeff is on climbs half as far again.",
	"Right-click any card to read what every word on it means.",
	"The Map button works mid-climb too. See what's ahead before you spend your Grip.",
	"View upgrades in your deck shows what every card would become.",
	"The run saves itself at every stop on the map.",
]

## Off for checks that need nothing on screen (on by default).
static var enabled: bool = true
## kind -> how long it took last time, in ms (kept in TIMES_PATH).
static var _times: Dictionary = {}
static var _times_loaded: bool = false
static var _line_index: int = -1

var kind: StringName = &""
var kicker_text: String = ""
var title_text: String = ""
var line_text: String = ""
## The painting (null = the main menu's painting).
var picture: Texture2D = null
## A wide painting behind a tall (portrait) [member picture], which then
## shows whole in a frame on the right instead of cropped to fill the screen.
## Null = the main menu's painting.
var backdrop: Texture2D = null
## The step under way, under the bar.
var stage_text: String = ""
## 0 to 1, what the bar shows.
var progress: float = 0.0
## True while the screen is up for this load.
var showing: bool = false

var _files: Array[String] = []
var _has_files: bool = false
var _file_progress: float = 0.0
var _step_count: int = 0
var _steps_done: int = 0
var _start_ms: int = 0
var _expected_ms: int = 0
var _active: bool = false
var _view: LoadingView
var _tween: Tween


func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_view = LoadingView.new()
	_view.screen = self
	add_child(_view)


## The next line of [constant LINES] (or [constant PITCH_LINES]).
static func next_line() -> String:
	var lines := PITCH_LINES if ExpeditionGame.use_pitch else LINES
	_line_index = (_line_index + 1) % lines.size()
	return lines[_line_index]


## How long a load of [param p_kind] took last time, in ms (0 = never timed).
static func last_time(p_kind: StringName) -> int:
	_load_times()
	return int(_times.get(String(p_kind), 0))


## Starts a load. [param files] are the resources to read on threads;
## [param steps] counts the run_step and frame_step calls to come. With
## [param force] the screen shows even when the load will be quick.
func begin(p_kind: StringName, p_kicker: String, p_title: String, p_line: String, p_picture: Texture2D, files: Array[String], steps: int, force: bool = false) -> void:
	_load_times()
	kind = p_kind
	kicker_text = p_kicker
	title_text = p_title
	line_text = p_line
	picture = p_picture
	backdrop = null
	_files = files.duplicate()
	_has_files = false
	for f in _files:
		if not ResourceLoader.has_cached(f):
			_has_files = true
	_file_progress = 0.0
	_step_count = maxi(steps, 0)
	_steps_done = 0
	_start_ms = Time.get_ticks_msec()
	_expected_ms = int(_times.get(String(kind), 0))
	_active = true
	stage_text = "Loading files" if _has_files else ""
	_update()
	_set_showing(enabled and (force or _has_files or _expected_ms > SHOW_IF_SLOWER_MS))


## Reads the files given to begin() on threads, moving the bar as they load.
## Returns path → Resource.
func load_files() -> Dictionary:
	var out := {}
	for f in _files:
		if ResourceLoader.has_cached(f):
			out[f] = load(f)
		elif ResourceLoader.load_threaded_request(f, "", true) != OK:
			out[f] = load(f)
	while true:
		var total := 0.0
		var waiting := false
		for f in _files:
			if out.has(f):
				total += 1.0
				continue
			var status_progress := []
			match ResourceLoader.load_threaded_get_status(f, status_progress):
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					waiting = true
					total += float(status_progress[0]) if not status_progress.is_empty() else 0.0
				ResourceLoader.THREAD_LOAD_LOADED:
					out[f] = ResourceLoader.load_threaded_get(f)
					total += 1.0
				_:
					# Failed or unknown: read it the ordinary way.
					out[f] = load(f)
					total += 1.0
		_file_progress = total / float(_files.size()) if not _files.is_empty() else 1.0
		_update()
		if not waiting:
			break
		await get_tree().process_frame
	_file_progress = 1.0
	_update()
	return out


## Runs [param work] (a setup step that blocks the game while it runs) with
## [param label] under the bar. The label is drawn first, so it's on screen
## during the step.
func run_step(label: String, work: Callable) -> void:
	stage_text = label
	_update()
	if showing:
		await _drawn()
	work.call()
	_steps_done += 1
	_update()


## Waits for the new screen to draw its first frame under the loading screen
## (the graphics card prepares the scene's shaders then), with [param label]
## under the bar.
func frame_step(label: String) -> void:
	stage_text = label
	_update()
	if showing:
		await _drawn()
		await _drawn()
	_steps_done += 1
	_update()


## Ends the load: records how long it took and fades the screen out (the
## new screen takes input at once, under the fade).
func finish() -> void:
	if not _active:
		return
	_active = false
	_file_progress = 1.0
	_steps_done = _step_count
	stage_text = "Ready"
	_update()
	var ms := Time.get_ticks_msec() - _start_ms
	_times[String(kind)] = ms
	_save_times()
	if showing:
		await _drawn()  # the full bar is seen
		_set_showing(false)


## Time taken so far, in seconds.
func elapsed() -> float:
	return float(Time.get_ticks_msec() - _start_ms) / 1000.0 if _active or showing else 0.0


## About how long is left, from last time (seconds), or -1 when unknown.
func expected_left() -> float:
	if _expected_ms <= 0 or not _active:
		return -1.0
	return maxf(0.0, float(_expected_ms) / 1000.0 - elapsed())


func is_showing() -> bool:
	return showing


## True from begin() until the screen has started to fade out.
func is_busy() -> bool:
	return _active or showing


func _update() -> void:
	var files_part := FILES_WEIGHT if _has_files else 0.0
	var steps_part := 1.0 - files_part
	var p := files_part * _file_progress
	if _step_count > 0:
		p += steps_part * float(_steps_done) / float(_step_count)
	elif not _has_files:
		p = 1.0 if not _active else 0.0
	progress = clampf(p, 0.0, 1.0)
	if _view != null:
		_view.queue_redraw()


func _set_showing(on: bool) -> void:
	if on == showing:
		return
	showing = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _view == null:
		visible = on
		return
	if on:
		if not visible:
			_view.modulate.a = 0.0
		visible = true
		_view.mouse_filter = Control.MOUSE_FILTER_STOP
		_tween = create_tween()
		_tween.tween_property(_view, "modulate:a", 1.0, FADE_IN)
	else:
		# Clicks go through while it fades.
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tween = create_tween()
		_tween.tween_property(_view, "modulate:a", 0.0, FADE_OUT)
		_tween.tween_callback(func() -> void:
			if not showing:
				visible = false)


## One frame drawn (process_frame twice: the first can come before the draw).
func _drawn() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


static func _load_times() -> void:
	if _times_loaded:
		return
	_times_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(TIMES_PATH) == OK:
		if cfg.has_section("times"):
			for k in cfg.get_section_keys("times"):
				_times[k] = int(cfg.get_value("times", k, 0))


static func _save_times() -> void:
	var cfg := ConfigFile.new()
	for k in _times:
		cfg.set_value("times", k, _times[k])
	cfg.save(TIMES_PATH)


## What the loading screen draws.
class LoadingView:
	extends Control

	var screen: LoadingScreen

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		modulate.a = 0.0

	func _process(_delta: float) -> void:
		if screen != null and screen.showing:
			queue_redraw()  # the time ticks on

	func _draw() -> void:
		if screen == null:
			return
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("140d0a"))
		var tall := screen.picture != null and screen.picture.get_width() < screen.picture.get_height()
		if screen.picture != null and not tall:
			ScreenArt.draw_backdrop(self, screen.picture, r, 1.0, 0.12)
		elif screen.backdrop != null:
			ScreenArt.draw_backdrop(self, screen.backdrop, r, 1.0, 0.45 if tall else 0.12)
		else:
			_draw_menu_painting(r, 0.45 if tall else 0.25)
		# Dark band at the bottom for the words and the bar.
		var band_h := minf(340.0, r.size.y * 0.45)
		UIStyle.draw_vgradient(self, Rect2(Vector2(0, r.size.y - band_h), Vector2(r.size.x, band_h)), Color(0.04, 0.02, 0.02, 0.0), Color(0.04, 0.02, 0.02, 0.9))
		var x := clampf(r.size.x * 0.05, 32.0, 96.0)
		var w := r.size.x - 2.0 * x
		var bar_y := r.size.y - clampf(r.size.y * 0.075, 44.0, 84.0)
		# A tall painting stands whole in a frame on the right, above the bar;
		# the words keep to its left.
		var text_w := w
		if tall:
			var frame := _portrait_frame(r, x, bar_y)
			_draw_portrait(screen.picture, frame)
			text_w = maxf(240.0, frame.position.x - x - 40.0)
		# Kicker, title and line, bottom left.
		var line_w := minf(text_w, 1000.0)
		var line_h := UIStyle.text_height(screen.line_text, UIStyle.body_bold(), 19, line_w) if screen.line_text != "" else 0.0
		var y := bar_y - 46.0 - line_h
		if screen.line_text != "":
			draw_multiline_string(UIStyle.body_bold(), Vector2(x, y + 19), screen.line_text, HORIZONTAL_ALIGNMENT_LEFT, line_w, 19, -1, UIStyle.CREAM_DIM)
		y -= 14.0
		if screen.title_text != "":
			draw_string_outline(UIStyle.display_font(800), Vector2(x, y), screen.title_text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 48, 6, Color(0.05, 0.03, 0.02, 0.8))
			draw_string(UIStyle.display_font(800), Vector2(x, y), screen.title_text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 48, UIStyle.CREAM)
			y -= 58.0
		if screen.kicker_text != "":
			draw_string(UIStyle.body_heavy(), Vector2(x, y), screen.kicker_text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 15, UIStyle.SANDSTONE_LIGHT)
		# The bar.
		var track := Rect2(Vector2(x, bar_y), Vector2(w, 12))
		draw_style_box(UIStyle.box(Color(0.06, 0.04, 0.03, 0.85), 6, Color(UIStyle.EDGE, 0.95), 1), track.grow(3))
		var fill_w := track.size.x * screen.progress
		if fill_w > 1.0:
			var fill := Rect2(track.position, Vector2(fill_w, track.size.y))
			draw_style_box(UIStyle.box(UIStyle.BURNT, 5), fill)
			UIStyle.draw_vgradient(self, Rect2(fill.position + Vector2(2, 1), Vector2(maxf(0.0, fill.size.x - 4), 4)), Color(1, 0.9, 0.7, 0.35), Color(1, 0.9, 0.7, 0.0))
		# Under the bar: the step on the left, percent and time on the right.
		var under_y := bar_y + 34.0
		draw_string(UIStyle.body_bold(), Vector2(x, under_y), screen.stage_text, HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, 16, UIStyle.CREAM_DIM)
		var t := "%d%%   ·   %.1f s" % [roundi(screen.progress * 100.0), screen.elapsed()]
		var left := screen.expected_left()
		if left > 0.05:
			t += "   ·   about %.1f s left" % left
		draw_string(UIStyle.body_bold(), Vector2(x, under_y), t, HORIZONTAL_ALIGNMENT_RIGHT, w, 16, UIStyle.CREAM)

	## The main menu's painting, flat, darkened by [param shade].
	func _draw_menu_painting(r: Rect2, shade: float) -> void:
		for t in ScreenArt.menu_layers():
			ScreenArt.draw_backdrop(self, t, r, 1.0, 0.0, 0.5)
		draw_rect(r, Color(0.05, 0.03, 0.03, shade))

	## Where a tall painting stands: right of centre, from near the top to
	## just above the bar, at its own shape.
	func _portrait_frame(r: Rect2, margin: float, bar_y: float) -> Rect2:
		var top := clampf(r.size.y * 0.06, 24.0, 64.0)
		var h := maxf(120.0, bar_y - 40.0 - top)
		var aspect := float(screen.picture.get_width()) / float(screen.picture.get_height())
		var w := minf(h * aspect, r.size.x * 0.42)
		h = w / aspect
		return Rect2(Vector2(r.size.x - margin - w, top), Vector2(w, h))

	func _draw_portrait(tex: Texture2D, frame: Rect2) -> void:
		# Soft drop shadow, then the frame and the painting.
		draw_rect(Rect2(frame.position + Vector2(10, 14), frame.size + Vector2(10, 10)), Color(0, 0, 0, 0.4))
		UIStyle.draw_panel(self, frame.grow(10), 12, UIStyle.CHARCOAL)
		draw_texture_rect(tex, frame, false)
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 4, Color(UIStyle.EDGE, 0.95), 2), frame)
