extends SceneTree
## Renders the major challenge previews: each act's crux on the route map
## (its panel with the special rules) and in the climbing view (the
## "MAJOR CHALLENGE" window, the rules plate during the climb and a hazard
## window). Development tool only:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/crux_capture.gd -- --out=/tmp/cruxes --crux-seed=7

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/act_cruxes"
var seed_value := 7


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--crux-seed="):
			seed_value = int(a.trim_prefix("--crux-seed="))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(1.5)
	var e := game.expedition
	var config := game.config
	for act in 3:
		var crux := e.map.node(e.map.crux_ids[act])
		e.current_id = crux.prev[0]
		if not e.visited.has(e.current_id):
			e.visited.append(e.current_id)
		game.map_screen.refresh(false)
		game.map_screen.view.focus_on_current(false)
		await _wait(0.8)
		game.map_screen.handle_key(KEY_RIGHT)
		await _wait(1.0)
		await _shot("map_act%d_crux_panel" % (act + 1))
	_clear(keep)
	await _wait(0.3)

	for act in 3:
		var node := e.map.node(e.map.crux_ids[act])
		var enc: Node = load(CLIMBING).instantiate()
		enc.route = node.route
		enc.deck = e.deck
		enc.hand_seed = 1
		enc.standalone_rewards = false
		enc.expedition_mode = true
		enc.start_state = e.make_run_state()
		enc.target_points = node.target_points
		enc.target_slip_grip = node.slip_grip
		enc.act = config.acts[act]
		enc.act_text = "Act %d · %s" % [act + 1, config.acts[act].display_name]
		enc.section_text = "Major challenge"
		root.add_child(enc)
		await _climb_shots(enc, "climb_act%d" % (act + 1))
		enc.free()
		await _wait(0.2)
	quit(0)


func _climb_shots(enc: Node, prefix: String) -> void:
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.0)
	await _shot(prefix + "_major_challenge")
	# Climb on (no cards), past the first hazard window, to see the rules
	# plate and a hazard window under the crux's rules.
	var t := 0.0
	var hazard_shot := false
	var climbing_shot := false
	while not enc.runner.is_finished() and t < 60.0 and not (hazard_shot and climbing_shot):
		if hud.window_open():
			if not hazard_shot and enc.runner.window.kind == DecisionWindow.Kind.HAZARD:
				await _wait(0.8)
				await _shot(prefix + "_hazard")
				hazard_shot = true
			enc.handle_key(KEY_ENTER)
			enc.handle_key(KEY_ENTER)
		elif not climbing_shot and enc.runner.resolutions.size() >= 2:
			await _wait(0.2)
			await _shot(prefix + "_climbing")
			climbing_shot = true
		await _wait(0.25)
		t += 0.25


func _clear(keep: Array) -> void:
	for c in root.get_children():
		if not keep.has(c):
			c.free()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 20.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await create_timer(0.1).timeout
		t += 0.1
