extends SceneTree
## Renders a contact sheet of the climber mid-climb (hold and limb check). Based on effects_capture:
## a generated climb in each
## act with and without the HUD, a close look at the carved cracks and
## their shadows, a wind gust, and the same view at each Graphics level.
## Development tool only, run as a main-loop script:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/effects_capture.gd -- --out=/tmp/fx
##
## Options: --acts=1,2,3  --quality=2 (0 Low, 1 Medium, 2 High)
##          --levels (also shoot Act I at every Graphics level)
##          --art-seed=7. Forward+ needs Vulkan (Mesa's lavapipe works).

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/effects"
var seed_value := 7
var acts: Array[int] = [1, 2, 3]
var quality := 2
var levels := false
var mode := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--art-seed="):
			seed_value = int(a.trim_prefix("--art-seed="))
		elif a.begins_with("--acts="):
			acts.clear()
			for s in a.trim_prefix("--acts=").split(","):
				acts.append(int(s))
		elif a.begins_with("--quality="):
			quality = int(a.trim_prefix("--quality="))
		elif a.begins_with("--mode="):
			mode = a.trim_prefix("--mode=")
		elif a == "--levels":
			levels = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	GameSettings.path = "user://effects_capture_settings.cfg"
	GameSettings.ensure_loaded()
	GameSettings.set_graphics(quality)
	var keep := root.get_children()
	var game: ExpeditionGame = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(1.0)
	var expedition := game.expedition
	var config := game.config
	for c in root.get_children():
		if not keep.has(c):
			c.free()
	await _wait(0.2)
	for act in acts:
		var enc := await _open(expedition, config, act - 1)
		if enc == null:
			continue
		if mode == "faces":
			await _faces(enc, act)
			enc.free()
			continue
		enc.hud.visible = true
		var t := 0.0
		while enc.runner.resolutions.size() < 1 and t < 30.0:
			if enc.hud.window_open():
				enc.handle_key(KEY_ENTER)
			await _wait(0.1)
			t += 0.1
		enc.hud.visible = false
		var presenter: ClimbPresenter = enc.get_node("ClimbPresenter")
		if mode == "fall":
			presenter._kill_tween()
			presenter._start_fall(0)
		elif mode == "rock":
			presenter._ensure_fx()
			var here := presenter.climber_root.global_position
			presenter._debris.launch("rock", 4, here + Vector3(0, 3.4, 0), here, true, 3)
		elif mode == "slip":
			presenter._start_slip()
			presenter.animator.set_state(ClimberAnimator.State.SLIP)
		var cam: Camera3D = enc.get_node("Camera")
		var climber: Node3D = enc.get_node("ClimbPath/ClimberFollow/ClimberRoot")
		var cols := 6
		var rows := 2
		var cw := 260
		var ch := 340
		var sheet := Image.create(cw * cols, ch * rows, false, Image.FORMAT_RGBA8)
		for i in cols * rows:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var sp := cam.unproject_position(climber.global_position + Vector3(0, 0.9, 0))
			var x := clampi(int(sp.x) - cw / 2, 0, img.get_width() - cw)
			var y := clampi(int(sp.y) - ch / 2, 0, img.get_height() - ch)
			sheet.blit_rect(img, Rect2i(x, y, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
			await _wait(0.1 if mode != "fall" else 0.16)
		var path := out_dir.path_join("act%d_sequence%s.png" % [act, ("_" + mode) if mode != "" else ""])
		sheet.save_png(path)
		print("saved ", path)
		enc.free()
		await _wait(0.3)
	quit(0)


## The intro close-up with the expression at several Grip/Stamina levels (head crops in a row).
func _faces(enc: Node, act: int) -> void:
	enc.hud.visible = false
	await _wait(1.0)
	var cam: Camera3D = enc.get_node("Camera")
	var climber: Node3D = enc.get_node("ClimbPath/ClimberFollow/ClimberRoot")
	var presenter: ClimbPresenter = enc.get_node("ClimbPresenter")
	var levels := [[1.0, 1.0], [0.7, 0.65], [0.85, 0.25], [0.3, 0.8], [0.12, 0.12]]
	var cw := 300
	var ch := 340
	var sheet := Image.create(cw * levels.size(), ch, false, Image.FORMAT_RGBA8)
	for i in levels.size():
		presenter.set_condition(levels[i][0], levels[i][1])
		presenter.animator.face.pose_now()
		await _wait(0.5)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var sp := cam.unproject_position(climber.global_position + Vector3(0, 1.62, 0))
		var x := clampi(int(sp.x) - cw / 2, 0, img.get_width() - cw)
		var y := clampi(int(sp.y) - ch / 2, 0, img.get_height() - ch)
		sheet.blit_rect(img, Rect2i(x, y, cw, ch), Vector2i(i * cw, 0))
	var path := out_dir.path_join("act%d_faces.png" % act)
	sheet.save_png(path)
	print("saved ", path)


func _open(expedition: ExpeditionState, config, act: int) -> Node:
	var node: MapNode = null
	for n in expedition.map.nodes:
		if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
			node = n
			break
	if node == null:
		return null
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
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.2)
	return enc


## Parks the camera close to the wall beside the route, with the sun
## raking across the beds, to show the carved cracks and their shadows.
func _close_up(enc: Node, name: String) -> void:
	var cam: Camera3D = enc.get_node("Camera")
	cam.set_process(false)
	var keep_xf := cam.global_transform
	var path: Path3D = enc.get_node("ClimbPath")
	var top := path.curve.get_point_position(path.curve.point_count - 1).y
	var at := Vector3(-4.6, clampf(top * 0.5, 2.0, 5.0), 0.0)
	cam.global_position = at + Vector3(1.2, 0.5, 4.2)
	cam.look_at(at + Vector3(0, 0, 0.6), Vector3.UP)
	await _wait(0.6)
	await _shot(name)
	cam.global_transform = keep_xf
	cam.set_process(true)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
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
