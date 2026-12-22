extends SceneTree
## Renders the art preview screenshots: the main menu, the route map in
## each act and a generated climb in each act, plus the authored Broken
## Ridge. Development tool only, run as a main-loop script:
##
##   godot --path godot_project --resolution 1280x720 -s res://scripts/debug/art_capture.gd -- --out=/tmp/art --art-seed=7
##   (on a headless machine: xvfb-run -a ..., Forward+ needs Vulkan, for
##   example Mesa's lavapipe; --rendering-driver opengl3 shows the
##   Compatibility look)

const MENU := "res://scenes/main/main_menu.tscn"
const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/art"
var seed_value := 7


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--art-seed="):
			seed_value = int(a.trim_prefix("--art-seed="))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()  # autoloads
	# Main menu.
	var menu: Node = load(MENU).instantiate()
	root.add_child(menu)
	await _wait(2.5)
	await _shot("menu")
	_clear(keep)
	await _wait(0.2)

	# The route map in each act.
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(1.5)
	await _shot("map_act1")
	for act in [1, 2]:
		var e := game.expedition
		e.current_id = e.map.crux_ids[act - 1]
		if not e.visited.has(e.current_id):
			e.visited.append(e.current_id)
		game.map_screen.refresh(false)
		game.map_screen.view.focus_on_current(false)
		await _wait(1.2)
		await _shot("map_act%d" % (act + 1))
	var expedition := game.expedition
	var config := game.config
	_clear(keep)
	await _wait(0.3)

	# A generated climb in each act.
	for act in 3:
		var node: MapNode = null
		for n in expedition.map.nodes:
			if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
				node = n
				break
		if node == null:
			continue
		var enc: Node = load(CLIMBING).instantiate()
		enc.route = node.route
		enc.deck = expedition.deck
		enc.hand_seed = 1
		enc.standalone_rewards = false
		enc.expedition_mode = true
		enc.start_state = expedition.make_run_state()
		enc.target_points = node.target_points
		enc.target_slip_grip = node.slip_grip
		enc.act = config.acts[act]
		enc.act_text = "Act %d · %s" % [act + 1, config.acts[act].display_name]
		enc.section_text = "Section"
		root.add_child(enc)
		await _climb_shots(enc, "climb_act%d" % (act + 1))
		enc.free()
		await _wait(0.2)

	# The authored Broken Ridge (no act: Act I's look).
	var ridge: Node = load(CLIMBING).instantiate()
	root.add_child(ridge)
	await _climb_shots(ridge, "climb_broken_ridge")
	ridge.free()
	quit(0)


func _clear(keep: Array) -> void:
	for c in root.get_children():
		if not keep.has(c):
			c.free()


func _climb_shots(enc: Node, prefix: String) -> void:
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.0)
	await _shot(prefix + "_start")
	var t := 0.0
	while enc.runner.resolutions.size() < 3 and t < 30.0:
		if hud.window_open():
			enc.handle_key(KEY_ENTER)
		await _wait(0.25)
		t += 0.25
	await _wait(0.5)
	await _shot(prefix + "_climbing")
	# Jeff says something (LoreText.JEFF_LINES).
	enc.jeff_bark.say(LoreText.jeff_line(&"perfect", 0))
	await _wait(0.4)
	await _shot(prefix + "_jeff_line")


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
