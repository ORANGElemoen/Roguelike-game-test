extends SceneTree
## Screenshots of the route hint for reports: the button, a good line on an
## Act II hand, and a turn where the line is to Brace.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/route_hint_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"

var out_dir := "user://route_hint"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _make(seed: int, grip: int) -> PitchScreen:
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = 1
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(1, 2), 1, seed)
	s.pitch.title = "The Blue Corner"
	s.deck_keys = PitchCardLibrary.starter_deck(&"hum") + ["quick_feet", "flash+", "clip_in", "hang_tough"]
	s.gear = [&"chalk_bag", &"ice_axe"]
	s.grip = grip
	s.header_kicker = "ACT II · THE GLACIER · SECTION 3 OF 7"
	s.header_title = s.pitch.title
	root.add_child(s)
	return s


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	var s := _make(7, 44)
	await _frames(20)
	await _shot("1_hint_button")
	s.toggle_hint()
	await _frames(20)
	await _shot("2_good_line")
	s.queue_free()
	await _frames(3)
	# Low Grip against a big hit: look for a hand whose line is Brace.
	for seed in range(1, 60):
		s = _make(seed, 12)
		await _frames(4)
		var all_brace := not s.hint_line.is_empty()
		for j in s.hint_line:
			if s.runner.hand[j].kind == PitchCard.Kind.MOVE:
				all_brace = false
		if all_brace or seed == 59:
			await _frames(16)
			await _shot("3_low_grip_line")
			break
		s.queue_free()
		await _frames(2)
	PitchScreen.hints_shown = false
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
