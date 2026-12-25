class_name SettingsPanel
extends MenuPanel
## Settings, in two columns (polish item 4, 23 Dec 2026).
##
## Left, Sound: Master, Music, Sound effects, Ambience and Voices volume.
## Left, Comfort: Text size (hints, tooltips and story text grow), Screen
## shake on or off, Reduce flashes, Colour-blind help (ColourMarks), Card
## tooltips.
## Right, Picture: Brightness with its test picture, Graphics (Low, Medium,
## High, see GraphicsQuality), Display (Windowed, Borderless, Fullscreen;
## F11 also toggles fullscreen), Resolution (the window size, greyed
## while the game fills the screen) and Frame rate (the counter; F3 too).
## Named choices are ◀ ▶ pickers; volumes and brightness are sliders.
## Controls opens ControlsPanel: rebinding keys and the controller check.
## Changes apply at once and save when the panel closes.
##
## Keys: ↑ ↓ choose a row, ← → change it, Enter on a button, Esc closes.

var master: SettingSlider
var music: SettingSlider
var sfx: SettingSlider
var ambience: SettingSlider
var voices: SettingSlider
## The morning at the inn before each run (RunOpening).
var run_opening: SettingSlider
## Jeff's lines while climbing: his voice, and his speech bubbles.
var jeff_voice: SettingSlider
var jeff_bubbles: SettingSlider
var route_hints: SettingSlider
var voice_mode: SettingSlider
var text_size: SettingSlider
var shake: SettingSlider
var flashes: SettingSlider
var colour_blind: SettingSlider
var tips: SettingSlider
var fps: SettingSlider
var brightness: SettingSlider
var graphics: SettingSlider
var display: SettingSlider
var resolution: SettingSlider
var test: BrightnessTest
var reset_button: MenuPlaque
var controls_button: MenuPlaque
var back_button: MenuPlaque
var controls: ControlsPanel
var _hint: Label
var _headings: Array[Label] = []
var _rows: Array = []
var _focus: int = 0

const COL_W := 500.0
const ROW_STEP := 42.0
const ROW_H := 40.0


func _build() -> void:
	kicker = "OPTIONS"
	title = "SETTINGS"
	panel_size = Vector2(1120, 690)
	for t in ["SOUND", "COMFORT", "PICTURE", "STORY"]:
		_headings.append(UIStyle.label(body, t, 13, UIStyle.GOLD, UIStyle.body_heavy(), 0))
	master = _slider("Master volume", UIStyle.SANDSTONE)
	master.value_changed.connect(func(v: float) -> void: GameSettings.set_master(v))
	music = _slider("Music", UIStyle.SANDSTONE)
	music.value_changed.connect(func(v: float) -> void: GameSettings.set_music(v))
	sfx = _slider("Sound effects", UIStyle.BURNT)
	sfx.value_changed.connect(func(v: float) -> void:
		GameSettings.set_sfx(v))
	ambience = _slider("Ambience", UIStyle.COOL)
	ambience.value_changed.connect(func(v: float) -> void: GameSettings.set_ambience(v))
	voices = _slider("Voices", UIStyle.GOLD)
	voices.value_changed.connect(func(v: float) -> void: GameSettings.set_voice(v))
	voice_mode = _picker("Spoken lines", GameSettings.VOICES_NAMES.size(), func(v: float) -> String: return GameSettings.VOICES_NAMES[clampi(roundi(v), 0, GameSettings.VOICES_NAMES.size() - 1)])
	voice_mode.value_changed.connect(func(v: float) -> void: GameSettings.set_voices(roundi(v)))
	jeff_voice = _picker("Jeff's voice", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	jeff_voice.value_changed.connect(func(v: float) -> void: GameSettings.set_jeff_voice(roundi(v) == 1))
	jeff_bubbles = _picker("Jeff's speech bubbles", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	jeff_bubbles.value_changed.connect(func(v: float) -> void: GameSettings.set_jeff_bubbles(roundi(v) == 1))
	route_hints = _picker("Route hints (Grade 0)", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	route_hints.value_changed.connect(func(v: float) -> void: GameSettings.set_route_hints(roundi(v) == 1))
	text_size = _picker("Text size", GameSettings.TEXT_SIZE_NAMES.size(), func(v: float) -> String: return GameSettings.TEXT_SIZE_NAMES[clampi(roundi(v), 0, GameSettings.TEXT_SIZE_NAMES.size() - 1)])
	text_size.value_changed.connect(func(v: float) -> void:
		GameSettings.set_text_size(roundi(v))
		_hint.add_theme_font_size_override("font_size", roundi(14 * UIStyle.text_scale())))
	shake = _picker("Screen shake", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	shake.value_changed.connect(func(v: float) -> void: GameSettings.set_screen_shake(roundi(v) == 1))
	flashes = _picker("Reduce flashes", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	flashes.value_changed.connect(func(v: float) -> void: GameSettings.set_reduce_flashes(roundi(v) == 1))
	colour_blind = _picker("Colour-blind help", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	colour_blind.value_changed.connect(func(v: float) -> void: GameSettings.set_colour_blind(roundi(v) == 1))
	tips = _picker("Card tooltips", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	tips.value_changed.connect(func(v: float) -> void: GameSettings.set_card_tips(roundi(v) == 1))
	run_opening = _picker("Run opening", RunOpening.MODE_NAMES.size(), func(v: float) -> String: return RunOpening.MODE_NAMES[clampi(roundi(v), 0, RunOpening.MODE_NAMES.size() - 1)])
	run_opening.value_changed.connect(func(v: float) -> void: GameSettings.set_run_opening(roundi(v)))
	brightness = _slider("Brightness", UIStyle.GOLD)
	brightness.min_value = GameSettings.BRIGHTNESS_MIN
	brightness.max_value = GameSettings.BRIGHTNESS_MAX
	brightness.formatter = func(v: float) -> String: return GameSettings.percent(v)
	brightness.value_changed.connect(func(v: float) -> void: GameSettings.set_brightness(v))
	graphics = _picker("Graphics", GraphicsQuality.NAMES.size(), func(v: float) -> String: return GraphicsQuality.level_name(roundi(v)))
	graphics.value_changed.connect(func(v: float) -> void: GameSettings.set_graphics(roundi(v)))
	display = _picker("Display", GameSettings.DISPLAY_NAMES.size(), func(v: float) -> String: return GameSettings.display_name(roundi(v)))
	display.value_changed.connect(func(v: float) -> void:
		GameSettings.set_display(roundi(v))
		_sync_resolution())
	resolution = _picker("Resolution", 1, func(_v: float) -> String: return GameSettings.resolution_label())
	resolution.value_changed.connect(func(v: float) -> void:
		var list := GameSettings.resolutions()
		GameSettings.set_resolution(list[clampi(roundi(v), 0, list.size() - 1)]))
	fps = _picker("Frame rate (F3)", 2, func(v: float) -> String: return "On" if roundi(v) == 1 else "Off")
	fps.value_changed.connect(func(v: float) -> void: GameSettings.set_show_fps(roundi(v) == 1))
	test = BrightnessTest.new()
	body.add_child(test)
	_hint = UIStyle.label(body, "Raise or lower it until the middle mountain just shows and the left one is hidden.", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, COL_W)
	reset_button = MenuPlaque.new()
	reset_button.text = "DEFAULTS"
	reset_button.pressed.connect(_reset)
	body.add_child(reset_button)
	controls_button = MenuPlaque.new()
	controls_button.text = "CONTROLS"
	controls_button.pressed.connect(open_controls)
	body.add_child(controls_button)
	controls = ControlsPanel.new()
	controls.closed.connect(func() -> void: _set_focus(_rows.find(controls_button)))
	add_child(controls)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.primary = true
	back_button.pressed.connect(close)
	body.add_child(back_button)
	_rows = [master, music, sfx, ambience, voices, voice_mode, text_size, shake, flashes, colour_blind, tips, brightness, graphics, display, resolution, fps, run_opening, jeff_voice, jeff_bubbles, route_hints, reset_button, controls_button, back_button]
	for i in _rows.size():
		var idx := i
		_rows[i].hovered.connect(func() -> void: _set_focus(idx))


func _slider(text: String, color: Color) -> SettingSlider:
	var s := SettingSlider.new()
	s.label_text = text
	s.fill_color = color
	body.add_child(s)
	return s


## A row of named choices: [param count] steps, shown by [param fmt].
func _picker(text: String, count: int, fmt: Callable) -> SettingSlider:
	var s := _slider(text, UIStyle.SANDSTONE)
	s.picker = true
	s.min_value = 0.0
	s.max_value = maxf(1.0, count - 1)
	s.step = 1.0
	s.whole_steps = true
	s.formatter = fmt
	return s


func _layout_body() -> void:
	if music == null:
		return
	var top := content_top() + 2.0
	var lx := 30.0
	var rx := panel_size.x - 30.0 - COL_W
	var y := top
	_headings[0].position = Vector2(lx, y)
	y += 24.0
	for s in [master, music, sfx, ambience, voices, voice_mode]:
		_place(s, lx, y)
		y += ROW_STEP
	y += 6.0
	_headings[1].position = Vector2(lx, y)
	y += 24.0
	for s in [text_size, shake, flashes, colour_blind, tips]:
		_place(s, lx, y)
		y += ROW_STEP
	y = top
	_headings[2].position = Vector2(rx, y)
	y += 24.0
	_place(brightness, rx, y)
	y += ROW_STEP + 4.0
	test.position = Vector2(rx, y)
	test.size = Vector2(COL_W, 52)
	_hint.position = Vector2(rx, y + 56)
	_hint.size = Vector2(COL_W, 20)
	y += 86.0
	for s in [graphics, display, resolution, fps]:
		_place(s, rx, y)
		y += ROW_STEP
	y += 6.0
	_headings[3].position = Vector2(rx, y)
	y += 24.0
	_place(run_opening, rx, y)
	y += ROW_STEP
	_place(jeff_voice, rx, y)
	y += ROW_STEP
	_place(jeff_bubbles, rx, y)
	y += ROW_STEP
	_place(route_hints, rx, y)
	var by := panel_size.y - 62.0
	for b in [reset_button, controls_button, back_button]:
		b.size = Vector2(220, 46)
	reset_button.position = Vector2(panel_size.x * 0.5 - 340, by)
	controls_button.position = Vector2(panel_size.x * 0.5 - 110, by)
	back_button.position = Vector2(panel_size.x * 0.5 + 120, by)


func _place(s: SettingSlider, x: float, y: float) -> void:
	s.position = Vector2(x, y)
	s.size = Vector2(COL_W, ROW_H)


func open() -> void:
	GameSettings.ensure_loaded()
	_read_values()
	super.open()
	_set_focus(0)


func open_controls() -> void:
	controls.open()


func close() -> void:
	if controls != null and controls.is_open():
		controls.close()
	if is_open():
		GameSettings.save_settings()
	super.close()


func _reset() -> void:
	GameSettings.reset_to_defaults()
	_read_values()


## Every row from GameSettings.
func _read_values() -> void:
	master.value = GameSettings.master_volume
	music.value = GameSettings.music_volume
	sfx.value = GameSettings.sfx_volume
	ambience.value = GameSettings.ambience_volume
	voices.value = GameSettings.voice_volume
	voice_mode.value = GameSettings.voices
	run_opening.value = GameSettings.run_opening
	jeff_voice.value = 1.0 if GameSettings.jeff_voice else 0.0
	jeff_bubbles.value = 1.0 if GameSettings.jeff_bubbles else 0.0
	route_hints.value = 1.0 if GameSettings.route_hints else 0.0
	text_size.value = GameSettings.text_size
	shake.value = 1.0 if GameSettings.screen_shake else 0.0
	flashes.value = 1.0 if GameSettings.reduce_flashes else 0.0
	colour_blind.value = 1.0 if GameSettings.colour_blind else 0.0
	fps.value = 1.0 if GameSettings.show_fps else 0.0
	tips.value = 1.0 if GameSettings.card_tips else 0.0
	brightness.value = GameSettings.brightness
	graphics.value = GameSettings.graphics
	display.value = GameSettings.display
	_sync_resolution()


## The Resolution row's steps are this screen's window sizes; it greys out
## while the game fills the screen (the screen's own size is used then).
func _sync_resolution() -> void:
	var list := GameSettings.resolutions()
	resolution.max_value = maxf(1.0, list.size() - 1)
	resolution.value = GameSettings.resolution_index()
	resolution.disabled = GameSettings.display != GameSettings.Display.WINDOWED
	resolution.queue_redraw()


func _set_focus(i: int) -> void:
	_focus = clampi(i, 0, _rows.size() - 1)
	for j in _rows.size():
		_rows[j].focused = j == _focus


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree() or controls.is_open():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if controls.is_open():
		controls.handle_key(keycode)
		return
	match keycode:
		KEY_ESCAPE:
			MenuSounds.play(&"click")
			close()
		KEY_UP:
			_set_focus(posmod(_focus - 1, _rows.size()))
			MenuSounds.play(&"hover")
		KEY_DOWN:
			_set_focus(posmod(_focus + 1, _rows.size()))
			MenuSounds.play(&"hover")
		KEY_LEFT, KEY_RIGHT:
			var dir := -1 if keycode == KEY_LEFT else 1
			if _rows[_focus] is SettingSlider:
				_rows[_focus].nudge(dir)
			elif _rows[_focus] is MenuPlaque:
				var plaques := [reset_button, controls_button, back_button]
				_set_focus(_rows.find(plaques[clampi(plaques.find(_rows[_focus]) + dir, 0, 2)]))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _rows[_focus] is MenuPlaque:
				_rows[_focus].press()
