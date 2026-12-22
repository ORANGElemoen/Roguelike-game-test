extends SceneTree
## Renders the mountain scale screenshots (22 Dec 2026): a generated climb in
## each act at the start, partway up and at the top, plus the authored
## Broken Ridge. Development tool only, run as a main-loop script:
##
##   godot --path godot_project --resolution 1280x720 -s res://scripts/debug/scale_capture.gd -- --out=/tmp/scale --art-seed=7
##   (add --acts=0 for Act I alone; --no-ridge skips the Broken Ridge.
##   On a headless machine: xvfb-run -a ..., Forward+ needs Vulkan.)

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/scale"
var seed_value := 7
var acts: Array = [0, 1, 2]
var ridge := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--art-seed="):
			seed_value = int(a.trim_prefix("--art-seed="))
		elif a.begins_with("--acts="):
			acts = Array(a.trim_prefix("--acts=").split(",")).map(func(v: String) -> int: return int(v))
		elif a == "--no-ridge":
			ridge = false
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()  # autoloads
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(1.0)
	var expedition := game.expedition
	var config := game.config
	for c in root.get_children():
		if not keep.has(c):
			c.free()
	await _wait(0.3)

	# A generated climb in each act.
	for act in acts:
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

	if ridge:
		# The authored Broken Ridge (no act: Act I's look).
		var r: Node = load(CLIMBING).instantiate()
		root.add_child(r)
		await _climb_shots(r, "climb_broken_ridge")
		r.free()
	quit(0)


func _climb_shots(enc: Node, prefix: String) -> void:
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.0)
	await _shot(prefix + "_start")
	await _play_until(enc, func() -> bool: return enc.runner.resolutions.size() >= 3)
	await _wait(0.5)
	await _shot(prefix + "_climbing")
	await _play_until(enc, func() -> bool: return enc.runner.is_finished())
	await _wait(2.5)
	await _shot(prefix + "_top")


func _play_until(enc: Node, cond: Callable) -> void:
	var hud: ExpeditionHUD = enc.hud
	var t := 0.0
	while not cond.call() and t < 40.0:
		if hud.window_open():
			enc.handle_key(KEY_ENTER)
		await _wait(0.25)
		t += 0.25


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
