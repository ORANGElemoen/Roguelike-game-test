extends Node
## Before and after pictures for Stages 1 and 2 of the builds plan (24 Dec
## 2026): a new profile's first Start run, the goal and tally bar at the start
## of a climb, the score counting up past the target and catching fire, a
## missed target, and the streak. Throwaway profile. Needs a display; on a
## server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-stakes=/tmp/stakes
##
## Add --capture-frames to also save every frame of the count-up and the
## fire (for a clip; pair with --fixed-fps 30).

var out_dir: String = "/tmp/stakes"
var shell: GameShell
var _frames_on := false


func _ready() -> void:
	shell = get_parent()
	_frames_on = OS.get_cmdline_user_args().has("--capture-frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	SaveProfiles.root = "user://capture_stakes_profiles"
	SaveProfiles.legacy_dir = "user://capture_stakes_legacy/"
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	TutorialProgress.delete()
	shell.profile = PlayerProfile.current()
	StoryScene.auto_skip = true
	await _wait(1.5)
	# 1. A new profile presses Start run.
	shell.refresh_menu()
	shell.menu.handle_key(KEY_ENTER)
	await _until(func() -> bool: return shell.game != null and shell.game.map_screen.accepting_input, 40.0)
	await _wait(1.6)
	await _shot("1_first_start_run")
	# The rest on an ordinary run, past the guided climb.
	TutorialProgress.mark_seen(&"capture")
	shell.coach.stop()
	await shell.start_new_run(7)
	await _until(func() -> bool: return shell.game != null and shell.game.map_screen.accepting_input, 40.0)
	await _wait(1.0)
	var game: ExpeditionGame = shell.game
	# 2. A climb whose target is beaten early: the goal, then the fire.
	var first := _first_climb(game)
	first.target_points = 60
	await _enter(game, first)
	var enc: Node = game.encounter
	await _until(func() -> bool: return enc.hud.window_open())
	await _wait(1.0)
	await _shot("2_climb_start_goal")
	enc.handle_key(KEY_ENTER)
	await _record_until(enc, func() -> bool: return enc.runner.resolutions.size() >= 3, "fire", 150)
	await _shot("3_after_the_target")
	if _frames_on:
		get_tree().quit(0)
		return
	# A fresh run for the miss (quicker than the reward screen here).
	await shell.start_new_run(9)
	await _until(func() -> bool: return shell.game != null and shell.game.map_screen.accepting_input, 40.0)
	await _wait(1.0)
	game = shell.game
	# 3. The next climb with a target it can't reach: the miss.
	game.expedition.set("streak", 2)
	var next := _first_climb(game)
	next.target_points = 760
	await _enter(game, next)
	enc = game.encounter
	await _until(func() -> bool: return enc.hud.window_open())
	await _wait(1.0)
	await _shot("4_streak_and_warning")
	enc.presenter.playback_speed = 4.0
	while not enc.hud.result_panel.visible:
		await get_tree().process_frame
		if enc.hud.window_open():
			enc.handle_key(KEY_ENTER)
	await _wait(0.3)
	await _shot("5_missed_target")
	await _wait(1.5)
	await _shot("6_missed_result")
	get_tree().quit(0)


## Saves every frame while [param cond] is false (for the clip), or just
## waits, up to [param max_frames].
func _record_until(enc: Node, cond: Callable, name: String, max_frames: int) -> void:
	var i := 0
	var after := 0
	while i < max_frames:
		await RenderingServer.frame_post_draw
		if _frames_on:
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%04d.png" % [name, i]))
		i += 1
		if enc.hud.window_open() and cond.call():
			after += 1
			if after > 20:
				break
		elif enc.hud.window_open():
			enc.handle_key(KEY_ENTER)


func _enter(game: ExpeditionGame, n: MapNode) -> void:
	game.map_screen._on_click(n.id)
	game.map_screen._confirm_selected()
	await _until(func() -> bool: return game.encounter != null and game.encounter.is_inside_tree())


func _first_climb(game: ExpeditionGame) -> MapNode:
	for n in game.expedition.reachable():
		if n.kind == MapNode.Kind.CLIMB and not n.is_set_piece:
			return n
	return game.expedition.reachable()[0]


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 25.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
