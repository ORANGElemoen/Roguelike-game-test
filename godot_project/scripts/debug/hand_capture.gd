extends Node
## Renders preview screenshots of the hand of six and drag-to-play, with a
## real mouse drag sent through Input (press on a card, move onto the climb,
## let go). Needs a display (on a headless machine use xvfb-run and
## --rendering-driver opengl3):
##
##   godot --path godot_project --resolution 1280x720 -- --capture-hand=/tmp/shots
##
## Exits with code 1 if the dragged card wasn't played.
## Development tool only; the game never loads it unless asked.

var out_dir: String = "user://previews"

@onready var enc: Node = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var hud: ExpeditionHUD = enc.hud
	# A fixed deal so the shots are the same every time.
	var pool := CardPool.load_all()
	for id in [&"dyno", &"warm_up", &"bolt_anchor"]:
		enc.deck.add_card(pool.get_card(id))
	enc.hand_seed = _seed_with(&"adrenaline_rush", &"warm_up")
	enc.play()
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.9)
	await _shot("20_hand_of_six")
	# Drag Adrenaline Rush onto the climber.
	var view := _view_of(&"adrenaline_rush")
	var from := view.get_global_rect().get_center()
	var to: Vector2 = enc._climber_screen_pos()
	_mouse_button(from, true)
	await get_tree().process_frame
	var last := from
	for i in 12:
		var p := from.lerp(to, (i + 1) / 12.0)
		_mouse_move(p, p - last)
		last = p
		await get_tree().process_frame
	await _wait(0.3)
	await _shot("21_dragging_a_card")
	_mouse_button(to, false)
	await _wait(1.4)
	var played: bool = enc.runner.is_active_used(pool.get_card(&"adrenaline_rush"))
	print("dragged card played: ", played)
	await _shot("22_after_drag_play_one_more_left")
	# A second card in the same window, by keys this time.
	view = _view_of(&"warm_up")
	hud.decision.key_option(_key_of(&"warm_up"))
	await _wait(0.4)
	await _shot("23_second_card_selected")
	hud.decision.key_option(_key_of(&"warm_up"))
	await _wait(1.4)
	await _shot("24_window_used")
	enc.open_deck_editor()
	await _wait(0.5)
	enc._editor.debug_select(&"dyno")
	await _wait(0.3)
	await _shot("25_deck_editor_climbing_deck")
	enc._editor.close()
	print("CAPTURE OK" if played else "CAPTURE FAIL: the dragged card was not played")
	get_tree().quit(0 if played else 1)


## A seed whose hand holds both cards.
func _seed_with(a: StringName, b: StringName) -> int:
	for seed in 500:
		var ids: Array = enc.deck.draw_hand(seed).map(func(c: CardDefinition) -> StringName: return c.id)
		if ids.has(a) and ids.has(b):
			return seed
	return 0


func _view_of(id: StringName) -> Control:
	for opt in enc.hud.decision._options:
		if opt.card != null and opt.card.id == id:
			return opt.view
	return null


func _key_of(id: StringName) -> String:
	for opt in enc.hud.decision._options:
		if opt.card != null and opt.card.id == id:
			return opt.id
	return ""


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)


func _mouse_move(at: Vector2, relative: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = relative  # the viewport starts a drag from accumulated motion
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 40.0) -> void:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > timeout:
			printerr("CAPTURE: timed out")
			get_tree().quit(1)
			return
