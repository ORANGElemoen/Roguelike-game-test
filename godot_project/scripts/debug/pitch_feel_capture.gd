extends SceneTree
## Screenshots of the climb's chain effects for reports: the panel after
## one, three and five cards in a turn.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/pitch_feel_capture.gd -- --out=DIR

var out_dir := "user://pitch_feel"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var s: PitchScreen = load("res://scenes/pitch/pitch_screen.tscn").instantiate()
	s.act = 0
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(0, 2), 0, 21)
	s.deck_keys = ["reach", "reach", "flash", "pull_up", "quick_feet", "reach", "flash", "pull_up", "quick_feet", "reach"]
	s.gear = [&"chalk_bag", &"ice_axe"]
	s.grip = 50
	s.header_kicker = "ACT I · LOWER SLOPES · SECTION 2 OF 7"
	s.header_title = "The Old Buttress"
	root.add_child(s)
	for k in 12:
		await process_frame
	var n := 0
	while n < 5 and not s.runner.is_over():
		var ok := -1
		for i in s.runner.hand.size():
			if s.runner.can_play(i):
				ok = i
				break
		if ok < 0:
			break
		await s.play_card(ok)
		n += 1
		if n in [1, 3, 5] or s.runner.is_over():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("chain_%d.png" % n))
	quit()
