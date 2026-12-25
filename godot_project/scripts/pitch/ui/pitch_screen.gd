class_name PitchScreen
extends Control
## The v0.3 climbing screen (scenes/pitch/pitch_screen.tscn). Shows one
## pitch run by PitchRunner and passes the player's choices to it.
##
## Keys: 1-5 (or Q W E R T) pick a card, the same key again or Enter plays
## it; a click plays at once. Space or End turn ends the turn. After the
## pitch, Enter or Continue leaves (signal finished).
##
## Set before adding to the tree: pitch, deck_keys, gear, grip, max_grip,
## fingertips_ready, pitches_topped, act, header texts.
##
## Command line (this scene on its own): --smoke plays a pitch with the bot
## and quits; --capture-pitch=DIR saves screenshots (needs a display).

signal finished(result: PitchResult)

const HAND_KEYS := ["1", "2", "3", "4", "5", "6", "7", "8"]
const HAND_KEYS_ALT := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I]

var pitch: PitchDefinition
var deck_keys: Array = []
var gear: Array = []
var grip: int = 60
var max_grip: int = 60
var fingertips_ready: bool = true
var pitches_topped: int = 0
var act: int = 0
var header_kicker: String = "ACT I · THE LOWER SLOPES"
var header_title: String = "Pitch"
var pause_hint: bool = false
## Play the pitch with the bot (smoke runs, the expedition autopilot).
var auto_play: bool = false
## Seconds between the bot's cards when auto_play (0 = instant).
var auto_delay: float = 0.0

var runner: PitchRunner
var wall: PitchWall
var hand_box: Control
var views: Array[PitchCardView] = []
var selected: int = -1
var busy: bool = false
var done: bool = false
var _stats: PitchPanel
var _intent: PitchPanel
var _rack: PitchPanel
var _count: PitchPanel
var _header: PitchPanel
var _end_btn: Button
var _result: PitchPanel
var _count_steps: Array = []
var _count_shown: int = 0
var _count_total: float = 0.0
var _count_title: String = ""
var _flash_gear: StringName = &""
var _float_texts: Array = []
var _shake: float = 0.0
var _grip_shown: float = 60.0
var _last_damage: Dictionary = {}
var _bot: PitchBot
var _hover_index: int = -1
var _capture_dir: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	_parse_cmdline()
	if pitch == null:
		# On its own: an Act II pitch with a mid-run Hum deck.
		act = 1
		pitch = PitchDefinition.make(86.0, act, 7)
		deck_keys = PitchCardLibrary.starter_deck(&"hum") + ["quick_feet", "flash+", "send_it", "clip_in", "read_the_route"]
		gear = [&"chalk_bag", &"crimp_tape", &"ice_axe"]
		grip = 44
		header_kicker = "ACT II · THE GLACIER · PITCH 3 OF 6"
		header_title = "The Blue Corner"
	runner = PitchRunner.new()
	runner.setup(pitch, deck_keys, gear, grip, max_grip, fingertips_ready, pitches_topped)
	_grip_shown = grip
	_build()
	runner.start()
	_refresh_hand()
	PitchAudio.play_music(("music/challenge_act%d" if pitch.is_crux else "music/climb_act%d") % (act + 1))
	if auto_play:
		_bot = PitchBot.new(PitchBot.Style.SKILLED, pitch.seed)
		_autoplay.call_deferred()
	elif _capture_dir != "":
		_capture.call_deferred()


## Screenshots for reports: a turn, a card's preview, a move's count, the
## mountain's hit and the result.
func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var shot := func(name: String) -> void:
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_capture_dir.path_join(name + ".png"))
	await shot.call("1_turn_start")
	var bot := PitchBot.new(PitchBot.Style.SKILLED, 3)
	var plan := bot.best_plan(runner)
	var first := -1
	for j in runner.hand.size():
		if not plan.is_empty() and runner.hand[j].key() == plan[-1]:
			first = j
	if first >= 0:
		selected = first
		_update_cards()
		views[first].set_lift(1.0)
		await shot.call("2_card_preview")
	selected = -1
	for key in plan:
		for j in runner.hand.size():
			if runner.hand[j].key() == key and runner.can_play(j):
				await play_card(j)
				break
	await shot.call("3_move_count")
	if not runner.is_over():
		await end_turn()
		await shot.call("4_after_the_hit")
	while not runner.is_over():
		var p2 := bot.best_plan(runner)
		for key in p2:
			for j in runner.hand.size():
				if runner.hand[j].key() == key and runner.can_play(j):
					await play_card(j)
					break
		if not runner.is_over():
			await end_turn()
	await shot.call("5_result")
	get_tree().quit(0)


func _parse_cmdline() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-pitch="):
			_capture_dir = a.get_slice("=", 1)
		if a == "--smoke":
			auto_play = true
			finished.connect(func(r: PitchResult) -> void:
				print("pitch smoke: %s %s m in %d turns, Grip %d -> %d" % ["TOPPED" if r.topped else "FELL", PitchFormat.metres(r.metres), r.turns, r.grip_before, r.grip_after])
				get_tree().quit(0))


# ---- Layout ------------------------------------------------------------------

func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = ScreenArt.act_backdrop(act)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.55, 0.55, 0.62)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.05, 0.07, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var W := size.x
	_header = PitchPanel.make(self, Rect2(24, 12, 560, 52), _paint_header)
	wall = PitchWall.new()
	wall.position = Vector2(326, 64)
	wall.size = Vector2(300, 400)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wall)
	wall.set_pitch(pitch)
	_stats = PitchPanel.make(self, Rect2(24, 70, 280, 330), _paint_stats)
	_intent = PitchPanel.make(self, Rect2(W - 624, 64, 600, 120), _paint_intent)
	_rack = PitchPanel.make(self, Rect2(W - 624, 196, 600, 128), _paint_rack)
	_count = PitchPanel.make(self, Rect2(W - 624, 336, 600, 128), _paint_count)
	_end_btn = Button.new()
	_end_btn.text = "END TURN  (Space)"
	_end_btn.position = Vector2(24, 410)
	_end_btn.size = Vector2(280, 54)
	_end_btn.add_theme_font_override("font", UIStyle.display_font(800))
	_end_btn.add_theme_font_size_override("font_size", 20)
	_end_btn.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.BURNT_DEEP, 12, UIStyle.BURNT, 2, 4))
	_end_btn.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.BURNT, 12, UIStyle.GOLD, 2, 6))
	_end_btn.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.BURNT_DEEP.darkened(0.2), 12, UIStyle.GOLD, 2))
	_end_btn.add_theme_color_override("font_color", UIStyle.CREAM)
	_end_btn.pressed.connect(end_turn)
	_end_btn.focus_mode = Control.FOCUS_NONE
	add_child(_end_btn)
	hand_box = Control.new()
	hand_box.position = Vector2(0, size.y - 250)
	hand_box.size = Vector2(W, 250)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)
	_result = PitchPanel.make(self, Rect2(W * 0.5 - 300, 170, 600, 300), _paint_result)
	_result.visible = false
	_result.z_index = 50


# ---- Hand --------------------------------------------------------------------

func _refresh_hand() -> void:
	for v in views:
		v.queue_free()
	views.clear()
	var n := runner.hand.size()
	var gap := 12.0
	var cw := PitchCardView.SIZE.x
	if n > 5:
		gap = -24.0
	var total := n * cw + (n - 1) * gap
	var x0 := (size.x - total) * 0.5
	for i in n:
		var v := PitchCardView.new().setup(runner.hand[i], HAND_KEYS[i] if i < HAND_KEYS.size() else "")
		v.home = Vector2(x0 + i * (cw + gap), 12)
		v.position = v.home
		v.pressed.connect(_on_card_pressed)
		v.hover_changed.connect(_on_card_hover)
		hand_box.add_child(v)
		views.append(v)
	_update_cards()


func _update_cards() -> void:
	for i in views.size():
		var v := views[i]
		v.playable = runner.can_play(i) and not busy and not done
		v.reason = runner.why_not(i)
		v.selected = i == selected
		v.live_metres = runner.score_move(v.card).metres if v.card.kind == PitchCard.Kind.MOVE else -1.0
		v.queue_redraw()
	_update_ghost()
	_stats.queue_redraw()
	_intent.queue_redraw()
	_rack.queue_redraw()
	_header.queue_redraw()
	_end_btn.disabled = busy or done


func _on_card_hover(v: PitchCardView, on: bool) -> void:
	_hover_index = views.find(v) if on else (-1 if views.find(v) == _hover_index else _hover_index)
	_update_ghost()


func _update_ghost() -> void:
	var i := selected if selected >= 0 else _hover_index
	if i >= 0 and i < runner.hand.size() and runner.can_play(i) and not busy:
		var pv := runner.preview_play(i)
		wall.ghost = float(pv.get("height", runner.height))
	else:
		wall.ghost = -1.0


func _on_card_pressed(v: PitchCardView) -> void:
	var i := views.find(v)
	if i < 0:
		return
	play_card(i)


func play_card(i: int) -> void:
	if busy or done:
		return
	if not runner.can_play(i):
		PitchAudio.sfx("ui_back", 1.0, -6.0)
		if i < views.size():
			_float(views[i].global_position + Vector2(20, -10) - global_position, runner.why_not(i), UIStyle.BAD)
		return
	busy = true
	selected = -1
	_hover_index = -1
	var c := runner.hand[i]
	PitchAudio.sfx("card_drop_play", randf_range(0.97, 1.03), -3.0)
	var rec := runner.play(i)
	await _present_play(rec, c)
	busy = false
	_refresh_hand()
	if runner.topped:
		await _finish()


func _present_play(rec: Dictionary, c: PitchCard) -> void:
	_grip_shown = runner.grip
	if c.kind == PitchCard.Kind.MOVE:
		_count_title = c.display_title()
		_count_steps = rec.steps
		_count_shown = 0
		_count_total = 0.0
		var fast := auto_play and auto_delay <= 0.0
		for k in _count_steps.size():
			_count_shown = k + 1
			_flash_gear = _count_steps[k].get("gear", &"")
			PitchAudio.sfx("score_tick" if _count_steps[k].op != "x" else "score_mult_hit", 1.0 + 0.07 * k, -6.0)
			_count.queue_redraw()
			_rack.queue_redraw()
			if not fast:
				await get_tree().create_timer(0.09, false).timeout
		_count_total = rec.metres
		_flash_gear = &""
		_count.queue_redraw()
		_rack.queue_redraw()
		PitchAudio.sfx("grab_rock", randf_range(0.9, 1.1), -4.0)
		wall.climb_to(runner.height, 0.0 if fast else 0.4)
		var big: bool = float(rec.metres) >= pitch.height * 0.5
		if big:
			_shake = 0.5
			PitchAudio.sfx("combo_big", 1.0, -4.0)
		_float(Vector2(wall.position.x + 170, wall.position.y + wall.y_of(runner.height) - 20), "+%s m" % PitchFormat.metres(rec.metres), UIStyle.GOLD, 28 if big else 22)
		if not fast:
			await get_tree().create_timer(0.25, false).timeout
	else:
		var msg := c.display_title()
		if c.fx.has("brace") or c.fx.has("brace_mult") or c.fx.has("brace_missing"):
			msg = "Brace %d" % runner.brace
			PitchAudio.sfx("rope_clip", 1.0, -4.0)
		elif c.fx.has("pace"):
			msg = "Pace +%d" % runner.pace
			PitchAudio.sfx("momentum_gain", 1.0, -5.0)
		elif c.fx.has("heal"):
			msg = "+%d Grip" % int(c.fx.heal)
			PitchAudio.sfx("grip_restored", 1.0, -4.0)
		elif c.kind == PitchCard.Kind.POWER:
			msg = "%s: all pitch" % c.display_title()
			PitchAudio.sfx("card_upgrade", 1.0, -4.0)
		elif c.fx.has("draw"):
			PitchAudio.sfx("card_draw", 1.0, -6.0)
		_float(Vector2(140, 250), msg, UIStyle.COOL, 20)
		if not (auto_play and auto_delay <= 0.0):
			await get_tree().create_timer(0.15, false).timeout


func end_turn() -> void:
	if busy or done or runner.is_over():
		return
	busy = true
	selected = -1
	_update_cards()
	var rec := runner.end_turn()
	_last_damage = rec
	var dmg := int(rec.get("damage", 0))
	var blocked := int(rec.get("blocked", 0))
	var fast := auto_play and auto_delay <= 0.0
	var it: Dictionary = rec.get("intent", {})
	match int(it.get("kind", 0)):
		PitchDefinition.IntentKind.GUST:
			PitchAudio.sfx("wind_gust", 1.0, -3.0)
		PitchDefinition.IntentKind.SERAC:
			PitchAudio.sfx("ice_crack", 0.8, -2.0)
		_:
			PitchAudio.sfx("rockfall", 1.0, -3.0)
	if dmg > 0:
		_shake = 0.35 + minf(0.5, dmg / 30.0)
		PitchAudio.sfx("grip_lost", 1.0, -3.0)
		_float(Vector2(140, 120), "-%d Grip" % dmg, UIStyle.BAD, 26)
	elif blocked > 0:
		PitchAudio.sfx("hazard_warded", 1.0, -3.0)
		_float(Vector2(140, 200), "Blocked %d" % blocked, UIStyle.COOL, 22)
	if rec.get("fingertips", false):
		PitchAudio.play_sting("top_out")
		_float(Vector2(size.x * 0.5 - 120, 140), "FINGERTIPS! Hanging on with %d Grip" % runner.grip, UIStyle.GOLD, 24)
	var tw := create_tween()
	tw.tween_property(self, "_grip_shown", float(runner.grip), 0.0 if fast else 0.4)
	tw.tween_callback(_stats.queue_redraw)
	if not fast:
		await get_tree().create_timer(0.55, false).timeout
	busy = false
	if runner.fell:
		wall.fell = true
		PitchAudio.sfx("fall_rope_whip", 1.0, -2.0)
		await _finish()
		return
	PitchAudio.sfx("card_shuffle", 1.0, -10.0)
	_count_steps = []
	_count_total = 0.0
	_count.queue_redraw()
	_refresh_hand()


func _finish() -> void:
	done = true
	_update_cards()
	if runner.topped:
		PitchAudio.sfx("top_out", 1.0, -2.0)
		if runner.overshoot() > 0.0:
			PitchAudio.play_sting("target_reached")
	_result.visible = true
	_result.queue_redraw()
	if auto_play:
		await get_tree().create_timer(0.05 if auto_delay <= 0.0 else 1.0, false).timeout
		_leave()


func _leave() -> void:
	if not done or not _result.visible:
		return
	_result.visible = false
	finished.emit(runner.result())


func _autoplay() -> void:
	while is_inside_tree() and not runner.is_over():
		var played := false
		# Like PitchBot.play_turn: play the plan, and plan again when a card
		# draws new ones.
		var replans := 0
		while replans < 6 and not runner.is_over():
			replans += 1
			var plan := _bot.best_plan(runner)
			var drew := false
			for key in plan:
				var i := -1
				for j in runner.hand.size():
					if runner.hand[j].key() == key:
						i = j
						break
				if i < 0 or not runner.can_play(i):
					continue
				var size_before := runner.hand.size()
				await play_card(i)
				played = true
				if auto_delay > 0.0:
					await get_tree().create_timer(auto_delay, false).timeout
				if runner.is_over():
					break
				if runner.hand.size() >= size_before:
					drew = true
					break
			if not drew:
				break
		if runner.is_over():
			break
		await end_turn()
		if auto_delay > 0.0:
			await get_tree().create_timer(auto_delay, false).timeout
		elif not played:
			await get_tree().process_frame


# ---- Input -------------------------------------------------------------------

## Esc clears a picked card first; with nothing picked it pauses (GameShell).
func wants_escape() -> bool:
	return selected >= 0


## True once the pitch is over and its result is on screen.
func is_section_over() -> bool:
	return done


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if done:
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_leave()
			get_viewport().set_input_as_handled()
		return
	var idx := -1
	var label := OS.get_keycode_string(e.keycode)
	if label in HAND_KEYS:
		idx = HAND_KEYS.find(label)
	elif e.keycode in HAND_KEYS_ALT:
		idx = HAND_KEYS_ALT.find(e.keycode)
	if idx >= 0 and idx < views.size():
		if selected == idx:
			play_card(idx)
		else:
			selected = idx
			PitchAudio.sfx("card_pickup", 1.0, -8.0)
			_update_cards()
			for v in views:
				v.set_lift(1.0 if v.selected else 0.0)
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if selected >= 0:
			play_card(selected)
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_SPACE:
		end_turn()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and selected >= 0:
		selected = -1
		_update_cards()
		for v in views:
			v.set_lift(0.0)
		get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if done and e is InputEventMouseButton and e.pressed:
		_leave()


# ---- Drawing -----------------------------------------------------------------

func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 14.0
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
	for f in _float_texts:
		f.t += delta
	_float_texts = _float_texts.filter(func(f) -> bool: return f.t < 1.4)
	if not _float_texts.is_empty() or _shake > 0.0:
		queue_redraw()


func _float(at: Vector2, text: String, col: Color, size_px: int = 20) -> void:
	_float_texts.append({"at": at, "text": text, "col": col, "size": size_px, "t": 0.0})
	queue_redraw()


func _draw() -> void:
	for f in _float_texts:
		var a := clampf(1.4 - f.t, 0.0, 1.0)
		var p: Vector2 = f.at + Vector2(0, -40.0 * f.t)
		draw_string_outline(UIStyle.display_font(800), p, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, 6, Color(0.05, 0.03, 0.03, a))
		draw_string(UIStyle.display_font(800), p, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, Color(f.col, a))


func _paint_header(ci: Control) -> void:
	ci.draw_string(UIStyle.body_heavy(), Vector2(0, 16), header_kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	var t := header_title + ("   ·   turn %d" % runner.turn if runner.turn > 0 else "")
	ci.draw_string(UIStyle.display_font(800), Vector2(0, 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UIStyle.CREAM)


func _paint_stats(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 12, Color(UIStyle.CHARCOAL, 0.9))
	var f := UIStyle.display_font(800)
	var b := UIStyle.body_heavy()
	# Grip bar.
	ci.draw_string(b, Vector2(16, 26), "GRIP  your life", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GRIP)
	var bar := Rect2(16, 34, r.size.x - 32, 26)
	ci.draw_style_box(UIStyle.box(UIStyle.GRIP_DEEP.darkened(0.5), 6), bar)
	var frac := clampf(_grip_shown / max_grip, 0.0, 1.0)
	ci.draw_style_box(UIStyle.box(UIStyle.GRIP, 6), Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)))
	UIStyle.draw_text_centered(ci, f, bar.get_center() + Vector2(0, -1), "%d / %d" % [int(round(_grip_shown)), max_grip], 17, UIStyle.CREAM, 4)
	var pe := runner.preview_end_turn() if not runner.is_over() else {}
	if not pe.is_empty() and int(pe.damage) > 0:
		var after := clampf(float(runner.grip - int(pe.damage)) / max_grip, 0.0, 1.0)
		ci.draw_rect(Rect2(bar.position.x + bar.size.x * after, bar.position.y, bar.size.x * (frac - after), bar.size.y), Color(UIStyle.BAD, 0.45 + 0.2 * sin(Time.get_ticks_msec() / 200.0)))
		ci.draw_string(b, Vector2(16, 78), "End turn now: -%d Grip%s" % [int(pe.damage), "  FALL!" if pe.falls else ("  (Fingertips)" if pe.fingertips else "")], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 13, UIStyle.BAD)
	elif not pe.is_empty():
		ci.draw_string(b, Vector2(16, 78), "End turn now: no Grip lost", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 13, UIStyle.GOOD)
	# Stamina pips.
	ci.draw_string(b, Vector2(16, 110), "STAMINA  this turn", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.STAMINA)
	var pips := maxi(runner.stamina, PitchRunner.STAMINA)
	for i in pips:
		var c := Vector2(30 + i * 34, 134)
		UIStyle.draw_gem(ci, c, 13, UIStyle.STAMINA if i < runner.stamina else UIStyle.CHARCOAL_3, UIStyle.STAMINA_DEEP if i < runner.stamina else UIStyle.CHARCOAL_2)
	# Brace, Pace, Flow.
	var rows := [
		["BRACE", str(runner.brace), "blocks the next hit", UIStyle.COOL],
		["PACE", "+%d m" % runner.pace, "on every move", UIStyle.MOMENTUM],
		["FLOW", PitchFormat.mult(runner.flow), "rises with each move this turn", UIStyle.GOLD],
	]
	var y := 172.0
	for row in rows:
		ci.draw_string(b, Vector2(16, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, row[3])
		ci.draw_string(f, Vector2(90, y + 2), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.CREAM)
		ci.draw_string(UIStyle.body_font(), Vector2(16, y + 20), row[2], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 12, UIStyle.CREAM_DIM)
		y += 46
	var piles := "Draw %d · Discard %d" % [runner.draw_pile.size(), runner.discard.size()]
	if not runner.powers.is_empty():
		var names: PackedStringArray = []
		for p in runner.powers:
			names.append(p.display_title())
		piles = "Powers: " + ", ".join(names)
	ci.draw_string(UIStyle.body_font(), Vector2(16, r.size.y - 12), piles, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 12, UIStyle.CREAM_DIM)


func _paint_intent(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(Color(0.24, 0.09, 0.1, 0.94), 14, Color(0.94, 0.43, 0.35), 3, 6), r)
	if runner.turn == 0 or runner.is_over():
		return
	var it := runner.intent()
	var nx := runner.next_intent()
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "THE MOUNTAIN, AT THE END OF THIS TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.75, 0.68))
	ci.draw_string(UIStyle.display_font(900), Vector2(18, 70), String(it.text), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 34, UIStyle.CREAM)
	var then := "Then: %s.   The mountain hits a little harder every turn." % nx.text
	ci.draw_string(UIStyle.body_bold(), Vector2(18, 100), then, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, Color(1, 0.8, 0.75))


func _paint_rack(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 12, Color(UIStyle.CHARCOAL, 0.88))
	ci.draw_string(UIStyle.body_heavy(), Vector2(16, 22), "GEAR RACK  fires left to right on every move", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	for i in PitchGear.RACK_SIZE:
		var tile := Rect2(16 + i * 114, 32, 104, 84)
		if i < runner.gear.size():
			var g := PitchGear.get_gear(runner.gear[i])
			var lit := runner.gear[i] == _flash_gear
			ci.draw_style_box(UIStyle.box(UIStyle.CHARCOAL_3 if not lit else UIStyle.BURNT_DEEP, 10, UIStyle.GOLD if lit else UIStyle.SANDSTONE, 3 if lit else 2), tile)
			ci.draw_string(UIStyle.body_heavy(), tile.position + Vector2(8, 20), g.title, HORIZONTAL_ALIGNMENT_LEFT, tile.size.x - 12, 13, UIStyle.CREAM)
			ci.draw_multiline_string(UIStyle.body_font(), tile.position + Vector2(8, 40), g.text, HORIZONTAL_ALIGNMENT_LEFT, tile.size.x - 12, 11, 3, UIStyle.CREAM_DIM)
		else:
			ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL_2, 0.7), 10, UIStyle.CHARCOAL_3, 2), tile)
			UIStyle.draw_text_centered(ci, UIStyle.body_font(), tile.get_center(), "empty", 13, UIStyle.CHARCOAL_3.lightened(0.3))


func _paint_count(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.92), 14, UIStyle.GOLD, 3, 4), r)
	if _count_steps.is_empty():
		ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "YOUR MOVES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD)
		var line := "Moves climb. Brace blocks. Chain moves in one turn for Flow."
		ci.draw_string(UIStyle.body_bold(), Vector2(18, 66), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 15, UIStyle.CREAM_DIM)
		ci.draw_string(UIStyle.body_bold(), Vector2(18, 92), "Climbed %s of %s m this pitch." % [PitchFormat.metres(runner.height), PitchFormat.metres(pitch.height)], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 15, UIStyle.CREAM)
		return
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "LAST MOVE  %s" % _count_title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD)
	var x := 18.0
	var y := 50.0
	for k in mini(_count_shown, _count_steps.size()):
		var s: Dictionary = _count_steps[k]
		var t := ("%s %s" % [s.label, PitchFormat.metres(s.value)]) if s.op == "=" else ("%s %s %s" % [s.op if s.op == "+" else "x", s.label, (PitchFormat.metres(s.value) if s.op == "+" else str(snappedf(s.value, 0.01)))])
		var w := UIStyle.body_heavy().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
		if x + w > r.size.x - 16:
			x = 18.0
			y += 26
		var col := UIStyle.MOMENTUM if s.op == "+" else (UIStyle.BAD if s.op == "x" else UIStyle.CREAM)
		ci.draw_style_box(UIStyle.box(col.darkened(0.6), 6, col, 1), Rect2(x, y - 15, w, 22))
		ci.draw_string(UIStyle.body_heavy(), Vector2(x + 8, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
		x += w + 6
	if _count_total > 0.0:
		ci.draw_string(UIStyle.display_font(900), Vector2(18, r.size.y - 12), "= %s m" % PitchFormat.metres(_count_total), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UIStyle.CREAM)


func _paint_result(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 16, Color(UIStyle.CHARCOAL, 0.97))
	var res := runner.result()
	var f := UIStyle.display_font(900)
	var head := "TOPPED OUT" if res.topped else "FELL"
	if res.topped and res.overshoot >= pitch.height * 0.25:
		head = "SENT IT!"
	UIStyle.draw_text_centered(ci, f, Vector2(r.size.x * 0.5, 56), head, 44, UIStyle.GOLD if res.topped else UIStyle.BAD, 6)
	var lines: PackedStringArray = []
	lines.append("%s of %s m in %d turns" % [PitchFormat.metres(res.metres), PitchFormat.metres(res.height), res.turns])
	if res.overshoot > 0.0:
		lines.append("+%s m past the top" % PitchFormat.metres(res.overshoot))
	lines.append("Grip %d → %d" % [res.grip_before, res.grip_after])
	lines.append("Biggest move: %s m" % PitchFormat.metres(res.biggest_move))
	if res.topped:
		lines.append("+%d Supplies" % res.supplies())
	if res.fingertips_used:
		lines.append("You hung on by your fingertips. The next fall ends the run.")
	var y := 110.0
	for l in lines:
		UIStyle.draw_text_centered(ci, UIStyle.body_bold(), Vector2(r.size.x * 0.5, y), l, 18, UIStyle.CREAM)
		y += 28
	UIStyle.draw_text_centered(ci, UIStyle.body_heavy(), Vector2(r.size.x * 0.5, r.size.y - 22), "Enter to go on", 14, UIStyle.CREAM_DIM)
