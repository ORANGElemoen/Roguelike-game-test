extends Node
## Saves screenshots of the between-runs screens: the main menu with
## Progress, the Progress screen (fresh and part way), the run setup (grade
## and kit) and an end screen that lists unlocks. Uses a throwaway profile
## and save, so the player's own are never touched. Needs a display; on a
## server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-progress=/tmp/progress

var out_dir: String = "/tmp/progress"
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


func _run() -> void:
	# The story scenes have their own capture (--capture-story); skip them here
	# so key presses reach the end screen and the menu.
	StoryScene.auto_skip = true
	# Profiles, saves and tips in a capture folder, never the player's own.
	SaveProfiles.root = "user://capture_progress_profiles"
	SaveProfiles.legacy_dir = "user://capture_progress_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	shell.refresh_menu()
	shell.menu.focus_default()
	shell.menu.handle_key(KEY_DOWN)
	shell.menu.handle_key(KEY_DOWN)
	await _shot("01_main_menu_progress", 30)
	shell.menu.handle_key(KEY_ENTER)
	await _shot("02a_progress_opening", 30)
	await _shot("02_progress_fresh", 120)
	shell.progress.handle_key(KEY_ESCAPE)
	# Part way: a few runs, Act II cleared, one summit at grade 0 and one at 1.
	var p := shell.profile
	var cfg := shell.config
	for spec in [[0, 1, 9000], [0, 2, 21000], [0, 3, 34000], [1, 3, 31000]]:
		p.record_run(_finished(cfg, spec[0], spec[1], spec[2]), false)
	p.traders_visited = 5
	p.record_run(_finished(cfg, 2, 1, 8000), false)
	p.save()
	shell.open_progress()
	await _shot("03_progress_part_way", 120)
	shell.progress.select(3)
	await _shot("03b_progress_note_flag", 20)
	shell.progress.select(4)
	await _shot("03c_progress_note_kit", 20)
	shell.progress.select(8 + 2)
	await _shot("03d_progress_note_star", 20)
	shell.progress.handle_key(KEY_ESCAPE)
	shell.open_run_setup()
	await _shot("04_run_setup", 90)
	var rs := shell.run_setup
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_UP)
	rs.handle_key(KEY_RIGHT)
	rs.handle_key(KEY_RIGHT)
	rs.handle_key(KEY_DOWN)
	rs.handle_key(KEY_RIGHT)
	await _shot("05_run_setup_grade_2_alpinist", 60)
	rs.handle_key(KEY_RIGHT)
	rs.handle_key(KEY_RIGHT)
	await _shot("06_run_setup_big_wall", 60)
	rs.profile.highest_grade = 8
	rs.set_grade(5)
	await _shot("06b_run_setup_grade_5_snow", 90)
	rs.set_grade(8)
	await _shot("06c_run_setup_grade_8_storm", 90)
	rs.profile.highest_grade = 2
	rs.handle_key(KEY_ESCAPE)
	# An end screen that lists unlocks: a summit at grade 2 on a fresh profile.
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	await shell.start_new_run(7, 2, &"alpinist")
	await _shot("07_map_grade_2", 20)
	shell.open_pause()
	await _shot("08_pause_shows_grade")
	shell.close_pause()
	var e := shell.game.expedition
	_win(e)
	e.score = 31840
	shell.profile.highest_grade = 2
	shell.stats = RunStats.begin(e)
	shell._on_expedition_ended(e)
	await _shot("09a_end_screen_unlocks_turning", 50)
	await _shot("09_end_screen_unlocks", 140)
	shell.end_screen.handle_key(KEY_ENTER)
	shell.menu.focus_default()
	await _shot("10_main_menu_after", 12)
	RunSave.delete()
	PlayerProfile.delete()
	get_tree().quit()


func _win(e: ExpeditionState) -> void:
	for id in e.map.crux_ids:
		e.visited.append(id)
	e.current_id = e.map.crux_ids[e.map.crux_ids.size() - 1]
	e.sections_climbed = 19
	e.status = ExpeditionState.Status.WON
	e.end_reason = LoreText.SUMMIT_REASON


func _finished(cfg: ExpeditionConfig, grade: int, acts: int, score: int) -> ExpeditionState:
	var e := RunSetup.make(cfg, 3 + acts, grade)
	for i in mini(acts, 3):
		e.visited.append(e.map.crux_ids[i])
	e.sections_climbed = 4 + acts * 5
	e.score = score
	if acts >= 3:
		e.status = ExpeditionState.Status.WON
	else:
		e.status = ExpeditionState.Status.LOST
	return e
