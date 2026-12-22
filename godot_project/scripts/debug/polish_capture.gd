extends SceneTree
## Preview pictures for the polish pass (display settings, controller
## focus and hints, keyword tooltips). Needs a display; on a server:
##
##   xvfb-run -s "-screen 0 1280x720x24" godot --path godot_project \
##       --rendering-driver opengl3 --resolution 1280x720 \
##       --script res://scripts/debug/polish_capture.gd -- --out=/tmp/polish

var out_dir := "/tmp/polish"
var shell: GameShell


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Profiles, saves and tips in a capture folder, never the player's own.
	SaveProfiles.root = "user://capture_polish_profiles"
	SaveProfiles.legacy_dir = "user://capture_polish_legacy/"
	SaveProfiles.wipe_all()
	GameSettings.path = "user://capture_polish_settings.cfg"
	_run.call_deferred()


func _shot(name: String, frames: int = 10) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _pad(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	root.push_input(ev)
	for i in 2:
		await process_frame
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	for i in 2:
		await process_frame


func _run() -> void:
	RunSave.delete()
	GameSettings.reset_to_defaults()
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	await _shot("00_warmup", 30)
	# Settings with the new rows.
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.settings_button))
	shell.menu.handle_key(KEY_ENTER)
	var s := shell.settings
	s._set_focus(s._rows.find(s.display))
	await _shot("01_settings_display_row")
	s.handle_key(KEY_RIGHT)  # Borderless (headless-safe: the window itself is left alone in tests only)
	await _shot("02_settings_borderless_resolution_greyed")
	s.handle_key(KEY_LEFT)
	s._set_focus(s._rows.find(s.resolution))
	s.handle_key(KEY_RIGHT)
	await _shot("03_settings_resolution_row")
	s._set_focus(s._rows.find(s.tips))
	await _shot("12_settings_card_tooltips_row")
	GameSettings.reset_to_defaults()
	s.handle_key(KEY_ESCAPE)
	# A run, played with the controller.
	await shell.start_new_run(5)
	await _shot("04_warmup_map", 30)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _shot("05_map_controller_hints")
	var game := shell.game
	for n in game.expedition.reachable():
		if n.is_climb():
			game.map_screen.select(n.id)
			break
	await _pad(JOY_BUTTON_A)
	var guard := 0
	while game.encounter == null and guard < 600:
		await process_frame
		guard += 1
	var enc = game.encounter
	guard = 0
	while not enc.hud.window_open() and guard < 4000:
		await process_frame
		guard += 1
	await _shot("06_window_pad_starts_on_continue", 30)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _shot("07_window_card_focused_with_tooltip", 20)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _shot("08_window_next_card_tooltip", 20)
	await _pad(JOY_BUTTON_B)
	# Interactive HUD: Supplies, the target's details, minimised panels,
	# and a hovered card's tooltip with its × and Don't show tips.
	InputMode.set_device(InputMode.Device.MOUSE)
	game.expedition.deck.add_supplies(60)
	enc.hud.set_supplies(game.expedition.deck.supplies)
	enc.hud.toggle_target_details()
	await _shot("13_target_details_and_supplies", 20)
	enc.hud.toggle_target_details()
	enc.hud.decision.toggle_panels()
	await _shot("14_side_panels_minimised", 20)
	var hand_view: CardView = enc.hud.decision._options[1].view
	hand_view.force_hover(true)
	await _shot("15_hover_tooltip_with_close_and_dont_show", 40)
	hand_view.force_hover(false)
	enc.hud.decision.toggle_panels()
	await _shot("16_side_panels_open_again", 20)
	# Mouse hover tooltip on the deck editor.
	InputMode.set_device(InputMode.Device.MOUSE)
	game.deck_editor.open(game.expedition.deck)
	await _shot("10_warmup_deck", 10)
	var ed: DeckEditor = game.deck_editor
	for item in ed._items:
		if item.view is CardView and (item.view as CardView).card.is_active():
			(item.view as CardView).force_hover(true)
			break
	await _shot("11_deck_editor_hover_tooltip", 40)
	print("done")
	quit(0)
