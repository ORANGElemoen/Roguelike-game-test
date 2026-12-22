class_name GameSettings
extends RefCounted
## Player settings that outlive a run: music and sound-effect volume,
## screen brightness and graphics quality (GraphicsQuality). Saved to
## user://settings.cfg and applied to the audio buses (Music, and SFX which
## Ambience sends into; AudioManager makes them), the brightness layer
## (GameShell) and the renderer.
##
## Volumes are 0..1 on the slider and mapped to decibels, so half way
## sounds about half as loud. Brightness 1.0 means unchanged.

const PATH := "user://settings.cfg"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const BRIGHTNESS_MIN := 0.6
const BRIGHTNESS_MAX := 1.6

## Emitted after any setting changes (the brightness layer listens).
static var on_changed := Callable()

static var music_volume: float = 0.7
static var sfx_volume: float = 0.8
static var brightness: float = 1.0
## GraphicsQuality.Level: Low, Medium or High.
static var graphics: int = GraphicsQuality.DEFAULT
static var _loaded: bool = false
## Where to save; tests point this somewhere else.
static var path: String = PATH


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	_loaded = true
	if cfg.load(path) != OK:
		apply()
		return
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	brightness = clampf(float(cfg.get_value("video", "brightness", brightness)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	graphics = clampi(int(cfg.get_value("video", "graphics", graphics)), 0, GraphicsQuality.NAMES.size() - 1)
	apply()


static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("video", "graphics", graphics)
	cfg.save(path)


static func reset_to_defaults() -> void:
	music_volume = 0.7
	sfx_volume = 0.8
	brightness = 1.0
	graphics = GraphicsQuality.DEFAULT
	apply()


static func set_music(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_sfx(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	apply()


static func set_brightness(v: float) -> void:
	brightness = clampf(v, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	apply()


static func set_graphics(level: int) -> void:
	graphics = clampi(level, 0, GraphicsQuality.NAMES.size() - 1)
	apply()


## Pushes the values to the audio buses and tells listeners.
static func apply() -> void:
	AudioManager.ensure_buses()
	_set_bus(MUSIC_BUS, music_volume)
	_set_bus(SFX_BUS, sfx_volume)
	_apply_graphics()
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


static func _set_bus(bus: StringName, volume: float) -> void:
	var i := AudioServer.get_bus_index(bus)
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
