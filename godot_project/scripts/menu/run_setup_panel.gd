class_name RunSetupPanel
extends ArtScreen
## Start run, once there is something to choose: Choose Your Climb, on the
## painted mountain. On the left the grade, as a row of carved tablets
## (Standard, then Grade I to VIII; locked ones carry a lock), with every
## rule in force. On the right the starting kit: its passive row dealt out
## as real cards in a fan, its climbing deck and Supplies, and a seal for
## each kit (locked ones say how to open them).
##
## The mountain answers the grade: the light cools and darkens, snow starts
## falling from Grade III, the wind picks up from Grade VI and the storm
## flashes at Grade VII and up. Switching kits deals the new cards in.
## The last picks are offered again (PlayerProfile.last_grade / last_kit).
## Each kit climbs its own grade ladder (Stage 8): the tablets open up to
## the chosen kit's next grade, and carry a chalk tick where that kit has
## reached the summit; switching kits brings the grade down to fit.
##
## Keys: ↑ ↓ choose a row, ← → change the grade or the kit, Enter starts
## (from any row but Back), Esc goes back to the main menu.

signal start_confirmed(grade: int, kit: StringName)

var profile: PlayerProfile
var config: ExpeditionConfig
var start_button: MenuPlaque
var back_button: MenuPlaque
## Every rule in force at the chosen grade, one line each.
var _grade_rules: Label
var _kit_text: Label
var _deck_text: Label
var _locked_text: Label
var _shade: Control
var _mood: Control
var _ui: Control
var _fan: Control
var _cards: Array = []     # holders of the dealt CardViews
var _kits: Array[StringName] = []   # open kits, in menu order
var _grade: int = 0
var _kit_i: int = 0
var _focus: int = 2
## The mountain's mood, easing toward the grade (0 = golden hour, 8 = storm).
var _mood_v: float = 0.0
var _flakes: Array = []    # [x 0..1, y 0..1, speed, size, drift]
var _streaks: Array = []   # [x 0..1, y 0..1, speed, length]
var _flash: float = 0.0
var _next_flash: float = 5.0
var _tablet_rects: Array = []
var _seal_rects: Array = []
var _rules_y: float = 0.0

const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const ROW_GRADE := 0
const ROW_KIT := 1
const ROW_START := 2
const ROW_BACK := 3


func _build() -> void:
	_mood = Control.new()
	_mood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mood.draw.connect(_draw_mood)
	add_child(_mood)
	_shade = Control.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	_grade_rules = UIStyle.label(self, "", 15, UIStyle.CREAM, UIStyle.body_bold(), 4, 400)
	_grade_rules.add_theme_constant_override("line_spacing", 3)
	_kit_text = UIStyle.label(self, "", 15, UIStyle.CREAM, UIStyle.body_bold(), 4, 400)
	_deck_text = UIStyle.label(self, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4, 400)
	_locked_text = UIStyle.label(self, "", 12, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4, 400)
	_fan = Control.new()
	_fan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fan)
	start_button = MenuPlaque.new()
	start_button.text = "BEGIN THE CLIMB"
	start_button.subtitle = "Enter"
	start_button.primary = true
	start_button.pressed.connect(confirm)
	add_child(start_button)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"back")
		close())
	add_child(back_button)
	start_button.hovered.connect(func() -> void: _set_focus(ROW_START))
	back_button.hovered.connect(func() -> void: _set_focus(ROW_BACK))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	for i in 170:
		_flakes.append([rng.randf(), rng.randf(), rng.randf_range(0.05, 0.16), rng.randf_range(1.0, 2.8), rng.randf_range(-0.4, 0.4)])
	for i in 26:
		_streaks.append([rng.randf(), rng.randf(), rng.randf_range(0.9, 1.6), rng.randf_range(60.0, 160.0)])


func _update_hints() -> void:
	if start_button == null:
		return
	var pad := InputMode.using_pad()
	start_button.subtitle = InputMode.pad_name("accept") if pad else "Enter"
	back_button.subtitle = InputMode.pad_name("back") if pad else "Esc"


## Opens with [param p]'s open grades and kits, on its last picks.
func open_for(p: PlayerProfile, base: ExpeditionConfig) -> void:
	profile = p
	config = base
	_kits = Unlocks.open_kits(p)
	_kit_i = maxi(_kits.find(StringName(p.last_kit)), 0)
	_grade = clampi(p.last_grade, 0, _top())
	_mood_v = float(_grade)
	_refresh_grade(false)
	open()
	_deal_kit(true)
	_set_focus(ROW_START)


func chosen_grade() -> int:
	return clampi(_grade, 0, _top())


## The highest grade open for the chosen kit (its own ladder, Stage 8).
func _top() -> int:
	return profile.kit_top_grade(chosen_kit()) if profile else 0


func chosen_kit() -> StringName:
	if _kits.is_empty():
		return Unlocks.STARTER_KIT
	return _kits[clampi(_kit_i, 0, _kits.size() - 1)]


func confirm() -> void:
	if not is_open():
		return
	var g := chosen_grade()
	var k := chosen_kit()
	MenuSounds.play(&"click")
	sfx("route_chosen", -2.0)
	close()
	start_confirmed.emit(g, k)


func set_grade(g: int) -> void:
	if profile == null:
		return
	g = clampi(g, 0, _top())
	if g == _grade:
		return
	var up := g > _grade
	_grade = g
	_refresh_grade(true)
	MenuSounds.play(&"tick")
	if up and g >= 6:
		sfx("wind_gust", -6.0)


func set_kit(i: int) -> void:
	if _kits.is_empty():
		return
	i = posmod(i, _kits.size())
	if i == _kit_i:
		return
	_kit_i = i
	# Each kit has its own ladder: come down to this kit's highest grade.
	var g := mini(_grade, _top())
	if g != _grade:
		_grade = g
	_refresh_grade(true)
	_deal_kit(false)


func _refresh_grade(animate: bool) -> void:
	var g := chosen_grade()
	var lines: PackedStringArray = [ladder_text()]
	if g == 0:
		lines.append("The mountain as it is.")
		if _top() == 0:
			lines.append("Reach the summit to open Grade I.")
		else:
			lines.append("Each grade above adds one rule to the ones below it.")
	else:
		var rules := DifficultyGrades.rules_at(g, config)
		for i in rules.size():
			lines.append(("+  " if i == rules.size() - 1 else "•  ") + rules[i])
		if g == _top() and g < DifficultyGrades.MAX:
			lines.append("Reach the summit at this grade to open Grade %s for this kit." % ROMAN[g + 1])
	lines.append("Summit at this grade for %s." % LoreText.page_label(g))
	_grade_rules.text = "\n".join(lines)
	if animate:
		_grade_rules.modulate.a = 0.0
		create_tween().tween_property(_grade_rules, "modulate:a", 1.0, 0.25)
	_ui.queue_redraw()


## The chosen kit's ladder in words: "Alpinist ladder: summited up to
## Grade II · Grade III is open."
func ladder_text() -> String:
	var kit := chosen_kit()
	var name := Unlocks.kit_preset(kit).display_name
	var best := profile.kit_best_grade(kit) if profile else -1
	var top := _top()
	var summited := "no summit yet" if best < 0 else ("summited at Standard" if best == 0 else "summited up to Grade %s" % ROMAN[best])
	var open := "Standard only" if top == 0 else ("up to Grade %s open" % ROMAN[top])
	return "%s ladder: %s  ·  %s." % [name, summited, open]


func _refresh_kit_text() -> void:
	var preset := Unlocks.kit_preset(chosen_kit())
	var origin := LoreText.kit_origin(chosen_kit())
	if ExpeditionGame.use_pitch:
		var desc := String(PitchCardLibrary.KIT_TEXT.get(chosen_kit(), preset.description))
		if desc.contains("%d"):
			desc = desc % ExpeditionState.TRADERS_PURSE_SUPPLIES
		_kit_text.text = desc + ((" " + origin) if origin != "" else "")
		var bits: PackedStringArray = []
		for pair in PitchCardLibrary.starter_counts(chosen_kit()):
			var t := PitchCardLibrary.make(pair[0]).title
			bits.append(t if int(pair[1]) == 1 else "%s ×%d" % [t, int(pair[1])])
		_deck_text.text = "Climbing deck (%d cards): %s." % [PitchCardLibrary.starter_deck(ExpeditionState.KIT_BUILDS.get(chosen_kit(), &"")).size(), ", ".join(bits)]
		_refresh_locked()
		_layout()
		return
	_kit_text.text = preset.description + ((" " + origin) if origin != "" else "")
	var names: PackedStringArray = []
	for c in preset.actives:
		names.append(c.display_name)
	var line := "Climbing deck: %s." % ", ".join(names)
	if preset.supplies > 0:
		line += "  Starts with %d Supplies." % preset.supplies
	_deck_text.text = line
	_refresh_locked()
	_layout()


func _refresh_locked() -> void:
	var locked: PackedStringArray = []
	for id in Unlocks.KITS:
		if not Unlocks.kit_unlocked(id, profile):
			var m := Unlocks.milestone_for_kit(id)
			locked.append("%s: %s" % [Unlocks.kit_preset(id).display_name, String(m.get("goal", "")).to_lower()])
	_locked_text.text = ("Locked  ·  " + ".  ".join(locked) + ".") if not locked.is_empty() else "Every starting kit is open."


## Deals the chosen kit's passive row in as a fan of cards (the old ones
## fall away first).
func _deal_kit(first: bool) -> void:
	for h in _cards:
		var old: Control = h
		var t := create_tween().set_parallel()
		t.tween_property(old, "modulate:a", 0.0, 0.18)
		t.tween_property(old, "position:y", old.position.y + 60.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(old.queue_free)
	_cards = []
	var preset := Unlocks.kit_preset(chosen_kit())
	if ExpeditionGame.use_pitch:
		# The v0.3 climbing deck: one card per kind, with its copies.
		for pair in PitchCardLibrary.starter_counts(chosen_kit()):
			var holder := Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pv := PitchCardView.new().setup(PitchCardLibrary.make(pair[0]), "×%d" % int(pair[1]) if int(pair[1]) > 1 else "")
			var s := CardView.COMPACT_SIZE.y / PitchCardView.SIZE.y
			pv.scale = Vector2(s, s)
			holder.add_child(pv)
			holder.size = PitchCardView.SIZE * s
			holder.pivot_offset = holder.size * Vector2(0.5, 1.0)
			_fan.add_child(holder)
			_cards.append(holder)
	for i in (0 if ExpeditionGame.use_pitch else preset.build.size()):
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := CardView.new()
		v.setup(preset.build[i], CardView.Layout.COMPACT, i)
		v.lift_height = 30.0
		v.hover_scale = 0.12
		holder.add_child(v)
		holder.size = v.size
		holder.pivot_offset = v.size * Vector2(0.5, 1.0)
		_fan.add_child(holder)
		_cards.append(holder)
	_refresh_kit_text()
	var places := _fan_places(_cards.size())
	for i in _cards.size():
		var h: Control = _cards[i]
		var dest: Array = places[i]
		h.position = dest[0] + Vector2(160, 120)
		h.rotation = deg_to_rad(20.0)
		h.scale = dest[2] * 0.8
		h.modulate.a = 0.0
		var t := create_tween().set_parallel()
		var delay := 0.12 + i * 0.07 if not first else 0.35 + i * 0.09
		t.tween_property(h, "position", dest[0], 0.38).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(h, "rotation", dest[1], 0.38).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(h, "scale", dest[2], 0.38).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(h, "modulate:a", 1.0, 0.16).set_delay(delay)
	sfx("card_shuffle", -4.0)
	_ui.queue_redraw()


## [position, rotation, scale] for each of [param n] cards in the fan.
func _fan_places(n: int) -> Array:
	var k := _k()
	var sc := Vector2(k, k)
	var cw := CardView.COMPACT_SIZE.x * k
	var area := _right_rect()
	var step := minf(cw * 0.86, (area.size.x - cw) / maxf(n - 1, 1))
	var total := step * (n - 1) + cw
	var x0 := area.position.x + (area.size.x - total) * 0.5
	var y0 := _fan_y()
	var out := []
	for i in n:
		var c := i - (n - 1) * 0.5
		out.append([Vector2(x0 + i * step, y0 + c * c * 5.0 * k), deg_to_rad(c * 4.5), sc])
	return out


func _k() -> float:
	return clampf(size.y / 720.0, 0.8, 1.6)


func _left_x() -> float:
	return maxf(48.0, size.x * 0.06)


func _right_rect() -> Rect2:
	var x := size.x * 0.56
	return Rect2(x, 0, size.x * 0.95 - x, size.y)


func _fan_y() -> float:
	return size.y * 0.37


func _layout() -> void:
	if _ui == null:
		return
	for c in [_mood, _shade, _ui, _fan]:
		c.position = Vector2.ZERO
		c.size = size
	var k := _k()
	var x := _left_x()
	var lw := size.x * 0.42
	# Grade tablets under the title.
	var ty := size.y * 0.09 + 36 * k + 50 * k * 2.04 + 36 * k + 26 * k
	_tablet_rects = []
	var tw := minf(44.0 * k, (lw - 8 * 6.0 * k) / 9.0)
	for i in DifficultyGrades.MAX + 1:
		_tablet_rects.append(Rect2(x + i * (tw + 6.0 * k), ty, tw, 54.0 * k))
	_rules_y = ty + 54.0 * k + 58.0 * k
	_grade_rules.position = Vector2(x, _rules_y)
	_grade_rules.size = Vector2(lw, 0)
	_grade_rules.add_theme_font_size_override("font_size", int(15 * k))
	# The kit, on the right.
	var r := _right_rect()
	_seal_rects = []
	var sy := size.y * 0.09
	var sr := 22.0 * k
	var n := Unlocks.KITS.size()
	for i in n:
		_seal_rects.append(Rect2(r.position.x + r.size.x * 0.5 + (i - (n - 1) * 0.5) * (sr * 2.0 + 14.0 * k) - sr, sy, sr * 2.0, sr * 2.0))
	var below := _fan_y() + CardView.COMPACT_SIZE.y * k + 26.0 * k
	_kit_text.position = Vector2(r.position.x, below + 46.0 * k)
	_kit_text.size = Vector2(r.size.x, 0)
	_kit_text.add_theme_font_size_override("font_size", int(15 * k))
	# Measured as the label lays it out (its line spacing too): the font's
	# own estimate came up short, and the deck line sat on the last line.
	_deck_text.position = Vector2(r.position.x, _kit_text.position.y + _kit_text.get_minimum_size().y + 10.0 * k)
	_deck_text.size = Vector2(r.size.x, 0)
	_deck_text.add_theme_font_size_override("font_size", int(13 * k))
	_locked_text.position = Vector2(r.position.x, sy + sr * 2.0 + 30.0 * k)
	_locked_text.size = Vector2(r.size.x, 0)
	_locked_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_locked_text.add_theme_font_size_override("font_size", int(12 * k))
	for i in _cards.size():
		var h: Control = _cards[i]
		var places := _fan_places(_cards.size())
		h.position = places[i][0]
		h.rotation = places[i][1]
		h.scale = places[i][2]
	# Plaques.
	back_button.size = Vector2(220 * k, 54 * k)
	back_button.position = Vector2(x, size.y - 54 * k - 36)
	start_button.size = Vector2(340 * k, 60 * k)
	start_button.position = Vector2(r.end.x - 340 * k, size.y - 60 * k - 36)
	_ui.queue_redraw()
	_shade.queue_redraw()


func _process(delta: float) -> void:
	if not is_open():
		return
	_time += delta
	_mood_v = move_toward(_mood_v, float(chosen_grade()), delta * 3.0)
	for f in _flakes:
		f[1] = fposmod(f[1] + f[2] * delta * (1.0 + _wind() * 0.8), 1.0)
		f[0] = fposmod(f[0] + (f[4] * 0.02 + _wind() * 0.22) * delta, 1.0)
	for s in _streaks:
		s[0] = fposmod(s[0] + s[2] * delta * 0.6, 1.3)
	_flash = maxf(_flash - delta * 3.5, 0.0)
	if _mood_v >= 6.5:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_flash = 0.55
			_next_flash = randf_range(3.5, 7.5)
	_mood.queue_redraw()
	if intro < 1.0 or _focus <= ROW_KIT:
		_ui.queue_redraw()


## 0..1: how windy, from Grade VI up.
func _wind() -> float:
	return clampf((_mood_v - 5.0) / 3.0, 0.0, 1.0)


# ---- Drawing -----------------------------------------------------------------------------

func _draw_mood() -> void:
	var m := clampf(_mood_v / DifficultyGrades.MAX, 0.0, 1.0)
	# The light cools and darkens as the grade rises.
	var top := Color(0.1, 0.13, 0.26, 0.62 * m)
	var bottom := Color(0.06, 0.08, 0.14, 0.42 * m)
	UIStyle.draw_vgradient(_mood, Rect2(Vector2.ZERO, size), top, bottom)
	if _flash > 0.0:
		_mood.draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, _flash * 0.35))
	# Snow from Grade III, heavier as it climbs.
	var count := int(clampf((_mood_v - 2.0) / 6.0, 0.0, 1.0) * _flakes.size())
	var wind := _wind()
	for i in count:
		var f: Array = _flakes[i]
		var p := Vector2(f[0] * size.x, f[1] * size.y)
		var tail := Vector2(-wind * 10.0 - 1.0, -4.0 - wind * 2.0) * (float(f[3]) * 0.6)
		_mood.draw_line(p, p + tail, Color(1, 1, 1, 0.35), float(f[3]) * 0.8, true)
		_mood.draw_circle(p, float(f[3]), Color(1, 1, 1, 0.7))
	# Wind streaks from Grade VI.
	if wind > 0.0:
		for s in _streaks:
			var p := Vector2((float(s[0]) - 0.15) * size.x, float(s[1]) * size.y)
			_mood.draw_line(p, p + Vector2(float(s[3]), float(s[3]) * 0.08), Color(1, 1, 1, 0.12 * wind), 1.4, true)


func _draw_shade() -> void:
	ArtScreen.draw_left_shade(_shade, size, 0.52, 0.8)
	# And from the right, behind the kit.
	var steps := 14
	var reach := 0.5
	for i in steps:
		var x0 := size.x * (1.0 - reach * i / steps)
		var x1 := size.x * (1.0 - reach * (i + 1) / steps)
		var a0 := 0.72 * pow(1.0 - float(i) / steps, 1.4)
		var a1 := 0.72 * pow(1.0 - float(i + 1) / steps, 1.4)
		var c0 := Color(0.07, 0.04, 0.04, a0)
		var c1 := Color(0.07, 0.04, 0.04, a1)
		_shade.draw_polygon(PackedVector2Array([Vector2(x1, 0), Vector2(x0, 0), Vector2(x0, size.y), Vector2(x1, size.y)]), PackedColorArray([c1, c0, c0, c1]))
	UIStyle.draw_vgradient(_shade, Rect2(0, size.y * 0.82, size.x, size.y * 0.18), Color(0.05, 0.03, 0.03, 0), Color(0.05, 0.03, 0.03, 0.6))


func _draw_ui() -> void:
	if profile == null:
		return
	var k := _k()
	var x := _left_x()
	var y := size.y * 0.09
	# Kicker and title, like the main menu's.
	var kick := "NEW RUN"
	var kf := UIStyle.body_heavy()
	var kw := kf.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
	UIStyle.draw_ribbon(_ui, Rect2(Vector2(x - 4, y), Vector2(kw + 42 * k, 26 * k)), UIStyle.BURNT_DEEP, 10 * k)
	_ui.draw_string(kf, Vector2(x + 14 * k, y + 18 * k), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UIStyle.CREAM)
	y += 36 * k
	var f := UIStyle.display_font(900)
	var fs := int(50 * k)
	for word in ["CHOOSE YOUR", "CLIMB"]:
		var pos := Vector2(x, y + fs)
		_ui.draw_string_outline(f, pos + Vector2(0, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.08, 0.04, 0.03, 0.55))
		_ui.draw_string_outline(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UIStyle.INK)
		_ui.draw_string(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.CREAM if word != "CLIMB" else UIStyle.SANDSTONE_LIGHT)
		y += fs * 1.02
	# The grade row.
	_row_heading(Vector2(x, _tablet_rects[0].position.y - 12 * k), "GRADE  ·  %s LADDER" % Unlocks.kit_preset(chosen_kit()).display_name.to_upper(), _focus == ROW_GRADE)
	for i in _tablet_rects.size():
		_draw_tablet(i, _tablet_rects[i], k)
	var g := chosen_grade()
	var name := "STANDARD" if g == 0 else "GRADE %s  ·  %s" % [ROMAN[g], DifficultyGrades.name_of(g).to_upper()]
	var col := UIStyle.CREAM.lerp(Color("bcd6f2"), clampf(_mood_v / 8.0, 0.0, 1.0))
	var ny: float = (_tablet_rects[0] as Rect2).end.y + 40 * k
	_ui.draw_string_outline(UIStyle.display_font(800), Vector2(x, ny), name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), 5, UIStyle.INK)
	_ui.draw_string(UIStyle.display_font(800), Vector2(x, ny), name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), col)
	# The kit side: seals, name, fan.
	var r := _right_rect()
	_row_heading(Vector2(r.position.x + r.size.x * 0.5, _seal_rects[0].position.y - 12 * k), "STARTING KIT", _focus == ROW_KIT, true)
	var ids: Array = Unlocks.KITS.keys()
	for i in ids.size():
		_draw_seal(StringName(ids[i]), _seal_rects[i], k)
	var preset := Unlocks.kit_preset(chosen_kit())
	var ky := _fan_y() + CardView.COMPACT_SIZE.y * k + 50 * k
	UIStyle.draw_text_centered(_ui, UIStyle.display_font(800), Vector2(r.get_center().x, ky), preset.display_name.to_upper(), int(28 * k), UIStyle.SANDSTONE_LIGHT, 5)
	if _kits.size() > 1:
		var aw := 150.0 * k + UIStyle.display_font(800).get_string_size(preset.display_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k)).x * 0.5
		var a := Color(UIStyle.CREAM, 0.9 if _focus == ROW_KIT else 0.45)
		_arrow(Vector2(r.get_center().x - aw * 0.62, ky), -1, 9 * k, a)
		_arrow(Vector2(r.get_center().x + aw * 0.62, ky), 1, 9 * k, a)


func _row_heading(p: Vector2, text: String, focused: bool, centered: bool = false) -> void:
	var k := _k()
	var fs := int(13 * k)
	var font := UIStyle.body_heavy()
	var tw := font.get_string_size(text + "   ← →", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := p.x - tw * 0.5 if centered else p.x
	var col := UIStyle.GOLD if focused else UIStyle.SANDSTONE_LIGHT
	if focused:
		UIStyle.draw_diamond(_ui, Vector2(x - 12 * k, p.y - fs * 0.35), 4.5 * k, UIStyle.BURNT)
	_ui.draw_string(font, Vector2(x, p.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_ui.draw_string(font, Vector2(x + w + 10 * k, p.y), "← →", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIStyle.CREAM_DIM, 0.8 if focused else 0.4))


func _draw_tablet(i: int, r: Rect2, k: float) -> void:
	var open := i <= _top()
	var sel := i == chosen_grade()
	var appear := clampf(intro * 3.0 - i * 0.12, 0.0, 1.0)
	if appear <= 0.0:
		return
	var lift := (8.0 * k if sel else 0.0) + (1.0 - appear) * 20.0
	r.position.y -= lift
	# A carved stone with a pointed top.
	var top := r.size.y * 0.16
	var pts := PackedVector2Array([r.position + Vector2(0, top), r.position + Vector2(r.size.x * 0.5, 0), r.position + Vector2(r.size.x, top), r.end, Vector2(r.position.x, r.end.y)])
	var fill := UIStyle.SANDSTONE if open else Color(0.17, 0.14, 0.13)
	if sel:
		fill = UIStyle.BURNT.lerp(Color("6f8fb8"), clampf(_mood_v / 8.0, 0.0, 1.0) * 0.7)
		_ui.draw_circle(r.get_center(), r.size.x * 0.8, Color(fill, 0.2 + 0.08 * sin(_time * 3.0)))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(2, 4))
	_ui.draw_colored_polygon(shadow, Color(0, 0, 0, 0.45 * appear))
	_ui.draw_colored_polygon(pts, Color(fill, appear))
	var rim := pts.duplicate()
	rim.append(pts[0])
	_ui.draw_polyline(rim, Color(UIStyle.INK if open else Color(0.05, 0.03, 0.03), appear), 2.0 * k, true)
	if sel:
		_ui.draw_polyline(rim, Color(UIStyle.GOLD, appear), 1.4 * k, true)
	var c := r.get_center() + Vector2(0, top * 0.35)
	if open:
		var label: String = "0" if i == 0 else ROMAN[i]
		var fs := int((15 if label.length() < 3 else (12 if label.length() == 3 else 10)) * k)
		UIStyle.draw_text_centered(_ui, UIStyle.display_font(800), c, label, fs, Color(UIStyle.CREAM if sel else UIStyle.INK, appear))
	else:
		HudIcon.paint(_ui, HudIcon.Kind.LOCK, c, 16 * k, Color(UIStyle.CREAM_DIM, 0.7 * appear))
	# This kit reached the summit here: a chalk tick over the tablet's corner.
	if open and profile.kit_summited(chosen_kit(), i):
		var b := Vector2(r.end.x - 4 * k, r.position.y + top * 0.6)
		var tick := PackedVector2Array([b + Vector2(-5, -1) * k, b + Vector2(-1.5, 3) * k, b + Vector2(6, -6) * k])
		_ui.draw_polyline(tick, Color(0.08, 0.05, 0.04, 0.6 * appear), 4.5 * k, true)
		_ui.draw_polyline(tick, Color(0.97, 0.96, 0.9, appear), 2.4 * k, true)


func _draw_seal(id: StringName, r: Rect2, k: float) -> void:
	var open := Unlocks.kit_unlocked(id, profile)
	var sel := id == chosen_kit()
	var c := r.get_center()
	var rad := r.size.x * 0.5 * (1.12 if sel else 1.0)
	if sel:
		_ui.draw_circle(c, rad * 1.45, Color(UIStyle.GOLD, 0.18 + 0.07 * sin(_time * 3.0)))
	_ui.draw_circle(c + Vector2(1.5, 3), rad, Color(0, 0, 0, 0.45))
	_ui.draw_circle(c, rad, (UIStyle.BURNT_DEEP if sel else UIStyle.EARTH) if open else Color(0.16, 0.13, 0.12))
	_ui.draw_arc(c, rad, 0, TAU, 40, UIStyle.GOLD if sel else (UIStyle.SANDSTONE if open else Color(UIStyle.CREAM_DIM, 0.35)), 2.0 * k, true)
	_ui.draw_arc(c, rad * 0.78, 0, TAU, 40, Color(UIStyle.CREAM, 0.25 if open else 0.1), 1.0, true)
	var emblem := ArtSlots.texture("kits", [id])
	if emblem != null:
		# A painted emblem fills the seal, dimmed when locked.
		ArtSlots.draw_circle_texture(_ui, emblem, c, rad * 0.9, Color.WHITE if open else Color(0.35, 0.33, 0.33))
		_ui.draw_arc(c, rad, 0, TAU, 40, UIStyle.GOLD if sel else (UIStyle.SANDSTONE if open else Color(UIStyle.CREAM_DIM, 0.35)), 2.0 * k, true)
		if not open:
			HudIcon.paint(_ui, HudIcon.Kind.LOCK, c, 16 * k, Color(UIStyle.CREAM, 0.8))
		return
	if open:
		var name := Unlocks.kit_preset(id).display_name
		var initial := name.substr(0, 1) if not name.begins_with("Trader") else "T"
		if id == Unlocks.STARTER_KIT:
			initial = "S"
		UIStyle.draw_text_centered(_ui, UIStyle.display_font(900), c + Vector2(0, 1), initial, int(20 * k), UIStyle.CREAM if sel else UIStyle.SANDSTONE_LIGHT, 4)
	else:
		HudIcon.paint(_ui, HudIcon.Kind.LOCK, c, 16 * k, Color(UIStyle.CREAM_DIM, 0.6))


func _arrow(c: Vector2, dir: int, s: float, col: Color) -> void:
	_ui.draw_colored_polygon(PackedVector2Array([c + Vector2(dir * s, -s * 0.2), c + Vector2(-dir * s * 0.4, -s * 1.1), c + Vector2(-dir * s * 0.4, s * 0.7)]), col)


# ---- Input -------------------------------------------------------------------------------

func _set_focus(i: int) -> void:
	_focus = clampi(i, 0, 3)
	start_button.focused = _focus == ROW_START
	back_button.focused = _focus == ROW_BACK
	_ui.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _tablet_rects.size():
			if (_tablet_rects[i] as Rect2).grow(4).has_point(event.position):
				_set_focus(ROW_GRADE)
				if i <= _top():
					set_grade(i)
				else:
					MenuSounds.play(&"back")
		var ids: Array = Unlocks.KITS.keys()
		for i in _seal_rects.size():
			if (_seal_rects[i] as Rect2).grow(4).has_point(event.position):
				_set_focus(ROW_KIT)
				var at := _kits.find(StringName(ids[i]))
				if at >= 0:
					set_kit(at)
				else:
					MenuSounds.play(&"back")
	if event is InputEventMouseButton:
		accept_event()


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
			_set_focus(posmod(_focus - 1, 4))
			MenuSounds.play(&"hover")
		KEY_DOWN:
			_set_focus(posmod(_focus + 1, 4))
			MenuSounds.play(&"hover")
		KEY_LEFT, KEY_RIGHT:
			var dir := -1 if keycode == KEY_LEFT else 1
			if _focus == ROW_GRADE:
				set_grade(_grade + dir)
			elif _focus == ROW_KIT:
				set_kit(_kit_i + dir)
			else:
				_set_focus(ROW_BACK if dir < 0 else ROW_START)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _focus == ROW_BACK:
				back_button.press()
			else:
				start_button.press()
