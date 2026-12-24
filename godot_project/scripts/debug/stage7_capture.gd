extends Node
## Pictures for Stage 7, every run counts (24 Dec 2026): the Progress
## screen with the chalk line, the end screen after a fall and a summit
## (the chalk line filling, Climb again), Mags's guidebook, the pause menu
## and the profile pictures the line opens. Uses a throwaway profile.
## Needs a display; on a server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-stage7=/tmp/stage7

var out_dir: String = "/tmp/stage7"
var prefix: String = "after_"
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
	img.save_png(out_dir.path_join(prefix + name + ".png"))
	print("saved %s" % name)


func _run() -> void:
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_stage7_profiles"
	SaveProfiles.legacy_dir = "user://capture_stage7_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	var p := shell.profile
	var cfg := shell.config
	# Three runs before: a fall in Act I, a fall in Act II, a summit.
	for spec in [[1, 9000], [2, 21000], [3, 34000]]:
		p.record_run(_finished(cfg, spec[0], spec[1]), false)
	p.traders_visited = 5
	if "goals_done" in p and not p.goals_done.has("technical"):
		p.goals_done.append("technical")
	p.save()
	shell.refresh_menu()
	shell.open_progress()
	await _shot("progress", 150)
	if shell.progress.has_method("open_guidebook"):
		shell.progress.handle_key(KEY_G)
		await _shot("guidebook", 20)
		shell.progress.handle_key(KEY_ESCAPE)
		shell.progress.handle_key(KEY_B)
		await _shot("tally_board", 20)
		shell.progress.handle_key(KEY_ESCAPE)
	shell.progress.handle_key(KEY_ESCAPE)
	# The pause menu during a run.
	await shell.start_new_run(7)
	await _shot("map", 30)
	shell.open_pause()
	await _shot("pause_menu")
	if shell.has_method("open_guidebook"):
		shell.pause_menu.handle_key(KEY_DOWN)
		shell.pause_menu.handle_key(KEY_DOWN)
		shell.pause_menu.handle_key(KEY_DOWN)
		shell.pause_menu.handle_key(KEY_ENTER)
		await _shot("pause_guidebook", 20)
		shell.guidebook.handle_key(KEY_ESCAPE)
	shell.close_pause()
	# A fall in Act I with 8,400 points.
	var e := shell.game.expedition
	e.score = 8400
	e.status = ExpeditionState.Status.LOST
	e.end_reason = "You fell on the Lower Slopes."
	shell.stats = RunStats.begin(e)
	shell._on_expedition_ended(e)
	await _shot("end_fall_filling", 40)
	await _shot("end_fall", 200)
	if shell.end_screen.get("again_button") != null:
		shell.end_screen.handle_key(KEY_LEFT)
		await _shot("end_fall_climb_again_focused", 10)
	shell.end_screen.handle_key(KEY_ENTER)
	await _shot("after_climb_again", 120)
	# A summit with 31,840 points.
	if shell.game == null:
		await shell.start_new_run(9)
		await get_tree().process_frame
	if shell.run_setup.is_open():
		shell.run_setup.handle_key(KEY_ESCAPE)
		await shell.start_new_run(9)
	var w := shell.game.expedition
	_win(w)
	w.score = 31840
	shell.stats = RunStats.begin(w)
	shell._on_expedition_ended(w)
	await _shot("end_summit", 220)
	shell.end_screen.handle_key(KEY_ENTER)
	await get_tree().process_frame
	# Edit profile: the pictures, six of them on the chalk line.
	shell.open_profiles()
	await get_tree().process_frame
	shell._on_profile_edit(0)
	await _shot("edit_profile", 20)
	RunSave.delete()
	PlayerProfile.delete()
	SaveProfiles.wipe_all()
	get_tree().quit()


func _win(e: ExpeditionState) -> void:
	for id in e.map.crux_ids:
		e.visited.append(id)
	e.current_id = e.map.crux_ids[e.map.crux_ids.size() - 1]
	e.sections_climbed = 19
	e.status = ExpeditionState.Status.WON
	e.end_reason = LoreText.SUMMIT_REASON


func _finished(cfg: ExpeditionConfig, acts: int, score: int) -> ExpeditionState:
	var e := RunSetup.make(cfg, 3 + acts, 0)
	for i in mini(acts, e.map.crux_ids.size()):
		e.visited.append(e.map.crux_ids[i])
	e.sections_climbed = 4 + acts * 5
	e.score = score
	if acts >= e.map.crux_ids.size():
		e.status = ExpeditionState.Status.WON
	else:
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.CLIMB and n.act == acts:
				e.visited.append(n.id)
				break
		e.status = ExpeditionState.Status.LOST
	return e
