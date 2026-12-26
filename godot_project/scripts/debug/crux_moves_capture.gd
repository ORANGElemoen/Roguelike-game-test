extends SceneTree
## Screenshots of each act's major challenge and its own moves (26 Dec
## 2026): the pitch screen two turns in, where the next big move shows.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/crux_moves_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"
const NAMES := ["The Old Buttress", "The Great Icefall", "The Summit"]
const KICKERS := ["ACT I · LOWER SLOPES · STOP 7 OF 7 · MAJOR CHALLENGE", "ACT II · THE GLACIER · STOP 7 OF 7 · MAJOR CHALLENGE", "ACT III · SUMMIT RIDGE · STOP 7 OF 7 · MAJOR CHALLENGE"]

var out_dir := "/tmp/crux_moves"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	for act in 3:
		var s: PitchScreen = load(SCENE).instantiate()
		s.act = act
		s.pitch = PitchDefinition.make(PitchRunSim.crux_height(act), act, 31 + act, true)
		s.pitch.title = NAMES[act]
		s.deck_keys = PitchCardLibrary.starter_deck(&"grip") + ["clip_in", "heel_hook", "flash+", "mantle"]
		s.gear = [&"chalk_bag", &"ice_axe"]
		s.grip = 50
		s.header_kicker = KICKERS[act]
		s.header_title = NAMES[act]
		s.hints_allowed = false
		root.add_child(s)
		await _frames(20)
		await _shot("crux_act%d_turn1" % (act + 1))
		# Turn 1 ends with nothing played: turn 2 shows the next big move.
		await s.end_turn()
		await _frames(30)
		await _shot("crux_act%d_turn2" % (act + 1))
		s.queue_free()
		await _frames(3)
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
