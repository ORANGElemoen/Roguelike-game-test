extends SceneTree
## Screenshots of Progress → Past runs (RunHistoryPanel) for a throwaway
## profile whose log is filled with real v0.3 runs played headless on the
## real mountain (PitchExpeditionSim), at a few grades and kits. Only the
## dates are spread out, so the list doesn't show one minute twelve times.
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1280x720 \
##       --rendering-driver opengl3 --script res://scripts/debug/run_history_capture.gd -- --out=DIR
##
## Development tool only.

var out_dir := "/tmp/run_history"

const SETUPS := [
	[3, 0, &"starter"], [8, 0, &"starter"], [12, 0, &"starter"], [21, 1, &"starter"],
	[5, 1, &"alpinist"], [17, 0, &"alpinist"], [30, 2, &"starter"], [44, 1, &"big_wall"],
	[9, 2, &"alpinist"], [61, 0, &"traders_purse"], [72, 3, &"starter"], [15, 1, &"starter"],
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _shot(name: String) -> void:
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


## One headless v0.3 run, as RunStats: its pitches from the climb log, and
## every card it played.
func _play(seed: int, grade: int, kit: StringName) -> Array:
	var sim := PitchExpeditionSim.play(load("res://resources/expedition/expedition_config.tres"), seed, PitchExpeditionSim.Pick.SMART, PitchBot.Style.SKILLED, grade, kit)
	var stats := RunStats.begin(sim.e)
	for c in sim.e.climb_log:
		stats.sections.append({"title": c.title, "act": c.act, "kind": 0, "moves": 0, "score": int(c.get("metres", 0.0)), "metres": float(c.get("metres", 0.0)), "completed": c.completed, "peak_multiplier": 1.0, "triggers": 0, "smashed": false, "plays": {}})
	var plays := {}
	var total := 0
	# The sim counts plays by card id; give them the deck's key ("id+" when
	# only the upgraded copy is in the deck), as the game itself does.
	for k in sim.card_played:
		var key := String(k)
		if not sim.e.climb_deck.has(key) and sim.e.climb_deck.has(key + "+"):
			key += "+"
		plays[key] = sim.card_played[k]
		total += int(sim.card_played[k])
	if not stats.sections.is_empty():
		stats.sections[0].plays = plays
		stats.sections[0].moves = total
	stats.play_seconds = 600.0 + (seed * 97) % 1500
	return [sim.e, stats]


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_run_history_profiles"
	SaveProfiles.legacy_dir = "user://capture_run_history_legacy/"
	SaveProfiles.wipe_all()
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 60:
		await process_frame
	var p := shell.profile
	p.see_opening()
	# An empty log first.
	shell.open_progress()
	await create_timer(0.5).timeout
	shell.progress.handle_key(KEY_H)
	await _shot("5_empty_log")
	shell.progress.history_panel.close()
	shell.progress.close()
	shell.menu.accepting_input = true
	for s in SETUPS:
		var got := _play(int(s[0]), int(s[1]), StringName(s[2]))
		RunHistory.record(got[0], got[1], p)
		p.runs_finished += 1
		if got[0].status == ExpeditionState.Status.WON:
			p.summits += 1
		p.pitch_best_metres = maxi(p.pitch_best_metres, int(got[0].metres))
		p.pitch_lifetime_metres += int(got[0].metres)
	# Spread the dates: one run every few hours back from today.
	var runs := RunHistory.entries(0, p)
	var now := int(Time.get_unix_time_from_system())
	for i in runs.size():
		var t := Time.get_datetime_dict_from_unix_time(now - i * 4 * 3600 - (i * 1373) % 3000)
		runs[i].when = "%04d-%02d-%02d %02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute]
	RunHistory._write(RunHistory.file_path(), runs)
	p.save()
	shell.open_progress()
	# Progress draws its totals in as it opens.
	await create_timer(2.0).timeout
	await _shot("1_progress_past_runs_plaque")
	shell.progress.handle_key(KEY_H)
	await _shot("2_past_runs_newest")
	var hp := shell.progress.history_panel
	for i in hp.runs.size():
		if String(hp.runs[i].result) == "summit":
			hp._select(i, false)
			break
	await _shot("3_past_runs_a_summit")
	hp.handle_key(KEY_END)
	await _shot("4_past_runs_scrolled_to_the_oldest")
	for l in hp.page_lines():
		print("  ", l)
	SaveProfiles.wipe_all()
	quit(0)
