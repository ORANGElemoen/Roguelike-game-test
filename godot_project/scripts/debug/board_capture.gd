extends SceneTree
## Pictures of the tally board (v0.2, TallyBoard): Progress with the board
## line count, the board itself, and the morning's tally beat chalking on
## new lines. A throwaway profile named Gerald. Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/board_capture.gd -- --out=/tmp/board

var out := "/tmp/board"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	SaveProfiles.root = "user://capture_board_profiles"
	SaveProfiles.legacy_dir = "user://capture_board_legacy/"
	SaveProfiles.wipe_all()
	_run.call_deferred()


func _run() -> void:
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 20:
		await process_frame
	var p := shell.profile
	p.display_name = "Gerald"
	p.runs_finished = 61
	p.runs_started = 61
	p.falls = 104
	p.summits = 4
	p.gerald_summits = 1
	p.best_score = 32000
	p.sections_climbed = 140
	p.traders_visited = 19
	p.pages_read.assign([0, 1, 2, 3])
	TallyBoard.update(p)
	p.board_new.assign(["sent_down_100", "register_gerald", "runs_50"])
	shell.open_progress()
	await _wait(3.0)
	await _shot("progress")
	shell.progress.open_board()
	await _wait(0.6)
	await _shot("tally_board")
	shell.progress.board_panel.close()
	shell.progress.close()
	await _wait(0.4)
	var panels := RunOpening.panels(p, 0, &"starter", RunOpening.Mode.SHORT)
	shell.story.play([panels[panels.size() - 1]])
	await _wait(4.2)
	await _shot("morning_tally_new_lines")
	shell.story.skip()
	SaveProfiles.wipe_all()
	quit()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("saved ", n)
