extends Node
## Saves screenshots of profiles and saved runs: the main menu's Profile
## plaque, the Profiles screen with pictures and colours, Edit profile,
## its delete question, Saved runs (with an empty slot, then full when
## Start run asks which to replace), Rename run and deleting a run. Uses a capture folder, so the player's own profiles are never
## touched. Needs a display; on a server use xvfb-run with
## --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-profiles=/tmp/profiles

var out_dir: String = "/tmp/profiles"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _save_run(slot: int, seed: int, stops: int) -> void:
	SaveProfiles.active_slot = slot
	var e := ExpeditionState.create(shell.config, seed)
	for i in stops:
		var next := e.reachable()
		if next.is_empty():
			break
		e.enter(next[0].id)
	e.score = 900 * stops + seed * 7
	RunSave.save(e, null)


func _run() -> void:
	SaveProfiles.root = "user://capture_profiles_profiles"
	SaveProfiles.legacy_dir = "user://capture_profiles_legacy/"
	SaveProfiles.wipe_all()
	StoryScene.auto_skip = true
	# Profile 1 part way: grades, unlocks and two saved runs.
	var p := PlayerProfile.current()
	p.highest_grade = 3
	p.summits = 4
	p.runs_finished = 9
	p.opening_seen = true
	p.unlocked.assign(["clear_act_1", "finish_3_runs", "visit_5_traders"])
	p.set_look("Ridge Runner", 0, 7)
	_save_run(1, 7, 3)
	_save_run(3, 12, 5)
	RunSave.rename(3, "Sunday attempt")
	# Profile 2 just started: one finished run.
	SaveProfiles.switch_to(2)
	var p2 := PlayerProfile.current()
	p2.runs_finished = 1
	p2.opening_seen = true
	p2.set_look("Snow Goat", 4, 4)
	SaveProfiles.switch_to(1)
	shell.profile = PlayerProfile.current()
	shell.refresh_menu()
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.profile_button))
	await _shot("01_main_menu_profile", 30)
	shell.open_profiles()
	await _shot("02_profiles", 30)
	shell.profiles_screen.handle_key(KEY_DOWN)
	shell.profiles_screen.handle_key(KEY_RIGHT)
	shell.profiles_screen.handle_key(KEY_ENTER)
	shell.edit_panel.handle_key(KEY_DOWN)
	shell.edit_panel.handle_key(KEY_DOWN)
	await _shot("10_edit_profile", 12)
	shell.edit_panel.handle_key(KEY_ESCAPE)
	shell.profiles_screen.handle_key(KEY_RIGHT)
	await _shot("03_profile_delete_focused")
	shell.profiles_screen.handle_key(KEY_ENTER)
	await _shot("04_delete_profile_asks")
	shell.confirm.handle_key(KEY_ESCAPE)
	shell.profiles_screen.handle_key(KEY_ESCAPE)
	await _shot("_skip", 4)
	shell.menu._set_focus(1)
	shell.menu.handle_key(KEY_ENTER)
	await _shot("05_saved_runs", 30)
	shell.runs_screen.handle_key(KEY_E)
	await _shot("11_rename_run", 12)
	shell.edit_panel.handle_key(KEY_ESCAPE)
	shell.runs_screen.handle_key(KEY_UP)
	shell.runs_screen.handle_key(KEY_UP)
	shell.runs_screen.handle_key(KEY_D)
	await _shot("06_delete_run_asks")
	shell.confirm.handle_key(KEY_ESCAPE)
	shell.runs_screen.handle_key(KEY_ESCAPE)
	_save_run(2, 21, 1)
	shell.refresh_menu()
	shell.menu._set_focus(0)
	shell.menu.handle_key(KEY_ENTER)
	await _shot("07_start_run_all_slots_full", 30)
	shell.runs_screen.handle_key(KEY_ENTER)
	await _shot("08_replace_run_asks")
	shell.confirm.handle_key(KEY_ESCAPE)
	shell.runs_screen.handle_key(KEY_ESCAPE)
	shell.switch_profile(2)
	shell.menu._set_focus(0)
	await _shot("09_main_menu_profile_2", 20)
	SaveProfiles.wipe_all()
	SaveProfiles.root = SaveProfiles.ROOT
	SaveProfiles.legacy_dir = SaveProfiles.LEGACY_DIR
	SaveProfiles.reset()
	get_tree().quit()
