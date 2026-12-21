extends Node
## Renders preview screenshots of the climbing view by playing the Broken
## Ridge with scripted choices. Needs a display (on a headless machine use
## xvfb-run and --rendering-driver opengl3):
##
##   godot --path godot_project --resolution 1280x720 -- --capture=/tmp/shots
##   add --capture-quick to stop after the hazard window (resolution checks)
##
## Development tool only; the game never loads it unless asked.

var out_dir: String = "user://previews"
var quick: bool = false

@onready var enc: Node = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.9)
	hud.decision.debug_hover("w")
	await _wait(0.4)
	await _shot("01_before_climb")
	hud.decision.debug_hover("w")  # toggles nothing; leave hover for realism
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return enc.runner.resolutions.size() >= 2)
	await enc.beat_presented
	await _wait(0.35)
	await _shot("02_climbing_triggers")
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.9)
	await _shot("03_hazard_window")
	if quick:
		get_tree().quit(0)
		return
	enc.handle_key(KEY_Q)
	await _wait(0.5)
	await _shot("04_hazard_calculated_risk_selected")
	enc.handle_key(KEY_S)
	await _wait(0.5)
	await _shot("05_hazard_safer_route_selected")
	enc.handle_key(KEY_Q)
	await _wait(0.3)
	enc.handle_key(KEY_Q)  # confirm
	await _wait(0.42)
	await _shot("06_card_played")
	await _wait(1.0)
	await _shot("07_after_card_played")
	enc.handle_key(KEY_ENTER)
	await enc.beat_presented
	await _wait(0.25)
	await _shot("08_hazard_blocked")
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.9)
	hud.decision.debug_hover("e")
	await _wait(0.4)
	await _shot("09_rest_window_last_push")
	enc.handle_key(KEY_E)
	enc.handle_key(KEY_E)
	await _wait(1.2)
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return enc.runner.is_finished())
	await _wait(1.6)
	await _shot("10_section_complete")
	print("CAPTURE OK")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 30.0) -> void:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > timeout:
			printerr("CAPTURE: timed out")
			get_tree().quit(1)
			return
