extends Node
## Saves screenshots of the opening (RunOpening, LaunchBeat, StoryScene): the
## launch beat, the prologue writing itself in, the morning at the inn in
## several states, the hold-to-skip ring, the camera's glide from the inn and
## the Run opening setting. Throwaway profile. Needs a display; on a server
## use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-opening=/tmp/opening

var out_dir: String = "/tmp/opening"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## A story panel as it looks once its line is written and the new mark is on.
func _story_shot(name: String) -> void:
	shell.story._panel_time = 1.4
	shell.story._set_reveal(1.0)
	await _frames(3)
	await _save(name)


func _run() -> void:
	SaveProfiles.root = "user://capture_opening_profiles"
	SaveProfiles.legacy_dir = "user://capture_opening_legacy/"
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	StoryScene.auto_skip = false
	var story := shell.story
	# The launch beat.
	var beat := LaunchBeat.new()
	shell.overlay.add_child(beat)
	beat.play()
	await _frames(2)
	beat._t = 0.8
	await _frames(1)
	await _save("01_launch_watch")
	beat._t = 1.75
	await _frames(1)
	await _save("02_launch_title_chalking")
	beat._t = 3.15
	await _frames(1)
	await _save("03_launch_title_done")
	beat.skip()
	await _frames(30)
	# The prologue: the words write themselves in, the painting pushes in.
	story.play(LoreText.opening_panels())
	await _frames(4)
	story._panel_time = 1.6
	await _frames(2)
	await _save("04_prologue_line_writing_in")
	story.hold_start(KEY_ENTER)
	story._hold_time = 0.45
	await _frames(2)
	await _save("05_hold_to_skip_ring")
	story.hold_end(KEY_ENTER)
	story.skip()
	await _frames(4)
	# The first Start run: the prologue (seen), then the morning on a real mountain.
	shell.profile.opening_seen = true
	shell.start_new_run(7)
	var guard := 0
	while not story.is_open() and guard < 2000:
		await get_tree().process_frame
		guard += 1
	await _frames(30)
	await _story_shot("06_morning_first_run_mags")
	story.next()
	await _frames(4)
	await _story_shot("07_morning_watch_and_weather")
	story.next()
	await _frames(4)
	# Jeff walks out of the inn (v0.2; stills in --capture-film), then the tally.
	story.next()
	await _frames(4)
	await _tally_shots("07b_tally_first_mark")
	story.skip()
	await _frames(3)
	# The glide from the inn to base camp.
	var view := shell.game.map_screen.view
	if view._glide_tween != null:
		view._glide_tween.kill()
	view._glide = 0.0
	await _frames(3)
	await _save("08_glide_starts_at_the_inn")
	view._glide = 0.55
	await _frames(3)
	await _save("09_glide_halfway")
	view.skip_glide()
	await _frames(20)
	await _save("10_glide_lands_at_base_camp")
	# More mornings, as later runs would see them.
	var p := shell.profile
	p.recent.push_front({"result": "fall", "grade": 0, "kit": "starter", "score": 6120, "sections": 6, "seed": 2, "acts": 1, "new_page": false})
	p.runs_finished = 5
	p.falls = 5
	p.runs_started = 5
	p.best_score = 18340
	await _morning("11_morning_after_a_fall_act2", 0)
	p.recent.push_front({"result": "summit", "grade": 0, "kit": "starter", "score": 31200, "sections": 16, "seed": 3, "acts": 3, "new_page": true})
	p.summits = 1
	p.runs_started = 6
	p.best_score = 31200
	p.best_summit_grade = 0
	await _morning("12_morning_how_was_she", 0)
	p.morning_seen.append("page_0")
	p.highest_grade = 3
	await _morning("13_morning_new_grade_mags", 3)
	story.next()
	await _frames(3)
	await _story_shot("14_morning_new_grade_watch")
	story.skip()
	await _frames(3)
	p.runs_started = 27
	p.summits = 9
	p.best_summit_grade = 8
	p.best_score = 84210
	p.morning_seen.append("grade_3")
	p.recent[0]["new_page"] = false
	await _morning("15_morning_run_28", 0)
	shell.story.play(RunOpening.panels(shell.profile, 0, Unlocks.STARTER_KIT, RunOpening.Mode.SHORT))
	await _frames(4)
	shell.story.next()
	shell.story.next()
	shell.story.next()  # past the short walk out of the inn
	await _frames(3)
	await _tally_shots("15b_tally_run_28")
	shell.story.skip()
	await _frames(3)
	# The setting.
	shell.back_to_menu()
	await _frames(5)
	shell.open_settings(false)
	await _frames(10)
	shell.settings._set_focus(shell.settings._rows.find(shell.settings.run_opening))
	await _frames(3)
	await _save("16_settings_run_opening")
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	get_tree().quit()


## The tally on black: as the newest mark chalks on, and once it's on.
func _tally_shots(name: String) -> void:
	shell.story._panel_time = StoryScene.TALLY_MARK_AT + StoryScene.TALLY_MARK_TIME * 0.5
	await _frames(2)
	await _save(name + "_chalking")
	shell.story._panel_time = 1.2
	await _frames(2)
	await _save(name)


func _morning(name: String, grade: int) -> void:
	var panels := RunOpening.panels(shell.profile, grade, Unlocks.STARTER_KIT, RunOpening.Mode.AUTO, LoreText.MORNING_WEATHER % ["Lower Slopes", "Morning Drizzle"], ("%s: %s" % [DifficultyGrades.label(grade), DifficultyGrades.rule_text(grade, shell.config)]) if grade > 0 else "")
	shell.story.play(panels)
	await _frames(6)
	await _story_shot(name)
	if not name.contains("new_grade"):
		shell.story.skip()
		await _frames(3)
