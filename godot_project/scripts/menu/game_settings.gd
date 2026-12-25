class_name GameSettings
extends RefCounted
## Player settings that outlive a run: music and sound-effect volume,
## screen brightness, graphics quality (GraphicsQuality), and the display:
## windowed, borderless or fullscreen, and the window size. Saved to
## user://settings.cfg and applied to the audio buses (Music, and SFX which
## Ambience sends into; AudioManager makes them), the brightness layer
## (GameShell) and the renderer.
##
## Volumes are 0..1 on the slider and mapped to decibels, so half way
## sounds about half as loud. Brightness 1.0 means unchanged.

const PATH := "user://settings.cfg"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const AMBIENCE_BUS := &"Ambience"
const VOICE_BUS := &"Voice"
const MASTER_BUS := &"Master"
## Text size steps (Settings): how much the small text grows (hints,
## tooltips, story text).
const TEXT_SIZE_NAMES: Array[String] = ["Normal", "Large", "Larger"]
const TEXT_SCALES: Array[float] = [1.0, 1.15, 1.3]
const BRIGHTNESS_MIN := 0.6
const BRIGHTNESS_MAX := 1.6

## Display modes, in the order the Settings row steps through them.
enum Display { WINDOWED, BORDERLESS, FULLSCREEN }
const DISPLAY_NAMES: Array[String] = ["Windowed", "Borderless", "Fullscreen"]
## Window sizes offered in windowed mode (16:9 first, the common ones).
## Sizes bigger than the screen are left out when the screen size is known.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800),
	Vector2i(3840, 2160),
]
const DEFAULT_RESOLUTION := Vector2i(1280, 720)

## Emitted after any setting changes (the brightness layer listens).
static var on_changed := Callable()

static var master_volume: float = 1.0
static var music_volume: float = 0.7
static var sfx_volume: float = 0.8
static var ambience_volume: float = 0.8
static var voice_volume: float = 0.9
## Index into TEXT_SCALES.
static var text_size: int = 0
## Camera shake on slips and falls (FollowCamera.shake).
static var screen_shake: bool = true
## Softer flashes and glows (card flashes, combo flashes).
static var reduce_flashes: bool = false
## Colour-blind help (v0.2): shapes beside outcome words (PERFECT, SLIP,
## FALL...) and patterns on the Grip and Stamina bars (ColourMarks).
static var colour_blind: bool = false
## The frame-rate counter in the top right corner (FpsCounter; F3 toggles it).
static var show_fps: bool = false
## Spoken lines (VoiceDirector): 0 off, 1 recorded only, 2 recorded plus
## the computer's own voice for lines not recorded yet.
static var voices: int = 2
const VOICES_NAMES: Array[String] = ["Off", "Recorded only", "With placeholders"]
## The morning at the inn before each run (RunOpening.Mode): Auto (in full
## on the first runs and special mornings, short otherwise), Full, Short, Off.
static var run_opening: int = 0
## Jeff's lines over the climber (JeffBark), Orange's ask 24 Dec 2026:
## his voice and his speech bubbles, each on or off.
static var jeff_voice: bool = true
static var jeff_bubbles: bool = true
## Route hints on the pitch screen at Grade 0 (H shows a good line).
static var route_hints: bool = true
static var brightness: float = 1.0
## GraphicsQuality.Level: Low, Medium or High.
static var graphics: int = GraphicsQuality.DEFAULT
## Display: windowed, borderless (fills the screen) or fullscreen.
static var display: int = Display.WINDOWED
## Window size in windowed mode.
static var resolution: Vector2i = DEFAULT_RESOLUTION
## Keyword tooltips on cards (CardTips).
static var card_tips: bool = true
## Climb panels the player minimised ("ahead", "preview"); they stay so.
static var collapsed_panels: PackedStringArray = []
static var _loaded: bool = false
## Where to save; tests point this somewhere else.
static var path: String = PATH


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	_loaded = true
	if cfg.load(path) != OK:
		apply()
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience", ambience_volume)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice", voice_volume)), 0.0, 1.0)
	text_size = clampi(int(cfg.get_value("ui", "text_size", text_size)), 0, TEXT_SCALES.size() - 1)
	screen_shake = bool(cfg.get_value("ui", "screen_shake", screen_shake))
	reduce_flashes = bool(cfg.get_value("ui", "reduce_flashes", reduce_flashes))
	colour_blind = bool(cfg.get_value("ui", "colour_blind", colour_blind))
	show_fps = bool(cfg.get_value("ui", "show_fps", show_fps))
	voices = clampi(int(cfg.get_value("audio", "voices", voices)), 0, VOICES_NAMES.size() - 1)
	run_opening = clampi(int(cfg.get_value("ui", "run_opening", run_opening)), 0, RunOpening.MODE_NAMES.size() - 1)
	jeff_voice = bool(cfg.get_value("audio", "jeff_voice", jeff_voice))
	jeff_bubbles = bool(cfg.get_value("ui", "jeff_bubbles", jeff_bubbles))
	route_hints = bool(cfg.get_value("ui", "route_hints", route_hints))
	brightness = clampf(float(cfg.get_value("video", "brightness", brightness)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	graphics = clampi(int(cfg.get_value("video", "graphics", graphics)), 0, GraphicsQuality.NAMES.size() - 1)
	display = clampi(int(cfg.get_value("video", "display", display)), 0, DISPLAY_NAMES.size() - 1)
	resolution = parse_resolution(String(cfg.get_value("video", "resolution", resolution_text(resolution))))
	card_tips = bool(cfg.get_value("ui", "card_tips", card_tips))
	collapsed_panels = PackedStringArray(cfg.get_value("ui", "collapsed_panels", collapsed_panels))
	KeyBindings.load_from(cfg)
	apply()


static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "ambience", ambience_volume)
	cfg.set_value("audio", "voice", voice_volume)
	cfg.set_value("ui", "text_size", text_size)
	cfg.set_value("ui", "screen_shake", screen_shake)
	cfg.set_value("ui", "reduce_flashes", reduce_flashes)
	cfg.set_value("ui", "colour_blind", colour_blind)
	cfg.set_value("ui", "show_fps", show_fps)
	cfg.set_value("audio", "voices", voices)
	cfg.set_value("ui", "run_opening", run_opening)
	cfg.set_value("audio", "jeff_voice", jeff_voice)
	cfg.set_value("ui", "jeff_bubbles", jeff_bubbles)
	cfg.set_value("ui", "route_hints", route_hints)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("video", "graphics", graphics)
	cfg.set_value("video", "display", display)
	cfg.set_value("video", "resolution", resolution_text(resolution))
	cfg.set_value("ui", "card_tips", card_tips)
	cfg.set_value("ui", "collapsed_panels", collapsed_panels)
	KeyBindings.save_to(cfg)
	cfg.save(path)


static func reset_to_defaults() -> void:
	master_volume = 1.0
	music_volume = 0.7
	sfx_volume = 0.8
	ambience_volume = 0.8
	voice_volume = 0.9
	text_size = 0
	screen_shake = true
	reduce_flashes = false
	colour_blind = false
	show_fps = false
	voices = 2
	run_opening = 0
	jeff_voice = true
	jeff_bubbles = true
	route_hints = true
	brightness = 1.0
	graphics = GraphicsQuality.DEFAULT
	display = Display.WINDOWED
	resolution = DEFAULT_RESOLUTION
	card_tips = true
	collapsed_panels = PackedStringArray()
	apply()


static func set_music(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_sfx(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_master(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_ambience(v: float) -> void:
	ambience_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_voice(v: float) -> void:
	voice_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_text_size(i: int) -> void:
	text_size = clampi(i, 0, TEXT_SCALES.size() - 1)
	apply()


static func set_screen_shake(on: bool) -> void:
	screen_shake = on
	apply()


static func set_jeff_voice(on: bool) -> void:
	jeff_voice = on


static func set_jeff_bubbles(on: bool) -> void:
	jeff_bubbles = on


static func set_route_hints(on: bool) -> void:
	route_hints = on


static func set_run_opening(mode: int) -> void:
	run_opening = clampi(mode, 0, RunOpening.MODE_NAMES.size() - 1)


static func set_voices(mode: int) -> void:
	voices = clampi(mode, 0, VOICES_NAMES.size() - 1)
	apply()


static func set_reduce_flashes(on: bool) -> void:
	reduce_flashes = on
	apply()


static func set_colour_blind(on: bool) -> void:
	colour_blind = on
	apply()
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		# Bars and panels already on screen redraw with or without patterns.
		tree.call_group(&"colour_listeners", &"queue_redraw")


static func set_show_fps(on: bool) -> void:
	show_fps = on
	apply()


## How much small text grows (1.0, 1.15 or 1.3).
static func text_scale() -> float:
	return TEXT_SCALES[clampi(text_size, 0, TEXT_SCALES.size() - 1)]


static func set_brightness(v: float) -> void:
	brightness = clampf(v, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	apply()


static func set_graphics(level: int) -> void:
	graphics = clampi(level, 0, GraphicsQuality.NAMES.size() - 1)
	apply()


## Card tooltips on or off (Settings, or "Don't show" on a tooltip).
static func set_card_tips(on: bool) -> void:
	card_tips = on
	apply()


static func is_panel_collapsed(key: String) -> bool:
	return key in collapsed_panels


## Remembers a minimised climb panel and saves at once (it changes mid-run).
static func set_panel_collapsed(key: String, on: bool) -> void:
	var list := Array(collapsed_panels)
	list.erase(key)
	if on:
		list.append(key)
	collapsed_panels = PackedStringArray(list)
	save_settings()


static func set_display(mode: int) -> void:
	display = clampi(mode, 0, DISPLAY_NAMES.size() - 1)
	apply()


static func set_resolution(p_size: Vector2i) -> void:
	resolution = p_size
	apply()


## F11: fullscreen and back to a window (whatever window mode came before).
static func toggle_fullscreen() -> void:
	set_display(Display.WINDOWED if display != Display.WINDOWED else Display.FULLSCREEN)
	save_settings()


static func display_name(mode: int) -> String:
	return DISPLAY_NAMES[clampi(mode, 0, DISPLAY_NAMES.size() - 1)]


## The window sizes that fit this screen (all of them when the screen size
## is unknown, as in headless runs). Always holds at least the default.
static func resolutions() -> Array[Vector2i]:
	var screen := screen_size()
	var out: Array[Vector2i] = []
	for r in RESOLUTIONS:
		if screen.x <= 0 or (r.x <= screen.x and r.y <= screen.y):
			out.append(r)
	if out.is_empty():
		out.append(DEFAULT_RESOLUTION)
	return out


## Index of the current window size in [method resolutions] (the nearest
## smaller one when the saved size isn't offered on this screen).
static func resolution_index() -> int:
	var list := resolutions()
	var best := 0
	for i in list.size():
		if list[i].x <= resolution.x and list[i].y <= resolution.y:
			best = i
	return best


static func resolution_text(r: Vector2i) -> String:
	return "%dx%d" % [r.x, r.y]


## "1920x1080" to a size; anything unreadable gives the default.
static func parse_resolution(text: String) -> Vector2i:
	var parts := text.to_lower().replace(" ", "").split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return DEFAULT_RESOLUTION
	var r := Vector2i(int(parts[0]), int(parts[1]))
	if r.x < 640 or r.y < 360 or r.x > 7680 or r.y > 4320:
		return DEFAULT_RESOLUTION
	return r


## How the Resolution row reads: the window size, or the screen's size when
## the game fills the screen.
static func resolution_label() -> String:
	if display != Display.WINDOWED:
		var s := screen_size()
		return "Screen size" if s.x <= 0 else "%d × %d" % [s.x, s.y]
	return "%d × %d" % [resolution.x, resolution.y]


static func screen_size() -> Vector2i:
	if not _can_change_window():
		return Vector2i.ZERO
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## Pushes the values to the audio buses and tells listeners.
static func apply() -> void:
	AudioManager.ensure_buses()
	_set_master(master_volume)
	_set_bus(MUSIC_BUS, music_volume)
	_set_bus(SFX_BUS, sfx_volume)
	_set_bus(AMBIENCE_BUS, ambience_volume)
	_set_bus(VOICE_BUS, voice_volume)
	_apply_graphics()
	_apply_window()
	if on_changed.is_valid():
		on_changed.call()


## Renderer settings, then any scene that draws effects rebuilds them
## (nodes in the "graphics_listeners" group with on_graphics_changed()).
static var _applied_graphics: int = -1


static func _apply_graphics() -> void:
	if graphics == _applied_graphics:
		return
	_applied_graphics = graphics
	GraphicsQuality.apply(graphics)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group(&"graphics_listeners", &"on_graphics_changed")


## Window mode and size. Skipped where there is no real window (headless
## tests, the game running inside the editor's own window).
static var _applied_display: int = -1
static var _applied_resolution: Vector2i = Vector2i.ZERO


static func _apply_window() -> void:
	if display == _applied_display and (display != Display.WINDOWED or resolution == _applied_resolution):
		return
	_applied_display = display
	_applied_resolution = resolution
	if not _can_change_window():
		return
	match display:
		Display.FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		Display.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var screen := screen_size()
			var want := resolution
			if screen.x > 0:
				want = Vector2i(mini(want.x, screen.x), mini(want.y, screen.y))
			DisplayServer.window_set_size(want)
			if screen.x > 0:
				var origin := DisplayServer.screen_get_position(DisplayServer.window_get_current_screen())
				DisplayServer.window_set_position(origin + (screen - want) / 2)


static func _can_change_window() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if Engine.is_embedded_in_editor():
		return false
	return true


static func _set_bus(bus: StringName, volume: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, volume <= 0.001)
	AudioServer.set_bus_volume_db(i, volume_to_db(volume))


## The Master bus: full volume is 0 dB, as Godot starts it.
static func _set_master(volume: float) -> void:
	var i := AudioServer.get_bus_index(MASTER_BUS)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, volume <= 0.001)
	AudioServer.set_bus_volume_db(i, volume_to_db(volume))


## Slider value (0..1) to decibels: a perceptual curve, -60 dB near zero.
static func volume_to_db(volume: float) -> float:
	if volume <= 0.001:
		return -80.0
	return linear_to_db(pow(volume, 2.0))


static func percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)
