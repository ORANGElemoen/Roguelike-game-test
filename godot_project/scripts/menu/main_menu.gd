class_name MainMenu
extends Control
## The title screen: painted mountain backdrop (MenuArt), the game's name
## and Start run, Load save, How to play, Daily Climb (Stage 9: today's
## mountain and the challenge routes), Progress, Profile, Settings and
## Quit. Load save shows where the newest saved run of the profile stands
## (and how many there are), and is greyed out when there is none. Profile
## says which of the four profiles is being played.
##
## Keys: ↑ ↓ choose, Enter selects. GameShell owns what the buttons do.

signal start_requested
signal load_requested
signal settings_requested
signal how_to_play_requested
signal progress_requested
signal daily_requested
signal profile_requested
signal quit_requested

## Working title (internal name) until the game is named.
const GAME_TITLE := LoreText.GAME_TITLE
const TAGLINE := LoreText.TAGLINE

var art: MenuArt
var start_button: MenuPlaque
var load_button: MenuPlaque
var how_button: MenuPlaque
var daily_button: MenuPlaque
var progress_button: MenuPlaque
var profile_button: MenuPlaque
var settings_button: MenuPlaque
var quit_button: MenuPlaque
var buttons: Array = []
var _shade: Control
var _title: Control
var _hint: Label
var _version: Label
var _focus: int = 0
## Whether keys go to the menu (false while a panel is open on top).
var accepting_input: bool = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	art = MenuArt.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	_shade = Control.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	add_child(_title)
	start_button = _button("START RUN", start_requested)
	start_button.primary = true
	load_button = _button("LOAD SAVE", load_requested)
	how_button = _button("HOW TO PLAY", how_to_play_requested)
	how_button.subtitle = "Guided first climb and the full guide"
	daily_button = _button("DAILY CLIMB", daily_requested)
	daily_button.subtitle = "Today's mountain and the challenge routes"
	progress_button = _button("PROGRESS", progress_requested)
	progress_button.subtitle = LoreText.PROGRESS_SUBTITLE
	profile_button = _button("PROFILE", profile_requested)
	profile_button.subtitle = "Profile 1"
	settings_button = _button("SETTINGS", settings_requested)
	quit_button = _button("QUIT", quit_requested)
	_hint = UIStyle.label(self, "↑ ↓ choose   ·   Enter select", UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_version = UIStyle.label(self, GameVersion.label(), UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_version.name = "VersionLabel"
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	resized.connect(_layout)
	_layout()
	_set_focus(0)


func _button(text: String, sig: Signal) -> MenuPlaque:
	var b := MenuPlaque.new()
	b.text = text
	b.pressed.connect(func() -> void: sig.emit())
	add_child(b)
	var idx := buttons.size()
	b.hovered.connect(func() -> void:
		if accepting_input and not b.disabled and _focus != idx:
			MenuSounds.play(&"hover")
			_set_focus(idx))
	buttons.append(b)
	return b


## Updates Profile: which profile is played and how far it has got.
func set_profile_summary(summary: String) -> void:
	profile_button.subtitle = summary


## Updates Daily Climb: today's twists and best ([param open]), or what
## opens it.
func set_daily_summary(summary: String, open: bool) -> void:
	daily_button.disabled = not open
	daily_button.subtitle = summary
	if daily_button.disabled and _focus == buttons.find(daily_button):
		_set_focus(0)


## Updates Load save from the saved run's one-line summary ("" = no save).
func set_save_summary(summary: String) -> void:
	load_button.disabled = summary == ""
	load_button.subtitle = summary if summary != "" else "No saved run yet"
	if load_button.disabled and _focus == 1:
		_set_focus(0)


## Starts on Load save when there is one, otherwise on Start run.
func focus_default() -> void:
	_set_focus(0 if load_button.disabled else 1)


func _layout() -> void:
	var w := size.x
	var h := size.y
	var k := clampf(h / 720.0, 0.8, 1.6)
	var bw := 340.0 * k
	# Eight plaques fit under the title down to 720 px high.
	var bh := 44.0 * k
	var gap := 6.0 * k
	var x := maxf(48.0, w * 0.075)
	var y := h * 0.385
	for b in buttons:
		b.size = Vector2(bw, bh)
		b.position = Vector2(x, y)
		y += bh + gap
	_title.position = Vector2(x, h * 0.12)
	_title.size = Vector2(w * 0.5, h * 0.26)
	_hint.position = Vector2(x, h - 34)
	_version.size = Vector2(320, 24)
	_version.position = Vector2(w - 320 - 24, h - 34)
	_shade.queue_redraw()
	_title.queue_redraw()


func _draw_shade() -> void:
	# Darken the left side so the title and buttons read over the art.
	var w := size.x
	var h := size.y
	# One strip of quads with per-vertex alpha: a smooth fade, no seams.
	var steps := 16
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in steps + 1:
		var x := w * 0.5 * i / steps
		var a := 0.66 * pow(1.0 - float(i) / steps, 1.5)
		pts.append(Vector2(x, 0))
		cols.append(Color(0.07, 0.04, 0.04, a))
	for i in range(steps, -1, -1):
		var x := w * 0.5 * i / steps
		var a := 0.66 * pow(1.0 - float(i) / steps, 1.5)
		pts.append(Vector2(x, h))
		cols.append(Color(0.07, 0.04, 0.04, a))
	for i in steps:
		var quad := PackedVector2Array([pts[i], pts[i + 1], pts[pts.size() - 2 - i], pts[pts.size() - 1 - i]])
		var qc := PackedColorArray([cols[i], cols[i + 1], cols[cols.size() - 2 - i], cols[cols.size() - 1 - i]])
		_shade.draw_polygon(quad, qc)
	UIStyle.draw_vgradient(_shade, Rect2(0, h * 0.86, w, h * 0.14), Color(0.05, 0.03, 0.03, 0), Color(0.05, 0.03, 0.03, 0.55))


func _draw_title() -> void:
	var k := clampf(size.y / 720.0, 0.8, 1.6)
	var f := UIStyle.display_font(900)
	var fs := int(62 * k)
	var words := GAME_TITLE.split(" ")
	var y := 0.0
	# Kicker ribbon.
	var kick := TAGLINE
	var kf := UIStyle.body_heavy()
	var kw := kf.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k)).x
	UIStyle.draw_ribbon(_title, Rect2(Vector2(-4, y), Vector2(kw + 46 * k, 28 * k)), UIStyle.BURNT_DEEP, 10 * k)
	_title.draw_string(kf, Vector2(16 * k, y + 19 * k), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), UIStyle.CREAM)
	y += 40 * k
	for word in words:
		var pos := Vector2(0, y + fs)
		_title.draw_string_outline(f, pos + Vector2(0, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.08, 0.04, 0.03, 0.55))
		_title.draw_string_outline(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UIStyle.INK)
		_title.draw_string(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.CREAM if word != words[words.size() - 1] else UIStyle.SANDSTONE_LIGHT)
		if word == words[words.size() - 1]:
			# Summit Tally: a summit you reach, and the tally you keep over
			# many runs, chalked beside the last word like the inn's board.
			var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			StoryArt.draw_tally(_title, Vector2(ww + 16 * k, pos.y - fs * 0.34), fs * 0.62, k, 5)
		y += fs * 1.02
	# A small mountain mark and rule under the title.
	var ry := y + 14 * k
	_title.draw_line(Vector2(0, ry), Vector2(120 * k, ry), Color(UIStyle.SANDSTONE, 0.7), 2.0)
	UIStyle.draw_diamond(_title, Vector2(132 * k, ry), 5 * k, UIStyle.BURNT)
	_title.draw_line(Vector2(144 * k, ry), Vector2(264 * k, ry), Color(UIStyle.SANDSTONE, 0.7), 2.0)


func _set_focus(i: int) -> void:
	_focus = i
	for j in buttons.size():
		buttons[j].focused = j == i


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_input or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if not accepting_input:
		return
	_focus = MenuPanel.nav(buttons, _focus, keycode)
