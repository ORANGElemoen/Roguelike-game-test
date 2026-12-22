extends SceneTree
## Records the main menu while a scripted mouse sweeps across it, so the
## backdrop's parallax can be checked for smoothness. Development tool only.
## Run with Movie Maker at a fixed frame rate:
##
##   xvfb-run -a godot --path godot_project --resolution 1920x1080 --rendering-driver opengl3 \
##     --fixed-fps 60 -s res://scripts/debug/menu_motion_capture.gd -- --seconds=6 --frames
##
## Saves still shots at the start and at the far left of the sweep, and with
## --frames every frame at the window's real size (Movie Maker would record
## at the 1280x720 base size, which hides the pixel stepping this checks).

const MENU := "res://scenes/main/main_menu.tscn"

var seconds := 6.0
var out_dir := "/tmp/menu_motion"
var _t := 0.0
var _shots := {}
var _frames := false
var _frame := 0
var _log := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.trim_prefix("--seconds="))
		elif a == "--log":
			_log = true
		elif a == "--frames":
			_frames = true
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.add_child(load(MENU).instantiate())


## Where the mouse is at time t, as a share of the window: rests in the
## middle, sweeps to the left edge, across to the right, then back.
static func mouse_at(t: float) -> Vector2:
	if t < 0.8:
		return Vector2(0.55, 0.5)
	var k := t - 0.8
	if k < 1.2:
		return Vector2(lerpf(0.55, 0.05, smoothstep(0.0, 1.0, k / 1.2)), lerpf(0.5, 0.35, k / 1.2))
	k -= 1.2
	if k < 2.0:
		return Vector2(lerpf(0.05, 0.95, smoothstep(0.0, 1.0, k / 2.0)), lerpf(0.35, 0.7, k / 2.0))
	k -= 2.0
	return Vector2(lerpf(0.95, 0.55, smoothstep(0.0, 1.0, minf(1.0, k / 1.2))), lerpf(0.7, 0.5, minf(1.0, k / 1.2)))


func _process(delta: float) -> bool:
	_t += delta
	var size := Vector2(root.get_visible_rect().size)
	var m := mouse_at(_t) * size
	root.warp_mouse(m)
	Input.parse_input_event(_motion(m))
	for mark in [["start", 0.7], ["left", 2.0]]:
		if _t >= float(mark[1]) and not _shots.has(mark[0]):
			_shots[mark[0]] = true
			root.get_texture().get_image().save_png(out_dir.path_join("menu_%s.png" % mark[0]))
	if _log and _frame % 30 == 0:
		for art in root.find_children("*", "MenuArt", true, false):
			print("t=%.2f mouse=%s seen=%s parallax=%s" % [_t, mouse_at(_t), art.get_local_mouse_position() / art.size, art.get("_parallax")])
	_frame += 0 if _frames else 1
	if _frames:
		DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
		root.get_texture().get_image().save_png(out_dir.path_join("frames/f%04d.png" % _frame))
		_frame += 1
	return _t >= seconds


func _motion(p: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	return e
