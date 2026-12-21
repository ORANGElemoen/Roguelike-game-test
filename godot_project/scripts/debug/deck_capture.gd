extends Node
## Renders preview screenshots of the deck editor and the reward screen by
## playing The Broken Ridge with the starter deck. Needs a display (on a
## headless machine use xvfb-run and --rendering-driver opengl3):
##
##   godot --path godot_project --resolution 1280x720 -- --capture-deck=/tmp/shots
##
## Development tool only; the game never loads it unless asked.

var out_dir: String = "user://previews"

@onready var enc: Node = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.8)
	enc.handle_key(KEY_D)
	await _wait(0.4)
	enc._editor.debug_select(&"summiteers_watch")
	await _wait(0.3)
	await _shot("11_deck_editor_starter")
	enc._editor.close()
	await _wait(0.2)
	# Climb fast; Calculated Risk at the hazard for a strong score.
	enc.presenter.playback_speed = 8.0
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return hud.window_open() and enc.runner.window.kind == DecisionWindow.Kind.HAZARD)
	enc.handle_key(KEY_Q)
	enc.handle_key(KEY_Q)
	await _wait(1.0)
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return hud.window_open())
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return enc._rewards.is_open())
	await _wait(0.8)
	await _shot("12_reward_offer")
	enc._rewards.debug_select(0)
	await _wait(0.4)
	await _shot("13_reward_card_selected")
	enc._rewards.debug_select(3)
	await _wait(0.4)
	await _shot("14_reward_supplies_selected")
	enc._rewards.debug_select(0)
	var picked: CardDefinition = enc._rewards.offer.cards[0]
	enc._rewards._confirm_selected()
	await _until(func() -> bool: return not enc._rewards.visible)
	await _wait(0.3)
	await _shot("15_after_reward")
	# Fill the bench to show the editor with more cards.
	var pool := CardPool.load_all()
	for id in [&"last_push", &"guide_rope", &"bold_line", &"sticky_gloves", &"dyno", &"second_wind", &"approach_shoes"]:
		enc.deck.add_card(pool.get_card(id))
	enc.open_deck_editor()
	await _wait(0.4)
	enc._editor.debug_select(&"guide_rope")
	await _wait(0.3)
	await _shot("16_deck_editor_bench_swap")
	enc._editor._do_action()
	await _wait(0.3)
	enc._editor.debug_select(&"guide_rope")
	await _wait(0.3)
	await _shot("17_deck_editor_after_swap")
	enc._editor.close()
	await _wait(0.6)
	await _shot("18_full_build_row")
	print("picked ", picked.display_name)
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


func _until(cond: Callable, timeout: float = 40.0) -> void:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > timeout:
			printerr("CAPTURE: timed out")
			get_tree().quit(1)
			return
