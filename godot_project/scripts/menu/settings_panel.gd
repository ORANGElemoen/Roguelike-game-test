class_name SettingsPanel
extends MenuPanel
## Settings: music volume, sound-effect volume, brightness with a test
## picture, Graphics (Low, Medium, High: how much lighting and weather
## is drawn, see GraphicsQuality), Display (Windowed, Borderless,
## Fullscreen; F11 also toggles fullscreen) and Resolution (the window size,
## greyed while the game fills the screen) and Card tooltips (on or off).
## Changes apply at once and save
## when the panel closes.
##
## Keys: ↑ ↓ choose a row, ← → change it, Enter on a button, Esc closes.

var music: SettingSlider
var sfx: SettingSlider
var brightness: SettingSlider
var graphics: SettingSlider
var display: SettingSlider
var resolution: SettingSlider
var tips: SettingSlider
var test: BrightnessTest
var reset_button: MenuPlaque
var back_button: MenuPlaque
var _hint: Label
var _rows: Array = []
var _focus: int = 0


func _build() -> void:
	kicker = "OPTIONS"
	title = "SETTINGS"
	panel_size = Vector2(600, 690)
	music = _slider("Music", UIStyle.SANDSTONE)
	music.value_changed.connect(func(v: float) -> void: GameSettings.set_music(v))
	sfx = _slider("Sound effects", UIStyle.BURNT)
	sfx.value_changed.connect(func(v: float) -> void:
		GameSettings.set_sfx(v))
	brightness = _slider("Brightness", UIStyle.GOLD)
	brightness.min_value = GameSettings.BRIGHTNESS_MIN
	brightness.max_value = GameSettings.BRIGHTNESS_MAX
	brightness.formatter = func(v: float) -> String: return GameSettings.percent(v)
	brightness.value_changed.connect(func(v: float) -> void: GameSettings.set_brightness(v))
	graphics = _slider("Graphics", UIStyle.SANDSTONE)
	graphics.min_value = 0.0
	graphics.max_value = GraphicsQuality.NAMES.size() - 1
	graphics.step = 1.0
	graphics.whole_steps = true
	graphics.formatter = func(v: float) -> String: return GraphicsQuality.level_name(roundi(v))
	graphics.value_changed.connect(func(v: float) -> void: GameSettings.set_graphics(roundi(v)))
	display = _slider("Display", UIStyle.SANDSTONE)
	display.min_value = 0.0
	display.max_value = GameSettings.DISPLAY_NAMES.size() - 1
	display.step = 1.0
	display.whole_steps = true
	display.value_width = 130.0
	display.formatter = func(v: float) -> String: return GameSettings.display_name(roundi(v))
	display.value_changed.connect(func(v: float) -> void:
		GameSettings.set_display(roundi(v))
		_sync_resolution())
	resolution = _slider("Resolution", UIStyle.SANDSTONE)
	resolution.min_value = 0.0
	resolution.step = 1.0
	resolution.whole_steps = true
	resolution.value_width = 130.0
	resolution.formatter = func(_v: float) -> String: return GameSettings.resolution_label()
	resolution.value_changed.connect(func(v: float) -> void:
		var list := GameSettings.resolutions()
		GameSettings.set_resolution(list[clampi(roundi(v), 0, list.size() - 1)]))
	tips = _slider("Card tooltips", UIStyle.GOLD)
	tips.min_value = 0.0
	tips.max_value = 1.0
	tips.step = 1.0
	tips.whole_steps = true
	tips.value_width = 130.0
	tips.formatter = func(v: float) -> String: return "On" if roundi(v) == 1 else "Off"
	tips.value_changed.connect(func(v: float) -> void: GameSettings.set_card_tips(roundi(v) == 1))
	test = BrightnessTest.new()
	body.add_child(test)
	_hint = UIStyle.label(body, "Brightness test: raise or lower it until the middle mountain is just visible and the left one is hidden.", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, 540)
	reset_button = MenuPlaque.new()
	reset_button.text = "DEFAULTS"
	reset_button.pressed.connect(_reset)
	body.add_child(reset_button)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.primary = true
	back_button.pressed.connect(close)
	body.add_child(back_button)
	_rows = [music, sfx, brightness, graphics, display, resolution, tips, reset_button, back_button]
	for i in _rows.size():
		var idx := i
		_rows[i].hovered.connect(func() -> void: _set_focus(idx))


func _slider(text: String, color: Color) -> SettingSlider:
	var s := SettingSlider.new()
	s.label_text = text
	s.fill_color = color
	body.add_child(s)
	return s


func _layout_body() -> void:
	if music == null:
		return
	var y := content_top() + 6.0
	for s in [music, sfx, brightness]:
		s.position = Vector2(30, y)
		s.size = Vector2(panel_size.x - 60, 44)
		y += 50.0
	# Graphics sits under the brightness test, away from the sound rows.
	graphics.size = Vector2(panel_size.x - 60, 44)
	test.position = Vector2(30, y + 8)
	test.size = Vector2(panel_size.x - 60, 92)
	_hint.position = Vector2(30, y + 108)
	_hint.size = Vector2(panel_size.x - 60, 40)
	graphics.position = Vector2(30, y + 152)
	display.size = Vector2(panel_size.x - 60, 44)
	display.position = Vector2(30, y + 202)
	resolution.size = Vector2(panel_size.x - 60, 44)
	resolution.position = Vector2(30, y + 252)
	tips.size = Vector2(panel_size.x - 60, 44)
	tips.position = Vector2(30, y + 302)
	var by := panel_size.y - 74.0
	reset_button.size = Vector2(220, 50)
	back_button.size = Vector2(220, 50)
	reset_button.position = Vector2(panel_size.x * 0.5 - 230, by)
	back_button.position = Vector2(panel_size.x * 0.5 + 10, by)


func open() -> void:
	GameSettings.ensure_loaded()
	music.value = GameSettings.music_volume
	sfx.value = GameSettings.sfx_volume
	brightness.value = GameSettings.brightness
	graphics.value = GameSettings.graphics
	display.value = GameSettings.display
	tips.value = 1.0 if GameSettings.card_tips else 0.0
	_sync_resolution()
	super.open()
	_set_focus(0)


func close() -> void:
	if is_open():
		GameSettings.save_settings()
	super.close()


func _reset() -> void:
	GameSettings.reset_to_defaults()
	music.value = GameSettings.music_volume
	sfx.value = GameSettings.sfx_volume
	brightness.value = GameSettings.brightness
	graphics.value = GameSettings.graphics
	display.value = GameSettings.display
	tips.value = 1.0 if GameSettings.card_tips else 0.0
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
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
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
				_set_focus(_rows.find(reset_button) if dir < 0 else _rows.find(back_button))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _rows[_focus] is MenuPlaque:
				_rows[_focus].press()
