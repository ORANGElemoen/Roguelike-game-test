class_name GameShell
extends Node
## The whole game around an expedition (main scene, scenes/main/main_menu.tscn):
## main menu → a run (scenes/main/expedition.tscn) → Success or Failed with
## stats → back to the main menu. Also owns the settings, the saved run,
## and the brightness layer. Music and sounds come from the Audio autoload
## (AudioDirector plays the menu theme while this scene shows the menu).
##
## Saving: after every stop on the map (and when a run starts), the run is
## written to RunSave; Load save picks it up there. A finished run deletes
## its save. Esc or the Menu plaque on the map opens the pause menu.
##
## The developer flags (--smoke, --capture=..., --smoke-expedition,
## --capture-map=...) skip the menu and open the expedition scene, so the
## checks in the README work as before.

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"
const DEV_FLAGS := ["--smoke", "--smoke-expedition", "--capture=", "--capture-deck=", "--capture-hand=", "--capture-map=", "--seed="]

## The run being played (null on the main menu).
var game: ExpeditionGame = null
var stats: RunStats = null
var config: ExpeditionConfig

var brightness: BrightnessLayer
var menu_layer: CanvasLayer
var menu: MainMenu
var overlay: CanvasLayer
var settings: SettingsPanel
var pause_menu: PauseMenu
var confirm: ConfirmPanel
var end_screen: RunEndScreen
var menu_plaque: PlaqueButton
## Settings was opened from the pause menu (go back there on close).
var _settings_from_pause: bool = false
var _loading: bool = false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		for flag in DEV_FLAGS:
			if a == flag or (flag.ends_with("=") and a.begins_with(flag)):
				get_tree().change_scene_to_file.call_deferred(EXPEDITION_SCENE)
				return
	config = load("res://resources/expedition/expedition_config.tres")
	GameSettings.load_settings()
	brightness = BrightnessLayer.new()
	add_child(brightness)
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 50
	add_child(menu_layer)
	menu = MainMenu.new()
	menu.start_requested.connect(_on_start)
	menu.load_requested.connect(load_saved_run)
	menu.settings_requested.connect(func() -> void: open_settings(false))
	menu.quit_requested.connect(func() -> void: get_tree().quit())
	menu_layer.add_child(menu)
	overlay = CanvasLayer.new()
	overlay.layer = 60
	add_child(overlay)
	menu_plaque = PlaqueButton.new()
	menu_plaque.text = "MENU"
	menu_plaque.key_text = "Esc"
	menu_plaque.color = UIStyle.EARTH
	menu_plaque.pressed.connect(open_pause)
	menu_plaque.visible = false
	overlay.add_child(menu_plaque)
	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(close_pause)
	pause_menu.settings_requested.connect(func() -> void: open_settings(true))
	pause_menu.quit_to_menu_requested.connect(save_and_quit_to_menu)
	overlay.add_child(pause_menu)
	end_screen = RunEndScreen.new()
	end_screen.done.connect(back_to_menu)
	overlay.add_child(end_screen)
	confirm = ConfirmPanel.new()
	overlay.add_child(confirm)
	settings = SettingsPanel.new()
	settings.closed.connect(_on_settings_closed)
	overlay.add_child(settings)
	get_viewport().size_changed.connect(_place_plaque)
	show_menu()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-menu="):
			var cap: Node = load("res://scripts/debug/menu_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-menu="))
			add_child(cap)


func _process(delta: float) -> void:
	if game != null and stats != null and not pause_menu.is_open() and not end_screen.is_open():
		stats.play_seconds += delta
	var on_map := _map_idle()
	menu_plaque.visible = on_map
	if on_map:
		_place_plaque()


# ---- Main menu ---------------------------------------------------------------------------

func show_menu() -> void:
	menu_layer.visible = true
	menu.process_mode = Node.PROCESS_MODE_INHERIT
	menu.accepting_input = true
	refresh_menu()
	menu.focus_default()


func refresh_menu() -> void:
	var summary := ""
	if RunSave.exists():
		var data := RunSave.load_run(config)
		if data.is_empty():
			summary = ""
		else:
			summary = RunSave.describe(data.expedition)
	menu.set_save_summary(summary)


func _hide_menu() -> void:
	menu_layer.visible = false
	menu.accepting_input = false
	menu.process_mode = Node.PROCESS_MODE_DISABLED  # the art stops animating


func _on_start() -> void:
	if RunSave.exists():
		menu.accepting_input = false
		confirm.ask("NEW RUN", "START A NEW RUN?", "Your saved run will be replaced by the new one.", "START NEW RUN", "KEEP MY SAVE")
		var yes: bool = await confirm.answered
		menu.accepting_input = true
		if not yes:
			return
	start_new_run()


## Starts a run on a new mountain (seed -1 = random).
func start_new_run(seed: int = -1) -> void:
	_begin_game(null, null, seed)


## Loads the saved run. Returns false if there is none (or it is broken).
func load_saved_run() -> bool:
	var data := RunSave.load_run(config)
	if data.is_empty():
		refresh_menu()
		return false
	_begin_game(data.expedition, data.stats)
	return true


func _begin_game(state: ExpeditionState, p_stats: RunStats, seed: int = -1) -> void:
	if game != null:
		_end_game()
	MenuSounds.play(&"click")
	_hide_menu()
	game = load(EXPEDITION_SCENE).instantiate()
	game.menu_mode = true
	game.start_state = state
	stats = p_stats
	_loading = state != null
	game.expedition_started.connect(_on_expedition_started)
	game.map_ready.connect(save_run)
	game.section_finished.connect(_on_section_finished)
	game.expedition_ended.connect(_on_expedition_ended)
	add_child(game)
	# The Menu plaque sits over the map: points under it can't be picked.
	game.map_screen.markers.blockers.append(menu_plaque)
	if state == null and seed >= 0:
		game.new_expedition(seed)
	_loading = false


func _end_game() -> void:
	if game == null:
		return
	game.queue_free()
	remove_child(game)
	game = null


func _on_expedition_started(e: ExpeditionState) -> void:
	# A loaded run keeps its stats; a new mountain (also N on the map) starts fresh ones.
	if not _loading or stats == null:
		stats = RunStats.begin(e)


func _on_section_finished(node: MapNode, result: EncounterResult) -> void:
	if stats != null and game != null:
		stats.record_section(game.expedition, node, result)


func _on_expedition_ended(e: ExpeditionState) -> void:
	RunSave.delete()
	game.map_screen.accepting_input = false
	game.map_screen.end_panel.visible = false
	end_screen.show_run(e, stats if stats != null else RunStats.begin(e))


## Writes the run (on every stop on the map).
func save_run() -> void:
	if game != null and game.expedition != null and game.expedition.status == ExpeditionState.Status.CLIMBING:
		RunSave.save(game.expedition, stats)


func back_to_menu() -> void:
	_end_game()
	stats = null
	show_menu()


func save_and_quit_to_menu() -> void:
	save_run()
	pause_menu.close()
	back_to_menu()


# ---- Pause and settings ----------------------------------------------------------------

## True on the map with nothing else open: the moment the pause menu may open.
func _map_idle() -> bool:
	if game == null or game.encounter != null or game.expedition == null:
		return false
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if game.reward_screen.is_open() or game.deck_editor.is_open() or game.trader_screen.is_open():
		return false
	if pause_menu.is_open() or settings.is_open() or end_screen.is_open() or confirm.is_open():
		return false
	return game.map_screen.is_inside_tree() and game.map_screen.accepting_input


func open_pause() -> void:
	if not _map_idle():
		return
	MenuSounds.play(&"click")
	game.map_screen.accepting_input = false
	pause_menu.open()


func close_pause() -> void:
	pause_menu.close()
	if game != null:
		game.map_screen.accepting_input = true


func open_settings(from_pause: bool) -> void:
	_settings_from_pause = from_pause
	if from_pause:
		pause_menu.visible = false
	else:
		menu.accepting_input = false
	settings.open()


func _on_settings_closed() -> void:
	if _settings_from_pause and pause_menu.is_open():
		pause_menu.visible = true
	elif game == null:
		menu.accepting_input = true


func _input(event: InputEvent) -> void:
	# Esc on the map: clear a selected route point first (the map does
	# that), otherwise open the pause menu.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _map_idle() and game.map_screen.markers.selected_id == -2:
			open_pause()
			get_viewport().set_input_as_handled()


func _place_plaque() -> void:
	var vs := get_viewport().get_visible_rect().size
	menu_plaque.position = Vector2(vs.x - menu_plaque.size.x - 16, vs.y - menu_plaque.size.y - 12)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _map_idle():
			save_run()
