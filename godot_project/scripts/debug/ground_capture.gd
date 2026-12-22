extends SceneTree
## Grounded props check (22 Dec 2026): builds a generated climb in each act
## and the authored Broken Ridge, lists every standing prop that floats,
## sinks or hangs over the drop (Grounding.report), and takes pictures of
## the start ledge without the HUD: the game's own view, a close look from
## the side and a wide look. Also the route map in each act and a close look
## at its base camp. Development tool only:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/ground_capture.gd -- --out=/tmp/ground
##   (add --report-only to skip the pictures; that also runs headless)

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/ground"
var seed_value := 7
var report_only := false
var problems := 0
## --only=act2 (or map, broken_ridge): just that part, for quick looks.
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--art-seed="):
			seed_value = int(a.trim_prefix("--art-seed="))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a == "--report-only":
			report_only = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()
	StoryScene.auto_skip = true
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(1.5)
	if only == "" or only == "map":
		await _map_shots(game)
	var expedition := game.expedition
	var config := game.config
	_clear(keep)
	await _wait(0.3)

	for act in 3:
		var node: MapNode = null
		for n in expedition.map.nodes:
			if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
				node = n
				break
		if node == null or (only != "" and only != "act%d" % (act + 1)):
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
		root.add_child(enc)
		await _climb(enc, "act%d" % (act + 1))
		enc.free()
		await _wait(0.2)

	if only == "" or only == "broken_ridge":
		var ridge: Node = load(CLIMBING).instantiate()
		root.add_child(ridge)
		await _climb(ridge, "broken_ridge")
		ridge.free()
	print("GROUND CHECK: %d problem(s)" % problems)
	quit(0)


func _climb(enc: Node, prefix: String) -> void:
	await _wait(0.6)
	var terrain: Node3D = enc.get_node("Terrain")
	var probe := Grounding.probe_for(terrain, true)
	_print_report(prefix, Grounding.report(terrain, probe))
	_print_climber(prefix, enc, probe)
	if report_only:
		return
	var hud: CanvasLayer = enc.hud
	await _until(func() -> bool: return enc.hud.window_open())
	hud.visible = false
	await _wait(1.2)
	await _shot(prefix + "_game_view")
	var game_cam: Camera3D = enc.get_node("Camera")
	var cam := Camera3D.new()
	cam.fov = 50.0
	enc.add_child(cam)
	var start: Vector3 = enc.get_node("ClimbPath").curve.get_point_position(0)
	# Close look at the start ledge from the front and right, a little above.
	cam.global_position = start + Vector3(5.5, 2.6, 7.5)
	cam.look_at(start + Vector3(1.6, -0.3, 1.2), Vector3.UP)
	cam.make_current()
	await _wait(0.8)
	await _shot(prefix + "_start_ledge")
	# From the left, low, to see the ledge's underside and anything floating.
	cam.global_position = start + Vector3(-6.5, 0.6, 6.0)
	cam.look_at(start + Vector3(1.4, -0.2, 1.2), Vector3.UP)
	await _wait(0.8)
	await _shot(prefix + "_start_ledge_side")
	# Wide, to see the wall, the shoulder and the scenery beside it.
	cam.global_position = start + Vector3(2.0, 7.0, 26.0)
	cam.look_at(start + Vector3(1.0, 3.5, 0.0), Vector3.UP)
	await _wait(0.8)
	await _shot(prefix + "_wide")
	cam.queue_free()
	game_cam.make_current()


func _print_report(prefix: String, rows: Array[Dictionary]) -> void:
	print("== %s: %d standing props" % [prefix, rows.size()])
	for r in rows:
		var bad: bool = is_nan(r["gap"]) or r["gap"] > Grounding.FLOAT_TOLERANCE or r["gap"] < -0.35 or r["overhang"] > 0.12
		if bad:
			problems += 1
		if bad or OS.get_cmdline_user_args().has("--verbose"):
			print("  %s %-18s at (%.2f, %.2f, %.2f) gap %s, %d%% of footprint off the ground, worst %.2f" % [
				"BAD" if bad else "ok ", r["name"], r["pos"].x, r["pos"].y, r["pos"].z,
				"over the drop" if is_nan(r["gap"]) else "%.2f m" % r["gap"], int(r["overhang"] * 100.0), r["worst"]])


func _print_climber(prefix: String, enc: Node, probe: GroundProbe) -> void:
	var start: Vector3 = enc.get_node("ClimbPath").curve.get_point_position(0)
	var h := probe.height_at(start.x, start.z, start.y + 0.5)
	print("  climber start (%.2f, %.2f, %.2f), ground under it %s" % [start.x, start.y, start.z,
			"none" if is_nan(h) else "%.2f" % h])


func _map_shots(game: ExpeditionGame) -> void:
	var view: MountainView = game.map_screen.view
	var base: Vector3 = view.node_world(-1)
	_print_report("map", _map_report(view))
	if not report_only:
		await _shot("map_act1")
	for act in [1, 2]:
		var e := game.expedition
		e.current_id = e.map.crux_ids[act - 1]
		if not e.visited.has(e.current_id):
			e.visited.append(e.current_id)
		game.map_screen.refresh(false)
		game.map_screen.view.focus_on_current(false)
		_print_report("map act %d" % (act + 1), _map_report(view))
		if not report_only:
			await _wait(1.2)
			await _shot("map_act%d" % (act + 1))
	if report_only:
		return
	# Close look at the base camp tent.
	var cam := Camera3D.new()
	cam.fov = 35.0
	view.add_child(cam)
	cam.global_position = base + Vector3(2.5, 1.6, 6.0)
	cam.look_at(base + Vector3(-0.6, -0.2, 0.0), Vector3.UP)
	cam.make_current()
	game.map_screen.layer.visible = false
	await _wait(0.8)
	await _shot("map_base_camp")
	cam.global_position = base + Vector3(-5.5, 0.3, 3.0)
	cam.look_at(base + Vector3(-0.6, -0.2, 0.0), Vector3.UP)
	await _wait(0.8)
	await _shot("map_base_camp_side")


## The map's base camp tent, climber and flags against the plain, the
## mountain and the rock perches they stand on.
func _map_report(view: MountainView) -> Array[Dictionary]:
	var probe := GroundProbe.from_nodes([view], Grounding.marked_props(view))
	return Grounding.report(view, probe)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _clear(keep: Array) -> void:
	for c in root.get_children():
		if not keep.has(c):
			c.free()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 20.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await create_timer(0.1).timeout
		t += 0.1
