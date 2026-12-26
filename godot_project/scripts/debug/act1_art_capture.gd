extends SceneTree
## Screenshot of an Act I pitch whose first stretch is a dyno band, with a
## rack of the five gear that got cloud pictures (26 Dec 2026). Shows the
## Act I overhang art and the new gear tiles.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/act1_art_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"

var out_dir := "/tmp/act1_art"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = 0
	s.pitch = PitchDefinition.make(60.0, 0, 11)
	s.pitch.bands = [&"dyno", &"dyno", &"jug", &"crimp", &"jug", &"crimp"] as Array[StringName]
	s.pitch.title = "Lower Slopes"
	s.deck_keys = PitchCardLibrary.starter_deck(&"grip")
	s.gear = [&"ice_axe", &"prusik_knot", &"tally_stick", &"summit_flag", &"nanas_rope"]
	s.grip = 80
	s.header_kicker = "ACT I · LOWER SLOPES · STOP 2 OF 7"
	s.header_title = "Lower Slopes"
	s.hints_allowed = false
	root.add_child(s)
	await _frames(25)
	await _shot("act1_art")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
