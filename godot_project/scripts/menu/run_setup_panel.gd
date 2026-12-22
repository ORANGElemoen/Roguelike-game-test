class_name RunSetupPanel
extends MenuPanel
## Start run, once there is something to choose: the grade (how hard,
## DifficultyGrades) and the starting kit (Unlocks.KITS). Shows every rule
## the grade adds and what each kit holds; locked kits say how to open them.
## The last picks are offered again (PlayerProfile.last_grade / last_kit).
##
## Keys: ↑ ↓ choose a row, ← → change the grade or the kit, Enter starts
## (from any row but Back), Esc goes back to the main menu.

signal start_confirmed(grade: int, kit: StringName)

var profile: PlayerProfile
var config: ExpeditionConfig
var grade_slider: SettingSlider
var kit_slider: SettingSlider
var start_button: MenuPlaque
var back_button: MenuPlaque
var _grade_name: Label
var _grade_rules: Label
var _kit_name: Label
var _kit_text: Label
var _locked: Label
var _rows: Array = []
var _focus: int = 0
var _kits: Array[StringName] = []

const W := 680.0
const H := 610.0


func _build() -> void:
	kicker = "NEW RUN"
	title = "CHOOSE YOUR CLIMB"
	panel_size = Vector2(W, H)
	grade_slider = _slider("Grade", UIStyle.BURNT)
	grade_slider.value_changed.connect(func(_v: float) -> void: _refresh_text())
	kit_slider = _slider("Starting kit", UIStyle.SANDSTONE)
	kit_slider.value_changed.connect(func(_v: float) -> void: _refresh_text())
	_grade_name = UIStyle.label(body, "", 17, UIStyle.GOLD, UIStyle.body_heavy(), 0, W - 60)
	_grade_rules = UIStyle.label(body, "", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, W - 60)
	_kit_name = UIStyle.label(body, "", 17, UIStyle.SANDSTONE_LIGHT, UIStyle.body_heavy(), 0, W - 60)
	_kit_text = UIStyle.label(body, "", 14, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 60)
	_locked = UIStyle.label(body, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, W - 60)
	start_button = MenuPlaque.new()
	start_button.text = "START RUN"
	start_button.subtitle = "Enter"
	start_button.primary = true
	start_button.pressed.connect(confirm)
	body.add_child(start_button)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		close())
	body.add_child(back_button)
	_rows = [grade_slider, kit_slider, start_button, back_button]
	for i in _rows.size():
		var idx := i
		_rows[i].hovered.connect(func() -> void: _set_focus(idx))


func _slider(text: String, color: Color) -> SettingSlider:
	var s := SettingSlider.new()
	s.label_text = text
	s.fill_color = color
	s.step = 1.0
	s.whole_steps = true
	body.add_child(s)
	return s


## Opens with [param p]'s open grades and kits, on its last picks.
func open_for(p: PlayerProfile, base: ExpeditionConfig) -> void:
	profile = p
	config = base
	_kits = Unlocks.open_kits(p)
	grade_slider.min_value = 0
	grade_slider.max_value = maxf(p.highest_grade, 0.0001)
	grade_slider.formatter = func(v: float) -> String: return str(roundi(v))
	grade_slider.value = clampi(p.last_grade, 0, p.highest_grade)
	kit_slider.min_value = 0
	kit_slider.max_value = maxf(_kits.size() - 1, 0.0001)
	kit_slider.formatter = func(v: float) -> String: return "%d / %d" % [roundi(v) + 1, _kits.size()]
	var last := _kits.find(StringName(p.last_kit))
	kit_slider.value = maxi(last, 0)
	_refresh_text()
	open()
	_set_focus(2)


func chosen_grade() -> int:
	return clampi(roundi(grade_slider.value), 0, profile.highest_grade if profile else 0)


func chosen_kit() -> StringName:
	if _kits.is_empty():
		return Unlocks.STARTER_KIT
	return _kits[clampi(roundi(kit_slider.value), 0, _kits.size() - 1)]


func confirm() -> void:
	if not is_open():
		return
	var g := chosen_grade()
	var k := chosen_kit()
	MenuSounds.play(&"click")
	close()
	start_confirmed.emit(g, k)


func _refresh_text() -> void:
	if profile == null:
		return
	var g := chosen_grade()
	_grade_name.text = DifficultyGrades.label(g).to_upper()
	if g == 0:
		var more := "Reach the summit to open Grade 1." if profile.highest_grade == 0 else "Higher grades add one rule each, on top of the ones below."
		_grade_rules.text = "The mountain as it is. %s" % more
	else:
		var lines := DifficultyGrades.rules_at(g, config)
		var shown: PackedStringArray = []
		for i in lines.size():
			shown.append(("•  " if i < lines.size() - 1 else "+  ") + lines[i])
		if g == profile.highest_grade and g < DifficultyGrades.MAX:
			shown.append("Reach the summit at this grade to open Grade %d." % (g + 1))
		_grade_rules.text = "\n".join(shown)
	var preset := Unlocks.kit_preset(chosen_kit())
	_kit_name.text = preset.display_name.to_upper()
	var names: PackedStringArray = []
	for c in preset.build:
		names.append(c.display_name)
	var line := "%s\nPassive row: %s. Climbing deck: %d cards." % [preset.description, ", ".join(names), preset.actives.size()]
	if preset.supplies > 0:
		line += " %d Supplies." % preset.supplies
	_kit_text.text = line
	var locked: PackedStringArray = []
	for id in Unlocks.KITS:
		if not Unlocks.kit_unlocked(id, profile):
			var m := Unlocks.milestone_for_kit(id)
			locked.append("%s (%s)" % [Unlocks.kit_preset(id).display_name, String(m.get("goal", "")).to_lower()])
	_locked.text = ("Locked kits: %s." % "; ".join(locked)) if not locked.is_empty() else "Every starting kit is open."
	_layout()


func _layout_body() -> void:
	if grade_slider == null:
		return
	var x := 30.0
	var w := W - 60.0
	var y := content_top() + 4.0
	grade_slider.position = Vector2(x, y)
	grade_slider.size = Vector2(w, 44)
	y += 48.0
	_grade_name.position = Vector2(x, y)
	_grade_name.size = Vector2(w, 24)
	y += 26.0
	_grade_rules.position = Vector2(x, y)
	_grade_rules.size = Vector2(w, 0)
	y += maxf(_grade_rules.get_minimum_size().y, 20.0) + 14.0
	kit_slider.position = Vector2(x, y)
	kit_slider.size = Vector2(w, 44)
	y += 48.0
	_kit_name.position = Vector2(x, y)
	_kit_name.size = Vector2(w, 24)
	y += 26.0
	_kit_text.position = Vector2(x, y)
	_kit_text.size = Vector2(w, 0)
	y += maxf(_kit_text.get_minimum_size().y, 20.0) + 8.0
	_locked.position = Vector2(x, y)
	_locked.size = Vector2(w, 0)
	var by := panel_size.y - 76.0
	start_button.size = Vector2(250, 54)
	back_button.size = Vector2(250, 54)
	start_button.position = Vector2(W * 0.5 - 262, by)
	back_button.position = Vector2(W * 0.5 + 12, by)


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
			back_button.press()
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
				MenuSounds.play(&"hover")
			else:
				_set_focus(2 if dir < 0 else 3)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _focus == 3:
				back_button.press()
			else:
				start_button.press()
