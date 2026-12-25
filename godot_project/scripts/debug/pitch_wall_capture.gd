extends SceneTree
## Screenshots of the climbing wall on the pitch screen, for reports: one
## pitch per act (start, a hovered card's ghost, mid-climb), the top, and
## a fall. Each shot is saved whole and as a 2x crop of the wall.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/pitch_wall_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"
const KICKERS := ["ACT I · LOWER SLOPES · SECTION 2 OF 7", "ACT II · THE GLACIER · SECTION 3 OF 7", "ACT III · SUMMIT RIDGE · SECTION 4 OF 7"]
const TITLES := ["The Old Buttress", "The Blue Corner", "The Windswept Ridge"]

var out_dir := "user://pitch_wall"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _make(act: int, seed: int) -> PitchScreen:
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = act
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(act, 2), act, seed)
	s.pitch.title = TITLES[act]
	s.deck_keys = PitchCardLibrary.starter_deck(&"hum") + ["quick_feet", "flash+", "clip_in", "hang_tough"]
	s.gear = [&"chalk_bag", &"ice_axe"]
	s.grip = 44
	s.header_kicker = KICKERS[act]
	s.header_title = s.pitch.title
	root.add_child(s)
	return s


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	for act in 3:
		var s := _make(act, 11 + act)
		await _frames(20)
		await _shot("act%d_start" % (act + 1), s)
		s.wall.ghost = s.pitch.height * 0.3
		await _frames(6)
		await _shot("act%d_ghost" % (act + 1), s)
		s.wall.ghost = -1.0
		s.wall.climb_to(s.pitch.height * 0.55, 0.0)
		await _frames(30)
		await _shot("act%d_mid" % (act + 1), s)
		if act == 1:
			s.wall.climb_to(s.pitch.height + 3.0, 0.0)
			await _frames(30)
			await _shot("top", s)
			s.wall.climb_to(s.pitch.height * 0.4, 0.0)
			s.wall.fell = true
			await _frames(30)
			await _shot("fell", s)
		s.queue_free()
		await _frames(3)
	quit()


func _shot(name: String, s: PitchScreen) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	var r := Rect2i(Vector2i(s.wall.global_position) - Vector2i(20, 20), Vector2i(s.wall.size) + Vector2i(40, 30))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop := img.get_region(r)
	crop.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(name + "_wall.png"))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
