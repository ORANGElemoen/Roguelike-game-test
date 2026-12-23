extends SceneTree
## Map flag pictures (asset audit, 23 Dec 2026): marks the first few climbs
## of Act I as done so their flags stand on the route map, then takes the
## map as the game shows it and a close look at one flag. Development tool:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/flag_capture.gd -- --out=/tmp/flags

const EXPEDITION := "res://scenes/main/expedition.tscn"

var out_dir := "user://previews/flags"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	StoryScene.auto_skip = true
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", 7)
	root.add_child(game)
	await _wait(1.5)
	var e := game.expedition
	var done: Array = []
	for n in e.map.nodes:
		if n.act == 0 and n.is_climb() and done.size() < 4:
			done.append(n.id)
			if not e.visited.has(n.id):
				e.visited.append(n.id)
	game.map_screen.refresh(false)
	game.map_screen.view.focus_on_current(false)
	await _wait(1.2)
	await _shot("map_flags")
	var view: MountainView = game.map_screen.view
	var spot: Vector3 = view.node_world(done[0]) + Vector3(0.55, 0, 0.1)
	var cam := Camera3D.new()
	cam.fov = 30.0
	view.add_child(cam)
	cam.global_position = spot + Vector3(1.6, 1.1, 2.6)
	cam.look_at(spot + Vector3(0.1, 0.45, 0.0), Vector3.UP)
	cam.make_current()
	game.map_screen.layer.visible = false
	await _wait(0.8)
	await _shot("flag_close")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
