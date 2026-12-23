extends SceneTree
## Lore props check (Blender model plan, 22 Dec 2026): builds the summit
## climb (the last major challenge) and an Act III climb for each seed and
## reports where the summit register and the Apex tents stand, anything
## they clip and whether they stand on the ground. With pictures (needs a
## display): Jeff at the top of the summit climb beside the register (the
## game's camera and a close look), the Apex camp above an Act III climb, and
## the route map's base camp with the Sent-Down Inn. Development tool only:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/lore_capture.gd -- --out=/tmp/lore
##   add --report-only to skip the pictures (runs headless), --seeds=3,7,11 for more seeds

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/lore"
var seeds: Array[int] = [7]
var report_only := false
var problems := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--seeds="):
			seeds.clear()
			for s in a.trim_prefix("--seeds=").split(","):
				seeds.append(int(s))
		elif a == "--report-only":
			report_only = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	StoryScene.auto_skip = true
	for seed_value in seeds:
		var keep := root.get_children()
		var game: ExpeditionGame = load(EXPEDITION).instantiate()
		game.set("_seed", seed_value)
		root.add_child(game)
		await _wait(1.5)
		var tag := "" if seeds.size() == 1 else "s%d_" % seed_value
		await _map(game, tag)
		var expedition := game.expedition
		var config := game.config
		var summit := expedition.map.summit()
		var act3: MapNode = null
		var act1: MapNode = null
		for n in expedition.map.nodes:
			if n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
				if n.act == 2 and act3 == null:
					act3 = n
				elif n.act == 0 and act1 == null:
					act1 = n
		_clear(keep)
		await _wait(0.3)
		for job in [[act1, false, "act1"], [summit, true, "summit"], [act3, false, "act3"]]:
			var node: MapNode = job[0]
			var enc: Node = load(CLIMBING).instantiate()
			enc.route = node.route
			enc.deck = expedition.deck
			enc.hand_seed = 1
			enc.standalone_rewards = false
			enc.expedition_mode = true
			enc.start_state = expedition.make_run_state()
			enc.act = config.acts[node.act]
			enc.set("summit_climb", job[1])
			root.add_child(enc)
			await _wait(0.6)
			_report("seed %d %s" % [seed_value, job[2]], enc)
			if not report_only:
				if job[2] == "act1":
					await _camp_shots(enc, tag + "act1")
				else:
					await _top_shots(enc, tag + String(job[2]))
			enc.free()
			await _wait(0.2)
	print("LORE CHECK: %d problem(s)" % problems)
	quit(0)


func _report(label: String, enc: Node) -> void:
	var terrain: Node3D = enc.get_node("Terrain")
	var rows := Grounding.report(terrain, Grounding.probe_for(terrain, true))
	var curve := (enc.get_node("ClimbPath") as Path3D).curve
	var top := curve.get_point_position(curve.point_count - 1)
	var found := 0
	for r in rows:
		var n: Node3D = r["node"]
		if not (n.name == "SummitRegister" or n.name == "Gerald" or String(n.name).begins_with("ApexTent")):
			continue
		found += 1
		var box := GroundProbe.world_aabb(n)
		var clips: Array[String] = []
		for o in rows:
			if o["node"] != n and GroundProbe.world_aabb(o["node"]).intersects(box):
				clips.append(o["name"])
		for c in terrain.get_node("Scenery").get_children():
			if (c as Node).scene_file_path.contains("crest_cornice") and GroundProbe.world_aabb(c).intersects(box):
				clips.append("crest_cornice")
		var gap: float = r["gap"]
		var bad: bool = clips.size() > 0 or is_nan(gap) or absf(gap) > Grounding.FLOAT_TOLERANCE or r["overhang"] > 0.12
		if bad:
			problems += 1
		var near := curve.get_point_position(0) if n.name == "Gerald" else top
		print("  %s %s %-16s %.2f m from Jeff's spot, gap %s, %d%% off the ground%s" % ["BAD" if bad else "ok ", label, n.name,
				Vector2(n.global_position.x - near.x, n.global_position.z - near.z).length(),
				"over the drop" if is_nan(gap) else "%.2f" % gap, int(r["overhang"] * 100.0),
				"" if clips.is_empty() else ", clips " + ", ".join(clips)])
	if found == 0:
		print("  --- %s: no lore props" % label)


## The start of an Act I climb: the game's view and a close look at the
## base camp, where Gerald sits.
func _camp_shots(enc: Node, prefix: String) -> void:
	await _until(func() -> bool: return enc.hud.window_open())
	enc.hud.visible = false
	await _wait(1.2)
	await _shot(prefix + "_start_game_view")
	var g: Node3D = enc.get_node("Terrain").find_child("Gerald", true, false)
	var at: Vector3 = g.global_position if g else enc.presenter.climber_root.global_position
	var look := Camera3D.new()
	look.fov = 40.0
	enc.add_child(look)
	look.global_position = at + Vector3(0.9, 1.0, 2.6)
	look.look_at(at + Vector3(-0.3, 0.35, 0.0), Vector3.UP)
	look.make_current()
	await _wait(0.8)
	await _shot(prefix + "_gerald_close")
	look.queue_free()
	enc.camera.make_current()


## Jeff standing at the top, turned to the camera with his arms up.
func _top_shots(enc: Node, prefix: String) -> void:
	await _until(func() -> bool: return enc.hud.window_open())
	enc.hud.visible = false
	var presenter: ClimbPresenter = enc.presenter
	presenter.follow.progress = presenter.follow.get_parent().curve.get_baked_length()
	presenter.climber_root.rotation.y = 0.0
	presenter.animator.grand = true
	presenter.animator.set_state(ClimberAnimator.State.CELEBRATE)
	var cam: FollowCamera = enc.camera
	await _wait(0.5)
	cam.snap()
	await _wait(1.4)
	await _shot(prefix + "_top_game_view")
	var look := Camera3D.new()
	look.fov = 45.0
	enc.add_child(look)
	var top: Vector3 = presenter.climber_root.global_position
	look.global_position = top + Vector3(2.6, 1.4, 3.6)
	look.look_at(top + Vector3(0.6, 0.5, -0.4), Vector3.UP)
	look.make_current()
	await _wait(0.8)
	await _shot(prefix + "_top_close")
	# Wide, from in front and above, to see the shoulder and what is on it.
	look.global_position = top + Vector3(1.0, 6.0, 17.0)
	look.look_at(top + Vector3(0.0, 0.5, -3.0), Vector3.UP)
	await _wait(0.8)
	await _shot(prefix + "_top_wide")
	look.queue_free()
	cam.make_current()


func _map(game: ExpeditionGame, tag: String) -> void:
	var view: MountainView = game.map_screen.view
	var probe := GroundProbe.from_nodes([view], Grounding.marked_props(view))
	for r in Grounding.report(view, probe):
		print("  map %-20s gap %s" % [r["name"], "over the drop" if is_nan(r["gap"]) else "%.3f" % r["gap"]])
	if report_only:
		return
	await _shot(tag + "map_base_camp_game_view")
	var base: Vector3 = view.node_world(-1)
	var cam := Camera3D.new()
	cam.fov = 35.0
	view.add_child(cam)
	cam.global_position = base + Vector3(1.0, 2.2, 8.0)
	cam.look_at(base + Vector3(-1.4, -0.4, 0.0), Vector3.UP)
	cam.make_current()
	game.map_screen.layer.visible = false
	await _wait(0.8)
	await _shot(tag + "map_base_camp_close")
	cam.queue_free()
	view.camera.make_current()
	game.map_screen.layer.visible = true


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
