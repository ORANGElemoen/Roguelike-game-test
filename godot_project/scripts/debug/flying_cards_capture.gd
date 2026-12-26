extends SceneTree
## Frames of the played card flying to the wall, the hand sliding together,
## the hand swept off at End turn and the next hand dealt in (26 Dec 2026).
## Saves numbered frames; join them into a strip or a GIF for reports.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/flying_cards_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"
var out_dir := "/tmp/flying"
var n := 0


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
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(0, 2), 0, 21)
	s.pitch.title = "The Sunlit Buttress"
	s.deck_keys = PitchCardLibrary.starter_deck()
	s.grip = 54
	s.header_kicker = "ACT I · LOWER SLOPES · STOP 2 OF 7"
	s.header_title = "The Sunlit Buttress"
	s.hints_allowed = false
	root.add_child(s)
	await _frames(30)
	await _shot()
	var mv := -1
	for j in s.runner.hand.size():
		if s.runner.hand[j].kind == PitchCard.Kind.MOVE:
			mv = j
			break
	s.play_card(mv)
	for k in 6:
		await _secs(0.06)
		await _shot()
	while s.busy:
		await process_frame
	await _secs(0.1)
	await _shot()
	s.end_turn()
	for k in 5:
		await _secs(0.07)
		await _shot()
	while s.busy:
		await process_frame
	for k in 6:
		await _secs(0.06)
		await _shot()
	quit()


func _shot() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("f%02d.png" % n))
	n += 1


func _secs(t: float) -> void:
	await create_timer(t).timeout


func _frames(k: int) -> void:
	for i in k:
		await process_frame
