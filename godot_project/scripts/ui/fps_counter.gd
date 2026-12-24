extends CanvasLayer
## The frame-rate counter (v0.2): frames a second and milliseconds a frame
## on a small dark tag at the right edge, under the top bar, over every
## screen. F3 shows or hides it
## anywhere, and Settings → Frame-rate counter does the same; the choice is
## kept (GameSettings.show_fps). Autoload "FpsCounter".

## How often the numbers refresh, in seconds.
const REFRESH := 0.25

var label: Label
var _time: float = 0.0


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.name = "FpsLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_override("font", UIStyle.body_heavy())
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", UIStyle.CREAM)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	label.offset_left = -170
	label.offset_right = -8
	label.offset_top = 90
	label.offset_bottom = 110
	var tag := StyleBoxFlat.new()
	tag.bg_color = Color(0.05, 0.03, 0.03, 0.72)
	tag.set_corner_radius_all(5)
	tag.content_margin_left = 8
	tag.content_margin_right = 8
	label.add_theme_stylebox_override("normal", tag)
	add_child(label)
	GameSettings.ensure_loaded()
	_refresh_text()
	sync()


## Shows or hides the counter to match the setting.
func sync() -> void:
	label.visible = GameSettings.show_fps


func toggle() -> void:
	GameSettings.set_show_fps(not GameSettings.show_fps)
	GameSettings.save_settings()
	sync()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		toggle()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if label.visible != GameSettings.show_fps:
		sync()
	if not label.visible:
		return
	_time += delta
	if _time >= REFRESH:
		_time = 0.0
		_refresh_text()


func _refresh_text() -> void:
	var fps := Engine.get_frames_per_second()
	var ms := 1000.0 / fps if fps > 0.0 else 0.0
	label.text = "%d FPS  ·  %.1f ms" % [roundi(fps), ms]
	var col := UIStyle.GOOD if fps >= 55.0 else (UIStyle.GOLD if fps >= 30.0 else UIStyle.BAD)
	label.add_theme_color_override("font_color", col)
