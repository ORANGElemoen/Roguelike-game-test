extends SceneTree
## Screenshots of the pitch screen's turn clarity for reports: the first
## pitch's lesson steps, End turn's outcome states, a move's breakdown on
## hover, the serac warning and Jeff past the top.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/pitch_clarity_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"

var out_dir := "user://pitch_clarity"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _make(p_act: int, guided: bool, seed: int = 7) -> PitchScreen:
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = p_act
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(p_act, 2), p_act, seed)
	s.pitch.title = "The Split Arete" if p_act == 0 else "The Blue Corner"
	s.deck_keys = PitchCardLibrary.starter_deck(&"") if p_act == 0 else PitchCardLibrary.starter_deck(&"hum") + ["quick_feet", "flash+", "clip_in"]
	s.gear = [] if p_act == 0 else [&"chalk_bag", &"ice_axe"]
	s.grip = 60 if p_act == 0 else 44
	s.header_kicker = "ACT I · LOWER SLOPES · SECTION 1 OF 7" if p_act == 0 else "ACT II · THE GLACIER · SECTION 3 OF 7"
	s.header_title = s.pitch.title
	s.guided = guided
	root.add_child(s)
	return s


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	# The lesson, step by step.
	var s := _make(0, true)
	await _frames(20)
	await _shot("1_lesson_moves")
	var move := _index(s, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE)
	await s.play_card(move)
	await _frames(30)
	await _shot("2_lesson_brace")
	await s.play_card(_index(s, func(c: PitchCard) -> bool: return c.id == &"chalk_up"))
	await _frames(30)
	await _shot("3_lesson_end_turn_safe")
	await s.end_turn()
	await _frames(30)
	await _shot("4_lesson_read_the_mountain")
	s.queue_free()
	await _frames(3)
	# A move's breakdown on hover, End turn saying HIT, the serac warning.
	s = _make(1, false)
	await _frames(20)
	s.selected = _index(s, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE)
	s._update_cards()
	for v in s.views:
		v.set_lift(1.0 if v.selected else 0.0)
	await _frames(20)
	await _shot("5_breakdown_hit_and_serac_warning")
	# One Grip left with Fingertips spent: End turn says the run ends.
	s.selected = -1
	s.runner.grip = 3
	s.runner.fingertips_ready = false
	s._grip_shown = 3
	s._update_cards()
	await _frames(10)
	await _shot("6_end_turn_you_fall")
	s.queue_free()
	await _frames(3)
	# Jeff past the top stays on the wall.
	s = _make(0, false)
	await _frames(10)
	s.wall.shown = s.pitch.height * 1.2
	await _frames(10)
	await _shot("7_jeff_past_the_top")
	print("saved to %s" % ProjectSettings.globalize_path(out_dir))
	quit(0)


func _index(s: PitchScreen, f: Callable) -> int:
	for i in s.runner.hand.size():
		if f.call(s.runner.hand[i]) and s.runner.can_play(i):
			return i
	return 0


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
