extends SceneTree
## Screenshots of Progress and Mags's guidebook for a profile partway into
## v0.3 (gear unlocks, the chalk line in metres, v0.3 goals). With --v02
## the same profile in the v0.2 game.
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 \
##       --rendering-driver opengl3 --script res://scripts/debug/v03_progress_capture.gd -- --out=DIR [--v02]
##
## Uses a throwaway profile. Development tool only.

var out_dir := "/tmp/v03_progress"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--v02":
			ExpeditionGame.use_pitch = false
	_run.call_deferred()


func _shot(name: String) -> void:
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_v03_progress_profiles"
	SaveProfiles.legacy_dir = "user://capture_v03_progress_legacy/"
	SaveProfiles.wipe_all()
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 60:
		await process_frame
	var p := shell.profile
	p.see_opening()
	p.runs_started = 4
	p.runs_finished = 4
	p.summits = 1
	p.falls = 3
	p.best_acts_cleared = 3
	p.unlocked.append_array(["clear_act_1", "finish_3_runs", "clear_act_2", "summit"])
	p.pitch_lifetime_metres = 4300
	p.pitch_best_metres = 1905
	p.lifetime_score = 4300
	p.goals_done.append_array(["sent_it", "reach_act_3", "fingertips_summit"])
	p.save()
	shell.open_progress()
	await _shot("1_progress")
	for i in 2:
		shell.progress.handle_key(KEY_RIGHT)
	await _shot("2_progress_flag")
	shell.progress.open_guidebook()
	await _shot("3_guidebook")
	quit(0)
