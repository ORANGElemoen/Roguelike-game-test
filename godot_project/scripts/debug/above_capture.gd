extends SceneTree
## Pictures of the climb above the summit: the question after a summit (the
## real pick screen) and a pitch above it (the real pitch screen, built from
## ExpeditionState.make_pitch for the third pitch above). The full game scene
## isn't used because its 3D map won't draw on this headless renderer.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/above_capture.gd -- --out=DIR

var out_dir := "user://above"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := TextureRect.new()
	bg.texture = ScreenArt.act_backdrop(2)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var pick := PitchPickScreen.new()
	root.add_child(pick)
	await _frames(3)
	var ask := func() -> void:
		await pick.ask("SUMMIT!", "Old Tally keeps going above the summit. Your summit is counted. Climb on, each pitch harder than the last, until you fall?", "Climb above the summit", "Head down")
	ask.call()
	await _frames(10)
	await _shot("1_climb_above_question")
	pick._finish(-1)
	pick.queue_free()
	bg.queue_free()
	await _frames(3)
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 7, 0, &"alpinist")
	e.begin_pitch_run()
	e.above = 2
	e.above_metres = 141.0
	var node := e.above_node(2)
	var s: PitchScreen = load("res://scenes/pitch/pitch_screen.tscn").instantiate()
	s.act = node.act
	s.pitch = e.make_pitch(node)
	s.deck_keys = e.climb_deck + ["send_it", "quick_feet", "in_the_zone", "clip_in"]
	s.gear = [&"chalk_bag", &"crimp_tape", &"ice_axe"]
	s.grip = 38
	s.header_kicker = "ABOVE THE SUMMIT  ·  PITCH 3  ·  141 M ABOVE · STORM"
	s.header_title = node.title()
	root.add_child(s)
	await _frames(30)
	await _shot("2_pitch_above_the_summit")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _frames(k: int) -> void:
	for i in k:
		await process_frame
