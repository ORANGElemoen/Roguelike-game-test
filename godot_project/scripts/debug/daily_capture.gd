extends Node
## Pictures for Stage 9, something new today (24 Dec 2026): the main menu
## with the Daily Climb plaque, the Daily Climb screen (today's twists and
## best, the challenge routes with their chalk ticks), the morning's
## loading screen and the end screen after a Daily Climb. Uses a throwaway
## profile. Needs a display; on a server use xvfb-run with
## --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-daily=/tmp/daily

var out_dir: String = "/tmp/daily"
var prefix: String = "after_"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--daily-prefix="):
			prefix = a.trim_prefix("--daily-prefix=")
	_run.call_deferred()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(prefix + name + ".png"))
	print("saved %s" % name)


func _finished(cfg: ExpeditionConfig, seed: int, score: int, won: bool) -> ExpeditionState:
	var e := RunSetup.make(cfg, seed, 0)
	e.score = score
	e.status = ExpeditionState.Status.WON if won else ExpeditionState.Status.LOST
	return e


func _run() -> void:
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_daily_profiles"
	SaveProfiles.legacy_dir = "user://capture_daily_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	var p := shell.profile
	var cfg := shell.config
	# Four runs before: two falls, two summits (challenges open after one).
	for spec in [[1, 9000, false], [2, 31000, true], [3, 21000, false], [4, 38000, true]]:
		p.record_run(_finished(cfg, spec[0], spec[1], spec[2]), false)
	p.opening_seen = true
	p.traders_visited = 5
	p.save()
	shell.refresh_menu()
	shell.menu.focus_default()
	await _shot("main_menu", 40)
	if not shell.has_method("open_daily"):
		print("SHOTS DONE (before)")
		get_tree().quit()
		return
	# Two Daily Climbs played today, and the first challenge done.
	var today := DailyClimb.today()
	p.record_daily(today, 14200)
	p.record_daily(today, 9800)
	if p.has_method("finish_challenge"):
		p.finish_challenge(ChallengeRoutes.ROUTES[0].id)
	p.save()
	shell.refresh_menu()
	var idx := shell.menu.buttons.find(shell.menu.daily_button)
	shell.menu._set_focus(idx)
	await _shot("main_menu_daily_focused", 20)
	shell.open_daily()
	await _shot("daily_screen", 120)
	shell.daily_screen.handle_key(KEY_DOWN)
	await _shot("daily_screen_challenge_done", 30)
	shell.daily_screen.handle_key(KEY_DOWN)
	await _shot("daily_screen_challenge_open", 30)
	shell.daily_screen.handle_key(KEY_DOWN)
	await _shot("daily_screen_challenge_locked", 30)
	shell.daily_screen.handle_key(KEY_UP)
	shell.daily_screen.handle_key(KEY_UP)
	shell.daily_screen.handle_key(KEY_UP)
	# Today's climb.
	shell.daily_screen.handle_key(KEY_ENTER)
	for i in 600:
		await get_tree().process_frame
		if shell.game != null and not shell._starting:
			break
	await _shot("daily_map", 40)
	if shell.game != null:
		var e := shell.game.expedition
		e.score = 15600
		e.status = ExpeditionState.Status.LOST
		e.end_reason = "You fell on the Cold Corner: out of Grip."
		var unlocked := shell.profile.record_run(e)
		var note := shell.special_end_note(e)
		shell.end_screen.show_run(e, RunStats.begin(e), unlocked, shell.profile.last_chalk_before, shell.profile.lifetime_score, note)
		shell.end_screen.finish_chalk()
		await _shot("end_screen_daily_best", 40)
	print("SHOTS DONE")
	get_tree().quit()
