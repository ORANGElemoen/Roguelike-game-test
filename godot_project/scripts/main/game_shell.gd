class_name GameShell
extends Node
## The whole game around an expedition (main scene, scenes/main/main_menu.tscn):
## main menu → a run (scenes/main/expedition.tscn) → Success or Failed with
## stats → back to the main menu. Also owns the settings, the saved run,
## and the brightness layer. Music and sounds come from the Audio autoload
## (AudioDirector plays the menu theme while this scene shows the menu).
##
## Between runs: PlayerProfile (user://profile.json) keeps the totals,
## milestones and grades. A finished run is recorded there and the end
## screen lists what it unlocked. Start run opens the run setup (grade and
## starting kit) once there is a choice; Progress on the menu shows it all.
## Rewards and traders offer only the cards unlocked so far.
##
## Saving: after every stop on the map (and when a run starts), the run is
## written to RunSave; Load save picks it up there. A finished run deletes
## its save. Esc anywhere in a run (or the Menu plaque on the map) pauses the
## game and opens the pause menu. Esc first clears what it already clears
## there (a picked point, option or card; the deck editor closes).
##
## The developer flags (--smoke, --capture=..., --smoke-expedition,
## --capture-map=...) skip the menu and open the expedition scene, so the
## checks in the README work as before.

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"
## The guided climb's mountain: a gentle first climb with a hazard and a
## resting ledge, so the first lessons come early (TutorialCoach).
const GUIDED_SEED := 28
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
## How to play (main menu and pause menu) and the guided climb's coach.
var how_to: HowToPlayPanel
var coach: TutorialCoach
## Unlocks and grades between runs, the run setup and the Progress screen.
var profile: PlayerProfile
var run_setup: RunSetupPanel
var progress: ProgressPanel
## The story: panels for the opening, the summit register and being sent
## down, and June's pages from the Progress screen.
var story: StoryScene
var register_book: RegisterBook
## How to play was opened from the pause menu (go back there on close).
var _how_to_from_pause: bool = false
## Settings was opened from the pause menu (go back there on close).
var _settings_from_pause: bool = false
var _loading: bool = false
## The loading screen between screens (LoadingScreen): Start run, Load save,
## the guided climb, and (through the game) climbs and back to the map.
var loading: LoadingScreen
## A run is being started (the loading screen is up): a second press waits.
var _starting: bool = false
## Runs started this session, to take the loading pictures in turn.
var _runs_started: int = 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		for flag in DEV_FLAGS:
			if a == flag or (flag.ends_with("=") and a.begins_with(flag)):
				get_tree().change_scene_to_file.call_deferred(EXPEDITION_SCENE)
				return
	config = load("res://resources/expedition/expedition_config.tres")
	GameSettings.load_settings()
	profile = PlayerProfile.current()
	brightness = BrightnessLayer.new()
	add_child(brightness)
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 50
	add_child(menu_layer)
	menu = MainMenu.new()
	menu.start_requested.connect(_on_start)
	menu.load_requested.connect(load_saved_run)
	menu.settings_requested.connect(func() -> void: open_settings(false))
	menu.how_to_play_requested.connect(func() -> void: open_how_to(false))
	menu.progress_requested.connect(open_progress)
	menu.quit_requested.connect(func() -> void: get_tree().quit())
	menu_layer.add_child(menu)
	overlay = CanvasLayer.new()
	overlay.layer = 60
	# The pause menu, settings and confirm keep working while the run is paused.
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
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
	pause_menu.how_to_play_requested.connect(func() -> void: open_how_to(true))
	pause_menu.quit_to_menu_requested.connect(save_and_quit_to_menu)
	overlay.add_child(pause_menu)
	end_screen = RunEndScreen.new()
	end_screen.done.connect(back_to_menu)
	overlay.add_child(end_screen)
	how_to = HowToPlayPanel.new()
	how_to.guided_requested.connect(_on_guided)
	how_to.closed.connect(_on_how_to_closed)
	overlay.add_child(how_to)
	run_setup = RunSetupPanel.new()
	run_setup.closed.connect(_on_menu_panel_closed)
	run_setup.start_confirmed.connect(_on_run_setup_confirmed)
	overlay.add_child(run_setup)
	progress = ProgressPanel.new()
	progress.closed.connect(_on_menu_panel_closed)
	progress.register_requested.connect(open_register)
	overlay.add_child(progress)
	register_book = RegisterBook.new()
	register_book.page_requested.connect(func(g: int) -> void:
		story.play([LoreText.page_panel(g), {"art": &"juniper_house_reading", "text": LoreText.JUNE_REPLIES[g]}]))
	register_book.opening_requested.connect(func() -> void: story.play(LoreText.opening_panels()))
	overlay.add_child(register_book)
	confirm = ConfirmPanel.new()
	overlay.add_child(confirm)
	settings = SettingsPanel.new()
	settings.closed.connect(_on_settings_closed)
	overlay.add_child(settings)
	coach = TutorialCoach.new()
	coach.shell = self
	overlay.add_child(coach)
	story = StoryScene.new()
	overlay.add_child(story)
	loading = LoadingScreen.new()
	add_child(loading)
	get_viewport().size_changed.connect(_place_plaque)
	show_menu()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-menu="):
			var cap: Node = load("res://scripts/debug/menu_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-menu="))
			add_child(cap)
		elif a.begins_with("--capture-tutorial="):
			var tcap: Node = load("res://scripts/debug/tutorial_capture.gd").new()
			tcap.set("out_dir", a.trim_prefix("--capture-tutorial="))
			add_child(tcap)
		elif a.begins_with("--capture-guide="):
			var gcap: Node = load("res://scripts/debug/guide_capture.gd").new()
			gcap.set("out_dir", a.trim_prefix("--capture-guide="))
			add_child(gcap)
		elif a.begins_with("--capture-progress="):
			var prcap: Node = load("res://scripts/debug/progress_capture.gd").new()
			prcap.set("out_dir", a.trim_prefix("--capture-progress="))
			add_child(prcap)
		elif a.begins_with("--capture-story="):
			var scap: Node = load("res://scripts/debug/story_capture.gd").new()
			scap.set("out_dir", a.trim_prefix("--capture-story="))
			add_child(scap)
		elif a.begins_with("--capture-loading="):
			var lcap: Node = load("res://scripts/debug/loading_capture.gd").new()
			lcap.set("out_dir", a.trim_prefix("--capture-loading="))
			add_child(lcap)
		elif a.begins_with("--capture-guide-pictures="):
			var pcap: Node = load("res://scripts/debug/guide_picture_capture.gd").new()
			pcap.set("out_dir", a.trim_prefix("--capture-guide-pictures="))
			add_child(pcap)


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
	if not profile.opening_seen:
		menu.accepting_input = false
		await story.play(LoreText.opening_panels())
		profile.see_opening()
		menu.accepting_input = true
	if profile.has_choices():
		open_run_setup()
		return
	start_new_run()


## Starts a run on a new mountain (seed -1 = random), at [param grade]
## with starting kit [param kit]. Await it: the loading screen comes first.
func start_new_run(seed: int = -1, grade: int = 0, kit: StringName = Unlocks.STARTER_KIT) -> void:
	await _begin_game(null, null, seed, grade, kit)


## The run setup: pick a grade and a starting kit, then the run starts.
func open_run_setup() -> void:
	menu.accepting_input = false
	run_setup.open_for(profile, config)


func _on_run_setup_confirmed(grade: int, kit: StringName) -> void:
	profile.remember_setup(grade, kit)
	start_new_run(-1, grade, kit)


## June's register pages, from the Progress screen.
func open_register() -> void:
	register_book.open_for(profile)


func open_progress() -> void:
	MenuSounds.play(&"click")
	menu.accepting_input = false
	progress.open_for(profile)


func _on_menu_panel_closed() -> void:
	if game == null:
		menu.accepting_input = true


## How to play → Play the guided climb: a new run on the guided mountain
## with the coach's tips. Over a save it asks first, like Start run.
func _on_guided() -> void:
	if RunSave.exists():
		how_to.visible = false
		confirm.ask("GUIDED CLIMB", "START THE GUIDED CLIMB?", "Your saved run will be replaced by the guided climb.", "START GUIDED CLIMB", "KEEP MY SAVE")
		var yes: bool = await confirm.answered
		how_to.visible = true
		if not yes:
			return
	start_guided_run()


## A new run on [constant GUIDED_SEED] with tips from the first stop.
func start_guided_run() -> void:
	if how_to.is_open():
		how_to.close()
	TutorialProgress.start_guided(GUIDED_SEED)
	await _begin_game(null, null, GUIDED_SEED)
	coach.begin()


## Loads the saved run. Returns false if there is none (or it is broken).
## Await it: the loading screen comes first.
func load_saved_run() -> bool:
	var data := RunSave.load_run(config)
	if data.is_empty():
		refresh_menu()
		return false
	await _begin_game(data.expedition, data.stats)
	# A saved guided climb keeps its tips.
	if TutorialProgress.is_guided(data.expedition.seed):
		coach.begin()
	return true


func _begin_game(state: ExpeditionState, p_stats: RunStats, seed: int = -1, grade: int = 0, kit: StringName = Unlocks.STARTER_KIT) -> void:
	if _starting:
		return
	_starting = true
	if game != null:
		_end_game()
	coach.stop()
	MenuSounds.play(&"click")
	menu.accepting_input = false
	_begin_loading(state, grade)
	var files := await loading.load_files()
	var packed: PackedScene = files.get(EXPEDITION_SCENE)
	if packed == null:
		packed = load(EXPEDITION_SCENE)
	_hide_menu()
	await loading.run_step("Building the mountain", _make_game.bind(packed, state, p_stats, seed, grade, kit))
	await loading.frame_step("Drawing the mountain")
	await loading.finish()
	_starting = false


## The loading screen for a run: a loading picture (or the key art), where
## the run starts, and a line of story or a tip.
func _begin_loading(state: ExpeditionState, grade: int) -> void:
	# The loading pictures and the key art take turns.
	var pictures := ScreenArt.loading_pictures()
	var key := ScreenArt.key_art()
	if key != null:
		pictures.append(key)
	var picture: Texture2D = pictures[_runs_started % pictures.size()] if not pictures.is_empty() else null
	_runs_started += 1
	var kicker := "SETTING OUT"
	var title := "Base camp"
	if state != null:
		kicker = "PICKING UP YOUR SAVE"
		var act := state.current_act()
		if state.current() != null and act < config.acts.size():
			title = "%s · %s" % [state.act_label(act), config.acts[act].display_name]
	elif grade > 0:
		kicker = "SETTING OUT  ·  GRADE %d" % grade
	loading.begin(&"run", kicker, title, LoadingScreen.next_line(), picture, [EXPEDITION_SCENE], 2)
	# Behind a tall picture: the backdrop of the act the run starts in.
	loading.backdrop = ScreenArt.act_backdrop(state.current_act() if state != null else 0)


func _make_game(packed: PackedScene, state: ExpeditionState, p_stats: RunStats, seed: int, grade: int, kit: StringName) -> void:
	game = packed.instantiate()
	game.menu_mode = true
	game.loading = loading
	game.start_state = state
	# N on the map starts the next mountain with the same grade and kit.
	game.run_grade = state.grade if state != null else grade
	game.run_kit = state.kit if state != null else kit
	game.card_pool = Unlocks.filter_pool(CardPool.load_all(), profile)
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
	coach.stop()
	RunSave.delete()
	var unlocked := profile.record_run(e)
	game.map_screen.accepting_input = false
	game.map_screen.end_panel.visible = false
	var run_stats := stats if stats != null else RunStats.begin(e)
	if e.status == ExpeditionState.Status.WON:
		var first := profile.pages_read.is_empty()
		var new_page := profile.read_page(e.grade)
		await story.play(LoreText.summit_panels(e.grade, new_page, first))
	else:
		await story.play([LoreText.SENT_DOWN])
	if game == null or game.expedition != e:
		return
	end_screen.show_run(e, run_stats, unlocked)


## Writes the run (on every stop on the map).
func save_run() -> void:
	if game != null and game.expedition != null and game.expedition.status == ExpeditionState.Status.CLIMBING:
		RunSave.save(game.expedition, stats)


func back_to_menu() -> void:
	coach.stop()
	get_tree().paused = false
	_end_game()
	stats = null
	show_menu()


## Quits to the main menu from the pause menu. On the map the run saves as it
## is; mid-climb or at a trader the save from the stop before stands.
func save_and_quit_to_menu() -> void:
	if at_map_stop():
		save_run()
	pause_menu.close()
	back_to_menu()


## True on the map between stops: the moment the run can be saved as it is.
func at_map_stop() -> bool:
	return game != null and game.expedition != null and not game.in_section


# ---- Pause and settings ----------------------------------------------------------------

## True on the map with nothing else open: the moment the pause menu may open.
func _map_idle() -> bool:
	if game == null or game.encounter != null or game.expedition == null:
		return false
	if loading != null and loading.is_showing():
		return false
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if game.reward_screen.is_open() or game.deck_editor.is_open() or game.trader_screen.is_open() or game.event_screen.is_open():
		return false
	if pause_menu.is_open() or settings.is_open() or end_screen.is_open() or confirm.is_open():
		return false
	if how_to.is_open() or coach.is_showing():
		return false
	if story != null and story.is_open():
		return false
	return game.map_screen.is_inside_tree() and game.map_screen.accepting_input


## True when the pause menu may open: a run is under way and nothing else
## of the shell (or the deck editor) is open. Esc also needs the screen
## below to have nothing to clear with Esc itself (_escape_pauses): a picked
## map point, option or card. The reward and trader screens let Esc through
## when nothing is picked.
func can_pause() -> bool:
	if game == null or game.expedition == null:
		return false
	if loading != null and loading.is_showing():
		return false
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if pause_menu.is_open() or settings.is_open() or end_screen.is_open() or confirm.is_open():
		return false
	if how_to.is_open() or coach.is_showing():
		return false
	if game.deck_editor.is_open():
		return false
	return true


## Esc pauses only when the screen below has nothing to clear with it.
func _escape_pauses() -> bool:
	if not can_pause():
		return false
	if game.encounter != null and game.encounter.wants_escape():
		return false
	if not game.in_section and game.map_screen.markers.selected_id != -2:
		return false
	return true


func open_pause() -> void:
	if not can_pause():
		return
	MenuSounds.play(&"click")
	var e := game.expedition
	var cur := e.current()
	var where := "Base camp" if cur == null else "%s · %s" % [e.act_label(cur.act), e.section_label(cur)]
	if e.grade > 0:
		where = "Grade %d · %s" % [e.grade, where]
	var info := "%s · Grip %d · Stamina %d · Supplies %d · Score %s" % [where, e.grip, e.stamina, e.deck.supplies, UIStyle.thousands(e.score)]
	pause_menu.set_context(info, _quit_note(), at_map_stop())
	menu_plaque.visible = false  # _process stops while paused
	get_tree().paused = true
	pause_menu.open()


## What quitting from the pause menu keeps, in plain words.
func _quit_note() -> String:
	if at_map_stop():
		return PauseMenu.MAP_NOTE
	var before := game.expedition.map.node(game.expedition.visited[game.expedition.visited.size() - 2]) if game.expedition.visited.size() >= 2 else null
	var where := "base camp" if before == null else before.title()
	if game.section_kind == MapNode.Kind.SHOP:
		return "Quitting now undoes this visit to the trader. Your save is from %s, just before it." % where
	if game.section_kind == MapNode.Kind.EVENT:
		return "Quitting now undoes this event. Your save is from %s, just before it, and the event will play out the same way." % where
	return "Quitting now loses this climb. Your save is from %s, just before it." % where


func close_pause() -> void:
	pause_menu.close()
	get_tree().paused = false


func open_settings(from_pause: bool) -> void:
	_settings_from_pause = from_pause
	if from_pause:
		pause_menu.visible = false
	else:
		menu.accepting_input = false
	settings.open()


## How to play, from the main menu (with the guided climb) or the pause menu.
func open_how_to(from_pause: bool) -> void:
	_how_to_from_pause = from_pause
	if from_pause:
		pause_menu.visible = false
	else:
		menu.accepting_input = false
	how_to.open_guide(not from_pause)


func _on_how_to_closed() -> void:
	if _how_to_from_pause and pause_menu.is_open():
		pause_menu.visible = true
	elif game == null:
		menu.accepting_input = true


func _on_settings_closed() -> void:
	if _settings_from_pause and pause_menu.is_open():
		pause_menu.visible = true
	elif game == null:
		menu.accepting_input = true


func _input(event: InputEvent) -> void:
	# Esc anywhere in a run: the screen below clears its own selection
	# first (see _escape_pauses), otherwise the pause menu opens.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _escape_pauses():
			open_pause()
			get_viewport().set_input_as_handled()


func _place_plaque() -> void:
	var vs := get_viewport().get_visible_rect().size
	menu_plaque.position = Vector2(vs.x - menu_plaque.size.x - 16, vs.y - menu_plaque.size.y - 12)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Mid-climb the save from the stop before stands.
		if at_map_stop():
			save_run()
