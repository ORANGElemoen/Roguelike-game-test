extends SceneTree
## Saves screenshots of Mags's first-time tips (MagsTips) in the real game:
## the first hazard, slip, trader and major challenge on a fresh profile.
## Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 --resolution 1280x720 \
##       --script res://scripts/debug/mags_tips_capture.gd -- --out=/tmp/mags_tips

const GAME_SCENE := "res://scenes/main/main_menu.tscn"

var out_dir := "user://previews/mags_tips"
var shell: GameShell


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameSettings.path = "user://capture_settings.cfg"
	SaveProfiles.root = "user://capture_profiles"
	SaveProfiles.legacy_dir = "user://capture_legacy/"
	SaveProfiles.wipe_all()
	StoryScene.auto_skip = true
	_run.call_deferred()


func _run() -> void:
	shell = load(GAME_SCENE).instantiate()
	root.add_child(shell)
	await _wait(0.5)
	var tips := shell.mags_tips
	tips.settle = 0.2
	shell.menu.handle_key(KEY_ENTER)
	await _until(func() -> bool: return _map_idle(), 30.0)
	var e := shell.game.expedition

	# The first hazard, then a slip from climbing on into it.
	await _enter(_first_climb())
	var enc = shell.game.encounter
	await _until(func() -> bool:
		if enc.hud.window_open() and enc.runner.window.kind != DecisionWindow.Kind.HAZARD:
			enc.handle_key(KEY_ENTER)
		return enc.hud.window_open() and enc.runner.window.kind == DecisionWindow.Kind.HAZARD, 60.0)
	await _until(func() -> bool: return tips.moment == &"hazard", 5.0)
	await _wait(1.0)
	await _shot("01_first_hazard")
	tips.close()
	enc.handle_key(KEY_ENTER)
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool:
		if enc.hud.window_open() and not tips.is_showing():
			enc.handle_key(KEY_ENTER)
		return tips.moment == &"slip", 60.0)
	await _wait(1.0)
	await _shot("02_first_slip")
	tips.close()

	# The first trader.
	await _until(func() -> bool:
		var en = shell.game.encounter
		if en != null:
			en.presenter.playback_speed = 20.0
			if en.hud.window_open():
				en.handle_key(KEY_ENTER)
			elif en.is_section_over():
				en.handle_key(KEY_ENTER)
		if shell.game.reward_screen.is_open():
			_press(KEY_1)
			_press(KEY_ENTER)
		return _map_idle() or shell.end_screen.is_open(), 120.0)
	if shell.end_screen.is_open():
		printerr("the run ended before the trader")
	else:
		var trader: MapNode = null
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
				trader = n
				break
		e.current_id = trader.prev[0]
		e.deck.add_supplies(120)
		shell.game.map_screen.refresh(false)
		shell.game.map_screen.select(trader.id)
		shell.game.map_screen.handle_key(KEY_ENTER)
		await _until(func() -> bool: return tips.moment == &"trader", 20.0)
		await _wait(1.0)
		await _shot("03_first_trader")
		tips.close()
		_press(KEY_ENTER)
		await _until(func() -> bool: return _map_idle(), 20.0)

		# The first major challenge (Act I's crux).
		var crux: MapNode = null
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.CRUX and n.act == 0:
				crux = n
				break
		e.current_id = crux.prev[0]
		shell.game.map_screen.refresh(false)
		await _enter(crux)
		await _until(func() -> bool: return tips.moment == &"major", 30.0)
		await _wait(1.2)
		await _shot("04_first_major_challenge")
	print("saved to ", out_dir)
	quit(0)


func _first_climb() -> MapNode:
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			return n
	return null


func _enter(n: MapNode) -> void:
	shell.game.map_screen.select(n.id)
	shell.game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return shell.game.encounter != null and not shell.loading.is_busy(), 30.0)
	shell.game.encounter.presenter.playback_speed = 4.0


func _map_idle() -> bool:
	return shell.game != null and shell.game.encounter == null and not shell.game.reward_screen.is_open() \
			and shell.game.map_screen.is_inside_tree() and shell.game.map_screen.accepting_input


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _until(cond: Callable, seconds: float) -> void:
	var t := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t < seconds * 1000.0:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
