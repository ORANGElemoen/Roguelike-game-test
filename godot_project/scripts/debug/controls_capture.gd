extends SceneTree
## Pictures of Settings, Settings → Controls (two keys rebound), a row
## waiting for a key and a fixed key refused. Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/controls_capture.gd

var out := "/tmp/controls"
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	GameSettings.path = "user://capture_controls_settings.cfg"
	StoryScene.auto_skip = true
	_run.call_deferred()
func _run() -> void:
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 20: await process_frame
	shell.open_settings(false)
	for i in 10: await process_frame
	await _shot("settings")
	var s := shell.settings
	s.open_controls()
	KeyBindings.bind(&"deck", KEY_G)
	KeyBindings.bind(&"card_1", KEY_A)
	s.controls._focus = 7
	s.controls.list.queue_redraw()
	for i in 10: await process_frame
	await _shot("controls")
	s.controls._start_waiting()
	for i in 4: await process_frame
	await _shot("controls_waiting")
	s.controls.take_key(KEY_ENTER)
	for i in 4: await process_frame
	await _shot("controls_fixed_key_refused")
	KeyBindings.reset_all()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	quit()
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("saved ", n)
