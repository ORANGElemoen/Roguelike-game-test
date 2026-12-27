extends SceneTree
## Menu flow tests: the real main scene (GameShell) played by key, the way
## a person would: main menu → run → Success / Failed with stats → main
## menu; save and quit, then Load save; settings; the pause menu.
##
##   godot --headless --script res://tests/run_menu_flow_tests.gd
##
## Exit code 0 = all passed. Uses test save files in user://, so the
## player's own save and settings are never touched.

const GAME_SCENE := "res://scenes/main/main_menu.tscn"
const MAX_FRAMES := 20000

var shell: GameShell
var failures: PackedStringArray = []
var _scenario: String = ""
var _total := 0


func _initialize() -> void:
	# These suites cover the v0.2 climb screen, kept behind this switch until
	# their scenarios are ported to the v0.3 pitch (tests/run_pitch_flow_tests.gd).
	ExpeditionGame.use_pitch = false
	GameSettings.path = "user://test_flow_settings.cfg"
	# Profiles, run saves, progress and tips in a test folder.
	SaveProfiles.root = "user://test_flow_profiles"
	SaveProfiles.legacy_dir = "user://test_flow_legacy/"
	SaveProfiles.wipe_all()
	# Stories have their own tests; elsewhere they would wait for a key.
	StoryScene.auto_skip = true
	_run.call_deferred()


func _run() -> void:
	for name in [
		"the_game_opens_on_the_main_menu",
		"start_run_fall_show_stats_done_back_to_menu",
		"save_and_quit_then_load_resumes",
		"start_run_uses_a_free_slot_and_asks_which_to_replace_when_full",
		"load_save_lists_the_runs_and_deletes_one",
		"profiles_keep_their_own_unlocks_and_runs",
		"deleting_a_profile_asks_first",
		"old_saves_move_into_profile_1",
		"rename_a_run_and_edit_a_profile",
		"settings_change_the_buses_and_persist",
		"esc_on_the_map_pauses_and_resumes",
		"esc_mid_climb_pauses_and_quitting_keeps_the_stop_before",
		"esc_on_the_rewards_clears_a_pick_first_then_pauses",
		"the_menu_plaque_never_hides_a_route_point",
		"progress_opens_from_the_menu_and_esc_goes_back",
		"with_unlocks_start_run_offers_grade_and_kit",
		"a_finished_run_is_recorded_and_the_end_screen_lists_unlocks",
		"the_opening_plays_on_the_first_start_run",
		"the_morning_plays_before_every_run",
		"a_fall_is_sent_down_before_the_end_screen",
		"junes_pages_open_from_progress",
		"mags_tips_show_once_per_profile",
		"climb_again_goes_straight_to_the_next_run",
		"the_guidebook_opens_from_progress_and_the_pause_menu",
		"each_kit_picks_its_own_grade_in_run_setup",
		"kit_ladders_open_from_progress",
		"the_daily_climb_starts_from_the_menu_and_keeps_the_best",
		"a_challenge_route_opens_after_a_summit_and_starts",
		"past_runs_open_from_progress_and_list_every_finished_run",
	]:
		_total += 1
		_scenario = name
		var before := failures.size()
		SaveProfiles.wipe_all()
		await _start()
		await call(name)
		StoryScene.auto_skip = true
		await _stop()
		if failures.size() == before:
			print("  PASS  menu::%s" % name)
	SaveProfiles.wipe_all()
	_clear_legacy()
	if FileAccess.file_exists(GameSettings.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	for f in failures:
		printerr("  FAIL  menu::%s" % f)
	var seen := {}
	for f in failures:
		seen[f.get_slice(":", 0)] = true
	print("\n%d menu flow tests, %d failed" % [_total, seen.size()])
	quit(1 if seen.size() > 0 else 0)


# ---- Scenarios ---------------------------------------------------------------------

func the_game_opens_on_the_main_menu() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == GAME_SCENE, "F5 opens the game shell")
	_check(shell.menu_layer.visible and shell.menu.accepting_input, "the main menu shows and takes keys")
	_check(shell.game == null, "no run yet")
	_check(shell.menu.load_button.disabled, "Load save is greyed out with no save")
	_check(shell.menu._focus == 0, "Start run has focus")


## The whole loop: Start run, a fall ends it, FAILED with stats, Done back
## to the menu. A finished run leaves no save behind.
func start_run_fall_show_stats_done_back_to_menu() -> void:
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null and not shell.menu_layer.visible, "Enter on Start run starts a run")
	if shell.game == null:
		return
	_check(RunSave.exists(), "the run saves at base camp")
	var e := shell.game.expedition
	e.fingertips_used = true  # Fingertips spent: this fall ends it
	e.grip = 1
	e.stamina = 1
	e.deck.add_card(CardPool.load_all().get_card(&"dyno"))
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	_check(shell.end_screen.is_open(), "the end screen shows after the fall")
	_check(not shell.end_screen.won, "it says FAILED")
	_check(not shell.game.map_screen.end_panel.visible, "the map's own end panel stays hidden")
	_check(not RunSave.exists(), "a finished run deletes its save")
	_check(shell.stats.sections.size() == 1, "the climb is in the stats")
	shell.end_screen.handle_key(KEY_S)
	_check(shell.end_screen.stats_shown, "S shows the stats")
	_check(not shell.end_screen.stat_rows.is_empty(), "there are stat rows")
	shell.game.map_screen.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.end_screen.is_open(), "the map under the end screen ignores Enter")
	shell.end_screen.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game == null, "Done ends the run")
	_check(shell.menu_layer.visible and shell.menu.accepting_input, "Done goes back to the main menu")
	_check(shell.menu.load_button.disabled, "no save to load after a finished run")


## Take a stop, quit from the pause menu, then Load save puts you back on
## the same mountain at the same point with the same stats.
func save_and_quit_then_load_resumes() -> void:
	await shell.start_new_run(7)
	await _frames(3)
	await _enter_first_climb()
	await _play_until(func() -> bool: return _map_idle())
	var e := shell.game.expedition
	if e.status != ExpeditionState.Status.CLIMBING:
		_check(false, "fell on the first climb of seed 7 (test needs a survivable start)")
		return
	var where := e.current_id
	var grip := e.grip
	var score := e.score
	var cards: Dictionary = e.deck.to_dict()
	var sections := shell.stats.sections.size()
	shell.open_pause()
	_check(shell.pause_menu.is_open(), "the pause menu opens on the map")
	shell.pause_menu.handle_key(KEY_UP)  # the quit button is last
	shell.pause_menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game == null and shell.menu_layer.visible, "Save and quit goes to the main menu")
	_check(not shell.menu.load_button.disabled, "Load save is available")
	_check(shell.menu.load_button.subtitle.begins_with("Act I"), "Load save says where the run is: %s" % shell.menu.load_button.subtitle)
	_check(shell.menu._focus == 1, "the menu starts on Load save")
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.runs_screen.is_open(), "Load save lists the saved runs")
	_check(shell.runs_screen.focused_row() == 0, "on the saved run")
	shell.runs_screen.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Load save starts the run")
	if shell.game == null:
		return
	var l := shell.game.expedition
	_check(l.seed == 7 and l.current_id == where, "back at the same point on the same mountain")
	_check(l.grip == grip and l.score == score, "the same Grip and score")
	_check(l.deck.to_dict() == cards, "the same deck")
	_check(shell.stats.sections.size() == sections, "the stats carried over")
	_check(shell.game.map_screen.accepting_input, "the map takes keys")


## Start run with a save takes the next free slot and keeps the save; with
## every slot full it lists the runs to pick one to replace, and asks.
func start_run_uses_a_free_slot_and_asks_which_to_replace_when_full() -> void:
	await shell.start_new_run(11)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	_check(RunSave.exists(1), "run 1 is saved")
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(not shell.confirm.is_open() and shell.game != null, "Start run starts at once in a free slot")
	_check(SaveProfiles.active_slot == 2 and RunSave.exists(2), "the new run saves in slot 2")
	_check(RunSave.exists(1), "run 1 is kept")
	shell.save_and_quit_to_menu()
	await _frames(2)
	SaveProfiles.active_slot = 3
	await shell.start_new_run(13)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	_check(SaveProfiles.free_slot() == -1, "every slot is full")
	_check(shell.menu.load_button.subtitle.begins_with("3 saved runs"), "Load save counts them: %s" % shell.menu.load_button.subtitle)
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.runs_screen.is_open() and shell.runs_screen.replacing, "with every slot full, Start run asks which run to replace")
	_check(shell.game == null, "no run yet")
	shell.runs_screen.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.runs_screen.is_open() and shell.menu.accepting_input, "Esc goes back to the menu")
	_check(SaveProfiles.used_slots().size() == 3, "every run is kept")
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.runs_screen.focused_row() == 2, "on run 3, the newest")
	shell.runs_screen.handle_key(KEY_UP)  # run 2
	shell.runs_screen.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.confirm.is_open(), "replacing a run asks first")
	shell.confirm.handle_key(KEY_ENTER)  # focus starts on Keep it
	await _frames(2)
	_check(shell.runs_screen.is_open() and shell.game == null, "Keep it keeps it")
	shell.runs_screen.handle_key(KEY_ENTER)
	await _frames(2)
	shell.confirm.handle_key(KEY_LEFT)
	shell.confirm.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Replace it starts a new run")
	_check(SaveProfiles.active_slot == 2, "in slot 2")
	if shell.game != null:
		_check(shell.stats != null and shell.stats.sections.is_empty(), "fresh stats")
		var data := RunSave.load_run(shell.config, null, 2)
		_check(not data.is_empty() and data.expedition.seed == shell.game.expedition.seed, "slot 2 now holds the new run")
		_check(RunSave.load_run(shell.config, null, 1).expedition.seed == 11, "run 1 is untouched")


## Load save lists the profile's runs: Enter on one continues it, D asks
## before deleting one, and an empty slot starts a new run.
func load_save_lists_the_runs_and_deletes_one() -> void:
	SaveProfiles.active_slot = 1
	await shell.start_new_run(11)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	SaveProfiles.active_slot = 3
	await shell.start_new_run(17)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	shell.menu._set_focus(1)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var rs := shell.runs_screen
	_check(rs.is_open() and rs.rows.size() == SaveProfiles.RUN_SLOTS, "Load save lists %d run slots" % SaveProfiles.RUN_SLOTS)
	_check(rs.rows[0].filled and not rs.rows[1].filled and rs.rows[2].filled, "runs 1 and 3 are saved, slot 2 is empty")
	_check(String(rs.rows[2].line).contains("saved "), "a run says when it was saved: %s" % rs.rows[2].line)
	_check(rs.focused_row() == 2, "the newest run has focus")
	_check(rs.delete_buttons[1].disabled, "an empty slot can't be deleted")
	rs.handle_key(KEY_UP)
	_check(rs.focused_row() == 1, "↑ goes to the empty slot")
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_D)
	await _frames(2)
	_check(shell.confirm.is_open(), "D asks before deleting run 1")
	_check(not rs.accepting_input, "the list waits")
	shell.confirm.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(RunSave.exists(1) and rs.accepting_input, "Esc keeps it")
	rs.handle_key(KEY_RIGHT)
	_check(rs.focused_col() == 1, "→ goes to Rename beside it")
	rs.handle_key(KEY_RIGHT)
	_check(rs.focused_col() == 2, "→ again goes to Delete")
	rs.handle_key(KEY_ENTER)
	await _frames(2)
	shell.confirm.handle_key(KEY_LEFT)
	shell.confirm.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not RunSave.exists(1), "Delete run deletes run 1")
	_check(RunSave.exists(3), "run 3 stays")
	_check(rs.is_open() and not rs.rows[0].filled, "the list shows slot 1 empty")
	rs.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(shell.menu.load_button.subtitle.contains("Act I") or shell.menu.load_button.subtitle.contains("Base camp"), "Load save shows the one run left: %s" % shell.menu.load_button.subtitle)
	shell.menu._set_focus(1)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	rs.handle_key(KEY_ENTER)  # run 3, the only one
	await _frames(3)
	_check(shell.game != null and shell.game.expedition.seed == 17, "Enter continues run 3")
	_check(SaveProfiles.active_slot == 3, "and it saves back to slot 3")


## Each profile has its own unlocks and runs: a new run on a fresh profile
## starts with none of another profile's unlocks.
func profiles_keep_their_own_unlocks_and_runs() -> void:
	shell.profile.unlocked.append("clear_act_1")
	shell.profile.unlocked.append("finish_3_runs")
	shell.profile.highest_grade = 3
	shell.profile.opening_seen = true
	shell.profile.save()
	SaveProfiles.active_slot = 1
	await shell.start_new_run(11)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	_check(shell.menu.profile_button.subtitle.begins_with("Profile 1"), "the menu says Profile 1: %s" % shell.menu.profile_button.subtitle)
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.profile_button))
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var ps := shell.profiles_screen
	_check(ps.is_open() and ps.rows.size() == SaveProfiles.COUNT, "Profile lists %d profiles" % SaveProfiles.COUNT)
	_check(ps.focused_row() == 0 and ps.rows[0].active, "on Profile 1, the one being played")
	_check(String(ps.rows[0].line).contains("Grade 3 open") and String(ps.rows[0].line).contains("1 saved run"), "Profile 1 shows its progress: %s" % ps.rows[0].line)
	_check(not ps.rows[1].filled and ps.delete_buttons[1].disabled, "Profile 2 is empty")
	ps.handle_key(KEY_DOWN)
	ps.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not ps.is_open() and shell.menu.accepting_input, "picking Profile 2 goes back to the menu")
	_check(SaveProfiles.active == 2, "Profile 2 is played")
	_check(shell.menu.profile_button.subtitle == "Profile 2 · new", "the menu says so: %s" % shell.menu.profile_button.subtitle)
	_check(shell.menu.load_button.disabled, "Profile 2 has no saved run")
	_check(shell.profile.unlocked.is_empty() and shell.profile.highest_grade == 0, "and no unlocks")
	_check(not shell.profile.has_choices(), "so Start run has nothing to choose")
	StoryScene.auto_skip = true
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(not shell.run_setup.is_open() and shell.game != null, "Start run starts at once, at the standard grade")
	if shell.game != null:
		_check(shell.game.run_grade == 0 and shell.game.run_kit == Unlocks.STARTER_KIT, "with the starter kit")
		_check(Unlocks.locked_cards(shell.profile).has(&"guide_rope"), "Profile 2 hasn't unlocked Guide Rope")
		_check(shell.game.card_pool.cards.all(func(c: CardDefinition) -> bool: return c.id != &"guide_rope"), "so it's not in the run's cards")
		_check(SaveProfiles.used_slots(2).size() == 1, "the run saves in Profile 2")
	shell.save_and_quit_to_menu()
	await _frames(2)
	shell.switch_profile(1)
	_check(shell.profile.has_unlocked(&"clear_act_1") and shell.profile.highest_grade == 3, "back on Profile 1, its unlocks are there")
	_check(SaveProfiles.used_slots(1).size() == 1, "and its own saved run")
	_check(shell.profile.has_choices(), "so Start run offers grades and kits")


## Delete on a profile asks first, then clears it; the others stay.
func deleting_a_profile_asks_first() -> void:
	shell.profile.highest_grade = 2
	shell.profile.save()
	shell.switch_profile(2)
	shell.profile.summits = 4
	shell.profile.save()
	SaveProfiles.active_slot = 1
	await shell.start_new_run(11)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	shell.open_profiles()
	await _frames(2)
	var ps := shell.profiles_screen
	_check(ps.focused_row() == 1, "on Profile 2, the one being played")
	ps.handle_key(KEY_D)
	await _frames(2)
	_check(shell.confirm.is_open(), "Delete asks first")
	_check(shell.confirm.sentence.contains("1 saved run"), "it says what goes: %s" % shell.confirm.sentence)
	shell.confirm.handle_key(KEY_ENTER)  # Keep it
	await _frames(2)
	_check(SaveProfiles.has_data(2), "Keep it keeps Profile 2")
	ps.handle_key(KEY_D)
	await _frames(2)
	shell.confirm.handle_key(KEY_LEFT)
	shell.confirm.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not SaveProfiles.has_data(2), "Delete profile clears Profile 2")
	_check(SaveProfiles.used_slots(2).is_empty(), "and its saved run")
	_check(SaveProfiles.active == 2 and shell.profile.summits == 0, "Profile 2 is still played, now fresh")
	_check(not ps.rows[1].filled, "the list shows it empty")
	_check(SaveProfiles.load_profile(1).highest_grade == 2, "Profile 1 is untouched")
	ps.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(shell.menu.accepting_input and shell.menu.load_button.disabled, "back on the menu with no save")


## The save and unlocks from before profiles become Profile 1's.
func old_saves_move_into_profile_1() -> void:
	await _stop()
	SaveProfiles.wipe_all()
	_clear_legacy()
	var old := PlayerProfile.new()
	old.summits = 2
	old.highest_grade = 1
	old.unlocked.append("clear_act_1")
	old.opening_seen = true
	PlayerProfile.path = SaveProfiles.legacy_dir + "profile.json"
	old.save()
	PlayerProfile.path = PlayerProfile.PATH
	PlayerProfile.reset_cache()
	RunSave.path = SaveProfiles.legacy_dir + "run_save.json"
	RunSave.save(ExpeditionState.create(load("res://resources/expedition/expedition_config.tres"), 23), null)
	RunSave.path = RunSave.PATH
	await _start()
	_check(SaveProfiles.active == 1, "Profile 1 is played")
	_check(shell.profile.summits == 2 and shell.profile.has_unlocked(&"clear_act_1"), "with the old unlocks and totals")
	_check(not shell.menu.load_button.disabled, "the old run can be loaded")
	_check(RunSave.exists(1), "it's in run slot 1")
	_check(not FileAccess.file_exists(SaveProfiles.legacy_dir + "run_save.json"), "the old file moved")
	shell.menu.handle_key(KEY_ENTER)  # Load save has focus
	await _frames(2)
	shell.runs_screen.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null and shell.game.expedition.seed == 23, "and it plays on")


func settings_change_the_buses_and_persist() -> void:
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.settings_button))
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.settings.is_open(), "Settings opens")
	_check(not shell.menu.accepting_input, "the menu waits under it")
	var before := GameSettings.music_volume
	shell.settings.handle_key(KEY_DOWN)  # Master volume first, then Music
	shell.settings.handle_key(KEY_LEFT)
	shell.settings.handle_key(KEY_LEFT)
	_check(GameSettings.music_volume < before, "← turns the music down")
	var bus := AudioServer.get_bus_index(GameSettings.MUSIC_BUS)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(bus), GameSettings.volume_to_db(GameSettings.music_volume)), "the Music bus follows")
	shell.settings.handle_key(KEY_DOWN)
	shell.settings.handle_key(KEY_LEFT)
	_check(GameSettings.sfx_volume < 0.8, "the SFX slider works")
	shell.settings._set_focus(shell.settings._rows.find(shell.settings.brightness))
	shell.settings.handle_key(KEY_RIGHT)
	_check(GameSettings.brightness > 1.0, "→ raises brightness")
	_check(shell.brightness._rect.visible, "the brightness layer is on")
	var saved_music := GameSettings.music_volume
	shell.settings.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.settings.is_open() and shell.menu.accepting_input, "Esc closes Settings back to the menu")
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	_check(is_equal_approx(GameSettings.music_volume, saved_music), "settings were saved")
	GameSettings.reset_to_defaults()
	GameSettings.save_settings()
	_check(not shell.brightness._rect.visible, "100% brightness hides the layer")


func esc_on_the_map_pauses_and_resumes() -> void:
	await shell.start_new_run(3)
	await _frames(3)
	var ms := shell.game.map_screen
	ms.select(-2)
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(shell.pause_menu.is_open(), "Esc on the map opens the pause menu")
	_check(paused and not ms.can_process(), "the game is paused underneath")
	_check(shell.pause_menu.quit_label() == PauseMenu.SAVE_QUIT, "on the map, quitting saves")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.pause_menu.is_open() and not paused and ms.accepting_input, "Esc again resumes")
	_press(KEY_D)
	await _frames(2)
	_check(shell.game.deck_editor.is_open(), "D opens the deck")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.game.deck_editor.is_open() and not shell.pause_menu.is_open(), "Esc closes the deck first, without pausing")
	var reach := shell.game.expedition.reachable()
	ms.select(reach[0].id)
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.pause_menu.is_open(), "with a point selected, Esc only clears it")
	shell.menu_plaque.pressed.emit()
	await _frames(1)
	_check(shell.pause_menu.is_open(), "the Menu plaque opens it too")
	shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.settings.is_open() and not shell.pause_menu.visible, "Settings from the pause menu")
	shell.settings.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(shell.pause_menu.is_open() and shell.pause_menu.visible, "closing Settings goes back to the pause menu")


## Esc mid-climb pauses the climb (nothing moves, keys go to the menu).
## A picked option is cleared first. Quitting from here loses the climb and
## Load save picks up on the map before it.
func esc_mid_climb_pauses_and_quitting_keeps_the_stop_before() -> void:
	await shell.start_new_run(7)
	await _frames(3)
	var e := shell.game.expedition
	var grip := e.grip
	var score := e.score
	await _enter_first_climb()
	var enc = shell.game.encounter
	_check(enc != null, "the climb opened")
	if enc == null:
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while not enc.hud.window_open() and frames < 3000:
		await process_frame
		frames += 1
	_check(enc.hud.window_open(), "a choice came up")
	if not enc.hud.window_open():
		return
	for k in [KEY_Q, KEY_W, KEY_E, KEY_S]:
		if enc.hud.decision.selected_id() == "":
			enc.handle_key(k)
	if enc.hud.decision.selected_id() != "":
		_press(KEY_ESCAPE)
		await _frames(2)
		_check(not shell.pause_menu.is_open() and enc.hud.decision.selected_id() == "", "with an option picked, Esc only clears it")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(shell.pause_menu.is_open() and paused, "Esc mid-climb pauses")
	_check(shell.pause_menu.quit_label() == PauseMenu.QUIT, "mid-climb the button says Quit, not Save")
	_check(shell.pause_menu.note_text().contains("loses this climb"), "the note says the climb is lost: %s" % shell.pause_menu.note_text())
	var beat: int = enc.runner.next_beat_index
	_press(KEY_ENTER)  # Resume has focus
	await _frames(2)
	_check(not paused and enc.hud.window_open(), "Enter on Resume goes back to the same choice")
	_press(KEY_ESCAPE)
	await _frames(2)
	_press(KEY_F)
	await _frames(30)
	_check(not enc._skipping and enc.runner.next_beat_index == beat, "keys don't reach the climb while paused")
	_press(KEY_UP)  # the quit button is last
	_press(KEY_ENTER)
	await _frames(3)
	_check(shell.game == null and shell.menu_layer.visible and not paused, "Quit goes to the main menu")
	shell.menu.handle_key(KEY_ENTER)  # Load save has focus
	await _frames(2)
	shell.runs_screen.handle_key(KEY_ENTER)  # the newest run has focus
	await _frames(3)
	_check(shell.game != null, "Load save starts the run")
	if shell.game == null:
		return
	var l := shell.game.expedition
	_check(l.current_id == -1 and l.grip == grip and l.score == score, "back at base camp, before the climb")


## On the rewards, Esc clears a picked card first; with nothing picked it
## pauses, and the note says the climb would be lost.
func esc_on_the_rewards_clears_a_pick_first_then_pauses() -> void:
	await shell.start_new_run(7)
	await _frames(3)
	await _enter_first_climb()
	var rs := shell.game.reward_screen
	var frames := 0
	while not rs.is_open() and frames < MAX_FRAMES:
		await process_frame
		frames += 1
		var enc = shell.game.encounter
		if enc == null:
			continue
		enc.presenter.playback_speed = 20.0
		if enc.hud.window_open():
			var runner: EncounterRunner = enc.runner
			if runner.window.kind == DecisionWindow.Kind.HAZARD and not runner.window.acted:
				enc.handle_key(KEY_S)
				enc.handle_key(KEY_S)
			else:
				enc.handle_key(KEY_ENTER)
		elif enc.is_section_over():
			enc.handle_key(KEY_ENTER)
	_check(rs.is_open(), "the rewards opened")
	if not rs.is_open():
		return
	_press(KEY_1)
	await _frames(1)
	_check(rs._selected == 0, "1 picks the first card")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(rs._selected == -1 and not shell.pause_menu.is_open(), "Esc clears the pick, without pausing")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(shell.pause_menu.is_open() and paused, "Esc again pauses")
	_check(shell.pause_menu.note_text().contains("loses this climb"), "the note says the climb is lost")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not paused and rs.is_open(), "Esc resumes on the rewards")


## Every point in reach, from every point on a few mountains, stays clear
## of the Menu plaque in the corner (needs a window: xvfb-run --resolution).
func the_menu_plaque_never_hides_a_route_point() -> void:
	if DisplayServer.get_name() == "headless":
		print("  SKIP  menu::the_menu_plaque_never_hides_a_route_point (needs a window: run under xvfb-run with --resolution)")
		return
	await shell.start_new_run(1)
	await _frames(3)
	var ms := shell.game.map_screen
	var hidden: PackedStringArray = []
	var checked := 0
	for seed in [1, 2, 3, 7, 11, 19]:
		shell.game.new_expedition(seed)
		await _frames(2)
		var e := shell.game.expedition
		for n in [null] + e.map.nodes:
			e.current_id = -1 if n == null else n.id
			ms.refresh(false)
			ms.view.focus_on_current(false)
			await _frames(2)
			var plaque := shell.menu_plaque.get_global_rect().grow(6)
			for r in e.reachable():
				checked += 1
				if plaque.has_point(ms.view.screen_pos(r.id)):
					hidden.append("s%d to %d" % [seed, r.id])
	_check(checked > 100, "checked enough points (%d)" % checked)
	_check(hidden.is_empty(), "points under the Menu plaque: %s" % ", ".join(hidden))


## Progress on the main menu: ↓ to it, Enter opens it, Esc goes back.
func progress_opens_from_the_menu_and_esc_goes_back() -> void:
	shell.menu.handle_key(KEY_DOWN)  # Load save is greyed out: How to play
	shell.menu.handle_key(KEY_DOWN)
	_check(shell.menu.progress_button.focused, "↓ ↓ reaches Progress")
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.progress.is_open() and not shell.menu.accepting_input, "Enter opens Progress over the menu")
	_check(shell.progress.rows.size() == Unlocks.MILESTONES.size(), "every milestone is listed")
	_check(shell.progress.reached_count() == 0, "nothing reached on a fresh profile")
	await _frames(100)
	shell.progress.handle_key(KEY_RIGHT)
	await _frames(2)
	_check(shell.progress.selected == 0 and shell.progress.note_text().contains("CLEAR ACT I"), "→ picks the first flag and its note: %s" % shell.progress.note_text())
	_check(shell.progress.note_text().contains("ALPINIST"), "the note names the kit it unlocks")
	shell.progress.handle_key(KEY_LEFT)
	_check(shell.progress.selected == 15 and shell.progress.note_text().contains("HEAVY PACKS") and shell.progress.note_text().contains("LOCKED"), "← wraps round to the last grade star: %s" % shell.progress.note_text())
	_check(shell.progress._hit(shell.progress._item_pos(3)) == 3, "pointing at a flag finds it")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.progress.is_open() and shell.menu.accepting_input, "Esc goes back to the menu")
	_check(shell.game == null, "no run started")


## Once a grade and a kit are open, Start run shows the setup: pick Grade 1
## and the Alpinist kit, Enter starts that run, and the save keeps both.
func with_unlocks_start_run_offers_grade_and_kit() -> void:
	# Without choices, Start run starts at once (the first test covers it).
	shell.profile.unlocked.append("clear_act_1")
	shell.profile.highest_grade = 1
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.run_setup.is_open() and shell.game == null, "Start run opens the run setup")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.run_setup.is_open() and shell.game == null and shell.menu.accepting_input, "Esc goes back without a run")
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var rs := shell.run_setup
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 1, "→ on the grade row picks Grade 1")
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 1, "no grade above the highest open")
	rs.handle_key(KEY_DOWN)
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_kit() == &"alpinist", "→ on the kit row picks the Alpinist")
	await _frames(40)
	_check(rs._cards.size() == Unlocks.kit_preset(&"alpinist").build.size(), "the Alpinist's passive row is dealt out as cards")
	_check(rs._deck_text.text.contains("Calculated Risk"), "its climbing deck is listed")
	_check(rs._grade_rules.text.contains("Points targets"), "the grade's rule is shown: %s" % rs._grade_rules.text)
	rs.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Enter starts the run")
	if shell.game == null:
		return
	var e := shell.game.expedition
	_check(e.grade == 1 and e.kit == &"alpinist", "the run has the grade and kit")
	_check(e.deck.build.any(func(c: CardDefinition) -> bool: return c.id == &"approach_shoes"), "the Alpinist's deck")
	_check(shell.profile.last_grade == 1 and shell.profile.last_kit == "alpinist", "the picks are remembered")
	var data := RunSave.load_run(shell.config)
	_check(not data.is_empty() and data.expedition.grade == 1 and data.expedition.kit == &"alpinist", "the save keeps them")
	var locked := Unlocks.locked_cards(shell.profile)
	_check(not shell.game.card_pool.cards.any(func(c: CardDefinition) -> bool: return locked.has(c.id)), "rewards offer only unlocked cards")


## A fall is recorded in the profile, and the end screen lists what the
## run unlocked (the third finished run opens Guide Rope).
func a_finished_run_is_recorded_and_the_end_screen_lists_unlocks() -> void:
	shell.profile.runs_finished = 2
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	if shell.game == null:
		_check(false, "the run starts")
		return
	var e := shell.game.expedition
	e.fingertips_used = true  # Fingertips spent: this fall ends it
	e.grip = 1
	e.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	_check(shell.end_screen.is_open() and not shell.end_screen.won, "the fall ends the run")
	_check(shell.profile.runs_finished == 3 and shell.profile.falls == 1, "the profile counted it")
	_check(shell.profile.has_unlocked(&"finish_3_runs"), "three runs finished")
	_check(shell.end_screen.unlock_lines.size() == 1 and shell.end_screen.unlock_lines[0].contains("Guide Rope"), "the end screen says what opened: %s" % str(shell.end_screen.unlock_lines))
	var turned: Array = shell.end_screen.reveal.items[0][1].map(func(c: CardDefinition) -> StringName: return c.id) if shell.end_screen.reveal.items.size() == 1 else []
	_check(turned == [&"guide_rope", &"patient_line"], "the unlock turns over as its cards (Guide Rope, and Patient Line with it): %s" % str(turned))
	_check(shell.end_screen.reveal.visible, "the unlock strip shows")
	shell.end_screen.handle_key(KEY_S)
	_check(not shell.end_screen.reveal.visible, "the stats take its room")
	PlayerProfile.reset_cache()
	_check(PlayerProfile.current().runs_finished == 3, "it's on disk")


## Stage 7: after a fall the end screen fills the chalk line with the run's
## score and offers Climb again beside Done. Nothing starts by itself; N
## (or ← then Enter, as a controller would) starts the next run with no
## stop on the main menu, or opens the run setup once there's a choice,
## where Esc goes back to the menu.
func climb_again_goes_straight_to_the_next_run() -> void:
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	if shell.game == null:
		_check(false, "the run starts")
		return
	var e := shell.game.expedition
	e.fingertips_used = true
	e.grip = 1
	e.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	var es := shell.end_screen
	_check(es.is_open(), "the fall ends the run")
	_check(shell.profile.lifetime_score == e.score, "the fall's score went on the chalk line (%d, %d)" % [shell.profile.lifetime_score, e.score])
	_check(es.chalk_before == 0 and es.chalk_after == e.score, "the end screen fills the line from 0 to the run's score")
	_check(es.again_button.visible and es.again_button.text == "CLIMB AGAIN", "Climb again sits beside Done")
	_check(es.focus() == 2, "Done has focus to start with")
	await _frames(90)
	_check(es.is_open() and shell.game != null and shell.game.expedition == e, "nothing starts by itself")
	es.handle_key(KEY_N)
	await _frames(3)
	_check(not es.is_open(), "N leaves the end screen")
	_check(shell.game != null and shell.game.expedition != e, "and a new run starts")
	_check(not shell.run_setup.is_open(), "with no choices there's no setup to pass")
	_check(not shell.menu_layer.visible, "the main menu isn't in the way")
	_check(RunSave.exists(), "the new run is saved")
	if shell.game == null:
		return
	# With a grade open, Climb again opens the run setup.
	shell.profile.highest_grade = 1
	var e2 := shell.game.expedition
	e2.fingertips_used = true
	e2.grip = 1
	e2.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	_check(es.chalk_before == e.score, "the line carries on from the last run's total")
	es.handle_key(KEY_LEFT)
	_check(es.focus() == 1, "← moves to Climb again")
	es.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.run_setup.is_open(), "with a choice, Climb again opens the run setup")
	_check(shell.game == null, "the finished run is put away")
	shell.run_setup.handle_key(KEY_ESCAPE)
	await _frames(3)
	_check(not shell.run_setup.is_open() and shell.menu_layer.visible and shell.menu.accepting_input, "Esc there goes back to the main menu")


## Stage 9: the Daily Climb, from its plaque on the main menu. Shut on a
## new profile; after a run, Enter on it shows today's twists, and Enter
## again climbs today's mountain (nothing starts by itself). A fall records
## the day's best and the end screen says so; Climb again climbs today's
## mountain again.
func the_daily_climb_starts_from_the_menu_and_keeps_the_best() -> void:
	var menu := shell.menu
	_check(menu.daily_button.disabled, "Daily Climb is shut on a new profile")
	_check(menu.daily_button.subtitle == DailyScreen.LOCKED_LINE, "and says what opens it")
	shell.profile.runs_finished = 1
	shell.refresh_menu()
	_check(not menu.daily_button.disabled, "after a run it's open")
	_check(menu.daily_button.subtitle.contains(DailyClimb.twist_names(DailyClimb.today())), "and names today's twists: %s" % menu.daily_button.subtitle)
	menu._set_focus(menu.buttons.find(menu.daily_button))
	menu.handle_key(KEY_ENTER)
	await _frames(3)
	var ds := shell.daily_screen
	_check(ds.is_open() and shell.game == null, "Enter opens the Daily Climb, no run yet")
	_check(ds.date() == DailyClimb.today() and ds.focus_index() == 0, "on today's climb")
	await _frames(60)
	_check(ds.is_open() and shell.game == null, "nothing starts by itself")
	ds.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not ds.is_open() and menu.accepting_input, "Esc goes back to the menu")
	menu.handle_key(KEY_ENTER)
	await _frames(2)
	ds.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Enter climbs today's mountain")
	if shell.game == null:
		return
	var e := shell.game.expedition
	var today := DailyClimb.today()
	_check(e.special == SpecialRuns.DAILY and e.daily_date == today, "it's today's Daily Climb")
	_check(e.seed == DailyClimb.seed_for(today), "on today's mountain")
	_check(e.kit == DailyClimb.kit_for(today) and e.grade == 0, "with today's kit at Grade 0")
	var data := RunSave.load_run(shell.config)
	_check(not data.is_empty() and data.expedition.special == SpecialRuns.DAILY, "the save knows it's the Daily Climb")
	e.fingertips_used = true
	e.grip = 1
	e.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	var es := shell.end_screen
	_check(es.is_open(), "the fall ends it")
	_check(shell.profile.best_daily(today) == e.score, "today's best is kept (%d, %d)" % [shell.profile.best_daily(today), e.score])
	_check(shell.profile.daily_played == 1, "one Daily Climb played")
	_check(es.special_note.begins_with("Today's Daily Climb") and es.special_note.contains("first score"), "the end screen says it was today's Daily Climb: %s" % es.special_note)
	_check(es.again_button.subtitle.contains("today's climb"), "Climb again climbs it again")
	es.handle_key(KEY_N)
	await _frames(3)
	_check(shell.game != null and shell.game.expedition != e, "N starts it again")
	if shell.game == null:
		return
	var e2 := shell.game.expedition
	_check(e2.special == SpecialRuns.DAILY and e2.seed == e.seed, "on the same mountain")
	e2.fingertips_used = true
	e2.grip = 1
	e2.stamina = 1
	e2.score = maxi(e.score - 1, 0)
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	_check(shell.profile.daily_played == 2, "two played")
	_check(shell.profile.best_daily(today) >= e.score, "the best stands or rises")
	_check(es.special_note.contains("Daily Climb"), "the end screen says so again: %s" % es.special_note)
	es.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.menu_layer.visible and shell.menu.daily_button.subtitle.contains("best"), "the plaque shows today's best: %s" % shell.menu.daily_button.subtitle)


## Stage 9: the challenge routes open with the first summit; the first one
## starts from the Daily Climb screen with its own kit and mountain; the
## locked ones won't start.
func a_challenge_route_opens_after_a_summit_and_starts() -> void:
	shell.profile.runs_finished = 1
	shell.refresh_menu()
	shell.open_daily()
	await _frames(3)
	var ds := shell.daily_screen
	ds.handle_key(KEY_DOWN)
	_check(ds.focused_route().get("id", &"") == ChallengeRoutes.ROUTES[0].id, "↓ picks the first route")
	_check(ds.route_button.disabled, "it's shut before a summit")
	ds.handle_key(KEY_ENTER)
	await _frames(3)
	_check(ds.is_open() and shell.game == null, "a shut route doesn't start")
	ds.handle_key(KEY_ESCAPE)
	await _frames(2)
	shell.profile.summits = 1
	shell.open_daily()
	await _frames(3)
	ds.handle_key(KEY_DOWN)
	ds.handle_key(KEY_DOWN)
	_check(ds.route_button.disabled, "the second route waits for the first")
	ds.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game == null, "and won't start")
	ds.handle_key(KEY_UP)
	_check(not ds.route_button.disabled, "the first is open after a summit")
	ds.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null and not ds.is_open(), "Enter climbs it")
	if shell.game == null:
		return
	var e := shell.game.expedition
	var r: Dictionary = ChallengeRoutes.ROUTES[0]
	_check(e.special == StringName(r.id), "it's the route")
	_check(e.seed == int(r.seed) and e.kit == StringName(r.kit), "on its mountain with its kit")
	_check(RunSave.describe(e).begins_with("Challenge"), "Load save would say so: %s" % RunSave.describe(e))
	# Every slot full: the run slots open to pick one to replace.
	RunSave.save(e, shell.stats)
	shell.back_to_menu()
	await _frames(2)
	for slot in range(1, SaveProfiles.RUN_SLOTS + 1):
		SaveProfiles.active_slot = slot
		RunSave.save(e, RunStats.begin(e))
	shell.refresh_menu()
	shell.open_daily()
	await _frames(3)
	ds.handle_key(KEY_DOWN)
	ds.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.runs_screen.is_open() and shell.runs_screen.replacing, "with every slot full it asks which run to replace")
	shell.runs_screen.handle_key(KEY_ESCAPE)
	await _frames(3)
	_check(shell.game == null and shell.menu.accepting_input, "Esc there keeps every run and starts nothing")


## Stage 7: Mags's guidebook opens from Progress (G) and from the pause
## menu, and closes back to where it came from.
func the_guidebook_opens_from_progress_and_the_pause_menu() -> void:
	shell.profile.goals_done.append("technical")
	shell.open_progress()
	await _frames(2)
	shell.progress.handle_key(KEY_G)
	await _frames(1)
	var gp := shell.progress.guide_panel
	_check(gp.is_open(), "G opens the guidebook")
	_check(gp.done_count() == 1, "one goal ticked")
	_check(gp.row_text(1).begins_with("[x]") and gp.row_text(1).contains("Dez"), "the ticked goal shows its writer's line: %s" % gp.row_text(1))
	_check(gp.row_text(0).begins_with("[ ]"), "the rest say what to do")
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(1)
	_check(not gp.is_open() and shell.progress.is_open(), "Esc closes it back to Progress")
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(2)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	if shell.game == null:
		_check(false, "the run starts")
		return
	shell.open_pause()
	await _frames(1)
	_check(shell.pause_menu.buttons[3].text == "MAGS'S GUIDEBOOK", "the guidebook is in the pause menu")
	for i in 3:
		shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_ENTER)
	await _frames(1)
	_check(shell.guidebook.is_open() and not shell.pause_menu.visible, "it opens over the paused run")
	_check(shell.guidebook.expedition == shell.game.expedition, "with this run's counts")
	_check(shell.guidebook.row_text(3).contains("0 of 10 this run"), "a counted goal says how this run stands: %s" % shell.guidebook.row_text(3))
	shell.guidebook.handle_key(KEY_ESCAPE)
	await _frames(1)
	_check(not shell.guidebook.is_open() and shell.pause_menu.is_open() and shell.pause_menu.visible, "Esc goes back to the pause menu")
	shell.pause_menu.handle_key(KEY_ESCAPE)
	await _frames(1)
	_check(not get_root().get_tree().paused, "and on to the run")


## Kits and ladders (Stage 8): each kit has its own grades in the run
## setup. Switching to a kit with fewer grades open brings the grade down,
## the grade row stops at that kit's top, and the run starts with the pick.
func each_kit_picks_its_own_grade_in_run_setup() -> void:
	var p := shell.profile
	p.unlocked.append("clear_act_1")
	p.unlocked.append("climb_25_sections")
	p.kit_grades = {"starter": 3, "alpinist": 1, "big_wall": 0}
	p.kit_summits = {"starter": [0, 1, 2], "alpinist": [0]}
	p.last_kit = "starter"
	p.last_grade = 3
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var rs := shell.run_setup
	_check(rs.is_open(), "Start run opens the run setup")
	_check(rs.chosen_kit() == &"starter" and rs.chosen_grade() == 3, "it opens on the last picks: the starter at Grade 3")
	_check(rs.ladder_text().contains("Grade II") and rs.ladder_text().contains("Grade III open"), "the starter's ladder is shown: %s" % rs.ladder_text())
	rs.handle_key(KEY_UP)  # the kit row
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_kit() == &"alpinist", "→ picks the Alpinist")
	_check(rs.chosen_grade() == 1, "the grade comes down to the Alpinist's top, Grade 1")
	_check(rs._grade_rules.text.contains("Alpinist ladder"), "the rules name the Alpinist's ladder: %s" % rs._grade_rules.text)
	rs.handle_key(KEY_UP)  # the grade row
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 1, "no grade above the Alpinist's top")
	rs.handle_key(KEY_LEFT)
	_check(rs.chosen_grade() == 0, "← goes down to the standard grade")
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 1, "→ back up to Grade 1")
	rs.handle_key(KEY_DOWN)  # the kit row
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_kit() == &"big_wall" and rs.chosen_grade() == 0, "the Big Wall has only the standard grade")
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 0, "and its grade row stops there")
	rs.handle_key(KEY_DOWN)
	rs.handle_key(KEY_LEFT)
	_check(rs.chosen_kit() == &"alpinist" and rs.chosen_grade() == 0, "back to the Alpinist, still on the standard grade")
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_RIGHT)
	_check(rs.chosen_grade() == 1, "the Alpinist's Grade 1 again")
	rs.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Enter starts the run")
	if shell.game == null:
		return
	var e := shell.game.expedition
	_check(e.grade == 1 and e.kit == &"alpinist", "the run is the Alpinist at Grade 1")
	_check(p.last_grade == 1 and p.last_kit == "alpinist", "the picks are remembered")


## Progress shows the kit ladders as a small grid; L opens the full one,
## with the card marks counted, and Esc closes it back to Progress.
func kit_ladders_open_from_progress() -> void:
	var p := shell.profile
	p.unlocked.append("clear_act_1")
	p.kit_grades = {"starter": 2, "alpinist": 1}
	p.kit_summits = {"starter": [0, 1], "alpinist": [0]}
	p.card_grades = {"brace": 1, "dyno": 0}
	shell.open_progress()
	await _frames(2)
	_check(shell.progress.chips[3][1] == "3 of %d" % LadderPanel.cell_count(), "the fourth total counts the ladder ticks: %s" % str(shell.progress.chips[3]))
	shell.progress.handle_key(KEY_L)
	await _frames(1)
	var lp := shell.progress.ladder_panel
	_check(lp.is_open(), "L opens the kit ladders")
	_check(LadderPanel.cell_state(p, &"starter", 1) == "tick" and LadderPanel.cell_state(p, &"starter", 2) == "next", "the starter has Grade 1 ticked and Grade 2 next")
	_check(LadderPanel.cell_state(p, &"big_wall", 0) == "kit_locked", "the Big Wall's row is locked")
	_check(LadderPanel.cards_text(p).begins_with("Cards summited with: 2 of "), LadderPanel.cards_text(p))
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(1)
	_check(not lp.is_open() and shell.progress.is_open(), "Esc closes it back to Progress")
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.progress.is_open() and shell.menu.accepting_input, "and Esc again to the menu")


# ---- Helpers ---------------------------------------------------------------------------

## Rename beside a run names it; Edit beside a profile names it and picks
## its colour and picture; both show on the menus and survive a restart.
func rename_a_run_and_edit_a_profile() -> void:
	SaveProfiles.active_slot = 1
	await shell.start_new_run(11)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	shell.open_runs()
	await _frames(2)
	var rs := shell.runs_screen
	_check(not rs.edit_buttons[0].disabled and rs.edit_buttons[1].disabled, "a saved run can be renamed, an empty slot can't")
	rs.handle_key(KEY_E)
	await _frames(2)
	var ep := shell.edit_panel
	_check(ep.is_open() and ep.mode == ProfileEditPanel.Mode.RUN, "E opens Rename run")
	_check(not rs.accepting_input, "the list waits")
	_check(ep.name_field.placeholder_text == "Run 1", "an empty name means Run 1")
	ep.name_field.text = "  Sunday   attempt  "
	ep.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not ep.is_open() and rs.accepting_input, "Esc cancels")
	_check(rs.rows[0].title == "RUN 1", "the name didn't change")
	rs.handle_key(KEY_E)
	await _frames(2)
	ep.name_field.text = "  Sunday   attempt  "
	ep.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not ep.is_open(), "Enter saves")
	_check(rs.rows[0].title == "SUNDAY ATTEMPT", "the run shows its new name: %s" % rs.rows[0].title)
	_check(String(rs.rows[0].line).begins_with("Run 1 · "), "and still says which slot: %s" % rs.rows[0].line)
	var data := RunSave.load_run(shell.config, null, 1)
	_check(not data.is_empty() and data.expedition.run_name == "Sunday attempt", "the name is in the save")
	rs.handle_key(KEY_ESCAPE)
	await _frames(2)
	# Loading and saving the run again keeps the name.
	await shell.load_saved_run(1)
	await _frames(3)
	shell.save_and_quit_to_menu()
	await _frames(2)
	_check(RunSave.load_run(shell.config, null, 1).expedition.run_name == "Sunday attempt", "playing on keeps the name")
	# Edit Profile 2 before it's played: name, colour, picture.
	shell.open_profiles()
	await _frames(2)
	var ps := shell.profiles_screen
	_check(not ps.edit_buttons[1].disabled, "an empty profile can be edited")
	ps.handle_key(KEY_DOWN)
	ps.handle_key(KEY_RIGHT)
	_check(ps.focused_col() == 1, "→ goes to Edit")
	ps.handle_key(KEY_ENTER)
	await _frames(2)
	_check(ep.is_open() and ep.mode == ProfileEditPanel.Mode.PROFILE, "Edit opens Edit profile")
	_check(ep.color_index == ProfileLook.default_color(2) and ep.avatar_index == ProfileLook.default_avatar(2), "it starts on Profile 2's own colour and picture")
	ep.name_field.text = "Second Climber"
	ep.handle_key(KEY_DOWN)
	_check(ep.focused_row() == ProfileEditPanel.ROW_COLOR, "↓ goes to the colours")
	var c0 := ep.color_index
	ep.handle_key(KEY_RIGHT)
	_check(ep.color_index == (c0 + 1) % ProfileLook.COLORS.size(), "→ picks the next colour")
	ep.handle_key(KEY_DOWN)
	var a0 := ep.avatar_index
	ep.handle_key(KEY_LEFT)
	_check(ep.avatar_index == posmod(a0 - 1, ProfileLook.AVATARS.size()), "← picks the picture before")
	_check(ProfileLook.AVATARS.size() == 18, "there are 18 pictures (6 open on the chalk line)")
	var picked_color := ep.color_index
	var picked_avatar := ep.avatar_index
	ep.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not ep.is_open() and ps.accepting_input, "Enter saves and goes back to the list")
	_check(String(ps.rows[1].title).begins_with("SECOND CLIMBER"), "Profile 2 shows its name: %s" % ps.rows[1].title)
	_check(int(ps.rows[1].color) == picked_color and int(ps.rows[1].avatar) == picked_avatar, "and its colour and picture")
	_check(SaveProfiles.active == 1, "editing doesn't switch profile")
	_check(ps.focused_col() == 1, "focus stays on Edit")
	ps.handle_key(KEY_LEFT)
	ps.handle_key(KEY_ENTER)  # play Profile 2
	await _frames(2)
	_check(shell.menu.profile_button.subtitle.begins_with("Second Climber"), "the menu says Second Climber: %s" % shell.menu.profile_button.subtitle)
	# After a restart everything is still there.
	await _stop()
	SaveProfiles.reset()
	await _start()
	_check(SaveProfiles.active == 2 and shell.profile.display_name == "Second Climber", "after a restart Second Climber is played")
	_check(shell.profile.color_in_slot(2) == picked_color and shell.profile.avatar_in_slot(2) == picked_avatar, "with its colour and picture")


## Mags's first-time tips (polish item 17): her note shows at the first
## hazard and the first slip, once per profile, and never comes back.
func mags_tips_show_once_per_profile() -> void:
	var tips: MagsTipToast = shell.mags_tips
	_check(tips != null, "the shell has Mags's tips")
	if tips == null:
		return
	tips.settle = 0.05
	# Past the guided first climb, where the tutorial's own tips speak.
	TutorialProgress.core_done = true
	TutorialProgress.save_progress()
	shell.menu.handle_key(KEY_ENTER)
	await _play_until(func() -> bool: return _map_idle())
	await _enter_first_climb()
	var enc = shell.game.encounter
	_check(enc != null, "the climb opened")
	if enc == null:
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and shell.game.encounter != null:
		await process_frame
		frames += 1
		if enc.hud.window_open():
			if enc.runner.window != null and enc.runner.window.kind == DecisionWindow.Kind.HAZARD:
				break
			enc.handle_key(KEY_ENTER)
	_check(enc.hud.window_open(), "reached a hazard")
	await _until_frames(func() -> bool: return tips.moment == &"hazard", 120)
	_check(tips.moment == &"hazard" and tips.visible, "Mags's tip shows at the first hazard")
	_check(tips._text.text == MagsTips.caption(&"hazard"), "her line, in her words")
	_check(MagsTips.has_seen(&"hazard"), "kept as seen for this profile")
	_check(not paused, "the tip doesn't pause the game")
	tips.close()
	# Climb on into the hazard: it hits, a slip, and her slip tip.
	if enc.runner.window != null and enc.runner.window.kind == DecisionWindow.Kind.HAZARD and enc.runner.safer_route_blocked() == false:
		enc.handle_key(KEY_ENTER)
		enc.handle_key(KEY_ENTER)
	frames = 0
	while frames < 3000 and tips.moment != &"slip" and shell.game.encounter != null:
		await process_frame
		frames += 1
		if enc.hud.window_open() and not tips.is_showing():
			enc.handle_key(KEY_ENTER)
	_check(tips.moment == &"slip", "the first slip gets her slip tip")
	_check(MagsTips.has_seen(&"slip"), "the slip tip is kept too")
	tips.close()
	_check(tips.current_moment() != &"hazard" and tips.current_moment() != &"slip", "a tip never comes back on the same profile")
	SaveProfiles.switch_to(2)
	_check(not MagsTips.has_seen(&"hazard"), "another profile hears them fresh")
	SaveProfiles.switch_to(1)
	_check(MagsTips.has_seen(&"hazard"), "and profile 1 still remembers")


func _until_frames(cond: Callable, n: int) -> void:
	var i := 0
	while not cond.call() and i < n:
		await process_frame
		i += 1


func _clear_legacy() -> void:
	var dir := ProjectSettings.globalize_path(SaveProfiles.legacy_dir)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))


func _start() -> void:
	shell = load(GAME_SCENE).instantiate()
	root.add_child(shell)
	await _frames(3)


func _stop() -> void:
	paused = false
	shell.queue_free()
	await _frames(3)


func _map_idle() -> bool:
	return shell.game != null and shell.game.encounter == null and not shell.game.reward_screen.is_open() and shell.game.map_screen.is_inside_tree() and shell.game.map_screen.accepting_input


func _enter_first_climb() -> void:
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			shell.game.map_screen.select(n.id)
			shell.game.map_screen.handle_key(KEY_ENTER)
			break
	var frames := 0
	while shell.game.encounter == null and frames < 600:
		await process_frame
		if _loading_busy():
			await _settle_loading()
		frames += 1


## Plays safe choices, Enter after the section and the first reward until
## [param done] is true.
func _play_until(done: Callable) -> void:
	var frames := 0
	while frames < MAX_FRAMES:
		await process_frame
		frames += 1
		if done.call():
			return
		if shell.game == null:
			continue
		if shell.game.reward_screen.is_open():
			_press(KEY_1)
			_press(KEY_ENTER)
			continue
		var enc = shell.game.encounter
		if enc == null:
			continue
		enc.presenter.playback_speed = 20.0
		if enc.hud.window_open():
			var runner: EncounterRunner = enc.runner
			if runner.window.kind == DecisionWindow.Kind.HAZARD and not runner.window.acted:
				enc.handle_key(KEY_S)
				enc.handle_key(KEY_S)
			else:
				enc.handle_key(KEY_ENTER)
		elif enc.is_section_over():
			enc.handle_key(KEY_ENTER)
	_check(false, "stuck")


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await _settle_loading()


## Waits while a loading screen is up (Start run, Load save, a climb, back
## to the map), up to 15 seconds.
func _settle_loading() -> void:
	var t := Time.get_ticks_msec()
	while _loading_busy() and Time.get_ticks_msec() - t < 15000:
		await process_frame


func _loading_busy() -> bool:
	if shell == null or not is_instance_valid(shell):
		return false
	return shell._starting or (shell.loading != null and shell.loading.is_busy())


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_scenario, message])


## The first Start run plays the opening (June's note and the watch) before
## the run; Enter turns the panels, and it's only shown once.
func the_opening_plays_on_the_first_start_run() -> void:
	StoryScene.auto_skip = false
	_check(not shell.profile.opening_seen, "a new profile hasn't seen it")
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.story.is_open() and shell.story.index == 0, "the opening shows")
	_check(shell.game == null, "the run waits for it")
	# The words write themselves in: the first Enter finishes the line.
	shell.story.handle_key(KEY_ENTER)
	_check(shell.story.index == 0 and shell.story._reveal >= 1.0, "the first Enter finishes the line")
	shell.story.handle_key(KEY_ENTER)
	_check(shell.story.index == 1, "the next one turns the panel")
	for i in LoreText.OPENING.size() - 2:
		shell.story.handle_key(KEY_ENTER)
		shell.story.handle_key(KEY_ENTER)
	_check(shell.story.index == LoreText.OPENING.size() - 1, "Enter turns the panels")
	shell.story.handle_key(KEY_LEFT)
	_check(shell.story.index == LoreText.OPENING.size() - 2, "← goes back one")
	for i in 4:
		shell.story.handle_key(KEY_ENTER)
	_check(not shell.story.is_open() or shell.story.current().has("line_id"), "the last Enter closes it")
	await _settle_loading()
	_check(shell.game != null, "then the run starts")
	_check(shell.game != null and TutorialProgress.is_guided(shell.game.expedition.seed), "a new profile's first run is the guided climb")
	_check(shell.profile.opening_seen, "it's marked as seen")
	# Then the morning at the inn: Mags, the watch, the tally.
	await _play_until(func() -> bool: return shell.story.is_open())
	_check(shell.story.is_open() and shell.story.current().has("line_id"), "the morning at the inn follows")
	_check(String(shell.story.panels[-1].get("kind", "")) == "tally", "it ends on the tally")
	_check(String(shell.story.current().get("line_id", "")) == "first", "Mags puts his name on the board")
	_check(not shell.game.map_screen.accepting_input, "the map waits")
	# Holding Enter skips it all.
	shell.story.hold_start(KEY_ENTER)
	await _play_until(func() -> bool: return not shell.story.is_open())
	_check(not shell.story.is_open(), "holding Enter skips the morning")
	await _play_until(func() -> bool: return not shell.game.map_screen.view.is_gliding())
	await _frames(2)
	_check(shell.game.map_screen.accepting_input, "after the glide the map takes input")
	_check(shell.profile.runs_started == 1 and shell.profile.morning_seen.has("first"), "the tally has his first mark")


## Every Start run opens on the morning at the inn; Esc skips it, the camera
## glides from the inn and a key skips the glide too. Off in Settings, none.
func the_morning_plays_before_every_run() -> void:
	shell.profile.opening_seen = true
	shell.profile.runs_started = 5
	shell.profile.morning_seen.append("first")
	StoryScene.auto_skip = false
	shell.menu.handle_key(KEY_ENTER)
	await _play_until(func() -> bool: return shell.story.is_open())
	_check(shell.story.current().has("line_id"), "Mags at the inn")
	_check(shell.story.panels.size() == 3, "after a few runs, the short morning")
	_check(String(shell.story.panels[1].get("kind", "")) == "film" and not bool(shell.story.panels[1].full), "with the short walk out of the inn")
	_check(shell.story.panels[1].get("mountain") is Mesh, "the film shows today's mountain")
	_check(int((shell.story.panels[-1].tally as Dictionary).runs) == 6, "six marks on the tally")
	# The tally turns by itself to the map.
	shell.story.next()
	shell.story.next()
	_check(shell.story.film() != null and shell.story.film().playing, "Jeff walks out of the inn")
	shell.story.handle_key(KEY_ENTER)
	_check(String(shell.story.current().get("kind", "")) == "tally" and shell.story.film() == null, "Enter skips the film; the tally on black is last")
	shell.story.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(shell.game.map_screen.view.is_gliding(), "the camera glides from the inn")
	_check(not shell.game.map_screen.accepting_input, "the map waits for it")
	_check(shell.game.map_screen.view.is_walking_out(), "Jeff walks from the inn's door to base camp")
	shell.game.map_screen.view.skip_glide()
	await _frames(2)
	_check(shell.game.map_screen.accepting_input, "a key skips the glide")
	_check(not shell.game.map_screen.view.is_walking_out(), "and puts Jeff at base camp")
	shell.back_to_menu()
	await _frames(3)
	GameSettings.run_opening = RunOpening.Mode.OFF
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _frames(5)
	_check(shell.game != null and not shell.story.is_open(), "off: straight to the map")
	_check(shell.profile.runs_started == 7, "still a mark on the tally")
	GameSettings.run_opening = RunOpening.Mode.AUTO


## A fall shows Jeff waking at the Sent-Down Inn, then the end screen.
func a_fall_is_sent_down_before_the_end_screen() -> void:
	shell.profile.opening_seen = true
	GameSettings.run_opening = RunOpening.Mode.OFF
	StoryScene.auto_skip = false
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	GameSettings.run_opening = RunOpening.Mode.AUTO
	if shell.game == null:
		_check(false, "the run starts")
		return
	var e := shell.game.expedition
	e.fingertips_used = true  # Fingertips spent: this fall ends it
	e.grip = 1
	e.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.story.is_open() or shell.end_screen.is_open())
	_check(shell.story.is_open(), "the sent-down scene shows")
	_check(String(shell.story.current().get("text", "")).contains("Sent-Down Inn"), "Jeff wakes at the inn")
	_check(not shell.end_screen.is_open(), "the end screen waits")
	shell.story.handle_key(KEY_ESCAPE)
	await _frames(3)
	_check(shell.end_screen.is_open() and shell.end_screen.title == LoreText.FALL_TITLE, "then SENT DOWN")
	_check(shell.end_screen.lore_line.begins_with("Mags"), "with a line from Mags")


## Progress → R opens June's pages; a read page opens as a story page,
## a blank one doesn't.
func junes_pages_open_from_progress() -> void:
	shell.profile.pages_read.assign([0])
	shell.open_progress()
	await _frames(3)
	shell.progress.handle_key(KEY_R)
	await _frames(2)
	_check(shell.register_book.is_open(), "R opens June's pages")
	_check(shell.register_book.selected == 0 and shell.register_book.pages_read() == 1, "the first page is read")
	StoryScene.auto_skip = false
	shell.register_book.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.story.is_open() and String(shell.story.current().get("kind", "")) == "page", "Enter reads the page")
	shell.story.skip()
	await _frames(2)
	shell.register_book.handle_key(KEY_DOWN)
	shell.register_book.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not shell.story.is_open(), "a blank page doesn't open")
	shell.register_book.handle_key(KEY_ESCAPE)
	_check(not shell.register_book.is_open(), "Esc closes it")


## Past runs (v0.3): a finished run goes in the profile's log, and Progress
## → Past runs (H) lists every one, newest first, with the chosen run's
## height, biggest move, cards and ending; ↓ chooses the next; Esc goes back.
func past_runs_open_from_progress_and_list_every_finished_run() -> void:
	shell.menu.handle_key(KEY_ENTER)
	await _frames(3)
	if shell.game == null:
		_check(false, "the run starts")
		return
	var e := shell.game.expedition
	e.fingertips_used = true
	e.grip = 1
	e.stamina = 1
	await _enter_first_climb()
	await _play_until(func() -> bool: return shell.end_screen.is_open())
	var runs := RunHistory.entries()
	_check(runs.size() == 1, "the fall went in the log: %d" % runs.size())
	if runs.size() == 1:
		_check(String(runs[0].result) == "fall" and String(runs[0].ending) != "", "as a fall, saying how: %s" % String(runs[0].ending))
		_check(not (runs[0].deck as Array).is_empty(), "with the cards it climbed with")
	shell.back_to_menu()
	await _frames(3)
	# A v0.3 run as well, played headless, with a pitch that played Reach 5 times.
	var sim := PitchExpeditionSim.play(load("res://resources/expedition/expedition_config.tres"), 12, PitchExpeditionSim.Pick.SMART)
	var stats := RunStats.begin(sim.e)
	var res := PitchResult.new()
	res.topped = true
	res.metres = 140.0
	res.height = 100.0
	res.cards_played = 6
	res.plays = {"reach": 5, "flash": 1}
	stats.record_pitch(sim.e.map.node(sim.e.visited[0]), res)
	RunHistory.record(sim.e, stats, shell.profile)
	shell.profile.runs_finished = 2
	shell.open_progress()
	await _frames(2)
	_check(shell.progress.history_button.subtitle.contains("2 runs"), "the plaque counts the log: %s" % shell.progress.history_button.subtitle)
	shell.progress.handle_key(KEY_H)
	await _frames(2)
	var hp := shell.progress.history_panel
	_check(hp.is_open(), "H opens Past runs")
	_check(hp.runs.size() == 2 and hp.rows.size() == 2, "both runs are listed")
	_check(hp.selected == 0, "the newest is chosen")
	var page := " | ".join(hp.page_lines())
	_check(page.begins_with("Run 2"), "numbered by the profile's runs: %s" % page)
	_check(page.contains("Height:") and page.contains("Biggest move:") and page.contains("Reach ×5"), "its height, biggest move and cards: %s" % page)
	shell.progress.handle_key(KEY_DOWN)
	await _frames(1)
	_check(hp.selected == 1 and " ".join(hp.page_lines()).contains("Sent down"), "↓ chooses the fall: %s" % " ".join(hp.page_lines()))
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not hp.is_open() and shell.progress.is_open(), "Esc goes back to Progress")
	shell.progress.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(shell.menu.accepting_input, "and Esc again to the menu")
