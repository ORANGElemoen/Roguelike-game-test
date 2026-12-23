extends Node
## Saves screenshots of the main menu, settings, pause menu and end-of-run
## screens (needs a display; on a server use xvfb-run with
## --rendering-driver opengl3):
##
##   godot --resolution 1280x720 -- --capture-menu=/tmp/menu

var out_dir: String = "/tmp/menu"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _run() -> void:
	# The story scenes have their own capture (--capture-story); skip them here
	# so key presses reach the end screen and the menu.
	StoryScene.auto_skip = true
	RunSave.delete()
	GameSettings.reset_to_defaults()
	shell.refresh_menu()
	shell.menu.focus_default()
	await _shot("01_main_menu", 30)
	shell.menu.handle_key(KEY_DOWN)  # Load save is greyed out: skips to How to play
	shell.menu.handle_key(KEY_DOWN)  # Progress
	shell.menu.handle_key(KEY_DOWN)  # Profile
	shell.menu.handle_key(KEY_DOWN)
	await _shot("02_main_menu_settings_focused")
	shell.menu.handle_key(KEY_ENTER)
	await _shot("03_settings")
	shell.settings.handle_key(KEY_DOWN)
	shell.settings.handle_key(KEY_DOWN)
	for i in 6:
		shell.settings.handle_key(KEY_RIGHT)
	await _shot("04_settings_brightness_up")
	for i in 12:
		shell.settings.handle_key(KEY_LEFT)
	await _shot("05_settings_brightness_down")
	shell.settings._reset()
	shell.settings.handle_key(KEY_ESCAPE)
	# A run: start, take one stop, then the map and pause menu.
	await shell.start_new_run(7)
	await _shot("06_map_with_menu_plaque", 20)
	shell.open_pause()
	await _shot("07_pause_menu")
	shell.save_and_quit_to_menu()
	shell.menu.focus_default()
	await _shot("08_main_menu_with_save", 12)
	await shell.load_saved_run()
	await _shot("09_loaded_run", 20)
	# End screens with made-up stats.
	var e := shell.game.expedition
	var pool := CardPool.load_all()
	for id in [&"dyno", &"chalk_up"]:
		var c := pool.get_card(id)
		if c != null:
			e.deck.add_card(c)
	var path := e.map.start_nodes()
	e.current_id = e.map.crux_ids[1]
	e.score = 8420
	e.sections_climbed = 9
	e.grip = 37
	e.stamina = 52
	shell.stats.play_seconds = 1394
	for i in 9:
		shell.stats.sections.append({"title": "Cracked Pillar" if i == 4 else "Section %d" % i, "act": i / 5, "kind": MapNode.Kind.CRUX if i == 6 else MapNode.Kind.CLIMB, "moves": 6 + i % 3, "score": 600 + i * 90 + (500 if i == 4 else 0), "completed": true, "peak_multiplier": 1.5 + i * 0.2, "triggers": 8 + i})
	e.status = ExpeditionState.Status.WON
	e.end_reason = LoreText.SUMMIT_REASON
	shell._on_expedition_ended(e)
	await _shot("10_end_success")
	shell.end_screen.handle_key(KEY_S)
	await _shot("11_end_success_stats")
	shell.end_screen.close()
	e.status = ExpeditionState.Status.LOST
	e.end_reason = LoreText.FALL_REASON % ["The Old Buttress", "Grip ran out on a difficult move."]
	shell.stats.sections[8]["completed"] = false
	shell._on_expedition_ended(e)
	shell.end_screen.handle_key(KEY_S)
	await _shot("12_end_failed_stats")
	shell.end_screen.handle_key(KEY_ENTER)
	await _shot("13_back_to_menu", 12)
	# Esc mid-climb: the climb freezes under the pause menu.
	RunSave.delete()
	await shell.start_new_run(7)
	await _shot("_skip", 4)
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			shell.game.map_screen.select(n.id)
			shell.game.map_screen.handle_key(KEY_ENTER)
			break
	var frames := 0
	while (shell.game.encounter == null or not shell.game.encounter.hud.window_open() or not shell.can_pause()) and frames < 4000:
		await get_tree().process_frame
		frames += 1
		if shell.game.encounter != null:
			shell.game.encounter.presenter.playback_speed = 8.0
	shell.open_pause()
	await _shot("14_pause_mid_climb")
	shell.close_pause()
	shell.back_to_menu()
	RunSave.delete()
	DirAccess.remove_absolute(out_dir.path_join("_skip.png"))
	get_tree().quit()
