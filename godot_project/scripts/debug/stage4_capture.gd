extends Node
## Pictures for Stage 4 of the fun plan (24 Dec 2026): dropping a card for
## Stamina, Fingertips catching the first fall, and "What got you" on the
## end screen. Development tool only:
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --seed=5 --capture-stage4=/tmp/stage4
##
## Works on builds without Stage 4 too (it skips what isn't there), so the
## same script takes the before pictures.

var out_dir: String = "/tmp/stage4"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.6)
	var e := game.expedition
	var first: MapNode = e.reachable()[0]
	game.map_screen._on_click(first.id)
	game.map_screen._confirm_selected()
	await _until(func() -> bool: return game.encounter != null and game.encounter.hud.window_open(), 1200)
	var enc = game.encounter
	await _wait(1.0)
	var runner: EncounterRunner = enc.runner
	runner.state.stamina = 55
	enc.hud.show_state(runner.state.snapshot())
	enc.hud.refresh_window()
	await _wait(0.3)
	enc.hud.decision.key_option("q")
	await _wait(0.6)
	await _shot("1_card_picked")
	if enc.hud.decision.has_method("key_drop"):
		enc.hud.decision.key_drop()
		await _wait(1.2)
		await _shot("2_after_drop")
	# The next fall: 1 Grip and no Stamina, then climb on.
	runner.state.grip = 1
	runner.state.stamina = 0
	enc.presenter.playback_speed = 8.0
	await _until(func() -> bool:
		if enc.hud.window_open():
			enc.handle_key(KEY_ENTER)
		return enc.is_section_over(), 3000)
	await _wait(1.0)
	await _shot("3_fall_result")
	enc.hud.next_button.pressed.emit()
	await _until(func() -> bool: return game.map_screen.is_inside_tree() and game.encounter == null, 1200)
	print("fingertips just now: ", e.get("fingertips_just_now"), " grip ", e.grip)
	await _wait(0.6)
	await _shot("4_back_on_the_map")
	# The end screen after a run that fell, with its climbs.
	if e.has_method("worst_climbs"):
		var end := RunEndScreen.new()
		var layer := CanvasLayer.new()
		layer.layer = 80
		add_child(layer)
		layer.add_child(end)
		e.status = ExpeditionState.Status.LOST
		e.end_reason = "Sent down from The Old Buttress. Grip ran out on Summit Block."
		e.climb_log = [
			{"title": "The Sunlit Chimney", "act": 0, "kind": "climb", "grip_before": 100, "grip_after": 86, "slip": 10, "grip_back": 0, "target": 860, "got": 859, "completed": true, "fingertips": false},
			{"title": "The Crumbling Spur", "act": 0, "kind": "climb", "grip_before": 80, "grip_after": 41, "slip": 26, "grip_back": 0, "target": 810, "got": 175, "completed": true, "fingertips": false},
			{"title": "The Sunlit Buttress", "act": 0, "kind": "climb", "grip_before": 41, "grip_after": 0, "slip": 0, "grip_back": 0, "target": 900, "got": 400, "completed": false, "fingertips": true},
			{"title": "The Old Buttress", "act": 1, "kind": "climb", "grip_before": 12, "grip_after": 0, "slip": 0, "grip_back": 0, "target": 1800, "got": 1154, "completed": false, "fingertips": false},
		]
		end.show_run(e, RunStats.begin(e), [])
		await _wait(1.4)
		await _shot("5_what_got_you")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, max_frames: int = 600) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await get_tree().process_frame
		n += 1
