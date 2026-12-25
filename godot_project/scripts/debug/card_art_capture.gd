extends SceneTree
## Screenshots of the v0.3 card and gear pictures for reports.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/card_art_capture.gd -- --out=DIR [--part=gear]
##   --part=cards (default): every card at real size, 21 to a shot.
##   --part=gear: the climb's hand and gear rack, and a gear pick.

const SCENE := "res://scenes/pitch/pitch_screen.tscn"

var out_dir := "user://card_art_capture"
var part := "cards"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		if a.begins_with("--part="):
			part = a.substr(7)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	if part == "cards":
		await _cards()
	else:
		await _gear()
	print("saved to %s" % ProjectSettings.globalize_path(out_dir))
	quit(0)


func _cards() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.CHARCOAL
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var ids: Array = PitchCardLibrary.rows().keys()
	for page in ceili(ids.size() / 21.0):
		for c in bg.get_children():
			c.queue_free()
		for k in mini(21, ids.size() - page * 21):
			var v := PitchCardView.new().setup(PitchCardLibrary.make(ids[page * 21 + k]))
			v.home = Vector2(38 + (k % 7) * 174, 4 + (k / 7) * 238)
			v.position = v.home
			bg.add_child(v)
		await _frames(10)
		await _shot("all_cards_%d" % (page + 1))


func _gear() -> void:
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = 1
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(1, 2), 1, 7)
	s.pitch.title = "The Blue Corner"
	s.deck_keys = ["body_weight", "mantle", "lock_off", "shake_out", "grind", "body_weight", "mantle", "lock_off", "shake_out", "grind"]
	s.gear = [&"chalk_bag", &"old_cams", &"summiteers_watch", &"jug_gloves", &"crimp_tape"]
	s.grip = 44
	s.header_kicker = "ACT II · THE GLACIER · SECTION 3 OF 7"
	s.header_title = s.pitch.title
	root.add_child(s)
	await _frames(30)
	await _shot("climb_rack_and_hand")
	s.queue_free()
	await _frames(3)
	var pick := PitchPickScreen.new()
	root.add_child(pick)
	pick.choose("STORM PITCH DONE", "Pick a piece of gear for your rack. It fires on every move, left to right.",
		[{"kind": "gear", "id": &"old_cams"}, {"kind": "gear", "id": &"chalk_bag"}, {"kind": "gear", "id": &"summiteers_watch"}, {"kind": "gear", "id": &"jug_gloves"}], "No gear")
	await _frames(20)
	await _shot("gear_pick")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
